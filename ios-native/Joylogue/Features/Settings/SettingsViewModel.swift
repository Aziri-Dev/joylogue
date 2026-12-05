import Foundation
import Observation

/// Settings (plan §1.3 #26, `app/(settings)/index.tsx` without the social, Pro and backup rows).
/// Everything is local, so there is no loading state; a failed reset shows a toast.
@MainActor
protocol SettingsViewModel: AnyObject, Observable {
    var selectedPlatforms: Set<PlatformPreference> { get }
    var appearance: AppearancePreference { get }
    /// "1.0 (1)".
    var version: String { get }
    /// The app's current language in that language ("English", "Deutsch").
    var languageName: String { get }
    var feedbackURL: URL { get }
    var isResetting: Bool { get }
    var haptic: HapticEvent? { get }
    /// Rendered list cards ("Playing now", "Top rated"); a list without games has none.
    var shareCards: [ShareList: ShareCard] { get }

    func toggle(_ platform: PlatformPreference)
    func setAppearance(_ appearance: AppearancePreference)
    func showTipsAgain()
    /// Replaces the library with the 12-game demo backlog and resets the Home state.
    /// Renders `shareCards` from the backlog.
    func prepareShareCards() async
    func resetDemoData() async
}

@MainActor
@Observable
final class SettingsViewModelImpl: SettingsViewModel {
    static let feedbackAddress = "support@joylogue.app"

    private(set) var selectedPlatforms: Set<PlatformPreference>
    private(set) var appearance: AppearancePreference
    private(set) var isResetting = false
    private(set) var haptic: HapticEvent?
    private(set) var shareCards: [ShareList: ShareCard] = [:]
    let version: String
    let languageName: String
    let feedbackURL: URL

    @ObservationIgnored private let preferences: any PreferencesRepository
    @ObservationIgnored private let library: any LibraryRepository
    @ObservationIgnored private let appAppearance: AppAppearance
    @ObservationIgnored private let toasts: ToastCenter
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private let renderer: ShareCardRenderer?

    init(
        preferences: any PreferencesRepository,
        library: any LibraryRepository,
        appearance: AppAppearance,
        toasts: ToastCenter,
        shareCards: ShareCardRenderer? = nil,
        version: String = RatingManager.bundleVersion,
        device: DeviceInfo = .current,
        locale: Locale = .current,
        now: @escaping () -> Date = { .now }
    ) {
        self.preferences = preferences
        self.library = library
        self.appAppearance = appearance
        self.toasts = toasts
        self.renderer = shareCards
        self.now = now
        self.version = version
        selectedPlatforms = Set(preferences.selectedPlatforms)
        self.appearance = preferences.appearance
        let language = locale.language.languageCode?.identifier ?? "en"
        languageName = locale.localizedString(forLanguageCode: language)?.capitalized(with: locale) ?? language
        feedbackURL = Self.feedbackURL(version: version, device: device)
    }

    /// `mailto:` with the subject and the version, device and iOS version in the body.
    static func feedbackURL(version: String, device: DeviceInfo) -> URL {
        var components = URLComponents()
        components.scheme = "mailto"
        components.path = feedbackAddress
        components.queryItems = [
            URLQueryItem(name: "subject", value: "Joylogue feedback"),
            URLQueryItem(name: "body", value: "\n\n—\nJoylogue \(version)\n\(device.model)\n\(device.systemName) \(device.systemVersion)"),
        ]
        return components.url ?? URL(string: "mailto:\(feedbackAddress)")!
    }

    func toggle(_ platform: PlatformPreference) {
        if selectedPlatforms.contains(platform) {
            selectedPlatforms.remove(platform)
        } else {
            selectedPlatforms.insert(platform)
        }
        preferences.selectedPlatforms = Array(selectedPlatforms)
        haptic = HapticEvent(.selection)
    }

    func setAppearance(_ appearance: AppearancePreference) {
        guard appearance != self.appearance else { return }
        self.appearance = appearance
        preferences.appearance = appearance
        appAppearance.preference = appearance
        haptic = HapticEvent(.selection)
    }

    func showTipsAgain() {
        // TipKit can only reset its store before `Tips.configure()`, so the reset happens at the
        // next launch (`JoylogueTips.configure`).
        preferences.resetsTipsOnLaunch = true
        toasts.show("Tips will show again the next time you open Joylogue.")
    }

    func prepareShareCards() async {
        guard let renderer, let entries = try? await library.entries() else { return }
        var cards: [ShareList: ShareCard] = [:]
        for list in ShareList.settingsLists {
            if let card = await renderer.listCard(list, entries: entries) { cards[list] = card }
        }
        guard !Task.isCancelled else { return }
        shareCards = cards
    }

    func resetDemoData() async {
        guard !isResetting else { return }
        isResetting = true
        defer { isResetting = false }
        do {
            try await library.replaceAll(with: PreviewFixtures.demoBacklog(now: now()))
            preferences.tonightPickGameID = nil
            preferences.gettingStarted = GettingStartedProgress()
            haptic = HapticEvent(.success)
            toasts.show("Demo data restored")
            await prepareShareCards()
        } catch {
            haptic = HapticEvent(.failure)
            toasts.show("Unable to reset demo data", style: .failure)
        }
    }
}

@MainActor
@Observable
final class SettingsViewModelPreview: SettingsViewModel {
    var selectedPlatforms: Set<PlatformPreference>
    var appearance: AppearancePreference
    var version = "1.0 (1)"
    var languageName = "English"
    var feedbackURL = URL(string: "mailto:support@joylogue.app")!
    var isResetting = false
    var haptic: HapticEvent?
    var shareCards: [ShareList: ShareCard] = Dictionary(uniqueKeysWithValues: ShareList.settingsLists.map { list in
        (list, ShareCard.preview(title: String(localized: list.title), link: list.deepLink.url))
    })

    init(selectedPlatforms: Set<PlatformPreference> = [.playstation, .pc], appearance: AppearancePreference = .dark) {
        self.selectedPlatforms = selectedPlatforms
        self.appearance = appearance
    }

    func toggle(_ platform: PlatformPreference) {
        if selectedPlatforms.contains(platform) { selectedPlatforms.remove(platform) } else { selectedPlatforms.insert(platform) }
    }
    func setAppearance(_ appearance: AppearancePreference) { self.appearance = appearance }
    func prepareShareCards() async {}
    func showTipsAgain() {}
    func resetDemoData() async {}
}
