import AppKit
import AudioToolbox
import IOKit.hidsystem


enum Control: String, CaseIterable {
    case brightness, volume

    var label: String { self == .brightness ? "Brightness" : "Volume" }
    var icon: String { self == .brightness ? "sun.max.fill" : "speaker.wave.2.fill" }
}

final class SystemControls {
    private let display = DisplayServices()

    func level(_ control: Control) -> Double? {
        switch control {
        case .brightness: display?.brightness()?.level
        case .volume: Output()?.volume()?.level
        }
    }

    func isMuted() -> Bool { Output()?.muted ?? false }

    func adjust(_ control: Control, by delta: Double) -> Double? {
        guard delta.isFinite else { return nil }
        if delta == 0 { return level(control) }
        switch control {
        case .brightness:
            guard let display, let current = display.brightness() else { return nil }
            let value = min(1, max(0, current.level + delta))
            return display.set(current.id, Float(value)) == 0 ? value : nil
        case .volume:
            guard let output = Output(), let current = output.volume() else { return nil }
            // Treat muted output as silence, regardless of the stored volume.
            // Always set the new level before releasing mute.
            let muted = output.muted == true
            if muted && delta < 0 { return 0 }
            let value = min(1, max(0, (muted ? 0 : current.level) + delta))
            guard current.property.write(Float(value)) else { return nil }
            if muted && value > 0 && !output.mute.write(0) { return nil }
            return value
        }
    }

    func perform(_ button: PadButton, completion: @escaping (Bool) -> Void) {
        guard button.enabled else { completion(false); return }
        if let key = button.action.shortcut {
            completion(key.send())
            return
        }
        switch button.action {
        case .shortcut: completion(button.chord?.send() == true)
        case .application:
            guard let url = button.appURL, Bundle(url: url)?.executableURL != nil else {
                completion(false)
                return
            }
            NSWorkspace.shared.openApplication(at: url, configuration: .init()) { app, error in
                let success = app != nil && error == nil
                DispatchQueue.main.async { completion(success) }
            }
        case .previous: completion(mediaKey(NX_KEYTYPE_PREVIOUS))
        case .playPause: completion(mediaKey(NX_KEYTYPE_PLAY))
        case .next: completion(mediaKey(NX_KEYTYPE_NEXT))
        case .mute:
            guard let output = Output(), let muted = output.muted else { completion(false); return }
            completion(output.mute.write(muted ? 0 : 1))
        case .volumeDown, .volumeUp:
            completion(adjust(.volume, by: button.action == .volumeUp ? 0.0625 : -0.0625) != nil)
        case .dim, .brighten:
            completion(adjust(.brightness, by: button.action == .brighten ? 0.0625 : -0.0625) != nil)
        default: completion(false)
        }
    }

    private func mediaKey(_ key: Int32) -> Bool {
        guard CGPreflightPostEventAccess() else { return false }
        // Encode only the media key's state, never the user's held Command key.
        func makeEvent(_ state: Int32) -> CGEvent? {
            let flags = Int(state) << 8
            return NSEvent.otherEvent(
                with: .systemDefined, location: .zero,
                modifierFlags: .init(rawValue: UInt(flags)),
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: 0, context: nil,
                subtype: Int16(NX_SUBTYPE_AUX_CONTROL_BUTTONS),
                data1: Int(key) << 16 | flags, data2: -1
            )?.cgEvent
        }
        guard let down = makeEvent(NX_KEYDOWN), let up = makeEvent(NX_KEYUP) else { return false }
        down.post(tap: .cghidEventTap)
        up.post(tap: .cghidEventTap)
        return true
    }
}

private struct Output {
    let id: AudioDeviceID

    init?() {
        let device = AudioProperty<AudioDeviceID>(
            AudioObjectID(kAudioObjectSystemObject),
            kAudioHardwarePropertyDefaultOutputDevice, scope: kAudioObjectPropertyScopeGlobal
        )
        guard let id = device.read(), id != kAudioObjectUnknown else { return nil }
        self.id = id
    }

    var mute: AudioProperty<UInt32> { AudioProperty(id, kAudioDevicePropertyMute) }
    var muted: Bool? { mute.read().map { $0 != 0 } }

    func volume() -> (property: AudioProperty<Float>, level: Double)? {
        // Virtual main also handles devices with separate left/right controls
        // without changing their stereo balance. Some drivers only expose scalar.
        for selector in [kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
                         kAudioDevicePropertyVolumeScalar] {
            let property = AudioProperty<Float>(id, selector)
            if let value = property.read(), value.isFinite {
                return (property, min(1, max(0, Double(value))))
            }
        }
        return nil
    }
}

private struct AudioProperty<Value: Numeric> {
    let device: AudioObjectID
    let address: AudioObjectPropertyAddress

    init(_ device: AudioObjectID, _ selector: AudioObjectPropertySelector,
         scope: AudioObjectPropertyScope = kAudioDevicePropertyScopeOutput) {
        self.device = device
        address = .init(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
    }

    func read() -> Value? {
        var address = address
        var value: Value = 0
        var size = UInt32(MemoryLayout<Value>.size)
        let status = withUnsafeMutableBytes(of: &value) { bytes in
            AudioObjectGetPropertyData(device, &address, 0, nil, &size, bytes.baseAddress!)
        }
        return status == noErr && size == MemoryLayout<Value>.size ? value : nil
    }

    func write(_ value: Value) -> Bool {
        var address = address
        var writable: DarwinBoolean = false
        guard AudioObjectIsPropertySettable(device, &address, &writable) == noErr,
              writable.boolValue else { return false }
        return withUnsafeBytes(of: value) { bytes in
            AudioObjectSetPropertyData(device, &address, 0, nil, UInt32(bytes.count), bytes.baseAddress!) == noErr
        }
    }
}

// This framework is private. Losing it in an OS update should only disable brightness.
private final class DisplayServices {
    typealias Getter = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32
    typealias Setter = @convention(c) (CGDirectDisplayID, Float) -> Int32

    private let library: UnsafeMutableRawPointer
    private let getLevel: Getter
    let set: Setter

    init?() {
        let path = "/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices"
        guard let library = dlopen(path, RTLD_LAZY | RTLD_LOCAL) else { return nil }
        guard let getter = dlsym(library, "DisplayServicesGetBrightness"),
              let setter = dlsym(library, "DisplayServicesSetBrightness") else {
            dlclose(library)
            return nil
        }
        self.library = library
        getLevel = unsafeBitCast(getter, to: Getter.self)
        set = unsafeBitCast(setter, to: Setter.self)
    }

    deinit { dlclose(library) }

    func brightness() -> (id: CGDirectDisplayID, level: Double)? {
        var ids = [CGDirectDisplayID](repeating: 0, count: 16)
        var count: UInt32 = 0
        guard CGGetActiveDisplayList(UInt32(ids.count), &ids, &count) == .success,
              let id = ids.prefix(Int(count)).first(where: { CGDisplayIsBuiltin($0) != 0 }) else {
            return nil
        }
        var value: Float = 0
        guard getLevel(id, &value) == 0, (0...1).contains(value) else { return nil }
        return (id, Double(value))
    }
}
