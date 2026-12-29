#!/usr/bin/env python3
"""Compare ad-hoc signed release builds using the same offline AppKit host."""

import argparse
import hashlib
import itertools
import json
import platform
import plistlib
import statistics
import subprocess
from pathlib import Path


HERE = Path(__file__).resolve().parent
MIB = 1024**2
INPUT = ("first_ruler", "hover", "sweep", "flip", "warm_ruler", "tracking", "drag",
         "shortcut", "control", "annotate")
WORK = ("editor", "load", *INPUT, "paint", "copy")


def output(*args):
    return subprocess.check_output(args, text=True).strip()


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def executable(root):
    return plistlib.loads((root / "Info.plist").read_bytes())["CFBundleExecutable"]


def prepare(root, metal):
    name = executable(root)
    app = root / f"build/{name}.app"
    binary = app / f"Contents/MacOS/{name}"
    library = app / f"Contents/Frameworks/lib{name}.dylib"
    subprocess.run(["codesign", "--verify", "--deep", "--strict", app], check=True)
    subprocess.run([HERE / "build.sh", root] + (["--metal"] if metal else []), check=True)
    return {
        "commit": output("git", "-C", root, "rev-parse", "HEAD"),
        "tracked_changes": bool(output("git", "-C", root, "status", "--porcelain", "-uno")),
        "fixture_sha256": None if metal else digest(root / "build/bench/fixture.png"),
        "app_bytes": sum(f.stat().st_size for f in app.rglob("*") if f.is_file()),
        "executable_bytes": binary.stat().st_size,
        "dylib_bytes": library.stat().st_size if library.exists() else 0,
        "executable_sha256": digest(binary),
        "dylib_sha256": digest(library) if library.exists() else None,
    }


def run(root, shots):
    folder = root / "build/bench"
    name = executable(root)
    command = [f"./{name}.app/Contents/MacOS/{name}"]
    if shots:
        command.append("--shots")
    result = subprocess.run(command, cwd=folder,
                            text=True, stdout=subprocess.PIPE, timeout=60, check=True)
    times, memory, flow = {}, {}, {}
    for line in result.stdout.splitlines():
        kind, phase, a, b, c = line.split()
        if kind == "time":
            times[phase] = {"wall_s": float(a), "cpu_s": float(b), "count": int(c)}
        elif kind == "mem":
            memory[phase] = {"footprint": int(a), "resident": int(b), "peak": int(c)}
        elif kind == "flow":
            flow[phase] = [float(a), int(b), int(c)]
        else:
            raise ValueError(f"Unexpected benchmark output: {line}")
    if shots:
        phases = {f"shot{i:02d}" for i in range(1, 13)}
        if times.keys() != phases or memory.keys() != phases:
            raise ValueError("Missing shot")
    elif len(flow) != 2 or not all(p in times for p in (*WORK, "menu_ready", "menus", "retained", "cursor", "waves")):
        raise ValueError("Incomplete benchmark run")
    return {"times": times, "memory": memory, "flow": flow, "png_sha256": digest(folder / "output.png")}


def run_metal(root):
    folder = root / "build/bench"
    result = subprocess.run([f"./Metal.app/Contents/MacOS/{executable(root)}"], cwd=folder,
                            text=True, stdout=subprocess.PIPE, timeout=60, check=True)
    data = {"cursor": [], "welcome": []}
    sizes = {}
    for line in result.stdout.splitlines():
        mode, width, height, index, usec = line.split()
        if int(index) != len(data[mode]):
            raise ValueError(f"Unexpected frame: {line}")
        data[mode].append(float(usec))
        sizes[mode] = [int(width), int(height)]
    if not all(len(frames) == 240 for frames in data.values()):
        raise ValueError("Missing Metal frames")
    hashes = {mode: digest(folder / (mode + ".bgra")) for mode in data}
    return {"gpu_us": data, "sizes": sizes, "frame_sha256": hashes}


