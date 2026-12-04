import Foundation

/// Deep links of the form `joylogue-swift[-dev]://…` (plan §2.6).
///
/// M0 stub: only the cases exist. Parsing, `.onOpenURL` handling and routing through
/// `AppRouter` are built in M3.
nonisolated enum DeepLink: Hashable, Sendable {
    /// `…://game/<id>`
    case game(id: Int)
    /// `…://backlog/<status>`
    case backlog(status: String)
    /// `…://add?url=…`
    case add(url: URL)
    /// `…://tonight`
    case tonight
}
