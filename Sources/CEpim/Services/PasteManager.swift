import AppKit
import ApplicationServices
import Carbon.HIToolbox
import Foundation

/// Seçili öğeyi önceki uygulamadaki aktif imleç konumuna otomatik yapıştırır (Cmd+V)
/// veya Quicklink ise doğrudan tarayıcıda / Finder'da açar.
final class PasteManager {
    static let shared = PasteManager()
    private var didPromptPermissionThisSession = false
    private init() {}

    /// Öğeyi çalıştırır: Quicklink ise açar; metin/görsel ise aktif imlece yapıştırır.
    func executeItem(
        _ item: ClipboardItem,
        store: ClipboardStore,
        previousApp: NSRunningApplication?,
        hidePanel: @escaping () -> Void
    ) {
        if item.kind == .quicklink {
            hidePanel()
            openQuicklink(item)
            return
        }

        pasteItem(item, store: store, previousApp: previousApp, hidePanel: hidePanel)
    }

    func openQuicklink(_ item: ClipboardItem) {
        guard let raw = item.textContent?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else { return }

        if raw.hasPrefix("/") || raw.hasPrefix("~") {
            let expanded = (raw as NSString).expandingTildeInPath
            let fileURL = URL(fileURLWithPath: expanded)
            NSWorkspace.shared.open(fileURL)
            return
        }

        if let url = URL(string: raw), url.scheme != nil {
            NSWorkspace.shared.open(url)
        } else if let httpsURL = URL(string: "https://\(raw)") {
            NSWorkspace.shared.open(httpsURL)
        }
    }

    /// Öğeyi panoya yazar, paneli kapatır ve imlecin olduğu önceki uygulamaya Cmd+V gönderir.
    func pasteItem(
        _ item: ClipboardItem,
        store: ClipboardStore,
        previousApp: NSRunningApplication?,
        hidePanel: @escaping () -> Void
    ) {
        // 1. Panoya yaz ve en üste taşı
        store.writeToPasteboardAndTouch(item)

        // 2. Erişilebilirlik izni yoksa kullanıcıyı uyar
        guard AXIsProcessTrusted() else {
            store.showToast("Otomatik yapıştırma için Erişilebilirlik izni gerekli")
            if !didPromptPermissionThisSession {
                didPromptPermissionThisSession = true
                AccessibilityManager.shared.requestPermission()
            }
            return
        }

        // 3. Hedef uygulamayı belirle
        let currentFront = NSWorkspace.shared.frontmostApplication
        let targetApp: NSRunningApplication?
        if let front = currentFront, front.bundleIdentifier != Bundle.main.bundleIdentifier {
            targetApp = front
        } else {
            targetApp = previousApp
        }

        // 4. Paneli kapat
        hidePanel()

        // 5. Hedef uygulamanın ön planda olduğundan emin ol
        if let app = targetApp,
           NSWorkspace.shared.frontmostApplication?.processIdentifier != app.processIdentifier {
            app.activate(options: [])
        }

        // 6. Odağın metin imlecine tam yerleşmesi için kısa gecikme sonrası Cmd+V gönder
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.11) {
            self.sendCommandV()
        }
    }

    /// Panel kapalıyken bir pinin global kısayoluna basıldığında doğrudan yapıştırır (veya Quicklink açar).
    func executeFromGlobalHotKey(_ item: ClipboardItem, store: ClipboardStore) {
        if item.kind == .quicklink {
            openQuicklink(item)
            return
        }

        store.writeToPasteboardAndTouch(item)
        guard AXIsProcessTrusted() else {
            AccessibilityManager.shared.requestPermission()
            return
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
            self.sendCommandV()
        }
    }

    private func sendCommandV() {
        let source = CGEventSource(stateID: .hidSystemState)
        let cmdKey = CGKeyCode(kVK_Command)
        let vKey = CGKeyCode(kVK_ANSI_V)

        guard let cmdDown = CGEvent(keyboardEventSource: source, virtualKey: cmdKey, keyDown: true),
              let vDown = CGEvent(keyboardEventSource: source, virtualKey: vKey, keyDown: true),
              let vUp = CGEvent(keyboardEventSource: source, virtualKey: vKey, keyDown: false),
              let cmdUp = CGEvent(keyboardEventSource: source, virtualKey: cmdKey, keyDown: false) else {
            return
        }

        cmdDown.flags = .maskCommand
        vDown.flags = .maskCommand
        vUp.flags = .maskCommand
        cmdUp.flags = []

        cmdDown.post(tap: .cghidEventTap)
        vDown.post(tap: .cghidEventTap)
        usleep(15_000)
        vUp.post(tap: .cghidEventTap)
        cmdUp.post(tap: .cghidEventTap)
    }
}
