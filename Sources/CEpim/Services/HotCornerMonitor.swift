import AppKit
import Foundation

/// Fare ekranın sol alt köşesine yanaştığında CEpim'i Dock gibi alttan kaydırarak açar.
/// Yanlışlıkla değmeleri engellemek için kısa bekleme (dwell) süresi uygular.
final class HotCornerMonitor {
    private static let enabledKey = "cepim.hotCorner.bottomLeft.enabled"

    private var timer: Timer?
    private var cornerEnteredAt: Date?
    private var hasTriggeredWhileInCorner = false

    private let triggerZoneSize: CGFloat = 18.0
    private let dwellDuration: TimeInterval = 0.24

    var onTrigger: (() -> Void)?
    var isPanelVisible: (() -> Bool)?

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

    func start() {
        stop()
        guard isEnabled else { return }
        timer = Timer.scheduledTimer(withTimeInterval: 0.08, repeats: true) { [weak self] _ in
            self?.checkMousePosition()
        }
        timer?.tolerance = 0.02
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        cornerEnteredAt = nil
        hasTriggeredWhileInCorner = false
    }

    private func checkMousePosition() {
        guard isEnabled else { return }
        // Sürükleme veya tıklama sırasında tetikleme
        if NSEvent.pressedMouseButtons != 0 {
            cornerEnteredAt = nil
            return
        }

        let mouse = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) }) ?? NSScreen.main else {
            return
        }

        let frame = screen.frame
        let inBottomLeft = (mouse.x <= frame.minX + triggerZoneSize) && (mouse.y <= frame.minY + triggerZoneSize)

        if inBottomLeft {
            if isPanelVisible?() == true {
                hasTriggeredWhileInCorner = true
                return
            }
            if hasTriggeredWhileInCorner {
                return
            }
            if let entered = cornerEnteredAt {
                if Date().timeIntervalSince(entered) >= dwellDuration {
                    hasTriggeredWhileInCorner = true
                    cornerEnteredAt = nil
                    onTrigger?()
                }
            } else {
                cornerEnteredAt = Date()
            }
        } else {
            cornerEnteredAt = nil
            // Fare köşeden en az 60 px uzaklaşınca tekrar tetiklenmeye hazır ol
            let farEnough = (mouse.x > frame.minX + 60) || (mouse.y > frame.minY + 60)
            if farEnough {
                hasTriggeredWhileInCorner = false
            }
        }
    }

    deinit {
        stop()
    }
}
