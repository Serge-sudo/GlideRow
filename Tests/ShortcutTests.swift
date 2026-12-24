import AppKit

// No call to send(), permission prompts, monitors or actual keyboard input.
@main
struct ShortcutTests {
    static func main() throws {
        let all: NSEvent.ModifierFlags = [.command, .control, .shift, .option, .capsLock, .function, .numericPad]
        let valid: NSEvent.ModifierFlags = [.command, .control, .shift, .option]
        let full = KeyChord.capture(code: 8, flags: all, characters: "c")!
        precondition(full.modifiers == valid.rawValue && full.display == "⌃⌥⇧⌘C")
        let data = try JSONEncoder().encode(full)
        let decoded = try JSONDecoder().decode(KeyChord.self, from: data)
        precondition(decoded == full)
        let copy = KeyChord.capture(code: 8, flags: .command, characters: "c")!
        precondition(copy.display == "⌘C")
        let plain = KeyChord.capture(code: 0, flags: .capsLock, characters: "a")!
        precondition(plain.display == "A" && plain.modifiers == 0)
        let localized = KeyChord.capture(code: 6, flags: .shift, characters: "я")!
        precondition(localized.display == "⇧Я")
        let left = KeyChord.capture(code: 123, flags: [.option, .numericPad, .function], characters: nil)!
        precondition(left.display == "⌥←" && left.modifiers == NSEvent.ModifierFlags.option.rawValue)
        for (code, expected): (UInt16, String) in [(36, "↩"), (48, "⇥"), (49, "Space"), (51, "⌫"), (117, "⌦"),
                                                  (124, "→"), (125, "↓"), (126, "↑"), (122, "F1"), (111, "F12")] {
            precondition(KeyChord.capture(code: code, flags: [], characters: nil)?.display == expected)
        }
        for code: UInt16 in [54, 55, 56, 57, 58, 59, 60, 61, 62, 63, 72, 73, 74, 127, 65535] {
            precondition(KeyChord.capture(code: code, flags: .command, characters: "x") == nil)
        }
        for invalid in [KeyChord(keyCode: 56, modifiers: 0, key: "Shift"),
                        KeyChord(keyCode: 0, modifiers: UInt.max, key: "A"),
                        KeyChord(keyCode: 0, modifiers: 0, key: "   "),
                        KeyChord(keyCode: 0, modifiers: 0, key: "A\nB")] {
            precondition(!invalid.isValid && invalid.events(using: nil) == nil)
        }
        // A nil source lets the CLI inspect virtual key pairs without a GUI session.
        for value in [plain, copy, left, full, localized] {
            let pair = value.events(using: nil)!
            precondition(pair.down.type == .keyDown && pair.up.type == .keyUp)
            for event in [pair.down, pair.up] {
                precondition(event.getIntegerValueField(.keyboardEventKeycode) == value.keyCode)
                precondition(event.flags.rawValue == UInt64(value.modifiers))
            }
        }
        print("Passed shortcut recording, labels, persistence, validation and 5 non-posted key pairs.")
    }
}
