import AppKit
import Carbon.HIToolbox

/// Birden fazla sistem geneli (global) kısayolu aynı anda yönetir:
/// - ID 1: CEpim ana penceresi (Ctrl + I)
/// - ID 2: CEpim Uygulama Başlatıcı (Cmd + O)
/// - ID 100+: Pinlere atanmış özel global kısayollar (panel kapalıyken bile direkt yapıştırır / Quicklink açar)
final class HotKeyManager {
    static let shared = HotKeyManager()

    static let mainToggleID: UInt32 = 1
    static let launcherToggleID: UInt32 = 2
    static let pinBaseID: UInt32 = 100

    private var eventHandlerRef: EventHandlerRef?
    private var hotKeyRefs: [UInt32: EventHotKeyRef] = [:]
    private var handlers: [UInt32: () -> Void] = [:]

    private init() {
        installEventHandlerIfNeeded()
    }

    private func installEventHandlerIfNeeded() {
        guard eventHandlerRef == nil else { return }

        var eventSpec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        let selfPtr = Unmanaged.passUnretained(self).toOpaque()
        let status = InstallEventHandler(
            GetApplicationEventTarget(),
            { _, eventRef, userData -> OSStatus in
                guard let userData = userData, let eventRef = eventRef else { return noErr }
                var hotKeyID = EventHotKeyID()
                let err = GetEventParameter(
                    eventRef,
                    EventParamName(kEventParamDirectObject),
                    EventParamType(typeEventHotKeyID),
                    nil,
                    MemoryLayout<EventHotKeyID>.size,
                    nil,
                    &hotKeyID
                )
                guard err == noErr else { return err }

                let manager = Unmanaged<HotKeyManager>.fromOpaque(userData).takeUnretainedValue()
                let triggeredID = hotKeyID.id
                DispatchQueue.main.async {
                    manager.handlers[triggeredID]?()
                }
                return noErr
            },
            1,
            &eventSpec,
            selfPtr,
            &eventHandlerRef
        )

        if status != noErr {
            NSLog("CEpim: EventHandler kurulamadı (status: %d)", status)
        }
    }

    @discardableResult
    func register(id: UInt32, keyCode: UInt32, modifiers: UInt32, onTrigger: @escaping () -> Void) -> Bool {
        installEventHandlerIfNeeded()
        unregister(id: id)

        var ref: EventHotKeyRef?
        let hotKeyID = EventHotKeyID(signature: OSType(0x4345504D), id: id) // 'CEPM'
        let status = RegisterEventHotKey(
            keyCode,
            modifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &ref
        )

        guard status == noErr, let validRef = ref else {
            NSLog("CEpim: Global kısayol (id: %u) kaydedilemedi (status: %d)", id, status)
            return false
        }

        hotKeyRefs[id] = validRef
        handlers[id] = onTrigger
        return true
    }

    func unregister(id: UInt32) {
        if let ref = hotKeyRefs.removeValue(forKey: id) {
            UnregisterEventHotKey(ref)
        }
        handlers.removeValue(forKey: id)
    }

    func unregisterAllPinHotKeys() {
        let pinIDs = hotKeyRefs.keys.filter { $0 >= Self.pinBaseID }
        for id in pinIDs {
            unregister(id: id)
        }
    }

    func unregisterAll() {
        for (_, ref) in hotKeyRefs {
            UnregisterEventHotKey(ref)
        }
        hotKeyRefs.removeAll()
        handlers.removeAll()
        if let handlerRef = eventHandlerRef {
            RemoveEventHandler(handlerRef)
            eventHandlerRef = nil
        }
    }

    /// NSEvent.ModifierFlags -> Carbon modifier mask dönüşümü.
    static func carbonModifiers(from flags: NSEvent.ModifierFlags) -> Int {
        var mask = 0
        if flags.contains(.control) { mask |= controlKey }
        if flags.contains(.option) { mask |= optionKey }
        if flags.contains(.shift) { mask |= shiftKey }
        if flags.contains(.command) { mask |= cmdKey }
        return mask
    }

    /// KeyCode + Carbon modifiers -> kullanıcı dostu etiket (ör. "⌥⇧1").
    static func displayString(keyCode: Int, carbonModifiers: Int) -> String {
        var parts = ""
        if (carbonModifiers & controlKey) != 0 { parts += "⌃" }
        if (carbonModifiers & optionKey) != 0 { parts += "⌥" }
        if (carbonModifiers & shiftKey) != 0 { parts += "⇧" }
        if (carbonModifiers & cmdKey) != 0 { parts += "⌘" }
        parts += keyLabel(for: keyCode)
        return parts
    }

    private static func keyLabel(for keyCode: Int) -> String {
        let map: [Int: String] = [
            kVK_ANSI_A: "A", kVK_ANSI_B: "B", kVK_ANSI_C: "C", kVK_ANSI_D: "D",
            kVK_ANSI_E: "E", kVK_ANSI_F: "F", kVK_ANSI_G: "G", kVK_ANSI_H: "H",
            kVK_ANSI_I: "I", kVK_ANSI_J: "J", kVK_ANSI_K: "K", kVK_ANSI_L: "L",
            kVK_ANSI_M: "M", kVK_ANSI_N: "N", kVK_ANSI_O: "O", kVK_ANSI_P: "P",
            kVK_ANSI_Q: "Q", kVK_ANSI_R: "R", kVK_ANSI_S: "S", kVK_ANSI_T: "T",
            kVK_ANSI_U: "U", kVK_ANSI_V: "V", kVK_ANSI_W: "W", kVK_ANSI_X: "X",
            kVK_ANSI_Y: "Y", kVK_ANSI_Z: "Z",
            kVK_ANSI_0: "0", kVK_ANSI_1: "1", kVK_ANSI_2: "2", kVK_ANSI_3: "3",
            kVK_ANSI_4: "4", kVK_ANSI_5: "5", kVK_ANSI_6: "6", kVK_ANSI_7: "7",
            kVK_ANSI_8: "8", kVK_ANSI_9: "9",
            kVK_F1: "F1", kVK_F2: "F2", kVK_F3: "F3", kVK_F4: "F4",
            kVK_F5: "F5", kVK_F6: "F6", kVK_F7: "F7", kVK_F8: "F8",
            kVK_F9: "F9", kVK_F10: "F10", kVK_F11: "F11", kVK_F12: "F12",
            kVK_Space: "Space"
        ]
        return map[keyCode] ?? "K\(keyCode)"
    }

    deinit {
        unregisterAll()
    }
}
