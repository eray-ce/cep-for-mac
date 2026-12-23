import AppKit
import Combine
import Foundation

/// Mac'te yüklü bir uygulamanın CEp Başlatıcı modeli.
struct InstalledApp: Identifiable, Equatable {
    let id: String          // Bundle dosya yolu (benzersiz)
    let name: String        // Yerelleştirilmiş görünen ad (ör. "Sistem Ayarları", "Safari")
    let rawName: String     // Diskteki .app adı (ör. "System Settings", "Safari")
    let url: URL
    let bundleId: String
    let icon: NSImage
    var launchCount: Int
    var lastLaunchedAt: Date?

    static func == (lhs: InstalledApp, rhs: InstalledApp) -> Bool {
        lhs.id == rhs.id &&
        lhs.launchCount == rhs.launchCount &&
        lhs.lastLaunchedAt == rhs.lastLaunchedAt
    }
}

/// Mac'teki tüm uygulamaları arkaplanda hızlıca indeksler,
/// fuzzy eşleştirme + kullanım sıklığı (frecency) ile sıralar ve anında başlatır.
final class AppLauncherService: ObservableObject {
    static let shared = AppLauncherService()

    private static let usageCountsKey = "cepim.launcher.usageCounts"
    private static let usageDatesKey = "cepim.launcher.usageDates"

    @Published private(set) var allApps: [InstalledApp] = []
    @Published var searchText: String = ""
    @Published var selectedIndex: Int = 0
    @Published var isVisible: Bool = false
    @Published var focusToken: Int = 0

    private let scanQueue = DispatchQueue(label: "com.erayce.cepim.appindex", qos: .userInitiated)
    private var lastScanAt: Date = .distantPast
    private var usageCounts: [String: Int] = [:]
    private var usageDates: [String: TimeInterval] = [:]

    private init() {
        loadUsageStats()
        refreshApps(force: true)
    }

