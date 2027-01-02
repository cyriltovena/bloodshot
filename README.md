<p align="center">
  <a href="https://bloodclip-mac.vercel.app/"><img src="docs/icon.png" width="104" height="104" alt="Visit the BloodClip website"></a>
</p>

<h1 align="center">BloodClip</h1>

<p align="center">
  <strong>Show the change in one screenshot.</strong><br>
  Move a control, measure a gap or pin a note. Paste the result anywhere.
</p>

<p align="center">
  <a href="https://bloodclip-mac.vercel.app/"><strong>Website</strong></a> ·
  <a href="https://bloodclip-mac.vercel.app/#demo"><strong>Try the demo</strong></a> ·
  <a href="#install">Install</a> ·
  <a href="#shortcuts">Shortcuts</a> ·
  <a href="https://github.com/cyriltovena/bloodclip/releases/latest">Download for Mac</a> ·
  <a href="#build-from-source">Build from source</a>
</p>

![BloodClip measuring a 21 px gap with a 44 px target, a 50 px ruler and a note attached to pin 2](docs/bloodclip.png)

<p align="center">
  <sub>Native macOS app · macOS 15 or later · Written with <a href="https://github.com/anomalyco/blood">Blood</a> and AppKit</sub>
</p>

## Install

The universal app runs on Intel and Apple silicon Macs with macOS 15 or later. [Upgrading from Bloodshot?](#upgrade-from-bloodshot)

**Homebrew (recommended).** If you have the cask, save your work, quit BloodClip and run `brew uninstall --cask cyriltovena/tap/cyriltovena-bloodclip` first. Move any manual copy out of Applications.

```sh
brew install cyriltovena/tap/bloodclip && bloodclip --link-app
```

Open BloodClip from your Applications folder, Raycast or Spotlight. You can also run `bloodclip`. The formula keeps one app in Homebrew. The link in `~/Applications` follows upgrades and never replaces an existing app. If you already use the formula, upgrade it and run `bloodclip --link-app` once.

<details>
<summary><strong>Alternative: install the app only</strong></summary>

Use `brew install --cask cyriltovena/tap/cyriltovena-bloodclip` for a copy in `/Applications` without the terminal command. Choose just one method.

</details>

Look for the eye in the menu bar. Press <kbd>⇧⌘2</kbd> and drag to capture an area. On first capture, follow the **Screen Recording** guide. You can also drop an image into the editor without screen access.

> [!NOTE]
> The release uses an ad hoc signature and has no Apple notarization. macOS can block the first launch. Check the source and checksum before you follow [Apple’s guide for downloaded apps](https://support.apple.com/en-us/102445).

<details>
<summary><strong>Install without Homebrew</strong></summary>

Download the [Mac archive](https://github.com/cyriltovena/bloodclip/releases/download/v0.1.11/bloodclip-0.1.11-macos-universal.tar.gz) and its [SHA-256 checksum](https://github.com/cyriltovena/bloodclip/releases/download/v0.1.11/bloodclip-0.1.11-macos-universal.tar.gz.sha256). Open Terminal in the download folder.

```sh
shasum -a 256 -c bloodclip-0.1.11-macos-universal.tar.gz.sha256 &&
  tar -xzf bloodclip-0.1.11-macos-universal.tar.gz
```

Move the complete `BloodClip.app` from the extracted folder to **Applications**. Open it there.

</details>

<details>
<summary><strong>Set up or repair screen access</strong></summary>

1. Open **BloodClip → Settings → Set Up Access**.
2. Choose **Open System Settings**. Go to **Privacy & Security → Screen & System Audio Recording**.
3. Drag the app card from the guide into the list. Turn on BloodClip.
4. Wait for **Allowed**. The guide checks access every two seconds without taking a screenshot.
5. If macOS requests a restart, save your work. Quit and reopen BloodClip.

An old entry can remain enabled after an update or a switch between installations. If capture still fails, remove the old BloodClip entry and add the current app. BloodClip never resets permissions. See [Apple’s screen access guide](https://support.apple.com/guide/mac-help/control-access-screen-system-audio-recording-mchld6aa7d23/mac).

To locate the original formula app in Finder, run this command. For a cask, look in **Applications**.

```sh
open -R "$(brew --prefix cyriltovena/tap/bloodclip)/libexec/BloodClip.app"
```

</details>

## Upgrade from Bloodshot

BloodClip is the new name for this screenshot editor. It keeps the same macOS bundle identifier and preferences. Save your work and quit Bloodshot before you upgrade. Run `brew update` first.

- **Formula** — Run `brew upgrade cyriltovena/tap/bloodclip && bloodclip --link-app`. The new command replaces only the link to the old Homebrew app in `~/Applications`.
- **Cask** — Run `brew upgrade --cask cyriltovena/tap/cyriltovena-bloodclip`.
- **Manual download** — Move the old screenshot editor out of Applications. Install the complete `BloodClip.app` from the [latest release](https://github.com/cyriltovena/bloodclip/releases/latest).

Open BloodClip and check your shortcuts. macOS can request Screen Recording access again. Use **Settings → Set Up Access** if needed.

## Show the change

**Move a control.** Press <kbd>M</kbd>. Draw a box around a control, then drag it into place. The stripes show where it was. The arrow shows the distance. Hold Shift to lock the axis, or use the arrow keys to move by one pixel. Shift and an arrow move by ten.

![A proposed 44 px move to the right, with a striped strip at the original position](docs/move.png)

**Measure a gap.** Press <kbd>S</kbd> and point at a gap. Click to pin the measurement or drag for a manual ruler. When rulers cross, their labels move to keep both values readable. Tap <kbd>S</kbd> again to flip the live ruler, even during a drag. **↔** or **↕** shows the locked axis. Click **Spacing** to restore automatic detection. For a Retina capture, switch from pixels to points.

**Show the desired gap.** Enter **44** in **Target gap** and press <kbd>Return</kbd>. Click a 21 px gap to mark it **21 → 44 px**. You can also double-click just after you pin a gap to edit its target. In the field, <kbd>S</kbd> keeps the value and flips the ruler. <kbd>Esc</kbd> cancels the edit.

**Attach a note.** Press <kbd>P</kbd> and click to drop a numbered pin. Type a note and press <kbd>Return</kbd>, or press <kbd>Esc</kbd> for the pin alone. The number stays visible in the editor and the exported image. Drag the note to reposition it. Drag the pin to move both. Click either to edit the note. Clear the text and press <kbd>Return</kbd> to remove just the note.

**Use dots instead.** With Pin active, press <kbd>P</kbd> again or turn off **Number pins** in the toolbar. This changes only new pins. Dots do not count toward the next number. Press <kbd>P</kbd> again to resume numbering. While you edit a note, <kbd>P</kbd> types a letter.

**Copy and paste.** Press <kbd>⌘C</kbd> on the canvas. BloodClip copies one annotated PNG and closes the editor. Press <kbd>⌘V</kbd> in a chat or issue. Type your message there. BloodClip never sends a message or replaces the clipboard on a timer.

To keep the editor open, turn off **Settings → Close Editor After Copy**. You can always choose **Show Editor** from the eye menu to return to the image and its undo history.

## Shortcuts

| Capture anywhere | In the editor |
| --- | --- |
| <kbd>⇧⌘1</kbd> Main display | <kbd>⌘O</kbd> Open an image |
| <kbd>⇧⌘2</kbd> Drag an area | <kbd>⌘V</kbd> Paste an image |
| <kbd>⇧⌘3</kbd> Pick a window | <kbd>⌘P</kbd> Preview the result |
| <kbd>Space</kbd> Switch between area and window | <kbd>⌘S</kbd> Save a PNG |
| <kbd>Esc</kbd> Cancel capture | <kbd>⌘Z</kbd> Undo · <kbd>⇧⌘Z</kbd> Redo |

Change or disable each global shortcut in **Settings** (<kbd>⌘,</kbd>). If macOS already uses <kbd>⇧⌘3</kbd>, choose another shortcut or change **System Settings → Keyboard → Keyboard Shortcuts → Screenshots**.

<details>
<summary><strong>More tools and controls</strong></summary>

| Key | Tool | Use |
| --- | --- | --- |
| <kbd>M</kbd> | Move | Show one proposed move per image. **Reset Move** clears it. Save a comparison with **Save PNG**. |
| <kbd>S</kbd> | Spacing | Use ← or ↑ to lock an axis. Press the same arrow again for automatic detection. Click **Spacing** to reset the axis. |
| <kbd>P</kbd> | Pin | Press again to switch between numbers and dots. Click a pin or note to edit the note. |
| <kbd>T</kbd> | Text | Add a label with left, center or right alignment. Shift-Return adds a line. |
| <kbd>A</kbd> · <kbd>B</kbd> · <kbd>H</kbd> | Arrow · Box · Highlight | Drag to mark a detail. |
| <kbd>R</kbd> | Redact | Cover source pixels with opaque black. Check your labels before you share. |
| <kbd>C</kbd> | Crop | Keep the selected area. Crop flattens regular markup and clears pins, rulers and the proposed move. |
| <kbd>O</kbd> | OCR | Copy text from a region with Apple Vision. |
| <kbd>I</kbd> | Color | Copy a pixel’s hex value. |

While you edit a label, <kbd>⌘C</kbd> copies the selected text. If you have no text selected in a pin note, <kbd>⌘C</kbd> copies the annotated image. Text and color copies keep the editor open. A failed image copy also leaves it open.

</details>

## On your Mac

- **Menu bar.** Close the window with <kbd>⌘W</kbd>. The shortcuts stay active. Enable **Open at Login** to start in the menu bar after a restart.
- **Motion.** Adjust the capture transition, screen glow, border pulse, eye and pointer trail in **Settings**. The eye menu can disable all effects. BloodClip respects **Reduce Motion**.
- **Privacy.** Capture, markup and text recognition run offline on your Mac. BloodClip needs no account. It takes still images without audio and removes its temporary capture folder when the screenshot tool exits.
- **Session.** BloodClip keeps one image and its undo history in memory. Save important images before you quit with <kbd>⌘Q</kbd>.

## Build from source

Use an Apple silicon Mac with macOS 15 or later, Xcode Command Line Tools with Apple Clang 17 or newer and [Blood](https://github.com/anomalyco/blood). The project pins Blood **0.0.30**. The first build fetches the dependencies in [package.lock](package.lock).

```sh
git clone https://github.com/cyriltovena/bloodclip.git
cd bloodclip
~/.blood/bin/blood toolchain install 0.0.30
export BLOOD_TOOLCHAIN=0.0.30
make test
make run
```

The explicit toolchain selection applies to this shell. Newer Blood launchers can reject an older checkout pin without it.

Blood’s `ui.Scene` and `ui.View` define the [editor](interface.blood), [Settings](settings.blood) and [screen access guide](access.blood). The [AppKit backend](appkit.blood) updates [native controls](peers.blood) by scene ID so a resize preserves keyboard focus and text selection.

The [Blood session](session.blood) handles tool input, gestures and [ruler measurements](spacing.blood). The [canvas](canvas.blood) and [export path](export.blood) share the same drawing code. Blood also builds the [menus](menus.blood), draws the [eye](icon.blood), places the [capture](capture.blood) and submits the [Metal effects](metal.blood).

The [Blood entry point](main.blood) starts [AppKit](app.blood) and registers the [native editor](editor_class.blood). Blood owns the [undo history](history.blood), [text cards](cards.blood), [permission guide](permission.blood) and calls to [screencapture](screenshot.blood), [Vision](recognition.blood), [Carbon hotkeys](hotkeys.blood) and [login services](login.blood). The [Metal shader](Flow.metal) runs on the GPU. The Objective-C files in [tests](tests) and [bench](bench) drive the native controls from outside the application.

<details>
<summary><strong>Development builds, tests and packaging</strong></summary>

The default compiler is `~/.blood/bin/blood`. Override `BLOOD` or `BUNDLE` on the make command line if needed. The app contains a single universal executable. Move the whole bundle to keep the shader, artwork and licenses with it.

If you use the Homebrew link, quit BloodClip and use `make run` to test a local build. `make install` refuses to write through a symbolic link. Set `INSTALLED_APP` to a separate path if you need a development copy.

For a stable local identity across development builds, quit the installed app and use one Apple Development certificate.

```sh
security find-identity -v -p codesigning
make install SIGN_IDENTITY="<Apple Development certificate hash>"
open ~/Applications/BloodClip.app
```

For later updates, quit BloodClip and run `make install`. The Makefile reuses the installed development identity.

`make check` checks and lints all BloodClip sources. Blood 0.0.30 [documents a limitation in the external `objc` package](https://github.com/anomalyco/blood/tree/c28f09053cb2fdabfd3bd6ee6aa8222ad3614309/pkg/objc#readme). Bare `blood check` also checks seven unused helpers in that package and rejects their raw memory access.

`make test` runs the Blood tests, a clipboard round trip in the production executable and a separate AppKit test bundle. It checks layout, tool actions, ruler direction, pins, markup, redaction, undo, text recognition, PNG export and both copy preferences. On a Metal device it checks the pointer trail, image mask and fade.

See the [local benchmark guide](bench/README.md) to compare CPU time, memory, GPU time and app size across builds.

Tests use synthetic images, simulated permission responses and a private clipboard. They do not capture your screen, register global shortcuts, change login items or send anything to a chat. [Offline update tests](updates_tests.blood) simulate providers, progress, failures, cancellation and restart decisions. To also test a live GitHub check, cancellation and retry, run `build/test/BloodClip.app/Contents/MacOS/BloodClip --live-updates` after `make test`. This optional test never installs an update.

The README shows the native editor and an exported image from the synthetic [Leech](https://github.com/cyriltovena/leech) example. To refresh them, inspect `build/editor.png` and `build/move.png` before you copy them to `docs/`.

`make release` tests the app on the build Mac. It checks both architectures, deployment targets, signatures and the extracted bundle. It writes the archive and SHA-256 checksum to `dist/`. To test the extracted app on either architecture, run `BloodClip.app/Contents/MacOS/BloodClip --smoke` from its parent directory.

Keep the Homebrew tarball free of Sparkle and the Transfusion plug-in. For direct updates, follow [Transfusion’s packaging guide](https://github.com/cyriltovena/transfusion/tree/v0.1.0-alpha.11#release-automation-for-direct-apps) on a separate copy. Sign the nested components and app, notarize the app, then create the signed ZIP and appcast. Keep the private key outside the repository.

</details>

## Update or uninstall

Choose **Check for Updates…** from the BloodClip menu or the menu bar. [Transfusion](https://github.com/cyriltovena/transfusion/tree/v0.1.0-alpha.11) checks GitHub for the latest stable release. The window shows the notes as plain text. Close the window to cancel a check. No screenshots, annotations or clipboard data leave your Mac during the check.

A check can retry a temporary GitHub failure once. If the local Homebrew catalog is behind, the updater can fast-forward the clean `cyriltovena/tap` checkout from GitHub. It checks the package and pins again before it offers an install. If an older app cannot see this release, run `brew update` once.

**Install Update** uses Homebrew for a verified cask or formula with a matching update. Direct updates require a separate build with Sparkle. If the install is pinned, unverified or unsupported, **View Release** opens the release on GitHub. BloodClip never changes your Homebrew trust settings.

**Install Updates Automatically** is off by default. Turn it on in Settings or the update window for checks at launch and daily while BloodClip runs. Eligible installs wait until BloodClip is idle. Turn it off to stop future automatic updates. An install already in progress will finish.

Choose **Restart BloodClip** when you are ready. Finish active captures and edits first. Copy or save your shot. If another app replaced your only clipboard copy, copy or save the shot again.

**Update manually.** Save your work and quit BloodClip. Run `brew update`, then use the command for your installation.

- Formula — `brew upgrade cyriltovena/tap/bloodclip`
- Cask — `brew upgrade --cask cyriltovena/tap/cyriltovena-bloodclip`
- Manual download — replace the app at its current location.

**Uninstall.** Turn off **Open at Login**, save your work and quit. Remove the formula link before the formula itself.

```sh
bloodclip --unlink-app && brew uninstall cyriltovena/tap/bloodclip
```

For the cask, use `brew uninstall --cask cyriltovena/tap/cyriltovena-bloodclip`. Move a manual installation to the Trash. You can also remove its Screen Recording entry in System Settings.

## License

[MIT](LICENSE) © 2026 Cyril Tovena. See the [Transfusion license](third-party/transfusion/LICENSE), [Blood license](third-party/blood/LICENSE), [third-party notices](third-party/blood/THIRD-PARTY-NOTICES.md) and [Unicode license](third-party/blood/UNICODE-LICENSE.txt).
