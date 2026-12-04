import Foundation

/// The errors a screen can show. Every lower-level error is mapped to one of these.
nonisolated enum UserFacingError: Error, Equatable, Hashable, Sendable, CaseIterable {
    case offline
    case timeout
    case rateLimited
    case server
    case notFound

    init(_ error: any Error) {
        switch error {
        case let error as UserFacingError:
            self = error
        case let error as HTTPClientError:
            self = Self(httpError: error)
        case let error as IGDBServiceError:
            switch error {
            case .http(let httpError): self = Self(httpError: httpError)
            case .proxy(let status, _): self = Self(status: status)
            case .notFound: self = .notFound
            case .decoding: self = .server
            }
        case let error as URLError:
            self = Self(httpError: HTTPClientError(error))
        default:
            self = .server
        }
    }

    private init(httpError: HTTPClientError) {
        switch httpError {
        case .offline: self = .offline
        case .timeout: self = .timeout
        case .status(let status): self = Self(status: status)
        case .invalidResponse, .transport: self = .server
        }
    }

    private init(status: Int) {
        switch status {
        case 404: self = .notFound
        case 408, 504: self = .timeout
        case 429: self = .rateLimited
        default: self = .server
        }
    }

    var title: LocalizedStringResource {
        switch self {
        case .offline: "You're offline"
        case .timeout: "This is taking too long"
        case .rateLimited: "Too many requests"
        case .server: "Something went wrong"
        case .notFound: "Not found"
        }
    }

    var message: LocalizedStringResource {
        switch self {
        case .offline: "Check your connection, then try again."
        case .timeout: "The request timed out. Try again in a moment."
        case .rateLimited: "Game data is busy right now. Try again in a moment."
        case .server: "We couldn't load game data. Try again in a moment."
        case .notFound: "This game is no longer available."
        }
    }

    var systemImage: String {
        switch self {
        case .offline: "wifi.slash"
        case .timeout: "clock.badge.exclamationmark"
        case .rateLimited: "hourglass"
        case .server: "exclamationmark.triangle"
        case .notFound: "questionmark.square.dashed"
        }
    }

    /// Whether a Retry action makes sense.
    var isRetryable: Bool { self != .notFound }
}
