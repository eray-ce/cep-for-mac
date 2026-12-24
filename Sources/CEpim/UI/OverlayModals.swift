import AppKit
import Carbon.HIToolbox
import SwiftUI

/// Global kısayol yakalayıcı kontrol (ör. tıkla -> ⌥⇧1 bas -> kaydet).
struct ShortcutRecorderBox: View {
    @Binding var shortcutLabel: String?
    @Binding var shortcutKeyCode: Int?
    @Binding var shortcutModifiers: Int?
    var placeholder: String = "Global kısayol ata (isteğe bağlı)"
    var allowMainHotKey: Bool = false
    var allowClear: Bool = true
    var onRecorded: ((Int, Int, String) -> Void)? = nil

    @State private var isRecording = false
    @State private var localMonitor: Any?

    var body: some View {
        HStack(spacing: 8) {
            Button {
                toggleRecording()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: isRecording ? "record.circle.fill" : "keyboard")
                        .font(.system(size: 11.5))
                        .foregroundStyle(isRecording ? Color.red : CETheme.accentBlue)

                    if isRecording {
                        Text("Kısayol tuşlarına bas (ör. ⌘P, ⌘Space)...")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(CETheme.textPrimary)
                    } else if let label = shortcutLabel, !label.isEmpty {
                        Text(label)
                            .font(.system(size: 12, weight: .semibold, design: .monospaced))
                            .foregroundStyle(CETheme.accentBlue)
                    } else {
                        Text(placeholder)
                            .font(.system(size: 11.5))
                            .foregroundStyle(CETheme.textMuted)
                    }
                    Spacer()
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(isRecording ? CETheme.accentBlueSoft : Color.white.opacity(0.06))
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(isRecording ? CETheme.accentBlue : CETheme.hairline, lineWidth: 1)
                )
            }
            .buttonStyle(.plain)

            if allowClear && shortcutLabel != nil {
                Button {
                    stopRecording()
                    shortcutLabel = nil
                    shortcutKeyCode = nil
                    shortcutModifiers = nil
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(CETheme.textMuted)
                }
                .buttonStyle(.plain)
                .help("Kısayolu kaldır")
            }
        }
        .onDisappear {
            stopRecording()
        }
    }

    private func toggleRecording() {
        if isRecording {
            stopRecording()
        } else {
            startRecording()
        }
    }

    private func startRecording() {
        stopRecording()
        isRecording = true
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            let code = Int(event.keyCode)
            if code == kVK_Escape {
                stopRecording()
                return nil
            }
            let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            let carbonMods = HotKeyManager.carbonModifiers(from: flags)
            // Güvenlik: Global kısayol için en az bir yardımcı tuş (⌃, ⌥ veya ⌘) zorunlu olsun
            guard (carbonMods & (controlKey | optionKey | cmdKey)) != 0 else {
                return nil
            }
            // Pin kısayolu ana açılış ve başlatıcı kısayollarıyla çakışmasın
            if !allowMainHotKey {
                let matchesMain = (code == AppSettings.shared.mainHotKeyCode && carbonMods == AppSettings.shared.mainHotKeyModifiers)
                let matchesLauncher = (code == AppSettings.shared.launcherHotKeyCode && carbonMods == AppSettings.shared.launcherHotKeyModifiers)
                if matchesMain || matchesLauncher {
                    return nil
                }
            }

            let label = HotKeyManager.displayString(keyCode: code, carbonModifiers: carbonMods)
            shortcutKeyCode = code
            shortcutModifiers = carbonMods
            shortcutLabel = label
            onRecorded?(code, carbonMods, label)
            stopRecording()
            return nil
        }
    }

    private func stopRecording() {
        isRecording = false
        if let mon = localMonitor {
            NSEvent.removeMonitor(mon)
            localMonitor = nil
        }
    }
}

/// Pin başlık + global kısayol düzenleme kartı.
struct EditPinOverlayView: View {
    let item: ClipboardItem
    let onSave: (String?, String?, String?, Int?, Int?) -> Void
    let onCancel: () -> Void

    @State private var customTitle: String
    @State private var targetContent: String
    @State private var shortcutLabel: String?
    @State private var shortcutKeyCode: Int?
    @State private var shortcutModifiers: Int?

