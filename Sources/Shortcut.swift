import AppKit
import SwiftUI

struct KeyChord: Codable, Hashable {
    let keyCode: UInt16
    let modifiers: UInt
    let key: String

    private static let allowed: NSEvent.ModifierFlags = [.control, .option, .shift, .command]
    private static let names: [UInt16: String] = [
        36: "↩", 48: "⇥", 49: "Space", 51: "⌫", 53: "Esc", 71: "Clear", 76: "⌤",
        114: "Help", 115: "↖", 116: "⇞", 117: "⌦", 119: "↘", 121: "⇟",
        123: "←", 124: "→", 125: "↓", 126: "↑",
        122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6",
        98: "F7", 100: "F8", 101: "F9", 109: "F10", 103: "F11", 111: "F12",
        105: "F13", 107: "F14", 113: "F15", 106: "F16", 64: "F17", 79: "F18",
        80: "F19", 90: "F20"
    ]

    var isValid: Bool {
        keyCode < 127 && !(54...63).contains(keyCode) && !(72...74).contains(keyCode)
            && modifiers & ~Self.allowed.rawValue == 0
            && !key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && key.count <= 20
            && key.rangeOfCharacter(from: .controlCharacters) == nil
    }

    var display: String {
        let flags = NSEvent.ModifierFlags(rawValue: modifiers)
        var result = ""
        if flags.contains(.control) { result += "⌃" }
        if flags.contains(.option) { result += "⌥" }
        if flags.contains(.shift) { result += "⇧" }
        if flags.contains(.command) { result += "⌘" }
        return result + key
    }

    // Keep the physical key code for replay and the keyboard layout's base character for the UI.
    static func capture(code: UInt16, flags: NSEvent.ModifierFlags, characters: String?) -> KeyChord? {
        let text = names[code] ?? characters?.uppercased() ?? ""
        let value = KeyChord(keyCode: code, modifiers: flags.intersection(allowed).rawValue, key: text)
        return value.isValid ? value : nil
    }

    // Separate construction from posting so tests can inspect events without sending keystrokes.
    func events(using source: CGEventSource?) -> (down: CGEvent, up: CGEvent)? {
        guard isValid, let down = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: true),
              let up = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: false) else { return nil }
        let flags = CGEventFlags(rawValue: UInt64(modifiers))
        down.flags = flags
        up.flags = flags
        return (down, up)
    }

    func send() -> Bool {
        // Do not release the user's activation key or inherit it for plain keys and Option shortcuts.
        guard CGPreflightPostEventAccess(), let source = CGEventSource(stateID: .privateState),
              let pair = events(using: source) else { return false }
        pair.down.post(tap: .cgSessionEventTap)
        pair.up.post(tap: .cgSessionEventTap)
        return true
    }
}

struct ShortcutRecorder: View {
    @Binding var chord: KeyChord?
    @Binding var recording: Bool

    var body: some View {
        HStack(spacing: 8) {
            CaptureField(chord: $chord, recording: $recording)
                .frame(maxWidth: .infinity, minHeight: 34)
            if !recording && chord != nil {
                Button { chord = nil } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear shortcut")
                .help("Clear shortcut")
            }
        }
        .frame(height: 36)
        .onDisappear { recording = false }
    }
}

private struct CaptureField: NSViewRepresentable {
    @Binding var chord: KeyChord?
    @Binding var recording: Bool

    func makeNSView(context: Context) -> CaptureButton {
        let button = CaptureButton()
        button.bezelStyle = .rounded
        button.controlSize = .large
        button.target = button
        button.action = #selector(CaptureButton.toggle)
        button.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return button
    }

    func updateNSView(_ button: CaptureButton, context: Context) {
        button.onRecord = { chord = $0 }
        button.onState = { recording = $0 }
        button.isEnabled = context.environment.isEnabled
        if !recording { button.disarm(notify: false) }
        button.title = recording ? "Press keys • Esc cancels" : chord?.display ?? "Record shortcut"
        button.bezelColor = recording ? .controlAccentColor : nil
        button.toolTip = recording ? "Press Escape to cancel" : "Record a key or key combination"
        button.setAccessibilityLabel(recording ? button.title : "Record shortcut, " + (chord?.display ?? "none"))
    }

