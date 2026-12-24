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

/// Anlık çeviri yönü (baloncuktan ve Ayarlar'dan tek tıkla değiştirilebilir).
enum TranslateDirection: String, CaseIterable, Identifiable, Sendable {
    case enToTr = "enToTr"
    case trToEn = "trToEn"

    var id: String { rawValue }

    var sourceLang: String {
        switch self {
        case .enToTr: return "en"
        case .trToEn: return "tr"
        }
    }

    var targetLang: String {
        switch self {
        case .enToTr: return "tr"
        case .trToEn: return "en"
        }
    }

    var label: String {
        switch self {
        case .enToTr: return "EN → TR"
        case .trToEn: return "TR → EN"
        }
    }

    var swapped: TranslateDirection {
        self == .enToTr ? .trToEn : .enToTr
    }
}

/// Anlık hover çeviriyi tetikleyen basılı tutma (220 ms) tuş kombinasyonu.
enum TranslateTriggerModifier: String, CaseIterable, Identifiable {
    case optionCommand = "optionCommand"
    case optionShift = "optionShift"
    case controlShift = "controlShift"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .optionCommand: return "⌥ + ⌘"
        case .optionShift: return "⌥ + ⇧"
        case .controlShift: return "⌃ + ⇧"
        }
    }

    func matches(_ rawFlags: NSEvent.ModifierFlags) -> Bool {
        let relevant = rawFlags.intersection([.command, .shift, .option, .control])
        switch self {
        case .optionCommand:
            return relevant == [.option, .command]
        case .optionShift:
            return relevant == [.option, .shift]
        case .controlShift:
            return relevant == [.control, .shift]
        }
    }
}

/// CEpim'in kullanıcı tercihlerini (ana açılış kısayolu, 4 köşe Dock barı ayarı) UserDefaults ile kalıcı yönetir.
final class AppSettings: ObservableObject {
    static let shared = AppSettings()

    private static let hotCornerPosKey = "cepim.hotCorner.position"
    private static let legacyHotCornerKey = "cepim.hotCorner.bottomLeft.enabled"
    private static let mainKeyCodeKey = "cepim.hotkey.main.keyCode"
    private static let mainModifiersKey = "cepim.hotkey.main.modifiers"
    private static let launcherKeyCodeKey = "cepim.hotkey.launcher.keyCode"
    private static let launcherModifiersKey = "cepim.hotkey.launcher.modifiers"
    private static let defaultsVersionKey = "cepim.hotkey.defaultsVersion"
    private static let currentDefaultsVersion = 2
    private static let translateEnabledKey = "cepim.translate.enabled"
    private static let translateOcrEnabledKey = "cepim.translate.ocrEnabled"
    private static let translateTriggerKey = "cepim.translate.trigger"
    private static let translateDirectionKey = "cepim.translate.direction"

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

    @Published var launcherHotKeyCode: Int {
        didSet {
            UserDefaults.standard.set(launcherHotKeyCode, forKey: Self.launcherKeyCodeKey)
            onLauncherHotKeyChanged?()
        }
    }

    @Published var launcherHotKeyModifiers: Int {
        didSet {
            UserDefaults.standard.set(launcherHotKeyModifiers, forKey: Self.launcherModifiersKey)
            onLauncherHotKeyChanged?()
        }
    }

    @Published var hoverTranslateEnabled: Bool {
        didSet {
            UserDefaults.standard.set(hoverTranslateEnabled, forKey: Self.translateEnabledKey)
            onSettingsChanged?()
        }
    }

    @Published var translateOcrEnabled: Bool {
        didSet {
            UserDefaults.standard.set(translateOcrEnabled, forKey: Self.translateOcrEnabledKey)
            onSettingsChanged?()
        }
    }

    @Published var translateTrigger: TranslateTriggerModifier {
        didSet {
            UserDefaults.standard.set(translateTrigger.rawValue, forKey: Self.translateTriggerKey)
            onSettingsChanged?()
        }
    }

    @Published var translateDirection: TranslateDirection {
        didSet {
            UserDefaults.standard.set(translateDirection.rawValue, forKey: Self.translateDirectionKey)
        }
    }

    var onSettingsChanged: (() -> Void)?
    var onMainHotKeyChanged: (() -> Void)?
    var onLauncherHotKeyChanged: (() -> Void)?

    var mainHotKeyDisplay: String {
        HotKeyManager.displayString(keyCode: mainHotKeyCode, carbonModifiers: mainHotKeyModifiers)
    }

