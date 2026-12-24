import AppKit
import ApplicationServices

// Keep macOS queries separate from actions that may put UI in front of the user.
// These functions can be replaced by fakes without asking for real permissions.
struct GestureAccess {
    var isTrusted: () -> Bool = { AXIsProcessTrusted() }
    var request: () -> Void = {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        // Any system dialog appears asynchronously. Its return value is not a decision.
        _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
    }
    var openSettings: () -> Void = {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }
    var start: (Trackpad) throws -> Void = { try $0.start() }
    var stop: (Trackpad) -> Void = { $0.stop() }
    var location = Location(bundle: Bundle.main.bundleURL)

    enum Location {
        case temporary, downloads, installed

        init(bundle: URL) {
            let parts = bundle.standardizedFileURL.pathComponents
            if parts.contains("AppTranslocation") {
                self = .temporary
            } else if let folder = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first,
                      parts.starts(with: folder.standardizedFileURL.pathComponents) {
                self = .downloads
            } else {
                self = .installed
            }
        }
    }

    static func paneName(on version: OperatingSystemVersion = ProcessInfo.processInfo.operatingSystemVersion) -> String {
        if version.majorVersion < 27 { return "Accessibility" }
        if version.majorVersion == 27 && version.minorVersion < 3 { return "Device Control and Data Access" }
        return "System & App Protection Override"
    }
}

extension AppState {
    var gestureButtonTitle: String {
        switch status {
        case .ready, .connecting: return "Pause"
        case .paused: return "Enable"
        case .permission: return "Check Again"
        case .unavailable, .disconnected: return "Retry"
        }
    }

    func performGestureButton() {
        switch status {
        case .ready, .connecting: pause()
        case .permission: recheckAccess(manual: true)
        case .paused, .unavailable, .disconnected: enable()
        }
    }

    var moveHint: String {
        let reason = access.location == .temporary
            ? "macOS opened a temporary copy."
            : "This copy is in Downloads."
        return reason + " Quit EdgeKeys, drag it to Applications in Finder, then open it there before granting access."
    }

    func revealCopy() {
        if access.location == .temporary {
            if let downloads = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first {
                NSWorkspace.shared.open(downloads)
            }
        } else {
            NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
        }
    }
}
