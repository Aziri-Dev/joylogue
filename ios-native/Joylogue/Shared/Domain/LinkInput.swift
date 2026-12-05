import Foundation

/// Validates what the user pasted or typed as a link (plan §2.7 step 1, `normalizeWebUrl` and
/// `extractSharedWebUrl` in `app/add.tsx`): http(s) only, no user info, a host with a dot.
/// A bare `youtu.be/…` gets `https://`. Text around a link ("Look at this https://…") is ignored.
nonisolated enum LinkInput {
    /// The first valid web link in `text`, or `nil`.
    static func normalizedURL(from text: String) -> URL? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        // A link inside other text: try every http(s) token first.
        let tokens = trimmed.split(whereSeparator: { $0.isWhitespace || $0 == "<" || $0 == ">" || $0 == "\"" })
            .map { String($0.drop(while: { "([{'".contains($0) })) }
        let linkTokens = tokens.filter { $0.lowercased().hasPrefix("http://") || $0.lowercased().hasPrefix("https://") }
        for token in linkTokens {
            if let url = validated(token.trimmingTrailingPunctuation()) { return url }
        }
        // A single word without a scheme (`youtu.be/abc`).
        guard linkTokens.isEmpty, tokens.count == 1 else { return nil }
        let candidate = trimmed.contains("://") ? trimmed : "https://\(trimmed)"
        return validated(candidate.trimmingTrailingPunctuation())
    }

    private static func validated(_ string: String) -> URL? {
        guard let url = URL(string: string),
              let host = SourceClassifier.validHost(of: url),
              host.contains("."), !host.hasPrefix("."), !host.hasSuffix(".")
        else { return nil }
        return url
    }
}

private extension String {
    /// "https://youtu.be/abc)." → "https://youtu.be/abc"
    nonisolated func trimmingTrailingPunctuation() -> String {
        var value = self
        while let last = value.last, "])},.!?;:'".contains(last) { value.removeLast() }
        return value
    }
}