    var launcherHotKeyDisplay: String {
        HotKeyManager.displayString(keyCode: launcherHotKeyCode, carbonModifiers: launcherHotKeyModifiers)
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

        // Varsayılan kısayol sürüm geçişi (eski varsayılan ⌃I / ⌘O -> yeni varsayılan ⌘P / ⌘Space)
        let savedVersion = UserDefaults.standard.integer(forKey: Self.defaultsVersionKey)
        if savedVersion < Self.currentDefaultsVersion {
            self.mainHotKeyCode = kVK_ANSI_P
            self.mainHotKeyModifiers = cmdKey
            self.launcherHotKeyCode = kVK_Space
            self.launcherHotKeyModifiers = cmdKey
            UserDefaults.standard.set(kVK_ANSI_P, forKey: Self.mainKeyCodeKey)
            UserDefaults.standard.set(cmdKey, forKey: Self.mainModifiersKey)
            UserDefaults.standard.set(kVK_Space, forKey: Self.launcherKeyCodeKey)
            UserDefaults.standard.set(cmdKey, forKey: Self.launcherModifiersKey)
            UserDefaults.standard.set(Self.currentDefaultsVersion, forKey: Self.defaultsVersionKey)
        } else {
            // Ana açılış kısayolu (varsayılan: Cmd + P)
            if UserDefaults.standard.object(forKey: Self.mainKeyCodeKey) != nil,
               UserDefaults.standard.object(forKey: Self.mainModifiersKey) != nil {
                self.mainHotKeyCode = UserDefaults.standard.integer(forKey: Self.mainKeyCodeKey)
                self.mainHotKeyModifiers = UserDefaults.standard.integer(forKey: Self.mainModifiersKey)
            } else {
                self.mainHotKeyCode = kVK_ANSI_P
                self.mainHotKeyModifiers = cmdKey
            }

            // Uygulama başlatıcı kısayolu (varsayılan: Cmd + Space)
            if UserDefaults.standard.object(forKey: Self.launcherKeyCodeKey) != nil,
               UserDefaults.standard.object(forKey: Self.launcherModifiersKey) != nil {
                self.launcherHotKeyCode = UserDefaults.standard.integer(forKey: Self.launcherKeyCodeKey)
                self.launcherHotKeyModifiers = UserDefaults.standard.integer(forKey: Self.launcherModifiersKey)
            } else {
                self.launcherHotKeyCode = kVK_Space
                self.launcherHotKeyModifiers = cmdKey
            }
        }

        // Anlık çeviri ayarları
        if UserDefaults.standard.object(forKey: Self.translateEnabledKey) != nil {
            self.hoverTranslateEnabled = UserDefaults.standard.bool(forKey: Self.translateEnabledKey)
        } else {
            self.hoverTranslateEnabled = true
        }
        if UserDefaults.standard.object(forKey: Self.translateOcrEnabledKey) != nil {
            self.translateOcrEnabled = UserDefaults.standard.bool(forKey: Self.translateOcrEnabledKey)
        } else {
            self.translateOcrEnabled = true
        }
        if let rawTrigger = UserDefaults.standard.string(forKey: Self.translateTriggerKey),
           let parsedTrigger = TranslateTriggerModifier(rawValue: rawTrigger) {
            self.translateTrigger = parsedTrigger
        } else {
            self.translateTrigger = .optionCommand
            UserDefaults.standard.set(TranslateTriggerModifier.optionCommand.rawValue, forKey: Self.translateTriggerKey)
        }
        if let rawDir = UserDefaults.standard.string(forKey: Self.translateDirectionKey),
           let parsedDir = TranslateDirection(rawValue: rawDir) {
            self.translateDirection = parsedDir
        } else {
            self.translateDirection = .enToTr
        }
    }

    func toggleTranslateDirection() {
        translateDirection = translateDirection.swapped
    }

    func updateMainHotKey(keyCode: Int, modifiers: Int) {
        mainHotKeyCode = keyCode
        mainHotKeyModifiers = modifiers
    }

    func resetMainHotKeyToDefault() {
        mainHotKeyCode = kVK_ANSI_P
        mainHotKeyModifiers = cmdKey
    }

    func updateLauncherHotKey(keyCode: Int, modifiers: Int) {
        launcherHotKeyCode = keyCode
        launcherHotKeyModifiers = modifiers
    }

    func resetLauncherHotKeyToDefault() {
        launcherHotKeyCode = kVK_Space
        launcherHotKeyModifiers = cmdKey
    }
}