    init(
        item: ClipboardItem,
        onSave: @escaping (String?, String?, String?, Int?, Int?) -> Void,
        onCancel: @escaping () -> Void
    ) {
        self.item = item
        self.onSave = onSave
        self.onCancel = onCancel
        _customTitle = State(initialValue: item.customTitle ?? "")
        _targetContent = State(initialValue: item.textContent ?? "")
        _shortcutLabel = State(initialValue: item.shortcutKey)
        _shortcutKeyCode = State(initialValue: item.shortcutKeyCode)
        _shortcutModifiers = State(initialValue: item.shortcutModifiers)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: item.kind == .quicklink ? "link.badge.plus" : "pin.fill")
                    .foregroundStyle(CETheme.accentBlue)
                Text(item.kind == .quicklink ? "Quicklink Düzenle" : "Pin & Kısayol Düzenle")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(CETheme.textPrimary)
                Spacer()
                Button(action: onCancel) {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(CETheme.textMuted)
                }
                .buttonStyle(.plain)
            }

            VStack(alignment: .leading, spacing: 5) {
                Text("Özel Başlık (Pin listesinde görünen kısa ad)")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(CETheme.textSecondary)
                TextField("Örn: IBAN, E-posta Şablonu, Adres", text: $customTitle)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12.5))
                    .foregroundStyle(CETheme.textPrimary)
                    .padding(8)
                    .background(Color.white.opacity(0.06))
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(CETheme.hairline, lineWidth: 1))
            }

            if item.kind == .quicklink {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Hedef URL veya Klasör Yolu")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(CETheme.textSecondary)
                    TextField("https://github.com veya ~/Documents", text: $targetContent)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(CETheme.textPrimary)
                        .padding(8)
                        .background(Color.white.opacity(0.06))
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(CETheme.hairline, lineWidth: 1))
                }
            }

            VStack(alignment: .leading, spacing: 5) {
                Text("Global Kısayol (CEpim kapalıyken bile direkt \(item.kind == .quicklink ? "açar" : "yapıştırır"))")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(CETheme.textSecondary)
                ShortcutRecorderBox(
                    shortcutLabel: $shortcutLabel,
                    shortcutKeyCode: $shortcutKeyCode,
                    shortcutModifiers: $shortcutModifiers
                )
            }

            HStack {
                Spacer()
                Button("Vazgeç", action: onCancel)
                    .buttonStyle(.plain)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(CETheme.textSecondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)

                Button {
                    let updatedText: String? = (item.kind == .quicklink) ? targetContent.trimmingCharacters(in: .whitespacesAndNewlines) : nil
                    onSave(customTitle, updatedText, shortcutLabel, shortcutModifiers, shortcutKeyCode)
                } label: {
                    Text("Kaydet")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                        .background(CETheme.accentBlue)
                        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .frame(width: 420)
        .background(Color(red: 0.07, green: 0.11, blue: 0.20).opacity(0.97))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(CETheme.accentBlueBorder, lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.45), radius: 22, y: 10)
    }
}

/// Yeni Quicklink (URL veya Klasör) ekleme kartı.
struct AddQuicklinkOverlayView: View {
    let onAdd: (String, String, String?, Int?, Int?) -> Void
    let onCancel: () -> Void

