import SwiftUI

// Standalone tests, using only in-memory preferences. No real UI events or hardware calls.
private final class MemoryDefaults: UserDefaults {
    var values: [String: Data] = [:]
    override func data(forKey key: String) -> Data? { values[key] }
    override func set(_ value: Any?, forKey key: String) { values[key] = value as? Data }
}

@main
struct EditorTests {
    @MainActor static func main() throws {
        let prefs = MemoryDefaults()
        let v1 = Data(#"{"key":"Left","swap":true,"twoFingers":true,"sensitivity":0.8,"buttons":["previous","playPause","none"]}"#.utf8)
        prefs.values["options"] = v1
        let state = AppState(preferences: prefs)
        let original = state.options
        precondition(original.top.map(\.action) == [.previous, .playPause, .none])
        precondition(original.bottom.map(\.action) == [.mute, .spotlight, .screenshot])
        precondition(!original.top[2].enabled && original.key == .left)
        let draft = state.beginEditing(original.bottom[1].id)
        precondition(draft.position?.row == .bottom && draft.position?.index == 1)
        draft.add(.bottom)
        let button = draft.options.bottom[3]
        let binding = draft.binding(for: button)
        precondition(draft.incomplete == button && draft.selectedID == button.id)
        binding.wrappedValue.chord = KeyChord.capture(code: 17, flags: .command, characters: "t")
        binding.wrappedValue.name = "New tab"
        binding.wrappedValue.symbol = "bolt.fill"
        precondition(draft.incomplete == nil)
        let assigned = binding.wrappedValue
        draft.move(to: .top, index: 0)
        precondition(draft.options.top.first == assigned && draft.options.bottom.count == 3)
        draft.setType(.application, for: binding.wrappedValue)
        precondition(draft.incomplete != nil)
        binding.wrappedValue.appURL = URL(fileURLWithPath: "/Applications/Example.app")
        precondition(draft.incomplete == nil)
        draft.setType(.shortcut, for: binding.wrappedValue)
        precondition(binding.wrappedValue.chord == assigned.chord)
        precondition(draft.saved.top.first == assigned && draft.saved.top[0].appURL == nil)
        state.receive(.tap(assigned))
        precondition(draft.feedback == assigned.hint && draft.highlighted == assigned.id)
        state.receive(.move(.volume, -0.2))
        precondition(draft.feedback == "Volume ↓" && draft.control == .volume)
        precondition(state.options == original && prefs.values["options"] == v1)
        state.finishEditing(save: true)
        precondition(state.editor == nil && state.options.top.first == assigned)
        let again = AppState(preferences: prefs)
        precondition(again.options == state.options)
        let edited = again.beginEditing(assigned.id)
        edited.remove()
        precondition(edited.options.location(of: assigned.id) == nil)
        let before = edited.options
        let oldBinding = edited.binding(for: assigned)
        oldBinding.wrappedValue.name = "Stale"
        precondition(edited.options == before)
        edited.resetRows()
        precondition(edited.options.swap && edited.options.sensitivity == 0.8)
        again.finishEditing(save: false)
        precondition(again.options == state.options && AppState(preferences: prefs).options == state.options)
        let more = again.beginEditing(nil)
        let prev = more.options.bottom[0]
        more.setType(.shortcut, for: prev)
        more.setType(nil, for: more.options.bottom[0])
        precondition(more.options.bottom[0] == prev)
        while more.position != nil { more.remove() }
        precondition(more.options.top.isEmpty && more.options.bottom.isEmpty)
        more.add(.bottom)
        more.options.bottom[0].isOn = false
        precondition(more.incomplete == nil)
        again.finishEditing(save: true)
        let empty = AppState(preferences: prefs)
        precondition(empty.options.top.isEmpty && empty.options.bottom.count == 1 && !empty.options.bottom[0].enabled)

        let actions = PadAction.groups.flatMap(\.1)
        precondition(Set(actions).count == actions.count && actions.count == PadAction.allCases.count - 3)
        for action in actions {
            precondition(PadButton(action).enabled)
            if let chord = action.shortcut { precondition(chord.isValid) }
            precondition(NSImage(systemSymbolName: action.icon, accessibilityDescription: nil) != nil, action.icon)
        }
        let codes = KeyChord.specialKeys.flatMap(\.1)
        for code in codes {
            guard let key = KeyChord.capture(code: code, flags: [], characters: nil) else { fatalError("Unrecognized key") }
            let modified = key.toggling(.command).toggling(.option)
            precondition(modified.isValid && modified.display == "⌥⌘" + key.key)
            precondition(modified.toggling(.command).toggling(.option) == key)
        }
        print("Passed editor preview, save, reload, cancel, \(actions.count) presets and \(codes.count) special keys.")
    }
}
