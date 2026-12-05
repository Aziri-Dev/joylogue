import SwiftUI

/// A status as SF Symbol + label in a capsule (plan §3.4). Never color alone.
/// At accessibility sizes the icon sits above the label in a rounded rectangle, so a status word
/// isn't broken. (Rows with flexible text beside the pill give it `layoutPriority` instead.)
struct StatusPill: View {
    let status: BacklogStatus

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let isLarge = dynamicTypeSize.isAccessibilitySize
        let shape = RoundedRectangle(cornerRadius: isLarge ? JLRadius.medium : 100, style: .continuous)
        Group {
            if isLarge {
                VStack(alignment: .leading, spacing: JLSpacing.xxSmall) {
                    Image(systemName: status.systemImage)
                    Text(status.label)
                }
            } else {
                Label {
                    Text(status.label)
                } icon: {
                    Image(systemName: status.systemImage)
                }
            }
        }
        .font(JLFont.caption.weight(.semibold))
        .foregroundStyle(JLColor.textPrimary)
        .padding(.horizontal, JLSpacing.xSmall + JLSpacing.xxSmall)
        .padding(.vertical, JLSpacing.xxSmall + 2)
        .background(JLColor.surfaceElevated, in: shape)
        .overlay(shape.strokeBorder(JLColor.hairline, lineWidth: 1))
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

#Preview("AX5") {
    VStack(alignment: .leading) {
        ForEach(BacklogStatus.allCases) { StatusPill(status: $0) }
    }
    .padding()
    .background(JLColor.background)
    .dynamicTypeSize(.accessibility5)
}
