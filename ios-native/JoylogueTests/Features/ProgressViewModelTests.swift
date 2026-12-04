import Foundation
import SwiftUI
import Testing
@testable import Joylogue

@MainActor
struct ProgressViewModelTests {
    private let hades = PreviewFixtures.hades

    private func makeViewModel(status: BacklogStatus = .playing, progress: Int = 0) async throws -> (ProgressViewModelImpl, SwiftDataLibraryRepository) {
        let library = try makeLibrary()
        try await library.save(hades, status: status, sourceURL: nil)
        if status != .completed { try await library.updateProgress(gameID: hades.id, current: progress) }
        let viewModel = ProgressViewModelImpl(library: library, toasts: ToastCenter(), gameID: hades.id)
        await viewModel.load()
        return (viewModel, library)
    }

    @Test func `loads the saved progress`() async throws {
        let (viewModel, _) = try await makeViewModel(progress: 42)
        #expect(viewModel.state.value?.progress == 42)
        #expect(viewModel.state.value?.status == .playing)
    }

    @Test func `committing saves and clamps`() async throws {
        let (viewModel, library) = try await makeViewModel(progress: 10)
        await viewModel.commit(55)
        #expect(try await library.entry(gameID: hades.id)?.progressCurrent == 55)
        #expect(viewModel.haptic?.kind == .success)
        await viewModel.commit(-20)
        #expect(viewModel.state.value?.progress == 0)
        #expect(viewModel.prompt == nil)
    }

    @Test func `crossing 100 asks to mark the game completed`() async throws {
        let (viewModel, _) = try await makeViewModel(progress: 95)
        await viewModel.commit(100)
        #expect(viewModel.prompt == .markCompleted)
    }

    @Test(arguments: [(40, 90), (100, 100), (100, 80), (0, 99)])
    func `the prompt only fires when crossing 100`(from: Int, to: Int) async throws {
        let (viewModel, _) = try await makeViewModel(progress: from)
        await viewModel.commit(to)
        #expect(viewModel.prompt == nil)
    }

    @Test func `a completed game reaching 100 again is not asked`() async throws {
        let (viewModel, _) = try await makeViewModel(status: .completed)
        await viewModel.commit(60)
        await viewModel.commit(100)
        #expect(viewModel.prompt == nil)
    }

    @Test func `marking completed sets completedAt then asks to rate`() async throws {
        let (viewModel, library) = try await makeViewModel(progress: 95)
        await viewModel.commit(100)
        viewModel.prompt = nil
        await viewModel.markCompleted()
        let entry = try #require(try await library.entry(gameID: hades.id))
        #expect(entry.status == .completed)
        #expect(entry.completedAt != nil)
        #expect(entry.progressCurrent == 100)
        #expect(viewModel.prompt == .rate)
    }
}

struct ProgressArcControlTests {
    @Test(arguments: [
        (0.0, -100.0, 0), (100.0, 0.0, 25), (0.0, 100.0, 50), (-100.0, 0.0, 75), (-1.0, -100.0, 100),
    ])
    func `angle from 12 o'clock clockwise maps to percent`(dx: Double, dy: Double, expected: Int) {
        #expect(ProgressArcControl.percent(dx: dx, dy: dy, previous: expected == 100 ? 99 : expected) == expected)
    }

    @Test func `crossing the top does not wrap around`() {
        #expect(ProgressArcControl.percent(dx: 5, dy: -100, previous: 98) == 100)
        #expect(ProgressArcControl.percent(dx: -5, dy: -100, previous: 2) == 0)
    }

    @Test func `detents at quarters, selection every ten percent`() {
        #expect(ProgressArcControl.feedback(from: 24, to: 25) == .alignment)
        #expect(ProgressArcControl.feedback(from: 99, to: 100) == .alignment)
        #expect(ProgressArcControl.feedback(from: 19, to: 21) == .selection)
        #expect(ProgressArcControl.feedback(from: 21, to: 23) == nil)
        #expect(ProgressArcControl.feedback(from: 30, to: 30) == nil)
    }
}
