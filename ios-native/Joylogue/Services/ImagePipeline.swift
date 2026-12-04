import Foundation
import UIKit

/// Loads remote images through a `URLSession` with its own `URLCache` (plan §2.2). Images are
/// decoded off the main actor. Under `-stubNetwork` the pipeline is `.disabled`, so UI tests never
/// touch the network and covers show their placeholder.
nonisolated struct ImagePipeline: Sendable {
    enum Failure: Error {
        case disabled
        case undecodable
    }

    private let session: URLSession?

    static let `default` = ImagePipeline(session: {
        let configuration = URLSessionConfiguration.default
        configuration.urlCache = URLCache(memoryCapacity: 32 * 1_024 * 1_024, diskCapacity: 256 * 1_024 * 1_024)
        configuration.requestCachePolicy = .returnCacheDataElseLoad
        configuration.timeoutIntervalForRequest = 12
        return URLSession(configuration: configuration)
    }())

    static let disabled = ImagePipeline(session: nil)

    init(session: URLSession?) {
        self.session = session
    }

    var isEnabled: Bool { session != nil }

    func image(for url: URL) async throws -> UIImage {
        guard let session else { throw Failure.disabled }
        let request = URLRequest(url: url, cachePolicy: .returnCacheDataElseLoad)
        let (data, _) = try await session.data(for: request)
        guard let image = UIImage(data: data) else { throw Failure.undecodable }
        return await image.byPreparingForDisplay() ?? image
    }
}
