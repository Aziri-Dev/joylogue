import Observation
import SwiftUI

/// The app-wide appearance (Settings → Appearance), observed by `JoylogueApp`. A `-appearance`
/// launch argument wins over the stored preference.
@MainActor
@Observable
final class AppAppearance {
    var preference: AppearancePreference
    @ObservationIgnored private let override: AppearancePreference?

    init(preference: AppearancePreference, override: AppearancePreference? = nil) {
        self.preference = preference
        self.override = override
    }

    var colorScheme: ColorScheme? {
        switch override ?? preference {
        case .dark: .dark
        case .light: .light
        case .system: nil
        }
    }
}
