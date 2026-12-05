import Foundation
import Observation

/// What "Add from a link" shows.
enum AddGamePhase: Equatable {
    /// The link field, Paste and "Find this game".
    case input
    /// Fetching the title and searching. `sourceName` is "YouTube" or the host.
    case resolving(sourceName: String)
    /// A match, or candidates to pick from (`selected` once one is picked).
    case result(AddGameResult)
    /// Offline or the search failed; Retry resolves the same link again.
    case failed(UserFacingError)
}

struct AddGameResult: Equatable {
    var resolution: LinkResolution
    /// The candidate the user picked from the list.
    var selected: Game?

    /// The game shown as the confirmed result: the pick, the match, or the only candidate.
    var confirmed: Game? {
        selected ?? resolution.match ?? (resolution.candidates.count == 1 ? resolution.candidates.first : nil)
    }

    /// "Saved from YouTube" style source.
    var source: GameSource? { SourceClassifier.source(for: resolution.sourceURL) }
}

/// Where link import hands over to Search (no match): the title to prefill and the link to keep.
struct LinkSearchFallback: Equatable {
    var query: String?
    var sourceURL: URL
}

/// Problems with the typed or pasted link, shown under the field.
enum AddGameInputError: Equatable {
    case invalidLink
    case noLinkOnClipboard

    var message: LocalizedStringResource {
        switch self {
        case .invalidLink: "Enter a valid TikTok, Instagram, YouTube, store, or web link."
        case .noLinkOnClipboard: "Copy a valid web link first."
        }
    }
}

/// Link import (plan §1.3 #27, §2.7; `app/add.tsx`).
@MainActor
protocol AddGameViewModel: AnyObject, Observable {
    var link: String { get set }
    var phase: AddGamePhase { get }
    var inputError: AddGameInputError? { get }
    /// Games already in the backlog (they show "In backlog").
    var savedGameIDs: Set<Int> { get }
    var savingGameID: Int? { get }
    var haptic: HapticEvent? { get }

    /// Resolves the link the screen was opened with (`joylogue-swift://add?url=…`), once.
    func start() async -> LinkSearchFallback?
    /// Text from `PasteButton`: takes the first valid link.
    func paste(_ strings: [String])
    /// Validates and resolves `link`. Returns a fallback when Search should take over.
    func resolve() async -> LinkSearchFallback?
    func choose(_ game: Game)
    /// Back from a picked candidate to the list.
    func showCandidates()
    func add(_ game: Game) async
    /// The fallback for "Search instead" on the candidates list.
    func searchInstead() -> LinkSearchFallback?
    /// "Try another link".
    func reset()
}

extension AddGameViewModel {
    var isBusy: Bool {
        if case .resolving = phase { true } else { false }
    }

    /// The navigation title for the phase.
    var title: LocalizedStringResource {
        guard case .result(let result) = phase else { return "Add a game" }
        if result.selected != nil { return "Confirm game" }
        return result.confirmed == nil ? "Possible matches" : "Game found"
    }
}

@MainActor
@Observable
final class AddGameViewModelImpl: AddGameViewModel {
    var link: String {
        didSet { if link != oldValue { inputError = nil } }
    }
    private(set) var phase: AddGamePhase = .input
    private(set) var inputError: AddGameInputError?
    private(set) var savedGameIDs: Set<Int> = []
    private(set) var savingGameID: Int?
    private(set) var haptic: HapticEvent?

    @ObservationIgnored private var initialURL: URL?
    @ObservationIgnored private var resolvingURL: URL?
    @ObservationIgnored private let resolver: any LinkResolver
    @ObservationIgnored private let library: any LibraryRepository
    @ObservationIgnored private let toasts: ToastCenter

    init(initialURL: URL?, resolver: any LinkResolver, library: any LibraryRepository, toasts: ToastCenter) {
        self.initialURL = initialURL
        self.link = initialURL?.absoluteString ?? ""
        self.resolver = resolver
        self.library = library
        self.toasts = toasts
    }

    func start() async -> LinkSearchFallback? {
        guard initialURL != nil, phase == .input else { return nil }
        initialURL = nil
        return await resolve()
    }

    func paste(_ strings: [String]) {
        guard let url = strings.lazy.compactMap(LinkInput.normalizedURL(from:)).first else {
            inputError = .noLinkOnClipboard
            haptic = HapticEvent(.failure)
            return
        }
        link = url.absoluteString
        inputError = nil
        haptic = HapticEvent(.selection)
    }

