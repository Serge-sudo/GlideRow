import AppKit

enum PadAction: String, CaseIterable, Identifiable, Codable {
    case previous, playPause, next, mute
    case volumeDown, volumeUp, dim, brighten
    case copy, cut, paste, undo, redo, selectAll, find, save
    case newTab, closeTab, reopenTab, previousTab, nextTab, back, forward, reload
    case spotlight, screenshot, emoji, fullScreen, hide, minimize
    case shortcut, application, none

    var id: Self { self }
    static let groups: [(String, [Self])] = [
        ("Media", [.previous, .playPause, .next, .mute]),
        ("Levels", [.volumeDown, .volumeUp, .dim, .brighten]),
        ("Editing", [.copy, .cut, .paste, .undo, .redo, .selectAll, .find, .save]),
        ("Browsing", [.newTab, .closeTab, .reopenTab, .previousTab, .nextTab, .back, .forward, .reload]),
        ("Mac", [.spotlight, .screenshot, .emoji, .fullScreen, .hide, .minimize])
    ]

    private var details: (String, String) {
        switch self {
        case .previous: ("Previous", "backward.fill")
        case .playPause: ("Play / Pause", "playpause.fill")
        case .next: ("Next", "forward.fill")
        case .mute: ("Mute", "speaker.slash.fill")
        case .volumeDown: ("Volume down", "speaker.minus.fill")
        case .volumeUp: ("Volume up", "speaker.plus.fill")
        case .dim: ("Dim screen", "sun.min.fill")
        case .brighten: ("Brighten screen", "sun.max.fill")
        case .copy: ("Copy", "doc.on.doc")
        case .cut: ("Cut", "scissors")
        case .paste: ("Paste", "doc.on.clipboard")
        case .undo: ("Undo", "arrow.uturn.backward")
        case .redo: ("Redo", "arrow.uturn.forward")
        case .selectAll: ("Select all", "selection.pin.in.out")
        case .find: ("Find", "text.magnifyingglass")
        case .save: ("Save", "square.and.arrow.down")
        case .newTab: ("New tab", "plus.square.on.square")
        case .closeTab: ("Close tab", "xmark.square")
        case .reopenTab: ("Reopen tab", "arrow.counterclockwise.square")
        case .previousTab: ("Previous tab", "chevron.left.square")
        case .nextTab: ("Next tab", "chevron.right.square")
        case .back: ("Back", "arrow.left")
        case .forward: ("Forward", "arrow.right")
        case .reload: ("Reload", "arrow.clockwise")
        case .spotlight: ("Spotlight", "magnifyingglass")
        case .screenshot: ("Screenshot", "camera.viewfinder")
        case .emoji: ("Emoji picker", "face.smiling")
        case .fullScreen: ("Full screen", "arrow.up.left.and.arrow.down.right")
        case .hide: ("Hide app", "eye.slash")
        case .minimize: ("Minimize", "minus.square")
        case .shortcut: ("Shortcut", "command")
        case .application: ("Open app", "app.fill")
        case .none: ("Off", "minus")
        }
    }
    var label: String { details.0 }
    var icon: String { details.1 }

    // Standard macOS keyboard equivalents. These go to the frontmost app.
    var shortcut: KeyChord? {
        func key(_ code: UInt16, _ text: String, _ modifiers: NSEvent.ModifierFlags = .command) -> KeyChord {
            KeyChord(keyCode: code, modifiers: modifiers.rawValue, key: text)
        }
        switch self {
        case .copy: return key(8, "C")
        case .cut: return key(7, "X")
        case .paste: return key(9, "V")
        case .undo: return key(6, "Z")
        case .redo: return key(6, "Z", [.command, .shift])
        case .selectAll: return key(0, "A")
        case .find: return key(3, "F")
        case .save: return key(1, "S")
        case .newTab: return key(17, "T")
        case .closeTab: return key(13, "W")
        case .reopenTab: return key(17, "T", [.command, .shift])
        case .previousTab: return key(48, "Tab", [.control, .shift])
        case .nextTab: return key(48, "Tab", .control)
        case .back: return key(33, "[")
        case .forward: return key(30, "]")
        case .reload: return key(15, "R")
        case .spotlight: return key(49, "Space")
        case .screenshot: return key(23, "5", [.command, .shift])
        case .emoji: return key(49, "Space", [.control, .command])
        case .fullScreen: return key(3, "F", [.control, .command])
        case .hide: return key(4, "H")
        case .minimize: return key(46, "M")
        default: return nil
        }
    }
}

struct PadButton: Codable, Equatable, Identifiable {
    var id = UUID()
    var action: PadAction
    var name = ""
    var symbol = ""
    var chord: KeyChord?
    var appURL: URL?
    var isOn: Bool

    init(_ action: PadAction) {
        self.action = action
        isOn = action != .none
    }

    var isConfigured: Bool {
        switch action {
        case .shortcut: return chord?.isValid == true
        case .application: return appURL?.isFileURL == true && appURL?.pathExtension.lowercased() == "app"
        case .none: return false
        default: return true
        }
    }
    var enabled: Bool {
        get { isOn && isConfigured }
        set { isOn = newValue }
    }

    var icon: String { symbol.isEmpty ? action.icon : symbol }
    var title: String {
        if action == .shortcut, let chord { return chord.display }
        if action == .application, let appURL { return appURL.deletingPathExtension().lastPathComponent }
        return action.label
    }
    var label: String {
        let value = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? title : value
    }
    var hint: String {
        let text = label == title ? label : "\(label) · \(title)"
        return enabled ? text : "\(text) (off)"
    }
    mutating func assign(_ newAction: PadAction) {
        if action == .none { isOn = true }
        action = newAction
        if newAction == .none { isOn = false }
    }

    // Remember choices while exploring the editor. Only persist the chosen action.
    var saved: Self {
        var result = self
        if action != .application { result.appURL = nil }
        if action != .shortcut { result.chord = nil }
        return result
    }
}