    @State private var title: String = ""
    @State private var target: String = ""
    @State private var shortcutLabel: String?
    @State private var shortcutKeyCode: Int?
    @State private var shortcutModifiers: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "link.badge.plus")
                    .foregroundStyle(CETheme.accentBlue)
                Text("Yeni Quicklink Ekle")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(CETheme.textPrimary)
                Spacer()
                Button(action: onCancel) {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(CETheme.textMuted)
                }
                .buttonStyle(.plain)
            }

            VStack(alignment: .leading, spacing: 5) {
                Text("Başlık")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(CETheme.textSecondary)
                TextField("Örn: GitHub, Belgeler, Takvim", text: $title)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12.5))
                    .foregroundStyle(CETheme.textPrimary)
                    .padding(8)
                    .background(Color.white.opacity(0.06))
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(CETheme.hairline, lineWidth: 1))
            }

            VStack(alignment: .leading, spacing: 5) {
                Text("URL veya Yerel Klasör Yolu")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(CETheme.textSecondary)
                TextField("https://github.com veya ~/Documents", text: $target)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(CETheme.textPrimary)
                    .padding(8)
                    .background(Color.white.opacity(0.06))
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(CETheme.hairline, lineWidth: 1))
            }

            VStack(alignment: .leading, spacing: 5) {
                Text("Global Kısayol (isteğe bağlı — basınca direkt açar)")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(CETheme.textSecondary)
                ShortcutRecorderBox(
                    shortcutLabel: $shortcutLabel,
                    shortcutKeyCode: $shortcutKeyCode,
                    shortcutModifiers: $shortcutModifiers
                )
            }

            HStack {
                Spacer()
                Button("Vazgeç", action: onCancel)
                    .buttonStyle(.plain)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(CETheme.textSecondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)

                Button {
                    let cleanTarget = target.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !cleanTarget.isEmpty else { return }
                    let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
                    onAdd(cleanTitle.isEmpty ? cleanTarget : cleanTitle, cleanTarget, shortcutLabel, shortcutModifiers, shortcutKeyCode)
                } label: {
                    Text("Quicklink Ekle")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                        .background(target.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? CETheme.accentBlue.opacity(0.4) : CETheme.accentBlue)
                        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(target.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(16)
        .frame(width: 420)
        .background(Color(red: 0.07, green: 0.11, blue: 0.20).opacity(0.97))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(CETheme.accentBlueBorder, lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.45), radius: 22, y: 10)
    }
}

/// Snippets (;kısaltma -> otomatik uzun metin) yönetim ekranı.
struct SnippetsOverlayView: View {
    @ObservedObject var store: ClipboardStore
    let onClose: () -> Void

