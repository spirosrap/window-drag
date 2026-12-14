# Window Drag

<img align="right" src="docs/menu.png" width="326" alt="Window Drag menu with Pause Dragging, Start at Login and Quit">

If the pointer moves but a Mac window stays put, **Window Drag** helps you move it with the same click and drag. Grab an empty part of the title bar and drag as usual. No extra key or shortcut is needed.

The menu bar app works across apps and displays. It gives macOS the first chance to move the window and steps in only if the window stays still.

**[Download Window Drag for macOS](https://github.com/spirosrap/window-drag/releases/latest/download/Window-Drag-macOS.zip)**<br>
[Release notes](https://github.com/spirosrap/window-drag/releases/latest) · [SHA-256 checksum](https://github.com/spirosrap/window-drag/releases/latest/download/Window-Drag-macOS.zip.sha256)

Universal build for Apple silicon and Intel. Targets macOS 13 or later. Tested on Apple silicon with macOS 27.2.1.

<br clear="right">

## Reported macOS issue

The author of [Warp issue #16508](https://github.com/warpdotdev/warp/issues/16508) reported intermittent title-bar dragging failures on macOS 27.2 beta 4 and [filed Apple Feedback **FB25207761**](https://github.com/warpdotdev/warp/issues/16508#issuecomment-6206128720).

On macOS 27.2.1, we reproduced the problem in ChatGPT and Grok Bot while Safari still moved normally. A [separate report on macOS 27.2.1](https://github.com/anthropics/claude-code/issues/102613#issuecomment-6897892002) shows the same WindowServer message we saw during failed drags.

```text
no client initiated window drag trait gesture to activate for mouse
```

Window Drag works around this behavior by moving the window through Accessibility when the normal drag fails.

## Install and open Window Drag

You can use the prebuilt ZIP without Xcode or an Apple Developer account.

1. Download [**Window-Drag-macOS.zip**](https://github.com/spirosrap/window-drag/releases/latest/download/Window-Drag-macOS.zip). For an integrity check, see [Verify the ZIP](#verify-the-zip).
2. Double-click the ZIP, move **Window Drag.app** to **Applications**, then open it.
3. If your Mac asks whether you want to open an app downloaded from the internet, choose **Open** if you trust the download. If macOS blocks the launch, see [First launch](#first-launch) below.
4. Look for the **four-arrow icon** in the menu bar. Window Drag has no main window. Choose **Open Privacy Settings…** and enable **Window Drag** under **Privacy & Security → Accessibility**. If it’s missing, click **+** and select the app in **Applications**.
5. When the menu shows **Active**, drag a blank area near the top of a window. **Start at Login** is optional.

[Accessibility access](https://support.apple.com/guide/mac-help/allow-accessibility-apps-to-access-your-mac-mh43185/mac) lets Window Drag reposition windows in other apps. This is a separate permission from opening the app. Only grant it to software you trust.

### First launch

Version 1.2.1 uses a local signing certificate and has no Apple notarization. The source is public, but macOS checks the downloaded app itself. If macOS says it cannot verify the developer or check the app for malicious software, it may block the first launch.

If you trust the source and have verified the download, you can use [Apple’s exception for this app](https://support.apple.com/en-us/102445).

1. Dismiss the verification alert and open **System Settings → Privacy & Security**.
2. Scroll to **Security**, find the message for **Window Drag** and click **Open Anyway**. Confirm when prompted. [The button appears for about an hour](https://support.apple.com/en-gb/guide/mac-help/mh40617/mac) after an attempted launch.
3. Return to the four-arrow menu to set up Accessibility. On a managed Mac, your administrator may restrict the **Open Anyway** option.

**Stop if macOS says the app is damaged, will damage your computer, or contains malware.** Those warnings are different from an unverified developer alert.

### Verify the ZIP

Save the [checksum file](https://github.com/spirosrap/window-drag/releases/latest/download/Window-Drag-macOS.zip.sha256) beside the ZIP. In Terminal, run this command from that folder.

```sh
shasum -a 256 -c Window-Drag-macOS.zip.sha256
```

The expected result is `Window-Drag-macOS.zip: OK`. If it fails, discard the download. A match checks that your file agrees with the published checksum. It does not establish that the software is safe.

## How it works

Window Drag listens for left-button presses, drags and releases. It uses the macOS Accessibility API to check the role of the item under the pointer and the window’s position. Once the pointer moves four points, the helper gives macOS a brief chance to move or resize the window. If the frame stays unchanged, it moves the window to follow the pointer.

- **Privacy.** The event listener is passive. The app leaves mouse events intact, does not listen for keystrokes, and has no click history, telemetry or network requests. The implementation is in [WindowDrag.swift](WindowDrag.swift).
- **Controls.** Buttons, tabs, text fields, resize edges and clicks with modifier keys are excluded. Use **Pause Dragging** to temporarily disable the helper.
- **Limits.** The helper targets standard movable windows. It skips full-screen windows and modal dialogs. Some apps expose their entire header as a control, leaving no usable drag area. Edge snapping can also differ when the helper moves a window.

## Troubleshooting

If one window still won't move, try a blank spot away from the corners, tabs and buttons. If nothing moves, check that the menu says **Active**. When replacing an older build, quit the old copy first and check the Accessibility entry for the new copy.

To [report a problem](https://github.com/spirosrap/window-drag/issues/new), include your macOS version, the affected app and where you started dragging. Please omit private window contents.

## Build from source

You need a Mac with Xcode or the Command Line Tools and a local code signing identity. Your private signing key stays in your keychain. The tests run without a signing identity.

```sh
git clone https://github.com/spirosrap/window-drag.git
cd window-drag
./test.sh
security find-identity -v -p codesigning
```

Set `APP_IDENTITY` to an identity name or fingerprint from that list. The build creates a universal app at `.build/Window Drag.app`.

```sh
export APP_IDENTITY="your signing identity"
./build.sh
```

Run `./package.sh` to test, build, verify both architectures and generate the ZIP and its SHA-256 file in `.build/`.

## Uninstall

Uncheck **Start at Login**, choose **Quit Window Drag**, then move the app to the Trash. Remove its entry from **Privacy & Security → Accessibility** if it remains listed.
