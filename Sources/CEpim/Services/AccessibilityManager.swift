import AppKit
import ApplicationServices
import Combine

/// macOS Erişilebilirlik (Accessibility) izin durumunu izler ve izin ekranını açar.
final class AccessibilityManager: ObservableObject {
    static let shared = AccessibilityManager()

    @Published private(set) var isTrusted: Bool = AXIsProcessTrusted()
    private var timer: Timer?

    private init() {
        refresh()
        startPolling()
    }

    func refresh() {
        let trusted = AXIsProcessTrusted()
        if trusted != isTrusted {
            DispatchQueue.main.async {
                self.isTrusted = trusted
            }
        }
        if trusted {
            stopPolling()
        }
    }

    func requestPermission() {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        let options: CFDictionary = [key: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)

        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
        refresh()
        if !isTrusted {
            startPolling()
        }
    }

    private func startPolling() {
        guard !isTrusted, timer == nil else { return }
        timer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            self?.refresh()
        }
        timer?.tolerance = 0.5
    }

    private func stopPolling() {
        timer?.invalidate()
        timer = nil
    }

    deinit {
        stopPolling()
    }
}
