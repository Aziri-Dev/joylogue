import SwiftUI

extension HapticEvent.Kind {
    var sensoryFeedback: SensoryFeedback {
        switch self {
        case .success: .success
        case .selection: .selection
        case .startPlaying: .impact(weight: .medium)
        case .shuffle: .impact(flexibility: .soft)
        case .detent: .alignment
        case .removed: .impact(weight: .heavy)
        case .failure: .error
        }
    }
}

extension View {
    /// Plays the feedback for each new `HapticEvent` (plan §3.5). The simulator plays no haptics,
    /// so this is reviewed in code.
    func hapticFeedback(_ event: HapticEvent?) -> some View {
        sensoryFeedback(trigger: event) { _, newValue in
            newValue?.kind.sensoryFeedback
        }
    }
}
