import SwiftUI

/// Type scale on Dynamic Type text styles (plan §3.2). SF Pro only.
enum JLFont {
    /// Tonight's Pick title, onboarding.
    static let hero = Font.largeTitle.weight(.bold)
    /// Screen and section titles.
    static let title = Font.title2.weight(.bold)
    /// Home rails and detail sections (pair with `.isHeader`, see `jlRailHeading()`).
    static let railHeading = Font.title3.weight(.semibold)
    /// Descriptions.
    static let body = Font.body
    /// Metadata, buttons.
    static let callout = Font.subheadline.weight(.medium)
    /// Counts, dates.
    static let caption = Font.footnote
    static let captionSmall = Font.caption
}

/// The large rounded number style (progress "51%"), scaled with Dynamic Type.
struct JLMetricFont: ViewModifier {
    @ScaledMetric(relativeTo: .largeTitle) private var size: CGFloat = 64

    func body(content: Content) -> some View {
        content.font(.system(size: size, weight: .bold, design: .rounded))
    }
}

extension View {
    func jlMetricFont() -> some View {
        modifier(JLMetricFont())
    }

    func jlRailHeading() -> some View {
        font(JLFont.railHeading).accessibilityAddTraits(.isHeader)
    }
}
