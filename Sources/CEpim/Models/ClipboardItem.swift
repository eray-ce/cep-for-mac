import Foundation

/// CEpim'de saklanan her pano/pin/quicklink öğesinin veri modeli.
enum ClipboardItemKind: String, Codable {
    case text
    case image
    case quicklink
}

struct ClipboardItem: Identifiable, Equatable {
    let id: String
    var kind: ClipboardItemKind
    var textContent: String?
    var imageFilename: String?
    var imageWidth: Int?
    var imageHeight: Int?
    var byteSize: Int
    var sourceAppName: String
    var sourceAppBundleId: String?
    var createdAt: Date
    var updatedAt: Date
    var isPinned: Bool
    var pinOrder: Int
    var customTitle: String?
    var contentHash: String
    /// Görünen kısayol etiketi (ör. "⌥⇧1")
    var shortcutKey: String?
    /// Carbon modifier mask (controlKey / optionKey / shiftKey / cmdKey)
    var shortcutModifiers: Int?
    /// Carbon virtual keyCode (kVK_ANSI_...)
    var shortcutKeyCode: Int?

    var hasGlobalShortcut: Bool {
        shortcutKeyCode != nil && shortcutModifiers != nil && !(shortcutKey ?? "").isEmpty
    }

    var displayTitle: String {
        if let custom = customTitle?.trimmingCharacters(in: .whitespacesAndNewlines), !custom.isEmpty {
            return custom
        }
        switch kind {
        case .text, .quicklink:
            let cleaned = (textContent ?? "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .replacingOccurrences(of: "\n", with: " ")
            return cleaned.isEmpty ? "(Boş Metin)" : cleaned
        case .image:
            if let w = imageWidth, let h = imageHeight {
                return "Görsel \(w)×\(h)"
            }
            return "Görsel"
        }
    }

    var isURL: Bool {
        guard kind == .text || kind == .quicklink,
              let raw = textContent?.trimmingCharacters(in: .whitespacesAndNewlines),
              let url = URL(string: raw),
              let scheme = url.scheme?.lowercased(),
              ["http", "https"].contains(scheme),
              url.host != nil else {
            return false
        }
        return true
    }

    var isLocalPath: Bool {
        guard kind == .quicklink,
              let raw = textContent?.trimmingCharacters(in: .whitespacesAndNewlines) else {
            return false
        }
        return raw.hasPrefix("/") || raw.hasPrefix("~")
    }

    var dimensionsText: String? {
        guard let w = imageWidth, let h = imageHeight else { return nil }
        return "\(w)×\(h)"
    }

    var formattedByteSize: String {
        if byteSize < 1024 {
            return "\(byteSize) B"
        } else if byteSize < 1024 * 1024 {
            return String(format: "%.1f KB", Double(byteSize) / 1024.0)
        } else {
            return String(format: "%.2f MB", Double(byteSize) / (1024.0 * 1024.0))
        }
    }

    var metaSummary: String {
        switch kind {
        case .image:
            let dims = dimensionsText ?? "Görsel"
            return "\(dims) • \(formattedByteSize)"
        case .quicklink:
            return isLocalPath ? "Klasör / Dosya Quicklink" : "Web Quicklink"
        case .text:
            let text = textContent ?? ""
            let chars = text.count
            let words = text.split { $0.isWhitespace || $0.isNewline }.count
            return "\(chars) karakter • \(words) kelime"
        }
    }

    var relativeTimeString: String {
        let diff = Int(Date().timeIntervalSince(updatedAt))
        if diff < 45 { return "Şimdi" }
        if diff < 3600 { return "\(diff / 60) dk" }
        if diff < 86400 { return "\(diff / 3600) sa" }
        let df = DateFormatter()
        df.locale = Locale(identifier: "tr_TR")
        df.dateFormat = "d MMM"
        return df.string(from: updatedAt)
    }

    var fullTimestampString: String {
        let df = DateFormatter()
        df.locale = Locale(identifier: "tr_TR")
        df.dateFormat = "d MMM yyyy, HH:mm:ss"
        return df.string(from: updatedAt)
    }
}

/// Otomatik metin genişletme (Snippet) veri modeli.
struct SnippetItem: Identifiable, Equatable {
    let id: String
    var keyword: String      // Örn: ";mail", ";iban", "!adres"
    var title: String        // Örn: "E-posta Adresim"
    var content: String      // Yerleştirilecek uzun metin ({tarih}, {saat} destekler)
    var isEnabled: Bool
    var createdAt: Date
}
