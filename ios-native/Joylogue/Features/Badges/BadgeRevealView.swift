import SwiftUI

/// The reveal after a new tier (`components/badge-reveal.tsx`, without the shader): the medallion
/// springs in (a fade with Reduce Motion), "Badge unlocked", the title, tier and description.
/// Announced to VoiceOver. Its actions live in the content (AGENTS.md sheet rule).
struct BadgeRevealView: View {
    let unlock: BadgeUnlock
    let onSeeAll: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isShown = false

    private var definition: BadgeDefinition { BadgeEngine.definition(unlock.badge) }

    var body: some View {
        ScrollView {
            VStack(spacing: JLSpacing.large) {
                BadgeMedallion(systemImage: definition.systemImage, tier: unlock.tier, size: 176)
                    .background { BadgeGlow(tier: unlock.tier) }
                    .scaleEffect(isShown || reduceMotion ? 1 : 0.6)
                    .opacity(isShown ? 1 : 0)
                VStack(spacing: JLSpacing.xSmall) {
                    Text("Badge unlocked")
                        .font(JLFont.callout.weight(.semibold))
                        .foregroundStyle(JLColor.accent)
                    Text(definition.title)
                        .font(JLFont.hero)
                        .foregroundStyle(JLColor.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier(A11yID.Badges.revealTitle)
                    if unlock.tier != .standard {
                        Text(unlock.tier.label)
                            .font(JLFont.callout)
                            .foregroundStyle(JLColor.textPrimary)
                    }
                    Text(definition.description)
                        .font(JLFont.body)
                        .jlSecondaryText()
                }
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

                VStack(spacing: JLSpacing.xSmall) {
                    Button {
                        dismiss()
                    } label: {
                        Text("Done").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.jlPrimary)
                    .accessibilityIdentifier(A11yID.Badges.revealDone)

                    Button("See all badges", action: onSeeAll)
                        .buttonStyle(.jlSecondary)
                        .accessibilityIdentifier(A11yID.Badges.revealSeeAll)
                }
                .frame(maxWidth: 340)
            }
            .padding(JLSpacing.large)
            .frame(maxWidth: .infinity)
        }
        .background(JLColor.background)
        // Full height: at a medium detent the dimmed screen behind it is drawn but hidden from
        // accessibility, which the audit reports as inaccessible text.
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .sensoryFeedback(.success, trigger: isShown)
        .onAppear {
            withAnimation(reduceMotion ? JLMotion.fade : JLMotion.reveal) { isShown = true }
            AccessibilityNotification.Announcement(String(localized: "Badge unlocked: \(String(localized: definition.title))")).post()
        }
        .accessibilityIdentifier(A11yID.Badges.reveal)
    }
}

#Preview("Reveal") {
    Color.clear.sheet(isPresented: .constant(true)) {
        BadgeRevealView(unlock: BadgeUnlock(badge: .rollCredits, tier: .silver), onSeeAll: {})
    }
}

#Preview("Reveal, light") {
    Color.clear.sheet(isPresented: .constant(true)) {
        BadgeRevealView(unlock: BadgeUnlock(badge: .spreadTheWord, tier: .standard), onSeeAll: {})
    }
    .preferredColorScheme(.light)
}

#Preview("Reveal, AX5") {
    Color.clear.sheet(isPresented: .constant(true)) {
        BadgeRevealView(unlock: BadgeUnlock(badge: .foundInTheWild, tier: .standard), onSeeAll: {})
    }
    .dynamicTypeSize(.accessibility5)
}
