<p align="center"><img src="docs/icon.png" width="96" alt=""></p>
<h1 align="center">GlideRow</h1>
<p align="center">Hold <strong>⌘</strong> to turn the edges of your MacBook trackpad into brightness and volume sliders and up to 16 shortcut buttons.</p>
<p align="center">
  <a href="https://github.com/Serge-sudo/EdgeKeys/releases/latest/download/GlideRow-macOS-arm64.zip"><strong>Download for Apple silicon</strong></a> ·
  <a href="https://github.com/Serge-sudo/EdgeKeys/releases/latest">Release notes</a> ·
  <a href="https://github.com/Serge-sudo/EdgeKeys/issues/new">Report an issue</a>
</p>
<p align="center">macOS 14 or later · Built-in MacBook trackpad · <a href="LICENSE">MIT license</a></p>

![The GlideRow editor with media controls on top, Mute, Spotlight and Screenshot below, and the side sliders](docs/editor.png)

## Install on a MacBook

1. [Download GlideRow-macOS-arm64.zip](https://github.com/Serge-sudo/EdgeKeys/releases/latest/download/GlideRow-macOS-arm64.zip) and unzip it in Finder.
2. Quit any running copy. **Drag GlideRow.app into Applications before opening it.** Running from Downloads can cause macOS to launch a temporary copy, which makes it harder to authorize the right app.
3. Open **Applications → GlideRow**. Look for a trackpad icon with three sections in the menu bar.

### If Apple cannot verify the app

GlideRow is ad hoc signed and has no Apple notarization. You can [build it yourself](#build-from-source) or [check the download](#updates). A matching checksum confirms the file matches the release. It does not certify that the app is safe.

Only proceed if you trust the source, have verified your download, and the warning says Apple **cannot verify** the developer or check the app for malicious software.

1. Dismiss the warning. Open **Apple menu → System Settings → Privacy & Security**.
2. Scroll to **Security**. Find the message naming **GlideRow**. Click **Open** if shown, then **Open Anyway**. This option is usually available for about an hour after the failed launch.
3. Authenticate if asked, then confirm **Open**. This exception applies to GlideRow alone.

**Stop** if macOS reports that it detected malware, says the app will damage your computer, moves it to the Trash, or reports a damaged app. Leave the block in place and [report the warning](https://github.com/Serge-sudo/EdgeKeys/issues/new). See [Apple’s guide to app security alerts](https://support.apple.com/en-us/102445).

### Enable gestures

Click the GlideRow menu bar icon and choose **Enable**. GlideRow needs permission to send assigned shortcuts and hold the pointer still during edge gestures. Opening the app and granting this permission are separate steps. You can edit the layout with gestures paused.

1. Choose **Open System Settings** in the macOS prompt. If no prompt appears, click **Open Settings** in GlideRow.
2. Under **Privacy & Security**, turn on **GlideRow**. If the app is missing, click **+** and select **Applications → GlideRow.app**. The name of the pane depends on macOS.

   | macOS | Privacy & Security pane |
   | --- | --- |
   | 14 through 26 | Accessibility |
   | 27.0 through 27.2 | Device Control and Data Access |
   | 27.3 and newer | System & App Protection Override |

3. Return to GlideRow. The status should change to **Active** automatically. Hold **⌘ before touching the trackpad**, slide one finger up the right edge, then lift. Release ⌘ for regular trackpad use.

<p align="center">
  <img src="docs/permission.png" width="42%" alt="Waiting for access, with Check Again, Open Settings and Show in Finder">
  &nbsp;
  <img src="docs/menu.png" width="42%" alt="Active menu showing the layout, slider options and Check for Updates">
</p>

Permission to control other apps is powerful. Review the macOS prompt and limit access to what you need. On systems with per-app controls, some shortcuts may be unavailable with limited access. GlideRow does not request Full Disk Access. See [Apple’s accessibility guide](https://support.apple.com/guide/mac-help/mh43185/mac) and [Apple’s changes to app control permissions](https://developer.apple.com/news/?id=oqng0zjk).

### Already enabled but still waiting?

- Click **Check Again**. It checks the running copy without asking for permission again. **Pause** cancels the pending connection.
- Click **Show in Finder** to identify the running copy. If you see **Show Downloads**, quit GlideRow, move the extracted app to Applications in Finder and open it from there.
- If the switch is on for an older build, quit GlideRow. In the privacy pane above, select only the old **GlideRow** entry, click **−**, then **+** and choose the new copy in Applications. Turn it on and reopen the app.
- **Reconnect required** means the pointer filter could not start after approval. Click **Retry** or quit and reopen. **Trackpad unavailable** means GlideRow could not open the built-in device. Check the lid and try again.

## Default layout

| Where | Gesture | Result |
| --- | --- | --- |
| Left edge | Slide up or down | Adjust display brightness |
| Right edge | Slide up or down | Adjust output volume |
| Top row | Tap and lift | Previous, Play / Pause, Next |
| Bottom row | Tap and lift | Mute, Spotlight, Screenshot toolbar |
| Center | Move one finger | Point as usual |

Each slider includes the corners and covers 18% of the trackpad width. Buttons split the space between the sliders evenly. A tap triggers on lift. Dragging out of a button cancels the tap.

Prefer scrolling? Enable **Two-finger Command-scroll**. The half where the gesture starts selects the slider. This takes priority over vertical ⌘-scroll in other apps. You can also swap sides, choose either Command key or restrict gestures to one, and adjust sensitivity in the menu bar panel.

## Make your own buttons

Open **Edit buttons**. Click a button to change it or choose **Add button** beside either row. Each row can have zero to eight buttons.

Choose **Action** for one of 30 built-in presets. Give a button a name and icon, then use the arrows to move it. Disabling a button reserves its space. Deleting it widens the others.

### A shortcut for a new tab

Choose **Shortcut**, click **Record shortcut**, press T, and select ⌘. Holding Command to activate the trackpad is independent of the shortcut you assign. Escape cancels recording.

![Light mode with a New tab button set to Command-T, browser controls above and editing shortcuts below](docs/shortcut.png)

### An app launcher on the bottom row

Choose **Open app** and pick an application. A tap opens it or brings it to the front. This layout keeps media controls at the top and Music, Notes, Mail, and Spotlight at the bottom.

![Dark mode with Notes selected in the Open app editor and four launch buttons on the bottom row](docs/apps.png)

With gestures enabled, try the layout on the trackpad while the editor is open. The preview highlights the zone without executing the action. Choose **Save layout** to apply your changes.

## Updates

**Upgrading from 2.1.x?** [Download GlideRow directly](https://github.com/Serge-sudo/EdgeKeys/releases/latest/download/GlideRow-macOS-arm64.zip) for this first update. Earlier versions look for the previous download name. Quit the old app and move it out of Applications before you put **GlideRow.app** there. Keep only one copy running. Your layout and slider preferences carry over.

For future updates, click **Check for Updates…** at the bottom of the menu bar panel. GlideRow compares the installed version with the latest stable release on GitHub. **Download Update** opens the Mac ZIP in your browser. You can also [browse all releases](https://github.com/Serge-sudo/EdgeKeys/releases).

Unzip the download, choose **Quit** in GlideRow, replace the copy in **Applications**, and reopen it. Your buttons and settings stay on the Mac. macOS may require approval again after an update. If the switch is already on, see [Already enabled but still waiting?](#already-enabled-but-still-waiting).

To verify a release download, save the ZIP and its matching `.sha256` file in the same folder and run this command there.

```sh
shasum -a 256 -c GlideRow-macOS-arm64.zip.sha256
```

## Privacy and compatibility

- Layouts and preferences are stored locally. GlideRow does not record touch histories or log typing. The shortcut recorder listens inside the editor while you are recording.
- Only an explicit update check contacts the GitHub API. The request contains no layout or shortcut data. GlideRow never runs a downloaded update automatically.
- Trackpad input and brightness rely on private macOS frameworks that can change with system updates. External trackpads, external display brightness, and fixed-volume audio outputs are unsupported. Shortcuts depend on the frontmost app, keyboard layout, and system settings.
- Choose **Pause** to suspend gestures, or **Quit** to exit. To uninstall, quit GlideRow, delete the app, and remove its permission in System Settings.

## Build from source

On an Apple silicon Mac with Xcode Command Line Tools installed, run the following commands. The build uses only the macOS SDK and local source files.

```sh
git clone https://github.com/Serge-sudo/EdgeKeys.git GlideRow
cd GlideRow
./build.sh
open -R .build/GlideRow.app
```

Move the selected app to Applications in Finder before granting access. See [Testing and releases](CONTRIBUTING.md) for the hardware checklist and packaging steps.

If GlideRow earns a spot in your menu bar, **star the repository** to help other Mac users find it. For a bug report, include your MacBook model, macOS version, GlideRow version, and the gesture you tried.

## License

[MIT](LICENSE) © 2026 Serge-sudo. The app includes a copy under `Contents/Resources/LICENSE`.
