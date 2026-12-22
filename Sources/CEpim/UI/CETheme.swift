import SwiftUI
import AppKit

/// CEpim'in karanlık + hafif mavi buzlu cam tasarım sabitleri.
enum CETheme {
    static let windowWidth: CGFloat = 1080
    static let windowHeight: CGFloat = 580
    static let cornerRadius: CGFloat = 18

    // Soft modern mavi vurgular
    static let accentBlue = Color(red: 0.37, green: 0.64, blue: 1.00)        // #5EA3FF
    static let accentBlueSoft = Color(red: 0.37, green: 0.64, blue: 1.00).opacity(0.16)
    static let accentBlueBorder = Color(red: 0.45, green: 0.70, blue: 1.00).opacity(0.45)

    // Karanlık + hafif mavi cam katmanları
    static let frostTintTop = Color(red: 0.07, green: 0.12, blue: 0.22).opacity(0.58)
    static let frostTintBottom = Color(red: 0.04, green: 0.07, blue: 0.14).opacity(0.72)
    static let columnFill = Color(red: 0.11, green: 0.17, blue: 0.28).opacity(0.28)
    static let cardFill = Color.white.opacity(0.055)
    static let cardHover = Color(red: 0.37, green: 0.64, blue: 1.00).opacity(0.11)
    static let hairline = Color(red: 0.62, green: 0.78, blue: 1.00).opacity(0.13)
    static let outerBorder = Color(red: 0.62, green: 0.80, blue: 1.00).opacity(0.24)

    static let textPrimary = Color.white.opacity(0.93)
    static let textSecondary = Color(red: 0.78, green: 0.85, blue: 0.96).opacity(0.68)
    static let textMuted = Color(red: 0.70, green: 0.78, blue: 0.92).opacity(0.45)
}

/// macOS yerel buzlu cam (NSVisualEffectView) sarmalayıcısı.
struct FrostedGlassBackground: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .hudWindow
    var blendingMode: NSVisualEffectView.BlendingMode = .behindWindow

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        view.appearance = NSAppearance(named: .darkAqua)
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
    }
}
