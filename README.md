# Bloodshot

**Show the fix in a screenshot. Keep the instructions editable.**

Bloodshot is a native screenshot editor for Apple silicon Macs with macOS 15 or later. Capture an area, move a control or mark a gap, then paste the annotated image and its instructions into a chat. Everything runs on your Mac. Bloodshot uses no account, cloud service or AI model.

![The Bloodshot editor with a sample Leech window, a gap marked 21 → 44 px, a 50 px ruler and a numbered pin](docs/bloodshot.png)

The editor above shows a synthetic image. The ruler measures a **21 px** gap. The target is **44 px**. The note below the image goes into the prompt. The exported PNG keeps the ruler and pin.

## Install

### Homebrew

```sh
brew install cyriltovena/tap/bloodshot
bloodshot
```

The formula installs the complete app and a launcher. Run `bloodshot --version` to check the version. To find the app in Finder, run this command.

```sh
open -R "$(brew --prefix cyriltovena/tap/bloodshot)/libexec/Bloodshot.app"
```

### Manual install

Download `bloodshot-0.1.0-macos-arm64.tar.gz` and its `.sha256` file from **Releases**. Open Terminal in the download folder. Verify the archive before you extract it.

```sh
shasum -a 256 -c bloodshot-0.1.0-macos-arm64.tar.gz.sha256 &&
  tar -xzf bloodshot-0.1.0-macos-arm64.tar.gz
```

Move `Bloodshot.app` from the extracted folder to **Applications**. Open the app from there.

