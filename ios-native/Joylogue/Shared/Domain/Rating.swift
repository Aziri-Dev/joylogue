import Foundation

/// A half-star rating from 0.5 to 5 (plan §1.1 #7, `lib/rating.ts`).
nonisolated struct Rating: Hashable, Comparable, Sendable {
    static let step = 0.5
    static let minimum = 0.5
    static let maximum = 5.0
    static let starCount = 5

    enum StarState: Equatable, Sendable {
        case empty, half, full
    }

    /// Always a multiple of 0.5 in `0.5…5`.
    let value: Double

    /// Rounds to the nearest half step and clamps to `0.5…5`. Non-finite input becomes 0.5.
    init(_ raw: Double) {
        guard raw.isFinite else {
            value = Self.minimum
            return
        }
        let stepped = (raw / Self.step).rounded() * Self.step
        value = min(Self.maximum, max(Self.minimum, stepped))
    }

    /// The rating under a touch at `x` in a row of stars `width` wide: `ceil(x / w · 10) · 0.5`,
    /// clamped to `0.5…5`.
    init(position x: Double, width: Double) {
        guard width > 0 else {
            self.init(Self.minimum)
            return
        }
        let progress = min(1, max(0, x / width))
        self.init((progress * 10).rounded(.up) * Self.step)
    }

    static func < (lhs: Rating, rhs: Rating) -> Bool { lhs.value < rhs.value }

    /// Labels by `ceil(r) - 1`: Rough, Okay, Good, Great, Masterpiece.
    var label: LocalizedStringResource {
        switch Int(value.rounded(.up)) {
        case ...1: "Rough"
        case 2: "Okay"
        case 3: "Good"
        case 4: "Great"
        default: "Masterpiece"
        }
    }

    /// "4" or "4.5" in the current locale ("4,5" in German).
    var formatted: String {
        value.formatted(.number.precision(.fractionLength(0...1)))
    }

    /// Fill of the 1-based `star`.
    func starState(for star: Int) -> StarState {
        let star = Double(star)
        if value < star - Self.step { return .empty }
        if value < star { return .half }
        return .full
    }

    func incremented() -> Rating { Rating(value + Self.step) }
    func decremented() -> Rating { Rating(value - Self.step) }

    static func starState(for star: Int, rating: Rating?) -> StarState {
        rating?.starState(for: star) ?? .empty
    }
}
