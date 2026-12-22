import AppKit
import ApplicationServices
import Carbon.HIToolbox
import Foundation

/// Herhangi bir uygulamada kayıtlı kısaltma (ör. ";mail", ";iban") yazıldığında
/// kısaltmayı otomatik silip yerine kayıtlı uzun metni yerleştirir.
/// Mevcut pano içeriğini bozmaz; {tarih} ve {saat} yer tutucularını destekler.
final class SnippetExpander {
    static let shared = SnippetExpander()
    private static let enabledKey = "cepim.snippets.enabled"

    private var keyMonitor: Any?
    private var clickMonitor: Any?
    private var buffer: String = ""
    private var isExpanding = false
    private let maxBufferLength = 36

    var snippetsProvider: (() -> [SnippetItem])?

    var isEnabled: Bool {
        get {
            if UserDefaults.standard.object(forKey: Self.enabledKey) == nil {
                return true
            }
            return UserDefaults.standard.bool(forKey: Self.enabledKey)
        }
        set {
            UserDefaults.standard.set(newValue, forKey: Self.enabledKey)
            if newValue {
                start()
            } else {
                stop()
            }
        }
    }

    private init() {}

    func start() {
        stop()
        guard isEnabled else { return }

        keyMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
            self?.handleGlobalKeyDown(event)
        }

        clickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            self?.buffer = ""
        }
    }

    func stop() {
        if let km = keyMonitor {
            NSEvent.removeMonitor(km)
            keyMonitor = nil
        }
        if let cm = clickMonitor {
            NSEvent.removeMonitor(cm)
            clickMonitor = nil
        }
        buffer = ""
    }

    private func handleGlobalKeyDown(_ event: NSEvent) {
        guard isEnabled, !isExpanding, AXIsProcessTrusted() else { return }

        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        // Cmd veya Ctrl kısayolları basıldığında tamponu temizle
        if flags.contains(.command) || flags.contains(.control) {
            buffer = ""
            return
        }

        let code = Int(event.keyCode)
        if code == kVK_Delete {
            if !buffer.isEmpty {
                buffer.removeLast()
            }
            return
        }
        if [kVK_Return, kVK_Tab, kVK_Escape, kVK_LeftArrow, kVK_RightArrow, kVK_UpArrow, kVK_DownArrow].contains(code) {
            buffer = ""
            return
        }

        guard let chars = event.characters, !chars.isEmpty else { return }
        // Kontrol karakterlerini yoksay
        guard chars.unicodeScalars.allSatisfy({ !CharacterSet.controlCharacters.contains($0) }) else { return }

        buffer.append(chars)
        if buffer.count > maxBufferLength {
            buffer = String(buffer.suffix(maxBufferLength))
        }

        checkForSnippetMatch()
    }

    private func checkForSnippetMatch() {
        guard let snippets = snippetsProvider?() else { return }
        let activeSnippets = snippets.filter { $0.isEnabled && $0.keyword.count >= 2 }

        for snippet in activeSnippets {
            if buffer.hasSuffix(snippet.keyword) {
                let triggerCount = snippet.keyword.count
                let expandedText = resolvePlaceholders(snippet.content)
                buffer = ""
                expand(deleteCount: triggerCount, replacement: expandedText)
                return
            }
        }
    }

    private func resolvePlaceholders(_ text: String) -> String {
        var out = text
        if out.contains("{tarih}") {
            let df = DateFormatter()
            df.locale = Locale(identifier: "tr_TR")
            df.dateFormat = "dd.MM.yyyy"
            out = out.replacingOccurrences(of: "{tarih}", with: df.string(from: Date()))
        }
        if out.contains("{saat}") {
            let df = DateFormatter()
            df.locale = Locale(identifier: "tr_TR")
            df.dateFormat = "HH:mm"
            out = out.replacingOccurrences(of: "{saat}", with: df.string(from: Date()))
        }
        return out
    }

    private func expand(deleteCount: Int, replacement: String) {
        isExpanding = true

        // Mevcut pano metnini yedekle (kullanıcının kopyaladığı şeyi bozmamak için)
        let pb = NSPasteboard.general
        let savedString = pb.string(forType: .string)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.03) {
            let source = CGEventSource(stateID: .hidSystemState)

            // 1. Kısaltma karakterlerini Backspace ile sil
            for _ in 0..<deleteCount {
                if let down = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_Delete), keyDown: true),
                   let up = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_Delete), keyDown: false) {
                    down.post(tap: .cghidEventTap)
                    up.post(tap: .cghidEventTap)
                    usleep(4_000)
                }
            }

            // 2. Genişletilmiş metni dahili işaretçiyle panoya koy (CEpim geçmişine tekrar eklenmez)
            pb.clearContents()
            pb.setString(replacement, forType: .string)
            pb.setData(Data(), forType: ClipboardMonitor.internalMarkerType)

            usleep(20_000)

            // 3. Cmd+V gönder
            let cmdKey = CGKeyCode(kVK_Command)
            let vKey = CGKeyCode(kVK_ANSI_V)
            if let cmdDown = CGEvent(keyboardEventSource: source, virtualKey: cmdKey, keyDown: true),
               let vDown = CGEvent(keyboardEventSource: source, virtualKey: vKey, keyDown: true),
               let vUp = CGEvent(keyboardEventSource: source, virtualKey: vKey, keyDown: false),
               let cmdUp = CGEvent(keyboardEventSource: source, virtualKey: cmdKey, keyDown: false) {
                cmdDown.flags = .maskCommand
                vDown.flags = .maskCommand
                vUp.flags = .maskCommand
                cmdUp.flags = []
                cmdDown.post(tap: .cghidEventTap)
                vDown.post(tap: .cghidEventTap)
                usleep(12_000)
                vUp.post(tap: .cghidEventTap)
                cmdUp.post(tap: .cghidEventTap)
            }

            // 4. Kısa süre sonra önceki pano metnini geri yükle
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                if let prev = savedString {
                    pb.clearContents()
                    pb.setString(prev, forType: .string)
                    pb.setData(Data(), forType: ClipboardMonitor.internalMarkerType)
                }
                self.isExpanding = false
            }
        }
    }

    deinit {
        stop()
    }
}
