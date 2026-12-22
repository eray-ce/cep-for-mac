import AppKit
import Carbon.HIToolbox
import Combine
import Foundation

/// Hızlı Dock Barı'nın hangi ekran köşesinden tetiklenip hangi kenarda açılacağını belirler.
enum HotCornerPosition: String, CaseIterable, Identifiable {
    case bottomLeft = "bottomLeft"
    case bottomRight = "bottomRight"
    case topLeft = "topLeft"
    case topRight = "topRight"
    case disabled = "disabled"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .bottomLeft: return "Sol Alt Köşe"
        case .bottomRight: return "Sağ Alt Köşe"
        case .topLeft: return "Sol Üst Köşe"
        case .topRight: return "Sağ Üst Köşe"
        case .disabled: return "Kapalı"
        }
    }

    var shortLabel: String {
        switch self {
        case .bottomLeft: return "Sol Alt"
        case .bottomRight: return "Sağ Alt"
        case .topLeft: return "Sol Üst"
        case .topRight: return "Sağ Üst"
        case .disabled: return "Kapalı"
        }
    }

    /// Bar ekranın üst kenarından mı yoksa alt kenarından mı açılsın?
    var opensAtTop: Bool {
        self == .topLeft || self == .topRight
    }

    /// Pinler kutusu barın sağında mı solunda mı dursun?
    /// (Sol köşelerden açılınca Pinler sağda, sağ köşelerden açılınca farenin hemen ulaşması için son kopyalananlar sağda / Pinler solda veya sağda)
    var pinsOnLeft: Bool {
        self == .bottomRight || self == .topRight
    }
}

/// CEpim'in kullanıcı tercihlerini (ana açılış kısayolu, 4 köşe Dock barı ayarı) UserDefaults ile kalıcı yönetir.
final class AppSettings: ObservableObject {
    static let shared = AppSettings()

    private static let hotCornerPosKey = "cepim.hotCorner.position"
    private static let legacyHotCornerKey = "cepim.hotCorner.bottomLeft.enabled"
    private static let mainKeyCodeKey = "cepim.hotkey.main.keyCode"
    private static let mainModifiersKey = "cepim.hotkey.main.modifiers"

    @Published var hotCornerPosition: HotCornerPosition {
        didSet {
            UserDefaults.standard.set(hotCornerPosition.rawValue, forKey: Self.hotCornerPosKey)
            onSettingsChanged?()
        }
    }

    @Published var mainHotKeyCode: Int {
        didSet {
            UserDefaults.standard.set(mainHotKeyCode, forKey: Self.mainKeyCodeKey)
            onMainHotKeyChanged?()
        }
    }

    @Published var mainHotKeyModifiers: Int {
        didSet {
            UserDefaults.standard.set(mainHotKeyModifiers, forKey: Self.mainModifiersKey)
            onMainHotKeyChanged?()
        }
    }

    var onSettingsChanged: (() -> Void)?
    var onMainHotKeyChanged: (() -> Void)?

    var mainHotKeyDisplay: String {
        HotKeyManager.displayString(keyCode: mainHotKeyCode, carbonModifiers: mainHotKeyModifiers)
    }

    private init() {
        // Köşe ayarı (eski boolean ayarıyla geriye uyumlu)
        if let savedRaw = UserDefaults.standard.string(forKey: Self.hotCornerPosKey),
           let pos = HotCornerPosition(rawValue: savedRaw) {
            self.hotCornerPosition = pos
        } else if UserDefaults.standard.object(forKey: Self.legacyHotCornerKey) != nil,
                  UserDefaults.standard.bool(forKey: Self.legacyHotCornerKey) == false {
            self.hotCornerPosition = .disabled
        } else {
            self.hotCornerPosition = .bottomLeft
        }

        // Ana açılış kısayolu (varsayılan: Ctrl + I)
        if UserDefaults.standard.object(forKey: Self.mainKeyCodeKey) != nil,
           UserDefaults.standard.object(forKey: Self.mainModifiersKey) != nil {
            self.mainHotKeyCode = UserDefaults.standard.integer(forKey: Self.mainKeyCodeKey)
            self.mainHotKeyModifiers = UserDefaults.standard.integer(forKey: Self.mainModifiersKey)
        } else {
            self.mainHotKeyCode = kVK_ANSI_I
            self.mainHotKeyModifiers = controlKey
        }
    }

    func updateMainHotKey(keyCode: Int, modifiers: Int) {
        mainHotKeyCode = keyCode
        mainHotKeyModifiers = modifiers
    }

    func resetMainHotKeyToDefault() {
        mainHotKeyCode = kVK_ANSI_I
        mainHotKeyModifiers = controlKey
    }
}