    @State private var editingID: String?
    @State private var keyword: String = ""
    @State private var title: String = ""
    @State private var content: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "text.badge.star")
                    .foregroundStyle(CETheme.accentBlue)
                Text("Snippets — Otomatik Metin Genişletici")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(CETheme.textPrimary)
                Spacer()
                Text("{tarih} • {saat} destekli")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(CETheme.textMuted)
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(CETheme.textMuted)
                        .padding(4)
                }
                .buttonStyle(.plain)
            }

            Divider().overlay(CETheme.hairline)

            HStack(alignment: .top, spacing: 14) {
                // Sol: Mevcut Snippet Listesi
                VStack(alignment: .leading, spacing: 6) {
                    Text("Kayıtlı Kısaltmalar (\(store.snippets.count))")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(CETheme.textSecondary)

                    if store.snippets.isEmpty {
                        VStack(spacing: 6) {
                            Spacer()
                            Image(systemName: "wand.and.stars")
                                .font(.system(size: 20, weight: .light))
                                .foregroundStyle(CETheme.textMuted)
                            Text("Henüz snippet yok.\nSağdan örneğin `;mail` veya `;iban` ekleyebilirsin.")
                                .font(.system(size: 11))
                                .foregroundStyle(CETheme.textMuted)
                                .multilineTextAlignment(.center)
                            Spacer()
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        ScrollView(.vertical, showsIndicators: false) {
                            VStack(spacing: 6) {
                                ForEach(store.snippets) { snp in
                                    HStack(spacing: 8) {
                                        Button {
                                            store.toggleSnippet(snp)
                                        } label: {
                                            Image(systemName: snp.isEnabled ? "checkmark.circle.fill" : "circle")
                                                .font(.system(size: 13))
                                                .foregroundStyle(snp.isEnabled ? CETheme.accentBlue : CETheme.textMuted)
                                        }
                                        .buttonStyle(.plain)

                                        VStack(alignment: .leading, spacing: 2) {
                                            HStack(spacing: 6) {
                                                Text(snp.keyword)
                                                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                                    .foregroundStyle(CETheme.accentBlue)
                                                    .padding(.horizontal, 5)
                                                    .padding(.vertical, 1.5)
                                                    .background(CETheme.accentBlueSoft)
                                                    .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                                                Text(snp.title)
                                                    .font(.system(size: 11.5, weight: .medium))
                                                    .foregroundStyle(CETheme.textPrimary)
                                                    .lineLimit(1)
                                            }
                                            Text(snp.content.replacingOccurrences(of: "\n", with: " "))
                                                .font(.system(size: 10.5))
                                                .foregroundStyle(CETheme.textMuted)
                                                .lineLimit(1)
                                        }

                                        Spacer(minLength: 4)

                                        Button {
                                            editingID = snp.id
                                            keyword = snp.keyword
                                            title = snp.title
                                            content = snp.content
                                        } label: {
                                            Image(systemName: "pencil")
                                                .font(.system(size: 11))
                                                .foregroundStyle(CETheme.textSecondary)
                                        }
                                        .buttonStyle(.plain)

                                        Button {
                                            store.deleteSnippet(snp)
                                            if editingID == snp.id { clearForm() }
                                        } label: {
                                            Image(systemName: "trash")
                                                .font(.system(size: 11))
                                                .foregroundStyle(CETheme.textMuted)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                    .padding(8)
                                    .background(Color.white.opacity(0.05))
                                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                }
                            }
                        }
                    }
                }
                .frame(width: 280, height: 270)

                Divider().overlay(CETheme.hairline)

                // Sağ: Yeni / Düzenle Formu
                VStack(alignment: .leading, spacing: 8) {
                    Text(editingID == nil ? "Yeni Snippet Ekle" : "Snippet Düzenle")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(CETheme.textSecondary)

                    HStack(spacing: 8) {
                        TextField("Kısaltma (;iban)", text: $keyword)
                            .textFieldStyle(.plain)
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundStyle(CETheme.textPrimary)
                            .padding(7)
                            .frame(width: 115)
                            .background(Color.white.opacity(0.06))
                            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(CETheme.hairline, lineWidth: 1))

                        TextField("Başlık (Örn: E-posta)", text: $title)
                            .textFieldStyle(.plain)
                            .font(.system(size: 12))
                            .foregroundStyle(CETheme.textPrimary)
                            .padding(7)
                            .background(Color.white.opacity(0.06))
                            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(CETheme.hairline, lineWidth: 1))
                    }

                    TextEditor(text: $content)
                        .font(.system(size: 12))
                        .foregroundStyle(CETheme.textPrimary)
                        .scrollContentBackground(.hidden)
                        .padding(6)
                        .frame(height: 155)
                        .background(Color.white.opacity(0.06))
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(CETheme.hairline, lineWidth: 1))

                    HStack {
                        if editingID != nil {
                            Button("Yeni") { clearForm() }
                                .buttonStyle(.plain)
                                .font(.system(size: 11.5))
                                .foregroundStyle(CETheme.textSecondary)
                        }
                        Spacer()
                        Button {
                            store.saveSnippet(
                                id: editingID,
                                keyword: keyword,
                                title: title,
                                content: content
                            )
                            clearForm()
                        } label: {
                            Text(editingID == nil ? "Snippet Ekle" : "Güncelle")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 6)
                                .background((keyword.trimmingCharacters(in: .whitespaces).isEmpty || content.isEmpty) ? CETheme.accentBlue.opacity(0.4) : CETheme.accentBlue)
                                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .disabled(keyword.trimmingCharacters(in: .whitespaces).isEmpty || content.isEmpty)
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(16)
        .frame(width: 650)
        .background(Color(red: 0.07, green: 0.11, blue: 0.20).opacity(0.98))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(CETheme.accentBlueBorder, lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.48), radius: 24, y: 10)
    }

    private func clearForm() {
        editingID = nil
        keyword = ""
        title = ""
        content = ""
    }
}

/// CEpim Ayarlar modalı: Ana açılış kısayolu değiştirme, 4 köşe Hızlı Dock Barı seçimi, Snippets & Otomatik Başlatma.
struct SettingsOverlayView: View {
    @ObservedObject var settings: AppSettings
    let onClose: () -> Void

    @State private var shortcutLabel: String?
    @State private var shortcutKeyCode: Int?
    @State private var shortcutModifiers: Int?
    @State private var launcherShortcutLabel: String?
    @State private var launcherShortcutKeyCode: Int?
    @State private var launcherShortcutModifiers: Int?
    @State private var snippetsEnabled: Bool = SnippetExpander.shared.isEnabled
    @State private var launchAtLogin: Bool = LaunchAtLoginManager.shared.isEnabled

