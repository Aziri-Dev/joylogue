import Foundation
import Observation

/// Evaluates badges after every library change and every shared card (plan §1.3 #31). New
/// tiers are stored with their date and queued for the reveal. Evaluation is a side effect of
/// the change stream, never part of a write, so it can't fail one (AGENTS.md §2); a failed read
/// just skips that round.
///
/// The first evaluation of a session stores what the backlog already earned silently (a demo
/// seed shouldn't open with ten reveals); reveals are off in UI tests unless `-badgeReveals`.
@MainActor
@Observable
final class BadgeCenter {
    /// The unlock being revealed, if any.
    private(set) var reveal: BadgeUnlock?
    @ObservationIgnored private var queue: [BadgeUnlock] = []
    @ObservationIgnored private var hasBaseline = false

    @ObservationIgnored private let library: any LibraryRepository
    @ObservationIgnored private let preferences: any PreferencesRepository
    @ObservationIgnored private let revealsEnabled: Bool
    @ObservationIgnored private let now: () -> Date

    init(library: any LibraryRepository, preferences: any PreferencesRepository, revealsEnabled: Bool = true, now: @escaping () -> Date = { .now }) {
        self.library = library
        self.preferences = preferences
        self.revealsEnabled = revealsEnabled
        self.now = now
    }

    /// Runs until cancelled.
    func observe() async {
        await evaluate()
        for await _ in library.changes() {
            await evaluate()
        }
    }

    /// Stores new unlocks; queues them for the reveal after the baseline.
    func evaluate() async {
        guard let entries = try? await library.entries() else { return }
        let snapshot = BadgeEngine.snapshot(entries: entries, shareCount: preferences.shareCount)
        var stored = preferences.badgeUnlocks
        let unlocks = BadgeEngine.newUnlocks(snapshot, existing: Set(stored.keys))
        let revealing = hasBaseline && revealsEnabled
        hasBaseline = true
        guard !unlocks.isEmpty else { return }
        for unlock in unlocks { stored[unlock.key] = now() }
        preferences.badgeUnlocks = stored
        if revealing {
            queue.append(contentsOf: unlocks)
            if reveal == nil { showNext() }
        }
    }

    /// A card was shared ("Spread the Word").
    func recordShare() {
        preferences.shareCount += 1
        Task { await evaluate() }
    }

    /// `unlock`'s reveal was closed: show the next one. Closing an older reveal does nothing.
    func dismissReveal(_ unlock: BadgeUnlock) {
        guard reveal == unlock else { return }
        reveal = nil
        showNext()
    }

    func progress() async throws -> [BadgeProgress] {
        let entries = try await library.entries()
        return BadgeEngine.progress(
            BadgeEngine.snapshot(entries: entries, shareCount: preferences.shareCount),
            unlockDates: preferences.badgeUnlocks
        )
    }

    private func showNext() {
        guard !queue.isEmpty else { return }
        reveal = queue.removeFirst()
    }
}
