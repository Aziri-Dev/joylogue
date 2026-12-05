import Testing
@testable import Joylogue

struct GameTitleExtractorTests {
    /// Real-world video and page titles → the first search candidate.
    @Test(arguments: [
        ("HELLDIVERS 2 - Official Launch Trailer | PS5 Games", "Helldivers 2"),
        ("Hades - Nintendo Switch Launch Trailer", "Hades"),
        ("Hades II - Official Early Access Launch Trailer", "Hades II"),
        ("Hades II | Early Access Launch Trailer", "Hades II"),
        ("The Witcher 3: Wild Hunt - Official Launch Trailer", "The Witcher 3: Wild Hunt"),
        ("ELDEN RING NIGHTREIGN – Gameplay Reveal Trailer", "Elden Ring Nightreign"),
        ("Hollow Knight: Silksong - Release Date Trailer", "Hollow Knight: Silksong"),
        ("Ghost of Yōtei – Story Trailer | PS5 Games", "Ghost of Yōtei"),
        ("Clair Obscur: Expedition 33 - Official Launch Trailer | Xbox Games Showcase 2025", "Clair Obscur: Expedition 33"),
        ("Cyberpunk 2077: Phantom Liberty — Official Teaser Trailer 4K", "Cyberpunk 2077: Phantom Liberty"),
        ("Baldur's Gate 3 - Official Launch Trailer #BG3", "Baldur's Gate 3"),
        ("Official Trailer | Stardew Valley", "Stardew Valley"),
        ("Split Fiction - Official Gameplay Trailer (4K) | Nintendo Switch 2", "Split Fiction"),
        ("FINAL FANTASY VII REBIRTH – Launch Trailer", "Final Fantasy VII Rebirth"),
        ("Grand Theft Auto VI Trailer 1", "Grand Theft Auto VI"),
        ("Marvel's Spider-Man 2 - Launch Trailer | PS5 Games", "Marvel's Spider-Man 2"),
        ("DOOM: The Dark Ages - Official Gameplay Trailer (4K)", "DOOM: The Dark Ages"),
        ("[4K] Red Dead Redemption 2 Official Trailer #3", "Red Dead Redemption 2"),
        ("It Takes Two – Official Gameplay Trailer™", "It Takes Two"),
        ("Celeste — Steam", "Celeste"),
        ("Death Stranding 2: On the Beach - State of Play Trailer | PS5 Games", "Death Stranding 2: On the Beach"),
        ("Mario Kart World – Nintendo Switch 2 – Nintendo Direct 4.2.2025", "Mario Kart World"),
        ("Hades on Steam", "Hades"),
    ])
    func `extracts the game name`(title: String, expected: String) {
        #expect(GameTitleExtractor.detect(title: title).primary == expected)
    }

    @Test func `adds the part before a colon as an alternate`() {
        let detection = GameTitleExtractor.detect(title: "Cyberpunk 2077: Phantom Liberty - Official Trailer")
        #expect(detection.candidates == ["Cyberpunk 2077: Phantom Liberty", "Cyberpunk 2077"])
    }

    @Test func `keeps at most three candidates`() {
        let detection = GameTitleExtractor.detect(title: "Hollow Knight: Silksong - Team Cherry #silksong #metroidvania #indie")
        #expect(detection.candidates.count == GameTitleExtractor.maxCandidates)
        #expect(detection.candidates == ["Hollow Knight: Silksong", "Hollow Knight", "Team Cherry"])
    }

    @Test func `drops the channel name and uses non-generic hashtags`() {
        let detection = GameTitleExtractor.detect(title: "this game is unreal 😭🔥 #hades #gaming #fyp | Supergiant Games", authorName: "Supergiant Games")
        #expect(detection.candidates == ["this game is unreal", "hades"])
    }

    @Test(arguments: [
        ("HELLDIVERS 2 - Official Launch Trailer | PS5 Games", "playstation 5"),
        ("Split Fiction | Nintendo Switch 2", "nintendo switch 2"),
        ("Hades - Nintendo Switch Launch Trailer", "nintendo switch"),
        ("Starfield – Xbox Series X|S", "xbox series"),
        ("Celeste — Steam", "pc"),
        ("Hades II - Official Early Access Launch Trailer", nil),
        ("Spider-Man 2 PCB teardown", nil),
    ] as [(String, String?)])
    func `detects a platform hint`(title: String, hint: String?) {
        #expect(GameTitleExtractor.detect(title: title).platformHint == hint)
    }

