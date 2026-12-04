import SwiftUI

/// Welcome (`app/(onboarding)/index.tsx`): a wall of covers in three columns (the outer two drift
/// upwards; still with Reduce Motion), then the pitch, "Build my backlog" and "Skip for now" on
/// an opaque panel so the text never sits on artwork.
struct OnboardingWelcomeStep: View {
    let onStart: () -> Void
    let onSkip: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            OnboardingCoverWall()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .overlay(alignment: .bottom) {
                    LinearGradient(colors: [JLColor.background.opacity(0), JLColor.background], startPoint: .top, endPoint: .bottom)
                        .frame(height: 120)
                }
                .clipped()
                .accessibilityHidden(true)
            panel
        }
        .background(JLColor.background)
    }

    private var panel: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: JLSpacing.medium) {
                Text(verbatim: "JOYLOGUE")
                    .font(JLFont.caption.weight(.bold))
                    .foregroundStyle(JLColor.accent)
                    .accessibilityHidden(true)
                Text("Never lose your next game.")
                    .font(JLFont.hero)
                    .foregroundStyle(JLColor.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Text("Save games the moment you find them. Play, finish and rate them.")
                    .font(JLFont.body)
                    .jlSecondaryText()
                VStack(spacing: JLSpacing.xSmall) {
                    Button(action: onStart) {
                        Text("Build my backlog").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.jlPrimary)
                    .accessibilityLabel(Text("Start using Joylogue"))
                    .accessibilityHint(Text("Opens platform selection"))
                    .accessibilityIdentifier(A11yID.Onboarding.start)
                    Button("Skip for now", action: onSkip)
                        .buttonStyle(.jlSecondary)
                        .accessibilityHint(Text("Finishes setup; you can change everything later in Settings"))
                        .accessibilityIdentifier(A11yID.Onboarding.skip)
                }
            }
            .padding(JLSpacing.large)
            .frame(maxWidth: JLLayout.maxContentWidth)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .fixedSize(horizontal: false, vertical: true)
        .background(JLColor.background)
    }
}

/// Three columns of five covers, tilted slightly. Columns 1 and 3 drift upwards in a loop
/// (28 s and 34 s per cycle); the middle one stays still. Decorative and hidden from VoiceOver.
struct OnboardingCoverWall: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var columns: [[Game]] {
        let games = PreviewFixtures.demoBacklog().map(\.game)
        let padded = games + games
        return (0..<3).map { column in Array(padded[(column * 5)..<(column * 5 + 5)]) }
    }

    var body: some View {
        GeometryReader { proxy in
            let columnWidth = (proxy.size.width + 40 - JLSpacing.xSmall * 2) / 3
            TimelineView(.animation(paused: reduceMotion)) { context in
                HStack(alignment: .top, spacing: JLSpacing.xSmall) {
                    ForEach(Array(columns.enumerated()), id: \.offset) { index, games in
                        CoverColumn(
                            games: games,
                            width: columnWidth,
                            period: index == 1 || reduceMotion ? nil : 28 + Double(index) * 3,
                            date: context.date
                        )
                    }
                }
                .frame(width: proxy.size.width + 40, height: proxy.size.height, alignment: .top)
                .offset(x: -20)
                .rotationEffect(.degrees(-2))
                .scaleEffect(1.05)
            }
        }
        .clipped()
        .overlay(JLColor.coverScrim.opacity(0.3))
    }
}

/// One column, repeated twice so it can loop seamlessly.
private struct CoverColumn: View {
    let games: [Game]
    let width: CGFloat
    /// Seconds per cycle, or `nil` for a still column.
    let period: Double?
    let date: Date

    @State private var setHeight: CGFloat = 0

    var body: some View {
        VStack(spacing: JLSpacing.xSmall) {
            covers
                .onGeometryChange(for: CGFloat.self) { $0.size.height + JLSpacing.xSmall } action: { setHeight = $0 }
            if period != nil { covers }
        }
        // Covers keep their width and the column overflows (clipped by the wall) instead of
        // shrinking to fit the height.
        .fixedSize(horizontal: false, vertical: true)
        .offset(y: offset)
        .frame(width: width, alignment: .top)
    }

    private var covers: some View {
        VStack(spacing: JLSpacing.xSmall) {
            ForEach(games) { game in
                GameCoverView(title: game.name, url: game.coverURL, cornerRadius: JLRadius.medium)
                    .frame(width: width)
            }
        }
    }

    private var offset: CGFloat {
        guard let period, setHeight > 0 else { return 0 }
        let progress = date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: period) / period
        return -setHeight * progress
    }
}
