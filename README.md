# Window Drag

<img align="right" src="docs/menu.png" width="326" alt="Window Drag menu with Pause Dragging, Start at Login and Quit">

If the pointer moves but a Mac window stays put, **Window Drag** helps you move it with the same click and drag. Grab an empty part of the title bar and drag as usual. No extra key or shortcut is needed.

The menu bar app works across apps and displays. It gives macOS the first chance to move the window and steps in only if the window stays still.

**[Download Window Drag for macOS](https://github.com/spirosrap/window-drag/releases/latest/download/Window-Drag-macOS.zip)**<br>
[Release notes](https://github.com/spirosrap/window-drag/releases/latest) · [SHA-256 checksum](https://github.com/spirosrap/window-drag/releases/latest/download/Window-Drag-macOS.zip.sha256)

Universal build for Apple silicon and Intel. Targets macOS 13 or later. Tested on Apple silicon with macOS 27.2.1.

<br clear="right">

## Install

1. Unzip **Window-Drag-macOS.zip** and move **Window Drag.app** to **Applications**.
2. Open the app. Look for the four-arrow icon in the menu bar.
3. Choose **Open Privacy Settings…** from that menu. Under **Privacy & Security → Accessibility**, enable **Window Drag**. If it isn't listed, use **+** to add it from Applications. See [Apple’s Accessibility guide](https://support.apple.com/guide/mac-help/allow-accessibility-apps-to-access-your-mac-mh43185/mac).
4. Wait for the menu to show **Active**, then drag a window by a blank area at the top. Select **Start at Login** if you want the helper to run whenever you sign in.

> [!IMPORTANT]
> The downloadable app is signed with a local certificate and has no Apple notarization. macOS may block the first launch. Review [Apple’s guidance on opening downloaded apps](https://support.apple.com/en-us/102445) before deciding whether to proceed. Only grant Accessibility to software you trust.

To verify the download, save the ZIP and its checksum in the same folder. In Terminal, run this command from that folder.

```sh
shasum -a 256 -c Window-Drag-macOS.zip.sha256
```

The expected result is `Window-Drag-macOS.zip: OK`. If it fails, discard the download.

## How it works

Window Drag listens for left-button presses, drags and releases. It uses the macOS Accessibility API to check the role of the item under the pointer and the window’s position. Once the pointer moves four points, the helper gives macOS a brief chance to move or resize the window. If the frame stays unchanged, it moves the window to follow the pointer.

- **Privacy.** The event listener is passive. The app leaves mouse events intact, does not listen for keystrokes, and has no click history, telemetry or network requests. The implementation is in [WindowDrag.swift](WindowDrag.swift).
- **Controls.** Buttons, tabs, text fields, resize edges and clicks with modifier keys are excluded. Use **Pause Dragging** to temporarily disable the helper.
- **Limits.** The helper targets standard movable windows. It skips full-screen windows and modal dialogs. Some apps expose their entire header as a control, leaving no usable drag area. Edge snapping can also differ when the helper moves a window.

## Troubleshooting

If one window still won't move, try a blank spot away from the corners, tabs and buttons. If nothing moves, check that the menu says **Active**. When replacing an older build, quit the old copy first and check the Accessibility entry for the new copy.

To [report a problem](https://github.com/spirosrap/window-drag/issues/new), include your macOS version, the affected app and where you started dragging. Please omit private window contents.

## Build from source

You need a Mac with Xcode or the Command Line Tools and a local code signing identity. The signing certificate stays in your keychain. The tests run without a signing identity.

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
