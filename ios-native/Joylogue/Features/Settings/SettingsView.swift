import StoreKit
import SwiftUI
import UIKit

/// Settings (plan §1.3 #26): preferred platforms, appearance, language (system Settings), Rate
/// the app, Send feedback, Show tips again, Reset demo data and the version.
struct SettingsView<ViewModel: SettingsViewModel>: View {
    @State private var viewModel: ViewModel
    @State private var isConfirmingReset = false
    @State private var unavailableLink: UnavailableLink?
    @Environment(\.openURL) private var openURL
    @Environment(\.requestReview) private var requestReview
    @Environment(\.recordShare) private var recordShare

    /// A link the system couldn't open (no mail account, …), with the fallback message.
    private enum UnavailableLink: Identifiable {
        case email, settings
        var id: Self { self }
    }

    init(viewModel: ViewModel) {
        self.viewModel = viewModel
    }

    var body: some View {
        List {
            platformsSection
            appearanceSection
            Section {
                row("Language · \(viewModel.languageName)", systemImage: "globe", trailing: "arrow.up.forward.app", id: A11yID.Settings.language) {
                    open(URL(string: UIApplication.openSettingsURLString), fallback: .settings)
                }
                .accessibilityHint(Text("Opens the Settings app"))
            } header: {
                header("Language")
            }
            Section {
                row("Rate the app", systemImage: "star", id: A11yID.Settings.rate) { requestReview() }
                row("Send feedback", systemImage: "envelope", trailing: "arrow.up.forward.app", id: A11yID.Settings.feedback) {
                    open(viewModel.feedbackURL, fallback: .email)
                }
                .accessibilityHint(Text("Opens Mail with the app version and device filled in"))
            } header: {
                header("Support")
            }
            shareSection
            Section {
                row("Show tips again", systemImage: "lightbulb", id: A11yID.Settings.showTips) { viewModel.showTipsAgain() }
                Button(role: .destructive) {
                    isConfirmingReset = true
                } label: {
                    rowLabel("Reset demo data", systemImage: "arrow.counterclockwise", color: JLColor.danger)
                }
                .disabled(viewModel.isResetting)
                .accessibilityIdentifier(A11yID.Settings.reset)
            } header: {
                header("Demo")
            } footer: {
                Text("Reset demo data replaces your backlog with the 12 sample games.")
                    .font(JLFont.caption)
                    .jlSecondaryText()
            }
            Section {
                Text("Joylogue \(viewModel.version)")
                    .font(JLFont.callout)
                    .foregroundStyle(JLColor.textPrimary)
                    .accessibilityIdentifier(A11yID.Settings.version)
                    .listRowBackground(JLColor.surface)
            } header: {
                header("About")
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(JLColor.background)
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
        .hapticFeedback(viewModel.haptic)
        .confirmationDialog(Text("Reset demo data?"), isPresented: $isConfirmingReset, titleVisibility: .visible) {
            Button("Reset demo data", role: .destructive) {
                Task { await viewModel.resetDemoData() }
            }
            .accessibilityIdentifier(A11yID.Settings.confirmReset)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Your backlog will be replaced with the 12 sample games.")
        }
        .alert(item: $unavailableLink) { link in
            switch link {
            case .email:
                Alert(title: Text("Email unavailable"), message: Text("Contact us at \(SettingsViewModelImpl.feedbackAddress)."))
            case .settings:
                Alert(title: Text("Settings unavailable"), message: Text("Open your device settings to change Joylogue’s language."))
            }
        }
        .task { await viewModel.prepareShareCards() }
        .accessibilityIdentifier(A11yID.Settings.screen)
    }

    /// "Share Playing now" and "Share Top rated" as list cards; lists without games are left out.
    private var shareSection: some View {
        Section {
            ForEach(ShareList.settingsLists) { list in
                if let card = viewModel.shareCards[list] {
                    ShareLink(
                        item: card,
                        subject: Text(verbatim: card.title),
                        message: Text(verbatim: card.message),
                        preview: SharePreview(Text(verbatim: card.title), image: card.previewImage)
                    ) {
                        HStack {
                            rowLabel("Share \(String(localized: list.title))", systemImage: list.systemImage, color: JLColor.textPrimary)
                            Image(systemName: "square.and.arrow.up")
                                .font(JLFont.caption)
                                .foregroundStyle(JLColor.textSecondary)
                                .accessibilityHidden(true)
                        }
                    }
                    .buttonStyle(.plain)
                    .simultaneousGesture(TapGesture().onEnded { recordShare() })
                    .listRowBackground(JLColor.surface)
                    .accessibilityHint(Text("Opens the system share sheet"))
                    .accessibilityIdentifier(A11yID.Settings.share(list))
                }
            }
            if viewModel.shareCards.isEmpty {
                Text("Start playing or rate a game to share your lists.")
                    .font(JLFont.callout)
                    .jlSecondaryText()
                    .listRowBackground(JLColor.surface)
            }
        } header: {
            header("Share")
        } footer: {
            Text("Shares an image of the list with a link that opens it in Joylogue.")
                .font(JLFont.caption)
                .jlSecondaryText()
        }
    }

    private var platformsSection: some View {
        Section {
            ForEach(PlatformPreference.allCases) { platform in
                choiceRow(
                    Text(platform.label),
                    systemImage: platform.systemImage,
                    isSelected: viewModel.selectedPlatforms.contains(platform),
                    id: A11yID.Settings.platform(platform)
                ) { viewModel.toggle(platform) }
            }
        } header: {
            header("Preferred platforms")
        } footer: {
            Text("Tonight's Pick, search and the rails rank games for these platforms first.")
                .font(JLFont.caption)
                .jlSecondaryText()
        }
    }

    private var appearanceSection: some View {
        Section {
            ForEach(AppearancePreference.allCases) { option in
                choiceRow(
                    Text(option.label),
                    systemImage: option.systemImage,
                    isSelected: viewModel.appearance == option,
                    id: A11yID.Settings.appearance(option)
                ) { viewModel.setAppearance(option) }
            }
        } header: {
            header("Appearance")
        }
    }

    private func header(_ title: LocalizedStringResource) -> some View {
        Text(title)
            .font(JLFont.callout.weight(.semibold))
            .foregroundStyle(JLColor.textPrimary)
            .textCase(nil)
            .accessibilityAddTraits(.isHeader)
    }

    /// A selectable row: icon, label and a checkmark when selected (never color alone).
    private func choiceRow(_ label: Text, systemImage: String, isSelected: Bool, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: JLSpacing.medium) {
                Image(systemName: systemImage)
                    .foregroundStyle(JLColor.accent)
                    .frame(minWidth: 24)
                    .accessibilityHidden(true)
                label
                    .foregroundStyle(JLColor.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(isSelected ? JLColor.accent : JLColor.controlBorder)
                    .accessibilityHidden(true)
            }
            .font(JLFont.callout)
            .frame(minHeight: JLLayout.minTouchTarget)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .listRowBackground(JLColor.surface)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier(id)
    }

    private func row(_ title: LocalizedStringResource, systemImage: String, trailing: String? = nil, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                rowLabel(title, systemImage: systemImage, color: JLColor.textPrimary)
                if let trailing {
                    Image(systemName: trailing)
                        .font(JLFont.caption)
                        .foregroundStyle(JLColor.textSecondary)
                        .accessibilityHidden(true)
                }
            }
        }
        .buttonStyle(.plain)
        .listRowBackground(JLColor.surface)
        .accessibilityIdentifier(id)
    }

