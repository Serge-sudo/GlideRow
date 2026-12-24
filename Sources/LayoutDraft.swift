import SwiftUI

/// A temporary layout used only in the editor. The full layout is committed at once.
final class LayoutDraft: ObservableObject {
    @Published var options: Options {
        didSet { if options != oldValue { onChange?(options) } }
    }
    @Published var selectedID: UUID?
    @Published private(set) var feedback: String?
    @Published private(set) var highlighted: UUID?
    @Published private(set) var control: Control?
    var onChange: ((Options) -> Void)?
    private var clear: DispatchWorkItem?
    private var previousAction: [UUID: PadAction] = [:]

    var saved: Options {
        var layout = options
        for row in PadRow.allCases { layout[row] = options[row].map(\.saved) }
        return layout
    }

    func setType(_ type: PadAction?, for button: PadButton) {
        var updated = button
        if button.action != .shortcut && button.action != .application && button.action != .none {
            previousAction[button.id] = button.action
        }
        updated.assign(type ?? previousAction[button.id] ?? .copy)
        binding(for: button).wrappedValue = updated
    }

    init(_ options: Options, selected: UUID? = nil) {
        self.options = options
        selectedID = selected.flatMap { options.location(of: $0) == nil ? nil : $0 }
            ?? options.top.first?.id ?? options.bottom.first?.id
    }

    var position: (row: PadRow, index: Int)? {
        selectedID.flatMap { options.location(of: $0) }
    }

    var incomplete: PadButton? {
        (options.top + options.bottom).first { $0.isOn && !$0.isConfigured }
    }

    func binding(for button: PadButton) -> Binding<PadButton> {
        let id = button.id
        return Binding(get: { [weak self] in
            guard let self, let slot = self.options.location(of: id) else { return button }
            return self.options[slot.row][slot.index]
        }, set: { [weak self] updated in
            guard let self, updated.id == id, let slot = self.options.location(of: id) else { return }
            self.options[slot.row][slot.index] = updated
        })
    }

    func add(_ row: PadRow) {
        let button = PadButton(.shortcut)
        if options.insert(button, in: row) { selectedID = button.id }
    }

    func move(to row: PadRow, index: Int) {
        if let selectedID { options.move(id: selectedID, to: row, index: index) }
    }

    func remove() {
        guard let slot = position, let selectedID else { return }
        options.remove(id: selectedID)
        let row = options[slot.row]
        self.selectedID = row.isEmpty ? (options.top.first?.id ?? options.bottom.first?.id)
            : row[min(slot.index, row.count - 1)].id
    }

    func resetRows() {
        let defaults = Options()
        var layout = options
        layout[.top] = defaults.top
        layout[.bottom] = defaults.bottom
        options = layout
        selectedID = layout.top.first?.id
    }

    func preview(_ event: PadEvent) {
        switch event {
        case .tap(let button):
            highlighted = button.id
            control = nil
            feedback = button.hint
        case .move(let side, let delta):
            highlighted = nil
            control = side
            feedback = side.label + (delta > 0 ? " ↑" : " ↓")
        }
        clear?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.feedback = nil
            self?.highlighted = nil
            self?.control = nil
        }
        clear = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.85, execute: work)
    }
}
