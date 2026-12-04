import SwiftUI

/// Which screenshot the full-screen viewer opens at.
struct ScreenshotSelection: Identifiable, Hashable {
    let index: Int
    var id: Int { index }
}

/// Full-screen screenshots (plan §1.2 #23): swipe between them, pinch or double-tap to zoom,
/// drag to pan while zoomed. Every gesture has a tap alternative: Previous / Next buttons for
/// paging, double-tap and the VoiceOver zoom action for zooming, and a Close button.
struct ScreenshotViewer: View {
    let screenshots: [URL]
    let gameName: String

    @State private var selection: Int
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(screenshots: [URL], gameName: String, startIndex: Int) {
        self.screenshots = screenshots
        self.gameName = gameName
        selection = startIndex
    }

    var body: some View {
        TabView(selection: $selection) {
            ForEach(Array(screenshots.enumerated()), id: \.offset) { index, url in
                ZoomableScreenshot(url: url, label: Text("Screenshot \(index + 1) of \(screenshots.count)"))
                    .tag(index)
            }
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        .background(JLColor.background)
        .safeAreaInset(edge: .top) { topBar }
        .safeAreaInset(edge: .bottom) { pager }
        .animation(reduceMotion ? nil : .snappy(duration: 0.25), value: selection)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(A11yID.ScreenshotViewer.screen)
    }

    private var topBar: some View {
        HStack {
            Text(verbatim: gameName)
                .font(JLFont.callout.weight(.semibold))
                .foregroundStyle(JLColor.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button { dismiss() } label: {
                Label("Close", systemImage: "xmark")
            }
            .buttonStyle(.jlPrimary)
            .accessibilityIdentifier(A11yID.ScreenshotViewer.close)
        }
        .padding(.horizontal, JLSpacing.medium)
        .padding(.vertical, JLSpacing.xSmall)
    }

    private var pager: some View {
        HStack(spacing: JLSpacing.medium) {
            pageButton("Previous screenshot", systemImage: "chevron.left", isEnabled: selection > 0, id: A11yID.ScreenshotViewer.previous) {
                selection -= 1
            }
            Text("\(selection + 1) of \(screenshots.count)")
                .font(JLFont.callout)
                .monospacedDigit()
                .foregroundStyle(JLColor.textPrimary)
                .frame(maxWidth: .infinity)
                .accessibilityIdentifier(A11yID.ScreenshotViewer.position)
            pageButton("Next screenshot", systemImage: "chevron.right", isEnabled: selection < screenshots.count - 1, id: A11yID.ScreenshotViewer.next) {
                selection += 1
            }
        }
        .padding(.horizontal, JLSpacing.medium)
        .padding(.vertical, JLSpacing.xSmall)
    }

    private func pageButton(_ title: LocalizedStringResource, systemImage: String, isEnabled: Bool, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label { Text(title) } icon: { Image(systemName: systemImage) }
                .labelStyle(.iconOnly)
        }
        .buttonStyle(.jlPrimary)
        .disabled(!isEnabled)
        .accessibilityIdentifier(id)
    }
}

/// One screenshot that zooms with a pinch (1×–4×) or a double tap (1× ↔ 2.5×) and pans while
/// zoomed. Zoom resets when it leaves the screen.
private struct ZoomableScreenshot: View {
    let url: URL
    let label: Text

    @State private var scale: CGFloat = 1
    @State private var committedScale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var committedOffset: CGSize = .zero
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let range: ClosedRange<CGFloat> = 1...4

    var body: some View {
        CachedAsyncImage(url: IGDBImage.url(url, size: .hd1080)) { image in
            image.resizable().scaledToFit()
        } placeholder: {
            ZStack {
                JLColor.surfaceElevated
                Image(systemName: "photo")
                    .font(JLFont.hero)
                    .foregroundStyle(JLColor.textSecondary)
            }
            .aspectRatio(16 / 9, contentMode: .fit)
        }
        .scaleEffect(scale)
        .offset(offset)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(.rect)
        .gesture(magnify)
        .simultaneousGesture(pan, isEnabled: scale > 1)
        .onTapGesture(count: 2) { setScale(scale > 1 ? 1 : 2.5) }
        .onDisappear { setScale(1, animated: false) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityAddTraits(.isImage)
        .accessibilityValue(Text("Zoom \(Int((scale * 100).rounded())) percent"))
        .accessibilityZoomAction { action in
            switch action.direction {
            case .zoomIn: setScale(scale + 1)
            case .zoomOut: setScale(scale - 1)
            @unknown default: break
            }
        }
    }

    private var magnify: some Gesture {
        MagnifyGesture()
            .onChanged { value in
                scale = min(max(committedScale * value.magnification, Self.range.lowerBound), Self.range.upperBound)
            }
            .onEnded { _ in
                committedScale = scale
                if scale == 1 { resetOffset() }
            }
    }

    private var pan: some Gesture {
        DragGesture()
            .onChanged { value in
                offset = CGSize(width: committedOffset.width + value.translation.width, height: committedOffset.height + value.translation.height)
            }
            .onEnded { _ in committedOffset = offset }
    }

    private func setScale(_ value: CGFloat, animated: Bool = true) {
        let clamped = min(max(value, Self.range.lowerBound), Self.range.upperBound)
        withAnimation(animated && !reduceMotion ? .snappy(duration: 0.25) : nil) {
            scale = clamped
            committedScale = clamped
            if clamped == 1 { resetOffset() }
        }
    }

    private func resetOffset() {
        offset = .zero
        committedOffset = .zero
    }
}

#Preview("Viewer") {
    ScreenshotViewer(screenshots: PreviewFixtures.hadesDetail.screenshots, gameName: "Hades", startIndex: 1)
        .environment(\.imagePipeline, .disabled)
}

#Preview("Viewer, AX5, light") {
    ScreenshotViewer(screenshots: PreviewFixtures.hadesDetail.screenshots, gameName: "Hades", startIndex: 0)
        .environment(\.imagePipeline, .disabled)
        .dynamicTypeSize(.accessibility5)
        .preferredColorScheme(.light)
}