    func resolve() async -> LinkSearchFallback? {
        guard !isBusy else { return nil }
        guard let url = LinkInput.normalizedURL(from: link) else {
            inputError = .invalidLink
            haptic = HapticEvent(.failure)
            return nil
        }
        link = url.absoluteString
        inputError = nil
        resolvingURL = url
        phase = .resolving(sourceName: SourceClassifier.source(for: url)?.name ?? url.host() ?? "")
        do {
            let resolution = try await resolver.resolve(url)
            guard resolvingURL == url else { return nil }
            resolvingURL = nil
            guard resolution.status != .notFound, !resolution.candidates.isEmpty else {
                phase = .input
                haptic = HapticEvent(.selection)
                toasts.show(resolution.query == nil ? "Search for the game by title" : "Choose the matching game")
                return LinkSearchFallback(query: resolution.query, sourceURL: url)
            }
            savedGameIDs = Set(((try? await library.entries()) ?? []).map(\.gameID))
            phase = .result(AddGameResult(resolution: resolution))
            haptic = HapticEvent(resolution.status == .matched ? .success : .selection)
            return nil
        } catch is CancellationError {
            if resolvingURL == url { phase = .input; resolvingURL = nil }
            return nil
        } catch {
            guard resolvingURL == url else { return nil }
            resolvingURL = nil
            phase = .failed(UserFacingError(error))
            haptic = HapticEvent(.failure)
            return nil
        }
    }

    func choose(_ game: Game) {
        guard case .result(var result) = phase, result.resolution.candidates.contains(game) else { return }
        result.selected = game
        phase = .result(result)
        haptic = HapticEvent(.selection)
    }

    func showCandidates() {
        guard case .result(var result) = phase, result.selected != nil else { return }
        result.selected = nil
        phase = .result(result)
    }

    func add(_ game: Game) async {
        guard case .result(let result) = phase, !savedGameIDs.contains(game.id), savingGameID == nil else { return }
        savingGameID = game.id
        defer { savingGameID = nil }
        do {
            try await library.save(game, status: .wantToPlay, sourceURL: result.resolution.sourceURL)
            savedGameIDs.insert(game.id)
            haptic = HapticEvent(.success)
            toasts.show("Added to backlog")
        } catch {
            haptic = HapticEvent(.failure)
            toasts.show("Unable to add game", style: .failure)
        }
    }

    func searchInstead() -> LinkSearchFallback? {
        guard case .result(let result) = phase else { return nil }
        return LinkSearchFallback(query: result.resolution.query, sourceURL: result.resolution.sourceURL)
    }

    func reset() {
        resolvingURL = nil
        phase = .input
        link = ""
        inputError = nil
    }
}

@MainActor
@Observable
final class AddGameViewModelPreview: AddGameViewModel {
    var link: String
    var phase: AddGamePhase
    var inputError: AddGameInputError?
    var savedGameIDs: Set<Int>
    var savingGameID: Int?
    var haptic: HapticEvent?

    init(phase: AddGamePhase = .input, link: String = "", inputError: AddGameInputError? = nil, savedGameIDs: Set<Int> = []) {
        self.phase = phase
        self.link = link
        self.inputError = inputError
        self.savedGameIDs = savedGameIDs
    }

    static let youTubeURL = URL(string: "https://www.youtube.com/watch?v=91t0ha9x0AE")!

    static var matched: AddGameViewModelPreview {
        AddGameViewModelPreview(phase: .result(AddGameResult(resolution: LinkResolution(
            status: .matched,
            sourceURL: youTubeURL,
            pageTitle: "Hades - Nintendo Switch Launch Trailer",
            query: "Hades",
            candidates: [PreviewFixtures.hades]
        ))))
    }

    static var candidates: AddGameViewModelPreview {
        AddGameViewModelPreview(phase: .result(AddGameResult(resolution: LinkResolution(
            status: .needsConfirmation,
            sourceURL: URL(string: "https://www.tiktok.com/@joylogue/video/7350000000000000000")!,
            pageTitle: "the roguelike everyone keeps talking about",
            query: "the roguelike everyone keeps talking about",
            candidates: PreviewFixtures.searchResults
        ))), savedGameIDs: [PreviewFixtures.searchResults.first?.id ?? 0])
    }

    func start() async -> LinkSearchFallback? { nil }
    func paste(_ strings: [String]) { link = strings.first ?? "" }
    func resolve() async -> LinkSearchFallback? { nil }
    func choose(_ game: Game) {
        if case .result(var result) = phase { result.selected = game; phase = .result(result) }
    }
    func showCandidates() {
        if case .result(var result) = phase { result.selected = nil; phase = .result(result) }
    }
    func add(_ game: Game) async { savedGameIDs.insert(game.id) }
    func searchInstead() -> LinkSearchFallback? { nil }
    func reset() { phase = .input; link = "" }
}
