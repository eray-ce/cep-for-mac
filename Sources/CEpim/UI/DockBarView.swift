import AppKit
import SwiftUI

enum DockFilter: String, CaseIterable {
    case all = "Tümü"
    case images = "Görsel"
    case texts = "Yazı"

    var icon: String {
        switch self {
        case .all: return "square.grid.2x2"
        case .images: return "photo"
        case .texts: return "text.alignleft"
        }
    }
}

/// Sol alt köşeden Dock gibi altta ince yatay şerit olarak açılan CEpim barı.
/// Yalnızca son kopyalanan öğeleri (pinlenmemiş görseller ve yazılar) gösterir; pinler sağdaki ayrı kutucuktadır.
/// Sürükleme başladığı anda onDragStart tetiklenerek bar görünmez ve tıklama-geçirgen olur.
struct DockBarView: View {
    @ObservedObject var store: ClipboardStore
    let onPaste: (ClipboardItem) -> Void
    let onDragStart: () -> Void
    let onOpenFullPanel: () -> Void

    @State private var filter: DockFilter = .all
    @State private var hoveredID: String?

    private var filteredItems: [ClipboardItem] {
        switch filter {
        case .all:
            return Array(
                store.allItems
                    .filter { !$0.isPinned }
                    .sorted { $0.updatedAt > $1.updatedAt }
                    .prefix(40)
            )
        case .images:
            return Array(
                store.allItems
                    .filter { !$0.isPinned && $0.kind == .image }
                    .sorted { $0.updatedAt > $1.updatedAt }
                    .prefix(40)
            )
        case .texts:
            return Array(
                store.allItems
                    .filter { !$0.isPinned && $0.kind != .image }
                    .sorted { $0.updatedAt > $1.updatedAt }
                    .prefix(40)
            )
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
                colors: [CETheme.accentBlue.opacity(0.16), Color.clear],
                center: .bottomLeading,
                startRadius: 10,
                endRadius: 340
            )

            HStack(spacing: 10) {
                leftRail
                Divider()
                    .overlay(CETheme.hairline)
                    .padding(.vertical, 10)

                if filteredItems.isEmpty {
                    emptyState
                } else {
                    ScrollView(.horizontal, showsIndicators: false) {
                        LazyHStack(spacing: 9) {
                            ForEach(filteredItems) { item in
                                dockCard(item)
                            }
                        }
                        .padding(.vertical, 10)
                        .padding(.trailing, 12)
                    }
                }
            }
            .padding(.leading, 10)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(CETheme.outerBorder, lineWidth: 1)
        )
        .preferredColorScheme(.dark)
    }

    private var leftRail: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 5) {
                Circle()
                    .fill(CETheme.accentBlue)
                    .frame(width: 6, height: 6)
                Text("CEp")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(CETheme.textPrimary)
                Spacer()
                Button {
                    onOpenFullPanel()
                } label: {
                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(CETheme.textSecondary)
                        .padding(4)
                        .background(Color.white.opacity(0.06))
                        .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                }
                .buttonStyle(.plain)
                .help("Tam CEp penceresini aç (\(AppSettings.shared.mainHotKeyDisplay))")
            }
            .padding(.bottom, 3)

            ForEach(DockFilter.allCases, id: \.self) { tab in
                let active = (filter == tab)
                Button {
                    filter = tab
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: tab.icon)
                            .font(.system(size: 10, weight: .semibold))
                            .frame(width: 13)
                        Text(tab.rawValue)
                            .font(.system(size: 11, weight: active ? .semibold : .regular))
                        Spacer(minLength: 0)
                    }
                    .foregroundStyle(active ? CETheme.accentBlue : CETheme.textSecondary)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 4.5)
                    .background(active ? CETheme.accentBlueSoft : Color.clear)
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
                .buttonStyle(.plain)
            }

            Spacer(minLength: 0)
        }
        .frame(width: 84)
        .padding(.vertical, 10)
    }

    private func dockCard(_ item: ClipboardItem) -> some View {
        let isHovered = (hoveredID == item.id)
        return Group {
            if item.kind == .image {
                imageDockCard(item, isHovered: isHovered)
            } else {
                textDockCard(item, isHovered: isHovered)
            }
        }
        .scaleEffect(isHovered ? 1.02 : 1.0)
        .animation(.easeOut(duration: 0.12), value: isHovered)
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
            Button("İmlece Yapıştır (Çift Tık)") {
                onPaste(item)
            }
            Button("Sadece Panoya Kopyala") {
                store.copyOnlyToClipboard(item)
            }
            Button("Pinlere Sabitle") {
                store.togglePin(item)
            }
            if item.isURL {
                Button("Quicklink Olarak Pinle") {
                    store.convertToQuicklink(item)
                }
            }
            Divider()
            Button("Sil", role: .destructive) {
                store.deleteItem(item)
            }
        }
    }

    private func imageDockCard(_ item: ClipboardItem, isHovered: Bool) -> some View {
        VStack(spacing: 4) {
            Color.black.opacity(0.34)
                .frame(width: 136, height: 84)
                .overlay {
                    if let file = item.imageFilename,
                       let thumb = DatabaseManager.shared.loadThumbnail(for: file, maxDimension: 260) {
                        Image(nsImage: thumb)
                            .resizable()
                            .scaledToFill()
                    } else {
                        Image(systemName: "photo")
                            .font(.system(size: 18, weight: .light))
                            .foregroundStyle(CETheme.textMuted)
                    }
                }
                .clipped()
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

            HStack(spacing: 4) {
                Image(systemName: "photo")
                    .font(.system(size: 9))
                    .foregroundStyle(CETheme.accentBlue.opacity(0.85))
                Text(item.dimensionsText ?? "Görsel")
                    .font(.system(size: 9.5, design: .monospaced))
                    .foregroundStyle(CETheme.textSecondary)
                    .lineLimit(1)
                Spacer(minLength: 2)
                Text(item.relativeTimeString)
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundStyle(CETheme.textMuted)
            }
            .padding(.horizontal, 2)
        }
        .padding(6)
        .frame(width: 148, height: 114)
        .background(isHovered ? CETheme.accentBlueSoft : CETheme.cardFill)
        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(isHovered ? CETheme.accentBlueBorder : CETheme.hairline, lineWidth: 1)
        )
        .contentShape(Rectangle())
    }

    private func textDockCard(_ item: ClipboardItem, isHovered: Bool) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 5) {
                Image(systemName: item.isURL ? "link" : "text.alignleft")
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(isHovered ? CETheme.accentBlue : CETheme.textMuted)
                Text(item.sourceAppName)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(CETheme.textSecondary)
                    .lineLimit(1)
                Spacer(minLength: 2)
                Text(item.relativeTimeString)
                    .font(.system(size: 9.5, design: .monospaced))
                    .foregroundStyle(CETheme.textMuted)
            }

            Text(item.displayTitle)
                .font(.system(size: 11.5, weight: .regular))
                .foregroundStyle(CETheme.textPrimary)
                .lineLimit(4)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)

            HStack {
                Text("\(item.textContent?.count ?? 0) krk")
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundStyle(CETheme.textMuted)
                Spacer()
                Text("Sürükle / Çift Tık")
                    .font(.system(size: 8.5))
                    .foregroundStyle(isHovered ? CETheme.accentBlue : CETheme.textMuted.opacity(0.65))
            }
        }
        .padding(8)
        .frame(width: 170, height: 114)
        .background(isHovered ? CETheme.accentBlueSoft : CETheme.cardFill)
        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(isHovered ? CETheme.accentBlueBorder : CETheme.hairline, lineWidth: 1)
        )
        .contentShape(Rectangle())
    }

    private var emptyState: some View {
        HStack(spacing: 8) {
            Image(systemName: "tray")
                .font(.system(size: 16, weight: .light))
                .foregroundStyle(CETheme.textMuted)
            Text("Bu filtrede henüz son kopyalanan öğe yok.")
                .font(.system(size: 12))
                .foregroundStyle(CETheme.textMuted)
            Spacer()
        }
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
