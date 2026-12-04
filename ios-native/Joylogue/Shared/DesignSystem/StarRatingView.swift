import SwiftUI

/// Read-only stars: filled, half and empty shapes, so the value never depends on color alone.
/// One accessibility element ("4.5 out of 5 stars").
struct StarRatingView: View {
    let rating: Rating?
    var spacing: CGFloat = JLSpacing.xxSmall

    var body: some View {
        HStack(spacing: spacing) {
            ForEach(1...Rating.starCount, id: \.self) { star in
                Image(systemName: Self.symbol(for: Rating.starState(for: star, rating: rating)))
                    .foregroundStyle(JLColor.warning)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(rating?.formatted ?? "0") out of 5 stars"))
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
    }
    .padding()
    .background(JLColor.background)
}
