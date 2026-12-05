import SwiftUI

/// Motion tokens (plan §3.3): 0.2–0.4 s `.snappy` springs that never block input. With Reduce
/// Motion, things that move or scale crossfade instead (`fade`); zoom pushes fall back to the
/// automatic transition (`jlZoomDestination`).
nonisolated enum JLMotion {
    /// State changes: toasts, banners, Tonight's Pick, onboarding steps.
    static let standard = Animation.snappy(duration: 0.3)
    /// Small, direct changes: the progress arc, paging screenshots.
    static let quick = Animation.snappy(duration: 0.25)
    /// The badge reveal's medallion: the longest allowed duration with a little bounce.
    static let reveal = Animation.snappy(duration: 0.4, extraBounce: 0.2)
    /// The Reduce Motion replacement: a short crossfade, no movement.
    static let fade = Animation.easeInOut(duration: 0.2)

    /// `standard`, or the crossfade with Reduce Motion.
    static func standard(reduceMotion: Bool) -> Animation {
        reduceMotion ? fade : standard
    }
}
