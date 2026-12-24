import AppKit
import Carbon.HIToolbox
import QuartzCore
import SwiftUI

/// Dock Pinler kutucuğunun genişleme durumunu SwiftUI ile paylaşır.
final class DockPinsState: ObservableObject {
    @Published var isExpanded: Bool = false
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var statusItem: NSStatusItem?
    private var panel: FloatingPanel?
    private var launcherPanel: FloatingPanel?
    private var translatePanel: FloatingPanel?
    private var translateHosting: NSHostingView<TranslateBubbleView>?
    private var dockPanel: FloatingPanel?
    private var dockPinsPanel: FloatingPanel?
    private let dockPinsState = DockPinsState()

    private var toggleMenuItem: NSMenuItem?
    private var launcherMenuItem: NSMenuItem?
    private var accessibilityMenuItem: NSMenuItem?
    private var hotCornerSubmenu: NSMenu?
    private var snippetsMenuItem: NSMenuItem?
    private var launchAtLoginMenuItem: NSMenuItem?

    private let hotCornerMonitor = HotCornerMonitor()
    private let hoverTranslateMonitor = HoverTranslateMonitor()
    private var outsideClickMonitor: Any?

    // Uygulama Başlatıcı animasyon durumu
    private var isLauncherAnimatingOut = false

    // Dock barı + Pinler kutucuğu hover/otomatik kapanma durumu
    private var dockHoverTimer: Timer?
    private var dockOpenedAt: Date?
    private var dockMouseEntered = false
    private var dockMouseLeftAt: Date?
    private var isDockAnimatingOut = false
    private var dockOpensAtTop = false
    private var dockPinsCollapsedFrame: NSRect = .zero
    private var dockPinsExpandedFrame: NSRect = .zero

    // Sürükle-bırak sırasında panelleri görünmez ve tıklama-geçirgen yapıp bırakınca kapatan izleyici
    private var dragReleaseTimer: Timer?
    private var isDragGhostActive = false

    private(set) var previousApplication: NSRunningApplication?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let store = ClipboardStore.shared
        store.onPinHotKeysChanged = { [weak self] in
            self?.syncPinGlobalHotKeys()
        }

        AppSettings.shared.onMainHotKeyChanged = { [weak self] in
            self?.registerMainHotKey()
            self?.refreshMenuTitles()
        }
        AppSettings.shared.onLauncherHotKeyChanged = { [weak self] in
            self?.registerLauncherHotKey()
            self?.refreshMenuTitles()
        }
        AppSettings.shared.onSettingsChanged = { [weak self] in
            self?.hotCornerMonitor.start()
            self?.hoverTranslateMonitor.restart()
            self?.refreshMenuTitles()
        }

