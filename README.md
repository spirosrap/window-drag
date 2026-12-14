# Window Drag

<img align="right" src="docs/menu.png" width="390" alt="Window Drag menu with Move Confirmations to Working Display and Start at Login enabled">

If the pointer moves but a Mac window stays put, **Window Drag** helps you move it with the same click and drag. Grab an empty part of the title bar and drag as usual. No extra key or shortcut is needed.

The menu bar app works across apps and displays. It gives macOS the first chance to move the window and steps in only if the window stays still. On Macs with multiple displays, it can also [bring confirmation dialogs to the screen you’re using](#move-confirmations-to-your-working-display).

**[Build and install from source with one command](#build-from-source) (recommended)**<br>
[Prebuilt ZIP (alternative)](#prebuilt-zip) · [Release notes](https://github.com/spirosrap/window-drag/releases/latest) · [Reported macOS issue FB25207761](#reported-macos-issue)

For Apple silicon and Intel Macs running macOS 13 or later. Tested on Apple silicon with macOS 27.2.1.

<br clear="right">

## Install and open Window Drag

### Build from source

**Recommended.** Paste this single command into Terminal on a Mac running macOS 13 or later. You don’t need an Apple Developer account, signing certificate or full Xcode installation.

```sh
curl -fsSL https://raw.githubusercontent.com/spirosrap/window-drag/main/install.sh | /bin/zsh -f
```

The command runs the [installer](install.sh) from this repository. It downloads the current source from `main`, runs the tests, compiles for your Mac, installs **Window Drag.app** in `~/Applications` and opens it. You can [inspect the installation step](Scripts/Install.swift) before running it.

- **First build** — If Apple’s [Command Line Tools](https://developer.apple.com/documentation/xcode/installing-the-command-line-tools/) are missing, approve the macOS installer and leave Terminal open. The script waits up to 30 minutes for the tools.
- **First launch** — Approve [Accessibility access](#enable-accessibility) so Window Drag can move windows. Start at Login is optional.
- **Updates** — Run the same command again. It replaces the copy in `~/Applications` after a successful build. Local builds use ad-hoc signing without creating a Keychain certificate. macOS may ask you to approve Accessibility again after a rebuild.

If you prefer to inspect a local checkout first, clone the repository and run `./install.sh` from its root. To compile without installing, run `./build.sh` with `APP_IDENTITY` unset.

### Enable Accessibility

Both installation methods need [Accessibility access](https://support.apple.com/guide/mac-help/allow-accessibility-apps-to-access-your-mac-mh43185/mac) so Window Drag can reposition windows in other apps. Only grant this permission to software you trust.

1. Look for the **four-arrow icon** in the menu bar. Window Drag has no main window.
2. Choose **Open Privacy Settings…** and enable **Window Drag** under **Privacy & Security → Accessibility**. If it’s missing, click **+** and select the app in `~/Applications` for a source install or **Applications** for a ZIP install.
3. When the menu shows **Active**, drag a blank area near the top of a window. **Start at Login** is optional.

## Move confirmations to your working display

If Finder stops responding to ⌘W, it may be waiting for you to answer a confirmation on another screen. For example, an **Empty Trash** alert can appear on a remote display while the Finder window you’re using stays on your Mac.

In **Window Drag 1.3.0** or later, click the four-arrow menu bar icon and turn on **Move Confirmations to Working Display**. This option is **off by default**. Window Drag remembers your choice.

- New, movable confirmations appear in the center of the local display under your pointer if they opened on a different screen.
- If your pointer is on a remote display, Window Drag tries the local display containing the app’s main window, then the first local display. It treats a screen as remote when its name contains `Remote Display`. Other names may be treated as local.
- Window Drag moves only standalone confirmation dialogs that the app lets Accessibility reposition. It leaves attached sheets and regular windows in place. It never reads the message, presses a button or answers for you.

**Pause Dragging** leaves this feature running. To stop moving confirmations, uncheck **Move Confirmations to Working Display**. Quitting Window Drag stops both features.

## Prebuilt ZIP

If you prefer a download, the prebuilt ZIP contains a universal app for Apple silicon and Intel. Version 1.3.0 is signed with a local certificate and has no Apple notarization.

1. Download [**Window-Drag-macOS.zip**](https://github.com/spirosrap/window-drag/releases/latest/download/Window-Drag-macOS.zip) and its [SHA-256 checksum](https://github.com/spirosrap/window-drag/releases/latest/download/Window-Drag-macOS.zip.sha256). See [Verify the ZIP](#verify-the-zip) below.
2. If you’re updating, quit Window Drag first. Double-click the ZIP, move **Window Drag.app** to **Applications**, then open it.
3. If macOS blocks the launch, see [First launch](#first-launch). Once the app opens, [enable Accessibility](#enable-accessibility).

### Verify the ZIP

Save the checksum file beside the ZIP. In Terminal, run this command from that folder.

```sh
shasum -a 256 -c Window-Drag-macOS.zip.sha256
```

The expected result is `Window-Drag-macOS.zip: OK`. If it fails, discard the download. A match checks that your file agrees with the published checksum. It does not establish that the software is safe.

### First launch

macOS checks the downloaded app itself. It may block the first launch if it cannot verify the developer or check the app for malicious software.

If you trust the source and have verified the download, you can use [Apple’s exception for this app](https://support.apple.com/en-us/102445).

1. Dismiss the verification alert and open **System Settings → Privacy & Security**.
2. Scroll to **Security**, find the message for **Window Drag** and click **Open Anyway**. Confirm when prompted. [The button appears for about an hour](https://support.apple.com/en-gb/guide/mac-help/mh40617/mac) after an attempted launch.
3. Return to the four-arrow menu to set up Accessibility. On a managed Mac, your administrator may restrict the **Open Anyway** option.

**Stop if macOS says the app is damaged, will damage your computer, or contains malware.** Those warnings are different from an unverified developer alert.

## Reported macOS issue

The author of [Warp issue #16508](https://github.com/warpdotdev/warp/issues/16508) reported intermittent title-bar dragging failures on macOS 27.2 beta 4 and [filed Apple Feedback **FB25207761**](https://github.com/warpdotdev/warp/issues/16508#issuecomment-6206128720).

On macOS 27.2.1, we reproduced the problem in ChatGPT and Grok Bot while Safari still moved normally. A [separate report on macOS 27.2.1](https://github.com/anthropics/claude-code/issues/102613#issuecomment-6897892002) shows the same WindowServer message we saw during failed drags.

```text
no client initiated window drag trait gesture to activate for mouse
```

Window Drag works around this behavior by moving the window through Accessibility when the normal drag fails.

## How it works

Window Drag listens for left-button presses, drags and releases. It uses the macOS Accessibility API to check the role of the item under the pointer and the window’s position. Once the pointer moves four points, the helper gives macOS a brief chance to move or resize the window. If the frame stays unchanged, it moves the window to follow the pointer.

- **Privacy.** The event listener is passive. The app leaves mouse events intact, does not listen for keystrokes, and has no click history, telemetry or network requests. See [WindowDrag.swift](WindowDrag.swift) for mouse handling and [DialogRouter.swift](DialogRouter.swift) for the optional window notifications used to move confirmations.
- **Controls.** Buttons, tabs, text fields, resize edges and clicks with modifier keys are excluded. Use **Pause Dragging** to temporarily turn off the drag workaround.
- **Dragging limits.** The drag workaround targets standard movable windows. It skips full-screen windows and modal dialogs. Some apps expose their entire header as a control, leaving no usable drag area. Edge snapping can also differ when the helper moves a window.

## Troubleshooting

If one window still won't move, try a blank spot away from the corners, tabs and buttons. If nothing moves, check that the menu says **Active**. When replacing an older build, quit the old copy first and check the Accessibility entry for the new copy.

To [report a problem](https://github.com/spirosrap/window-drag/issues/new), include your macOS version, the affected app and where you started dragging. Please omit private window contents.

## Development and release builds

Run `./test.sh` for the window, gesture and dialog placement tests. Run `./Tests/install.sh` to check installation, updates and file conflicts in a temporary home folder.

For a universal release build, set `APP_IDENTITY` to the name or fingerprint of a signing identity from `security find-identity -v -p codesigning`. Run `./package.sh` to test, sign and verify both architectures and generate the ZIP and its SHA-256 file in `.build/`. This step is only for packaging a release.

## Uninstall

Uncheck **Start at Login**, choose **Quit Window Drag**, then move the app to the Trash. Remove its entry from **Privacy & Security → Accessibility** if it remains listed.
