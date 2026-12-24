# Testing and releases

GlideRow is a macOS menu bar app. The Swift sources live in `Sources/`, along with the Objective-C bridge to the built-in trackpad. `Tools/Icon.swift` generates the icon. No third-party packages are required.

## Run the tests

From the project directory on an Apple silicon Mac with Xcode Command Line Tools, run `./build.sh`. It runs the checks before creating and ad hoc signing `.build/GlideRow.app`.

| Test | Coverage |
| --- | --- |
| GestureTests | Touch sequences, buttons, cancellation, slider movement and scrolling |
| ShortcutTests | Keyboard events constructed without posting them |
| UpdateTests | Version comparisons, expected release URLs, missing assets, rate limits and offline errors using local fixtures |
| BridgeTests | Decoding synthetic contacts, including lift and invalid samples |
| EditorTests | Editing, preview, save, cancel, and preference migration |
| GestureAccessTests | Previously granted access, delayed approval, recovery without prompting, app location, revoked permissions, sleep and bounded connection retries |

Run `.build/bridge-tests --probe` on a MacBook to check for the built-in device without starting a touch stream. This optional hardware probe is excluded from CI.

## Check on a MacBook

1. Quit any running copy and open the installed app in Applications. Click **Enable** once. Verify that GlideRow never opens a second Settings window on its own. Grant access, check that **Active** appears, and confirm that **Check Again** never prompts. Try returning to the app after a long delay and after sleep. Verify **Pause** cancels any pending connection.
2. Enable gestures. Hold Command before touching the trackpad. Test both sliders, top and bottom taps, drag cancellation, normal center pointing, and release of Command.
3. Swap sides and try two-finger Command-scroll. Check that ordinary scrolling works after releasing Command.
4. In the editor, preview a harmless shortcut, verify that it does nothing during preview, then save and try it in a suitable app. Check Cancel, Pause, and Quit.
5. Reopen the app and confirm the layout. When testing an upgrade, repeat with an existing layout saved by the previous release. Check sleep and wake.
6. Once a stable release is available, test **Check for Updates…** from that version and from an older version that supports updates. Verify both the release page and the download.

When reporting a problem, include the macOS version, MacBook model, GlideRow version, expected behavior, and steps to reproduce it. Remove private information from screenshots and logs.

## Package a release

1. Set `CFBundleShortVersionString` to a new numeric version such as `2.2.1` and increment `CFBundleVersion` in `Info.plist`. Keep the bundle identifier unchanged so the app can read saved layouts.
2. Add the matching notes in `docs/releases/v2.2.1.md`. Check the README and screenshots against the new behavior.
3. Run `./scripts/package.sh` on Apple silicon. It tests, builds, signs, checks the extracted app, and writes `dist/GlideRow-macOS-arm64.zip` and a matching `.sha256` file. Keep the ZIP name stable for the in-app updater.
4. Review the changes and merge to `main`. Pull requests and ordinary pushes to `main` run the packaging checks without publishing.
5. In GitHub, choose **Actions → Build and release → Run workflow** and select **main**. Alternatively, push to `main` with an exact one-line commit message matching the new version, such as `Release GlideRow v2.2.1`. Either method builds and tests the app, tags the tested commit, publishes the ZIP and checksum with the matching notes, and verifies the downloaded files. The workflow refuses to reuse an existing tag.
6. Verify the release assets, checksum and README download link. Check for updates from an older installation and confirm that settings survive replacement.

Use a new version and tag for each release. A checksum corresponds only to the ZIP from the same build. Keep signing credentials, build products, and personal preferences out of the repository.
