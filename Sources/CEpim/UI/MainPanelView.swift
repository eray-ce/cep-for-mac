import AppKit
import SwiftUI

/// CEpim ana 3 sütunlu pencere — Aşama 4:
/// - Pinlere özel başlık & global kısayol atama (panel kapalıyken bile direkt yapıştır/aç)
/// - Quicklinks (URL / yerel klasör direkt açma)
/// - Snippets (;kısaltma -> otomatik metin genişletme)
/// - Sürükleme başlayınca panelin otomatik click-through gizlenmesi
struct MainPanelView: View {
    @ObservedObject var store: ClipboardStore
    @ObservedObject var accessibility: AccessibilityManager
    @ObservedObject var settings: AppSettings = .shared
    let onPaste: (ClipboardItem) -> Void
    let onDragStart: () -> Void
    let onClose: () -> Void

    var body: some View {
        ZStack {
            FrostedGlassBackground(material: .hudWindow, blendingMode: .behindWindow)

            LinearGradient(
                colors: [CETheme.frostTintTop, CETheme.frostTintBottom],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            RadialGradient(
                colors: [CETheme.accentBlue.opacity(0.14), Color.clear],
                center: .topLeading,
                startRadius: 20,
                endRadius: 460
            )

            VStack(spacing: 0) {
                topBar
                Divider().overlay(CETheme.hairline)

                HStack(spacing: 10) {
                    pinsColumn
                        .frame(width: 322)

                    recentColumn
                        .frame(width: 316)

                    previewColumn
                        .frame(maxWidth: .infinity)
                }
                .padding(12)
            }

            // Aktif Modal (Pin Düzenle / Quicklink Ekle / Snippets)
            if let modal = store.activeModal {
                Color.black.opacity(0.45)
                    .ignoresSafeArea()
                    .onTapGesture {
                        store.activeModal = nil
                    }

                Group {
                    switch modal {
                    case .editPin(let item):
                        EditPinOverlayView(
                            item: item,
                            onSave: { customTitle, updatedText, label, mods, code in
                                store.updatePinMetadata(
                                    id: item.id,
                                    customTitle: customTitle,
                                    textContent: updatedText,
                                    shortcutKey: label,
                                    shortcutModifiers: mods,
                                    shortcutKeyCode: code
                                )
                                store.activeModal = nil
                            },
                            onCancel: {
                                store.activeModal = nil
                            }
                        )

                    case .addQuicklink:
                        AddQuicklinkOverlayView(
                            onAdd: { title, target, label, mods, code in
                                store.createQuicklink(
                                    title: title,
                                    target: target,
                                    shortcutKey: label,
                                    shortcutModifiers: mods,
                                    shortcutKeyCode: code
                                )
                                store.activeModal = nil
                            },
                            onCancel: {
                                store.activeModal = nil
                            }
                        )

                    case .manageSnippets:
                        SnippetsOverlayView(store: store) {
                            store.activeModal = nil
                        }

                    case .settings:
                        SettingsOverlayView(settings: settings) {
                            store.activeModal = nil
                        }
                    }
                }
                .transition(.opacity.combined(with: .scale(scale: 0.96)))
            }

            // Hafif alt bildirim (toast)
            if let toast = store.toastMessage {
                VStack {
                    Spacer()
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(CETheme.accentBlue)
                        Text(toast)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(CETheme.textPrimary)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Color(red: 0.08, green: 0.13, blue: 0.24).opacity(0.95))
                    .clipShape(Capsule())
                    .overlay(Capsule().strokeBorder(CETheme.accentBlueBorder, lineWidth: 1))
                    .shadow(color: .black.opacity(0.35), radius: 10, y: 4)
                    .padding(.bottom, 18)
                }
                .transition(.opacity.combined(with: .move(edge: .bottom)))
                .allowsHitTesting(false)
            }
        }
        .animation(.easeOut(duration: 0.15), value: store.toastMessage)
        .animation(.easeOut(duration: 0.14), value: store.activeModal)
        .frame(width: CETheme.windowWidth, height: CETheme.windowHeight)
        .clipShape(RoundedRectangle(cornerRadius: CETheme.cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: CETheme.cornerRadius, style: .continuous)
                .strokeBorder(CETheme.outerBorder, lineWidth: 1)
        )
        .preferredColorScheme(.dark)
    }

