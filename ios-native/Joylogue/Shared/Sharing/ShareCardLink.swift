import SwiftUI

/// The toolbar share button for a rendered card: `ShareLink` with the card image, its text (with
/// the deep link) and a preview in the share sheet.
struct ShareCardLink: View {
    let card: ShareCard
    /// VoiceOver label ("Share game card").
    let label: LocalizedStringResource
    @Environment(\.badgeCenter) private var badgeCenter

    var body: some View {
        ShareLink(
            item: card.recordingShares(with: badgeCenter),
            subject: Text(verbatim: card.title),
            message: Text(verbatim: card.message),
            preview: SharePreview(Text(verbatim: card.title), image: card.previewImage)
        ) {
            Label {
                Text(label)
            } icon: {
                Image(systemName: "square.and.arrow.up")
            }
        }
        .accessibilityHint(Text("Opens the system share sheet"))
    }
}

extension EnvironmentValues {
    /// Records shared cards for "Spread the Word" (`BadgeCenter.recordShare`). A class reference,
    /// so the entry compares by identity (a stored closure would invalidate on every update).
    @Entry var badgeCenter: BadgeCenter?
}
