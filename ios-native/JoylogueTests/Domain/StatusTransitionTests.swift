import Foundation
import Testing
@testable import Joylogue

struct StatusTransitionTests {
    private let day1 = Date(timeIntervalSince1970: 1_800_000_000)
    private let day2 = Date(timeIntervalSince1970: 1_800_086_400)

    @Test func `entering playing sets startedAt once`() {
        let first = StatusTransition.apply(.playing, to: .init(status: .wantToPlay), now: day1)
        #expect(first.startedAt == day1)
        let shelved = StatusTransition.apply(.shelved, to: first, now: day2)
        let again = StatusTransition.apply(.playing, to: shelved, now: day2)
        #expect(again.startedAt == day1)
        #expect(again.status == .playing)
    }

    @Test func `entering completed sets completedAt once and fills progress`() {
        let playing = StatusTransition.State(status: .playing, progressCurrent: 40, progressTotal: 100, startedAt: day1)
        let completed = StatusTransition.apply(.completed, to: playing, now: day2)
        #expect(completed.completedAt == day2)
        #expect(completed.progressCurrent == 100)
        #expect(completed.startedAt == day1)

        var reopened = StatusTransition.apply(.playing, to: completed, now: day2)
        reopened.progressCurrent = 50
        let recompleted = StatusTransition.apply(.completed, to: reopened, now: day2.addingTimeInterval(60))
        #expect(recompleted.completedAt == day2)
        #expect(recompleted.progressCurrent == 100)
    }

    @Test(arguments: [BacklogStatus.wantToPlay, .shelved, .abandoned, .playing])
    func `leaving completed never clears dates or progress`(target: BacklogStatus) {
        let completed = StatusTransition.State(
            status: .completed, progressCurrent: 100, progressTotal: 100, startedAt: day1, completedAt: day2
        )
        let next = StatusTransition.apply(target, to: completed, now: day2.addingTimeInterval(3_600))
        #expect(next.status == target)
        #expect(next.startedAt == day1)
        #expect(next.completedAt == day2)
        #expect(next.progressCurrent == 100)
    }

    @Test func `completion uses the item's own total`() {
        let state = StatusTransition.State(status: .playing, progressCurrent: 3, progressTotal: 40)
        #expect(StatusTransition.apply(.completed, to: state, now: day1).progressCurrent == 40)
    }

    @Test(arguments: [
        (BacklogStatus.wantToPlay, false, false, 0),
        (.playing, true, false, 0),
        (.completed, false, true, 100),
        (.shelved, false, false, 0),
        (.abandoned, false, false, 0),
    ])
    func `initial state follows the same rules`(status: BacklogStatus, started: Bool, completed: Bool, progress: Int) {
        let state = StatusTransition.initial(status, now: day1)
        #expect(state.status == status)
        #expect((state.startedAt != nil) == started)
        #expect((state.completedAt != nil) == completed)
        #expect(state.progressCurrent == progress)
    }

    @Test(arguments: [(-5, 0), (0, 0), (51, 51), (100, 100), (140, 100)])
    func `progress is clamped`(input: Int, expected: Int) {
        #expect(StatusTransition.progress(input, total: 100) == expected)
    }
}

struct BacklogStatusTests {
    @Test func `five statuses with Expo raw values and SF Symbols`() {
        #expect(BacklogStatus.allCases.map(\.rawValue) == ["want-to-play", "playing", "completed", "shelved", "abandoned"])
        #expect(BacklogStatus.allCases.map(\.systemImage) == [
            "bookmark.fill", "play.fill", "checkmark.circle.fill", "archivebox.fill", "xmark.circle.fill",
        ])
        #expect(String(localized: BacklogStatus.wantToPlay.label) == "Want to play")
    }
}