    var filteredApps: [InstalledApp] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return [] }

        let foldedQuery = Self.fold(query)
        guard !foldedQuery.isEmpty else { return [] }

        var scored: [(InstalledApp, Int)] = []
        scored.reserveCapacity(24)

        for app in allApps {
            let scoreName = Self.matchScore(query: foldedQuery, target: Self.fold(app.name))
            let scoreRaw = Self.matchScore(query: foldedQuery, target: Self.fold(app.rawName))
            let baseScore = max(scoreName, scoreRaw)
            guard baseScore > 0 else { continue }

            let freqBoost = min(app.launchCount * 24, 190)
            let recencyBoost: Int
            if let last = app.lastLaunchedAt {
                let hours = Date().timeIntervalSince(last) / 3600.0
                if hours < 6 { recencyBoost = 55 }
                else if hours < 48 { recencyBoost = 28 }
                else if hours < 168 { recencyBoost = 12 }
                else { recencyBoost = 0 }
            } else {
                recencyBoost = 0
            }

            scored.append((app, baseScore + freqBoost + recencyBoost))
        }

        scored.sort { lhs, rhs in
            if lhs.1 != rhs.1 { return lhs.1 > rhs.1 }
            return lhs.0.name.localizedCaseInsensitiveCompare(rhs.0.name) == .orderedAscending
        }

        return Array(scored.prefix(12).map { $0.0 })
    }

    var selectedApp: InstalledApp? {
        let list = filteredApps
        guard !list.isEmpty else { return nil }
        let idx = max(0, min(selectedIndex, list.count - 1))
        return list[idx]
    }

    func resetForOpen() {
        searchText = ""
        selectedIndex = 0
        isVisible = true
        focusToken += 1
        // 2 dakikadan eskiyse arkaplanda yeni kurulan uygulamaları sessizce tara
        if Date().timeIntervalSince(lastScanAt) > 120 {
            refreshApps(force: false)
        }
    }

    func moveSelection(delta: Int) {
        let list = filteredApps
        guard !list.isEmpty else {
            selectedIndex = 0
            return
        }
        let next = (selectedIndex + delta + list.count) % list.count
        selectedIndex = next
    }

    func clampSelection() {
        let count = filteredApps.count
        if count == 0 {
            selectedIndex = 0
        } else if selectedIndex >= count {
            selectedIndex = 0
        }
    }

    func launch(_ app: InstalledApp, completion: (() -> Void)? = nil) {
        recordLaunch(for: app)
        let config = NSWorkspace.OpenConfiguration()
        config.activates = true
        NSWorkspace.shared.openApplication(at: app.url, configuration: config) { _, _ in
            DispatchQueue.main.async {
                completion?()
            }
        }
    }

    func revealInFinder(_ app: InstalledApp) {
        NSWorkspace.shared.activateFileViewerSelecting([app.url])
    }

    func refreshApps(force: Bool) {
        if !force && Date().timeIntervalSince(lastScanAt) < 30 { return }
        lastScanAt = Date()

        let countsSnapshot = usageCounts
        let datesSnapshot = usageDates

        scanQueue.async {
            let roots: [URL] = [
                URL(fileURLWithPath: "/Applications", isDirectory: true),
                URL(fileURLWithPath: "/System/Applications", isDirectory: true),
                URL(fileURLWithPath: "/System/Applications/Utilities", isDirectory: true),
                URL(fileURLWithPath: "/System/Cryptexes/App/System/Applications", isDirectory: true),
                FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications", isDirectory: true)
            ]

            var foundByPath: [String: InstalledApp] = [:]
            var foundByBundleId = Set<String>()
            let fm = FileManager.default

            func registerBundle(at url: URL) {
                let resolvedURL = url.resolvingSymlinksInPath().standardizedFileURL
                let path = resolvedURL.path
                guard foundByPath[path] == nil else { return }

                // CEp'in kendisini listede göstermeye gerek yok
                let bundle = Bundle(url: resolvedURL)
                let bundleId = bundle?.bundleIdentifier ?? ""
                if bundleId == "com.erayce.cepim" { return }
                if !bundleId.isEmpty && foundByBundleId.contains(bundleId) { return }

                let rawName = resolvedURL.deletingPathExtension().lastPathComponent
                let displayName = fm.displayName(atPath: path)
                    .replacingOccurrences(of: ".app", with: "")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                let finalName = displayName.isEmpty ? rawName : displayName

                let icon = NSWorkspace.shared.icon(forFile: path)
                icon.size = NSSize(width: 64, height: 64)

                let count = countsSnapshot[path] ?? 0
                let lastDate = datesSnapshot[path].map { Date(timeIntervalSince1970: $0) }

                if !bundleId.isEmpty {
                    foundByBundleId.insert(bundleId)
                }

                foundByPath[path] = InstalledApp(
                    id: path,
                    name: finalName,
                    rawName: rawName,
                    url: resolvedURL,
                    bundleId: bundleId,
                    icon: icon,
                    launchCount: count,
                    lastLaunchedAt: lastDate
                )
            }

            func scanDirectory(_ dir: URL, depth: Int) {
                guard depth <= 2 else { return }
                guard let children = try? fm.contentsOfDirectory(
                    at: dir,
                    includingPropertiesForKeys: [.isDirectoryKey, .isPackageKey],
                    options: [.skipsHiddenFiles]
                ) else { return }

                for child in children {
                    if child.pathExtension.lowercased() == "app" {
                        registerBundle(at: child)
                    } else if depth < 2 {
                        let values = try? child.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey])
                        if values?.isDirectory == true && values?.isPackage != true {
                            scanDirectory(child, depth: depth + 1)
                        }
                    }
                }
            }

            for root in roots where fm.fileExists(atPath: root.path) {
                scanDirectory(root, depth: 0)
            }

            let finderURL = URL(fileURLWithPath: "/System/Library/CoreServices/Finder.app")
            if fm.fileExists(atPath: finderURL.path) {
                registerBundle(at: finderURL)
            }

            let sorted = foundByPath.values.sorted { lhs, rhs in
                if lhs.launchCount != rhs.launchCount { return lhs.launchCount > rhs.launchCount }
                return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
            }

            DispatchQueue.main.async {
                self.allApps = sorted
            }
        }
    }

    // MARK: - Kullanım Sıklığı (Frecency)
    private func loadUsageStats() {
        usageCounts = (UserDefaults.standard.dictionary(forKey: Self.usageCountsKey) as? [String: Int]) ?? [:]
        usageDates = (UserDefaults.standard.dictionary(forKey: Self.usageDatesKey) as? [String: TimeInterval]) ?? [:]
    }

    private func recordLaunch(for app: InstalledApp) {
        let now = Date()
        let nextCount = (usageCounts[app.id] ?? 0) + 1
        usageCounts[app.id] = nextCount
        usageDates[app.id] = now.timeIntervalSince1970
        UserDefaults.standard.set(usageCounts, forKey: Self.usageCountsKey)
        UserDefaults.standard.set(usageDates, forKey: Self.usageDatesKey)

        if let idx = allApps.firstIndex(where: { $0.id == app.id }) {
            allApps[idx].launchCount = nextCount
            allApps[idx].lastLaunchedAt = now
        }
    }

    // MARK: - Türkçe Duyarlı Fuzzy Puanlama
    private static func fold(_ input: String) -> String {
        input
            .replacingOccurrences(of: "İ", with: "i")
            .replacingOccurrences(of: "I", with: "i")
            .replacingOccurrences(of: "ı", with: "i")
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "tr_TR"))
            .lowercased()
    }

    private static func matchScore(query: String, target: String) -> Int {
        guard !query.isEmpty, !target.isEmpty else { return 0 }

        if target == query { return 1200 }
        if target.hasPrefix(query) { return 1000 - min(target.count - query.count, 40) }

        // Kelime başlangıcı eşleşmesi (ör. "app" -> "Windows App", "pro" -> "Logic Pro")
        let words = target.split { !$0.isLetter && !$0.isNumber }
        if words.contains(where: { $0.hasPrefix(query) }) {
            return 840 - min(target.count, 40)
        }

        // Alt dize eşleşmesi
        if let range = target.range(of: query) {
            let offset = target.distance(from: target.startIndex, to: range.lowerBound)
            return 680 - min(offset * 8, 120)
        }

        // Baş harf (acronym) veya sıralı fuzzy eşleşme (ör. "vsc" -> "Visual Studio Code", "wa" -> "WhatsApp")
        let qChars = Array(query)
        let tChars = Array(target)
        var qi = 0
        var prevMatch = -1
        var consecutiveBonus = 0
        var totalGap = 0
        var wordStartHits = 0

        for ti in 0..<tChars.count {
            if tChars[ti] == qChars[qi] {
                if prevMatch >= 0 {
                    let gap = ti - prevMatch - 1
                    totalGap += gap
                    if gap == 0 { consecutiveBonus += 24 }
                }
                if ti == 0 || !tChars[ti - 1].isLetter {
                    wordStartHits += 1
                }
                prevMatch = ti
                qi += 1
                if qi == qChars.count { break }
            }
        }

        guard qi == qChars.count else { return 0 }
        return max(120, 440 + consecutiveBonus + (wordStartHits * 35) - (totalGap * 6))
    }
}
