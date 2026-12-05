# Joylogue (native SwiftUI demo) – agent rules

## 1. Scope (read first)

- This folder is a **separate Swift 6 / SwiftUI demo app**. The Expo rules in `../AGENTS.md` and
  `../CLAUDE.md` **do not apply here**.
- **Never create, modify or delete files outside `ios-native/`.** Reading Expo files (the
  specification) is fine. Start Claude sessions with `ios-native/` as the working directory.
- Simulator only. Not for production: no App Store, no extensions, no accounts, no sync.
- No data migrations. When the SwiftData model changes, delete the app or launch with `-resetStore`.
- Languages: **English + German** only.
- The source of truth for scope and milestones is `../docs/swift-rewrite-plan.md`. Build milestones
  in order (M0 → M4) and don't start features from a later milestone.

Git: create every new `ios/…` branch from `main` (never from another milestone branch) and merge
it back into `main` when the milestone is done.

Toolchain: Xcode 27.2, iOS SDK 27.2, deployment target iOS 26.0, Swift 6 language mode, strict
concurrency `complete`, default actor isolation `MainActor`.

### Decisions that override the plan

Agent sessions never edit `../docs/swift-rewrite-plan.md` (it lives outside this folder); only the
owner updates it (v5 already reflects the single environment). These decisions win over it:

- **One environment only.** No Dev/Prod split: one scheme `Joylogue` (Debug/Release), one app
  xcconfig `Config/Joylogue.xcconfig`, bundle ID `com.andyaziri.joylogue`, URL scheme
  `joylogue-swift`, icon `AppIcon`, one Edge Function `igdb`. Ignore the plan's `igdb-dev`,
  `Joylogue Dev`, `joylogue-swift-dev` and "Dev and Prod side by side" (§0, §2.4, §2.5, §4 M0, §9).
- **Minimum-OS destination** is `OS=26.3.1` (the 26.3 runtime reports 26.3.1).
- **Primary buttons** use the opaque `.jlPrimary` style, not `.glassProminent` (glass failed the
  contrast audit). Glass stays on the tab bar and toolbars.
- **Empty/error states** use `StateView`, not `ContentUnavailableView` (it failed the Dynamic Type audit).
- **Search field** is on the Search tab with `.navigationBarDrawer(displayMode: .always)`. The
  search-results audit runs after submitting the query (the keyboard and UIKit's in-field clear
  button are then gone). Under two characters the Search tab shows **Browse** (platforms, genres).
- **Accessibility-audit exceptions** (`AccessibilityAuditTests.isKnownSystemIssue`, each caused by
  system UI, not our views): `.textClipped` on the system search field; `.contrast` on our text
  while it overlaps the navigation or tab bar (the iOS 26 scroll-edge fade is measured, not our
  colors); contrast findings without an element (text behind a bar that XCUITest can't resolve);
  on scrolled audits also element-less Dynamic Type / clipping findings (rows behind the bar). At
  the very end of a scroll view SwiftUI's accessibility frames lag behind what is drawn, so the
  last position of Detail, Settings and Browse is audited without `.contrast` (same tokens pass above).
  Scrolled audits use momentum-free drags (`alignBelowNavigationBar`, `nudgeDown`) and wait 1.5 s.
- **UI-test mode** keeps the tab bar expanded (`.tabBarMinimizeBehavior(.never)` under
  `-uiTesting`): when it minimizes at the end of a scroll, frames go stale and taps miss. It also
  hides TipKit tips and disables the review prompt. Toasts are not in the XCUITest hierarchy;
  assert their effect (they are VoiceOver announcements too).
- **No lazy grids for audited text.** `LazyVGrid` keeps the row heights it measured first, so its
  text fails the Dynamic Type audit. Small fixed sets and the status collection use a non-lazy
  `Grid` (3 → 2 → 1 columns); long lists use `List`.
- **Sheet actions live in the sheet's content** (`.jlPrimary` / `.jlSecondary` buttons), not in its
  toolbar: glass toolbar text buttons in sheets failed the contrast and Dynamic Type audits.
  Disabled `.jlPrimary` uses `textSecondary` on `surfaceElevated` instead of fading.
- **Text buttons** use `.jlSecondary` (accent text, ≥ 44 pt hit area).
- **Offline banner** is shown inside each screen's content (`.jlOfflineBanner`, below the
  navigation bar and search field), not as an inset on the `TabView`, which covered the search field.
