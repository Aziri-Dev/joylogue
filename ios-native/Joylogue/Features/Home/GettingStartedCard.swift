import SwiftUI

/// "Get started" (`components/getting-started.tsx`): save your first game, pick what you're
/// playing. Done steps show a checkmark and a strikethrough (never color alone) and can't be
/// tapped; "Hide" dismisses the card for good. The social "Find a friend" step is cut.
struct GettingStartedCard: View {
    let progress: GettingStartedProgress
    let onSaveGame: () -> Void
    let onPickGame: () -> Void
    let onHide: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: JLSpacing.xSmall) {
            header
            VStack(spacing: 0) {
                step(0, title: "Save your first game", isDone: progress.hasSavedGame, action: onSaveGame)
                Divider().overlay(JLColor.hairline)
                step(1, title: "Pick what you’re playing", isDone: progress.hasPickedGame, action: onPickGame)
            }
            .padding(.horizontal, JLSpacing.medium)
            .background(JLColor.surface, in: .rect(cornerRadius: JLRadius.large, style: .continuous))
        }
        .padding(.horizontal, JLSpacing.medium)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(A11yID.Home.gettingStarted)
    }

    private var header: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout(alignment: .center))
        return layout {
            Text("Get started")
                .font(JLFont.title)
                .foregroundStyle(JLColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
            if !dynamicTypeSize.isAccessibilitySize { Spacer() }
            Button("Hide", action: onHide)
                .buttonStyle(.jlSecondary)
                .accessibilityLabel(Text("Hide the checklist"))
                .accessibilityIdentifier(A11yID.Home.gettingStartedHide)
        }
    }

    private func step(_ index: Int, title: LocalizedStringResource, isDone: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: JLSpacing.medium) {
                Image(systemName: isDone ? "checkmark.circle.fill" : "circle")
                    .font(JLFont.railHeading)
                    .foregroundStyle(isDone ? JLColor.success : JLColor.controlBorder)
                    .accessibilityHidden(true)
                Text(title)
                    .font(JLFont.body.weight(.semibold))
                    .strikethrough(isDone)
                    .foregroundStyle(isDone ? JLColor.textSecondary : JLColor.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if !isDone {
                    Image(systemName: "chevron.right")
                        .font(JLFont.callout.weight(.semibold))
                        .foregroundStyle(JLColor.textSecondary)
                        .accessibilityHidden(true)
                }
            }
            .padding(.vertical, JLSpacing.xSmall + JLSpacing.xxSmall)
            .frame(minHeight: JLLayout.minTouchTarget)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(isDone)
        .accessibilityValue(isDone ? Text("Done") : Text("Not done"))
        .accessibilityIdentifier(A11yID.Home.gettingStartedStep(index))
    }
}

#Preview("Getting started") {
    VStack {
        GettingStartedCard(progress: GettingStartedProgress(hasSavedGame: true), onSaveGame: {}, onPickGame: {}, onHide: {})
        GettingStartedCard(progress: GettingStartedProgress(), onSaveGame: {}, onPickGame: {}, onHide: {})
            .dynamicTypeSize(.accessibility5)
    }
    .background(JLColor.background)
}
