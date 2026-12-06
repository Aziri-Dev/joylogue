import SwiftUI
import TipKit

/// Tonight's Pick (`components/tonights-pick.tsx`): a blurred backdrop, the cover (zooms into
/// detail), the title, "first platform · ~N h", and Start playing + Shuffle in a
/// `GlassEffectContainer`. Start playing is the opaque `.jlPrimary` pill (AGENTS.md); Shuffle is a
/// glass circle. Without a pick it shows "Build your queue" with "Add a game".
struct TonightsPickView: View {
    let pick: TonightsPick?
    let isStarting: Bool
    let namespace: Namespace.ID?
    let onOpen: (Game) -> Void
    let onStart: () -> Void
    let onShuffle: () -> Void
    let onAdd: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.showsPopoverTips) private var showsPopoverTips
    private let shuffleTip = ShuffleTip()

    var body: some View {
        Group {
            if let pick {
                content(pick)
            } else {
                emptyCard
            }
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Pick

    private func content(_ pick: TonightsPick) -> some View {
        VStack(spacing: JLSpacing.medium) {
            Text("Tonight's Pick")
                .font(JLFont.callout.weight(.bold))
                .foregroundStyle(JLColor.accent)
                .accessibilityAddTraits(.isHeader)
            cover(pick.game)
            VStack(spacing: JLSpacing.xxSmall) {
                Text(pick.game.name)
                    .font(JLFont.hero)
                    .foregroundStyle(JLColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .accessibilityIdentifier(A11yID.Home.pickTitle)
                    .contentTransition(.opacity)
                if let metadata = metadata(pick) {
                    metadata
                        .font(JLFont.callout)
                        .jlSecondaryText()
                        .multilineTextAlignment(.center)
                }
            }
            actions(pick)
        }
        .padding(.horizontal, JLSpacing.medium)
        .padding(.top, JLSpacing.xSmall)
        .padding(.bottom, JLSpacing.large)
        .frame(maxWidth: .infinity)
        .background { CoverBackdrop(coverURL: pick.game.coverURL, extendsUnderTopBar: true) }
        .animation(JLMotion.standard(reduceMotion: reduceMotion), value: pick.game.id)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(A11yID.Home.pick)
    }

    @ViewBuilder
    private func cover(_ game: Game) -> some View {
        let cover = GameCoverView(title: game.name, url: game.coverURL, cornerRadius: JLRadius.coverMax)
            .containerRelativeFrame(.horizontal) { width, _ in
                // Plan §3.2: clamp(w·0.62, 220, 252); smaller at accessibility sizes.
                dynamicTypeSize.isAccessibilitySize ? min(max(width * 0.4, 120), 180) : min(max(width * 0.62, 220), 252)
            }
        Button { onOpen(game) } label: {
            if let namespace {
                cover.matchedTransitionSource(id: game.id, in: namespace)
            } else {
                cover
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("View \(game.name)"))
        .accessibilityIdentifier(A11yID.Home.pickCover)
    }

    /// "PlayStation 5 · ~12h", or the first genre when the playtime is unknown.
    private func metadata(_ pick: TonightsPick) -> Text? {
        let platform = pick.game.platforms.first
        let second: Text? = pick.approximateHours.map { Text("~\($0) h") } ?? pick.game.genres.first.map { Text(verbatim: $0) }
        switch (platform, second) {
        case let (platform?, second?): return Text("\(platform) · \(second)")
        case let (platform?, nil): return Text(verbatim: platform)
        case let (nil, second?): return second
        case (nil, nil): return nil
        }
    }

    /// Start playing and Shuffle share a glass container; stacked at accessibility sizes.
    private func actions(_ pick: TonightsPick) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: JLSpacing.xSmall))
            : AnyLayout(HStackLayout(spacing: JLSpacing.xSmall))
        return GlassEffectContainer(spacing: JLSpacing.xSmall) {
            layout {
                Button(action: onStart) {
                    Group {
                        if isStarting {
                            ProgressView()
                        } else {
                            Label("Start playing", systemImage: "play.fill")
                        }
                    }
                    .frame(maxWidth: dynamicTypeSize.isAccessibilitySize ? .infinity : nil)
                }
                .buttonStyle(.jlPrimary)
                .disabled(isStarting)
                .accessibilityLabel(Text("Start playing \(pick.game.name)"))
                .accessibilityIdentifier(A11yID.Home.startPlaying)

                if pick.canShuffle {
                    Button {
                        shuffleTip.invalidate(reason: .actionPerformed)
                        onShuffle()
                    } label: {
                        Label("Choose another game", systemImage: "shuffle")
                            .labelStyle(.iconOnly)
                            .font(JLFont.body.weight(.semibold))
                            .foregroundStyle(JLColor.textPrimary)
                            .frame(minWidth: JLLayout.minTouchTarget, minHeight: JLLayout.minTouchTarget)
                            .contentShape(.circle)
                            .glassEffect(.regular.interactive(), in: .circle)
                    }
                    .buttonStyle(.plain)
                    .disabled(isStarting)
                    .accessibilityHint(Text("Chooses another game from your backlog"))
                    .accessibilityIdentifier(A11yID.Home.shuffle)
                    .jlPopoverTip(shuffleTip, isShown: showsPopoverTips)
                }
            }
        }
    }

    // MARK: - Empty

    /// No want-to-play games yet: a real empty state with one action.
    private var emptyCard: some View {
        VStack(spacing: JLSpacing.medium) {
            Image(systemName: "rectangle.stack.badge.plus")
                .font(JLFont.hero)
                .foregroundStyle(JLColor.accent)
                .accessibilityHidden(true)
            VStack(spacing: JLSpacing.xxSmall) {
                Text("YOUR NEXT SAVE")
                    .font(JLFont.caption.weight(.bold))
                    .foregroundStyle(JLColor.accent)
                Text("Build your queue")
                    .font(JLFont.title)
                    .foregroundStyle(JLColor.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Text("Save a game you want to play and it can become tonight's pick.")
                    .font(JLFont.body)
                    .jlSecondaryText()
            }
            .multilineTextAlignment(.center)
            Button(action: onAdd) {
                Label("Add a game", systemImage: "plus")
            }
            .buttonStyle(.jlPrimary)
            .accessibilityIdentifier(A11yID.Home.searchButton)
        }
        .padding(JLSpacing.large)
        .frame(maxWidth: .infinity)
        .background(JLColor.surface, in: .rect(cornerRadius: JLRadius.large, style: .continuous))
        .padding(.horizontal, JLSpacing.medium)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(A11yID.Home.emptyState)
    }
}