        setupStatusBar()
        setupPanel()
        setupLauncherPanel()
        setupTranslatePanel()
        setupDockPanels()
        registerMainHotKey()
        registerLauncherHotKey()
        syncPinGlobalHotKeys()
        setupHotCorner()
        setupSnippets()
        setupHoverTranslate()
        setupOutsideClickMonitor()

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
            self?.showMainPanel()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        HotKeyManager.shared.unregisterAll()
        hotCornerMonitor.stop()
        hoverTranslateMonitor.stop()
        SnippetExpander.shared.stop()
        dockHoverTimer?.invalidate()
        dragReleaseTimer?.invalidate()
        if let monitor = outsideClickMonitor {
            NSEvent.removeMonitor(monitor)
        }
    }

    // MARK: - Menü Bar
    private func setupStatusBar() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = item.button {
            if let menuIconURL = Bundle.main.url(forResource: "MenuBarLogo", withExtension: "png"),
               let customImage = NSImage(contentsOf: menuIconURL) {
                customImage.size = NSSize(width: 18, height: 18)
                customImage.isTemplate = true
                button.image = customImage
            } else {
                let config = NSImage.SymbolConfiguration(pointSize: 14, weight: .medium)
                let image = NSImage(systemSymbolName: "tray.full.fill", accessibilityDescription: "CEp")?
                    .withSymbolConfiguration(config)
                image?.isTemplate = true
                button.image = image
            }
            button.toolTip = "CEp (\(AppSettings.shared.mainHotKeyDisplay))"
        }

        let menu = NSMenu()

        let toggleItem = NSMenuItem(
            title: "CEp'i Aç / Kapat (\(AppSettings.shared.mainHotKeyDisplay))",
            action: #selector(togglePanelAction),
            keyEquivalent: ""
        )
        toggleItem.target = self
        self.toggleMenuItem = toggleItem
        menu.addItem(toggleItem)

        let launcherItem = NSMenuItem(
            title: "Uygulama Başlatıcı (\(AppSettings.shared.launcherHotKeyDisplay))",
            action: #selector(toggleLauncherAction),
            keyEquivalent: ""
        )
        launcherItem.target = self
        self.launcherMenuItem = launcherItem
        menu.addItem(launcherItem)

        let settingsItem = NSMenuItem(title: "Ayarlar (Kısayol & Köşeler)...", action: #selector(openSettingsAction), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)

        // 4 Köşe Dock Barı Alt Menüsü
        let cornerMenu = NSMenu()
        for pos in HotCornerPosition.allCases {
            let mi = NSMenuItem(title: pos.title, action: #selector(selectHotCornerAction(_:)), keyEquivalent: "")
            mi.target = self
            mi.representedObject = pos.rawValue
            mi.state = (AppSettings.shared.hotCornerPosition == pos) ? .on : .off
            cornerMenu.addItem(mi)
        }
        self.hotCornerSubmenu = cornerMenu
        let cornerRoot = NSMenuItem(title: "Hızlı Dock Barı Köşesi", action: nil, keyEquivalent: "")
        cornerRoot.submenu = cornerMenu
        menu.addItem(cornerRoot)

        let snpItem = NSMenuItem(title: "Snippets Otomatik Genişletme", action: #selector(toggleSnippetsAction), keyEquivalent: "")
        snpItem.target = self
        snpItem.state = SnippetExpander.shared.isEnabled ? .on : .off
        self.snippetsMenuItem = snpItem
        menu.addItem(snpItem)

        let loginItem = NSMenuItem(title: "Mac Açılışında Başlat", action: #selector(toggleLaunchAtLoginAction), keyEquivalent: "")
        loginItem.target = self
        loginItem.state = LaunchAtLoginManager.shared.isEnabled ? .on : .off
        self.launchAtLoginMenuItem = loginItem
        menu.addItem(loginItem)

        menu.addItem(.separator())

        let accItem = NSMenuItem(title: accessibilityStatusTitle(), action: #selector(requestAccessibilityAction), keyEquivalent: "")
        accItem.target = self
        self.accessibilityMenuItem = accItem
        menu.addItem(accItem)

        let clearItem = NSMenuItem(title: "Geçmişi Temizle (Pinler Korunur)", action: #selector(clearHistoryAction), keyEquivalent: "")
        clearItem.target = self
        menu.addItem(clearItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "CEp'ten Çık", action: #selector(quitAction), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        menu.delegate = self
        item.menu = menu
        self.statusItem = item
    }

    private func refreshMenuTitles() {
        let hotkeyLabel = AppSettings.shared.mainHotKeyDisplay
        let launcherLabel = AppSettings.shared.launcherHotKeyDisplay
        statusItem?.button?.toolTip = "CEp (\(hotkeyLabel) • \(launcherLabel))"
        toggleMenuItem?.title = "CEp'i Aç / Kapat (\(hotkeyLabel))"
        launcherMenuItem?.title = "Uygulama Başlatıcı (\(launcherLabel))"

        if let sub = hotCornerSubmenu {
            let current = AppSettings.shared.hotCornerPosition.rawValue
            for item in sub.items {
                item.state = (item.representedObject as? String == current) ? .on : .off
            }
        }
    }

    private func accessibilityStatusTitle() -> String {
        AccessibilityManager.shared.refresh()
        return AccessibilityManager.shared.isTrusted
            ? "Erişilebilirlik İzni: Aktif ✓"
            : "Erişilebilirlik İzni Ver..."
    }

    // MARK: - Ana 3 Sütunlu Yüzen Pencere
    private func setupPanel() {
        let rect = NSRect(x: 0, y: 0, width: CETheme.windowWidth, height: CETheme.windowHeight)
        let floatingPanel = FloatingPanel(contentRect: rect)
        floatingPanel.delegate = self

        floatingPanel.isModalOpen = {
            ClipboardStore.shared.activeModal != nil
        }
        floatingPanel.onEscape = { [weak self] in
            if ClipboardStore.shared.activeModal != nil {
                ClipboardStore.shared.activeModal = nil
            } else {
                self?.hideMainPanel()
            }
        }
        floatingPanel.onReturn = { [weak self] in
            guard let self = self, let item = ClipboardStore.shared.selectedItem else { return }
            self.executeItem(item)
        }
        floatingPanel.onCommandCopy = { [weak self] in
            guard let self = self, let item = ClipboardStore.shared.selectedItem else { return }
            ClipboardStore.shared.copyOnlyToClipboard(item) {
                self.hideMainPanel()
            }
        }
        floatingPanel.onArrowVertical = { delta in
            ClipboardStore.shared.moveSelection(delta: delta)
        }
        floatingPanel.onSwitchSection = { delta in
            ClipboardStore.shared.switchColumn(delta: delta)
        }
        floatingPanel.onPinHotkey = { [weak self] index in
            guard let self = self else { return }
            let pins = ClipboardStore.shared.pinnedItems
            guard index >= 0 && index < pins.count else { return }
            self.executeItem(pins[index])
        }

        let rootView = MainPanelView(
            store: ClipboardStore.shared,
            accessibility: AccessibilityManager.shared,
            onPaste: { [weak self] item in
                self?.executeItem(item)
            },
            onDragStart: { [weak self] in
                self?.beginDragGhostHide()
            },
            onClose: { [weak self] in
                self?.hideMainPanel()
            }
        )

        let hosting = NSHostingView(rootView: rootView)
        hosting.frame = rect
        floatingPanel.contentView = hosting
        self.panel = floatingPanel
    }

    // MARK: - Yukarıdan İnen Buz Mavisi Uygulama Başlatıcı (Uygulama Yağmuru)
    private func setupLauncherPanel() {
        let rect = NSRect(x: 0, y: 0, width: 680, height: 300)
        let lPanel = FloatingPanel(contentRect: rect)
        lPanel.allowOffscreenPosition = true
        lPanel.isMovableByWindowBackground = false
        lPanel.level = NSWindow.Level(rawValue: NSWindow.Level.floating.rawValue + 1)

        lPanel.onEscape = { [weak self] in
            self?.hideLauncherPanel(animated: true)
        }
        lPanel.onReturn = { [weak self] in
            self?.launchSelectedApp()
        }
        lPanel.onCommandReturn = { [weak self] in
            self?.revealSelectedApp()
        }
        lPanel.onArrowVertical = { delta in
            AppLauncherService.shared.moveSelection(delta: delta)
        }
        lPanel.onArrowHorizontal = { delta in
            AppLauncherService.shared.moveSelection(delta: delta)
        }

        let launcherView = AppLauncherView(
            launcher: AppLauncherService.shared,
            onLaunch: { [weak self] app in
                self?.launchApp(app)
            },
            onClose: { [weak self] in
                self?.hideLauncherPanel(animated: true)
            }
        )
        let hosting = NSHostingView(rootView: launcherView)
        hosting.frame = rect
        lPanel.contentView = hosting
        self.launcherPanel = lPanel
    }

    // MARK: - Dock Barı + Ayrı Büyüyen Pinler Kutucuğu (4 Köşe Destekli)
    private func setupDockPanels() {
        let barRect = NSRect(x: 0, y: 0, width: 1000, height: 140)
        let barPanel = FloatingPanel(contentRect: barRect)
        barPanel.allowOffscreenPosition = true
        barPanel.isMovableByWindowBackground = false
        barPanel.onEscape = { [weak self] in
            self?.hideDockPanels(animated: true)
        }

        let dockView = DockBarView(
            store: ClipboardStore.shared,
            onPaste: { [weak self] item in
                self?.executeItem(item)
            },
            onDragStart: { [weak self] in
                self?.beginDragGhostHide()
            },
            onOpenFullPanel: { [weak self] in
                self?.hideDockPanels(animated: false)
                self?.showMainPanel()
            }
        )
        let barHosting = NSHostingView(rootView: dockView)
        barHosting.frame = barRect
        barPanel.contentView = barHosting
        self.dockPanel = barPanel

        let pinsRect = NSRect(x: 0, y: 0, width: 244, height: 140)
        let pinsPanel = FloatingPanel(contentRect: pinsRect)
        pinsPanel.allowOffscreenPosition = true
        pinsPanel.isMovableByWindowBackground = false
        pinsPanel.level = NSWindow.Level(rawValue: NSWindow.Level.floating.rawValue + 1)
        pinsPanel.onEscape = { [weak self] in
            self?.hideDockPanels(animated: true)
        }

        let pinsWrapper = DockPinsWrapperView(
            store: ClipboardStore.shared,
            pinsState: dockPinsState,
            onPaste: { [weak self] item in
                self?.executeItem(item)
            },
            onDragStart: { [weak self] in
                self?.beginDragGhostHide()
            }
        )
        let pinsHosting = NSHostingView(rootView: pinsWrapper)
        pinsHosting.frame = pinsRect
        pinsPanel.contentView = pinsHosting
        self.dockPinsPanel = pinsPanel
    }

    // MARK: - Global Kısayollar (Değiştirilebilir Ana & Başlatıcı Kısayolu + Pin Kısayolları) & Snippets
    private func registerMainHotKey() {
        HotKeyManager.shared.register(
            id: HotKeyManager.mainToggleID,
            keyCode: UInt32(AppSettings.shared.mainHotKeyCode),
            modifiers: UInt32(AppSettings.shared.mainHotKeyModifiers)
        ) { [weak self] in
            self?.toggleMainPanel()
        }
    }

    private func registerLauncherHotKey() {
        HotKeyManager.shared.register(
            id: HotKeyManager.launcherToggleID,
            keyCode: UInt32(AppSettings.shared.launcherHotKeyCode),
            modifiers: UInt32(AppSettings.shared.launcherHotKeyModifiers)
        ) { [weak self] in
            self?.toggleLauncherPanel()
        }
    }

    private func syncPinGlobalHotKeys() {
        HotKeyManager.shared.unregisterAllPinHotKeys()
        let shortcutPins = ClipboardStore.shared.allPinnedWithGlobalShortcut
        for (offset, item) in shortcutPins.enumerated() {
            guard let code = item.shortcutKeyCode, let mods = item.shortcutModifiers else { continue }
            let id = HotKeyManager.pinBaseID + UInt32(offset)
            HotKeyManager.shared.register(
                id: id,
                keyCode: UInt32(code),
                modifiers: UInt32(mods)
            ) { [weak self] in
                self?.hideMainPanel()
                self?.hideDockPanels(animated: false)
                PasteManager.shared.executeFromGlobalHotKey(item, store: ClipboardStore.shared)
            }
        }
    }

    private func setupSnippets() {
        SnippetExpander.shared.snippetsProvider = {
            ClipboardStore.shared.snippets
        }
        SnippetExpander.shared.start()
    }

    // MARK: - Anlık Hover Çeviri Baloncuğu (⌥ + ⌘ 220ms Hold)
    private func setupTranslatePanel() {
        let initialRect = NSRect(x: 0, y: 0, width: 336, height: 80)
        let tPanel = FloatingPanel(contentRect: initialRect)
        tPanel.allowOffscreenPosition = true
        tPanel.isMovableByWindowBackground = false
        tPanel.level = NSWindow.Level(rawValue: NSWindow.Level.floating.rawValue + 2)
        tPanel.hasShadow = false
        tPanel.ignoresMouseEvents = false

        let view = TranslateBubbleView(
            state: HoverTranslationState.shared,
            onToggleDirection: {
                AppSettings.shared.toggleTranslateDirection()
                self.hoverTranslateMonitor.retranslateCurrent()
            },
            onCopy: {
                self.hoverTranslateMonitor.copyCurrentTranslation()
            },
            onRequestScreenPermission: { [weak self] in
                self?.hideTranslateBubble()
                ScreenTextReader.requestScreenRecordingPermission()
            }
        )
        let hosting = NSHostingView(rootView: view)
        hosting.frame = initialRect
        tPanel.contentView = hosting
        self.translateHosting = hosting
        self.translatePanel = tPanel
    }

    private func setupHoverTranslate() {
        hoverTranslateMonitor.isPointerInsideBubble = { [weak self] in
            guard let tPanel = self?.translatePanel, tPanel.isVisible else { return false }
            return tPanel.frame.insetBy(dx: -8, dy: -8).contains(NSEvent.mouseLocation)
        }
        hoverTranslateMonitor.onShowAtPoint = { [weak self] mouse in
            self?.showTranslateBubble(near: mouse)
        }
        hoverTranslateMonitor.onLayoutUpdated = { [weak self] mouse in
            self?.repositionTranslateBubble(near: mouse)
        }
        hoverTranslateMonitor.onHide = { [weak self] in
            self?.hideTranslateBubble()
        }
        hoverTranslateMonitor.start()
    }

    private func showTranslateBubble(near mouse: NSPoint) {
        guard let tPanel = translatePanel else { return }
        repositionTranslateBubble(near: mouse)
        if !tPanel.isVisible {
            tPanel.alphaValue = 0.0
            tPanel.orderFrontRegardless()
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.14
                ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
                tPanel.animator().alphaValue = 1.0
            }
        } else {
            tPanel.alphaValue = 1.0
        }
    }

    private func repositionTranslateBubble(near mouse: NSPoint) {
        guard let tPanel = translatePanel, let hosting = translateHosting else { return }
        DispatchQueue.main.async {
            let width: CGFloat = 336
            hosting.frame = NSRect(x: 0, y: 0, width: width, height: 600)
            hosting.layoutSubtreeIfNeeded()
            let fit = hosting.fittingSize
            let height = min(max(ceil(fit.height), 64), 340)

            let activeScreen = NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main
            let visibleFrame = activeScreen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)

            // Fare halihazırda baloncuğun üzerindeyse (ör. EN⇄TR tıklayınca) üst kenarı koruyarak sabit tut
            if tPanel.isVisible && tPanel.frame.insetBy(dx: -8, dy: -8).contains(NSEvent.mouseLocation) {
                let cur = tPanel.frame
                let minX = visibleFrame.minX + 10
                let maxX = visibleFrame.maxX - width - 10
                let x = round(min(max(cur.origin.x, minX), max(minX, maxX)))
                let y = round(min(max(cur.maxY - height, visibleFrame.minY + 8), visibleFrame.maxY - height - 8))
                hosting.frame = NSRect(x: 0, y: 0, width: width, height: height)
                tPanel.setFrame(NSRect(x: x, y: y, width: width, height: height), display: true)
                return
            }

            let minX = visibleFrame.minX + 10
            let maxX = visibleFrame.maxX - width - 10
            let x = round(min(max(mouse.x - (width / 2.0), minX), max(minX, maxX)))

            // Kelimenin üstünü kapatmamak için imleçten 34pt yukarıda (taşarsa 34pt aşağıda) aç
            var y = round(mouse.y + 34)
            if y + height > visibleFrame.maxY - 8 {
                y = round(mouse.y - height - 34)
            }
            if y < visibleFrame.minY + 8 {
                y = round(visibleFrame.minY + 8)
            }

            let targetFrame = NSRect(x: x, y: y, width: width, height: height)
            hosting.frame = NSRect(x: 0, y: 0, width: width, height: height)
            tPanel.setFrame(targetFrame, display: true)
        }
    }

    private func hideTranslateBubble() {
        guard let tPanel = translatePanel, tPanel.isVisible else { return }
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.12
            ctx.timingFunction = CAMediaTimingFunction(name: .easeIn)
            tPanel.animator().alphaValue = 0.0
        }, completionHandler: { [weak tPanel] in
            if tPanel?.alphaValue == 0.0 {
                tPanel?.orderOut(nil)
                tPanel?.alphaValue = 1.0
            }
        })
    }

    private func setupHotCorner() {
        hotCornerMonitor.isPanelVisible = { [weak self] in
            guard let self = self else { return false }
            if self.isDragGhostActive { return true }
            return (self.dockPanel?.isVisible ?? false)
                || (self.dockPinsPanel?.isVisible ?? false)
                || (self.panel?.isVisible ?? false)
                || (self.launcherPanel?.isVisible ?? false)
        }
        hotCornerMonitor.onTrigger = { [weak self] in
            self?.showDockPanels()
        }
        hotCornerMonitor.start()
    }

    private func setupOutsideClickMonitor() {
        outsideClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            guard let self = self, !self.isDragGhostActive else { return }
            let clickLocation = NSEvent.mouseLocation

            if let panel = self.panel, panel.isVisible, !panel.frame.contains(clickLocation) {
                self.hideMainPanel()
            }

            if let lPanel = self.launcherPanel, lPanel.isVisible, !lPanel.frame.contains(clickLocation) {
                self.hideLauncherPanel(animated: true)
            }

            let inDock = self.dockPanel?.frame.contains(clickLocation) ?? false
            let inPins = self.dockPinsPanel?.frame.contains(clickLocation) ?? false
            if ((self.dockPanel?.isVisible ?? false) || (self.dockPinsPanel?.isVisible ?? false)) && !inDock && !inPins {
                self.hideDockPanels(animated: true)
            }
        }
    }

    // MARK: - Sürükleme Başlayınca Tüm Panelleri Görünmez ve Tıklama-Geçirgen Yap
    func beginDragGhostHide() {
        guard !isDragGhostActive else { return }
        isDragGhostActive = true
        dockHoverTimer?.invalidate()
        dockHoverTimer = nil

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) { [weak self] in
            guard let self = self, self.isDragGhostActive else { return }

            let activePanels: [FloatingPanel] = [self.panel, self.dockPanel, self.dockPinsPanel]
                .compactMap { $0 }
                .filter { $0.isVisible }

            for p in activePanels {
                p.ignoresMouseEvents = true
            }

            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.12
                ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
                for p in activePanels {
                    p.animator().alphaValue = 0.0
                }
            }

            self.watchDragCompletion()
        }
    }

    private func watchDragCompletion() {
        dragReleaseTimer?.invalidate()
        let startedAt = Date()

        dragReleaseTimer = Timer.scheduledTimer(withTimeInterval: 0.06, repeats: true) { [weak self] timer in
            guard let self = self else {
                timer.invalidate()
                return
            }

            let mouseStillDown = (NSEvent.pressedMouseButtons != 0)
            let timedOut = Date().timeIntervalSince(startedAt) > 15.0

            if !mouseStillDown || timedOut {
                timer.invalidate()
                self.dragReleaseTimer = nil
                self.finishDragGhostHide()
            }
        }
    }

    private func finishDragGhostHide() {
        for p in [panel, dockPanel, dockPinsPanel].compactMap({ $0 }) {
            p.orderOut(nil)
            p.ignoresMouseEvents = false
            p.alphaValue = 1.0
        }
        dockPinsState.isExpanded = false
        isDockAnimatingOut = false
        isDragGhostActive = false
    }

    // MARK: - Öğe Çalıştırma
    private func executeItem(_ item: ClipboardItem) {
        PasteManager.shared.executeItem(
            item,
            store: ClipboardStore.shared,
            previousApp: previousApplication
        ) { [weak self] in
            self?.hideMainPanel()
            self?.hideDockPanels(animated: false)
        }
    }

    // MARK: - Ana Pencere Göster / Gizle
    func toggleMainPanel() {
        guard let panel = panel else { return }
        if panel.isVisible && !isDragGhostActive {
            hideMainPanel()
        } else {
            hideLauncherPanel(animated: false)
            hideDockPanels(animated: false)
            showMainPanel()
        }
    }

    // MARK: - Uygulama Yağmuru Başlatıcı Göster / Gizle (Ekran Üst Orta, 1/3 Yükseklik)
    func toggleLauncherPanel() {
        guard let lPanel = launcherPanel else { return }
        if lPanel.isVisible && !isLauncherAnimatingOut {
            hideLauncherPanel(animated: true)
        } else {
            showLauncherPanel()
        }
    }

    func showLauncherPanel() {
        guard let lPanel = launcherPanel else { return }
        isDragGhostActive = false
        isLauncherAnimatingOut = false
        hideMainPanel()
        hideDockPanels(animated: false)

        let mouseLocation = NSEvent.mouseLocation
        let activeScreen = NSScreen.screens.first { NSMouseInRect(mouseLocation, $0.frame, false) } ?? NSScreen.main
        guard let visibleFrame = activeScreen?.visibleFrame else { return }

        let width = min(max(round(visibleFrame.width * 0.48), 580), 760)
        let height = round(visibleFrame.height / 3.0)
        let x = round(visibleFrame.midX - (width / 2.0))
        let finalY = round(visibleFrame.maxY - height)
        let startY = round(visibleFrame.maxY + 8)

        let startFrame = NSRect(x: x, y: startY, width: width, height: height)
        let finalFrame = NSRect(x: x, y: finalY, width: width, height: height)

        AppLauncherService.shared.resetForOpen()

        lPanel.ignoresMouseEvents = false
        lPanel.alphaValue = 0.0
        lPanel.setFrame(startFrame, display: true)
        lPanel.makeKeyAndOrderFront(nil)
        lPanel.displayIfNeeded()

        DispatchQueue.main.async {
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.30
                ctx.timingFunction = CAMediaTimingFunction(controlPoints: 0.16, 1.0, 0.3, 1.0)
                lPanel.animator().setFrame(finalFrame, display: true)
                lPanel.animator().alphaValue = 1.0
            }
        }
    }

    func hideLauncherPanel(animated: Bool) {
        guard let lPanel = launcherPanel, lPanel.isVisible else { return }
        AppLauncherService.shared.isVisible = false

        if !animated {
            isLauncherAnimatingOut = false
            lPanel.ignoresMouseEvents = false
            lPanel.orderOut(nil)
            return
        }

        guard !isLauncherAnimatingOut else { return }
        isLauncherAnimatingOut = true

        var endFrame = lPanel.frame
        endFrame.origin.y = round((lPanel.screen?.visibleFrame.maxY ?? lPanel.frame.maxY) + 12)

        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.20
            ctx.timingFunction = CAMediaTimingFunction(name: .easeIn)
            lPanel.animator().setFrame(endFrame, display: true)
            lPanel.animator().alphaValue = 0.0
        }, completionHandler: { [weak self, weak lPanel] in
            if self?.isLauncherAnimatingOut == true {
                lPanel?.orderOut(nil)
                lPanel?.alphaValue = 1.0
                self?.isLauncherAnimatingOut = false
            }
        })
    }

    private func launchSelectedApp() {
        guard let app = AppLauncherService.shared.selectedApp else { return }
        launchApp(app)
    }

    private func revealSelectedApp() {
        guard let app = AppLauncherService.shared.selectedApp else { return }
        hideLauncherPanel(animated: false)
        AppLauncherService.shared.revealInFinder(app)
    }

    private func launchApp(_ app: InstalledApp) {
        hideLauncherPanel(animated: true)
        AppLauncherService.shared.launch(app)
    }

    func showMainPanel() {
        guard let panel = panel else { return }
        isDragGhostActive = false

        captureFrontmostApp()
        AccessibilityManager.shared.refresh()
        ClipboardStore.shared.selectMostRecentOnOpen()

        let mouseLocation = NSEvent.mouseLocation
        let activeScreen = NSScreen.screens.first { NSMouseInRect(mouseLocation, $0.frame, false) } ?? NSScreen.main
        guard let visibleFrame = activeScreen?.visibleFrame else { return }

        let x = round(visibleFrame.midX - (panel.frame.width / 2))
        let y = round(visibleFrame.midY - (panel.frame.height / 2) + 20)
        panel.ignoresMouseEvents = false
        panel.alphaValue = 1.0
        panel.setFrameOrigin(NSPoint(x: x, y: y))
        panel.makeKeyAndOrderFront(nil)
    }

    func hideMainPanel() {
        guard let panel = panel, panel.isVisible else { return }
        ClipboardStore.shared.activeModal = nil
        panel.ignoresMouseEvents = false
        panel.orderOut(nil)
    }

    // MARK: - 4 Köşe Destekli Dock Barı + Büyüyen 2 Sütunlu Pinler Kutucuğu
    func showDockPanels() {
        guard let dock = dockPanel, let pinsPanel = dockPinsPanel else { return }
        let corner = AppSettings.shared.hotCornerPosition
        guard corner != .disabled else { return }

        isDragGhostActive = false
        hideLauncherPanel(animated: false)
        hideMainPanel()
        captureFrontmostApp()

        let mouseLocation = NSEvent.mouseLocation
        let activeScreen = NSScreen.screens.first { NSMouseInRect(mouseLocation, $0.frame, false) } ?? NSScreen.main
        guard let visibleFrame = activeScreen?.visibleFrame else { return }

        let margin: CGFloat = 14
        let gap: CGFloat = 10
        let barHeight: CGFloat = 140
        let pinsCollapsedWidth: CGFloat = 244
        let pinsExpandedWidth: CGFloat = min(540, visibleFrame.width - 60)
        let pinsExpandedHeight: CGFloat = min(430, visibleFrame.height - 90)

        let totalAvail = visibleFrame.width - (margin * 2) - gap
        let recentBarWidth = max(480, min(totalAvail - pinsCollapsedWidth, 1180))

        dockOpensAtTop = corner.opensAtTop

        // Dikey konum (Üst köşeler -> üstten aşağı kayar, Alt köşeler -> alttan yukarı kayar)
        let finalY: CGFloat = dockOpensAtTop
            ? round(visibleFrame.maxY - barHeight - 10)
            : round(visibleFrame.minY + 10)
        let startY: CGFloat = dockOpensAtTop
            ? round(visibleFrame.maxY + 10)
            : round(visibleFrame.minY - barHeight - 10)
        let pinsExpandedY: CGFloat = dockOpensAtTop
            ? round(visibleFrame.maxY - pinsExpandedHeight - 10)
            : finalY

        // Yatay konum (Sol köşelerde bar solda / Pinler sağda; Sağ köşelerde bar sağda / Pinler solda)
        let barX: CGFloat
        let pinsX: CGFloat
        let pinsExpandedX: CGFloat

        if corner.pinsOnLeft {
            pinsX = round(visibleFrame.minX + margin)
            pinsExpandedX = pinsX
            barX = round(visibleFrame.maxX - margin - recentBarWidth)
        } else {
            barX = round(visibleFrame.minX + margin)
            pinsX = round(visibleFrame.maxX - margin - pinsCollapsedWidth)
            pinsExpandedX = round(visibleFrame.maxX - margin - pinsExpandedWidth)
        }

        let barStartFrame = NSRect(x: barX, y: startY, width: recentBarWidth, height: barHeight)
        let barFinalFrame = NSRect(x: barX, y: finalY, width: recentBarWidth, height: barHeight)

        let pinsStartFrame = NSRect(x: pinsX, y: startY, width: pinsCollapsedWidth, height: barHeight)
        dockPinsCollapsedFrame = NSRect(x: pinsX, y: finalY, width: pinsCollapsedWidth, height: barHeight)
        dockPinsExpandedFrame = NSRect(x: pinsExpandedX, y: pinsExpandedY, width: pinsExpandedWidth, height: pinsExpandedHeight)

        isDockAnimatingOut = false
        dockPinsState.isExpanded = false
        dockOpenedAt = Date()
        dockMouseEntered = false
        dockMouseLeftAt = nil

        dock.ignoresMouseEvents = false
        dock.alphaValue = 0.0
        dock.setFrame(barStartFrame, display: true)
        dock.orderFrontRegardless()

        pinsPanel.ignoresMouseEvents = false
        pinsPanel.alphaValue = 0.0
        pinsPanel.setFrame(pinsStartFrame, display: true)
        pinsPanel.orderFrontRegardless()

        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.20
            ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
            dock.animator().setFrame(barFinalFrame, display: true)
            dock.animator().alphaValue = 1.0
            pinsPanel.animator().setFrame(self.dockPinsCollapsedFrame, display: true)
            pinsPanel.animator().alphaValue = 1.0
        }

        startDockHoverWatch()
    }

    func hideDockPanels(animated: Bool) {
        dockHoverTimer?.invalidate()
        dockHoverTimer = nil

        let dock = dockPanel
        let pinsPanel = dockPinsPanel
        let anyVisible = (dock?.isVisible ?? false) || (pinsPanel?.isVisible ?? false)
        guard anyVisible else { return }

        if !animated {
            isDockAnimatingOut = false
            dockPinsState.isExpanded = false
            dock?.ignoresMouseEvents = false
            pinsPanel?.ignoresMouseEvents = false
            dock?.orderOut(nil)
            pinsPanel?.orderOut(nil)
            return
        }

        guard !isDockAnimatingOut else { return }
        isDockAnimatingOut = true
        dockPinsState.isExpanded = false

        let dy: CGFloat = dockOpensAtTop ? 164 : -164

        var barEnd = dock?.frame ?? .zero
        barEnd.origin.y += dy

        var pinsEnd = dockPinsCollapsedFrame
        pinsEnd.origin.y += dy

        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.18
            ctx.timingFunction = CAMediaTimingFunction(name: .easeIn)
            dock?.animator().setFrame(barEnd, display: true)
            dock?.animator().alphaValue = 0.0
            pinsPanel?.animator().setFrame(pinsEnd, display: true)
            pinsPanel?.animator().alphaValue = 0.0
        }, completionHandler: { [weak self, weak dock, weak pinsPanel] in
            if self?.isDockAnimatingOut == true {
                dock?.orderOut(nil)
                pinsPanel?.orderOut(nil)
                self?.isDockAnimatingOut = false
            }
        })
    }

    private func setDockPinsExpanded(_ expand: Bool) {
        guard dockPinsState.isExpanded != expand,
              let pinsPanel = dockPinsPanel,
              pinsPanel.isVisible,
              !isDockAnimatingOut,
              !isDragGhostActive else { return }

        dockPinsState.isExpanded = expand
        let targetFrame = expand ? dockPinsExpandedFrame : dockPinsCollapsedFrame

        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.20
            ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
            pinsPanel.animator().setFrame(targetFrame, display: true)
        }
    }

    private func startDockHoverWatch() {
        dockHoverTimer?.invalidate()
        dockHoverTimer = Timer.scheduledTimer(withTimeInterval: 0.07, repeats: true) { [weak self] _ in
            guard let self = self,
                  let dock = self.dockPanel,
                  self.dockPinsPanel != nil,
                  dock.isVisible,
                  !self.isDockAnimatingOut,
                  !self.isDragGhostActive else { return }

            if NSEvent.pressedMouseButtons != 0 {
                self.dockMouseLeftAt = nil
                return
            }

            let mouse = NSEvent.mouseLocation
            let overDock = dock.frame.insetBy(dx: -16, dy: -16).contains(mouse)
            let pinsHitRect = (self.dockPinsState.isExpanded ? self.dockPinsExpandedFrame : self.dockPinsCollapsedFrame)
                .insetBy(dx: -10, dy: -10)
            let overPins = pinsHitRect.contains(mouse)

            if overPins && !self.dockPinsState.isExpanded {
                self.setDockPinsExpanded(true)
            } else if !overPins && self.dockPinsState.isExpanded {
                self.setDockPinsExpanded(false)
            }

            let bridgeRect = dock.frame.union(self.dockPinsCollapsedFrame).insetBy(dx: -14, dy: -16)
            if overDock || overPins || bridgeRect.contains(mouse) {
                self.dockMouseEntered = true
                self.dockMouseLeftAt = nil
                return
            }

            if !self.dockMouseEntered, let opened = self.dockOpenedAt, Date().timeIntervalSince(opened) < 0.75 {
                return
            }

            if let leftAt = self.dockMouseLeftAt {
                if Date().timeIntervalSince(leftAt) >= 0.28 {
                    self.hideDockPanels(animated: true)
                }
            } else {
                self.dockMouseLeftAt = Date()
            }
        }
    }

    private func captureFrontmostApp() {
        if let frontmost = NSWorkspace.shared.frontmostApplication,
           frontmost.bundleIdentifier != Bundle.main.bundleIdentifier {
            previousApplication = frontmost
        }
    }

    // MARK: - Menü Aksiyonları
    @objc private func togglePanelAction() {
        toggleMainPanel()
    }

    @objc private func toggleLauncherAction() {
        toggleLauncherPanel()
    }

    @objc private func openSettingsAction() {
        hideDockPanels(animated: false)
        showMainPanel()
        ClipboardStore.shared.activeModal = .settings
    }

    @objc private func selectHotCornerAction(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let pos = HotCornerPosition(rawValue: raw) else { return }
        AppSettings.shared.hotCornerPosition = pos
    }

    @objc private func toggleSnippetsAction() {
        SnippetExpander.shared.isEnabled.toggle()
        snippetsMenuItem?.state = SnippetExpander.shared.isEnabled ? .on : .off
    }

    @objc private func toggleLaunchAtLoginAction() {
        let next = !LaunchAtLoginManager.shared.isEnabled
        LaunchAtLoginManager.shared.setEnabled(next)
        launchAtLoginMenuItem?.state = LaunchAtLoginManager.shared.isEnabled ? .on : .off
    }

    @objc private func requestAccessibilityAction() {
        AccessibilityManager.shared.requestPermission()
    }

    @objc private func clearHistoryAction() {
        ClipboardStore.shared.clearUnpinnedHistory()
    }

    @objc private func quitAction() {
        NSApp.terminate(nil)
    }
}

private struct DockPinsWrapperView: View {
    @ObservedObject var store: ClipboardStore
    @ObservedObject var pinsState: DockPinsState
    let onPaste: (ClipboardItem) -> Void
    let onDragStart: () -> Void

    var body: some View {
        DockPinsView(
            store: store,
            isExpanded: pinsState.isExpanded,
            onPaste: onPaste,
            onDragStart: onDragStart
        )
    }
}

extension AppDelegate: NSMenuDelegate {
    func menuWillOpen(_ menu: NSMenu) {
        refreshMenuTitles()
        accessibilityMenuItem?.title = accessibilityStatusTitle()
        snippetsMenuItem?.state = SnippetExpander.shared.isEnabled ? .on : .off
        launchAtLoginMenuItem?.state = LaunchAtLoginManager.shared.isEnabled ? .on : .off
    }
}
