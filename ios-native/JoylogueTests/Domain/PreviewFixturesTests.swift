import Foundation
import Testing
@testable import Joylogue

struct PreviewFixturesTests {
    @Test func `demo backlog has the twelve Expo games`() {
        let backlog = PreviewFixtures.demoBacklog()
        #expect(backlog.count == 12)
        #expect(Set(backlog.map(\.gameID)).count == 12)
        #expect(backlog.filter { $0.status == .playing }.count == 3)
        #expect(backlog.filter { $0.status == .completed }.allSatisfy { $0.progressCurrent == 100 && $0.completedAt != nil })
        #expect(backlog.map(\.addedAt) == backlog.map(\.addedAt).sorted(by: >))
    }
}
