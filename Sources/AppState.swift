import AppKit
import SwiftUI

final class AppState: ObservableObject {
    enum Status: String {
        case paused = "Paused"
        case permission = "Waiting for access"
        case connecting = "Connecting…"
        case ready = "Active"
        case unavailable = "Trackpad unavailable"
        case disconnected = "Reconnect required"
    }

    @Published var options: Options {
        didSet {
            pad.options = options
            if let data = try? JSONEncoder().encode(options) {
                preferences.set(data, forKey: "options")
            }
        }
    }
    @Published private(set) var status = Status.paused
    @Published private(set) var levels: [Control: Double] = [:]
    @Published private(set) var muted = false
    let hud = HUD()
    private let pad = Trackpad()
    private let controls = SystemControls()
    let access: GestureAccess
    private var permissionTimer: Timer?
    private var requested = false
    private var suspended = false
    private var prompted = false
    private var permissionChecks = 0
    private var tapRetries = 0
    @Published private(set) var checkedManually = false
    private let preferences: UserDefaults
    private(set) var editor: LayoutDraft?
    private var pending: [Control: Double] = [:]
    private var scheduled: DispatchWorkItem?

    init(preferences: UserDefaults = .standard, access: GestureAccess = GestureAccess()) {
        self.access = access
        self.preferences = preferences
        let data = preferences.data(forKey: "options")
        if let data, let saved = try? JSONDecoder().decode(Options.self, from: data) {
            options = saved
        } else {
            options = Options()
        }
        pad.options = options
        pad.emit = { [weak self] event in self?.receive(event) }
    }

    func beginEditing(_ selected: UUID?) -> LayoutDraft {
        if let editor { return editor }
        cancelPending()
        pad.cancelStroke()
        let draft = LayoutDraft(options, selected: selected)
        draft.onChange = { [weak self] layout in self?.pad.options = layout }
        editor = draft
        return draft
    }

    func finishEditing(save: Bool) {
        guard let editor else { return }
        editor.onChange = nil
        pad.cancelStroke()
        if save && editor.incomplete == nil {
            options = editor.saved
        } else {
            pad.options = options
        }
        self.editor = nil
    }

    func refresh() {
        levels[.volume] = controls.level(.volume)
        levels[.brightness] = controls.level(.brightness)
        muted = controls.isMuted()
        recheckAccess()
    }

    func restore() {
        guard preferences.bool(forKey: "enabled") else { return }
        requested = true
        connect()
    }

    // Only a deliberate Enable click can request the system dialog. An explicit
    // Settings visit is separate, so we never put two prompts on top of one another.
    func enable() {
        guard !suspended, status != .ready else { return }
        let firstAttempt = status == .paused
        requested = true
        preferences.set(true, forKey: "enabled")
        tapRetries = 0
        checkedManually = false
        connect()
        if firstAttempt && status == .permission && !prompted && access.location == .installed {
            prompted = true
            access.request()
        }
    }

    func openSettings() {
        recheckAccess()
        if status == .permission { access.openSettings() }
    }

    func recheckAccess(manual: Bool = false) {
        guard requested, !suspended else { return }
        switch status {
        case .permission:
            connect()
            if manual && status == .permission { checkedManually = true }
        case .ready:
            if !access.isTrusted() {
                disconnect()
                waitForAccess()
            }
        default: break
        }
    }

    private func connect() {
        guard requested, !suspended else { return }
        cancelCheck()
        guard access.isTrusted() else {
            waitForAccess()
            return
        }
        checkedManually = false
        permissionChecks = 0
        do {
            try access.start(pad)
            tapRetries = 0
            status = .ready
        } catch Trackpad.Failure.device {
            status = .unavailable
        } catch {
            // Trust can become visible before the WindowServer accepts an event tap.
            // A filter failure after approval must not trigger another privacy dialog.
            if !access.isTrusted() {
                waitForAccess()
            } else if tapRetries < 3 {
                tapRetries += 1
                status = .connecting
                scheduleCheck(after: 0.5 * Double(tapRetries))
            } else {
                status = .disconnected
            }
        }
    }

    private func waitForAccess() {
        if status != .permission { status = .permission }
        tapRetries = 0
        // Keep watching slow grants while the user is in Settings. Back off
        // after the first half minute, and stop completely on pause or sleep.
        permissionChecks += 1
        scheduleCheck(after: permissionChecks <= 30 ? 1 : 5)
    }

