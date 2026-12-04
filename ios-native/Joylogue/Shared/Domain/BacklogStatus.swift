import Foundation

/// The five backlog statuses (plan §1.1 #1). Raw values match the Expo schema.
/// Always shown with icon **and** label, never color alone.
nonisolated enum BacklogStatus: String, CaseIterable, Codable, Hashable, Sendable, Identifiable {
    case wantToPlay = "want-to-play"
    case playing
    case completed
    case shelved
    case abandoned

    var id: String { rawValue }

    var label: LocalizedStringResource {
        switch self {
        case .wantToPlay: "Want to play"
        case .playing: "Playing"
        case .completed: "Completed"
        case .shelved: "Shelved"
        case .abandoned: "Abandoned"
        }
    }

    var systemImage: String {
        switch self {
        case .wantToPlay: "bookmark.fill"
        case .playing: "play.fill"
        case .completed: "checkmark.circle.fill"
        case .shelved: "archivebox.fill"
        case .abandoned: "xmark.circle.fill"
        }
    }
}
