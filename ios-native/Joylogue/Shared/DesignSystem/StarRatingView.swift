import SwiftUI

/// Read-only stars: filled, half and empty shapes, so the value never depends on color alone.
/// At accessibility sizes it shows "★ 4.5" instead, because five large stars don't fit a row.
/// One accessibility element ("4.5 out of 5 stars").
struct StarRatingView: View {
    let rating: Rating?
    var spacing: CGFloat = JLSpacing.xxSmall

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                HStack(spacing: JLSpacing.xxSmall) {
                    Image(systemName: rating == nil ? "star" : "star.fill")
                        .foregroundStyle(JLColor.warning)
                    Text(verbatim: rating?.formatted ?? "–")
                        .foregroundStyle(JLColor.textPrimary)
                }
            } else {
                HStack(spacing: spacing) {
                    ForEach(1...Rating.starCount, id: \.self) { star in
                        Image(systemName: Self.symbol(for: Rating.starState(for: star, rating: rating)))
                            .foregroundStyle(JLColor.warning)
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(rating.map { Text("\($0.formatted) out of 5 stars") } ?? Text("Not rated"))
    }

    static func symbol(for state: Rating.StarState) -> String {
        switch state {
        case .full: "star.fill"
        case .half: "star.leadinghalf.filled"
        case .empty: "star"
        }
    }
}

#Preview("Stars") {
    VStack {
        StarRatingView(rating: Rating(3.5))
        StarRatingView(rating: nil)
        StarRatingView(rating: Rating(4.5)).dynamicTypeSize(.accessibility3)
    }
    .padding()
    .background(JLColor.background)
}
