import SwiftUI

struct PadPanel: View {
    @ObservedObject var state: AppState
    @ObservedObject private var updates = UpdateChecker.shared
    var openEditor: (UUID?, PadRow?) -> Void

    private var active: Bool { state.status == .ready }
    private var help: String? {
        switch state.status {
        case .paused:
            if state.access.location != .installed { return state.moveHint }
            return "Enable gestures to use your buttons and sliders across apps. You can edit your layout while paused."
        case .permission:
            if state.access.location != .installed { return state.moveHint }
            if state.checkedManually {
                return "Still waiting. If EdgeKeys is already on, remove its old entry and use + to add the copy shown in Finder. Then reopen EdgeKeys."
            }
            return "Turn on EdgeKeys in Privacy & Security → \(GestureAccess.paneName()). EdgeKeys checks again automatically."
        case .connecting: return "Access granted. Connecting the pointer filter…"
        case .unavailable: return "The built-in trackpad could not be opened. Check that your MacBook is awake and its lid is open."
        case .disconnected: return "Access was granted, but the pointer filter didn’t start. Try again, or quit and reopen EdgeKeys."
        case .ready: return nil
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: "rectangle.split.3x1")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(.white)
                    .frame(width: 38, height: 38)
                    .background(.indigo.gradient, in: RoundedRectangle(cornerRadius: 11))
                VStack(alignment: .leading, spacing: 2) {
                    Text("EdgeKeys").font(.system(size: 17, weight: .semibold))
                    HStack(spacing: 5) {
                        Circle().fill(active ? Color.green : Color.secondary).frame(width: 6, height: 6)
                        Text(state.status.rawValue).font(.caption).foregroundStyle(.secondary)
                    }
                }
                Spacer()
                Button(state.gestureButtonTitle) { state.performGestureButton() }
                    .buttonStyle(.borderedProminent).tint(active ? .secondary : .indigo)
                    .foregroundStyle(.white)
                    .controlSize(.large)
            }
            if let help {
                Text(help).font(.system(size: 12)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            if state.status == .permission || (state.status == .paused && state.access.location != .installed) {
                HStack(spacing: 16) {
                    if state.status == .permission && state.access.location != .temporary {
                        Button("Open Settings") { state.openSettings() }
                    }
                    Button(state.access.location == .temporary ? "Show Downloads" : "Show in Finder") {
                        state.revealCopy()
                    }
                    .help(Bundle.main.bundleURL.path)
                    if state.status == .permission {
                        Spacer()
                        Button("Pause") { state.pause() }
                    }
                }
                .buttonStyle(.link)
                .font(.callout)
            }
            PadDiagram(options: state.options, levels: state.levels, muted: state.muted) { row, button in
                openEditor(button?.id, button == nil ? row : nil)
            }.frame(height: 212)
            Button { openEditor(nil, nil) } label: {
                HStack(spacing: 8) {
                    Image(systemName: "slider.horizontal.3").foregroundStyle(Color.indigo)
                    Text("Edit buttons").fontWeight(.medium)
                    Spacer()
                    Text("\(state.options.top.count) top · \(state.options.bottom.count) bottom").foregroundStyle(.secondary)
                    Image(systemName: "chevron.right").foregroundStyle(.secondary).font(.caption)
                }
                .padding(.horizontal, 12).frame(height: 36)
                .background(.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
                .contentShape(Rectangle())
            }.buttonStyle(.plain)
            Divider()
            HStack {
                Text("Command key")
                Spacer()
                Picker("Command key", selection: $state.options.key) {
                    ForEach(CommandKey.allCases, id: \.self) { key in Text(key.rawValue).tag(key) }
                }
                .labelsHidden().pickerStyle(.segmented).frame(width: 180)
            }
            toggle("Swap sides", isOn: $state.options.swap)
            VStack(alignment: .leading, spacing: 4) {
                toggle("Two-finger Command-scroll", isOn: $state.options.twoFingers)
                Text(state.options.twoFingers
                    ? "Use either half of the trackpad, including the center."
                    : "Only one-finger slides along the edges adjust levels.")
                    .foregroundStyle(.secondary).font(.caption)
            }
            HStack(spacing: 14) {
                Text("Sensitivity")
                Slider(value: $state.options.sensitivity, in: 0.5...2, step: 0.1)
                    .accessibilityLabel("Sensitivity")
                Text(String(format: "%.1f×", state.options.sensitivity)).monospacedDigit()
                    .frame(width: 37, alignment: .trailing)
            }
            Divider()
            HStack {
                Text("v\(updates.version)").font(.caption).foregroundStyle(.secondary)
                Button(updates.checking ? "Checking…" : "Check for Updates…") { updates.check() }
                    .buttonStyle(.link)
                    .disabled(updates.checking)
                    .help("Check GitHub for a newer version of EdgeKeys")
                Spacer()
                Button("Quit") { NSApp.terminate(nil) }.buttonStyle(.plain).keyboardShortcut("q")
            }
        }
        .tint(.indigo)
        .padding(18)
        .frame(width: 396)
    }

    private func toggle(_ title: String, isOn: Binding<Bool>) -> some View {
        HStack { Text(title); Spacer(); Toggle(title, isOn: isOn).labelsHidden().toggleStyle(.switch).controlSize(.small) }
    }
}
