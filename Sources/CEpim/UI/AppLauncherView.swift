import AppKit
import SwiftUI

/// Panel açıldığı anda klavye odağını doğrudan alan özel AppKit arama alanı.
struct LauncherSearchField: NSViewRepresentable {
    @Binding var text: String
    var placeholder: String
    var focusToken: Int

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeNSView(context: Context) -> NSTextField {
        let field = NSTextField()
        field.isBordered = false
        field.isBezeled = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.font = NSFont.systemFont(ofSize: 16, weight: .regular)
        field.textColor = NSColor.white.withAlphaComponent(0.95)
        field.placeholderAttributedString = NSAttributedString(
            string: placeholder,
            attributes: [
                .foregroundColor: NSColor(red: 0.70, green: 0.80, blue: 0.96, alpha: 0.48),
                .font: NSFont.systemFont(ofSize: 15, weight: .regular)
            ]
        )
        field.delegate = context.coordinator
        field.lineBreakMode = .byTruncatingTail
        return field
    }

    func updateNSView(_ nsView: NSTextField, context: Context) {
        if nsView.stringValue != text {
            nsView.stringValue = text
        }
        if context.coordinator.lastFocusToken != focusToken {
            context.coordinator.lastFocusToken = focusToken
            DispatchQueue.main.async {
                nsView.window?.makeFirstResponder(nsView)
                if let editor = nsView.currentEditor() {
                    editor.selectedRange = NSRange(location: nsView.stringValue.count, length: 0)
                }
            }
        }
    }

    final class Coordinator: NSObject, NSTextFieldDelegate {
        var parent: LauncherSearchField
        var lastFocusToken: Int = -1

        init(_ parent: LauncherSearchField) {
            self.parent = parent
        }

        func controlTextDidChange(_ obj: Notification) {
            guard let field = obj.object as? NSTextField else { return }
            parent.text = field.stringValue
        }
    }
}

/// Yukarıdan tam ortada ekranın 1/3'ü boyutunda aşağı kayarak açılan
/// buz mavisi "Uygulama Yağmuru" & "Havada Asılı Kartlar" başlatıcı arayüzü.
struct AppLauncherView: View {
    @ObservedObject var launcher: AppLauncherService
    @ObservedObject var settings: AppSettings = .shared
    let onLaunch: (InstalledApp) -> Void
    let onClose: () -> Void

    @State private var hoveredRainAppID: String?
    @State private var hoveredFloatAppID: String?

