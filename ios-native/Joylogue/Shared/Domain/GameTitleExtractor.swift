import Foundation

/// What `GameTitleExtractor` found in a link's title.
nonisolated struct TitleDetection: Equatable, Sendable {
    /// Up to three search strings, best first.
    var candidates: [String]
    /// A lower-cased platform fragment ("playstation 5", "nintendo switch", "pc") matched against
    /// IGDB platform names with `contains`.
    var platformHint: String?

    var primary: String? { candidates.first }
}

/// Turns a video or page title into game-name candidates without a server (plan §2.7 step 3,
/// replacing Expo's Gemini detection). It drops trailer vocabulary ("Official Launch Trailer"),
/// platform suffixes ("| PS5 Games"), resolutions, bracketed tags, hashtags, emoji and the
/// channel name, then picks the first segment that still has a name in it. All-caps names are
/// title-cased ("HELLDIVERS 2" → "Helldivers 2"), keeping Roman numerals.
///
/// Alternates (used when the first search finds nothing, and for exact-title ranking): the part
/// before a colon, the next meaningful segment and non-generic hashtags.
nonisolated enum GameTitleExtractor {
    static let maxCandidates = 3

    static func detect(title rawTitle: String, authorName: String? = nil) -> TitleDetection {
        let platformHint = platformHint(in: rawTitle) ?? authorName.flatMap(platformHint(inAuthor:))
        var text = removingEmoji(from: rawTitle)
        let hashtags = firstGroups(of: hashtag, in: text)
        text = replacing(hashtag, in: text, with: " ")
        text = replacing(bracketed, in: text, with: " ")

        let author = authorName.map(comparable)
        let segments = replacing(segmentSeparator, in: text, with: segmentMarker)
            .components(separatedBy: segmentMarker)
            .map(cleaned)
            .filter { segment in
                guard segment.contains(where: { $0.isLetter || $0.isNumber }) else { return false }
                // "| Supergiant Games": the channel's own name is never the game.
                return author == nil || comparable(segment) != author
            }

        var candidates: [String] = []
        func append(_ value: String) {
            let value = value.trimmingCharacters(in: trimSet)
            guard value.count >= 2, !candidates.contains(where: { comparable($0) == comparable(value) }) else { return }
            candidates.append(value)
        }
        if let primary = segments.first.map(titleCasedIfShouting) {
            append(primary)
            // "Cyberpunk 2077: Phantom Liberty" → also "Cyberpunk 2077".
            if let colon = primary.firstIndex(of: ":") {
                append(String(primary[..<colon]))
            }
        }
        for segment in segments.dropFirst() { append(titleCasedIfShouting(segment)) }
        for tag in hashtags where !genericHashtags.contains(tag.lowercased()) { append(tag) }

        return TitleDetection(candidates: Array(candidates.prefix(maxCandidates)), platformHint: platformHint)
    }

    // MARK: - Cleaning

    // `NSRegularExpression` (not Swift `Regex`): it supports the lookbehind used for whole words
    // and is `Sendable`, so the compiled patterns can be static.
    private static let hashtag = regex(#"#([\p{L}\p{N}_]+)"#)
    private static let bracketed = regex(#"\[[^\]]*\]|\([^)]*\)|【[^】]*】|「[^」]*」"#)
    /// " - ", " – ", " — " (with spaces, so "Spider-Man" survives), "|", "｜", "•", " // ".
    private static let segmentSeparator = regex(#"\s+[-–—]+\s+|\s*[|｜•]\s*|\s+//\s+"#)
    private static let marks = regex(#"[™®©]"#)

    /// Separators become this control character (it can't occur in a title), then split.
    private static let segmentMarker = "\u{1F}"

    private static let trimSet = CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: ":-–—,.!?|~*\"'"))

    /// Trailer vocabulary: optional qualifiers followed by "trailer"/"teaser" and a number.
    private static let trailerPhrase = #"((official|launch|gameplay|reveal|announce(ment)?|announcement|story|cinematic|release\s+date|date\s+announce(ment)?|teaser|final|extended|world\s+premiere|early\s+access|accolades|overview|cgi|live[\s-]action|animated|character|feature|first\s+look|new|full|launch\s+date|pre-?order|\d+(st|nd|rd|th)?\s+anniversary)\s+)*(trailer|teaser)(\s*#?\d+)?"#

    /// Standalone noise, removed as whole words.
    private static let noisePhrases = [
        trailerPhrase,
        #"official"#, #"gameplay"#, #"walkthrough"#, #"first\s+look"#, #"reveal(ed)?"#, #"announcement"#,
        #"release\s+date"#, #"early\s+access"#, #"world\s+premiere"#, #"in-engine"#, #"4k"#, #"8k"#, #"hdr"#,
        #"uhd"#, #"1080p"#, #"60\s?fps"#, #"ps[45]\s+games?"#, #"ps[45]"#, #"playstation\s*[45]"#,
        #"xbox\s+series\s+x\s*\|?\s*s"#, #"xbox\s+series\s+[xs]"#, #"xbox\s+one"#, #"xbox\s+games\s+showcase(\s+\d{4})?"#,
        #"nintendo\s+switch\s*2"#, #"nintendo\s+switch"#, #"nintendo\s+direct(\s+[\d.]+)?"#, #"state\s+of\s+play"#,
        #"the\s+game\s+awards(\s+\d{4})?"#, #"summer\s+game\s+fest(\s+\d{4})?"#, #"gamescom(\s+\d{4})?"#,
        #"pc\s+games?"#, #"on\s+steam"#, #"steam"#,
    ]

    private static let noise = wholeWords(noisePhrases.joined(separator: "|"))

    private static func cleaned(_ segment: String) -> String {
        var value = replacing(noise, in: segment, with: " ")
        value = replacing(marks, in: value, with: "")
        value = value.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        return value.trimmingCharacters(in: trimSet)
    }

    private static let genericHashtags: Set<String> = [
        "gaming", "gamer", "games", "game", "videogames", "videogame", "fyp", "foryou", "foryoupage", "viral",
        "trailer", "gameplay", "ps5", "ps4", "playstation", "xbox", "nintendo", "nintendoswitch", "switch",
        "pc", "pcgaming", "steam", "shorts", "reels", "tiktok", "indiegame", "indiegames", "indie", "fy",
    ]

    // MARK: - Casing

    private static let romanNumerals: Set<String> = ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI", "XII", "XIII", "XIV", "XV", "XVI"]
    private static let smallWords: Set<String> = ["of", "the", "a", "an", "and", "or", "in", "on", "at", "to", "for", "vs"]

    /// "HELLDIVERS 2" → "Helldivers 2", "FINAL FANTASY VII REBIRTH" → "Final Fantasy VII Rebirth".
    /// Names with any lower-case letter ("DOOM: The Dark Ages") are kept as written.
    static func titleCasedIfShouting(_ value: String) -> String {
        let letters = value.filter(\.isLetter)
        guard letters.count >= 2, letters.allSatisfy({ !$0.isLowercase }), letters.contains(where: \.isUppercase) else { return value }
        let words = value.split(separator: " ", omittingEmptySubsequences: true).map(String.init)
        return words.enumerated().map { index, word in
            let bare = word.trimmingCharacters(in: .punctuationCharacters)
            if romanNumerals.contains(bare) || word.contains(where: \.isNumber) { return word }
            let lower = word.lowercased()
            if index > 0, smallWords.contains(lower) { return lower }
            return lower.prefix(1).uppercased() + lower.dropFirst()
        }
        .joined(separator: " ")
    }

    // MARK: - Platform hint

    private static let platformPatterns: [(regex: NSRegularExpression, hint: String)] = [
        (wholeWords(#"nintendo\s+switch\s*2|switch\s*2"#), "nintendo switch 2"),
        (wholeWords(#"nintendo\s+switch"#), "nintendo switch"),
        (wholeWords(#"ps5|playstation\s*5"#), "playstation 5"),
        (wholeWords(#"ps4|playstation\s*4"#), "playstation 4"),
        (wholeWords(#"xbox\s+series"#), "xbox series"),
        (wholeWords(#"xbox\s+one"#), "xbox one"),
        (wholeWords(#"playstation"#), "playstation"),
        (wholeWords(#"xbox"#), "xbox"),
        (wholeWords(#"pc|steam"#), "pc"),
    ]

    static func platformHint(in title: String) -> String? {
        let range = NSRange(title.startIndex..., in: title)
        return platformPatterns.first { $0.regex.firstMatch(in: title, range: range) != nil }?.hint
    }

    /// Channel names: "PlayStation", "Xbox", "Nintendo of America".
    private static func platformHint(inAuthor author: String) -> String? {
        let lower = author.lowercased()
        if lower.contains("playstation") { return "playstation" }
        if lower.contains("xbox") { return "xbox" }
        if lower.contains("nintendo") { return "nintendo" }
        return nil
    }

    // MARK: - Helpers

    private static func comparable(_ value: String) -> String { TitleMatcher.comparable(value) }

    private static func removingEmoji(from value: String) -> String {
        String(String.UnicodeScalarView(value.unicodeScalars.filter { scalar in
            if scalar.properties.isEmojiPresentation { return false }
            switch scalar.value {
            case 0x200D, 0xFE0F, 0x2600...0x27BF, 0x1F000...0x1FAFF: return false
            default: return true
            }
        }))
    }

    private static func regex(_ pattern: String) -> NSRegularExpression {
        // The patterns are constants; a typo is a programmer error caught by the unit tests.
        try! NSRegularExpression(pattern: pattern, options: [.caseInsensitive])
    }

    /// `pattern` as whole words (not inside a longer word or number).
    private static func wholeWords(_ pattern: String) -> NSRegularExpression {
        regex(#"(?<![\p{L}\p{N}])(?:"# + pattern + #")(?![\p{L}\p{N}])"#)
    }

    private static func firstGroups(of regex: NSRegularExpression, in text: String) -> [String] {
        regex.matches(in: text, range: NSRange(text.startIndex..., in: text)).compactMap { match in
            Range(match.range(at: 1), in: text).map { String(text[$0]) }
        }
    }

    private static func replacing(_ regex: NSRegularExpression, in text: String, with replacement: String) -> String {
        regex.stringByReplacingMatches(
            in: text,
            range: NSRange(text.startIndex..., in: text),
            withTemplate: NSRegularExpression.escapedTemplate(for: replacement)
        )
    }
}
