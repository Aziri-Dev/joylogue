import SwiftUI

/// The toolbar share button for a rendered card: `ShareLink` with the card image, its text (with
/// the deep link) and a preview in the share sheet.
struct ShareCardLink: View {
    let card: ShareCard
    /// VoiceOver label ("Share game card").
    let label: LocalizedStringResource

    var body: some View {
        ShareLink(
            item: card,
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
