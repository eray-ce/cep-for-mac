import SwiftUI

/// Fare imlecinin hemen üzerinde açılan hafif saydam buz mavisi cam anlık çeviri baloncuğu.
/// Tuşlar basılı tutulurken tıklanabilir EN ⇄ TR yön değiştirici ve Kopyala butonu içerir.
struct TranslateBubbleView: View {
    @ObservedObject var state: HoverTranslationState
    let onToggleDirection: () -> Void
    let onCopy: () -> Void
    let onRequestScreenPermission: () -> Void

    var body: some View {
        ZStack {
            FrostedGlassBackground(material: .hudWindow, blendingMode: .behindWindow)

            // Daha saydam, hafif buz mavisi cam tonu
            LinearGradient(
                colors: [
                    Color(red: 0.14, green: 0.30, blue: 0.54).opacity(0.34),
                    Color(red: 0.06, green: 0.14, blue: 0.28).opacity(0.46)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            RadialGradient(
                colors: [Color(red: 0.45, green: 0.76, blue: 1.00).opacity(0.24), Color.clear],
                center: .topLeading,
                startRadius: 4,
                endRadius: 210
            )

            VStack(alignment: .leading, spacing: 7) {
                // Üst şerit: Tıklanabilir EN ⇄ TR yön butonu, kaynak kelime, Kopyala butonu, AX/OCR
                HStack(spacing: 6) {
                    Button {
                        onToggleDirection()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.left.arrow.right")
                                .font(.system(size: 8.5, weight: .bold))
                            Text(state.languageBadge)
                                .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                        }
                        .foregroundStyle(Color(red: 0.78, green: 0.91, blue: 1.00))
                        .padding(.horizontal, 6.5)
                        .padding(.vertical, 3)
                        .background(CETheme.accentBlue.opacity(0.24))
                        .clipShape(Capsule())
                        .overlay(
                            Capsule().strokeBorder(Color(red: 0.62, green: 0.84, blue: 1.00).opacity(0.45), lineWidth: 0.8)
                        )
                    }
                    .buttonStyle(.plain)
                    .help("Dil yönünü değiştir (EN ⇄ TR veya Tab)")

                    if let srcWord = state.sourceWord, !srcWord.isEmpty {
                        Text(srcWord)
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(Color.white.opacity(0.82))
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }

                    Spacer(minLength: 6)

                    if state.primaryCopyText != nil && !state.isLoading {
                        copyButton
                    }

                    if !state.captureSourceLabel.isEmpty {
                        Text(state.captureSourceLabel)
                            .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                            .foregroundStyle(Color.white.opacity(0.68))
                            .padding(.horizontal, 4.5)
                            .padding(.vertical, 1.5)
                            .background(Color.white.opacity(0.08))
                            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                    }
                }

                // Ana gövde
                if state.isLoading {
                    HStack(spacing: 8) {
                        ProgressView()
                            .controlSize(.small)
                            .tint(Color(red: 0.68, green: 0.87, blue: 1.00))
                        Text("Çevriliyor...")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Color.white.opacity(0.84))
                    }
                    .padding(.vertical, 3)
                } else if state.needsScreenPermission {
                    VStack(alignment: .leading, spacing: 7) {
                        Text(state.statusMessage ?? "Ekran Kaydı izni gerekiyor")
                            .font(.system(size: 11.5))
                            .foregroundStyle(Color.white.opacity(0.88))
                            .fixedSize(horizontal: false, vertical: true)

                        Button {
                            onRequestScreenPermission()
                        } label: {
                            Text("Ekran Kaydı İzni Ver")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4.5)
                                .background(CETheme.accentBlue)
                                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                } else if let msg = state.statusMessage {
                    Text(msg)
                        .font(.system(size: 11.5))
                        .foregroundStyle(Color.white.opacity(0.86))
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    // Akıllı Karma: Kalın kelime anlamı + altında bağlam cümlesi çevirisi
                    if let tWord = state.translatedWord, !tWord.isEmpty {
                        VStack(alignment: .leading, spacing: 2.5) {
                            Text(tWord)
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(Color.white.opacity(0.96))
                                .lineLimit(nil)
                                .fixedSize(horizontal: false, vertical: true)

                            if !state.wordAlternatives.isEmpty {
                                Text(state.wordAlternatives.joined(separator: " • "))
                                    .font(.system(size: 10.5, weight: .medium))
                                    .foregroundStyle(Color(red: 0.72, green: 0.88, blue: 1.00).opacity(0.92))
                                    .lineLimit(2)
                                    .truncationMode(.tail)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }

                    if state.translatedWord != nil && state.translatedSentence != nil {
                        Divider().overlay(Color.white.opacity(0.18))
                    }

                    if let tSent = state.translatedSentence, !tSent.isEmpty {
                        Text(tSent)
                            .font(.system(size: 12.2, weight: .medium))
                            .foregroundStyle(Color.white.opacity(0.94))
                            .lineLimit(nil)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(width: 336, alignment: .leading)
        }
        .frame(width: 336)
        .fixedSize(horizontal: false, vertical: true)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color(red: 0.60, green: 0.84, blue: 1.00).opacity(0.48), lineWidth: 1.0)
        )
        .shadow(color: Color.black.opacity(0.32), radius: 16, y: 7)
        .preferredColorScheme(.dark)
    }

    private var copyButton: some View {
        let copied = state.copiedFeedback
        let iconName = copied ? "checkmark" : "doc.on.doc"
        let title = copied ? "Kopyalandı" : "Kopyala"
        let fg: Color = copied ? Color.green.opacity(0.95) : Color.white.opacity(0.92)
        let bg: Color = copied ? Color.green.opacity(0.22) : Color.white.opacity(0.14)
        let stroke: Color = copied ? Color.green.opacity(0.48) : Color.white.opacity(0.22)

        return Button {
            onCopy()
        } label: {
            HStack(spacing: 3.5) {
                Image(systemName: iconName)
                    .font(.system(size: 8.8, weight: .semibold))
                Text(title)
                    .font(.system(size: 9.5, weight: .semibold))
            }
            .foregroundStyle(fg)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(bg)
            .clipShape(Capsule())
            .overlay(Capsule().strokeBorder(stroke, lineWidth: 0.8))
        }
        .buttonStyle(.plain)
        .help("Çeviriyi kopyala (veya C tuşu)")
    }
}