    private func rowLabel(_ title: LocalizedStringResource, systemImage: String, color: Color) -> some View {
        HStack(spacing: JLSpacing.medium) {
            Image(systemName: systemImage)
                .foregroundStyle(color == JLColor.textPrimary ? JLColor.accent : color)
                .frame(minWidth: 24)
                .accessibilityHidden(true)
            Text(title)
                .foregroundStyle(color)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .font(JLFont.callout)
        .frame(minHeight: JLLayout.minTouchTarget)
        .contentShape(.rect)
        .listRowBackground(JLColor.surface)
    }

    private func open(_ url: URL?, fallback: UnavailableLink) {
        guard let url else {
            unavailableLink = fallback
            return
        }
        openURL(url) { accepted in
            if !accepted { unavailableLink = fallback }
        }
    }
}

extension AppearancePreference {
    var systemImage: String {
        switch self {
        case .dark: "moon"
        case .system: "circle.lefthalf.filled"
        case .light: "sun.max"
        }
    }
}

// Settings reads and writes local preferences only, so it has no loading, empty or error
// state; "empty" is the state with no platform chosen.
#Preview("Filled") {
    NavigationStack { SettingsView(viewModel: SettingsViewModelPreview()) }
        .preferredColorScheme(.dark)
}

#Preview("Empty, light") {
    NavigationStack { SettingsView(viewModel: SettingsViewModelPreview(selectedPlatforms: [], appearance: .light)) }
        .preferredColorScheme(.light)
}

#Preview("AX5") {
    NavigationStack { SettingsView(viewModel: SettingsViewModelPreview()) }
        .dynamicTypeSize(.accessibility5)
}
