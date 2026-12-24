import SwiftUI
import UniformTypeIdentifiers

struct LayoutEditor: View {
    @ObservedObject var draft: LayoutDraft
    @ObservedObject var state: AppState
    var close: (Bool) -> Void
    @ViewState private var reset = false
    @ViewState private var recording = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Text("Your trackpad").font(.system(size: 22, weight: .semibold))
                        Spacer()
                        Label("Preview", systemImage: "hand.tap")
                            .font(.system(size: 12, weight: .medium)).foregroundStyle(.indigo)
                    }
                    rowHeader(.top)
                    PadDiagram(options: draft.options, editing: true, selected: draft.selectedID,
                               highlighted: draft.highlighted, control: draft.control, feedback: draft.feedback) { row, key in
                        if let key { draft.selectedID = key.id } else { draft.add(row) }
                    }
                    .frame(height: 254)
                    rowHeader(.bottom)
                    Divider()
                    HStack(alignment: .top, spacing: 9) {
                        Image(systemName: "info.circle").foregroundStyle(.secondary)
                        VStack(alignment: .leading, spacing: 5) {
                            Text(previewHint)
                                .font(.system(size: 12.5)).foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                            if state.status == .permission && state.access.location != .temporary {
                                Button("Open Settings") { state.openSettings() }.buttonStyle(.link)
                            }
                        }
                        if state.status != .ready {
                            Button(state.gestureButtonTitle) { state.performGestureButton() }
                        }
                    }
                    Spacer(minLength: 0)
                }
                .padding(24).frame(width: 486)
                Divider()
                Group {
                    if let slot = draft.position {
                        let button = draft.options[slot.row][slot.index]
                        Inspector(draft: draft, key: draft.binding(for: button), recording: $recording,
                                  row: slot.row, index: slot.index)
                            .id(button.id)
                    } else {
                        ContentUnavailableView("No buttons yet", systemImage: "rectangle.split.3x1",
                            description: Text("Add a button to either row to get started."))
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(.primary.opacity(0.035))
            }.frame(height: 506)
            Divider()
            HStack(spacing: 12) {
                Button("Reset rows…") { reset = true }
                    .alert("Restore the default buttons?", isPresented: $reset) {
                        Button("Reset rows", role: .destructive) { draft.resetRows() }
                        Button("Cancel", role: .cancel) {}
                    } message: { Text("Both rows will reset. Your side controls and sensitivity will stay the same.") }
                Spacer()
                if let incomplete = draft.incomplete, let slot = draft.options.location(of: incomplete.id) {
                    Button {
                        draft.selectedID = incomplete.id
                    } label: {
                        Label("Finish \(slot.row.title.lowercased()) button \(slot.index + 1)", systemImage: "exclamationmark.circle")
                            .font(.callout).foregroundColor(.orange)
                    }.buttonStyle(.plain)
                }
                Button("Cancel") { close(false) }.keyboardShortcut(.cancelAction)
                Button("Save layout") { close(true) }
                    .keyboardShortcut(.defaultAction).buttonStyle(.borderedProminent)
                    .disabled(draft.incomplete != nil || recording)
            }.padding(.horizontal, 22).frame(height: 62).controlSize(.large)
        }
        .frame(width: 830)
        .tint(.indigo)
    }

    private var previewHint: String {
        switch state.status {
        case .ready:
            return "Hold \(draft.options.key.instruction) and tap your trackpad to preview. Actions stay paused while this window is open."
        case .permission:
            if state.access.location != .installed { return state.moveHint }
            if state.checkedManually { return "If EdgeKeys is already on, re-add the current copy in Settings." }
            return "Turn on EdgeKeys in Privacy & Security → \(GestureAccess.paneName())."
        case .connecting: return "Access granted. Connecting the pointer filter…"
        case .unavailable: return "Built-in trackpad unavailable. Open your MacBook and retry."
        case .disconnected: return "The pointer filter couldn’t start. Retry or reopen EdgeKeys."
        case .paused: return "Enable gestures to try this layout. Buttons and sliders only preview while you edit."
        }
    }

    private func rowHeader(_ row: PadRow) -> some View {
        let count = draft.options[row].count
        return HStack(spacing: 7) {
            Text("\(row.title) row").fontWeight(.semibold)
            Text("\(count) of \(Options.maxButtons)").font(.callout).foregroundStyle(.secondary).monospacedDigit()
            Spacer()
            Button { draft.add(row) } label: {
                Label("Add button", systemImage: "plus")
            }
            .disabled(count >= Options.maxButtons)
            .accessibilityLabel("Add button to \(row.title.lowercased()) row")
            .help(count < Options.maxButtons ? "Add to the end of the row" : "This row is full")
        }
    }
}