def metrics(sample):
    if "gpu_us" in sample:
        return {key + "_gpu_us": statistics.median(v) for key, v in sample["gpu_us"].items()}
    t = sample["times"]
    mem = sample["memory"]
    values = {}
    for phase, data in t.items():
        values[phase + "_us"] = data["wall_s"] * 1e6 / data["count"]
        values[phase + "_cpu_us"] = data["cpu_s"] * 1e6 / data["count"]
    for phase, data in mem.items():
        values[phase + "_mib"] = data["footprint"] / MIB
    values["peak_mib"] = max(m["peak"] for m in mem.values()) / MIB
    if "shot01" in t:
        for field in ("wall_s", "cpu_s"):
            key = field[:-2] + "_ms"
            values["first_" + key] = t["shot01"][field] * 1000
            values["repeat_" + key] = statistics.median(
                data[field] * 1000 for phase, data in t.items() if phase != "shot01")
        return values
    for phase in ("menus", "retained"):
        values[phase + "_cpu_percent"] = 100 * t[phase]["cpu_s"] / t[phase]["wall_s"]
    for name, phases in (("input", INPUT), ("work", WORK)):
        for field in ("wall_s", "cpu_s"):
            values[f"{name}_{field[:-2]}_ms"] = 1000 * sum(t[p][field] for p in phases)
    values["ruler_extra_mib"] = (mem["warm_spacing"]["footprint"] - mem["display"]["footprint"]) / MIB
    return values


def summarize(samples):
    rows = [metrics(sample) for sample in samples]
    summary = {}
    for key in rows[0]:
        values = [row[key] for row in rows]
        lo, med, hi = statistics.quantiles(values, n=4, method="inclusive")
        summary[key] = {"median": med, "q1": lo, "q3": hi}
    return summary


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("baseline", type=Path)
    parser.add_argument("candidate", type=Path)
    parser.add_argument("--intermediate", type=Path)
    parser.add_argument("--rounds", default=12, type=int)
    modes = parser.add_mutually_exclusive_group()
    modes.add_argument("--shots", action="store_true", help="repeat load, pin and copy in one editor")
    modes.add_argument("--metal", action="store_true", help="time the actual offscreen Metal renderer instead")
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    if args.output is None:
        filename = "metal.json" if args.metal else "shots.json" if args.shots else "measurements.json"
        args.output = HERE.parent / "build" / filename
    roots = {"baseline": args.baseline.resolve(), "candidate": args.candidate.resolve()}
    if args.intermediate:
        roots["intermediate"] = args.intermediate.resolve()
    orders = list(itertools.permutations(roots))
    if args.rounds < 2 or args.rounds % len(orders):
        parser.error(f"--rounds must be a positive multiple of {len(orders)}")
    if len(set(roots.values())) != len(roots):
        parser.error("Use separate checkouts")
    if args.output.exists():
        parser.error("Choose a new results file")
    builds = {name: prepare(root, args.metal) for name, root in roots.items()}
    if len({build["fixture_sha256"] for build in builds.values()}) != 1:
        raise ValueError("The hosts generated different fixtures")
    host = "MetalBench.m" if args.metal else "EditorBench.m"
    meta = {"system": platform.mac_ver()[0], "arch": platform.machine(),
            "cpu": output("sysctl", "-n", "machdep.cpu.brand_string"),
            "ram": int(output("sysctl", "-n", "hw.memsize")),
            "compiler": output("xcrun", "clang", "--version").splitlines()[0],
            "host_sha256": digest(HERE / host)}
    samples = {name: [] for name in roots}
    reference = None
    sequence = []
    # One discarded warm-up per build. Every measured round uses fresh processes.
    for index in range(-1, args.rounds):
        order = orders[index % len(orders)]
        print("warm-up" if index == -1 else f"round {index + 1}/{args.rounds}", *order, flush=True)
        for name in order:
            if args.metal:
                sample = run_metal(roots[name])
                signature = sample["sizes"], sample["frame_sha256"]
            else:
                sample = run(roots[name], args.shots)
                signature = sample["png_sha256"], sample["flow"]
            if reference is None:
                reference = signature
            elif signature != reference:
                raise ValueError(f"Incompatible benchmark outputs in {name}")
            if index >= 0:
                samples[name].append(sample)
        if index >= 0:
            sequence.append(order)
    report = {"host": meta, "builds": builds, "order": sequence, "samples": samples,
              "summary": {name: summarize(rows) for name, rows in samples.items()}}
    args.output.parent.mkdir(parents=True, exist_ok=True)
    with args.output.open("x") as f:
        json.dump(report, f, indent=2)
        f.write("\n")
    print(f"Saved {args.rounds} measurements per build to {args.output}")


if __name__ == "__main__":
    main()
