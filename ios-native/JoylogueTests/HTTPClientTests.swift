import Foundation
import Testing
@testable import Joylogue

/// Retry, Retry-After and timeout behaviour of `HTTPClient` through a URLProtocol stub.
struct HTTPClientTests {
    private let recorder = SleepRecorder()

    private func client() -> HTTPClient {
        HTTPClient(session: StubURLProtocol.session(), sleep: recorder.sleep)
    }

    private func get(_ base: URL) -> URLRequest {
        URLRequest(url: base.appending(path: "search"))
    }

    @Test func `success returns the body without retrying`() async throws {
        let base = StubURLProtocol.register([.json(#"{"games":[]}"#)])
        let (data, response) = try await client().data(for: get(base))
        #expect(response.statusCode == 200)
        #expect(String(decoding: data, as: UTF8.self) == #"{"games":[]}"#)
        #expect(StubURLProtocol.requests(for: base).count == 1)
        #expect(recorder.recorded.isEmpty)
    }

    @Test(arguments: [408, 429, 500, 502, 503, 504])
    func `retries once on retryable status`(status: Int) async throws {
        let base = StubURLProtocol.register([.json("{}", status: status), .json("ok")])
        _ = try await client().data(for: get(base))
        #expect(StubURLProtocol.requests(for: base).count == 2)
        #expect(recorder.recorded == [.milliseconds(300)])
    }

    @Test func `gives up after two attempts`() async throws {
        let base = StubURLProtocol.register([.json("{}", status: 503)])
        await #expect(throws: HTTPClientError.status(503)) {
            try await client().data(for: get(base))
        }
        #expect(StubURLProtocol.requests(for: base).count == 2)
    }

    @Test(arguments: [400, 401, 404, 405])
    func `does not retry client errors`(status: Int) async throws {
        let base = StubURLProtocol.register([.json(#"{"error":"x","code":"bad_request"}"#, status: status)])
        await #expect(throws: HTTPClientError.status(status)) {
            try await client().data(for: get(base))
        }
        #expect(StubURLProtocol.requests(for: base).count == 1)
    }

    @Test func `honours Retry-After`() async throws {
        let base = StubURLProtocol.register([.json("{}", status: 429, headers: ["Retry-After": "1"]), .json("ok")])
        _ = try await client().data(for: get(base))
        #expect(recorder.recorded == [.seconds(1)])
    }

    @Test func `caps Retry-After at two seconds`() async throws {
        let base = StubURLProtocol.register([.json("{}", status: 503, headers: ["Retry-After": "30"]), .json("ok")])
        _ = try await client().data(for: get(base))
        #expect(recorder.recorded == [.seconds(2)])
    }

    @Test func `backs off 300 ms times two to the n`() {
        let client = client()
        #expect(client.retryDelay(retryAfter: nil, attempt: 0) == .milliseconds(300))
        #expect(client.retryDelay(retryAfter: nil, attempt: 1) == .milliseconds(600))
        #expect(client.retryDelay(retryAfter: "abc", attempt: 2) == .milliseconds(1200))
        #expect(client.retryDelay(retryAfter: "0", attempt: 0) == .milliseconds(300))
    }

    @Test func `parses Retry-After as an HTTP date`() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let header = now.addingTimeInterval(1).formatted(Date.HTTPFormatStyle())
        #expect(HTTPClient.retryAfterSeconds(header, now: now) == 1)
    }

    @Test func `sets a 12 second timeout`() async throws {
        let base = StubURLProtocol.register([.json("ok")])
        var request = get(base)
        request.timeoutInterval = 60
        _ = try await client().data(for: request)
        #expect(StubURLProtocol.requests(for: base).first?.timeoutInterval == 12)
    }

    @Test func `timeouts retry once then surface as timeout`() async throws {
        let base = StubURLProtocol.register([.failure(.timedOut)])
        await #expect(throws: HTTPClientError.timeout) {
            try await client().data(for: get(base))
        }
        #expect(StubURLProtocol.requests(for: base).count == 2)
        #expect(recorder.recorded == [.milliseconds(300)])
    }

    @Test func `a timeout followed by success recovers`() async throws {
        let base = StubURLProtocol.register([.failure(.timedOut), .json("ok")])
        let (_, response) = try await client().data(for: get(base))
        #expect(response.statusCode == 200)
    }

    @Test func `offline fails fast without retrying`() async throws {
        let base = StubURLProtocol.register([.failure(.notConnectedToInternet)])
        await #expect(throws: HTTPClientError.offline) {
            try await client().data(for: get(base))
        }
        #expect(StubURLProtocol.requests(for: base).count == 1)
    }
}
