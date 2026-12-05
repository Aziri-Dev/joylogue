import SwiftUI

/// Five 38 pt stars in 48 pt cells (plan §3.4). Tap or drag across them: the touch at `x` picks
/// `ceil(x / width · 10) · 0.5`, clamped to 0.5…5. One accessibility element whose value reads
/// "3.5 of 5 stars, Great"; swipe up or down to adjust by half a star (the tap alternative to
/// dragging). Every half step plays `.selection`.
struct HalfStarRatingControl: View {
    @Binding var rating: Rating?
    var isEnabled = true

    static let starSize: CGFloat = 38
    static let cellSize: CGFloat = 48

    @State private var starsWidth: CGFloat = 0

    var body: some View {
        VStack(spacing: JLSpacing.xSmall) {
            stars
            caption
        }
    }

    private var stars: some View {
        HStack(spacing: 0) {
            ForEach(1...Rating.starCount, id: \.self) { star in
                StarShape(state: Rating.starState(for: star, rating: rating))
                    .frame(width: Self.cellSize, height: Self.cellSize)
            }
        }
        .contentShape(.rect)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { starsWidth = $0 }
        .gesture(dragToRate, isEnabled: isEnabled)
        .sensoryFeedback(.selection, trigger: rating)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Rating"))
        .accessibilityValue(accessibilityValue)
        .accessibilityHint(Text("Swipe up or down to adjust"))
        .accessibilityAdjustableAction { direction in
            guard isEnabled else { return }
            switch direction {
            case .increment: rating = rating?.incremented() ?? Rating(Rating.minimum)
            case .decrement: rating = rating?.decremented() ?? Rating(Rating.minimum)
            @unknown default: break
            }
        }
        .accessibilityIdentifier(A11yID.Rating.control)
    }

    /// The label under the stars ("4.5 · Masterpiece"). Hidden from VoiceOver because the
    /// control's value already says it.
    @ViewBuilder
    private var caption: some View {
        Group {
            if let rating {
                Text("\(rating.formatted) · \(Text(rating.label))")
                    .foregroundStyle(JLColor.textPrimary)
            } else {
                Text("Drag across the stars to rate")
                    .jlSecondaryText()
            }
        }
        .font(JLFont.callout)
        .multilineTextAlignment(.center)
        .accessibilityHidden(true)
    }

    private var accessibilityValue: Text {
        if let rating {
            Text("\(rating.formatted) of 5 stars, \(Text(rating.label))")
        } else {
            Text("Not rated")
        }
    }

    /// `minimumDistance: 0` makes a tap a zero-length drag, so tapping a star and dragging
    /// across the row share one code path.
    private var dragToRate: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                let next = Rating(position: value.location.x, width: starsWidth)
                if next != rating { rating = next }
            }
    }
}

/// One star: filled, half-filled or empty. Shape plus color, never color alone.
private struct StarShape: View {
    let state: Rating.StarState

    var body: some View {
        // Sized by frame, not a fixed font size (AGENTS.md §5): the five 48 pt cells must always
        // fit one row, so the stars don't grow with Dynamic Type (the caption below does).
        Image(systemName: StarRatingView.symbol(for: state))
            .resizable()
            .scaledToFit()
            .frame(width: HalfStarRatingControl.starSize, height: HalfStarRatingControl.starSize)
            .foregroundStyle(state == .empty ? JLColor.controlBorder : JLColor.warning)
            .contentTransition(.symbolEffect(.replace))
            .accessibilityHidden(true)
    }
}

#Preview("Interactive") {
    @Previewable @State var rating: Rating? = Rating(3.5)
    HalfStarRatingControl(rating: $rating)
        .padding()
        .background(JLColor.background)
}

#Preview("Unrated, AX5") {
    @Previewable @State var rating: Rating?
    HalfStarRatingControl(rating: $rating)
        .padding()
        .background(JLColor.background)
        .dynamicTypeSize(.accessibility5)
}
