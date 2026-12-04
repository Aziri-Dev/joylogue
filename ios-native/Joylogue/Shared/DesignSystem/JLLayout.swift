import CoreGraphics

/// Spacing scale (plan §3.3): 4 / 8 / 16 / 24 / 32.
enum JLSpacing {
    static let xxSmall: CGFloat = 4
    static let xSmall: CGFloat = 8
    static let medium: CGFloat = 16
    static let large: CGFloat = 24
    static let xLarge: CGFloat = 32
}

/// Corner radii (plan §3.3): 8 / 14 / 22 / capsule; covers use continuous 16–26.
enum JLRadius {
    static let small: CGFloat = 8
    static let medium: CGFloat = 14
    static let large: CGFloat = 22
    static let coverMin: CGFloat = 16
    static let coverMax: CGFloat = 26
}

enum JLLayout {
    /// Content never grows wider than this.
    static let maxContentWidth: CGFloat = 720
    /// Minimum touch target (plan §3.6).
    static let minTouchTarget: CGFloat = 44
}
