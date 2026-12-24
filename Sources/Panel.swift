import SwiftUI

struct PadPanel: View {
    @ObservedObject var state: AppState
    @ObservedObject private var updates = UpdateChecker.shared
    var openEditor: (UUID?, PadRow?) -> Void

    private var active: Bool { state.status == .ready }
    private var statusText: String {
        switch state.status {
        case .ready: return "Pause"
        case .paused: return "Enable"
        case .permission: return "Open Settings"
        case .unavailable, .disconnected: return "Retry"
        }
    }
    private var help: String? {
        switch state.status {
        case .paused, .permission:
            return "Enable gestures to use your layout across apps. EdgeKeys needs Accessibility access to send shortcuts and keep the pointer still."
        case .unavailable: return "The built-in trackpad could not be opened. Check that your MacBook is awake and its lid is open."
        case .disconnected: return "Check access in Privacy & Security, then retry or reopen EdgeKeys."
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
                Button(statusText) {
                    if active { state.pause() } else { state.enable(prompt: true) }
                }
                .buttonStyle(.borderedProminent).tint(active ? .secondary : .indigo)
                .controlSize(.large)
            }
            if let help {
                Text(help).font(.system(size: 12)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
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