The release uses an ad hoc signature and has no Apple notarization. macOS can ask for approval or block the first launch. Check the source and checksum before you follow [Apple’s instructions for opening downloaded apps](https://support.apple.com/en-us/102445).

## Capture

Choose a capture mode from the welcome screen, the **File** menu or the eye in the menu bar. In the editor, click the viewfinder for an area. Use the arrow beside it for the other modes.

| Shortcut | Action |
| --- | --- |
| ⇧⌘1 | Capture the main display |
| ⇧⌘2 | Drag to capture an area |
| ⇧⌘3 | Click to capture a window |
| ⌃⌥⌘P | Copy the current prompt from any app |

Press **Space** to switch between area and window selection. Press **Escape** to cancel. Bloodshot opens the editor near the selection. You can also open a file (⌘O), drop an image or paste one (⌘V).

Use **Bloodshot → Settings** (⌘,) to change or disable each shortcut. If macOS or another app owns a shortcut, Bloodshot marks it unavailable. This can happen with ⇧⌘3. Choose a free combination or change the conflict in **System Settings → Keyboard → Keyboard Shortcuts → Screenshots**.

Close the editor (⌘W) to keep the current image, prompt and shortcuts in the menu bar. Choose **Show Editor** to return. **Open at Login** is optional. Enable it from the welcome screen, the eye menu or Settings. At login, Bloodshot waits until you need the editor before it creates the window.

### Screen Recording permission

The first capture asks macOS for screen access if the app needs it. File import, drag and drop, and paste work without this permission. Bloodshot takes still screenshots and does not record audio.

If macOS denies the request, Bloodshot shows a small setup guide. You can also open it from **Bloodshot → Settings → Set Up Access**. Choose **Open System Settings** to go to **Privacy & Security → Screen & System Audio Recording**. See [Apple’s screen access guide](https://support.apple.com/guide/mac-help/control-access-screen-system-audio-recording-mchld6aa7d23/mac).

If Bloodshot already appears enabled, the entry can refer to an older build. This can happen after an ad hoc update or a switch between installations.

1. Remove the old Bloodshot entry if the switch is on but capture still fails.
2. Drag the **Bloodshot.app** card from the guide into the list. You can also use **Show in Finder** and the **+** button.
3. Turn on Bloodshot. The guide checks access every two seconds until it shows **Allowed** or you close it.
4. If the guide asks for a restart, save your edits first. Quit and reopen Bloodshot.

Bloodshot checks access on each capture. It never resets permissions. The guide checks permission without taking a screenshot. After setup, use your shortcut to capture when you are ready.

## Annotate

Choose a tool or press its letter when the canvas has focus. Use ⌘Z to undo and ⇧⌘Z to redo.

- **Move (M)** selects a region. Drag inside it to show the proposed position. Shift locks the axis. The arrow keys move the selection by one pixel, or ten with Shift. Stripes show the vacated area. **Reset Move** clears the proposal. Each image supports one move.
- **Spacing (S)** measures the gap under the pointer. Click to pin it. Double-click to enter a target. Drag for a manual ruler on shadows or gradients. Use an arrow key to lock the axis. Repeat to restore automatic detection. Switch from pixels to points for a 2× image. Prompt coordinates always use source pixels.
- **AI pin (P)** puts a number on the image and the instruction in the prompt. **Text (T)** adds a visible label with left, center or right alignment. Click a pin or label with its tool to edit it in place. Shift-Return adds a line. Return applies the change. Escape cancels it.
- **Arrow (A)**, **Box (B)** and **Highlight (H)** add markup. **OCR (O)** copies text from a region with Apple’s on-device Vision framework. **Color (I)** copies a pixel’s hex value.
- **Redact (R)** covers source pixels with opaque black in both versions. Check your labels and prompt for sensitive text before sharing. **Crop (C)** flattens regular markup and clears pins, measurements and the proposed move.

### Paste into a chat

Use **Preview** (⌘P) to inspect the image and prompt separately. **Copy Both** (⌘Return) puts PNG data and plain text on one local clipboard item. A move adds an original and proposed comparison. Bloodshot never draws the prompt on the PNG.

Paste with ⌘V. The destination app chooses which formats to read. **If only the image appears, press ⌃⌥⌘P and paste again with ⌘V.** The text stays editable. If only text appears, choose **Copy Image** from the eye menu and paste again. Bloodshot never sends a message or changes the clipboard on a timer.

In the editor, **Copy Prompt** uses ⇧⌘C and **Copy Image** uses ⌥⌘C. ⌘C also copies the image when the canvas has focus. **Save PNG** (⌘S) lets you omit the original when you propose a move.

### Motion and privacy

All five effects start enabled. In **Settings**, adjust the capture transition, screen glow, border pulse, eye animation and pointer trail. Choose **Slow**, **Normal** or **Fast**. **Preview** shows the effects without a capture. The welcome screen has waves. After a capture, the trail follows the pointer outside the image. Turn off **Animations** in the eye menu to stop all effects. Bloodshot respects **Reduce Motion**.

Bloodshot removes its private temporary capture folder when the macOS screenshot tool exits. It keeps one session in memory, including undo history. Closing the editor releases the ruler buffer and preview. Save important images and copy the prompt before you quit (⌘Q).

## Build from source

Use an Apple silicon Mac, Xcode Command Line Tools and [Blood](https://github.com/anomalyco/blood) **0.0.20**. Blood supplies the geometry, pixel analysis and move descriptions as a static library. Objective-C hosts the AppKit editor. Metal renders the optional pointer effects.

```sh
make test
make run
```

The defaults are `BLOOD=~/.blood/bin/blood` and `BUNDLE=build/Bloodshot.app`. Override either variable on the command line if needed.

For repeated local builds, use one Apple Development identity. Quit the installed app first.

```sh
security find-identity -v -p codesigning
make install SIGN_IDENTITY="<Apple Development certificate hash>"
open ~/Applications/Bloodshot.app
```

For later updates, quit Bloodshot and run `make install`. The Makefile reuses the installed development identity.

### Tests and release

`make test` runs the Blood tests and an AppKit smoke test with synthetic images. It checks capture and permission decisions, menus, window placement, markup, redaction, undo, local text recognition, PNG export and clipboard formats. On a Metal device it checks the pointer trail, image mask and fade. The tests use a private clipboard and simulated permission responses. They do not capture your screen, register shortcuts, change login items or verify a receiving app.

The native tests save sample views in `build/welcome.png`, `build/editor.png` and `build/text.png`. To refresh the README screenshot, inspect the editor sample and copy it to `docs/bloodshot.png`.

`make release` builds and tests a separate arm64 app. It verifies the deployment target, signature and extracted bundle. It writes the versioned archive and SHA-256 checksum to `dist/`. It does not install or publish the app.

## Update or uninstall

For a Homebrew update, quit Bloodshot and run `brew update` followed by `brew upgrade cyriltovena/tap/bloodshot`. For a manual update, replace the app at its current location.

To uninstall, turn off **Open at Login**, save your work and quit. Run `brew uninstall cyriltovena/tap/bloodshot` for Homebrew. For a manual or development install, move the app to the Trash. You can remove the Bloodshot entry from Screen Recording in System Settings.

## License

[MIT](LICENSE) © 2026 Cyril Tovena. The app includes the [Blood license](third-party/blood/LICENSE), [third-party notices](third-party/blood/THIRD-PARTY-NOTICES.md) and [Unicode license](third-party/blood/UNICODE-LICENSE.txt).