    // MARK: - Üst Çubuk
    private var topBar: some View {
        HStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(CETheme.accentBlue)

                TextField("CEpim içinde ara... (Tab: sütun, ↵: yapıştır)", text: $store.searchText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13.5, weight: .regular))
                    .foregroundStyle(CETheme.textPrimary)

                if !store.searchText.isEmpty {
                    Button {
                        store.searchText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(CETheme.textMuted)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color.white.opacity(0.06))
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(CETheme.hairline, lineWidth: 1)
            )

            // Snippets yönetim butonu
            Button {
                store.activeModal = .manageSnippets
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "text.badge.star")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(CETheme.accentBlue)
                    Text("Snippets")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(CETheme.textSecondary)
                    if !store.snippets.isEmpty {
                        Text("\(store.snippets.count)")
                            .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                            .foregroundStyle(CETheme.accentBlue)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color.white.opacity(0.05))
                .clipShape(Capsule())
                .overlay(Capsule().strokeBorder(CETheme.hairline, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .help("Kısaltma ile otomatik metin genişletme (ör. ;iban)")

            // 300 öğe sayacı
            Text("\(store.unpinnedCount)/\(DatabaseManager.maxUnpinnedItems)")
                .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                .foregroundStyle(CETheme.textMuted)
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(Color.white.opacity(0.04))
                .clipShape(Capsule())
                .overlay(Capsule().strokeBorder(CETheme.hairline, lineWidth: 1))
                .help("Pinlenmemiş pano geçmişi limiti (300 öğe)")

            // Erişilebilirlik izni durumu
            Button {
                accessibility.requestPermission()
            } label: {
                HStack(spacing: 6) {
                    Circle()
                        .fill(accessibility.isTrusted ? Color.green.opacity(0.85) : Color.orange.opacity(0.9))
                        .frame(width: 7, height: 7)
                    Text(accessibility.isTrusted ? "Yapıştırma Aktif" : "İzin Gerekli")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(CETheme.textSecondary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color.white.opacity(0.05))
                .clipShape(Capsule())
                .overlay(Capsule().strokeBorder(CETheme.hairline, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .help(accessibility.isTrusted ? "Otomatik yapıştırma ve Snippet motoru aktif" : "Erişilebilirlik izni ver")

            // Ayarlar butonu (kısayol & 4 köşe ayarı)
            Button {
                store.activeModal = .settings
            } label: {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(CETheme.textSecondary)
                    .padding(7)
                    .background(Color.white.opacity(0.05))
                    .clipShape(Circle())
                    .overlay(Circle().strokeBorder(CETheme.hairline, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .help("Ayarlar (Kısayol ve 4 Köşe Dock Barı)")

            // Marka & Kısayol Rozeti
            HStack(spacing: 6) {
                Text("CEp")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(CETheme.textPrimary)

                Text(settings.mainHotKeyDisplay)
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(CETheme.accentBlue)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(CETheme.accentBlueSoft)
                    .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
    }

    // MARK: - 1. Sütun: Pinler & Quicklinks
    private var pinsColumn: some View {
        let pins = store.pinnedItems
        let isFocusedColumn = store.activeColumn == .pins
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "pin.fill")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(isFocusedColumn ? CETheme.accentBlue : CETheme.accentBlue.opacity(0.75))
                Text("Pinler")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(CETheme.textPrimary)
                Spacer()
                Text("\(pins.count)")
                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                    .foregroundStyle(isFocusedColumn ? CETheme.accentBlue : CETheme.textMuted)

                Button {
                    store.activeModal = .addQuicklink
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(CETheme.accentBlue)
                        .padding(4)
                        .background(CETheme.accentBlueSoft)
                        .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                }
                .buttonStyle(.plain)
                .help("Yeni Quicklink (URL / Klasör) ekle")
            }

            if pins.isEmpty {
                emptyColumnHint(
                    icon: "pin",
                    title: "Henüz pin yok",
                    subtitle: "Öğe pinle veya üstteki + ile Quicklink ekle."
                )
            } else {
                let pinColumns = [
                    GridItem(.flexible(), spacing: 6),
                    GridItem(.flexible(), spacing: 6)
                ]
                ScrollViewReader { proxy in
                    ScrollView(.vertical, showsIndicators: false) {
                        LazyVGrid(columns: pinColumns, spacing: 6) {
                            ForEach(Array(pins.enumerated()), id: \.element.id) { index, item in
                                pinRow(item: item, index: index)
                                    .id(item.id)
                            }
                        }
                    }
                    .onChange(of: store.selectedItemID) { _, newID in
                        if let id = newID, pins.contains(where: { $0.id == id }) {
                            withAnimation(.easeOut(duration: 0.12)) {
                                proxy.scrollTo(id, anchor: .center)
                            }
                        }
                    }
                }
            }
        }
        .padding(10)
        .background(CETheme.columnFill)
        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .strokeBorder(isFocusedColumn ? CETheme.accentBlueBorder.opacity(0.65) : CETheme.hairline, lineWidth: 1)
        )
    }

    private func pinRow(item: ClipboardItem, index: Int) -> some View {
        let isSelected = store.selectedItem?.id == item.id
        let badgeText: String? = item.shortcutKey ?? (index < 9 ? "⌘\(index + 1)" : nil)
        let isCustomGlobal = item.hasGlobalShortcut

        return HStack(spacing: 6) {
            if item.kind == .image, let file = item.imageFilename,
               let thumb = DatabaseManager.shared.loadThumbnail(for: file, maxDimension: 60) {
                Color.black.opacity(0.25)
                    .frame(width: 26, height: 26)
                    .overlay {
                        Image(nsImage: thumb)
                            .resizable()
                            .scaledToFill()
                    }
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
            } else {
                Image(systemName: item.kind == .quicklink ? (item.isLocalPath ? "folder.fill" : "safari.fill") : (item.isURL ? "link" : "pin.fill"))
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle((item.kind == .quicklink || isSelected) ? CETheme.accentBlue : CETheme.textMuted)
                    .frame(width: 14)
            }

            Text(item.displayTitle)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(CETheme.textPrimary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)

            if let badge = badgeText {
                Text(badge)
                    .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle((isCustomGlobal || isSelected) ? CETheme.accentBlue : CETheme.textMuted)
                    .padding(.horizontal, 4.5)
                    .padding(.vertical, 2)
                    .background((isCustomGlobal || isSelected) ? CETheme.accentBlueSoft : Color.white.opacity(0.05))
                    .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
            }
        }
        .padding(.horizontal, 7)
        .frame(height: 44)
        .frame(maxWidth: .infinity)
        .background(isSelected ? CETheme.accentBlueSoft : CETheme.cardFill)
        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(isSelected ? CETheme.accentBlueBorder : Color.clear, lineWidth: 1)
        )
        .contentShape(Rectangle())
        .onTapGesture(count: 2) {
            onPaste(item)
        }
        .onTapGesture(count: 1) {
            store.selectItem(item)
        }
        .onDrag {
            onDragStart()
            return store.dragItemProvider(for: item)
        }
        .contextMenu {
            itemContextMenu(item)
        }
    }

    // MARK: - 2. Sütun: Son Kopyalananlar
    private var recentColumn: some View {
        let images = store.recentImages
        let texts = store.recentTexts
        let isImagesFocused = store.activeColumn == .images
        let isTextsFocused = store.activeColumn == .texts

        return VStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 8) {
                sectionHeader(icon: "photo.on.rectangle.angled", title: "Görseller", count: "\(images.count)", active: isImagesFocused)

                if images.isEmpty {
                    emptyColumnHint(
                        icon: "camera.viewfinder",
                        title: "Görsel yok",
                        subtitle: "⌘⇧4 veya görsel kopyaladığında kutucuk olarak burada görünür."
                    )
                } else {
                    let gridColumns = [
                        GridItem(.flexible(), spacing: 7),
                        GridItem(.flexible(), spacing: 7),
                        GridItem(.flexible(), spacing: 7)
                    ]

                    ScrollViewReader { proxy in
                        ScrollView(.vertical, showsIndicators: false) {
                            LazyVGrid(columns: gridColumns, spacing: 7) {
                                ForEach(images) { img in
                                    imageTile(img)
                                        .id(img.id)
                                }
                            }
                            .padding(.vertical, 1)
                        }
                        .onChange(of: store.selectedItemID) { _, newID in
                            if let id = newID, images.contains(where: { $0.id == id }) {
                                withAnimation(.easeOut(duration: 0.12)) {
                                    proxy.scrollTo(id, anchor: .center)
                                }
                            }
                        }
                    }
                }
            }
            .padding(10)
            .frame(height: 204)
            .background(CETheme.columnFill)
            .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .strokeBorder(isImagesFocused ? CETheme.accentBlueBorder.opacity(0.65) : CETheme.hairline, lineWidth: 1)
            )

            VStack(alignment: .leading, spacing: 8) {
                sectionHeader(icon: "text.alignleft", title: "Yazılar", count: "\(texts.count)", active: isTextsFocused)

                if texts.isEmpty {
                    emptyColumnHint(
                        icon: "doc.on.clipboard",
                        title: "Henüz kopyalanan yazı yok",
                        subtitle: "Herhangi bir metin veya link kopyaladığında anında buraya düşer."
                    )
                } else {
                    ScrollViewReader { proxy in
                        ScrollView(.vertical, showsIndicators: false) {
                            VStack(spacing: 6) {
                                ForEach(texts) { item in
                                    textRow(item)
                                        .id(item.id)
                                }
                            }
                        }
                        .onChange(of: store.selectedItemID) { _, newID in
                            if let id = newID, texts.contains(where: { $0.id == id }) {
                                withAnimation(.easeOut(duration: 0.12)) {
                                    proxy.scrollTo(id, anchor: .center)
                                }
                            }
                        }
                    }
                }
            }
            .padding(10)
            .frame(maxHeight: .infinity)
            .background(CETheme.columnFill)
            .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .strokeBorder(isTextsFocused ? CETheme.accentBlueBorder.opacity(0.65) : CETheme.hairline, lineWidth: 1)
            )
        }
    }