    init(settings: AppSettings, onClose: @escaping () -> Void) {
        self.settings = settings
        self.onClose = onClose
        _shortcutLabel = State(initialValue: settings.mainHotKeyDisplay)
        _shortcutKeyCode = State(initialValue: settings.mainHotKeyCode)
        _shortcutModifiers = State(initialValue: settings.mainHotKeyModifiers)
        _launcherShortcutLabel = State(initialValue: settings.launcherHotKeyDisplay)
        _launcherShortcutKeyCode = State(initialValue: settings.launcherHotKeyCode)
        _launcherShortcutModifiers = State(initialValue: settings.launcherHotKeyModifiers)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Image(systemName: "gearshape.fill")
                    .foregroundStyle(CETheme.accentBlue)
                Text("CEp Ayarları")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(CETheme.textPrimary)
                Spacer()
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(CETheme.textMuted)
                        .padding(4)
                }
                .buttonStyle(.plain)
            }

            Divider().overlay(CETheme.hairline)

            // 1. Ana Açılış Kısayolu
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Ana Pencere Kısayolu")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(CETheme.textSecondary)
                    Spacer()
                    Button("Varsayılan (⌘P)") {
                        settings.resetMainHotKeyToDefault()
                        shortcutLabel = settings.mainHotKeyDisplay
                        shortcutKeyCode = settings.mainHotKeyCode
                        shortcutModifiers = settings.mainHotKeyModifiers
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(CETheme.accentBlue)
                }

                ShortcutRecorderBox(
                    shortcutLabel: $shortcutLabel,
                    shortcutKeyCode: $shortcutKeyCode,
                    shortcutModifiers: $shortcutModifiers,
                    placeholder: "Yeni ana kısayol kaydet...",
                    allowMainHotKey: true,
                    allowClear: false,
                    onRecorded: { code, mods, _ in
                        settings.updateMainHotKey(keyCode: code, modifiers: mods)
                    }
                )
            }

            // 1b. Uygulama Başlatıcı Kısayolu
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Uygulama Başlatıcı Kısayolu")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(CETheme.textSecondary)
                    Spacer()
                    Button("Varsayılan (⌘Space)") {
                        settings.resetLauncherHotKeyToDefault()
                        launcherShortcutLabel = settings.launcherHotKeyDisplay
                        launcherShortcutKeyCode = settings.launcherHotKeyCode
                        launcherShortcutModifiers = settings.launcherHotKeyModifiers
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(CETheme.accentBlue)
                }

                ShortcutRecorderBox(
                    shortcutLabel: $launcherShortcutLabel,
                    shortcutKeyCode: $launcherShortcutKeyCode,
                    shortcutModifiers: $launcherShortcutModifiers,
                    placeholder: "Yeni başlatıcı kısayolu kaydet...",
                    allowMainHotKey: true,
                    allowClear: false,
                    onRecorded: { code, mods, _ in
                        settings.updateLauncherHotKey(keyCode: code, modifiers: mods)
                    }
                )
            }

            // 2. Hızlı Dock Barı Köşe Seçici (4 Köşe + Kapalı)
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Hızlı Dock Barı Tetikleme Köşesi")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(CETheme.textSecondary)
                    Spacer()
                    Text(settings.hotCornerPosition.title)
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(CETheme.accentBlue)
                }

                // Mini Mac Ekranı Görsel Köşe Seçicisi
                VStack(spacing: 10) {
                    HStack {
                        cornerButton(.topLeft, icon: "arrow.up.left")
                        Spacer()
                        cornerButton(.topRight, icon: "arrow.up.right")
                    }

                    VStack(spacing: 3) {
                        Text("Mac Ekranı")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(CETheme.textMuted)
                        Text("Alt köşeler alttan, üst köşeler üstten bar açar")
                            .font(.system(size: 9.5))
                            .foregroundStyle(CETheme.textMuted.opacity(0.8))
                    }

                    HStack {
                        cornerButton(.bottomLeft, icon: "arrow.down.left")
                        Spacer()
                        cornerButton(.bottomRight, icon: "arrow.down.right")
                    }
                }
                .padding(12)
                .background(Color.white.opacity(0.04))
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(CETheme.hairline, lineWidth: 1))

                Button {
                    settings.hotCornerPosition = .disabled
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: settings.hotCornerPosition == .disabled ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 12))
                            .foregroundStyle(settings.hotCornerPosition == .disabled ? CETheme.accentBlue : CETheme.textMuted)
                        Text("Köşe tetikleyiciyi kapat (yalnızca kısayolla aç)")
                            .font(.system(size: 11))
                            .foregroundStyle(CETheme.textSecondary)
                    }
                }
                .buttonStyle(.plain)
            }

            // 3. Anlık Hover Çeviri (⌥ + ⌘ 220ms basılı tut)
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Toggle(isOn: $settings.hoverTranslateEnabled) {
                        Text("Anlık Çeviri (\(settings.translateTrigger.label) basılı tut)")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(CETheme.textSecondary)
                    }
                    .toggleStyle(.switch)
                    .controlSize(.small)

                    Spacer()

                    HStack(spacing: 4) {
                        ForEach(TranslateDirection.allCases) { dir in
                            let active = settings.translateDirection == dir
                            Button {
                                settings.translateDirection = dir
                            } label: {
                                Text(dir.label)
                                    .font(.system(size: 10, weight: active ? .semibold : .regular, design: .monospaced))
                                    .foregroundStyle(active ? CETheme.accentBlue : CETheme.textSecondary)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 3.5)
                                    .background(active ? CETheme.accentBlueSoft : Color.white.opacity(0.05))
                                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                                            .strokeBorder(active ? CETheme.accentBlueBorder : CETheme.hairline, lineWidth: 1)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                HStack(spacing: 6) {
                    Text("Tetikleyici:")
                        .font(.system(size: 10.5))
                        .foregroundStyle(CETheme.textMuted)
                    ForEach(TranslateTriggerModifier.allCases) { trig in
                        let active = settings.translateTrigger == trig
                        Button {
                            settings.translateTrigger = trig
                        } label: {
                            Text(trig.label)
                                .font(.system(size: 10, weight: active ? .semibold : .regular, design: .monospaced))
                                .foregroundStyle(active ? CETheme.accentBlue : CETheme.textSecondary)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(active ? CETheme.accentBlueSoft : Color.white.opacity(0.05))
                                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .strokeBorder(active ? CETheme.accentBlueBorder : CETheme.hairline, lineWidth: 1)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                    Spacer()
                }

                HStack(spacing: 10) {
                    Toggle(isOn: $settings.translateOcrEnabled) {
                        Text("Vision OCR yedeği (tarayıcı / görsel / PDF)")
                            .font(.system(size: 11))
                            .foregroundStyle(CETheme.textSecondary)
                    }
                    .toggleStyle(.switch)
                    .controlSize(.small)

                    Spacer()

                    if ScreenTextReader.hasScreenRecordingPermission {
                        Text("Ekran Kaydı ✓")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(Color.green.opacity(0.9))
                    } else {
                        Button("Ekran Kaydı İzni Ver") {
                            ScreenTextReader.requestScreenRecordingPermission()
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(CETheme.accentBlue)
                    }
                }
            }

            Divider().overlay(CETheme.hairline)

            // 4. Genel Anahtarlar
            HStack(spacing: 16) {
                Toggle(isOn: $snippetsEnabled) {
                    Text("Snippets (;kısaltma)")
                        .font(.system(size: 11.5))
                        .foregroundStyle(CETheme.textPrimary)
                }
                .toggleStyle(.switch)
                .controlSize(.small)
                .onChange(of: snippetsEnabled) { _, val in
                    SnippetExpander.shared.isEnabled = val
                }

                Spacer()

                Toggle(isOn: $launchAtLogin) {
                    Text("Mac Açılışında Başlat")
                        .font(.system(size: 11.5))
                        .foregroundStyle(CETheme.textPrimary)
                }
                .toggleStyle(.switch)
                .controlSize(.small)
                .onChange(of: launchAtLogin) { _, val in
                    LaunchAtLoginManager.shared.setEnabled(val)
                }
            }

            HStack {
                Spacer()
                Button {
                    onClose()
                } label: {
                    Text("Tamam")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 6)
                        .background(CETheme.accentBlue)
                        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .frame(width: 450)
        .background(Color(red: 0.07, green: 0.11, blue: 0.20).opacity(0.98))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(CETheme.accentBlueBorder, lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.48), radius: 24, y: 10)
    }

    private func cornerButton(_ pos: HotCornerPosition, icon: String) -> some View {
        let active = settings.hotCornerPosition == pos
        return Button {
            settings.hotCornerPosition = pos
        } label: {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 10, weight: .semibold))
                Text(pos.shortLabel)
                    .font(.system(size: 11, weight: active ? .semibold : .regular))
            }
            .foregroundStyle(active ? CETheme.accentBlue : CETheme.textSecondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(active ? CETheme.accentBlueSoft : Color.white.opacity(0.05))
            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .strokeBorder(active ? CETheme.accentBlueBorder : CETheme.hairline, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}
