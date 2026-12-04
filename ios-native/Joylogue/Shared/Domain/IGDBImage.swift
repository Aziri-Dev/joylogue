import Foundation

/// Rewrites IGDB image URLs to a different size. The proxy returns `t_cover_big`,
/// `t_screenshot_big` and `t_720p`; the app picks the size it needs (plan §2.4).
nonisolated enum IGDBImage {
    enum Size: String, Sendable, CaseIterable {
        case thumb = "t_thumb"
        case coverSmall = "t_cover_small"
        case coverBig = "t_cover_big"
        case coverBig2x = "t_cover_big_2x"
        case screenshotMedium = "t_screenshot_med"
        case screenshotBig = "t_screenshot_big"
        case screenshotHuge = "t_screenshot_huge"
        case hd720 = "t_720p"
        case hd1080 = "t_1080p"
    }

    static let host = "images.igdb.com"

    /// Returns `url` with its `t_…` size segment replaced by `size`. Protocol-relative URLs
    /// (`//images.igdb.com/…`) become https. Non-IGDB URLs are returned unchanged.
    static func url(_ url: URL?, size: Size) -> URL? {
        guard let url else { return nil }
        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return url
        }
        if components.scheme == nil { components.scheme = "https" }
        guard components.host == host else { return url }
        var segments = components.path.split(separator: "/", omittingEmptySubsequences: false)
        guard let index = segments.lastIndex(where: { $0.hasPrefix("t_") }) else { return url }
        segments[index] = Substring(size.rawValue)
        components.path = segments.joined(separator: "/")
        return components.url ?? url
    }

    static func url(_ string: String?, size: Size) -> URL? {
        guard let string, !string.isEmpty else { return nil }
        let normalized = string.hasPrefix("//") ? "https:\(string)" : string
        return url(URL(string: normalized), size: size)
    }
}
