import SwiftUI

/// The All games shelf (`GameCaseShelfRow` in preview mode): game cases on a ledge in a sunken
/// well, scrolling case by case. Behind them the blurred cover of the case in the middle crossfades
/// to the next one while you scroll; the well's edges fade out. With Reduce Motion the backdrop
/// stays still (the first three covers, faint); with Reduce Transparency it is left out.
struct LibraryShelf: View {
    let entries: [BacklogEntry]
    let namespace: Namespace.ID?
    let onOpenGame: (Game) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @State private var width: CGFloat = 0
    @State private var scrollX: CGFloat = 0

    private static let topInset: CGFloat = 18
    private static let padding: CGFloat = 16
    private static let gap: CGFloat = 10

    /// 3¼ cases per width, so the next one peeks in.
    private var slotWidth: CGFloat { max(1, (width - Self.padding) / 3.25 - Self.gap) }
    private var coverWidth: CGFloat { max(1, floor(slotWidth - 6)) }
    private var coverHeight: CGFloat { (coverWidth * 1.5).rounded() }
    private var plateHeight: CGFloat { Self.topInset + coverHeight }

    /// Index (fractional) of the case under the middle of the shelf.
    private var center: CGFloat {
        let interval = slotWidth + Self.gap
        guard entries.count > 1, interval > 0 else { return 0 }
        let raw = (scrollX + width / 2 - Self.padding - slotWidth / 2) / interval
        return min(max(raw, 0), CGFloat(entries.count - 1))
    }

    var body: some View {
        ZStack(alignment: .top) {
            backplate
                .frame(height: plateHeight)
            ShelfLedge()
                .padding(.top, plateHeight)
            cases
        }
        .frame(height: plateHeight + ShelfLedge.height, alignment: .top)
        .frame(maxWidth: .infinity)
        .background(JLColor.background)
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 9, topTrailingRadius: 9, style: .continuous))
        .overlay {
            UnevenRoundedRectangle(topLeadingRadius: 9, topTrailingRadius: 9, style: .continuous)
                .strokeBorder(JLColor.hairline, lineWidth: 0.5)
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }

    private var cases: some View {
        ScrollView(.horizontal) {
            LazyHStack(alignment: .bottom, spacing: Self.gap) {
                ForEach(entries) { entry in
                    Button { onOpenGame(entry.game) } label: {
                        gameCase(entry)
                            .frame(width: slotWidth)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("Open \(entry.game.name)"))
                }
            }
            .scrollTargetLayout()
            .padding(.top, Self.topInset)
            .padding(.bottom, ShelfLedge.height)
        }
        .contentMargins(.horizontal, Self.padding, for: .scrollContent)
        .scrollTargetBehavior(.viewAligned)
        .scrollIndicators(.hidden)
        .onScrollGeometryChange(for: CGFloat.self) { geometry in
            geometry.contentOffset.x + geometry.contentInsets.leading
        } action: { _, offset in
            scrollX = offset
        }
    }

    @ViewBuilder
    private func gameCase(_ entry: BacklogEntry) -> some View {
        let view = GameCaseView(title: entry.game.name, url: entry.game.coverURL)
            .frame(width: coverWidth, height: coverHeight)
        if let namespace {
            view.matchedTransitionSource(id: entry.gameID, in: namespace)
        } else {
            view
        }
    }

    // MARK: - Backplate

    private var backplate: some View {
        Rectangle()
            .fill(LinearGradient(
                stops: [
                    .init(color: JLColor.background, location: 0),
                    .init(color: JLColor.surface, location: 0.75),
                    .init(color: JLColor.surfaceElevated, location: 1),
                ],
                startPoint: .top,
                endPoint: .bottom
            ))
            .overlay {
                if !reduceTransparency {
                    blurredCovers
                    LinearGradient(
                        stops: [
                            .init(color: JLColor.background.opacity(0.85), location: 0),
                            .init(color: JLColor.background.opacity(0.12), location: 0.5),
                            .init(color: JLColor.background.opacity(0.7), location: 1),
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    LinearGradient(
                        stops: [
                            .init(color: JLColor.background.opacity(0.8), location: 0),
                            .init(color: JLColor.background.opacity(0), location: 0.5),
                            .init(color: JLColor.background.opacity(0.8), location: 1),
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                }
            }
            .overlay {
                HStack(spacing: 0) {
                    LinearGradient(colors: [JLColor.background, JLColor.background.opacity(0)], startPoint: .leading, endPoint: .trailing)
                        .frame(width: 24)
                    Spacer(minLength: 0)
                    LinearGradient(colors: [JLColor.background.opacity(0), JLColor.background], startPoint: .leading, endPoint: .trailing)
                        .frame(width: 24)
                }
            }
            .overlay(alignment: .top) {
                // The well's inner shadow.
                LinearGradient(colors: [JLColor.coverScrim, JLColor.coverScrim.opacity(0)], startPoint: .top, endPoint: .bottom)
                    .frame(height: 10)
            }
            .clipped()
            .accessibilityHidden(true)
    }

    /// The covers around the middle one, each faded by its distance from the middle (only a few
    /// are drawn at a time). Reduce Motion: the first three, faint and still.
    private var blurredCovers: some View {
        let count = entries.count
        let indices: [Int] = reduceMotion
            ? Array(0..<min(3, count))
            : Array(max(0, Int(center) - 2)..<min(count, Int(center) + 4))
        return ZStack {
            ForEach(indices, id: \.self) { index in
                CachedAsyncImage(url: IGDBImage.url(entries[index].game.coverURL, size: .coverSmall)) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    Color.clear
                }
                .frame(width: width + 60, height: plateHeight + 60)
                .blur(radius: 35)
                .opacity(reduceMotion ? 0.32 : 0.65 * max(0, 1 - abs(center - CGFloat(index))))
            }
        }
    }
}
