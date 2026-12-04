import SwiftUI

/// The status `Menu { Picker }` (plan §3.4): five options with a check on the current one.
/// Labelled "Status" with the current status as its value.
struct StatusMenuButton: View {
    let status: BacklogStatus
    var isDisabled = false
    let onSelect: @MainActor (BacklogStatus) -> Void

    var body: some View {
        Menu {
            Picker(selection: Binding(get: { status }, set: { onSelect($0) })) {
                ForEach(BacklogStatus.allCases) { option in
                    Label {
                        Text(option.label)
                    } icon: {
                        Image(systemName: option.systemImage)
                    }
                    .tag(option)
                }
            } label: {
                Text("Update status")
            }
            .pickerStyle(.inline)
        } label: {
            Label {
                Text(status.label)
            } icon: {
                Image(systemName: status.systemImage)
            }
            .frame(maxWidth: .infinity)
        }
        .menuStyle(.button)
        .buttonStyle(.jlPrimary)
        .disabled(isDisabled)
        .accessibilityLabel(Text("Status"))
        .accessibilityValue(Text(status.label))
        .accessibilityIdentifier(A11yID.GameDetail.statusMenu)
    }
}
