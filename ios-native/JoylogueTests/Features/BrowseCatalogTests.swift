import Foundation
import Testing
@testable import Joylogue

struct BrowseCatalogTests {
    /// The proxy's allowlists (`supabase/functions/_shared/catalog.ts`).
    private func allowlist(_ name: String) throws -> String {
        let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appending(path: "supabase/functions/_shared/catalog.ts"), encoding: .utf8)
    }

    @Test func `twenty-three genres with translated labels`() {
        #expect(BrowseCatalog.genres.count == 23)
        #expect(Set(BrowseCatalog.genres.map(\.id)).count == 23)
        #expect(BrowseCatalog.genres.allSatisfy { String(localized: $0.label) != $0.key }, "Every genre key is in the catalog")
    }

    @Test func `every platform slug is on the proxy allowlist`() throws {
        let source = try allowlist("catalog")
        let slugs = BrowseCatalog.sections.flatMap(\.platforms).map(\.slug)
        #expect(BrowseCatalog.featured.count == 6)
        for slug in slugs {
            #expect(source.contains("\"\(slug)\":"), "\(slug) is not allowlisted")
        }
    }

    @Test func `platform search filters sections and drops empty ones`() {
        let sections = BrowseCatalog.sections(matching: "game boy")
        #expect(sections.map { $0.platforms.map(\.slug) } == [["game-boy-advance", "game-boy-color", "game-boy"]])
        #expect(BrowseCatalog.sections(matching: "zzz").isEmpty)
        #expect(BrowseCatalog.sections(matching: " ").count == BrowseCatalog.sections.count)
    }
}
