import Foundation

nonisolated enum HTTPClientError: Error, Equatable, Sendable {
    case offline
    case timeout
    /// A non-2xx response after retries.
    case status(Int)
    case invalidResponse
    case transport(URLError.Code)

    init(_ error: URLError) {
        switch error.code {
        case .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed,
             .internationalRoamingOff, .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed:
            self = .offline
        case .timedOut:
            self = .timeout
        default:
            self = .transport(error.code)
        }
    }
}

/// Thin URLSession wrapper with the plan's retry policy (§2.2): 12 s timeout, 2 attempts on
/// 408/429/5xx (and on timeouts or dropped connections), honouring `Retry-After` up to 2 s,
/// otherwise backing off 300 ms·2ⁿ.
nonisolated struct HTTPClient: Sendable {
    struct Policy: Sendable, Equatable {
        var timeout: TimeInterval = 12
        var maxAttempts = 2
        var retryableStatuses: Set<Int> = [408, 429, 500, 502, 503, 504]
        var maxRetryAfter: TimeInterval = 2
        var baseBackoff: TimeInterval = 0.3
    }

    typealias Sleep = @Sendable (Duration) async throws -> Void

    let session: URLSession
    let policy: Policy
    private let sleep: Sleep

    init(
        session: URLSession = .shared,
        policy: Policy = Policy(),
        sleep: @escaping Sleep = { try await Task.sleep(for: $0) }
    ) {
        self.session = session
        self.policy = policy
        self.sleep = sleep
    }

    /// Performs `request`, retrying as described above. Returns the body of a 2xx response.
    func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        var request = request
        request.timeoutInterval = policy.timeout

        var attempt = 0
        while true {
            let isLastAttempt = attempt >= policy.maxAttempts - 1
            do {
                let (data, response) = try await session.data(for: request)
                guard let http = response as? HTTPURLResponse else { throw HTTPClientError.invalidResponse }
                if (200..<300).contains(http.statusCode) { return (data, http) }
                if !isLastAttempt, policy.retryableStatuses.contains(http.statusCode) {
                    let retryAfter = http.value(forHTTPHeaderField: "Retry-After")
                    try await sleep(retryDelay(retryAfter: retryAfter, attempt: attempt))
                    attempt += 1
                    continue
                }
                throw HTTPClientError.status(http.statusCode)
            } catch let error as URLError {
                if error.code == .cancelled { throw CancellationError() }
                let mapped = HTTPClientError(error)
                let isTransient = mapped == .timeout || error.code == .networkConnectionLost
                if !isLastAttempt, isTransient {
                    try await sleep(retryDelay(retryAfter: nil, attempt: attempt))
                    attempt += 1
                    continue
                }
                throw mapped
            }
        }
    }

    /// `Retry-After` (seconds or HTTP date) capped at `maxRetryAfter`, else 300 ms·2ⁿ.
    func retryDelay(retryAfter: String?, attempt: Int, now: Date = .now) -> Duration {
        if let seconds = Self.retryAfterSeconds(retryAfter, now: now), seconds > 0 {
            return .milliseconds(Int((min(seconds, policy.maxRetryAfter) * 1_000).rounded()))
        }
        let backoff = policy.baseBackoff * pow(2, Double(attempt))
        return .milliseconds(Int((backoff * 1_000).rounded()))
    }

    static func retryAfterSeconds(_ value: String?, now: Date = .now) -> TimeInterval? {
        guard let value = value?.trimmingCharacters(in: .whitespaces), !value.isEmpty else { return nil }
        if let seconds = TimeInterval(value) { return seconds }
        guard let date = try? Date(value, strategy: Date.HTTPFormatStyle()) else { return nil }
        return date.timeIntervalSince(now)
    }
}
