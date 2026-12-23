import AppKit
import Carbon.HIToolbox
import SwiftUI

/// Tüm uygulamaların ve tam ekran pencerelerin üzerinde, ARKA PLANDAKİ UYGULAMAYI PASİFLEŞTİRMEDEN açılan yüzen CEpim paneli.
final class FloatingPanel: NSPanel {
    var allowOffscreenPosition: Bool = false
    var isModalOpen: (() -> Bool)?
    var onEscape: (() -> Void)?
    var onReturn: (() -> Void)?
    var onCommandReturn: (() -> Void)?
    var onCommandCopy: (() -> Void)?
    var onArrowVertical: ((Int) -> Void)?
    var onArrowHorizontal: ((Int) -> Void)?
    var onSwitchSection: ((Int) -> Void)?
    var onPinHotkey: ((Int) -> Void)?

    init(contentRect: NSRect) {
        super.init(
            contentRect: contentRect,
            styleMask: [.borderless, .nonactivatingPanel, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )

        isFloatingPanel = true
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        isMovableByWindowBackground = true
        hidesOnDeactivate = false
        becomesKeyOnlyIfNeeded = false
        animationBehavior = .none
        appearance = NSAppearance(named: .darkAqua)
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        if allowOffscreenPosition {
            return frameRect
        }
        return super.constrainFrameRect(frameRect, to: screen)
    }

    override func cancelOperation(_ sender: Any?) {
        onEscape?()
    }

    /// Arama alanı aktifken bile Enter, Esc, Ok tuşları, Tab, Cmd+C ve Cmd+1..9 kısayollarını yakalar.
    /// Bir modal (Pin düzenle / Quicklink / Snippets) açıkken normal metin girişine müdahale etmez.
    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown {
            let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)

            // Esc -> Modal açıksa modalı kapat, yoksa paneli kapat
            if event.keyCode == UInt16(kVK_Escape) {
                onEscape?()
                return
            }

            // Modal açıkken ok/Enter/Tab tuşları form alanlarında normal çalışsın
            if isModalOpen?() == true {
                super.sendEvent(event)
                return
            }

            // Return / Enter -> Seçili öğeyi çalıştır (yapıştır veya Quicklink aç)
            // Cmd + Return -> Finder'da göster (başlatıcı panelinde aktifse)
            if event.keyCode == UInt16(kVK_Return) || event.keyCode == UInt16(kVK_ANSI_KeypadEnter) {
                if flags.isEmpty {
                    onReturn?()
                    return
                }
                if flags == .command, let onCmdReturn = onCommandReturn {
                    onCmdReturn()
                    return
                }
            }

            // Yukarı / Aşağı ok -> Liste içinde gezin
            if event.keyCode == UInt16(kVK_DownArrow) && flags.isEmpty {
                onArrowVertical?(1)
                return
            }
            if event.keyCode == UInt16(kVK_UpArrow) && flags.isEmpty {
                onArrowVertical?(-1)
                return
            }

            // Sol / Sağ ok -> Izgara/başlatıcı seçiminde gezin (yalnızca tanımlıysa)
            if event.keyCode == UInt16(kVK_RightArrow) && flags.isEmpty, let onHoriz = onArrowHorizontal {
                onHoriz(1)
                return
            }
            if event.keyCode == UInt16(kVK_LeftArrow) && flags.isEmpty, let onHoriz = onArrowHorizontal {
                onHoriz(-1)
                return
            }

            // Tab / Shift+Tab -> Sütunlar arası geçiş
            if event.keyCode == UInt16(kVK_Tab) {
                onSwitchSection?(flags.contains(.shift) ? -1 : 1)
                return
            }

            // Cmd + C (metin seçili değilken) -> Sadece panoya kopyala
            if flags == .command && event.keyCode == UInt16(kVK_ANSI_C) {
                if let textView = firstResponder as? NSTextView, textView.selectedRange().length > 0 {
                    super.sendEvent(event)
                    return
                }
                onCommandCopy?()
                return
            }

            // Cmd + 1..9 -> İlk 9 pini direkt çalıştır
            if flags == .command {
                let digitMap: [UInt16: Int] = [
                    UInt16(kVK_ANSI_1): 0, UInt16(kVK_ANSI_2): 1, UInt16(kVK_ANSI_3): 2,
                    UInt16(kVK_ANSI_4): 3, UInt16(kVK_ANSI_5): 4, UInt16(kVK_ANSI_6): 5,
                    UInt16(kVK_ANSI_7): 6, UInt16(kVK_ANSI_8): 7, UInt16(kVK_ANSI_9): 8
                ]
                if let pinIdx = digitMap[event.keyCode] {
                    onPinHotkey?(pinIdx)
                    return
                }
            }
        }

        super.sendEvent(event)
    }
}
