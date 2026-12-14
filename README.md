# Window Drag

<img align="right" src="docs/menu.png" width="326" alt="Window Drag menu with Pause Dragging, Start at Login and Quit">

If the pointer moves but a Mac window stays put, **Window Drag** helps you move it with the same click and drag. Grab an empty part of the title bar and drag as usual. No extra key or shortcut is needed.

The menu bar app works across apps and displays. It gives macOS the first chance to move the window and steps in only if the window stays still.

**[Build from source](#build-from-source) (recommended)**<br>
[Prebuilt ZIP (alternative)](#prebuilt-zip) · [Release notes](https://github.com/spirosrap/window-drag/releases/latest) · [Reported macOS issue FB25207761](#reported-macos-issue)

Universal build for Apple silicon and Intel. Targets macOS 13 or later. Tested on Apple silicon with macOS 27.2.1.

<br clear="right">

## Install and open Window Drag

### Build from source

We recommend compiling Window Drag on your Mac so you can review the code and sign the app yourself before granting it Accessibility access.

You’ll need Xcode or the Command Line Tools and a local code signing identity. You can use a free Personal Team in Xcode for a local build.

**1. Get the source and run the tests**

```sh
git clone https://github.com/spirosrap/window-drag.git
cd window-drag
./test.sh
```

**2. Find a signing identity**

```sh
security find-identity -v -p codesigning
```

If the list is empty, open **Xcode → Settings → Accounts**, select your Apple Account and team, then choose **Manage Certificates → + → Apple Development**. [Apple’s signing guide](https://developer.apple.com/documentation/xcode/sharing-your-teams-signing-certificates) explains how to create an identity. Run the command again to see it.

**3. Build and install**

Replace `your signing identity` with the name or fingerprint from the list. Keep the quotes around the name.

```sh
export APP_IDENTITY="your signing identity"
./build.sh
open -R ".build/Window Drag.app"
```

The last command reveals the built app in Finder. Drag **Window Drag.app** to **Applications**, open it, then follow the [Accessibility setup](#enable-accessibility) below.

### Enable Accessibility

Both installation methods need [Accessibility access](https://support.apple.com/guide/mac-help/allow-accessibility-apps-to-access-your-mac-mh43185/mac) so Window Drag can reposition windows in other apps. Only grant this permission to software you trust.

1. Look for the **four-arrow icon** in the menu bar. Window Drag has no main window.
2. Choose **Open Privacy Settings…** and enable **Window Drag** under **Privacy & Security → Accessibility**. If it’s missing, click **+** and select the app in **Applications**.
3. When the menu shows **Active**, drag a blank area near the top of a window. **Start at Login** is optional.

## Prebuilt ZIP

As an alternative to compiling, you can install the prebuilt app without Xcode or a signing identity. Version 1.2.1 is signed with a local certificate and has no Apple notarization.

1. Download [**Window-Drag-macOS.zip**](https://github.com/spirosrap/window-drag/releases/latest/download/Window-Drag-macOS.zip) and its [SHA-256 checksum](https://github.com/spirosrap/window-drag/releases/latest/download/Window-Drag-macOS.zip.sha256). See [Verify the ZIP](#verify-the-zip) below.
2. Double-click the ZIP, move **Window Drag.app** to **Applications**, then open it.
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

- **Privacy.** The event listener is passive. The app leaves mouse events intact, does not listen for keystrokes, and has no click history, telemetry or network requests. The implementation is in [WindowDrag.swift](WindowDrag.swift).
- **Controls.** Buttons, tabs, text fields, resize edges and clicks with modifier keys are excluded. Use **Pause Dragging** to temporarily disable the helper.
- **Limits.** The helper targets standard movable windows. It skips full-screen windows and modal dialogs. Some apps expose their entire header as a control, leaving no usable drag area. Edge snapping can also differ when the helper moves a window.

## Troubleshooting

If one window still won't move, try a blank spot away from the corners, tabs and buttons. If nothing moves, check that the menu says **Active**. When replacing an older build, quit the old copy first and check the Accessibility entry for the new copy.

To [report a problem](https://github.com/spirosrap/window-drag/issues/new), include your macOS version, the affected app and where you started dragging. Please omit private window contents.

## Package a build

With `APP_IDENTITY` set, run `./package.sh` to test, build, verify both architectures and generate the ZIP and its SHA-256 file in `.build/`.

## Uninstall

Uncheck **Start at Login**, choose **Quit Window Drag**, then move the app to the Trash. Remove its entry from **Privacy & Security → Accessibility** if it remains listed.
