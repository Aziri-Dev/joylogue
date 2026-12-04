import SwiftUI

/// A status as SF Symbol + label in a capsule (plan §3.4). Never color alone.
struct StatusPill: View {
    let status: BacklogStatus

    var body: some View {
        Label {
            Text(status.label)
        } icon: {
            Image(systemName: status.systemImage)
        }
        .font(JLFont.caption.weight(.semibold))
        .foregroundStyle(JLColor.textPrimary)
        .padding(.horizontal, JLSpacing.xSmall + JLSpacing.xxSmall)
        .padding(.vertical, JLSpacing.xxSmall + 2)
        .background(JLColor.surfaceElevated, in: .capsule)
        .overlay(Capsule().strokeBorder(JLColor.hairline, lineWidth: 1))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Status: \(Text(status.label))"))
    }
}

#Preview("All statuses") {
    VStack(alignment: .leading) {
        ForEach(BacklogStatus.allCases) { StatusPill(status: $0) }
    }
    .padding()
    .background(JLColor.background)
}