- **Rating** edits a draft and writes it with Save (plus Remove rating / Cancel) instead of saving
  on the first tap like Expo, so VoiceOver users can adjust in half steps before committing.
- **Progress** asks "Mark as completed?" only when crossing from below 100 to 100 on a game that
  isn't completed yet.
- **Shelf** is a `List` of game-case rows (native swipe-to-delete and Edit on iOS 26); the Grid
  removes through Edit mode and the cover context menu. Playing Now cards are full width
  (view-aligned) so no card is ever half off screen.
- **Cover placeholder** is image-only (no decorative letter), and the hairline is drawn only over
  loaded artwork.
- **Demo backlog** (`PreviewFixtures`): Hades is IGDB 113112 and Hades II 228525 (Expo had them
  swapped/wrong), matching the recorded fixtures.
- **Extra launch arguments** `-simulateOffline` (offline demo) and `-onboarding` (gate in UI tests);
  see README.
- **Review prompt** (`RatingManager.shared`, M2): after a *completed* game is rated, never on the
  first launch, never in a session that showed a failure toast, at most once per app version.
- **Home (M2)**: Tonight's Pick puts the opaque `.jlPrimary` "Start playing" and a glass Shuffle
  circle in one `GlassEffectContainer`; Start playing announces "Now playing …" with a toast.
  "Because you liked" is one card (like Expo), with its text on the surface below the artwork.
  Rails fit whole cards (3 per width, 5 on regular width) with view-aligned scrolling, so no
  title is half off screen. "Popular on your platforms" [Could] is not built.
- **Settings** is pushed from a gear on the Home toolbar (not a sheet). Appearance applies live
  (`AppAppearance`); a `-appearance` launch argument still wins. "Show tips again" resets TipKit at
  the next launch (TipKit can only reset before `Tips.configure()`). "Reset demo data" replaces
  the library with the demo backlog and resets the pick and the checklist.
- **Onboarding (M2)**: welcome (cover wall) → platforms → first game → "Played it already?".
  "Skip for now" on every step finishes onboarding for good and keeps platforms already saved;
  a rating saves the first game as Completed, no rating as Want to play.
- **Game detail**: the trailer is a YouTube thumbnail that links out (Expo plays it inline); website
  links open in the browser. The description shows a complete excerpt with Read more instead of a
  five-line clamp (truncated text fails the Dynamic Type audit).
- **Browse** (Search tab, under two characters) is a plain `List` with one row per line of
  platform cards or genre pills (two per row, one at accessibility sizes). A `ScrollView` under the
  search drawer keeps accessibility frames offset by the drawer's height; one big row can't grow
  with Dynamic Type; a text-only row becomes a cell-sized element that fails the audit.
- **Feeds and browse lists** have an in-screen search (feeds) or none (browse results) but no
  Show/Sort filter menus from Expo.
