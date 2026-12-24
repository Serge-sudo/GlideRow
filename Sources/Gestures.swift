import Foundation

enum CommandKey: String, CaseIterable, Codable {
    case either = "Either", left = "Left", right = "Right"
    var instruction: String {
        switch self {
        case .either: return "⌘"
        case .left: return "left ⌘"
        case .right: return "right ⌘"
        }
    }
}

enum PadRow: String, CaseIterable, Codable, Identifiable {
    case top, bottom
    var id: Self { self }
    var title: String { self == .top ? "Top" : "Bottom" }
}

struct Options: Equatable, Codable {
    static let maxButtons = 8
    var key: CommandKey = .either
    var swap = false
    var twoFingers = false
    var sensitivity = 1.0
    var top = [PadButton(.previous), PadButton(.playPause), PadButton(.next)]
    var bottom = [PadButton(.mute), PadButton(.spotlight), PadButton(.screenshot)]

    subscript(_ row: PadRow) -> [PadButton] {
        get { row == .top ? top : bottom }
        set {
            var seen = Set((row == .top ? bottom : top).map(\.id))
            var buttons = Array(newValue.prefix(Self.maxButtons))
            for index in buttons.indices {
                if !seen.insert(buttons[index].id).inserted {
                    buttons[index].id = UUID()
                    seen.insert(buttons[index].id)
                }
            }
            if row == .top { top = buttons } else { bottom = buttons }
        }
    }

    func location(of id: UUID) -> (row: PadRow, index: Int)? {
        for row in PadRow.allCases {
            if let index = self[row].firstIndex(where: { $0.id == id }) { return (row, index) }
        }
        return nil
    }

    @discardableResult
    mutating func insert(_ button: PadButton, in row: PadRow) -> Bool {
        guard self[row].count < Self.maxButtons, location(of: button.id) == nil else { return false }
        self[row].append(button)
        return true
    }

    mutating func remove(id: UUID) {
        top.removeAll { $0.id == id }
        bottom.removeAll { $0.id == id }
    }

    /// Index refers to the final position. Passing the destination count appends.
    @discardableResult
    mutating func move(id: UUID, to row: PadRow, index: Int) -> Bool {
        guard (0...self[row].count).contains(index),
              let source = location(of: id),
              source.row == row || self[row].count < Self.maxButtons else { return false }
        let button = self[source.row].remove(at: source.index)
        let destination = min(index, self[row].count)
        self[row].insert(button, at: destination)
        return true
    }

    func side(left: Bool) -> Control { left != swap ? .brightness : .volume }
}

extension Options {
    // Decode version 1 string actions only if a saved top row is absent. Empty
    // arrays explicitly turn a row off and must survive a relaunch unchanged.
    private enum CodingKeys: String, CodingKey { case key, swap, twoFingers, sensitivity, top, bottom }
    private enum LegacyKeys: String, CodingKey { case buttons }

    init(from decoder: Decoder) throws {
        self.init()
        let data = try decoder.container(keyedBy: CodingKeys.self)
        key = try data.decodeIfPresent(CommandKey.self, forKey: .key) ?? key
        swap = try data.decodeIfPresent(Bool.self, forKey: .swap) ?? swap
        twoFingers = try data.decodeIfPresent(Bool.self, forKey: .twoFingers) ?? twoFingers
        if let saved = try data.decodeIfPresent(Double.self, forKey: .sensitivity) {
            sensitivity = min(2, max(0.5, saved))
        }
        if let saved = try data.decodeIfPresent([PadButton].self, forKey: .top) {
            self[.top] = saved
        } else {
            let legacy = try decoder.container(keyedBy: LegacyKeys.self)
            if let old = try legacy.decodeIfPresent([String].self, forKey: .buttons) {
                self[.top] = old.map { PadButton(PadAction(rawValue: $0) ?? .none) }
            }
        }
        if let saved = try data.decodeIfPresent([PadButton].self, forKey: .bottom) {
            self[.bottom] = saved
        }
    }
}

enum PadEvent: Equatable {
    case move(Control, Double)
    case tap(PadButton)
}

/// Contact coordinates are relative to the physical surface, with y increasing upward.
/// A new stroke must start with the modifier held. Re-pressing it cannot revive a stroke.
struct Gestures {
    static let edge = 0.18
    static let top = 0.82
    static let bottom = 0.18

