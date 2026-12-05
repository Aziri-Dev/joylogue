import Foundation

/// The 12-game demo backlog from `constants/backlog-preview.ts`, used by `-seed demo` and by
/// every `…ViewModelPreview`. Dates are relative to `now`.
///
/// Red Dead Redemption 2 and It Takes Two were saved 16 and 21 days ago (Expo: 6 and 9), so the
/// demo shows "Still on your wishlist" (≥ 14 days).
///
/// Deviation: Expo listed "Hades" as 80529 and "Hades II" as 113112. IGDB (and the recorded
/// fixtures) say Hades is 113112 and Hades II is 228525, so the ids and covers are corrected here.
/// M4: every id and cover was checked against the live proxy (`/games/:id`). Expo's 1020 is
/// Grand Theft Auto V, so Breath of the Wild is 7346; Cyberpunk 2077, Helldivers 2, Red Dead
/// Redemption 2 and The Witcher 3 had outdated or wrong cover ids (Red Dead showed GTA V's art).
nonisolated enum PreviewFixtures {
    private struct Seed {
        let id: Int
        let name: String
        let coverID: String
        let genres: [String]
        let platforms: [String]
        let status: BacklogStatus
        let addedDaysAgo: Int
        var progress = 0
        var rating: Double?
        var sourceURL: String?
        var startedDaysAgo: Int?
        var completedDaysAgo: Int?
    }

    private static let seeds: [Seed] = [
        Seed(id: 119133, name: "Elden Ring", coverID: "co4jni", genres: ["Role-playing (RPG)", "Adventure"],
             platforms: ["PlayStation 5", "PC"], status: .playing, addedDaysAgo: 18, progress: 42, rating: 4,
             sourceURL: "https://www.youtube.com/watch?v=preview", startedDaysAgo: 15),
        Seed(id: 1877, name: "Cyberpunk 2077", coverID: "coaih8", genres: ["Role-playing (RPG)", "Shooter"],
             platforms: ["PlayStation 5", "PC"], status: .playing, addedDaysAgo: 11, progress: 21,
             sourceURL: "https://www.tiktok.com/@joylogue/video/preview", startedDaysAgo: 8),
        Seed(id: 119171, name: "Baldur's Gate 3", coverID: "co670h", genres: ["Role-playing (RPG)", "Strategy"],
             platforms: ["PC"], status: .playing, addedDaysAgo: 32, progress: 67, rating: 5, startedDaysAgo: 29),
        Seed(id: 250616, name: "Helldivers 2", coverID: "coabbf", genres: ["Shooter", "Tactical"],
             platforms: ["PlayStation 5", "PC"], status: .wantToPlay, addedDaysAgo: 2,
             sourceURL: "https://www.instagram.com/reel/preview"),
        Seed(id: 25076, name: "Red Dead Redemption 2", coverID: "co1q1f", genres: ["Adventure", "Shooter"],
             platforms: ["Xbox Series X|S", "PC"], status: .wantToPlay, addedDaysAgo: 16),
        Seed(id: 135243, name: "It Takes Two", coverID: "cob22v", genres: ["Platform", "Adventure"],
             platforms: ["PlayStation 5"], status: .wantToPlay, addedDaysAgo: 21,
             sourceURL: "https://example.com/games/it-takes-two"),
        Seed(id: 113112, name: "Hades", coverID: "cob9kr", genres: ["Hack and slash/Beat 'em up", "Indie"],
             platforms: ["Nintendo Switch", "PC"], status: .completed, addedDaysAgo: 44, rating: 5,
             startedDaysAgo: 38, completedDaysAgo: 12),
        Seed(id: 72, name: "Portal 2", coverID: "co1rs4", genres: ["Puzzle", "Platform"],
             platforms: ["PC"], status: .completed, addedDaysAgo: 78, rating: 5, startedDaysAgo: 62, completedDaysAgo: 55),
        Seed(id: 7342, name: "Inside", coverID: "co2fca", genres: ["Puzzle", "Indie"],
             platforms: ["Xbox Series X|S"], status: .completed, addedDaysAgo: 26, rating: 4, startedDaysAgo: 24,
             completedDaysAgo: 20),
        Seed(id: 7346, name: "The Legend of Zelda: Breath of the Wild", coverID: "co3p2d",
             genres: ["Adventure", "Role-playing (RPG)"], platforms: ["Nintendo Switch"], status: .completed,
             addedDaysAgo: 102, rating: 5, startedDaysAgo: 94, completedDaysAgo: 64),
        Seed(id: 228525, name: "Hades II", coverID: "coaknx", genres: ["Role-playing (RPG)", "Indie"],
             platforms: ["PC"], status: .shelved, addedDaysAgo: 36, progress: 16, startedDaysAgo: 34),
        Seed(id: 1942, name: "The Witcher 3: Wild Hunt", coverID: "coaarl", genres: ["Role-playing (RPG)", "Adventure"],
             platforms: ["PlayStation 5", "PC"], status: .abandoned, addedDaysAgo: 88, progress: 28, rating: 3,
             startedDaysAgo: 80),
    ]

    /// The demo backlog, most recently added first.
    static func demoBacklog(now: Date = .now) -> [BacklogEntry] {
        func daysAgo(_ days: Int) -> Date { now.addingTimeInterval(-Double(days) * 86_400) }
        return seeds.map { seed in
            BacklogEntry(
                id: UUID(uuidString: String(format: "00000000-0000-4000-8000-%012d", seed.id)) ?? UUID(),
                game: Game(
                    id: seed.id,
                    name: seed.name,
                    coverURL: URL(string: "https://images.igdb.com/igdb/image/upload/t_cover_big_2x/\(seed.coverID).jpg"),
                    platforms: seed.platforms,
                    genres: seed.genres,
                    gameModes: ["Single player"]
                ),
                status: seed.status,
                rating: seed.rating.map(Rating.init),
                sourceURL: seed.sourceURL.flatMap(URL.init(string:)),
                progressCurrent: seed.status == .completed ? 100 : seed.progress,
                addedAt: daysAgo(seed.addedDaysAgo),
                startedAt: seed.startedDaysAgo.map(daysAgo),
                completedAt: seed.status == .completed ? daysAgo(seed.completedDaysAgo ?? seed.addedDaysAgo - 1) : nil
            )
        }
        .sorted { $0.addedAt > $1.addedAt }
    }

    static func entry(_ gameID: Int, now: Date = .now) -> BacklogEntry {
        demoBacklog(now: now).first { $0.gameID == gameID } ?? demoBacklog(now: now)[0]
    }

    /// Hades as returned by search, for previews.
    static let hades = Game(
        id: 113112,
        name: "Hades",
        slug: "hades--1",
        summary: "A rogue-lite hack and slash dungeon crawler in which Zagreus, son of Hades the Greek god of the dead, attempts to escape his home and his oppressive father by fighting the souls of the dead through the various layers of the ever-shifting underworld.",
        releaseDate: Date(timeIntervalSince1970: 1_600_300_800),
        coverURL: URL(string: "https://images.igdb.com/igdb/image/upload/t_cover_big/cob9kr.jpg"),
        platforms: ["Xbox Series X|S", "PlayStation 4", "PC (Microsoft Windows)", "Nintendo Switch"],
        genres: ["Role-playing (RPG)", "Hack and slash/Beat 'em up", "Indie"],
        gameModes: ["Single player"]
    )

    static let hadesDetail = GameDetail(
        game: hades,
        screenshots: ["sc7nwy", "sc7nwz", "sc7nx0"].compactMap { URL(string: "https://images.igdb.com/igdb/image/upload/t_screenshot_big/\($0).jpg") },
        trailerURL: URL(string: "https://www.youtube.com/watch?v=YZZFlcE0fWE"),
        trailerVideoID: "YZZFlcE0fWE",
        developers: ["Supergiant Games"],
        publishers: ["Supergiant Games"],
        websites: [
            GameDetail.Website(type: "steam", url: URL(string: "https://store.steampowered.com/app/1145360")!),
            GameDetail.Website(type: "official website", url: URL(string: "https://www.supergiantgames.com/games/hades")!),
            GameDetail.Website(type: "wikipedia", url: URL(string: "https://en.wikipedia.org/wiki/Hades_(video_game)")!),
        ],
        playtime: GameDetail.Playtime(mainStory: .seconds(139_240), mainPlusExtras: .seconds(253_600), completionist: .seconds(542_700), submissions: 13)
    )

    /// A page of search results for previews.
    static var searchResults: [Game] {
        [hades] + demoBacklog().map(\.game).filter { $0.id != hades.id }
    }
}