- **Demo backlog**: Red Dead Redemption 2 and It Takes Two were saved 16 and 21 days ago (Expo: 6
  and 9) so "Still on your wishlist" shows in the demo. Under `-stubNetwork` Quick wins stays
  hidden (the fixtures have no playtimes for the demo's want-to-play games).
- **Deep links (M3)**: `game/<id>` pushes the detail on the *selected* tab (Back returns to where
  the user was); `backlog[/<status>]` replaces the Backlog stack; `add?url=` opens link import on
  Home; `tonight` pops Home to its root. Anything else does nothing. UI tests open links with
  `XCUIDevice.shared.system.open` (`XCUIApplication.open` relaunches the app).
- **Link import (M3)** is a pushed screen from a Home toolbar button (with `PasteLinkTip`), not a
  sheet. No confidence score (Gemini is cut): a result is *matched* when the best-ranked game's
  normalized title equals one of the extracted candidates, otherwise the user picks from the
  candidates; ties go to the primary candidate, then IGDB's order. Matched and needs-confirmation
  results are cached for 7 days in a JSON file in Caches (`FileLinkResolutionCache`), not in
  SwiftData (it isn't library data). No title or no results → Search, prefilled, with a kept-link
  banner; the link is used for the next game added there (quick add or detail), then dropped.
  Offline metadata fetches show an error with Retry instead of falling back.
- **Share cards (M3)** are always dark at a fixed text size (`.large`), 1080 × 1350 PNG, square
  corners. `ShareLink` sits in the detail and status-list toolbars and in a Settings "Share"
  section (Playing now, Top rated). A status list shares its own list (Playing → "Playing now");
  "All games" has no card. Under `-stubNetwork` covers aren't loaded, so cards show the placeholder.
- **Badges (M3, Could)**: "Spread the Word" counts an export of a card's image (its `Transferable`
  representation runs only when the user picks a destination; `ShareLink` has no completion
  callback, and a tap gesture doesn't reach toolbar items). What the backlog already earned at launch is stored silently (no wall of
  reveals); later unlocks queue a full-height reveal sheet (a medium detent leaves the dimmed
  screen drawn but hidden from accessibility, which the audit flags). Reveals are off in UI tests
  unless `-badgeReveals`; badge state is cleared whenever the library starts fresh (`-uiTesting`,
  `-seed`). Tiers are text plus 1–3 stars, never color alone. No polish shader.
- **Release alerts** (plan #32) are not built: no `NotificationManager`, no notification prompt.
- **Audits (M3)** needed no new `isKnownSystemIssue` exceptions: the system `PasteButton` and the
  glass toolbar share buttons passed; the share sheet itself (system UI) isn't audited. Audits that follow an add wait for the toast to
  leave (toasts aren't in the XCUITest tree, so their text reads as inaccessible).
- **Increase Contrast (M4)** is handled in the color sets, not in code: `JLTextSecondary` and
  `JLTextTertiary` have high-contrast variants equal to `textPrimary` (plan §3.1 finding 5 for
  every use, not only `jlSecondaryText()`); `JLControlBorder` (≥ 4.5:1) and `JLHairline` get
  stronger ones. `tools/contrast-check.py` checks them. **Reduce Transparency** drops the blurred
  artwork from `CoverBackdrop`; system glass adapts itself.
- **Accessibility settings in tests (M4)**: Increase Contrast, Reduce Transparency and Bold Text
  can't be set by launch arguments. Run the audit class (or the tour) with `-parallel-testing-enabled NO`
  on a dedicated simulator configured with `xcrun simctl ui <udid> increase_contrast enabled` and
  `xcrun simctl spawn <udid> defaults write com.apple.Accessibility <key> -bool YES`
  (`EnhancedBackgroundContrastEnabled` = Reduce Transparency, `EnhancedTextLegibilityEnabled` =
  Bold Text, `ReduceMotionEnabled`); the app reads them at launch. Never change the PRIMARY
  simulator this way. German or AX5 runs of whole classes use `TEST_RUNNER_UITEST_LANGUAGE=de` /
  `TEST_RUNNER_UITEST_CONTENT_SIZE=AX5` (`UITestApp`).
- **Audit exception (M4)**: with Reduce Transparency the iOS 26 tab bar's scroll-edge band is
  opaque and reaches about 14 pt above the tab bar's frame, so `isKnownSystemIssue` counts
  `tabBarScrollEdgeOverhang` (16 pt) above the bar as "under the bar" for `.contrast`. No other
  exceptions were added.
- **Motion (M4)**: `JLMotion` tokens only (0.2–0.4 s: `standard` 0.3, `quick` 0.25, `reveal` 0.4,
  `fade` 0.2). With Reduce Motion, toasts, the offline banner, Tonight's Pick, onboarding steps
  and the badge reveal crossfade (`JLMotion.standard(reduceMotion:)`); zoom pushes use `.automatic`.
- **Popover tips (M4)** are shown only while their screen is frontmost: `RootView` sets
  `showsPopoverTips` for Home (Home tab selected, nothing pushed, no sheet, no onboarding) and
  `jlPopoverTip(_:isShown:)` removes the modifier otherwise. A popover left presented under a
  pushed detail (deep link, link import) blocked the share sheet in the live check;
  `popoverTip(nil)` did not dismiss it.
- **Demo backlog ids (M4)**: every id and cover was checked against the live proxy. Breath of the
  Wild is 7346 (Expo's 1020 is Grand Theft Auto V).
- **String overrides (M4)**: an entry in `tools/locales/app-strings.json` with an Expo key wins
  over the Expo value (used for a few German fixes such as "Erneut versuchen").
- **Audit timing (M4)**: `audit()` waits for two identical screenshots (`waitForStableScreen`)
  instead of a fixed delay, and the Search tab waits for the drawer to settle before the refresh
  nudge. Under heavy host load (load average > 100 after hours of runs, freshly booted
  simulators) layout settled after the fixed 1.5 s and the same headings failed `.contrast`
  deterministically at stale frames. Check `uptime` before a full run; shut down unused
  simulators.
- **Live and demo tests (M4, opt-in)**: `LiveFlowTests` (`TEST_RUNNER_LIVE_UI=1`) runs link
  import, share cards and `simctl openurl` against the live proxy in the real app (tips and badge
  reveals on); `DemoRehearsalTests` (`TEST_RUNNER_DEMO=1`) drives the DEMO.md script for the
  backup recording. Both leave the on-disk store empty.

## 2. Layers and the ViewModel pattern

```
View (SwiftUI, no I/O) → ViewModel (@Observable, @MainActor, protocol + Impl + Preview)
   → Repository (protocol; hides the source; caches) → Service (URLSession, SwiftData)
```

- **Views never `import SwiftData` and never use `URLSession`.** They hold presentation state only
  (focus, presented sheets, namespaces). Check G enforces this.
- Every screen follows this shape:

  ```swift
  @MainActor protocol RatingViewModel: Observable {
      var state: LoadState<RatingScreen> { get }
      func save() async
  }
  @MainActor @Observable final class RatingViewModelImpl: RatingViewModel { init(library: LibraryRepository, gameID: Int) … }
  @MainActor @Observable final class RatingViewModelPreview: RatingViewModel { /* fixtures */ }

  struct RatingSheet<VM: RatingViewModel>: View { @State var viewModel: VM … }
  ```

  Views are generic over the protocol (not `any`), so Observation works and previews need no store
  and no network.
- `LoadState<T>` (`.loading`, `.loaded(T)`, `.empty`, `.failed(UserFacingError)`) drives skeleton,
  empty and error states on every screen.
- Repositories return `Sendable` value types and never expose `@Model` objects.
- DTOs are `Sendable`. A failed side effect (e.g. badge evaluation) never fails the write.
- SDK 27 note: `@State` is a macro. Don't give a `@State` property an initial value **and** assign it
  in `init`; see the `swiftui-whats-new-27` skill (`references/state-macro.md`).

## 3. Folders and naming

- `Joylogue/App/` composition root, router, deep links, launch arguments, configuration.
- `Joylogue/Features/<Feature>/` holds `<Feature>View.swift`, `<Feature>ViewModel.swift` (protocol,
  `Impl`, `Preview`) and feature-only helpers.
- `Joylogue/Shared/` only for code used by two or more features (`Domain/`, `Repositories/`,
  `DesignSystem/`, `Accessibility/`, `Tips/`).
- `Joylogue/Services/` for `Networking/`, `Persistence/`, `NetworkMonitor`, …
- One primary type per file; the file is named after the type.
- The Xcode project uses **file-system-synchronized folders**: adding a Swift file needs no project
  edit. Don't add files to `project.pbxproj` by hand.

## 4. Accessibility on every view (plan §3.6)

- Dynamic Type: text styles only (`JLFont`); check at `.accessibility5`; never limit titles to one
  line; switch to stacked layouts at accessibility sizes with `dynamicTypeSize.isAccessibilitySize`
  and `AnyLayout` (text inside `ViewThatFits` failed the Dynamic Type audit). Decorative glyphs are
  images, never `Text`.
- VoiceOver: labels describe the action and never contain "button" or "image"; combine related
  elements with `.accessibilityElement(children: .combine)`; headings get `.isHeader`; decorative
  images are hidden; sliders and rating controls get `accessibilityValue` and adjustable actions.
- Contrast per plan §3.1 in both appearances. Never use color alone (icon + label).
- Touch targets ≥ 44×44 pt. Every gesture has a tap alternative.
- Respect `@Environment(\.accessibilityReduceMotion)`.
- Every interactive control gets an `accessibilityIdentifier` from `A11yID`.

## 5. Design tokens only

Use `JLColor`, `JLFont`, `JLSpacing`, `JLRadius`. No hex colors, `Color(red:…)` or fixed font sizes
inside `Features/`. New colors are added as color sets (Any/Dark) and checked with
`tools/contrast-check.py`.

## 6. Previews

Every screen has `#Preview`s for **filled, empty, error and AX5**
(`.dynamicTypeSize(.accessibility5)`), backed by its `…ViewModelPreview`. Previews must compile.

## 7. Strings

Every user-facing string, including accessibility labels, lives in `Resources/Localizable.xcstrings`
with **en and de**. Prefer `LocalizedStringResource` for strings carried by non-view types. Run
`tools/check-localizations.sh` (no key without German). Imported Expo keys come from
`tools/import-locales.mjs`; re-running it keeps keys the app added itself.

## 8. Secrets policy

- `TWITCH_CLIENT_ID` / `TWITCH_CLIENT_SECRET` exist only as Supabase function secrets. Never set,
  read back, print or log them; never put them in the app, an xcconfig, Info.plist or Swift.
  The function reads them only with `Deno.env.get()`.
- Never print, store or use the Supabase `service_role` / `sb_secret_…` key.
- Only the public anon key goes into `Config/Joylogue.xcconfig` (it is public by design).
- Don't read `../.env.local`. `tools/secret-scan.sh` must pass.

## 9. Allowed singletons

`NetworkMonitor.shared`, `RatingManager.shared`, `NotificationManager.shared` [Could]. Everything
else is injected through `AppDependencies`, which swaps in stubs under `-uiTesting` / `-stubNetwork`.

## 10. Verification (plan §5), run from `ios-native/`

```bash
PRIMARY='platform=iOS Simulator,name=iPhone 17 Pro,OS=27.2'
MINOS='platform=iOS Simulator,name=iPhone 17e,OS=26.3.1'
xcodebuild -project Joylogue.xcodeproj -scheme "Joylogue" -destination "$PRIMARY" build test       # A + B (+ D/E)
xcodebuild -project Joylogue.xcodeproj -scheme "Joylogue" -configuration Release -destination "$MINOS" build  # F
deno fmt --check supabase/functions && deno lint supabase/functions \
  && deno check supabase/functions/*/index.ts && deno test supabase/functions/tests/              # C
tools/smoke-proxy.sh                                                                              # C (curl)
tools/secret-scan.sh                                                                              # G
grep -rlE 'import SwiftData|URLSession' Joylogue/Features --include='*View.swift'                 # G (must print nothing)
tools/check-localizations.sh                                                                      # H
tools/check-strings-catalog.sh                                                                    # H (code strings in the catalog; after a build)
python3 tools/contrast-check.py                                                                   # colors, incl. Increase Contrast
git -C .. status --short -- . ':!ios-native'                                                      # J (must print nothing)
```

## 11. Reference feature

`Features/Rating/` (built in M1) is the reference: small, complete, and covering every graded axis
(layers, previews, accessibility, localization, tests). Copy its shape for new features.

## 12. Apple Xcode agent skills

Use the skills exported with `xcrun agent skills export ~/.agents/skills` (Xcode 27.2), especially
`swiftui-specialist`, `swiftui-whats-new-27`, `modernize-tests` and `device-interaction`.
