import SwiftUI

@main
final class EdgeKeys: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private let state = AppState()
    private let popover = NSPopover()
    private var editorWindow: NSWindow?
    private var item: NSStatusItem!

    static func main() {
        let app = NSApplication.shared
        let delegate = EdgeKeys()
        app.setActivationPolicy(.accessory)
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        makeMenu()
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = item.button {
            button.image = NSImage(systemSymbolName: "rectangle.split.3x1", accessibilityDescription: "EdgeKeys")
                ?? NSImage(systemSymbolName: "command", accessibilityDescription: "EdgeKeys")
            button.toolTip = "EdgeKeys"
            button.target = self
            button.action = #selector(toggle)
        }
        popover.behavior = .transient
        let panel = PadPanel(state: state) { [weak self] selected, adding in
            self?.editButtons(selected, adding: adding)
        }
        let controller = NSHostingController(rootView: panel)
        controller.sizingOptions = [.preferredContentSize]
        popover.contentViewController = controller
        let notifications = NSWorkspace.shared.notificationCenter
        notifications.addObserver(self, selector: #selector(wake), name: NSWorkspace.didWakeNotification, object: nil)
        notifications.addObserver(self, selector: #selector(sleep), name: NSWorkspace.willSleepNotification, object: nil)
        state.restore()
        if state.status != .ready { DispatchQueue.main.async { self.show() } }
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        state.recheckAccess()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        show()
        return true
    }

    @objc private func wake() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { self.state.wake() }
    }
    @objc private func sleep() { state.stop() }

    @MainActor @objc private func checkForUpdates() { UpdateChecker.shared.check() }

    @objc private func toggle() {
        if popover.isShown { popover.performClose(nil) } else { show() }
    }

    private func show() {
        if let editorWindow { bringForward(editorWindow); return }
        guard let button = item.button else { return }
        state.refresh()
        if let size = popover.contentViewController?.view.fittingSize { popover.contentSize = size }
        NSApp.activate()
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
    }

    private func editButtons(_ selection: UUID?, adding row: PadRow?) {
        if let editorWindow { bringForward(editorWindow); return }
        popover.performClose(nil)
        let draft = state.beginEditing(selection)
        if let row { draft.add(row) }
        let view = LayoutEditor(draft: draft, state: state) { [weak self] save in
            if save {
                self?.state.finishEditing(save: true)
                self?.editorWindow?.close()
            } else {
                self?.editorWindow?.performClose(nil)
            }
        }
        let controller = NSHostingController(rootView: view)
        let window = NSWindow(contentViewController: controller)
        window.title = "EdgeKeys — Edit buttons"
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.setContentSize(controller.view.fittingSize)
        window.center()
        window.delegate = self
        editorWindow = window
        bringForward(window)
    }

    private func bringForward(_ window: NSWindow) {
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        sender !== editorWindow || mayDiscard()
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        mayDiscard() ? .terminateNow : .terminateCancel
    }

    private func mayDiscard() -> Bool {
        guard let draft = state.editor, draft.options != state.options else { return true }
        let alert = NSAlert()
        alert.messageText = "Discard changes to your buttons?"
        alert.informativeText = "Choose Keep Editing to finish and save this layout."
        alert.addButton(withTitle: "Keep Editing")
        alert.addButton(withTitle: "Discard Changes")
        return alert.runModal() == .alertSecondButtonReturn
    }

    func windowWillClose(_ notification: Notification) {
        guard let window = notification.object as? NSWindow, window === editorWindow else { return }
        state.finishEditing(save: false)
        editorWindow = nil
        NSApp.hide(nil)
    }

    // Accessory applications do not get an Edit menu from a storyboard.
    private func makeMenu() {
        let bar = NSMenu()
        let appMenu = NSMenu(title: "EdgeKeys")
        bar.addItem(withTitle: "EdgeKeys", action: nil, keyEquivalent: "").submenu = appMenu
        appMenu.addItem(withTitle: "Check for Updates…", action: #selector(checkForUpdates), keyEquivalent: "").target = self
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Quit EdgeKeys", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        let edit = NSMenu(title: "Edit")
        bar.addItem(withTitle: "Edit", action: nil, keyEquivalent: "").submenu = edit
        for (title, action, key) in [("Undo", "undo:", "z"), ("Redo", "redo:", "Z"),
                                      ("Cut", "cut:", "x"), ("Copy", "copy:", "c"),
                                      ("Paste", "paste:", "v"), ("Select All", "selectAll:", "a")] {
            edit.addItem(withTitle: title, action: NSSelectorFromString(action), keyEquivalent: key)
        }
        let window = NSMenu(title: "Window")
        bar.addItem(withTitle: "Window", action: nil, keyEquivalent: "").submenu = window
        window.addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        NSApp.mainMenu = bar
    }

    func applicationWillTerminate(_ notification: Notification) {
        state.stop()
        NSWorkspace.shared.notificationCenter.removeObserver(self)
    }
}
