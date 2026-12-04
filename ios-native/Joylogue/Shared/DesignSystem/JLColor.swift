import SwiftUI

/// Color tokens (plan §3.1). Each is a color set with Any (light "paper") and Dark variants in
/// `Assets.xcassets/Colors`; contrast ratios are verified by `tools/contrast-check.py`.
/// Features use these tokens only, never literal colors.
enum JLColor {
    static let background = Color("JLBackground")
    static let surface = Color("JLSurface")
    static let surfaceElevated = Color("JLSurfaceElevated")
    static let textPrimary = Color("JLTextPrimary")
    static let textSecondary = Color("JLTextSecondary")
    static let textTertiary = Color("JLTextTertiary")
    static let success = Color("JLSuccess")
    static let warning = Color("JLWarning")
    static let danger = Color("JLDanger")
    static let accent = Color("JLAccent")
    /// Outlines of interactive controls (non-text, ≥ 3:1).
    static let controlBorder = Color("JLControlBorder")
    /// Decorative separators only; never the only boundary of a control.
    static let hairline = Color("JLHairline")
    static let primaryButtonBackground = Color("JLPrimaryButtonBackground")
    static let primaryButtonForeground = Color("JLPrimaryButtonForeground")
    /// Black scrim (55%) behind white text on cover art.
    static let coverScrim = Color("JLCoverScrim")

    /// Asset names of every token, for the token catalog and the asset test.
    nonisolated static let assetNames: [String] = [
        "JLBackground", "JLSurface", "JLSurfaceElevated",
        "JLTextPrimary", "JLTextSecondary", "JLTextTertiary",
        "JLSuccess", "JLWarning", "JLDanger", "JLAccent",
        "JLControlBorder", "JLHairline",
        "JLPrimaryButtonBackground", "JLPrimaryButtonForeground", "JLCoverScrim",
    ]
}

/// Secondary text that becomes `textPrimary` when Increase Contrast is on (plan §3.1, finding 5).
struct JLSecondaryTextStyle: ViewModifier {
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        content.foregroundStyle(contrast == .increased ? JLColor.textPrimary : JLColor.textSecondary)
    }
}

extension View {
    func jlSecondaryText() -> some View {
        modifier(JLSecondaryTextStyle())
    }
}
