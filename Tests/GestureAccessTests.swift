import Foundation

// No real privacy requests, input streams, desktop settings, or saved preferences.
private final class MemoryPreferences: UserDefaults {
    var enabled = false
    override func data(forKey key: String) -> Data? { nil }
    override func bool(forKey key: String) -> Bool { key == "enabled" && enabled }
    override func set(_ value: Bool, forKey key: String) {
        precondition(key == "enabled")
        enabled = value
    }
}

private final class FakeMac {
    let preferences = MemoryPreferences()
    var trusted = false
    var prompts = 0
    var settings = 0
    var starts = 0
    var running = false
    var failure: Trackpad.Failure?

    func launch(_ location: GestureAccess.Location = .installed) -> AppState {
        let access = GestureAccess(
            isTrusted: { self.trusted },
            request: { self.prompts += 1 },
            openSettings: { self.settings += 1 },
            start: { _ in
                precondition(self.trusted && !self.running)
                self.starts += 1
                if let failure = self.failure { throw failure }
                self.running = true
            },
            stop: { _ in self.running = false },
            location: location
        )
        let state = AppState(preferences: preferences, access: access)
        state.restore()
        return state
    }
}

@main
struct GestureAccessTests {
    static func promptAndRestore() {
        let mac = FakeMac()
        let app = mac.launch()
        precondition(app.status == .paused && mac.prompts == 0)
        app.enable()
        precondition(app.status == .permission && mac.prompts == 1 && mac.settings == 0)
        app.enable()
        precondition(app.gestureButtonTitle == "Check Again")
        app.performGestureButton()
        precondition(app.checkedManually && mac.settings == 0 && mac.prompts == 1)
        app.openSettings()
        precondition(mac.prompts == 1 && mac.settings == 1 && mac.starts == 0)
        app.stop()
        let reopened = mac.launch()
        precondition(reopened.status == .permission && mac.preferences.enabled)
        for _ in 0..<150 { reopened.recheckAccess() }
        precondition(mac.starts == 0 && mac.prompts == 1 && mac.settings == 1)
        // If permission arrives before the click, skip the trip to Settings.
        mac.trusted = true
        reopened.openSettings()
        precondition(reopened.status == .ready && !reopened.checkedManually)
        precondition(mac.starts == 1 && mac.prompts == 1 && mac.settings == 1)
        reopened.stop()
        let restored = mac.launch()
        precondition(restored.status == .ready && mac.starts == 2 && mac.prompts == 1)
        restored.pause()
        precondition(!mac.preferences.enabled && !mac.running && mac.launch().status == .paused)
    }

    static func revocationAndSleep() {
        let mac = FakeMac()
        mac.trusted = true
        let app = mac.launch()
        app.enable()
        app.enable()
        app.recheckAccess()
        precondition(app.status == .ready && mac.starts == 1 && mac.prompts == 0)
        mac.trusted = false
        app.recheckAccess()
        precondition(app.status == .permission && !mac.running)
        app.stop()
        mac.trusted = true
        app.recheckAccess()
        precondition(!mac.running)
        app.wake()
        precondition(app.status == .ready && mac.starts == 2 && mac.prompts == 0)
        app.pause()
        app.stop()
        app.wake()
        precondition(app.status == .paused && !mac.running)
    }

    static func timerAndRetries() {
        // Run independent timers together. Let a slow runner take longer than the retry delays.
        let delayed = FakeMac(), paused = FakeMac(), transient = FakeMac(), persistent = FakeMac()
        let waiting = delayed.launch(), cancelled = paused.launch()
        waiting.enable()
        cancelled.enable()
        cancelled.pause()
        delayed.trusted = true
        paused.trusted = true

        transient.trusted = true
        transient.failure = .eventTap
        let retrying = transient.launch()
        retrying.enable()
        precondition(retrying.status == .connecting)
        transient.failure = nil

        persistent.trusted = true
        persistent.failure = .eventTap
        let failed = persistent.launch()
        failed.enable()
        let deadline = Date().addingTimeInterval(10)
        while Date() < deadline && (failed.status != .disconnected || waiting.status != .ready || retrying.status != .ready) {
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        }
        precondition(waiting.status == .ready && delayed.starts == 1 && delayed.prompts == 1)
        precondition(cancelled.status == .paused && paused.starts == 0)
        precondition(retrying.status == .ready && transient.starts == 2 && transient.prompts == 0)
        precondition(failed.status == .disconnected && persistent.starts == 4 && persistent.prompts == 0)
        persistent.failure = .device
        failed.enable()
        precondition(failed.status == .unavailable && persistent.prompts == 0)
        persistent.failure = nil
        failed.enable()
        precondition(failed.status == .ready)
    }

    static func installationAndPane() {
        let downloads = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask)[0]
        precondition(GestureAccess.Location(bundle: downloads.appendingPathComponent("GlideRow.app")) == .downloads)
        precondition(GestureAccess.Location(bundle: URL(fileURLWithPath: "/tmp/AppTranslocation/id/d/GlideRow.app")) == .temporary)
        precondition(GestureAccess.Location(bundle: URL(fileURLWithPath: "/Applications/GlideRow.app")) == .installed)
        for location: GestureAccess.Location in [.downloads, .temporary] {
            let mac = FakeMac()
            let app = mac.launch(location)
            app.enable()
            precondition(mac.prompts == 0 && mac.settings == 0)
            app.stop()
            let moved = mac.launch(.installed)
            precondition(moved.status == .permission)
            moved.openSettings()
            mac.trusted = true
            moved.performGestureButton()
            precondition(moved.status == .ready && mac.prompts == 0 && mac.settings == 1)
            moved.pause()
        }
        func pane(_ major: Int, _ minor: Int) -> String {
            GestureAccess.paneName(on: .init(majorVersion: major, minorVersion: minor, patchVersion: 0))
        }
        precondition(pane(26, 0) == "Accessibility")
        precondition(pane(27, 0) == "Device Control and Data Access" && pane(27, 2) == pane(27, 0))
        precondition(pane(27, 3) == "System & App Protection Override")
    }

    @MainActor static func main() {
        promptAndRestore()
        revocationAndSleep()
        timerAndRetries()
        installationAndPane()
        print("Passed permission, silent recovery, sleep, event tap retry and installation checks.")
    }
}
