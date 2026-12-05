import SwiftUI

/// A 360° progress ring that starts at 12 o'clock (plan §3.4): stroke 10, `accent` while in
/// progress, `success` plus a checkmark and "Completed" at 100 %.
///
/// Drag around the ring to scrub; the value is committed when the finger lifts. VoiceOver reads
/// "Game progress, 51 percent" and adjusts by 5; the `Stepper` under it is the tap alternative.
/// Haptics: `.alignment` at 25/50/75/100 and `.selection` every 10 % while scrubbing.
struct ProgressArcControl: View {
    let value: Int
    var isEnabled = true
    let onCommit: (Int) -> Void

    static let lineWidth: CGFloat = 10
    /// How far from the ring a touch still grabs it.
    private static let hitSlop: CGFloat = 44

    @State private var draft: Int?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var displayed: Int { draft ?? value }
    private var isComplete: Bool { displayed >= 100 }

    var body: some View {
        VStack(spacing: JLSpacing.medium) {
            ring
            // Below the ring, not inside it, so it never wraps at large text sizes.
            if isComplete {
                Label {
                    Text("Completed")
                } icon: {
                    // Not "Selected" (the symbol's automatic label): the text says it.
                    Image(systemName: "checkmark.circle.fill").accessibilityHidden(true)
                }
                    .font(JLFont.callout)
                    .foregroundStyle(JLColor.success)
            }
        }
        .sensoryFeedback(trigger: displayed) { old, new in
            Self.feedback(from: old, to: new)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Game progress"))
        .accessibilityValue(Text("\(displayed) percent"))
        .accessibilityAdjustableAction { direction in
            guard isEnabled else { return }
            switch direction {
            case .increment: onCommit(min(100, value + 5))
            case .decrement: onCommit(max(0, value - 5))
            @unknown default: break
            }
        }
        .accessibilityIdentifier(A11yID.Progress.arc)
    }

    private var ring: some View {
        GeometryReader { proxy in
            let size = min(proxy.size.width, proxy.size.height)
            let radius = (size - Self.lineWidth) / 2 - JLSpacing.medium
            ZStack {
                Circle()
                    .stroke(JLColor.surfaceElevated, lineWidth: Self.lineWidth)
                    .frame(width: radius * 2, height: radius * 2)
                Circle()
                    .trim(from: 0, to: Double(displayed) / 100)
                    .stroke(isComplete ? JLColor.success : JLColor.accent,
                            style: StrokeStyle(lineWidth: Self.lineWidth, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .frame(width: radius * 2, height: radius * 2)
                thumb(radius: radius)
                centerLabel
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .contentShape(.rect)
            .gesture(scrub(center: CGPoint(x: proxy.size.width / 2, y: proxy.size.height / 2), radius: radius), isEnabled: isEnabled)
        }
        .aspectRatio(1, contentMode: .fit)
        .animation(reduceMotion || draft != nil ? nil : JLMotion.quick, value: value)
    }

    private func thumb(radius: CGFloat) -> some View {
        let angle = Angle.degrees(Double(displayed) / 100 * 360 - 90)
        return Circle()
            .fill(JLColor.textPrimary)
            .frame(width: Self.lineWidth * 2.4, height: Self.lineWidth * 2.4)
            .overlay(Circle().fill(isComplete ? JLColor.success : JLColor.accent).padding(Self.lineWidth * 0.5))
            .offset(x: cos(angle.radians) * radius, y: sin(angle.radians) * radius)
    }

    private var centerLabel: some View {
        Text(displayed, format: .percent.scale(1))
            .jlMetricFont()
            .monospacedDigit()
            .foregroundStyle(JLColor.textPrimary)
            .minimumScaleFactor(0.5)
            .lineLimit(1)
            .padding(JLSpacing.xLarge)
    }

    private func scrub(center: CGPoint, radius: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { gesture in
                let dx = gesture.location.x - center.x
                let dy = gesture.location.y - center.y
                if draft == nil {
                    // Only grab when the touch starts on (or near) the ring.
                    let distance = hypot(dx, dy)
                    guard abs(distance - radius) <= Self.hitSlop else { return }
                }
                draft = Self.percent(dx: dx, dy: dy, previous: draft ?? value)
            }
            .onEnded { _ in
                guard let draft else { return }
                self.draft = nil
                if draft != value { onCommit(draft) }
            }
    }

    /// Clockwise angle from 12 o'clock as a whole percentage. Crossing the top doesn't wrap:
    /// dragging past 100 stays at 100 and dragging back past 0 stays at 0.
    static func percent(dx: CGFloat, dy: CGFloat, previous: Int) -> Int {
        var angle = atan2(dx, -dy)
        if angle < 0 { angle += 2 * .pi }
        let next = Int((angle / (2 * .pi) * 100).rounded())
        if previous >= 75, next <= 25 { return 100 }
        if previous <= 25, next >= 75 { return 0 }
        return min(100, max(0, next))
    }

    /// `.alignment` when crossing 25/50/75/100 (or reaching 0), `.selection` on every 10 %.
    static func feedback(from old: Int, to new: Int) -> SensoryFeedback? {
        guard old != new else { return nil }
        let low = min(old, new), high = max(old, new)
        if [0, 25, 50, 75, 100].contains(where: { $0 > low && $0 <= high || ($0 == new && $0 == 0) }) {
            return .alignment
        }
        if old / 10 != new / 10 { return .selection }
        return nil
    }
}

#Preview("51 %") {
    ProgressArcControl(value: 51) { _ in }
        .frame(width: 320)
        .padding()
        .background(JLColor.background)
}

#Preview("Completed, light") {
    ProgressArcControl(value: 100) { _ in }
        .frame(width: 320)
        .padding()
        .background(JLColor.background)
        .preferredColorScheme(.light)
}
