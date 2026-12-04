import Foundation
import Testing
@testable import Joylogue

struct RatingTests {
    @Test(arguments: [
        (0.0, 0.5), (0.2, 0.5), (0.74, 0.5), (0.76, 1.0), (3.24, 3.0), (3.26, 3.5), (4.5, 4.5), (5.0, 5.0), (9.0, 5.0),
        (-3.0, 0.5), (Double.nan, 0.5), (Double.infinity, 0.5),
    ])
    func `normalizes to half steps within 0.5 to 5`(raw: Double, expected: Double) {
        #expect(Rating(raw).value == expected)
    }

    @Test(arguments: [
        (0.5, "Rough"), (1.0, "Rough"), (1.5, "Okay"), (2.0, "Okay"), (2.5, "Good"), (3.0, "Good"),
        (3.5, "Great"), (4.0, "Great"), (4.5, "Masterpiece"), (5.0, "Masterpiece"),
    ])
    func `labels use ceil of the rating minus one`(value: Double, label: String) {
        var resource = Rating(value).label
        resource.locale = Locale(identifier: "en")
        #expect(String(localized: resource) == label)
    }

    @Test(arguments: [
        (0.0, 0.5), (1.0, 0.5), (24.0, 0.5), (24.1, 1.0), (120.0, 2.5), (121.0, 3.0), (239.9, 5.0), (240.0, 5.0), (300.0, 5.0),
    ])
    func `position maps to ceil of x over w times 10 halves`(x: Double, expected: Double) {
        #expect(Rating(position: x, width: 240).value == expected)
    }

    @Test func `zero width falls back to the minimum`() {
        #expect(Rating(position: 10, width: 0).value == 0.5)
    }

    @Test func `star states are full, half or empty`() {
        let rating = Rating(3.5)
        #expect((1...5).map(rating.starState(for:)) == [.full, .full, .full, .half, .empty])
        #expect(Rating.starState(for: 1, rating: nil) == .empty)
        #expect(Rating(0.5).starState(for: 1) == .half)
    }

    @Test func `increment and decrement stay in range`() {
        #expect(Rating(4.5).incremented().value == 5)
        #expect(Rating(5).incremented().value == 5)
        #expect(Rating(1).decremented().value == 0.5)
        #expect(Rating(0.5).decremented().value == 0.5)
    }

    @Test func `formats whole and half values`() {
        #expect(Rating(4).formatted == 4.0.formatted(.number.precision(.fractionLength(0...1))))
        #expect(Rating(4.5).formatted.count == 3)
    }
}
