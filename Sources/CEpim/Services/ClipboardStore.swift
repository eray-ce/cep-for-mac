import AppKit
import Combine
import Foundation

/// Aktif odaklanılan sütun (klavye ile Tab ve yukarı/aşağı navigasyon için).
enum ActiveColumn: Int, CaseIterable {
    case pins = 0
    case images = 1
    case texts = 2
}

/// Ana pencere içinde açılan hafif buzlu cam modal türleri.
enum ActiveModal: Equatable {
    case editPin(ClipboardItem)
    case addQuicklink
    case manageSnippets
    case settings
}

/// Arayüz ile SQLite veritabanı, ClipboardMonitor, Pin Kısayolları ve Snippets arasındaki merkezi durum yöneticisi.
final class ClipboardStore: ObservableObject {
    static let shared = ClipboardStore()

    @Published private(set) var allItems: [ClipboardItem] = []
    @Published private(set) var snippets: [SnippetItem] = []
    @Published var searchText: String = ""
    @Published var selectedItemID: String?
    @Published var activeColumn: ActiveColumn = .texts
    @Published var activeModal: ActiveModal?
    @Published var toastMessage: String?

    var onPinHotKeysChanged: (() -> Void)?

    private let db = DatabaseManager.shared
    private let monitor = ClipboardMonitor()
    private var toastWorkItem: DispatchWorkItem?

    private init() {
        reloadFromDatabase()
        reloadSnippets()
        monitor.onNewItem = { [weak self] incoming in
            guard let self = self else { return }
            let saved = self.db.upsertItem(incoming)
            DispatchQueue.main.async {
                self.reloadFromDatabase()
                if self.selectedItemID == nil {
                    self.selectedItemID = saved.id
                }
            }
        }
        monitor.start()
    }

