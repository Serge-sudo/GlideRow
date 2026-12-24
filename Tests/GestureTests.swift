import Foundation

// Feed synthetic, normalized trackpad frames directly into the recognizer.
// These checks never register an event tap or call a system control.
@main
struct GestureTests {
    static func main() throws {
        try settings()
        let pad = Fixture()
        rows(pad)
        pad.options = Options()
        for swap in [false, true] {
            pad.options.swap = swap
            for (x, control) in [(0.06, swap ? Control.volume : .brightness),
                                 (0.95, swap ? Control.brightness : .volume)] {
                pad.frame(x, 0.4)
                precondition(pad.gestures.ownsPointer && !pad.gestures.ownsScroll)
                pad.frame(x, 0.41) // Ignore initial jitter.
                pad.frame(x, 0.45, expect: .move(control, 0.05))
                pad.frame(x, 0.451)
                pad.frame(x, 0.42, expect: .move(control, -0.03))
                pad.frame(1 - x, 0.49, expect: .move(control, 0.07)) // Stay on the starting side.
                pad.lift()
            }
        }
        pad.options = Options()
        pad.frame(0.5, 0.5)
        pad.frame(0.96, 0.58) // Dragging into an edge is not a new stroke.
        precondition(!pad.gestures.ownsPointer)
        pad.lift()
        pad.frame(0.1, 0.5)
        pad.frame(0.15, 0.505)
        pad.frame(0.15, 0.55) // Horizontal start cancelled.
        pad.lift()
        pad.frame(0.1, 0.5)
        pad.frame(0.1, 0.9) // Reject implausible jumps.
        pad.frame(0.1, 0.95)
        pad.lift()
        pad.frame(0.1, 0.5)
        pad.frame(0.1, 0.6, dt: 1) // Ignore a stale sample after sleep.
        pad.lift()

        for heldAtStart in [true, false] {
            pad.frame(0.1, 0.5, held: heldAtStart)
            pad.frame(0.1, 0.55, held: !heldAtStart)
            pad.frame(0.1, 0.6, held: true)
            precondition(!pad.gestures.ownsPointer)
            pad.lift()
        }
        pad.frame(0.1, 0.9, count: 2) // Default two-finger passthrough.
        pad.frame(0.1, 0.95, count: 2)
        precondition(!pad.gestures.ownsScroll)
        pad.lift()

        pad.options = Options(twoFingers: true, sensitivity: 1.5)
        for (x, control) in [(0.49, Control.brightness), (0.51, Control.volume)] {
            pad.frame(x, 0.5, count: 2)
            precondition(pad.gestures.ownsScroll && !pad.gestures.ownsPointer)
            pad.frame(1 - x, 0.6, count: 2, expect: .move(control, 0.15))
            pad.frame(0.05, 0.5) // Lifting one finger must not start an edge slide.
            pad.frame(0.05, 0.55)
            pad.lift()
        }
        pad.frame(0.5, 0.9)
        pad.frame(0.6, 0.7, count: 2) // Staggered landing cancels a candidate tap.
        pad.frame(0.6, 0.65, count: 2, expect: .move(.volume, -0.075))
        pad.frame(0.6, 0.6, count: 3)
        pad.frame(0.6, 0.55, count: 2)
        precondition(!pad.gestures.ownsScroll)
        pad.lift()
        pad.frame(0.1, 0.5)
        pad.frame(0.1, 0.6, expect: .move(.brightness, 0.15))
        pad.frame(0.8, 0.5, count: 2) // Never switch after an adjustment.
        pad.frame(0.8, 0.55, count: 2)
        pad.lift()
        pad.frame(0.6, 0.5, count: 2)
        pad.frame(0.7, 0.51, count: 2)
        precondition(!pad.gestures.ownsScroll)
        pad.lift()

        var filter = ScrollFilter()
        func blocked(_ time: Double, active: Bool = false, begins: Bool = false,
                     momentum: Bool = false, ends: Bool = false, horizontal: Bool = false) -> Bool {
            filter.shouldBlock(at: time, active: active, begins: begins, momentum: momentum,
                               endsMomentum: ends, horizontal: horizontal)
        }
        precondition(!blocked(1, active: true, begins: true, horizontal: true))
        precondition(!blocked(1.01, momentum: true))
        precondition(blocked(2, active: true, begins: true))
        precondition(blocked(2.01, momentum: true))
        precondition(blocked(2.02, momentum: true, ends: true))
        precondition(!blocked(2.03))
        precondition(blocked(3, active: true))
        precondition(!blocked(3.01, begins: true))
        precondition(blocked(4, active: true))
        precondition(!blocked(5, momentum: true))
        print("Passed \(pad.frames) touch frames, 10 scroll checks, row editing and settings migration.")
    }