private struct Inspector: View {
    @ObservedObject var draft: LayoutDraft
    @Binding var key: PadButton
    @Binding var recording: Bool
    let row: PadRow
    let index: Int

    private enum Kind: String, CaseIterable {
        case preset = "Action", shortcut = "Shortcut", application = "Open app"
    }
    private var kind: Binding<Kind> {
        Binding(get: {
            switch key.action {
            case .shortcut: return .shortcut
            case .application: return .application
            default: return .preset
            }
        }, set: { choice in
            recording = false
            switch choice {
            case .shortcut: draft.setType(.shortcut, for: key)
            case .application: draft.setType(.application, for: key)
            case .preset: draft.setType(nil, for: key)
            }
        })
    }

    private var other: PadRow { row == .top ? .bottom : .top }
    private var hint: String {
        if !key.isOn { return "This space stays empty without shifting other buttons." }
        switch key.action {
        case .shortcut: return key.chord == nil ? "Record a key, or use the keyboard menu to pick a special key." : "Click a modifier to add or remove it."
        case .application: return "Open this app or bring its window forward."
        case .screenshot: return "Opens the screenshot toolbar with ⇧⌘5."
        case .mute: return "Toggle mute on the current audio output."
        case .previous, .playPause, .next: return "Control playback in the current media app."
        case .dim, .brighten: return "Adjust the built-in display by one step."
        case .volumeUp, .volumeDown: return "Adjust the current output volume by one step."
        case .spotlight, .emoji: return "Uses the Mac shortcut \(key.action.shortcut?.display ?? "")."
        default: return "Send \(key.action.shortcut?.display ?? "") to the active app."
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("\(row.title) button \(index + 1)").font(.system(size: 18, weight: .semibold))
                Spacer()
                Toggle("Enabled", isOn: Binding(get: { key.isOn }, set: { enabled in
                    if enabled && key.action == .none { key.assign(.shortcut) }
                    key.isOn = enabled
                })).toggleStyle(.switch).controlSize(.small).font(.callout)
            }
            Picker("Button type", selection: kind) {
                ForEach(Kind.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }.labelsHidden().pickerStyle(.segmented).controlSize(.large)
            VStack(alignment: .leading, spacing: 6) {
                assignment.frame(height: 36)
                if key.action == .shortcut && key.chord != nil {
                    ModifierButtons(chord: $key.chord).disabled(recording)
                }
                Text(hint).foregroundStyle(.secondary).font(.callout)
                    .fixedSize(horizontal: false, vertical: true).frame(height: 32, alignment: .top)
            }
            Divider()
            VStack(alignment: .leading, spacing: 7) {
                Text("Button name").fontWeight(.medium)
                TextField(key.title, text: Binding(get: { key.name }, set: { key.name = String($0.prefix(24)) }))
                    .textFieldStyle(.roundedBorder).controlSize(.large)
            }
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Icon").fontWeight(.medium)
                    Spacer()
                    Button("Use default") { key.symbol = "" }
                        .buttonStyle(.link).font(.callout).disabled(key.symbol.isEmpty)
                }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 5), count: 8), spacing: 5) {
                    ForEach(Self.symbols, id: \.self) { symbol in
                        let chosen = key.icon == symbol
                        Button { key.symbol = symbol } label: {
                            Image(systemName: symbol).font(.system(size: 14, weight: .medium))
                                .foregroundStyle(chosen ? Color.white : Color.primary)
                                .frame(maxWidth: .infinity, minHeight: 29)
                                .background(chosen ? Color.indigo : .primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 7))
                                .contentShape(Rectangle())
                        }.buttonStyle(.plain).help(symbol.replacingOccurrences(of: ".", with: " "))
                    }
                }
            }
            Spacer(minLength: 0)
            Divider()
            HStack(spacing: 7) {
                Button { draft.move(to: row, index: index - 1) } label: { Image(systemName: "arrow.left") }
                    .disabled(index == 0).help("Move left").accessibilityLabel("Move left")
                Button { draft.move(to: row, index: index + 1) } label: { Image(systemName: "arrow.right") }
                    .disabled(index + 1 >= draft.options[row].count).help("Move right").accessibilityLabel("Move right")
                Button {
                    draft.move(to: other, index: min(index, draft.options[other].count))
                } label: {
                    Label("To \(other.title.lowercased())", systemImage: row == .top ? "arrow.down" : "arrow.up")
                }
                .disabled(draft.options[other].count >= Options.maxButtons)
                .help("Move this button to the other row")
                Spacer(minLength: 2)
                Button(role: .destructive) { draft.remove() } label: {
                    Image(systemName: "trash").foregroundStyle(.red)
                }.help("Remove button").accessibilityLabel("Remove button")
            }
        }
        .padding(24)
    }

    @ViewBuilder private var assignment: some View {
        switch kind.wrappedValue {
        case .shortcut:
            HStack(spacing: 7) {
                ShortcutRecorder(chord: $key.chord, recording: $recording)
                Menu {
                    ForEach(KeyChord.specialKeys, id: \.0) { group in
                        Menu(group.0) {
                            ForEach(group.1, id: \.self) { code in
                                if let choice = KeyChord.capture(code: code, flags: [], characters: nil) {
                                    Button(choice.key) {
                                        key.chord = KeyChord(keyCode: code, modifiers: key.chord?.modifiers ?? 0, key: choice.key)
                                    }
                                }
                            }
                        }
                    }
                } label: { Image(systemName: "keyboard").frame(width: 30, height: 30) }
                .menuStyle(.button).menuIndicator(.hidden)
                .accessibilityLabel("Choose a special key").help("Choose a special key")
            }
        case .application:
            Button {
                let picker = NSOpenPanel()
                picker.title = "Choose an application"
                picker.prompt = "Choose"
                picker.directoryURL = URL(fileURLWithPath: "/Applications", isDirectory: true)
                picker.allowedContentTypes = [.applicationBundle]
                picker.canChooseDirectories = false
                picker.canChooseFiles = true
                picker.allowsMultipleSelection = false
                if picker.runModal() == .OK, let url = picker.url { key.appURL = url }
            } label: {
                HStack {
                    Image(systemName: "app")
                    Text(key.appURL == nil ? "Choose application…" : key.title).lineLimit(1)
                    Spacer()
                    Image(systemName: "folder")
                }.frame(maxWidth: .infinity)
            }.controlSize(.large)
        case .preset:
            Menu {
                ForEach(PadAction.groups, id: \.0) { group in
                    Menu(group.0) {
                        ForEach(group.1) { choice in
                            Button { key.assign(choice) } label: {
                                Label(choice.label, systemImage: key.action == choice ? "checkmark" : choice.icon)
                            }
                        }
                    }
                }
            } label: {
                HStack(spacing: 9) {
                    Image(systemName: key.action.icon).foregroundStyle(.indigo)
                    Text(key.action.label).fontWeight(.medium)
                    Spacer()
                    if let preset = key.action.shortcut {
                        Text(preset.display).foregroundStyle(.secondary)
                    }
                    Image(systemName: "chevron.up.chevron.down").font(.caption)
                }.padding(.horizontal, 12).frame(maxWidth: .infinity, minHeight: 34)
                    .background(.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 9))
                    .contentShape(Rectangle())
            }.menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden)
        }
    }

    private static let symbols = [
        "command", "keyboard", "option", "return", "arrow.left", "arrow.right", "arrow.up", "arrow.down",
        "star.fill", "heart.fill", "bolt.fill", "moon.fill", "music.note", "camera.fill", "mic.fill", "bell.fill",
        "globe", "terminal", "curlybraces", "paperplane.fill", "folder.fill", "doc.on.doc", "pencil", "scissors"
    ]
}
