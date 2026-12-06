import SwiftUI

/// The ledge the cases stand on: a lit top edge and a darker face with a shadow below (12 pt).
struct ShelfLedge: View {
    static let height: CGFloat = 12

    var body: some View {
        VStack(spacing: 0) {
            LinearGradient(colors: [GameCaseView.rgb(0x33383B), GameCaseView.rgb(0x24282A)], startPoint: .top, endPoint: .bottom)
                .frame(height: 4)
                .overlay(alignment: .top) {
                    Rectangle().fill(.white.opacity(0.12)).frame(height: 0.5)
                }
            LinearGradient(colors: [GameCaseView.rgb(0x2C3032), GameCaseView.rgb(0x191B1D)], startPoint: .top, endPoint: .bottom)
        }
        .frame(height: Self.height)
        .shadow(color: .black.opacity(0.45), radius: 5, y: 7)
        .accessibilityHidden(true)
    }
}
