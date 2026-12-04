import Foundation
import Synchronization
@testable import Joylogue

/// URLProtocol stub. Each test uses its own host, so tests can run in parallel.
nonisolated final class StubURLProtocol: URLProtocol, @unchecked Sendable {
    struct Reply: Sendable {
        var status = 200
        var headers: [String: String] = [:]
        var body = Data()
        var error: URLError.Code?

        static func json(_ body: String, status: Int = 200, headers: [String: String] = [:]) -> Reply {
            Reply(status: status, headers: headers.merging(["Content-Type": "application/json"]) { a, _ in a }, body: Data(body.utf8))
        }

        static func failure(_ code: URLError.Code) -> Reply {
            Reply(error: code)
        }
    }

    private struct HostState {
        var replies: [Reply]
        var requests: [URLRequest] = []
    }

    private static let hosts = Mutex<[String: HostState]>([:])

    /// Registers the replies (served in order; the last one repeats) and returns a unique base URL.
    static func register(_ replies: [Reply]) -> URL {
        let host = "\(UUID().uuidString.lowercased()).stub.test"
        hosts.withLock { $0[host] = HostState(replies: replies) }
        return URL(string: "https://\(host)/functions/v1/igdb-dev")!
    }

    static func requests(for baseURL: URL) -> [URLRequest] {
        hosts.withLock { $0[baseURL.host() ?? ""]?.requests ?? [] }
    }

    static func session() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubURLProtocol.self]
        return URLSession(configuration: configuration)
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let host = request.url?.host() ?? ""
        let request = self.request
        let reply: Reply = Self.hosts.withLock { hosts in
            guard var state = hosts[host] else { return Reply(status: 599) }
            state.requests.append(request)
            let reply = state.replies.count > 1 ? state.replies.removeFirst() : (state.replies.first ?? Reply(status: 599))
            hosts[host] = state
            return reply
        }
        if let code = reply.error {
            client?.urlProtocol(self, didFailWithError: URLError(code))
            return
        }
        let response = HTTPURLResponse(
            url: request.url!, statusCode: reply.status, httpVersion: "HTTP/1.1", headerFields: reply.headers
        )!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: reply.body)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

/// Records the delays `HTTPClient` asks for instead of sleeping.
nonisolated final class SleepRecorder: Sendable {
    private let delays = Mutex<[Duration]>([])

    var recorded: [Duration] { delays.withLock { $0 } }

    var sleep: HTTPClient.Sleep {
        { [self] duration in delays.withLock { $0.append(duration) } }
    }
}