    private func cancelCheck() {
        permissionTimer?.invalidate()
        permissionTimer = nil
    }

    private func scheduleCheck(after delay: TimeInterval) {
        cancelCheck()
        let timer = Timer(timeInterval: delay, repeats: false) { [weak self] _ in
            self?.connect()
        }
        timer.tolerance = delay / 5
        permissionTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    func pause() {
        requested = false
        disconnect()
        status = .paused
        permissionChecks = 0
        checkedManually = false
        preferences.set(false, forKey: "enabled")
    }

    func stop() {
        suspended = true
        disconnect()
    }

    private func disconnect() {
        cancelCheck()
        cancelPending()
        access.stop(pad)
    }

    private func cancelPending() {
        scheduled?.cancel()
        scheduled = nil
        pending.removeAll()
        hud.hide()
    }

    func wake() {
        suspended = false
        guard requested else { return }
        disconnect()
        tapRetries = 0
        connect()
    }

    func receive(_ event: PadEvent) {
        if let editor {
            editor.preview(event)
            return
        }
        guard status == .ready else { return }
        switch event {
        case .move(let control, let delta):
            pending[control, default: 0] += delta
            guard scheduled == nil else { return }
            let job = DispatchWorkItem { [weak self] in
                guard let self else { return }
                self.scheduled = nil
                let moves = self.pending
                self.pending.removeAll()
                for (which, amount) in moves where amount != 0 {
                    let value = self.controls.adjust(which, by: amount)
                    self.levels[which] = value
                    if which == .volume { self.muted = self.controls.isMuted() }
                    self.hud.display(icon: which.icon, text: value == nil ? "\(which.label) unavailable" : which.label,
                                     level: value)
                }
            }
            scheduled = job
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.016, execute: job)
        case .tap(let button):
            controls.perform(button) { [weak self] sent in
                guard let self, self.status == .ready, self.editor == nil else { return }
                var label = button.label
                switch button.action {
                case .mute:
                    self.muted = self.controls.isMuted()
                    label = self.muted ? "Muted" : "Sound on"
                case .dim, .brighten, .volumeUp, .volumeDown:
                    self.refresh()
                default: break
                }
                self.hud.display(icon: button.icon, text: sent ? label : "Action unavailable", level: nil)
            }
        }
    }
}

final class HUD {
    private var panel: NSPanel?
    private var dismiss: DispatchWorkItem?
    private var model = Indicator()

    private final class Indicator: ObservableObject {
        @Published var icon = ""
        @Published var text = ""
        @Published var level: Double?
    }

    private struct IndicatorView: View {
        @ObservedObject var model: Indicator
        var body: some View {
            HStack(spacing: 12) {
                Image(systemName: model.icon).font(.system(size: 17, weight: .semibold)).frame(width: 22)
                if let level = model.level {
                    ProgressView(value: level).tint(.white).frame(width: 122)
                    Text(level.formatted(.percent.precision(.fractionLength(0))))
                        .monospacedDigit().frame(width: 45, alignment: .trailing)
                } else {
                    Text(model.text).lineLimit(1).truncationMode(.tail)
                }
            }
            .font(.system(size: 14, weight: .medium))
            .foregroundStyle(.white)
            .padding(.horizontal, 19).frame(height: 50)
            .background(.black.opacity(0.86), in: Capsule())
            .frame(width: 270, height: 64)
        }
    }

    func display(icon: String, text: String, level: Double?) {
        guard let screen = NSScreen.main else { return }
        if panel == nil {
            let box = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 270, height: 64),
                              styleMask: [.borderless, .nonactivatingPanel],
                              backing: .buffered, defer: false)
            box.contentView = NSHostingView(rootView: IndicatorView(model: model))
            box.backgroundColor = .clear
            box.isOpaque = false
            box.ignoresMouseEvents = true
            box.level = .statusBar
            box.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
            box.hidesOnDeactivate = false
            panel = box
        }
        model.icon = icon
        model.text = text
        model.level = level
        panel?.setFrameOrigin(NSPoint(x: screen.frame.midX - 135, y: screen.visibleFrame.minY + 42))
        panel?.orderFrontRegardless()
        dismiss?.cancel()
        let job = DispatchWorkItem { [weak self] in self?.panel?.orderOut(nil) }
        dismiss = job
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.85, execute: job)
    }

    func hide() {
        dismiss?.cancel()
        panel?.orderOut(nil)
    }
}