    private var isSearching: Bool {
        !launcher.searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var matches: [InstalledApp] {
        launcher.filteredApps
    }

    var body: some View {
        ZStack {
            // Buz mavisi karanlık cam tabanı
            FrostedGlassBackground(material: .hudWindow, blendingMode: .behindWindow)

            LinearGradient(
                colors: [
                    Color(red: 0.08, green: 0.15, blue: 0.28).opacity(0.66),
                    Color(red: 0.04, green: 0.08, blue: 0.16).opacity(0.80)
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            // Üst ortadan süzülen yumuşak buz mavisi ışık halesi
            RadialGradient(
                colors: [
                    CETheme.accentBlue.opacity(0.26),
                    Color(red: 0.30, green: 0.68, blue: 1.00).opacity(0.08),
                    Color.clear
                ],
                center: .top,
                startRadius: 12,
                endRadius: 340
            )

            VStack(spacing: 0) {
                searchHeader
                Divider().overlay(CETheme.hairline)

                ZStack {
                    if isSearching {
                        floatingMatchesStage
                            .transition(.opacity.combined(with: .scale(scale: 0.95)))
                    } else {
                        appRainStage
                            .transition(.opacity)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipped()
                .animation(.easeOut(duration: 0.20), value: isSearching)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipShape(
            UnevenRoundedRectangle(
                topLeadingRadius: 8,
                bottomLeadingRadius: 22,
                bottomTrailingRadius: 22,
                topTrailingRadius: 8,
                style: .continuous
            )
        )
        .overlay(
            UnevenRoundedRectangle(
                topLeadingRadius: 8,
                bottomLeadingRadius: 22,
                bottomTrailingRadius: 22,
                topTrailingRadius: 8,
                style: .continuous
            )
            .strokeBorder(
                LinearGradient(
                    colors: [
                        CETheme.accentBlue.opacity(0.38),
                        CETheme.outerBorder,
                        CETheme.accentBlue.opacity(0.45)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                lineWidth: 1.1
            )
        )
        .preferredColorScheme(.dark)
        .onChange(of: launcher.searchText) { _, _ in
            launcher.selectedIndex = 0
        }
    }

    // MARK: - Üst Arama Çubuğu
    private var searchHeader: some View {
        HStack(spacing: 10) {
            Image(systemName: isSearching ? "sparkles" : "magnifyingglass")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(CETheme.accentBlue)
                .frame(width: 20)

            LauncherSearchField(
                text: $launcher.searchText,
                placeholder: "Uygulama ara... (↵ aç, Esc kapat)",
                focusToken: launcher.focusToken
            )
            .frame(height: 24)

            if isSearching {
                Button {
                    launcher.searchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(CETheme.textMuted)
                }
                .buttonStyle(.plain)

                Text("\(matches.count)")
                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(CETheme.accentBlue)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(CETheme.accentBlueSoft)
                    .clipShape(Capsule())
            } else {
                Text("\(launcher.allApps.count) uygulama")
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundStyle(CETheme.textMuted)
            }

            Text(settings.launcherHotKeyDisplay)
                .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                .foregroundStyle(CETheme.accentBlue)
                .padding(.horizontal, 7)
                .padding(.vertical, 3.5)
                .background(CETheme.accentBlueSoft)
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .strokeBorder(CETheme.accentBlueBorder, lineWidth: 1)
                )
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color.white.opacity(0.03))
    }

    // MARK: - Aşama 1: Boş Aramada Uygulama Yağmuru (App Rain)
    private var appRainStage: some View {
        GeometryReader { geo in
            let apps = Array(launcher.allApps.prefix(24))
            ZStack {
                if apps.isEmpty {
                    ProgressView()
                        .controlSize(.small)
                        .tint(CETheme.accentBlue)
                } else {
                    TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: !launcher.isVisible || isSearching)) { timeline in
                        let t = timeline.date.timeIntervalSinceReferenceDate
                        let width = max(geo.size.width, 320)
                        let height = max(geo.size.height, 180)
                        let laneCount = max(7, min(10, Int(width / 72)))
                        let travelHeight = height + 110

                        ZStack {
                            ForEach(Array(apps.enumerated()), id: \.element.id) { idx, app in
                                let lane = idx % laneCount
                                let rowInLane = idx / laneCount
                                let laneSpacing = (width - 76) / CGFloat(max(laneCount - 1, 1))
                                let baseX = 38 + CGFloat(lane) * laneSpacing

                                // Her damla için deterministik, yumuşak hız ve faz
                                let speed = 22.0 + Double((idx * 7 + lane * 5) % 19)
                                let phaseOffset = Double(rowInLane) * (Double(travelHeight) / Double(max(1, (apps.count + laneCount - 1) / laneCount)))
                                    + Double((lane * 53 + idx * 17) % 140)
                                let rawY = (t * speed + phaseOffset).truncatingRemainder(dividingBy: Double(travelHeight))
                                let yPos = CGFloat(rawY) - 52
                                let sway = CGFloat(sin(t * 1.15 + Double(idx) * 0.9)) * 4.5
                                let isHovered = (hoveredRainAppID == app.id)

                                // Üst ve alt kenarda yumuşak belirme / erime
                                let topFade = min(1.0, max(0.0, Double(yPos + 28) / 48.0))
                                let bottomFade = min(1.0, max(0.0, Double(height - yPos + 16) / 56.0))
                                let depthOpacity = 0.68 + Double((idx % 3)) * 0.12
                                let finalOpacity = isHovered ? 1.0 : (topFade * bottomFade * depthOpacity)
                                let iconSize: CGFloat = isHovered ? 48 : (38 + CGFloat(idx % 3) * 4)

                                Button {
                                    onLaunch(app)
                                } label: {
                                    VStack(spacing: 3) {
                                        ZStack {
                                            if isHovered {
                                                Circle()
                                                    .fill(CETheme.accentBlue.opacity(0.28))
                                                    .frame(width: 58, height: 58)
                                                    .blur(radius: 6)
                                            }
                                            Image(nsImage: app.icon)
                                                .resizable()
                                                .interpolation(.high)
                                                .frame(width: iconSize, height: iconSize)
                                                .shadow(color: .black.opacity(0.35), radius: isHovered ? 10 : 5, y: 3)
                                        }

                                        if isHovered {
                                            Text(app.name)
                                                .font(.system(size: 10.5, weight: .semibold))
                                                .foregroundStyle(CETheme.textPrimary)
                                                .lineLimit(1)
                                                .padding(.horizontal, 7)
                                                .padding(.vertical, 2.5)
                                                .background(Color(red: 0.06, green: 0.11, blue: 0.22).opacity(0.92))
                                                .clipShape(Capsule())
                                                .overlay(Capsule().strokeBorder(CETheme.accentBlueBorder, lineWidth: 1))
                                        }
                                    }
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .position(x: baseX + sway, y: yPos)
                                .opacity(finalOpacity)
                                .zIndex(isHovered ? 50 : Double(idx % 3))
                                .onHover { hovering in
                                    hoveredRainAppID = hovering ? app.id : (hoveredRainAppID == app.id ? nil : hoveredRainAppID)
                                }
                            }
                        }
                    }
                }

                // Alt kısımda ince yönlendirme yazısı
                VStack {
                    Spacer()
                    HStack(spacing: 6) {
                        Image(systemName: "cloud.drizzle.fill")
                            .font(.system(size: 10))
                            .foregroundStyle(CETheme.accentBlue.opacity(0.85))
                        Text("Aramaya başla veya süzülen bir uygulamaya tıkla")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(CETheme.textSecondary.opacity(0.85))
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 4.5)
                    .background(Color(red: 0.05, green: 0.09, blue: 0.18).opacity(0.74))
                    .clipShape(Capsule())
                    .overlay(Capsule().strokeBorder(CETheme.hairline, lineWidth: 1))
                    .padding(.bottom, 10)
                }
                .allowsHitTesting(false)
            }
        }
    }

    // MARK: - Aşama 2: Harf Yazdıkça Havada Asılı Duran Eşleşen Uygulamalar
    private var floatingMatchesStage: some View {
        Group {
            if matches.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 22, weight: .light))
                        .foregroundStyle(CETheme.textMuted)
                    Text("\"\(launcher.searchText)\" ile eşleşen uygulama yok")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(CETheme.textSecondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !launcher.isVisible || !isSearching)) { timeline in
                    let t = timeline.date.timeIntervalSinceReferenceDate
                    let visibleMatches = Array(matches.prefix(10))
                    let columns = Array(
                        repeating: GridItem(.flexible(minimum: 98, maximum: 130), spacing: 12),
                        count: min(5, max(1, visibleMatches.count))
                    )

                    VStack(spacing: 0) {
                        Spacer(minLength: 6)

                        LazyVGrid(columns: columns, spacing: 12) {
                            ForEach(Array(visibleMatches.enumerated()), id: \.element.id) { idx, app in
                                let isSelected = (idx == launcher.selectedIndex)
                                let isHovered = (hoveredFloatAppID == app.id)
                                // Havada hafifçe asılı süzülme (gentle suspended bob)
                                let bobY = CGFloat(sin(t * 2.1 + Double(idx) * 0.85)) * 3.5

                                Button {
                                    onLaunch(app)
                                } label: {
                                    ZStack(alignment: .topTrailing) {
                                        VStack(spacing: 6) {
                                            Image(nsImage: app.icon)
                                                .resizable()
                                                .interpolation(.high)
                                                .frame(width: isSelected ? 48 : 42, height: isSelected ? 48 : 42)
                                                .shadow(
                                                    color: isSelected ? CETheme.accentBlue.opacity(0.45) : .black.opacity(0.32),
                                                    radius: isSelected ? 12 : 6,
                                                    y: 4
                                                )

                                            Text(app.name)
                                                .font(.system(size: 11.5, weight: isSelected ? .semibold : .medium))
                                                .foregroundStyle(CETheme.textPrimary)
                                                .lineLimit(1)
                                                .truncationMode(.tail)
                                        }
                                        .frame(maxWidth: .infinity)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 10)
                                        .background(
                                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                                .fill(isSelected ? CETheme.accentBlueSoft : (isHovered ? CETheme.cardHover : CETheme.cardFill))
                                        )
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                                .strokeBorder(
                                                    isSelected ? CETheme.accentBlue : (isHovered ? CETheme.accentBlueBorder : CETheme.hairline),
                                                    lineWidth: isSelected ? 1.5 : 1
                                                )
                                        )
                                        .shadow(
                                            color: isSelected ? CETheme.accentBlue.opacity(0.24) : .black.opacity(0.22),
                                            radius: isSelected ? 14 : 6,
                                            y: 5
                                        )

                                        if isSelected {
                                            Text("↵")
                                                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                                .foregroundStyle(.white)
                                                .padding(.horizontal, 5)
                                                .padding(.vertical, 2)
                                                .background(CETheme.accentBlue)
                                                .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                                                .padding(6)
                                        }
                                    }
                                    .scaleEffect(isSelected ? 1.04 : (isHovered ? 1.02 : 1.0))
                                    .offset(y: bobY)
                                    .animation(.easeOut(duration: 0.14), value: isSelected)
                                    .animation(.easeOut(duration: 0.14), value: isHovered)
                                }
                                .buttonStyle(.plain)
                                .onHover { hovering in
                                    hoveredFloatAppID = hovering ? app.id : (hoveredFloatAppID == app.id ? nil : hoveredFloatAppID)
                                    if hovering {
                                        launcher.selectedIndex = idx
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 18)

                        Spacer(minLength: 6)

                        HStack(spacing: 12) {
                            Text("↵ En ilgili uygulamayı aç")
                            Text("•")
                            Text("← → Seç")
                            Text("•")
                            Text("⌘↵ Finder'da göster")
                            Text("•")
                            Text("Esc Kapat")
                        }
                        .font(.system(size: 10))
                        .foregroundStyle(CETheme.textMuted)
                        .padding(.bottom, 9)
                    }
                }
            }
        }
    }
}