    private static func settings() throws {
        let decoder = JSONDecoder()
        let v1 = Data(#"{"key":"Right","swap":true,"twoFingers":true,"sensitivity":1.7,"buttons":["mute","none","unknown"]}"#.utf8)
        var layout = try decoder.decode(Options.self, from: v1)
        precondition(layout.key == .right && layout.swap && layout.twoFingers && layout.sensitivity == 1.7)
        precondition(layout.top.count == 3 && layout.top[0].label == PadButton(.mute).label)
        precondition(!layout.top[1].enabled && !layout.top[2].enabled)
        precondition(layout.bottom.map(\.label) == Options().bottom.map(\.label))

        var custom = PadButton(.shortcut)
        custom.name = "Format"
        custom.symbol = "curlybraces"
        custom.chord = KeyChord(keyCode: 3, modifiers: 0, key: "F")
        var app = PadButton(.application)
        app.appURL = URL(fileURLWithPath: "/Applications/Example.app")
        var disabled = PadButton(.copy)
        disabled.isOn = false
        layout[.bottom] = [custom, disabled, app]
        let restored = try decoder.decode(Options.self, from: JSONEncoder().encode(layout))
        precondition(restored == layout && restored.bottom[0].icon == custom.symbol)
        precondition(Gestures.button(x: 0.25, y: 0.08, options: restored) == custom)
        precondition(Gestures.button(x: 0.50, y: 0.08, options: restored) == nil)
        precondition(Gestures.button(x: 0.75, y: 0.08, options: restored) == app)

        let button = PadButton(.copy)
        layout[.bottom] = []
        precondition(layout.insert(button, in: .bottom))
        precondition(!layout.insert(button, in: .top))
        let initial = layout
        precondition(!layout.move(id: button.id, to: .top, index: -1))
        precondition(!layout.move(id: button.id, to: .top, index: 4))
        precondition(!layout.move(id: UUID(), to: .bottom, index: 0))
        precondition(layout == initial)

        precondition(layout.move(id: button.id, to: .top, index: 0))
        precondition(layout.bottom.isEmpty && layout.top.first == button)
        precondition(layout.move(id: button.id, to: .top, index: 2))
        precondition(layout.top[2] == button && layout.top[1] == initial.top[1])
        precondition(layout.move(id: button.id, to: .top, index: 4))
        precondition(layout.top == initial.top + [button])
        precondition(layout.move(id: button.id, to: .top, index: 1))
        precondition(layout.top[1] == button && layout.location(of: button.id)?.index == 1)
        layout.remove(id: button.id)
        precondition(layout.location(of: button.id) == nil && layout.top == initial.top)
        let emptyRow = try decoder.decode(Options.self, from: JSONEncoder().encode(layout))
        precondition(emptyRow == layout)

        // A damaged preferences file must not produce overlapping button IDs.
        layout.top = Array(repeating: button, count: 12)
        layout.bottom = [button, button]
        var repaired = try decoder.decode(Options.self, from: JSONEncoder().encode(layout))
        precondition(repaired.top.count == 8 && repaired.top[0].id == button.id)
        precondition(Set((repaired.top + repaired.bottom).map(\.id)).count == 10)
        precondition(!repaired.insert(PadButton(.copy), in: .top))
        let otherID = repaired.bottom[0].id
        precondition(!repaired.move(id: otherID, to: .top, index: 2) && repaired.bottom[0].id == otherID)
        precondition(repaired.move(id: button.id, to: .top, index: 8) && repaired.top.last == button)
        let stable = try decoder.decode(Options.self, from: JSONEncoder().encode(repaired))
        precondition(stable == repaired)
    }

    private static func rows(_ pad: Fixture) {
        for row in PadRow.allCases {
            let y = row == .top ? 0.92 : 0.08
            for count in 0...Options.maxButtons {
                pad.options[row] = (0..<count).map { _ in PadButton(.copy) }
                for i in 0..<count {
                    let button = pad.options[row][i]
                    let x = 0.18 + 0.64 * (Double(i) + 0.5) / Double(count)
                    pad.frame(x, y)
                    precondition(pad.gestures.activeButton == button && pad.gestures.ownsPointer)
                    pad.frame(x + 0.003, y)
                    pad.lift(expect: .tap(button))
                    precondition(pad.gestures.activeButton == nil && pad.gestures.buttonUntil > pad.time)
                    pad.lift() // A second zero-contact frame cannot repeat the action.
                }
                if count == 0 {
                    pad.frame(0.5, y)
                    precondition(!pad.gestures.ownsPointer && pad.gestures.activeButton == nil)
                    pad.lift()
                }
            }
            let buttons = pad.options[row]
            pad.frame(0.18, y)
            pad.lift(expect: .tap(buttons[0]))
            pad.frame(0.82, y)
            pad.lift(expect: .tap(buttons[7]))
            pad.frame(0.50, y)
            pad.lift(expect: .tap(buttons[4]))
            pad.frame(0.499, y)
            pad.frame(0.501, y) // Crossing slots cancels even a small movement.
            precondition(pad.gestures.activeButton == nil)
            pad.lift()

            pad.options[row][4] = PadButton(.none)
            pad.frame(0.54, y)
            precondition(!pad.gestures.ownsPointer)
            pad.lift()
            pad.frame(0.62, y)
            pad.lift(expect: .tap(buttons[5]))

            pad.frame(0.30, y, held: false)
            pad.frame(0.30, y)
            pad.lift()
            pad.frame(0.30, y)
            pad.lift(held: false)
            pad.frame(0.30, y)
            pad.frame(0.30, y, held: false)
            pad.frame(0.30, y)
            pad.lift()
            pad.frame(0.30, y)
            pad.lift(dt: 0.40)
            pad.frame(0.30, y)
            pad.frame(0.30, y + 0.04)
            pad.lift()
            for fingers in [2, 3] {
                pad.frame(0.30, y)
                pad.frame(0.30, y, count: fingers)
                pad.frame(0.30, y)
                pad.lift()
            }
            // Sliders own the corners, including the bottom-left and bottom-right.
            for (x, control) in [(0.1, Control.brightness), (0.9, Control.volume)] {
                pad.frame(x, y)
                precondition(pad.gestures.activeButton == nil)
                pad.frame(x, y + 0.05, expect: .move(control, 0.05))
                pad.lift()
            }
        }
    }
}

private final class Fixture {
    var gestures = Gestures()
    var options = Options()
    var time = 10.0
    var frames = 0

    func frame(_ x: Double, _ y: Double, count: Int = 1, held: Bool = true, dt: Double = 0.01,
               expect: PadEvent? = nil, line: UInt = #line) {
        time += dt
        frames += 1
        let event = gestures.touch(count: count, x: x, y: y, at: time, held: held, options: options)
        if case let .move(a, v) = event, case let .move(b, w) = expect,
           a == b && abs(v - w) < 1e-8 { return }
        precondition(event == expect, "Line \(line) expected \(String(describing: expect)), got \(String(describing: event))")
    }

    func lift(held: Bool = true, dt: Double = 0.01, expect: PadEvent? = nil, line: UInt = #line) {
        frame(0, 0, count: 0, held: held, dt: dt, expect: expect, line: line)
        precondition(!gestures.ownsPointer && !gestures.ownsScroll)
    }
}