    // MARK: - Filtrelenmiş Sütun Listeleri
    private func matchesSearch(_ item: ClipboardItem) -> Bool {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return true }
        let q = query.lowercased()
        if item.displayTitle.lowercased().contains(q) { return true }
        if (item.textContent ?? "").lowercased().contains(q) { return true }
        if item.sourceAppName.lowercased().contains(q) { return true }
        if (item.dimensionsText ?? "").lowercased().contains(q) { return true }
        if (item.shortcutKey ?? "").lowercased().contains(q) { return true }
        return false
    }

    var pinnedItems: [ClipboardItem] {
        allItems
            .filter { $0.isPinned && matchesSearch($0) }
            .sorted { $0.pinOrder < $1.pinOrder }
    }

    var allPinnedWithGlobalShortcut: [ClipboardItem] {
        allItems.filter { $0.isPinned && $0.hasGlobalShortcut }
    }

    var recentImages: [ClipboardItem] {
        allItems
            .filter { !$0.isPinned && $0.kind == .image && matchesSearch($0) }
            .sorted { $0.updatedAt > $1.updatedAt }
    }

    var recentTexts: [ClipboardItem] {
        allItems
            .filter { !$0.isPinned && $0.kind != .image && matchesSearch($0) }
            .sorted { $0.updatedAt > $1.updatedAt }
    }

    var unpinnedCount: Int {
        allItems.filter { !$0.isPinned }.count
    }

    var selectedItem: ClipboardItem? {
        if let id = selectedItemID, let found = allItems.first(where: { $0.id == id }) {
            return found
        }
        return latestUnpinnedItem ?? pinnedItems.first
    }

    var latestUnpinnedItem: ClipboardItem? {
        allItems
            .filter { !$0.isPinned }
            .sorted { $0.updatedAt > $1.updatedAt }
            .first
    }

    func selectMostRecentOnOpen() {
        searchText = ""
        activeModal = nil
        if let latest = latestUnpinnedItem {
            selectedItemID = latest.id
            activeColumn = (latest.kind == .image) ? .images : .texts
        } else if let firstPin = pinnedItems.first {
            selectedItemID = firstPin.id
            activeColumn = .pins
        } else {
            selectedItemID = nil
            activeColumn = .texts
        }
    }

    func selectItem(_ item: ClipboardItem) {
        selectedItemID = item.id
        if item.isPinned {
            activeColumn = .pins
        } else if item.kind == .image {
            activeColumn = .images
        } else {
            activeColumn = .texts
        }
    }

    // MARK: - Klavye Navigasyonu
    func moveSelection(delta: Int) {
        let list = items(in: activeColumn)
        guard !list.isEmpty else {
            switchColumn(delta: delta >= 0 ? 1 : -1)
            return
        }

        if let currentID = selectedItemID,
           let idx = list.firstIndex(where: { $0.id == currentID }) {
            let nextIdx = max(0, min(list.count - 1, idx + delta))
            selectedItemID = list[nextIdx].id
        } else {
            selectedItemID = list.first?.id
        }
    }

    func switchColumn(delta: Int) {
        let order = ActiveColumn.allCases
        guard let currentIndex = order.firstIndex(of: activeColumn) else { return }

        for step in 1...order.count {
            let candidateIdx = (currentIndex + (delta * step) + order.count * 2) % order.count
            let candidate = order[candidateIdx]
            let list = items(in: candidate)
            if !list.isEmpty {
                activeColumn = candidate
                selectedItemID = list.first?.id
                return
            }
        }
    }

    private func items(in column: ActiveColumn) -> [ClipboardItem] {
        switch column {
        case .pins: return pinnedItems
        case .images: return recentImages
        case .texts: return recentTexts
        }
    }

    // MARK: - Pano & Pin Aksiyonları
    func reloadFromDatabase() {
        allItems = db.fetchAllItems()
    }

    func reloadSnippets() {
        snippets = db.fetchAllSnippets()
    }

    func writeToPasteboardAndTouch(_ item: ClipboardItem) {
        monitor.writeToPasteboard(item)
        db.touchItem(id: item.id)
        reloadFromDatabase()
        selectedItemID = item.id
    }

    func copyOnlyToClipboard(_ item: ClipboardItem, onComplete: (() -> Void)? = nil) {
        writeToPasteboardAndTouch(item)
        showToast("Panoya kopyalandı")
        onComplete?()
    }

    func togglePin(_ item: ClipboardItem) {
        db.setPinned(id: item.id, isPinned: !item.isPinned)
        reloadFromDatabase()
        onPinHotKeysChanged?()
        showToast(item.isPinned ? "Pinden çıkarıldı" : "Pinlere sabitlendi")
    }

    func updatePinMetadata(
        id: String,
        customTitle: String?,
        textContent: String? = nil,
        shortcutKey: String?,
        shortcutModifiers: Int?,
        shortcutKeyCode: Int?
    ) {
        db.updatePinMetadata(
            id: id,
            customTitle: customTitle,
            textContent: textContent,
            shortcutKey: shortcutKey,
            shortcutModifiers: shortcutModifiers,
            shortcutKeyCode: shortcutKeyCode
        )
        reloadFromDatabase()
        onPinHotKeysChanged?()
        showToast("Pin güncellendi")
    }

    func createQuicklink(
        title: String,
        target: String,
        shortcutKey: String?,
        shortcutModifiers: Int?,
        shortcutKeyCode: Int?
    ) {
        let created = db.createQuicklink(
            title: title,
            target: target,
            shortcutKey: shortcutKey,
            shortcutModifiers: shortcutModifiers,
            shortcutKeyCode: shortcutKeyCode
        )
        reloadFromDatabase()
        selectedItemID = created.id
        activeColumn = .pins
        onPinHotKeysChanged?()
        showToast("Quicklink eklendi")
    }

    func convertToQuicklink(_ item: ClipboardItem) {
        db.convertToQuicklink(id: item.id)
        reloadFromDatabase()
        selectedItemID = item.id
        activeColumn = .pins
        onPinHotKeysChanged?()
        showToast("Quicklink olarak pinlendi")
    }

    func deleteItem(_ item: ClipboardItem) {
        let wasSelected = (selectedItemID == item.id)
        let hadHotKey = item.hasGlobalShortcut
        db.deleteItem(id: item.id)
        reloadFromDatabase()
        if hadHotKey {
            onPinHotKeysChanged?()
        }
        if wasSelected {
            selectedItemID = latestUnpinnedItem?.id ?? pinnedItems.first?.id
        }
        showToast("Öğe silindi")
    }

    func clearUnpinnedHistory() {
        db.clearUnpinnedHistory()
        reloadFromDatabase()
        selectedItemID = pinnedItems.first?.id
        showToast("Geçmiş temizlendi (pinler korundu)")
    }

    // MARK: - Snippets Aksiyonları
    func saveSnippet(id: String? = nil, keyword: String, title: String, content: String, isEnabled: Bool = true) {
        let cleanKeyword = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanKeyword.isEmpty, !content.isEmpty else { return }

        let item = SnippetItem(
            id: id ?? UUID().uuidString,
            keyword: cleanKeyword,
            title: cleanTitle.isEmpty ? cleanKeyword : cleanTitle,
            content: content,
            isEnabled: isEnabled,
            createdAt: Date()
        )
        db.saveSnippet(item)
        reloadSnippets()
        showToast("Snippet kaydedildi (\(cleanKeyword))")
    }

    func toggleSnippet(_ snippet: SnippetItem) {
        db.toggleSnippet(id: snippet.id, isEnabled: !snippet.isEnabled)
        reloadSnippets()
    }

    func deleteSnippet(_ snippet: SnippetItem) {
        db.deleteSnippet(id: snippet.id)
        reloadSnippets()
        showToast("Snippet silindi")
    }

    // MARK: - Drag & Drop
    func dragItemProvider(for item: ClipboardItem) -> NSItemProvider {
        switch item.kind {
        case .image:
            if let filename = item.imageFilename {
                let fileURL = db.imageURL(for: filename)
                if let provider = NSItemProvider(contentsOf: fileURL) {
                    provider.suggestedName = "CEpim_\(item.dimensionsText ?? "gorsel").png"
                    return provider
                }
            }
            return NSItemProvider()
        case .text, .quicklink:
            return NSItemProvider(object: (item.textContent ?? "") as NSString)
        }
    }

    func showToast(_ message: String) {
        toastWorkItem?.cancel()
        toastMessage = message
        let work = DispatchWorkItem { [weak self] in
            self?.toastMessage = nil
        }
        toastWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6, execute: work)
    }
}