    private func imageTile(_ item: ClipboardItem) -> some View {
        let isSelected = store.selectedItem?.id == item.id
        return VStack(spacing: 4) {
            Color.black.opacity(0.32)
                .frame(height: 58)
                .overlay {
                    if let file = item.imageFilename,
                       let thumb = DatabaseManager.shared.loadThumbnail(for: file, maxDimension: 200) {
                        Image(nsImage: thumb)
                            .resizable()
                            .scaledToFill()
                    } else {
                        Image(systemName: "photo")
                            .font(.system(size: 16, weight: .light))
                            .foregroundStyle(CETheme.textMuted)
                    }
                }
                .clipped()
                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))

            Text(item.dimensionsText ?? item.relativeTimeString)
                .font(.system(size: 9.5, design: .monospaced))
                .foregroundStyle(isSelected ? CETheme.accentBlue : CETheme.textMuted)
                .lineLimit(1)
        }
        .padding(4)
        .frame(maxWidth: .infinity)
        .background(isSelected ? CETheme.accentBlueSoft : CETheme.cardFill)
        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(isSelected ? CETheme.accentBlueBorder : Color.clear, lineWidth: 1.2)
        )
        .contentShape(Rectangle())
        .onTapGesture(count: 2) {
            onPaste(item)
        }
        .onTapGesture(count: 1) {
            store.selectItem(item)
        }
        .onDrag {
            onDragStart()
            return store.dragItemProvider(for: item)
        }
        .contextMenu {
            itemContextMenu(item)
        }
    }

    private func textRow(_ item: ClipboardItem) -> some View {
        let isSelected = store.selectedItem?.id == item.id
        return VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .top, spacing: 6) {
                if item.isURL {
                    Image(systemName: "link")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(CETheme.accentBlue)
                        .padding(.top, 2)
                }
                Text(item.displayTitle)
                    .font(.system(size: 12.5, weight: .regular))
                    .foregroundStyle(CETheme.textPrimary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }

            HStack {
                Text(item.sourceAppName)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(isSelected ? CETheme.accentBlue : CETheme.textMuted)
                Spacer()
                Text(item.relativeTimeString)
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(CETheme.textMuted)
            }
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(isSelected ? CETheme.accentBlueSoft : CETheme.cardFill)
        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(isSelected ? CETheme.accentBlueBorder : Color.clear, lineWidth: 1)
        )
        .contentShape(Rectangle())
        .onTapGesture(count: 2) {
            onPaste(item)
        }
        .onTapGesture(count: 1) {
            store.selectItem(item)
        }
        .onDrag {
            onDragStart()
            return store.dragItemProvider(for: item)
        }
        .contextMenu {
            itemContextMenu(item)
        }
    }

    // MARK: - 3. Sütun: Geniş Önizleme
    private var previewColumn: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let item = store.selectedItem {
                HStack(spacing: 6) {
                    Image(systemName: item.kind == .quicklink ? "safari.fill" : (item.kind == .image ? "photo" : (item.isURL ? "link" : "text.alignleft")))
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(CETheme.accentBlue)
                    Text(item.kind == .quicklink ? "Quicklink" : (item.kind == .image ? "Görsel" : (item.isURL ? "Bağlantı" : "Metin")))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(CETheme.textPrimary)

                    Spacer()

                    actionButton(
                        icon: item.kind == .quicklink ? "arrow.up.right.square" : "return",
                        label: item.kind == .quicklink ? "Aç" : "Yapıştır",
                        highlighted: true
                    ) {
                        onPaste(item)
                    }

                    actionButton(icon: "doc.on.doc", label: "Kopyala", highlighted: false) {
                        store.copyOnlyToClipboard(item)
                    }

                    if item.isPinned {
                        actionButton(icon: "keyboard", label: item.shortcutKey ?? "Kısayol", highlighted: item.hasGlobalShortcut) {
                            store.activeModal = .editPin(item)
                        }
                    }

                    actionButton(
                        icon: item.isPinned ? "pin.slash.fill" : "pin",
                        label: item.isPinned ? "Çıkar" : "Pinle",
                        highlighted: false
                    ) {
                        store.togglePin(item)
                    }

                    Button {
                        store.deleteItem(item)
                    } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 11))
                            .foregroundStyle(CETheme.textMuted)
                            .padding(6)
                            .background(Color.white.opacity(0.05))
                            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .help("Sil")
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)

                Divider().overlay(CETheme.hairline)

                Group {
                    if item.kind == .image, let file = item.imageFilename,
                       let fullImg = DatabaseManager.shared.loadFullImage(for: file) {
                        VStack {
                            Spacer(minLength: 4)
                            Image(nsImage: fullImg)
                                .resizable()
                                .scaledToFit()
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .strokeBorder(CETheme.hairline, lineWidth: 1)
                                )
                                .shadow(color: .black.opacity(0.35), radius: 12, y: 4)
                                .onDrag {
                                    onDragStart()
                                    return store.dragItemProvider(for: item)
                                }
                            Spacer(minLength: 4)
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        ScrollView(.vertical, showsIndicators: true) {
                            VStack(alignment: .leading, spacing: 8) {
                                if let custom = item.customTitle, !custom.isEmpty {
                                    Text(custom)
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundStyle(CETheme.accentBlue)
                                }
                                Text(item.textContent ?? "")
                                    .font(.system(size: 13, weight: .regular))
                                    .foregroundStyle(CETheme.textPrimary)
                                    .lineSpacing(4)
                                    .textSelection(.enabled)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .padding(14)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }

                Divider().overlay(CETheme.hairline)

                HStack(spacing: 10) {
                    metaTag(icon: "app.badge", text: item.sourceAppName)
                    metaTag(icon: "info.circle", text: item.metaSummary)
                    if let key = item.shortcutKey {
                        metaTag(icon: "keyboard", text: "Global: \(key)")
                    }
                    Spacer()
                    metaTag(icon: "clock", text: item.fullTimestampString)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(Color.white.opacity(0.03))
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "tray.full")
                        .font(.system(size: 28, weight: .light))
                        .foregroundStyle(CETheme.accentBlue.opacity(0.75))
                    Text("CEpim Dinlemede")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(CETheme.textPrimary)
                    Text("Çift tıklayarak veya Enter ile anında yapıştırabilir, pinlere özel global kısayol atayabilir veya üstten Snippets ekleyebilirsin.")
                        .font(.system(size: 12))
                        .foregroundStyle(CETheme.textSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 28)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(CETheme.columnFill)
        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .strokeBorder(CETheme.hairline, lineWidth: 1)
        )
    }

    @ViewBuilder
    private func itemContextMenu(_ item: ClipboardItem) -> some View {
        Button(item.kind == .quicklink ? "Hemen Aç (Çift Tık / ↵)" : "İmlece Yapıştır (Çift Tık / ↵)") {
            onPaste(item)
        }
        Button("Sadece Panoya Kopyala (⌘C)") {
            store.copyOnlyToClipboard(item)
        }
        if item.isPinned {
            Button("Başlık / Global Kısayol Düzenle...") {
                store.activeModal = .editPin(item)
            }
        }
        Button(item.isPinned ? "Pinden Çıkar" : "Pinlere Sabitle") {
            store.togglePin(item)
        }
        if item.isURL && item.kind != .quicklink {
            Button("Quicklink Olarak Pinle") {
                store.convertToQuicklink(item)
            }
        }
        if item.isURL,
           let raw = item.textContent?.trimmingCharacters(in: .whitespacesAndNewlines),
           let url = URL(string: raw) {
            Button("Tarayıcıda Aç") {
                NSWorkspace.shared.open(url)
                onClose()
            }
        }
        Divider()
        Button("Sil", role: .destructive) {
            store.deleteItem(item)
        }
    }

    private func actionButton(icon: String, label: String, highlighted: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 10.5, weight: .medium))
                Text(label)
                    .font(.system(size: 11, weight: .medium))
            }
            .foregroundStyle(highlighted ? CETheme.accentBlue : CETheme.textSecondary)
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(highlighted ? CETheme.accentBlueSoft : Color.white.opacity(0.05))
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .strokeBorder(highlighted ? CETheme.accentBlueBorder : CETheme.hairline, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func emptyColumnHint(icon: String, title: String, subtitle: String) -> some View {
        VStack(spacing: 6) {
            Spacer(minLength: 4)
            Image(systemName: icon)
                .font(.system(size: 18, weight: .light))
                .foregroundStyle(CETheme.textMuted)
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(CETheme.textSecondary)
            Text(subtitle)
                .font(.system(size: 10.5))
                .foregroundStyle(CETheme.textMuted)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 8)
            Spacer(minLength: 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func sectionHeader(icon: String, title: String, count: String, active: Bool) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(active ? CETheme.accentBlue : CETheme.accentBlue.opacity(0.72))
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(CETheme.textPrimary)
            Spacer()
            Text(count)
                .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                .foregroundStyle(active ? CETheme.accentBlue : CETheme.textMuted)
        }
    }

    private func metaTag(icon: String, text: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 10.5))
                .foregroundStyle(CETheme.accentBlue.opacity(0.85))
            Text(text)
                .font(.system(size: 10.5, design: .monospaced))
                .foregroundStyle(CETheme.textSecondary)
                .lineLimit(1)
        }
    }
}
