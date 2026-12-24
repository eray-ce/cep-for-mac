import AppKit
import Foundation

/// Fare seçili ekran köşesine (Sol Alt / Sağ Alt / Sol Üst / Sağ Üst) yanaştığında
/// CEpim'in ince Dock barını yumuşakça kaydırarak açar.
/// Olay tabanlıdır: fare kıpırdamadığında CPU'yu sıfır kez uyandırır.
final class HotCornerMonitor {
    private var globalMouseMonitor: Any?
    private var localMouseMonitor: Any?
    private var dwellWorkItem: DispatchWorkItem?
    private var isInCornerState = false
    private var hasTriggeredWhileInCorner = false

    private let triggerZoneSize: CGFloat = 18.0
    private let resetDistance: CGFloat = 60.0
    private let dwellDuration: TimeInterval = 0.24

    var onTrigger: (() -> Void)?
    var isPanelVisible: (() -> Bool)?

    var position: HotCornerPosition {
        AppSettings.shared.hotCornerPosition
    }

    func start() {
        stop()
        guard position != .disabled else { return }

        globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved]) { [weak self] _ in
            self?.handleMouseMoved()
        }
        localMouseMonitor = NSEvent.addLocalMonitorForEvents(matching: [.mouseMoved]) { [weak self] event in
            self?.handleMouseMoved()
            return event
        }
    }

    func stop() {
        if let monitor = globalMouseMonitor {
            NSEvent.removeMonitor(monitor)
            globalMouseMonitor = nil
        }
        if let monitor = localMouseMonitor {
            NSEvent.removeMonitor(monitor)
            localMouseMonitor = nil
        }
        cancelDwell()
        isInCornerState = false
        hasTriggeredWhileInCorner = false
    }

    private func cancelDwell() {
        dwellWorkItem?.cancel()
        dwellWorkItem = nil
    }

    private func cornerCheck(for mouse: NSPoint, pos: HotCornerPosition) -> (inCorner: Bool, farEnough: Bool)? {
        guard let screen = NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) }) ?? NSScreen.main else {
            return nil
        }
        let frame = screen.frame

        switch pos {
        case .bottomLeft:
            let inCorner = (mouse.x <= frame.minX + triggerZoneSize) && (mouse.y <= frame.minY + triggerZoneSize)
            let farEnough = (mouse.x > frame.minX + resetDistance) || (mouse.y > frame.minY + resetDistance)
            return (inCorner, farEnough)
        case .bottomRight:
            let inCorner = (mouse.x >= frame.maxX - triggerZoneSize) && (mouse.y <= frame.minY + triggerZoneSize)
            let farEnough = (mouse.x < frame.maxX - resetDistance) || (mouse.y > frame.minY + resetDistance)
            return (inCorner, farEnough)
        case .topLeft:
            let inCorner = (mouse.x <= frame.minX + triggerZoneSize) && (mouse.y >= frame.maxY - triggerZoneSize)
            let farEnough = (mouse.x > frame.minX + resetDistance) || (mouse.y < frame.maxY - resetDistance)
            return (inCorner, farEnough)
        case .topRight:
            let inCorner = (mouse.x >= frame.maxX - triggerZoneSize) && (mouse.y >= frame.maxY - triggerZoneSize)
            let farEnough = (mouse.x < frame.maxX - resetDistance) || (mouse.y < frame.maxY - resetDistance)
            return (inCorner, farEnough)
        case .disabled:
            return nil
        }
    }

    private func handleMouseMoved() {
        let pos = position
        guard pos != .disabled else {
            cancelDwell()
            return
        }

        // Sürükleme veya tıklama sırasında tetikleme
        if NSEvent.pressedMouseButtons != 0 {
            isInCornerState = false
            cancelDwell()
            return
        }

        guard let check = cornerCheck(for: NSEvent.mouseLocation, pos: pos) else {
            isInCornerState = false
            cancelDwell()
            return
        }

        if check.inCorner {
            if isPanelVisible?() == true {
                hasTriggeredWhileInCorner = true
                cancelDwell()
                return
            }
            if hasTriggeredWhileInCorner || isInCornerState {
                return
            }

            isInCornerState = true
            let work = DispatchWorkItem { [weak self] in
                guard let self = self else { return }
                self.dwellWorkItem = nil
                guard self.isInCornerState,
                      !self.hasTriggeredWhileInCorner,
                      self.position != .disabled,
                      NSEvent.pressedMouseButtons == 0,
                      self.isPanelVisible?() != true,
                      let still = self.cornerCheck(for: NSEvent.mouseLocation, pos: self.position),
                      still.inCorner else {
                    self.isInCornerState = false
                    return
                }
                self.hasTriggeredWhileInCorner = true
                self.onTrigger?()
            }
            dwellWorkItem = work
            DispatchQueue.main.asyncAfter(deadline: .now() + dwellDuration, execute: work)
        } else {
            isInCornerState = false
            cancelDwell()
            if check.farEnough {
                hasTriggeredWhileInCorner = false
            }
        }
    }

    deinit {
        stop()
    }
}