    @Test func `uses a platform channel as the hint`() {
        #expect(GameTitleExtractor.detect(title: "Astro Bot - Launch Trailer", authorName: "PlayStation").platformHint == "playstation")
    }

    @Test(arguments: ["", "   ", "Official Trailer", "4K | PS5", "🔥🔥🔥 #gaming #fyp"])
    func `finds nothing in pure noise`(title: String) {
        #expect(GameTitleExtractor.detect(title: title).candidates.isEmpty)
    }

    @Test(arguments: [
        ("HELLDIVERS 2", "Helldivers 2"),
        ("GHOST OF YŌTEI", "Ghost of Yōtei"),
        ("METAL GEAR SOLID V", "Metal Gear Solid V"),
        ("DOOM: The Dark Ages", "DOOM: The Dark Ages"),
        ("Hades", "Hades"),
    ])
    func `title-cases shouting names only`(input: String, expected: String) {
        #expect(GameTitleExtractor.titleCasedIfShouting(input) == expected)
    }
}

struct TitleMatcherTests {
    private func game(_ id: Int, _ name: String, _ platforms: [String] = []) -> Game {
        Game(id: id, name: name, platforms: platforms)
    }

    @Test(arguments: [
        ("Baldur's Gate 3", "baldurs gate 3"),
        ("BALDUR’S GATE 3", "baldurs gate 3"),
        ("Ghost of Yōtei", "ghost of yotei"),
        ("The Witcher 3: Wild Hunt", "the witcher 3 wild hunt"),
        ("  Hades -- II!! ", "hades ii"),
        ("ＦＩＮＡＬ", "final"),
    ])
    func `normalizes titles`(input: String, expected: String) {
        #expect(TitleMatcher.comparable(input) == expected)
    }

    @Test func `exact titles rank first`() {
        let games = [game(1, "Hades Fan Remake"), game(2, "Hades II"), game(3, "Hades")]
        #expect(TitleMatcher.rank(games, titles: ["HADES"], platformHint: nil).map(\.id) == [3, 1, 2])
    }

    @Test func `the platform hint breaks ties between exact titles`() {
        let games = [game(80529, "Hades", ["PC (Microsoft Windows)"]), game(113112, "Hades", ["PlayStation 5", "Nintendo Switch"])]
        #expect(TitleMatcher.rank(games, titles: ["Hades"], platformHint: "nintendo switch").map(\.id) == [113112, 80529])
        #expect(TitleMatcher.rank(games, titles: ["Hades"], platformHint: nil).map(\.id) == [80529, 113112], "Otherwise IGDB's order stays")
    }

    @Test func `an exact title beats a platform match`() {
        let games = [game(1, "Hades Deluxe", ["PlayStation 5"]), game(2, "Hades", ["PC (Microsoft Windows)"])]
        #expect(TitleMatcher.rank(games, titles: ["Hades"], platformHint: "playstation 5").first?.id == 2)
    }

    @Test func `the primary title beats an alternate`() {
        let games = [game(1, "Cyberpunk 2077"), game(2, "Cyberpunk 2077: Phantom Liberty")]
        let ranked = TitleMatcher.rank(games, titles: ["Cyberpunk 2077: Phantom Liberty", "Cyberpunk 2077"], platformHint: nil)
        #expect(ranked.map(\.id) == [2, 1])
    }

    @Test func `keeps IGDB order without any match`() {
        let games = [game(5, "A"), game(4, "B"), game(3, "C")]
        #expect(TitleMatcher.rank(games, titles: ["Z"], platformHint: "pc").map(\.id) == [5, 4, 3])
    }

    @Test func `exact match ignores case and punctuation`() {
        #expect(TitleMatcher.isExactMatch(game(1, "Marvel's Spider-Man 2"), titles: ["MARVELS SPIDER MAN 2"]))
        #expect(!TitleMatcher.isExactMatch(game(1, "Hades II"), titles: ["Hades 2"]))
    }
}
