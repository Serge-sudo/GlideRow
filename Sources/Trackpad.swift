import AppKit
import ApplicationServices

/// Let the Mac handle keys. Only read the modifier flags for a touch, and
/// filter clicks, movement, or scrolling that duplicate an active pad control.
final class Trackpad {
    private static weak var active: Trackpad?
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    private var gestures = Gestures()
    private var scroll = ScrollFilter()
    private var pairedMouseUp = false
    private var contactDown = false
    private var skipContact = false
    var options = Options() {
        didSet { if oldValue != options { cancelStroke() } }
    }
    var emit: ((PadEvent) -> Void)?

    enum Failure: Error { case eventTap, device }

    func start() throws {
        guard tap == nil else { return }
        let types: [CGEventType] = [.mouseMoved, .leftMouseDown, .leftMouseUp, .leftMouseDragged, .scrollWheel]
        let mask = types.reduce(CGEventMask(0)) { $0 | (1 << $1.rawValue) }
        guard let port = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap,
            options: .defaultTap, eventsOfInterest: mask, callback: { _, type, event, _ in
                let original = Unmanaged.passUnretained(event)
                guard let pad = Trackpad.active else { return original }
                if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                    pad.reset()
                    if let port = pad.tap { CGEvent.tapEnable(tap: port, enable: true) }
                    return original
                }
                return pad.filter(type, event) ? nil : original
            }, userInfo: nil),
            let runSource = CFMachPortCreateRunLoopSource(nil, port, 0) else {
            throw Failure.eventTap
        }
        tap = port
        source = runSource
        Trackpad.active = self
        CFRunLoopAddSource(CFRunLoopGetMain(), runSource, .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)
        guard EdgeStart({ count, x, y, time in
            Trackpad.active?.touch(count: Int(count), x: x, y: y, time: time)
        }) else {
            stop()
            throw Failure.device
        }
    }

    func stop() {
        guard tap != nil else { return }
        Trackpad.active = nil
        EdgeStop()
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        if let tap { CFMachPortInvalidate(tap) }
        source = nil
        tap = nil
        pairedMouseUp = false
        contactDown = false
        skipContact = false
        reset()
    }

    // Never let the second half of a preview stroke fire a real shortcut.
    func cancelStroke() {
        skipContact = contactDown
        reset()
    }

    private func reset() {
        gestures = Gestures()
        scroll = ScrollFilter()
    }

    private func matches(_ flags: CGEventFlags) -> Bool {
        guard flags.contains(.maskCommand),
              flags.intersection([.maskShift, .maskControl, .maskAlternate]).isEmpty else { return false }
        // NX_DEVICELCMDKEYMASK and NX_DEVICERCMDKEYMASK, IOKit/hidsystem/IOLLEvent.h
        switch options.key {
        case .either: return true
        case .left: return flags.rawValue & 0x08 != 0
        case .right: return flags.rawValue & 0x10 != 0
        }
    }

    private func touch(count: Int, x: Double, y: Double, time: Double) {
        contactDown = count > 0
        if skipContact {
            skipContact = contactDown
            return
        }
        let held = matches(CGEventSource.flagsState(.combinedSessionState))
        if let output = gestures.touch(count: count, x: x, y: y, at: time,
                                       held: held, options: options) {
            emit?(output)
        }
    }

    private func filter(_ type: CGEventType, _ event: CGEvent) -> Bool {
        if type == .leftMouseUp {
            defer { pairedMouseUp = false }
            return pairedMouseUp
        }
        if type == .leftMouseDragged { return pairedMouseUp }

        let now = ProcessInfo.processInfo.systemUptime
        let held = matches(event.flags)
        let recent = now - gestures.lastFrame < 0.10
        switch type {
        case .mouseMoved:
            return held && recent && gestures.ownsPointer
        case .leftMouseDown:
            pairedMouseUp = held && ((recent && gestures.ownsPointer) || now <= gestures.buttonUntil)
            return pairedMouseUp
        case .scrollWheel:
            guard options.twoFingers, let ns = NSEvent(cgEvent: event),
                  ns.hasPreciseScrollingDeltas, !ns.phase.isEmpty || !ns.momentumPhase.isEmpty else {
                return false
            }
            return scroll.shouldBlock(at: now, active: held && recent && gestures.ownsScroll && ns.scrollingDeltaY != 0,
                begins: ns.phase.contains(.began) || ns.phase.contains(.mayBegin),
                momentum: !ns.momentumPhase.isEmpty,
                endsMomentum: !ns.momentumPhase.intersection([.ended, .cancelled]).isEmpty,
                horizontal: abs(ns.scrollingDeltaX) > abs(ns.scrollingDeltaY))
        default: return false
        }
    }
}
