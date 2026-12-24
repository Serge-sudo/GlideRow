<p align="center"><img src="docs/icon.png" width="96" alt=""></p>
<h1 align="center">EdgeKeys</h1>
<p align="center">Hold <strong>⌘</strong> to turn the edges of your MacBook trackpad into brightness and volume sliders and up to 16 shortcut buttons.</p>
<p align="center">
  <a href="https://github.com/Serge-sudo/EdgeKeys/releases/latest/download/EdgeKeys-macOS-arm64.zip"><strong>Download for Apple silicon</strong></a> ·
  <a href="https://github.com/Serge-sudo/EdgeKeys/releases/latest">Release notes</a> ·
  <a href="https://github.com/Serge-sudo/EdgeKeys/issues/new">Report an issue</a>
</p>
<p align="center">macOS 14 or later · Built-in MacBook trackpad · Swift and SwiftUI</p>

![The EdgeKeys editor with media controls on top, Mute, Spotlight and Screenshot below, and the side sliders](docs/editor.png)

## Get started

1. Download **EdgeKeys-macOS-arm64.zip**, unzip it, and drag **EdgeKeys.app** into **Applications**. Open it. The build is ad hoc signed and has no Apple notarization. If macOS blocks it, you can [build from source](#build-from-source).
2. Click the three-section trackpad icon in the menu bar. Choose **Enable** and follow the prompt in **System Settings → Privacy & Security**. EdgeKeys needs Accessibility access to send shortcuts and hold the pointer still during edge gestures. You can edit the layout before granting access.
3. Hold **⌘ before touching the trackpad**. Slide one finger up the right edge to raise the volume, then lift it. Release ⌘ to return to ordinary trackpad use.

## Default layout

| Where | Gesture | Result |
| --- | --- | --- |
| Left edge | Slide up or down | Adjust display brightness |
| Right edge | Slide up or down | Adjust output volume |
| Top row | Tap and lift | Previous, Play / Pause, Next |
| Bottom row | Tap and lift | Mute, Spotlight, Screenshot toolbar |
| Center | Move one finger | Point as usual |

Each slider includes the corners and covers 18% of the trackpad width. Buttons split the space between the sliders evenly. A tap triggers on lift. Dragging out of a button cancels the tap.

Prefer scrolling? Enable **Two-finger Command-scroll**. The half where the gesture starts selects the slider. This takes priority over vertical ⌘-scroll in other apps. You can also swap sides, choose either Command key or restrict gestures to one, and adjust sensitivity in the [menu bar panel](docs/menu.png).

## Make your own buttons

Open **Edit buttons**. Click a button to change it or choose **Add button** beside either row. Each row can have zero to eight buttons.

- **Action** offers 30 presets for media, editing, navigation, and system controls.
- **Shortcut** records a key or combination. For a New Tab button, record T and select ⌘. The activation key is independent of the shortcut. Escape cancels recording.
- **Open app** launches a chosen application or brings its window forward. Select it again if you move the app.

Give each button a name and icon. Use the arrows to reorder it or move it between rows. Disabling a button reserves its space. Deleting it widens the others.

With gestures enabled, try the layout on the trackpad while the editor is open. The preview highlights the zone without executing the action. Choose **Save layout** to apply your changes.

## Updates

Starting with version 2.1.0, click **Check for Updates…** at the bottom of the menu bar panel. EdgeKeys compares the installed version with the latest stable release on GitHub. **Download Update** opens the Mac ZIP in your browser. You can also [browse all releases](https://github.com/Serge-sudo/EdgeKeys).

Unzip the download, choose **Quit** in EdgeKeys, replace the copy in **Applications**, and reopen it. Your buttons and settings stay on the Mac. If gestures stop working after an update, reselect the current copy in **Privacy & Security** and reopen EdgeKeys.

To verify a release download, save the ZIP and its matching `.sha256` file in the same folder and run this command there.

```sh
shasum -a 256 -c EdgeKeys-macOS-arm64.zip.sha256
```

## Privacy and compatibility

- Layouts and preferences are stored locally. EdgeKeys does not record touch histories or log typing. The shortcut recorder listens inside the editor while you are recording.
- Only an explicit update check contacts the GitHub API. The request contains no layout or shortcut data. EdgeKeys never runs a downloaded update automatically.
- Trackpad input and brightness rely on private macOS frameworks that can change with system updates. External trackpads, external display brightness, and fixed-volume audio outputs are unsupported. Shortcuts depend on the frontmost app, keyboard layout, and system settings.
- Choose **Pause** to suspend gestures, or **Quit** to exit. To uninstall, quit EdgeKeys, delete the app, and remove its permission in System Settings.

## Build from source

On an Apple silicon Mac with Xcode Command Line Tools installed, run the following commands. The build uses only the macOS SDK and local source files.

```sh
git clone https://github.com/Serge-sudo/EdgeKeys.git
cd EdgeKeys
./build.sh
open .build/EdgeKeys.app
```

See [Testing and releases](CONTRIBUTING.md) for the hardware checklist and packaging steps.

If EdgeKeys earns a spot in your menu bar, **star the repository** to help other Mac users find it. For a bug report, include your MacBook model, macOS version, EdgeKeys version, and the gesture you tried.
