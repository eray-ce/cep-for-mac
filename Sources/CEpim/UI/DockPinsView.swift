import AppKit
import SwiftUI

/// Dock barının sağındaki ayrı "Pinler" kutucuğu.
/// Dinlenme halinde Dock ile aynı yükseklikte (140 pt, 1 sütun);
/// üzerine gelindiğinde yukarı ve sola büyüyerek 2 sütun halinde tüm pinleri rahatça seçmeni sağlar.
/// Her pin öğesi sabit 2 satırlık yüksekliktedir (42 pt).
struct DockPinsView: View {
    @ObservedObject var store: ClipboardStore
    let isExpanded: Bool
    let onPaste: (ClipboardItem) -> Void
    let onDragStart: () -> Void

    @State private var hoveredID: String?

    private var pins: [ClipboardItem] {
        store.allItems
            .filter { $0.isPinned }
            .sorted { $0.pinOrder < $1.pinOrder }
    }

    private var gridColumns: [GridItem] {
        if isExpanded {
            return [
                GridItem(.flexible(), spacing: 6),
                GridItem(.flexible(), spacing: 6)
            ]
        } else {
            return [GridItem(.flexible(), spacing: 6)]
        }
    }

    var body: some View {
        ZStack {
            FrostedGlassBackground(material: .hudWindow, blendingMode: .behindWindow)

            LinearGradient(
                colors: [CETheme.frostTintTop, CETheme.frostTintBottom],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            RadialGradient(
                colors: [CETheme.accentBlue.opacity(isExpanded ? 0.22 : 0.14), Color.clear],
                center: .topTrailing,
                startRadius: 10,
                endRadius: 320
            )

            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 6) {
                    Image(systemName: "pin.fill")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(CETheme.accentBlue)
                    Text("Pinler")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(CETheme.textPrimary)
                    Spacer()
                    if isExpanded {
                        Text("Çift Tık / Sürükle")
                            .font(.system(size: 9.5))
                            .foregroundStyle(CETheme.textMuted)
                    }
                    Text("\(pins.count)")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundStyle(CETheme.accentBlue)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(CETheme.accentBlueSoft)
                        .clipShape(Capsule())
                }
                .padding(.horizontal, 10)
                .padding(.top, 9)

                Divider().overlay(CETheme.hairline)

                if pins.isEmpty {
                    VStack(spacing: 5) {
                        Spacer(minLength: 2)
                        Image(systemName: "pin")
                            .font(.system(size: 15, weight: .light))
                            .foregroundStyle(CETheme.textMuted)
                        Text("Pinlenmiş öğe yok")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(CETheme.textSecondary)
                        Spacer(minLength: 2)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollView(.vertical, showsIndicators: isExpanded) {
                        LazyVGrid(columns: gridColumns, spacing: 6) {
                            ForEach(Array(pins.enumerated()), id: \.element.id) { index, item in
                                pinTwoLineRow(item: item, index: index)
                            }
                        }
                        .padding(.horizontal, 8)
                        .padding(.bottom, 8)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(isExpanded ? CETheme.accentBlueBorder : CETheme.outerBorder, lineWidth: 1)
        )
        .preferredColorScheme(.dark)
    }

    private func pinTwoLineRow(item: ClipboardItem, index: Int) -> some View {
        let isHovered = (hoveredID == item.id)
        let badgeText: String? = item.shortcutKey ?? (index < 9 ? "⌘\(index + 1)" : nil)
        let isCustomShortcut = item.hasGlobalShortcut

        return HStack(spacing: 7) {
            if item.kind == .image, let file = item.imageFilename,
               let thumb = DatabaseManager.shared.loadThumbnail(for: file, maxDimension: 72) {
                Color.black.opacity(0.30)
                    .frame(width: 28, height: 28)
                    .overlay {
                        Image(nsImage: thumb)
                            .resizable()
                            .scaledToFill()
                    }
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            } else {
                Image(systemName: item.kind == .quicklink ? (item.isLocalPath ? "folder.fill" : "safari.fill") : (item.isURL ? "link" : "pin.fill"))
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle((item.kind == .quicklink || isHovered) ? CETheme.accentBlue : CETheme.textMuted)
                    .frame(width: 15)
            }

            Text(item.displayTitle)
                .font(.system(size: 11.5, weight: .regular))
                .foregroundStyle(CETheme.textPrimary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)

            if let badge = badgeText {
                Text(badge)
                    .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle((isCustomShortcut || isHovered) ? CETheme.accentBlue : CETheme.textMuted)
                    .padding(.horizontal, 4.5)
                    .padding(.vertical, 2)
                    .background((isCustomShortcut || isHovered) ? CETheme.accentBlueSoft : Color.white.opacity(0.05))
                    .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
            }
        }
        .padding(.horizontal, 8)
        .frame(height: 42)
        .frame(maxWidth: .infinity)
        .background(isHovered ? CETheme.accentBlueSoft : CETheme.cardFill)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(isHovered ? CETheme.accentBlueBorder : Color.clear, lineWidth: 1)
        )
        .contentShape(Rectangle())
        .onHover { hovering in
            hoveredID = hovering ? item.id : (hoveredID == item.id ? nil : hoveredID)
        }
        .onTapGesture(count: 2) {
            onPaste(item)
        }
        .onDrag {
            onDragStart()
            return store.dragItemProvider(for: item)
        }
        .contextMenu {
            Button(item.kind == .quicklink ? "Hemen Aç (Çift Tık)" : "İmlece Yapıştır (Çift Tık)") {
                onPaste(item)
            }
            Button("Sadece Panoya Kopyala") {
                store.copyOnlyToClipboard(item)
            }
            Button("Pinden Çıkar") {
                store.togglePin(item)
            }
            Divider()
            Button("Sil", role: .destructive) {
                store.deleteItem(item)
            }
        }
    }
}
