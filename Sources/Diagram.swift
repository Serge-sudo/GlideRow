import SwiftUI

// Use the property wrapper for command line toolchains without the SwiftUI macro plug-in.
typealias ViewState<Value> = SwiftUI.State<Value>

struct PadDiagram: View {
    let options: Options
    var levels: [Control: Double] = [:]
    var muted = false
    var editing = false
    var selected: UUID?
    var highlighted: UUID?
    var control: Control?
    var feedback: String?
    var select: (PadRow, PadButton?) -> Void
    @ViewState private var hover: UUID?

    var body: some View {
        GeometryReader { proxy in
            let large = proxy.size.width >= 400
            let height = proxy.size.height
            let side = proxy.size.width * Gestures.edge
            HStack(spacing: 0) {
                strip(left: true, size: side)
                VStack(spacing: 0) {
                    buttons(.top, height: height * (1 - Gestures.top), large: large)
                    center
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    buttons(.bottom, height: height * Gestures.bottom, large: large)
                }
                strip(left: false, size: side)
            }
            .frame(width: proxy.size.width, height: height)
        }
        .background {
            ZStack {
                LinearGradient(colors: [Color(red: 0.16, green: 0.18, blue: 0.26),
                                        Color(red: 0.067, green: 0.07, blue: 0.115)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                RadialGradient(colors: [.indigo.opacity(0.17), .clear], center: .center,
                               startRadius: 8, endRadius: 185)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(.white.opacity(0.15), lineWidth: 1))
        .foregroundStyle(.white)
        .environment(\.colorScheme, .dark)
    }

    private var center: some View {
        let hovered = (options.top + options.bottom).first { $0.id == hover }
        return VStack(spacing: 6) {
            Text(feedback ?? hovered?.label ?? (editing ? "Button layout" : "Hold \(options.key.instruction)"))
                .font(.system(size: editing ? 20 : 17, weight: .semibold, design: .rounded))
                .minimumScaleFactor(0.66).lineLimit(1)
            Text(feedback != nil ? "Preview only" : hovered != nil
                    ? "Click to edit" : editing ? "Click any button to edit it" : "Slide an edge or tap a button")
                .font(.system(size: editing ? 12.5 : 11.5)).foregroundStyle(.white.opacity(0.7))
                .lineLimit(1).minimumScaleFactor(0.8)
        }.padding(.horizontal, 6)
    }

    private func buttons(_ row: PadRow, height: Double, large: Bool) -> some View {
        let entries = options[row]
        return GeometryReader { proxy in
            if entries.isEmpty {
                Button { select(row, nil) } label: {
                    Label("Add \(row.title.lowercased()) button", systemImage: "plus")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.white.opacity(0.84))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
                        .contentShape(Rectangle())
                }.buttonStyle(.plain)
            } else {
                let width = proxy.size.width / CGFloat(entries.count)
                HStack(spacing: 0) {
                    ForEach(entries) { key in
                        let chosen = selected == key.id
                        let active = highlighted == key.id
                        let bg: Color = active ? .mint : chosen ? .indigo : .white.opacity(hover == key.id ? 0.23 : 0.12)
                        Button { select(row, key) } label: {
                            VStack(spacing: 2) {
                                if key.action == .shortcut, key.symbol.isEmpty, let chord = key.chord {
                                    Text(width >= 56 ? chord.display : chord.key)
                                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                                        .lineLimit(1).minimumScaleFactor(0.62)
                                } else if key.action == .application && key.symbol.isEmpty && key.appURL != nil {
                                    Text(String(key.title.prefix(2))).font(.system(size: 14, weight: .semibold))
                                } else {
                                    Image(systemName: key.icon)
                                        .font(.system(size: large ? 15 : 13, weight: .semibold))
                                }
                                if large && width >= 64 {
                                    Text(key.isOn ? key.label : "Off").font(.system(size: 10, weight: .medium))
                                        .lineLimit(1).minimumScaleFactor(0.78)
                                }
                            }
                            .foregroundStyle(active ? Color.black : .white.opacity(key.isOn ? 1 : 0.5))
                            .padding(.horizontal, 2).frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(bg, in: RoundedRectangle(cornerRadius: 8))
                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(.white.opacity(chosen ? 0.46 : 0.07)))
                            .overlay(alignment: .topTrailing) {
                                if key.isOn && !key.isConfigured {
                                    Circle().fill(.orange).frame(width: 6, height: 6).padding(4)
                                }
                            }
                            .padding(.horizontal, 2)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain).frame(width: width, height: proxy.size.height)
                        .accessibilityLabel("\(row.title) row, \(key.hint)").help(key.hint)
                        .onHover { inside in
                            if inside { hover = key.id } else if hover == key.id { hover = nil }
                        }
                    }
                }
            }
        }
        .padding(row == .top ? .top : .bottom, 7)
        .frame(height: height)
    }

    private func strip(left: Bool, size: Double) -> some View {
        let which = options.side(left: left)
        let color = which == .brightness ? Color(red: 1, green: 0.76, blue: 0.37) : Color(red: 0.47, green: 0.83, blue: 1)
        let silent = which == .volume && muted
        let value = silent ? 0 : levels[which]
        return VStack(spacing: 7) {
            Image(systemName: "chevron.up")
            Spacer()
            Image(systemName: silent ? "speaker.slash.fill" : which.icon)
                .font(.system(size: 20, weight: .semibold))
            if let value {
                Text(value.formatted(.percent.precision(.fractionLength(0))))
                    .font(.system(size: 12, weight: .medium)).monospacedDigit()
            } else if editing {
                Text(which.label).font(.system(size: 10, weight: .medium))
                    .lineLimit(1).minimumScaleFactor(0.75)
            }
            Spacer()
            Image(systemName: "chevron.down")
        }
        .font(.system(size: 11, weight: .bold))
        .padding(.vertical, 13)
        .frame(maxWidth: .infinity)
        .background {
            GeometryReader { proxy in
                ZStack(alignment: .bottom) {
                    color.opacity(control == which ? 0.46 : 0.14)
                    color.opacity(0.17).frame(height: proxy.size.height * (value ?? 0))
                }
            }.clipShape(RoundedRectangle(cornerRadius: 13))
        }
        .padding(7)
        .frame(width: size)
        .foregroundStyle(color)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(which.label)
    }
}
