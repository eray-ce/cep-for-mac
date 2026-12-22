import AppKit
import Foundation

/// Fare seçili ekran köşesine (Sol Alt / Sağ Alt / Sol Üst / Sağ Üst) yanaştığında
/// CEpim'in ince Dock barını yumuşakça kaydırarak açar.
final class HotCornerMonitor {
    private var timer: Timer?
    private var cornerEnteredAt: Date?
    private var hasTriggeredWhileInCorner = false

    private let triggerZoneSize: CGFloat = 18.0
    private let dwellDuration: TimeInterval = 0.24

    var onTrigger: (() -> Void)?
    var isPanelVisible: (() -> Bool)?

    var position: HotCornerPosition {
        AppSettings.shared.hotCornerPosition
    }

    func start() {
        stop()
        guard position != .disabled else { return }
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
        let pos = position
        guard pos != .disabled else { return }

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
        let inCorner: Bool
        let farEnough: Bool

        switch pos {
        case .bottomLeft:
            inCorner = (mouse.x <= frame.minX + triggerZoneSize) && (mouse.y <= frame.minY + triggerZoneSize)
            farEnough = (mouse.x > frame.minX + 60) || (mouse.y > frame.minY + 60)
        case .bottomRight:
            inCorner = (mouse.x >= frame.maxX - triggerZoneSize) && (mouse.y <= frame.minY + triggerZoneSize)
            farEnough = (mouse.x < frame.maxX - 60) || (mouse.y > frame.minY + 60)
        case .topLeft:
            inCorner = (mouse.x <= frame.minX + triggerZoneSize) && (mouse.y >= frame.maxY - triggerZoneSize)
            farEnough = (mouse.x > frame.minX + 60) || (mouse.y < frame.maxY - 60)
        case .topRight:
            inCorner = (mouse.x >= frame.maxX - triggerZoneSize) && (mouse.y >= frame.maxY - triggerZoneSize)
            farEnough = (mouse.x < frame.maxX - 60) || (mouse.y < frame.maxY - 60)
        case .disabled:
            return
        }

        if inCorner {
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
            if farEnough {
                hasTriggeredWhileInCorner = false
            }
        }
    }

    deinit {
        stop()
    }
}
