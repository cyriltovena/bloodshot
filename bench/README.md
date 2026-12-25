# Compare two builds on macOS

Use separate local checkouts on the same Apple silicon Mac. Build each app with the same compiler, SDK and signing options. Run these commands from the candidate checkout. Replace `BASE_REVISION` with a commit that pins the same Blood version in [package.blood](../package.blood).

```sh
export BLOOD_TOOLCHAIN=0.0.23
lab=$(mktemp -d)
git worktree add --detach "$lab/before" BASE_REVISION
make -C "$lab/before" test SIGN_IDENTITY=-
make test SIGN_IDENTITY=-
python3 bench/compare.py "$lab/before" "$PWD"
python3 bench/compare.py "$lab/before" "$PWD" --shots
python3 bench/compare.py "$lab/before" "$PWD" --metal
git worktree remove "$lab/before"
```

The commands write `build/measurements.json`, `build/shots.json` and `build/metal.json` respectively. Use `--output` to choose another file. The script refuses to overwrite results.

Use `--intermediate /path/to/third/checkout` to include a third version. Build and test that checkout first. Each host compiles against the source in the checkout it measures. The hosts use internal APIs shared by these revisions. They require a logged-in macOS graphics session. The Metal test also requires a working GPU.

## What the numbers mean

- The script verifies each signature. It records file sizes from the regular application, then builds a separate ad hoc test host. The host never installs or activates Bloodshot. It does not register shortcuts, request screen access, capture a screen or use the system clipboard for a copy.
- Each build gets one warm-up, followed by 12 measured launches by default. Launches run one at a time. Every order occurs equally often. The JSON includes all samples, medians and the 25th and 75th percentiles. Use a multiple of two rounds for two builds or six rounds for three builds.
- The editor uses a synthetic 3840 × 2160 PNG. It checks automatic gaps, pointer jumps, a continuous sweep, ruler flips, selection, movement, tool shortcuts, button actions, twelve editable pin notes, redraw and three PNG copies to a private pasteboard. Different fixture hashes, PNG exports or animation check values stop the run.
- The separate `--shots` test loads the same 4K PNG twelve times in one editor. It draws twice per image, adds a pin with a note, copies the result to a private pasteboard and suspends the editor. It checks every copy against the first. The timer excludes editor creation, the output check and the 100 ms pause before each memory sample. Each launch reports the first cycle and the median of cycles 2–12.
- The first ruler measurement includes image decode. The second follows an offscreen redraw and a tool change that discards the ruler cache. Pointer timings measure event handling. Full editor redraws are timed separately.
- The timer measures elapsed time and process CPU time across all threads. The input total covers the measured ruler, drag, tool and pin steps. The work total also includes editor creation, image load, twelve offscreen redraws and three copies. It excludes setup between steps, the two idle samples and the separate animation loops. These are repeatable workloads, not estimates of a person's session duration.
- Memory is macOS physical footprint in MiB. The raw samples also include resident bytes and the lifetime high-water mark. The idle samples use a hidden app with menus and a hidden editor that retained the image and undo history. Each sample covers 1.5 seconds after a 250 ms settling interval. These short intervals can distinguish busy loops from an idle process. Small differences in idle CPU are noisy.
- The animation loop measures CPU simulation only. The separate Metal test submits the real shader to offscreen textures. It discards 24 frames, then uses GPU timestamps for 240 frames per effect. Its summary reports the median of the per-launch medians. The script checks the size and hash of the last frame for each effect. GPU timestamps exclude display presentation and window composition.

The tests do not measure live capture, system permission prompts, a visible status item, OCR speed, battery life or a third-party paste target.