    static func dismantleNSView(_ button: CaptureButton, coordinator: ()) {
        button.disarm(notify: false)
    }
}

// This monitor only sees events delivered to this app, and exists solely while the user
// has explicitly armed this button. It runs before menu key equivalents such as Command-Q.
private final class CaptureButton: NSButton {
    var onRecord: ((KeyChord) -> Void)?
    var onState: ((Bool) -> Void)?
    private var monitor: Any?

    override var acceptsFirstResponder: Bool { true }

    @objc func toggle() {
        guard monitor == nil else { disarm(); return }
        guard let window, window.isKeyWindow, window.makeFirstResponder(self) else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .leftMouseDown, .rightMouseDown, .otherMouseDown]) {
            [weak self] event in
            guard let self, self.monitor != nil else { return event }
            return self.handle(event)
        }
        guard monitor != nil else { return }
        NotificationCenter.default.addObserver(self, selector: #selector(lostWindow),
                                                name: NSWindow.didResignKeyNotification, object: window)
        onState?(true)
    }

    private func handle(_ event: NSEvent) -> NSEvent? {
        // Some key equivalents have no window attached. The recorder still has
        // to be the first responder of the app's key window to handle them.
        guard isEnabled, let window, window.isKeyWindow, window.firstResponder === self,
              event.window === window || (event.type == .keyDown && event.window == nil) else {
            disarm()
            return event
        }
        guard event.type == .keyDown else {
            if !bounds.contains(convert(event.locationInWindow, from: nil)) { disarm() }
            return event
        }
        guard !event.isARepeat else { return nil }
        if event.keyCode == 53 { disarm(); return nil }
        let base = event.characters(byApplyingModifiers: []) ?? event.charactersIgnoringModifiers
        if let value = KeyChord.capture(code: event.keyCode, flags: event.modifierFlags, characters: base) {
            disarm()
            onRecord?(value)
        }
        return nil
    }

    @objc private func lostWindow() { disarm() }

    override func resignFirstResponder() -> Bool {
        disarm()
        return super.resignFirstResponder()
    }

    func disarm(notify: Bool = true) {
        guard let token = monitor else { return }
        monitor = nil
        NSEvent.removeMonitor(token)
        NotificationCenter.default.removeObserver(self, name: NSWindow.didResignKeyNotification, object: nil)
        if notify { onState?(false) }
    }
}

extension KeyChord {
    static let specialKeys: [(String, [UInt16])] = [
        ("Editing", [49, 36, 48, 53, 51, 117, 71, 76]),
        ("Navigation", [123, 124, 125, 126, 115, 119, 116, 121]),
        ("Function keys", [122, 120, 99, 118, 96, 97, 98, 100, 101, 109, 103, 111, 105, 107, 113, 106, 64, 79, 80, 90])
    ]

    func toggling(_ flag: NSEvent.ModifierFlags) -> KeyChord {
        KeyChord(keyCode: keyCode, modifiers: modifiers ^ flag.rawValue, key: key)
    }
}

struct ModifierButtons: View {
    @Binding var chord: KeyChord?
    private let items: [(String, NSEvent.ModifierFlags, String)] = [
        ("⌃", .control, "Control"), ("⌥", .option, "Option"), ("⇧", .shift, "Shift"), ("⌘", .command, "Command")
    ]
    var body: some View {
        HStack(spacing: 6) {
            ForEach(items, id: \.0) { item in
                let active = ((chord?.modifiers ?? 0) & item.1.rawValue) != 0
                Button { chord = chord?.toggling(item.1) } label: {
                    Text(item.0).font(.system(size: 14, weight: .medium))
                        .frame(maxWidth: .infinity, minHeight: 24)
                        .foregroundStyle(active ? Color.white : .primary)
                        .background(active ? Color.indigo : .primary.opacity(0.075), in: RoundedRectangle(cornerRadius: 6))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain).help(item.2)
                .accessibilityLabel(item.2).accessibilityValue(active ? "On" : "Off")
            }
        }
    }
}