    /// The corner regions always belong to the vertical sliders. Disabled
    /// slots reserve their width so neighboring buttons do not shift.
    static func button(x: Double, y: Double, options: Options) -> PadButton? {
        guard (edge...(1 - edge)).contains(x), (0...1).contains(y),
              y >= top || y <= bottom else { return nil }
        let buttons = options[y >= top ? .top : .bottom]
        guard !buttons.isEmpty else { return nil }
        let position = (x - edge) / (1 - 2 * edge)
        let index = min(buttons.count - 1, Int(position * Double(buttons.count) + 1e-12))
        return buttons[index].enabled ? buttons[index] : nil
    }

    var activeButton: PadButton? {
        if case let .button(button) = mode { return button }
        return nil
    }

    private enum Mode {
        case idle, waiting, pass
        case button(PadButton)
        case slide(Control, Int)
    }
    private var mode = Mode.idle
    private var startX = 0.0, startY = 0.0, began = 0.0, lastY = 0.0
    private var moving = false
    private(set) var lastFrame = -Double.infinity
    private(set) var buttonUntil = -Double.infinity

    var ownsPointer: Bool {
        switch mode {
        case .button, .slide(_, 1): return true
        default: return false
        }
    }
    var ownsScroll: Bool {
        if case .slide(_, 2) = mode { return true }
        return false
    }

    mutating func touch(count: Int, x: Double, y: Double, at time: Double,
                        held: Bool, options: Options) -> PadEvent? {
        // A missed lift or sleep must never turn a jump into a large change of level.
        if time - lastFrame > 0.45 { mode = .idle }
        lastFrame = time
        if count == 0 {
            defer { mode = .idle }
            if case let .button(action) = mode, held, time - began <= 0.38 {
                // macOS may synthesize the click just after it reports the finger up.
                buttonUntil = time + 0.085
                return .tap(action)
            }
            return nil
        }
        if case .idle = mode { buttonUntil = -.infinity }
        guard held, (1...2).contains(count), x.isFinite, y.isFinite,
              (0...1).contains(x), (0...1).contains(y) else {
            mode = .pass
            return nil
        }

        if case .idle = mode {
            began = time
            startX = x
            startY = y
            lastY = y
            moving = false
            if count == 2 {
                mode = options.twoFingers ? .slide(options.side(left: x < 0.5), 2) : .pass
            } else if x < Self.edge || x > 1 - Self.edge {
                mode = .slide(options.side(left: x < 0.5), 1)
            } else if let button = Self.button(x: x, y: y, options: options) {
                mode = .button(button)
            } else {
                mode = .waiting
            }
            return nil
        }

        if count == 2 && !ownsScroll {
            if case .pass = mode { return nil }
            // Most two-finger strokes land a few frames apart. Once an edge has
            // moved, adding a finger cancels it instead of switching controls.
            if options.twoFingers && !moving && time - began < 0.18 {
                startX = x
                startY = y
                lastY = y
                mode = .slide(options.side(left: x < 0.5), 2)
            } else {
                mode = .pass
            }
            return nil
        }

        switch mode {
        case let .button(button):
            if hypot(x - startX, y - startY) > 0.035 || time - began > 0.38 ||
                Self.button(x: x, y: y, options: options)?.id != button.id {
                mode = .pass
            }
        case let .slide(control, fingers):
            guard count == fingers else { mode = .pass; return nil }
            if !moving {
                let dx = abs(x - startX), dy = abs(y - startY)
                if dx > 0.018 && dx > dy { mode = .pass; return nil }
                guard dy >= 0.014 && dy > dx else { return nil }
                moving = true
            }
            let distance = y - lastY
            if abs(distance) > 0.20 { mode = .pass; return nil }
            guard abs(distance) >= 0.005 else { return nil }
            lastY = y
            return .move(control, distance * options.sensitivity)
        default: break
        }
        return nil
    }
}

/// Only swallow the momentum of a scroll that belonged to us. A new scroll
/// begins a fresh decision even if the last one did not send momentum events.
struct ScrollFilter {
    private var claimed = false
    private var last = -Double.infinity

    mutating func shouldBlock(at time: Double, active: Bool, begins: Bool,
                              momentum: Bool, endsMomentum: Bool, horizontal: Bool) -> Bool {
        if begins || time - last > 0.28 { claimed = false }
        last = time
        if !momentum && active && !horizontal { claimed = true }
        let result = claimed
        if endsMomentum { claimed = false }
        return result
    }
}
