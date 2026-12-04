# Joylogue: native iOS rebuild plan (Swift 6 + SwiftUI)

> **Status: FINAL (v4).** All open questions are answered (§11).
>
> **What this is:** a course demo for iOS Advanced. It is a SwiftUI app that runs **on the iOS Simulator** and gets game data from the Twitch/IGDB API through a small Supabase proxy. It is **not for production**: no App Store release, no data migration, no extensions, **English + German only**. One developer builds it with Claude.
>
> **Reference app:** this repo (Expo SDK 57, React Native, TypeScript) is the specification. Its `AGENTS.md` and `CLAUDE.md` describe the Expo app and do **not** apply to the Swift project.

---

## 0. Key decisions

| Topic | Decision | Why |
|---|---|---|
| Scope | A single SwiftUI app target, run on the simulator. **Out of scope:** widgets, Siri, App Intents, the Share Extension, Spotlight, StoreKit, push notifications, accounts, sync, analytics, migrations, the App Store. | Decided: a demo that works on the simulator with the Twitch/IGDB API. |
| Location | **`ios-native/`** inside this repo. The Expo app is left intact (§2.1.1). | Decided. The name doesn't collide with Expo's gitignored `/ios` prebuild output. |
| Bundle IDs | Prod `com.andyaziri.joylogue`, Dev `com.andyaziri.joylogue.dev`. URL schemes `joylogue-swift` and `joylogue-swift-dev`. | Decided. The schemes are deliberately different from the live app's `joylogue://`. |
| Toolchain | Xcode 27.2 (27B52), iOS SDK 27.2. Simulator runtimes: iOS 26.3 and 27.2. | Checked with `xcodebuild -version` and `xcrun --show-sdk-version`. |
| **Deployment target** | **iOS 26.0** | iOS 26 is the first release with Liquid Glass (`glassEffect`, glass tab bars and toolbars, `backgroundExtensionEffect`, `tabBarMinimizeBehavior`). The other APIs used are older: zoom transitions (18), SwiftData `#Unique` (18), TipKit (17), `performAccessibilityAudit` (17). Nothing needs iOS 27. The 26.3 runtime lets us check the minimum version. |
| UI | SwiftUI only, SF Symbols, no web views (the trailer is a thumbnail that links out to YouTube). No UIKit is needed. | Course constraint. |
| Local store | **SwiftData** in the app's own container. No migration plan: when the model changes, delete the app or launch with `-resetStore`. | It's the course default and works with in-memory previews and tests. The schema is small. |
| Backend | One **Supabase Edge Function** (`igdb`) that acts as the IGDB proxy and only answers an allowlist of routes. | Keeps the Twitch credentials off the device. |
| Tabs | **Home · Backlog · Search** (`Tab(role: .search)`) | The Expo **Shared** tab was entirely social, so it's cut. Badges stay on the Home toolbar trophy. |
| Languages | English + German, in a String Catalog imported from the Expo translations. | Decided. |
| Who builds it | One developer + Claude, one Claude session per milestone (§10), with no team split. | Decided. |

---

## 1. Feature inventory and parity table

**Sources read:**
- every route in `app/` and every handler in `app/api/**`
- `server/igdb.ts` and `server/link-resolution.ts`
- `db/*`, `lib/*` and `hooks/*`
- the `components/*` that routes use
- `widgets/*`
- `localization/resources.ts`
- `app.json` and `app.config.ts`
- `docs/*`
- the screenshots in `assets/screenshots/important-flows-clean-2026-10-09/`

**Legend:**
- **Decision:** Port (same behavior), Replace (same goal, different technology), New, or Cut.
- **Priority:** Must, Should or Could. Milestones are described in §4.

### 1.1 Core loop: save → organize → progress → complete → rate

| # | Feature: what it does | Current code | External dep | Swift equivalent | Decision | Prio | M |
|---|---|---|---|---|---|---|---|
| 1 | **Five statuses**: want-to-play, playing, completed, shelved, abandoned, shown with the SF Symbols `bookmark.fill`, `play.fill`, `checkmark.circle.fill`, `archivebox.fill` and `xmark.circle.fill` | `db/schema.ts`, `components/status-options.ts` | – | `BacklogStatus` enum + `StatusPill` (icon + text, never color alone) | Port | Must | M1 |
| 2 | **Status rules**: entering *playing* sets `startedAt` once. Entering *completed* sets `completedAt` once and sets progress to the total. Leaving a status never clears dates or progress. | `db/repository.ts` `updateBacklogStatus` | – | `StatusTransition` (pure, tested). This also fixes an Expo inconsistency: its upsert path reset dates and progress. | Port | Must | M1 |
| 3 | **Status menu** on game detail (5 options, check on the current one) | `components/status-menu.ios.tsx` | – | `Menu { Picker }` with `.buttonStyle(.glassProminent)`, plus a `contextMenu` on covers | Port | Must | M1 |
| 4 | **Save to backlog**: upserts the game and creates a backlog item (UUID, `addedAt`, optional `sourceUrl`). Badges are evaluated after every change. | `saveGameToBacklog` | IGDB | `LibraryRepository.save(game:status:source:)` | Port | Must | M1 |
| 5 | **Remove a game**: doesn't exist in Expo | – | – | Swipe-to-delete, a delete button in Edit mode, and "Remove from backlog" on detail | New | Must | M1 |
| 6 | **Progress sheet**: a 360° arc you drag from 0 to 100, with detents every 25% and 10%. Reaching 100 asks "Mark as completed?", then "Rate it?", then opens Rating. | `app/progress.tsx`, `components/progress-arc.tsx` | – | `ProgressArcControl` (DragGesture, adjustable action, Stepper alternative) in a sheet with detents | Port | Must | M1 |
| 7 | **Half-star rating** from 0.5 to 5. Labels by `ceil(r)-1`: Rough, Okay, Good, Great, Masterpiece. Tap or drag. "Remove rating". | `app/rating.tsx`, `lib/rating.ts`, `rating-scrubber.tsx` | – | `HalfStarRatingControl` | Port | Must | M1 |
| 8 | **Game detail**: blurred hero with cover, stars, title, Save button or status menu, source row, progress card, details, description | `components/game-detail-screen.tsx` | IGDB `/games/:id` | `GameDetailView` + zoom transition + `backgroundExtensionEffect()` + skeleton | Port | Must | M1 |
| 9 | **Search**: minimum 2 characters, 300 ms debounce, 12 per page, ranked by platform. Filters: backlog, release, sort. Quick add. | `(search)/index.tsx`, `use-game-search.ts` | IGDB `/search` | `.searchable` + `.task(id:)` debounce, infinite list, toolbar `Menu` | Port | Must | M1 |
| 10 | **Backlog tab**: Playing Now carousel, All games shelf, 2×2 status cards with counts | `(backlog)/index.tsx` | – | `ScrollView` + `.scrollTargetBehavior(.viewAligned)` + `scrollTransition` | Port | Must | M1 |
| 11 | **Status collection**: search, Grid or Shelf view, filters (rating; source: TikTok, YouTube, Instagram, other, manual), sort (recent, rating, title) | `status/[status].tsx`, `lib/backlog-filters.ts` | – | `LazyVGrid` (1 column at accessibility sizes), toolbar menus, `EditButton` | Port | Must | M1 |
| 12 | **Preferred platforms**: a ranking input used throughout the app | `lib/platform-preferences.ts` | – | `PreferencesRepository` + `PlatformPreference` ranker (regexes ported as-is) | Port | Must | M1 |
| 13 | Haptics (Pulsar presets) | `lib/haptics*.ts` | Pulsar | `.sensoryFeedback` (§3.5; the simulator plays no haptics, but the code is in place) | Replace | Should | M1+ |
| 14 | Toasts ("Ready to play", errors) | Burnt | Burnt | `ToastBanner` + VoiceOver announcement | Replace | Should | M1 |

### 1.2 Home and discovery

| # | Feature | Current code | External dep | Swift equivalent | Decision | Prio | M |
|---|---|---|---|---|---|---|---|
| 15 | **Tonight's Pick**: want-to-play games ranked by platform, with the pick saved. Shows first platform · ~N h. "Start playing" moves on to the next game; Shuffle cycles through candidates in a fixed order (Pro-only in Expo). | `components/tonights-pick.tsx` | IGDB playtime | `TonightsPickEngine` (pure). Shuffle is free. | Port | Must | M2 |
| 16 | Getting Started checklist (save a game; pick what you're playing) | `getting-started.tsx` | – | `GettingStartedCard` | Port | Should | M2 |
| 17 | **Coming Soon** rail (hypes ≥ 20, within 365 days) + feed | `upcoming-games-rail.tsx`, `/feed` | IGDB `/upcoming` | `HomeRail` + `FeedView` | Port | Should | M2 |
| 18 | **Because you liked**: similar games to your highest-rated completed game, excluding ones you track | `game-recommendation-feature.tsx` | IGDB `/recommendations` | `RecommendationFeatureCard` | Port | Should | M2 |
| 19 | **Still on your wishlist**: want-to-play games saved ≥ 14 days ago, oldest first, rotated daily, 3 shown | `forgotten-saves.tsx` | – | `ForgottenSavesEngine` | Port | Should | M2 |
| 20 | **Quick wins**: main story ≤ 12 h, shortest first | `use-quick-win-games.ts` | IGDB `/playtimes` | `QuickWinsEngine` + rail | Port | Should | M2 |
| 21 | Popular on your platforms (+ 8-second Undo) | `platform-discovery.tsx` | IGDB `/platform` | rail + `UndoBanner` | Port | Could | M2 |
| 22 | Browse by genre (23) and platform (6 featured + full list) | `genre/`, `platform/`, `platforms.tsx` | IGDB | `BrowseView`, `PlatformListView` | Port | Should | M2 |
| 23 | Playtime estimates, screenshots viewer, trailer, website links | detail | IGDB | `PlaytimeRow`, full-screen pager with zoom, YouTube thumbnail + `Link`, `Link` rows | Port / Replace | Should | M2 |
| 24 | Friends are playing | `friends-playing-rail.tsx` | Supabase | – | Cut | – | – |

### 1.3 Onboarding, settings, sharing, extras

| # | Feature | Current code | External dep | Swift equivalent | Decision | Prio | M |
|---|---|---|---|---|---|---|---|
| 25 | **Onboarding**: welcome → platforms → first game → "Played it already?" (+ notifications and paywall steps in Expo) | `app/(onboarding)/*` | IGDB, OneSignal, RevenueCat | `OnboardingFlow` with Skip on every step; once skipped, it's never shown again. The notifications and paywall steps are cut. | Port (trimmed) | Must | M1 (gate) / M2 |
| 26 | **Settings** | `app/(settings)/index.tsx` | RevenueCat, Supabase | `SettingsView`: preferred platforms, appearance (Dark default / System / Light), language (opens system Settings), Rate the app (`requestReview`), Send feedback (mailto with version and device), Show tips again, Reset demo data, version | Port | Must | M2 |
| 27 | **Add from a link** (`/add`): paste a URL, resolve it to a game, keep the source | `app/add.tsx`, `lib/link-resolver.ts` | Gemini, link-resolver service | **In-app, on-device:** `LPMetadataProvider` / YouTube oEmbed gets the title → heuristics extract the game name → IGDB search → candidates → save with `sourceURL`. If nothing matches, it falls back to Search with the source kept. | Replace | Should | M3 |
| 28 | Source row ("Saved from YouTube · Open original post") and source filter | `lib/game-source.ts`, `game-source-row.tsx` | – | `SourceClassifier` (one exact-domain matcher) | Port | Must | M1 |
| 29 | **Sharing** (Expo: invite QR code and shared library) | `app/share.tsx` | Supabase | `ShareLink` with an `ImageRenderer` **game card** and **list card**, plus a `joylogue-swift://game/<id>` deep link | Replace | Should | M3 |
| 30 | Deep links | `+native-intent.ts` | – | `.onOpenURL` → `AppRouter` (tested with `xcrun simctl openurl`) | Port | Should | M3 |
| 31 | **Badges**: 10 badges, tiers standard/bronze/silver/gold, never revoked. Gallery, detail, reveal. | `lib/badges.ts`, `app/(badges)/*`, `badge-reveal.tsx` | – | `BadgeEngine` + screens. "Passed It On" (social) becomes "Spread the Word" (first share). The polish shader is optional. | Port | Could | M3 |
| 32 | Release alerts (09:00 local on release day) | `lib/release-alert.ts` | expo-notifications | Local `UNCalendarNotificationTrigger` + pre-permission sheet (local notifications work on the simulator) | Port | Could | M3 |
| 33 | Feature discovery | – | – | **TipKit** (Shuffle, long-press status, paste a link) | New | Should | M2 |
| 34 | Localization: 705 keys in each of en, de, fr and es | `localization/resources.ts` | i18next | String Catalog with **en + de**, imported by a script | Port | Must | M0 |
| 35 | Dev demo backlog (12 sample games) | `constants/backlog-preview.ts` | – | `PreviewFixtures` + launch argument `-seed demo` | Port | Must | M1 |

### 1.4 Cut

The following are **cut**:
- **Widgets** (Quick Save, Playing Now, Tonight's Pick), the **Share Extension**, **Siri / App Intents / Spotlight**: out of scope for a simulator-only demo.
- **Social:** the Shared tab, friends, invites, recommendations, friend comparison, profile and avatar.
- **Third-party services:** OneSignal, PostHog, RevenueCat, the paywall and Pro gates, the 10-game free limit, the monthly link-detection limit, and game facts (Gemini and Wikipedia).
- **Other:** backup export and import, universal links, es/fr, Glow Lab, and unused Expo leftovers (`share-ticket-3d`, `peelable-badge-medallion`, `expo-quick-actions`).
- **Permissions:** the stale location and photo-library usage strings are dropped.

---

## 2. Target architecture

### 2.1 Folder layout

```
joylogue/                             this repo (Expo app, left intact)
└─ ios-native/
   ├─ AGENTS.md                       Swift rules (§2.8); overrides ../AGENTS.md for this folder
   ├─ CLAUDE.md                       "@AGENTS.md"
   ├─ .gitignore                      xcuserdata, *.xcuserstate, DerivedData, .build, .env*, supabase/.temp
   ├─ README.md                       setup, schemes, how to deploy and test the proxy
   ├─ Config/                         Shared.xcconfig, Dev.xcconfig, Prod.xcconfig
   ├─ Joylogue.xcodeproj              one app target + JoylogueTests + JoylogueUITests
   ├─ Joylogue/
   │  ├─ App/        JoylogueApp, AppDependencies (composition root), AppRouter, DeepLink,
   │  │              RootView, LaunchArguments, AppConfiguration (reads Info.plist values)
   │  ├─ Features/
   │  │  ├─ Home/        HomeView, HomeViewModel, TonightsPickView, rails, FeedView(+VM)
   │  │  ├─ Backlog/     BacklogView, BacklogViewModel, StatusCollectionView(+VM)
   │  │  ├─ Search/      SearchView, SearchViewModel, BrowseView(+VM), PlatformListView
   │  │  ├─ GameDetail/  GameDetailView, GameDetailViewModel, sections
   │  │  ├─ Progress/    ProgressSheet, ProgressViewModel
   │  │  ├─ Rating/      RatingSheet, RatingViewModel            ← reference feature
   │  │  ├─ AddGame/     AddGameView, AddGameViewModel, LinkResolver
   │  │  ├─ Onboarding/  OnboardingFlow, steps, OnboardingViewModel
   │  │  ├─ Settings/    SettingsView, SettingsViewModel
   │  │  ├─ Share/       GameShareCard, ListShareCard, ShareCardRenderer
   │  │  └─ Badges/      BadgesView, BadgeDetailView, BadgeRevealView, BadgeEngine   [Could]
   │  ├─ Shared/
   │  │  ├─ Domain/          Game, GameDetail, BacklogEntry, BacklogStatus, Rating,
   │  │  │                   StatusTransition, TonightsPickEngine, QuickWinsEngine,
   │  │  │                   ForgottenSavesEngine, PlatformPreference, SourceClassifier,
   │  │  │                   IGDBImage, LoadState, UserFacingError
   │  │  ├─ Repositories/    LibraryRepository, GameCatalogRepository, PreferencesRepository
   │  │  ├─ DesignSystem/    tokens + components (§3)
   │  │  ├─ Accessibility/   A11yID (identifiers), helpers
   │  │  └─ Tips/            JoylogueTips
   │  ├─ Services/
   │  │  ├─ Networking/      HTTPClient, IGDBProxyService, Endpoint, DTOs
   │  │  ├─ Persistence/     @Model records, ModelContainerFactory
   │  │  ├─ NetworkMonitor, RatingManager, NotificationManager [Could], ImagePipeline
   │  └─ Resources/          Assets.xcassets (color sets), AppIcon.icon, AppIcon-Dev.icon,
   │                         Localizable.xcstrings, InfoPlist.xcstrings
   ├─ JoylogueTests/         Swift Testing (+ Fixtures/*.json recorded from the proxy)
   ├─ JoylogueUITests/       critical flows + accessibility audit
   ├─ supabase/              from `supabase init` here (the repo-root supabase/ is old social SQL; ignored)
   │  └─ functions/igdb/index.ts, functions/igdb-dev/index.ts, functions/_shared/*.ts, functions/tests/
   └─ tools/                 import-locales.mjs, check-localizations.sh, contrast-check.py, secret-scan.sh
```

**Layout rules:**
- Feature-specific code stays in its feature folder.
- `Shared/` holds only what two or more features use.
- Because there are no extensions, there's no shared package and no App Group.

#### 2.1.1 Living inside the Expo repo

- **No changes outside `ios-native/`.** One side effect is accepted: the root `tsconfig.json` includes `**/*.ts`, so the Expo app's own `npx tsc --noEmit` will also try to type-check the Deno function under `ios-native/supabase/functions/` and report errors there. This doesn't affect the Swift app or the function, which are checked with `xcodebuild` and `deno check`. If someone works on the Expo app again, the fix is one line in the root `tsconfig.json`, `"exclude": ["node_modules", "ios-native"]`.
- **Agent rules:** `ios-native/AGENTS.md` starts by saying the Expo rules don't apply there and that files outside `ios-native/` must not be modified. Claude sessions for the Swift app start with `ios-native/` as the working directory.
- **Git:** one repo. Swift work goes on short-lived `ios/…` branches that are always created from `main` and merged back into `main` when the work is done. Never base a new branch on another `ios/…` (milestone) branch. The root `.gitignore` entry `/ios` doesn't match `ios-native/`. Build output goes to `~/Library/Developer/Xcode/DerivedData`.
- **Read-only reuse:** the Swift project reads Expo files only at tool time. `tools/import-locales.mjs` reads `../localization/resources.ts`, and the app icon is copied from `../assets/images/game.icon`, an existing Icon Composer file.

### 2.2 Layers (graded)

```
View (SwiftUI, no I/O) → ViewModel (@Observable, @MainActor, protocol + Impl + Preview)
   → Repository (protocol; hides the source; caches) → Service (URLSession, SwiftData)
```

- **Views** hold only presentation state (focus, presented sheets, namespaces). They never `import SwiftData` and never use `URLSession`. Check G (§5) enforces this with a grep.
- **ViewModels** follow this pattern on every screen:

  ```swift
  @MainActor protocol RatingViewModel: Observable {
      var state: LoadState<RatingScreen> { get }
      var rating: Double? { get set }
      func save() async
      func removeRating() async
  }
  @MainActor @Observable final class RatingViewModelImpl: RatingViewModel { init(library: LibraryRepository, gameID: Int) … }
  @MainActor @Observable final class RatingViewModelPreview: RatingViewModel { /* fixtures */ }

  struct RatingSheet<VM: RatingViewModel>: View { @State var viewModel: VM … }
  #Preview("Rated") { RatingSheet(viewModel: RatingViewModelPreview(.rated(3.5))) }
  #Preview("AX5")   { RatingSheet(viewModel: RatingViewModelPreview(.rated(3.5))).dynamicTypeSize(.accessibility5) }
  ```

  Views are generic over the protocol rather than an `any` existential, so Observation tracking works and previews need no store and no network.
- **`LoadState<T>`** has the cases `.loading`, `.loaded(T)`, `.empty` and `.failed(UserFacingError)`. It drives skeleton, empty and error states the same way on every screen.
- **Repositories** return `Sendable` value types and never expose `@Model` objects.
  - `SwiftDataLibraryRepository` is a `@ModelActor` and publishes an `AsyncStream<LibraryChange>`, so screens refresh after a write.
  - `GameCatalogRepositoryImpl` keeps an in-memory TTL cache that mirrors Expo's staleTimes: detail and playtimes 6 h, search and browse 5 min, upcoming and recommendations 15 min.
- **Services:**
  - `HTTPClient`: 12 s timeout, 2 attempts on 408/429/5xx, honours `Retry-After` up to 2 s, otherwise backs off 300 ms·2ⁿ.
  - `IGDBProxyService`.
  - `ModelContainerFactory`.
  - `ImagePipeline`: a URLCache-backed `CachedAsyncImage`.
- **Singletons**, only where one instance makes sense: `NetworkMonitor.shared`, `RatingManager.shared`, and `NotificationManager.shared` [Could]. Everything else is injected through `AppDependencies`, which swaps in stubs when launched with `-uiTesting`.
- **Side effects after a mutation:** badge evaluation [Could]. A failed side effect never fails the write.
- **Concurrency:** Swift 6 language mode, strict concurrency `complete`, default actor isolation `MainActor`. DTOs are `Sendable`.

### 2.3 Data model (`db/schema.ts` → SwiftData)

| SQLite table | Swift | Notes |
|---|---|---|
| `games` | `@Model GameRecord` | `#Unique([\.igdbId])`. Fields: `name`, `slug?`, `summary?`, `releaseDate: Date?`, `coverURL: URL?`, `updatedAt`. `platforms`, `genres` and `gameModes` become native `[String]` instead of the `*_json` strings. Cascade relationship to the backlog item. |
| `backlog_items` | `@Model BacklogItemRecord` | `id: UUID`, `game` (one per game), `statusRaw`, `rating: Double?` (0.5…5), `notes?`, `sourceURL: URL?`, `progressCurrent`, `progressTotal` (100), `addedAt`, `startedAt?`, `completedAt?`. `recommendation_json` is dropped. |
| `link_resolutions` | `@Model LinkResolutionRecord` | Used only if #27 is built. `sourceURL` is unique; stores the Codable resolution and `expiresAt` (7 days); `notFound` results are not cached. |
| `badge_unlocks` | `@Model BadgeUnlockRecord` [Could] | `key` = `"<id>:<tier>"` (unique), `unlockedAt`, `seenAt?` |
| `release_alerts` | `@Model ReleaseAlertRecord` [Could] | `gameID` (unique), `notificationID`, `releaseDate`, `scheduledFor` |
| `onboarding_state` | `UserDefaults` via `PreferencesRepository` | One settings row, nothing relational: onboarding completed/skipped, selected platforms, appearance |
| `widget_state` | `UserDefaults` (`tonightPickGameID`) | There's no widget, so only the persisted pick is kept. |
| `feature_usage` | dropped | It only metered paid link detection, which is cut. |

There are **no migrations**. If the store fails to open, `ModelContainerFactory` recreates it, and `-resetStore` / Settings → "Reset demo data" wipe it. Tests and previews use `isStoredInMemoryOnly: true`.

### 2.4 IGDB proxy: Supabase Edge Function

**Project:** `zbbmxypfrlbgfegekrrp` (`https://zbbmxypfrlbgfegekrrp.supabase.co`). The code lives in `ios-native/supabase/functions/`.

**Secrets:** `TWITCH_CLIENT_ID` and `TWITCH_CLIENT_SECRET` are already set as function secrets. The function reads them with `Deno.env.get()`. They are never set again, read back, logged or returned.

**Behavior** (ported from `server/igdb.ts`):
- **Token:** client-credentials POST to `https://id.twitch.tv/oauth2/token`. The token is cached in module scope and refreshed 300 s before it expires.
- **Upstream calls:** POST `https://api.igdb.com/v4/{games|game_time_to_beats}` with `Client-ID` and `Bearer`. 12 s timeout, 2 attempts on 408/429/5xx.
- **Not an open proxy:** the app never sends Apicalypse queries. Each route validates its parameters and builds the query on the server. Any other path or method returns 404 or 405.

| Route (GET) | Validation | IGDB query (same as Expo) |
|---|---|---|
| `/igdb/search` | `q` 1–80 chars (escape `\` and `"`), `limit` 1–20, `offset` 0–5000 | `search "…"; fields id,name,slug,summary,first_release_date,cover.url,platforms.name,genres.name,game_modes.name; where version_parent = null;` |
| `/igdb/games/:id` | positive integer | detail fields + screenshots, videos, companies, websites; plus `game_time_to_beats` (a failure there is tolerated) |
| `/igdb/genre/:id` | id must be one of the 23 allowlisted genres; optional `q`, `limit`, `offset` | `genres = (id) & version_parent = null & cover != null & total_rating_count > 0`, sorted by `total_rating_count desc` |
| `/igdb/platform/:slug` | slug must be allowlisted; mapped on the server to IGDB platform-id lists from `constants/game-platforms.ts` | same filter as genre, with `platforms = (…)` |
| `/igdb/upcoming` | `limit` 1–20, `days` 30–365 | `hypes >= 20 & game_type = 0 & cover != null`, release date within the next `days`, sorted ascending |
| `/igdb/recommendations/:id` | positive integer, `limit` 1–20 | `similar_games.*` with landscape artwork |
| `/igdb/playtimes` | `ids`: 1–20 positive integers | `game_time_to_beats where game_id = (…)` |

- **Responses:** JSON in the same shapes as `lib/igdb.ts` (`GameSearchResult`, `GameRecommendation`, `GamePlaytime`). The app rewrites image sizes itself (`t_cover_big_2x`, `t_screenshot_big`, `t_720p`).
- **Errors:** `{ "error": string, "code": "bad_request|not_found|rate_limited|upstream_timeout|upstream_error" }`.
- **Logging:** route, status and duration only.
- **Auth:** the app sends the public anon or publishable key as `apikey` (and as `Bearer` when it's a legacy JWT key).
  - If `supabase projects api-keys` only returns `sb_publishable_…` keys, deploy with `--no-verify-jwt` and compare the `apikey` header inside the function instead.
  - The `service_role` or secret key is never printed, stored or used.
- **Dev and Prod:** `igdb-dev` and `igdb` are two thin entry points around the same `_shared` handler. Dev builds call `igdb-dev`, so the two environments really do use different server URLs.

```bash
cd ios-native && supabase init
deno fmt --check supabase/functions && deno lint supabase/functions
deno check supabase/functions/igdb/index.ts supabase/functions/igdb-dev/index.ts
deno test supabase/functions/tests/
supabase functions deploy igdb-dev --project-ref zbbmxypfrlbgfegekrrp
supabase functions deploy igdb     --project-ref zbbmxypfrlbgfegekrrp
# Only the anon/publishable key, into a variable (never echoed; never the secret key):
ANON=$(supabase projects api-keys --project-ref zbbmxypfrlbgfegekrrp -o json \
  | jq -r '[.[] | select(.name=="anon" or .type=="publishable")][0].api_key')
curl -sS "https://zbbmxypfrlbgfegekrrp.supabase.co/functions/v1/igdb/search?q=hades&limit=3" \
  -H "apikey: $ANON" -H "Authorization: Bearer $ANON" | jq '.games[] | {id,name,releaseDate}'
```

**Negative checks:**
- an empty `q` returns 400
- an unknown path returns 404
- a POST returns 405
- a request without `apikey` returns 401

### 2.5 Configuration (`.xcconfig`)

```
// Shared.xcconfig
IPHONEOS_DEPLOYMENT_TARGET = 26.0
SWIFT_VERSION = 6.0
SWIFT_STRICT_CONCURRENCY = complete
SUPABASE_HOST = zbbmxypfrlbgfegekrrp.supabase.co

// Dev.xcconfig
#include "Shared.xcconfig"
PRODUCT_BUNDLE_IDENTIFIER = com.andyaziri.joylogue.dev
APP_DISPLAY_NAME = Joylogue Dev
URL_SCHEME = joylogue-swift-dev
IGDB_PROXY_URL = https:/$()/$(SUPABASE_HOST)/functions/v1/igdb-dev   // "$()" stops "//" becoming a comment
SUPABASE_ANON_KEY = <public anon/publishable key>                    // public by design, not a secret
ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon-Dev

// Prod.xcconfig: com.andyaziri.joylogue, "Joylogue", joylogue-swift, …/functions/v1/igdb, AppIcon
```

- Values reach Swift through Info.plist keys, which `AppConfiguration` reads.
- There are two schemes: **Joylogue Dev** and **Joylogue**. Both apps can be installed on the same simulator.
- The Twitch credentials never appear in any of these files. `tools/secret-scan.sh` greps `ios-native/` and the built `.app` for `TWITCH_`, `client_secret`, `sb_secret_` and `service_role`.

### 2.6 In-app native features (all work in the simulator)

- **Liquid Glass:**
  - System tab bar with `Tab(role: .search)` and `.tabBarMinimizeBehavior(.onScrollDown)`.
  - Glass toolbars (trophy, add, filter, share).
  - A `GlassEffectContainer` for Tonight's Pick's "Start playing" and Shuffle buttons.
  - `.glassProminent` buttons for primary actions and `.glass` for secondary ones.
  - `backgroundExtensionEffect()` on the detail hero.
  - Glass is used only on controls, never on content cards.
- **Zoom transitions:** covers get `.matchedTransitionSource(id:in:)` and the detail screen gets `.navigationTransition(.zoom(sourceID:in:))`. This applies to Tonight's Pick, rails, shelves, grids, search rows, the carousel and the screenshot viewer. With Reduce Motion on, the app uses `.automatic` instead.
- **TipKit:** tips for Shuffle, long-press to change status, and "paste a link". `Tips.hideAllTipsForTesting()` is called in UI tests, and Settings → "Show tips again" resets them.
- **ShareLink:** an `ImageRenderer` game card (cover, title, status, stars, source) and a list card ("Playing now", "Top rated"). Both are shared as `Transferable` images with the deep-link text.
- **Deep links:** `joylogue-swift[-dev]://game/<id>`, `…/backlog/<status>`, `…/add?url=…`, `…/tonight`. They're parsed into a `DeepLink` enum, unit tested, and demoed with `xcrun simctl openurl booted …`.
- **Review prompt:** `RatingManager` calls `requestReview` after a game is completed and rated. It never prompts on first launch or after an error. Settings has "Rate the app" and "Send feedback", which adds the version, device and iOS version.
- **Local notifications** [Could]: release alerts at 09:00 local, with a pre-permission sheet first. Tapping one opens the game.

### 2.7 Link import without the resolver service (#27)

1. Validate the URL (http/https only, no user info).
2. Get a title: use YouTube oEmbed (`https://www.youtube.com/oembed?url=…&format=json`, no key needed) when it applies, otherwise `LPMetadataProvider`.
3. `GameTitleExtractor` cleans the title. It drops "official", "trailer", "gameplay", "| PS5…", hashtags and channel suffixes, and produces up to 3 candidate strings.
4. Search the proxy for each candidate and rank the results with the ported `rankCandidates` (exact normalized title ×2, plus a platform hint).
5. Show the result: a match, a list of candidates to pick from, or a fallback to Search prefilled with the title. Every path keeps `sourceURL`. Successful results are cached for 7 days.

### 2.8 `ios-native/AGENTS.md` (written in M0)

1. Scope header: a separate Swift demo; the Expo rules in `../AGENTS.md` don't apply; don't modify files outside `ios-native/`; simulator only; no migrations; en + de.
2. Layer rule and ViewModel pattern (§2.2). No networking or persistence in views.
3. Feature folders and naming (`<Feature>View/ViewModel/Repository.swift`).
4. **Accessibility on every view:** the checklist in §3.6.
5. Design tokens only; no hex colors inside features.
6. Every screen needs previews for filled, empty, error and AX5.
7. Every user-facing string, including accessibility labels, goes in the String Catalog, in en and de.
8. The secrets policy (§2.4 and §2.5).
9. Which singletons are allowed.
10. The verification commands (§5).
11. **Reference feature: `Features/Rating/`.** It's small, complete, and covers every graded axis.
12. Use Apple's Xcode agent skills, exported in M0 with `xcrun agent skills export ~/.agents/skills` (the command exists in Xcode 27.2).

---

## 3. Design system

### 3.1 Color tokens, with contrast checked in both appearances

**Appearance:** dark stays the default (Settings → Appearance: Dark / System / Light). Every token also has a light "paper" variant, so the audit passes in both modes. Tokens are color sets with Any/Dark variants, exposed as `JLColor.*`. Ratios were computed with the WCAG formula; the script is kept as `tools/contrast-check.py`.

| Token | Dark | Light | Dark ratio: bg / surface / elevated | Light ratio: bg / surface / elevated |
|---|---|---|---|---|
| `background` | `#121212` | `#F5F3EF` | – | – |
| `surface` | `#1E1E1E` | `#FFFFFF` | – | – |
| `surfaceElevated` | `#2A2A2A` | `#ECE9E3` | – | – |
| `textPrimary` | `#F5F5F5` | `#141414` | 17.2 / 15.3 / 13.2 ✅ | 16.6 / 18.4 / 15.2 ✅ |
| `textSecondary` | white 62% | `#595650` | 7.6 / 7.1 / 6.5 ✅ | 6.6 / 7.3 / 6.0 ✅ |
| `textTertiary` | **white 55%** | **`#66625B`** | 6.2 / 5.9 / 5.4 ✅ | 5.5 / 6.1 / 5.0 ✅ |
| `success` | `#64FFDA` | `#00695C` | 15.0 / 13.4 / 11.5 ✅ | 6.0 / 6.6 / 5.5 ✅ |
| `warning` | `#F4B860` | `#8A5300` | 10.6 / 9.4 / 8.1 ✅ | 5.7 / 6.3 / 5.2 ✅ |
| `danger` | `#FF7272` | `#B3261E` | 7.1 / 6.3 / 5.4 ✅ | 5.9 / 6.5 / 5.4 ✅ |
| `accent` | `#B388FF` | `#5B36C2` | 7.0 / 6.3 / 5.4 ✅ | 6.9 / 7.6 / 6.3 ✅ |
| Primary button | `#121212` on a white pill: 18.7 ✅ | white on `#141414`: 18.4 ✅ | | |
| `controlBorder` | **white 40%**: 3.8 ✅ (non-text, ≥ 3:1) | **`#858077`**: 3.5 ✅ | | |
| `hairline` | white 12% (decorative only) | `#C9C4BB` (decorative only) | | |

**Findings:**
1. 45% white fails for tertiary text on the surface colors (4.41 and 4.15), so **55% is the minimum**.
2. In light mode, tertiary text needs `#66625B`; `#6E6A63` fails on elevated surfaces (4.44).
3. The 12% white border is decorative only. Outlined controls use `controlBorder`.
4. **White text over cover art needs a black scrim of at least 55%.** On a pure-white cover that gives 4.76:1; a 45% scrim gives only 3.35:1.
5. With Increase Contrast on, secondary text becomes `textPrimary`.

**Never color alone:**
- Status always shows an icon and a label.
- 100% progress shows the success color plus a checkmark and "Completed".
- Ratings use filled, half and empty star shapes plus a text label.
- When a filter is active, the filter icon switches to `.fill` and the accessibility value says so.

### 3.2 Type scale (Dynamic Type; SF Pro only, no custom fonts)

| Token | Definition | Use |
|---|---|---|
| `hero` | `.largeTitle.weight(.bold)` | Tonight's Pick title, onboarding |
| `metric` | `.system(size: m, weight: .bold, design: .rounded)`, with `@ScaledMetric(relativeTo: .largeTitle) var m = 64` | progress "51%" |
| `title` | `.title2.weight(.bold)` | screen and section titles |
| `railHeading` | `.title3.weight(.semibold)` + `.isHeader` | Home rails, detail sections |
| `body` | `.body` | descriptions |
| `callout` | `.subheadline.weight(.medium)` | metadata, buttons |
| `caption` | `.footnote` / `.caption` | counts, dates |

**At accessibility sizes:**
- Rails switch to vertical lists.
- Grids drop from 3 columns to 2, then 1.
- Metadata rows stack vertically (`ViewThatFits`).
- Hero covers shrink.
- Titles are never limited to one line.

**Cover sizes:** they use `@ScaledMetric` with clamps ported from Expo. Rail covers are `clamp(w·0.36, 132, 152)`; the hero is `clamp(w·0.62, 220, 252)` wide and 1.5× as tall.

### 3.3 Spacing, radius, motion

- **Spacing:** 4 / 8 / 16 / 24 / 32.
- **Radius:** 8 / 14 / 22 / capsule. Covers use 16–26 continuous corners with a hairline and a soft shadow. Content width maxes out at 720 pt.
- **Motion:** 0.2–0.4 s `.snappy` springs that never block input.
- **Reduce Motion turns off** carousel scaling, cover drift, zoom transitions and the onboarding cover wall animation.

### 3.4 Components

| Component | Spec | Accessibility |
|---|---|---|
| `GameCoverView` | `CachedAsyncImage`, placeholder (initial + `gamecontroller`), IGDB size rewrite, optional transition source | Hidden when the title is next to it; otherwise "Cover of {title}" |
| `StatusPill` | SF Symbol + label in a capsule | "Status: Playing" |
| `StatusMenuButton` | `Menu` + `Picker`, glass prominent | label "Status", value = the current status |
| `HalfStarRatingControl` | 5 stars of 38 pt in 48 pt cells; tap or drag `ceil(x/w·10)·0.5`, clamped to 0.5…5; label underneath | One element: value "3.5 of 5 stars, Great", adjustable ±0.5 |
| `ProgressArcControl` | 360° arc from 12 o'clock, stroke 10; `success` + check at 100 | value "51 percent", adjustable ±5, Stepper as the tap alternative |
| `ShelfRow` | "Game case" look (spine, sleeve, ledge); 3 columns, then 2, then 1 | Each case combines cover, title and status |
| `HomeRail` | heading (`.isHeader`) + "See all", horizontal snapping, skeleton, hidden when empty | heading reads "{title}, see all" |
| `EmptyStateView` / `ErrorStateView` | `ContentUnavailableView`; messages for offline, timeout, rate-limited, server and not found; Retry | Retry is ≥ 44 pt |
| `OfflineBanner`, `ToastBanner` | glass capsules | announced to VoiceOver |
| `.skeleton(isLoading)` | `.redacted(reason: .placeholder)` | "Loading" |

### 3.5 Haptics (`.sensoryFeedback`)

| Moment | Feedback |
|---|---|
| saved, progress saved, completed | `.success`, only after the write succeeds |
| status changed | `.selection`, only when the value actually changes |
| start playing | `.impact(weight: .medium)` |
| shuffle | `.impact(flexibility: .soft)` |
| rating half-step | `.selection` |
| progress detents | `.alignment` at 25/50/75/100; `.selection` every 10% |
| link: match / none / error | `.success` / `.warning` / `.error` |
| removed | `.impact(weight: .heavy)` |

No haptics while scrolling or for cancelled actions. The simulator doesn't play haptics, so this is checked in code review.

### 3.6 Accessibility checklist (applies to every screen)

- **Dynamic Type:** text styles only; checked at `accessibility5`.
- **VoiceOver:**
  - Labels say what a control does and never include "button" or "image".
  - Related elements are combined with `.accessibilityElement(children: .combine)`.
  - Headings get `.isHeader`.
  - Decorative images are hidden.
  - Sliders and rating controls get `accessibilityValue`.
- **Contrast:** per §3.1, in both appearances.
- **Color:** never used alone.
- **Touch targets:** ≥ 44×44 pt, with space between them.
- **Gestures:** every gesture has a tap alternative:
  - swipe-to-delete ↔ Edit mode
  - drag progress ↔ Stepper
  - long-press menu ↔ status menu on detail
  - drag rating ↔ tapping a star
- **Reduce Motion:** respected via `@Environment(\.accessibilityReduceMotion)`.
- **Localization:** accessibility labels are localized (en, de).
- **Identifiers:** each control has an `accessibilityIdentifier` from `A11yID` for UI tests.

---

## 4. Milestones

Each milestone ends with an app you can demo in the simulator. Each milestone is built in **one Claude session**, on its own branch created from `main` and merged back into `main` when it is done.

**Every milestone must also pass these accessibility checks:**
- new screens have previews for filled, empty, error and AX5
- no clipping at AX5
- VoiceOver labels are complete and localized in en and de
- touch targets are ≥ 44 pt
- Reduce Motion is respected
- the accessibility-audit UI test passes for the new screens

### M0: Foundations

**Create:**
- **Folder:** `ios-native/` with `AGENTS.md`, `CLAUDE.md`, `.gitignore` and `README.md`. Nothing outside `ios-native/` changes (§2.1.1).
- **Xcode project:** app, unit-test and UI-test targets; the xcconfigs; the **Joylogue Dev** and **Joylogue** schemes.
- **App icons:** `AppIcon.icon` copied from `../assets/images/game.icon`, and `AppIcon-Dev.icon` (a tinted variant).
- **Supabase:** `supabase init`, the `_shared` handler, the `igdb` and `igdb-dev` functions, Deno tests, deploy, then the curl smoke test and the negative checks.
- **Networking:** `HTTPClient`, `IGDBProxyService` and DTOs, plus JSON fixtures recorded from the smoke test.
- **Basics:** the design tokens, `LoadState`, `UserFacingError`, `AppDependencies`, an `AppRouter` skeleton, and a `RootView` with three empty tabs.
- **Localization:** `Localizable.xcstrings` (en + de) generated by `tools/import-locales.mjs`, without the social keys.
- **Tooling:** run `xcrun agent skills export ~/.agents/skills`.

**Acceptance:**
- Both schemes build and run side by side in the simulator. Dev calls `igdb-dev`; Prod calls `igdb`.
- The curl search returns games, and the negative checks give 400, 401, 404 and 405.
- The fixtures decode in a Swift test.
- The secret scan passes.
- `git status` shows no changes outside `ios-native/`.

### M1: Core loop: search → add → status → progress → complete → rate, plus remove

**Create:**
- **Data:** the SwiftData models, `ModelContainerFactory`, `LibraryRepository`, `GameCatalogRepository` (with cache) and `PreferencesRepository`.
- **Domain:** `StatusTransition`, `Rating`, `SourceClassifier` and `PlatformPreference`.
- **Screens:**
  - Search: results, filters, pagination, quick add.
  - GameDetail: hero, status menu, source row, progress card, details, description.
  - Progress and Rating sheets. **Rating is the reference feature.**
  - Backlog tab and StatusCollection: grid and shelf, filters, sort, Edit mode with delete, swipe-to-delete.
- **Onboarding gate:** a minimal version with Skip and platform choice. Once skipped, it's never shown again.
- **Infrastructure:** `NetworkMonitor` with an offline banner, toasts, haptics, and zoom transitions.
- **Launch arguments:** `-uiTesting`, `-seed empty|demo`, `-stubNetwork`, `-resetStore`, `-disableAnimations`.

**Acceptance:**
- In the simulator you can:
  1. search for "Hades" and add it;
  2. set it to Playing, which sets `startedAt`;
  3. drag progress to 100 and answer "Mark as completed?" (sets `completedAt`, progress = total);
  4. answer "Rate it?" and pick 4.5, labelled "Masterpiece";
  5. see it under Completed in the Backlog;
  6. remove it, both by swiping and through Edit.
- With the network turned off on the Mac, search shows an offline error with Retry, while the backlog keeps working.
- The whole loop works with VoiceOver (checked with Accessibility Inspector in the simulator). Rating and progress can be adjusted.
- At AX5 no actions are cut off. Light mode works.

**Tests:**
- Swift Testing: `StatusTransition`, `Rating`, `SourceClassifier`, `LibraryRepository` (in memory), `SearchViewModel` (debounce, minimum length, pagination, de-duplication, ranking), `GameDetailViewModel`, `ProgressViewModel` (the prompt only fires when crossing 100).
- XCUITest:
  - `testSaveTrackCompleteRate` (stubbed network)
  - `testOnboardingSkipNeverShownAgain`
  - `AccessibilityAuditTests`, covering the M1 screens in light and dark

### M2: Home, Tonight's Pick, detail extras, onboarding, settings

**Create:**
- **Home:**
  - Tonight's Pick: Start playing and Shuffle buttons in a glass container.
  - Getting Started checklist.
  - Rails: Coming Soon, Because you liked, Still on your wishlist and Quick wins; [Could] Popular on your platforms.
  - `FeedView` for the "See all" screens.
- **Browse:** genre pills, platform cards and the platform list.
- **Detail extras:** playtime, screenshots viewer with zoom, trailer link-out, website links.
- **Full onboarding:** cover wall, platforms, first game, "Played it already?".
- **Settings** (§1.3 #26) and TipKit.
- **Engines:** `TonightsPickEngine`, `QuickWinsEngine` and `ForgottenSavesEngine`.

**Acceptance:**
- Tonight's Pick is saved across launches. Shuffle wraps around. "Start playing" moves on and announces itself.
- Rails show a skeleton, then content, and are hidden when empty.
- An empty backlog shows a real empty state.
- At AX5 the rails become lists.

**Tests:**
- Engine tests ported from the Expo rules: the 14-day threshold, daily rotation, ≤ 12 h with 0.5 h rounding, stable platform ties.
- `HomeViewModel` and `OnboardingViewModel` tests.
- UI tests: `testTonightsPick` (`-seed demo`) and audits for the new screens.

### M3: Link import, sharing, deep links (+ badges and notifications if time allows)

**Create:**
- **Link import:** `AddGame` with paste, resolve and the result, candidates or fallback (§2.7).
- **Sharing:** `ShareCardRenderer` with game and list cards, plus `ShareLink` on detail, the status list and Settings.
- **Deep links:** `DeepLink` routing.
- [Could] Badges: engine, gallery, detail and reveal.
- [Could] Release alerts as local notifications.

**Acceptance:**
- Pasting a YouTube trailer link finds the game and saves it with "Saved from YouTube · Open original post".
- A shared card image appears in the share sheet.
- `xcrun simctl openurl booted "joylogue-swift-dev://game/1942"` opens the game detail.

**Tests:** `GameTitleExtractor` (a table of real titles, for example "HELLDIVERS 2 - Official Launch Trailer | PS5 Games" → "Helldivers 2"), `TitleMatcher`, `LinkResolver` (stubbed, with the cache TTL), `DeepLink`, and [Could] `BadgeEngine` tier boundaries.

### M4: Accessibility and polish pass, demo rehearsal (never cut)

- **Manual checks:**
  - Accessibility Inspector audit in light and dark mode, with Increase Contrast and Reduce Transparency.
  - VoiceOver with Screen Curtain (on a device if one is available; otherwise Accessibility Inspector's VoiceOver mode in the simulator).
  - Every screen at AX5 and with Bold Text.
  - Reduce Motion.
- **German run-through.**
- **Polish:** review the empty, error and offline copy, and check that animations stay within 0.2–0.4 s.
- **Icon:** check the light, dark and tinted icon variants.
- **Rehearsal:** practise the demo with `-seed demo` and record a backup screen capture.

**Acceptance:**
- `performAccessibilityAudit()` passes on all main screens in both appearances.
- No untranslated en/de keys.
- All tests pass.
- Without `-seed demo`, the app starts empty and shows real empty states.

---

## 5. Verification commands

Run these from `ios-native/`, with `PRIMARY='platform=iOS Simulator,name=iPhone 17 Pro,OS=27.2'` and `MINOS='platform=iOS Simulator,name=iPhone 17e,OS=26.3'`. If no 26.3 device exists, create one with `xcrun simctl create`.

| ID | Command | When |
|---|---|---|
| A | `xcodebuild -project Joylogue.xcodeproj -scheme "Joylogue Dev" -destination "$PRIMARY" build` | every milestone |
| B | `xcodebuild … -scheme "Joylogue Dev" -destination "$PRIMARY" -only-testing:JoylogueTests test` | every milestone |
| C | `deno fmt --check supabase/functions && deno lint supabase/functions && deno check supabase/functions/*/index.ts && deno test supabase/functions/tests/`, plus the curl checks (§2.4) | M0, and whenever the function changes |
| D | `xcodebuild … -only-testing:JoylogueUITests test` | M1+ |
| E | `xcodebuild … -only-testing:JoylogueUITests/AccessibilityAuditTests test` | M1+ |
| F | `xcodebuild -scheme "Joylogue" -configuration Release -destination "$MINOS" build` (minimum OS, Prod config) | every milestone |
| G | `tools/secret-scan.sh`, and `grep -rlE 'import SwiftData\|URLSession' Joylogue/Features --include='*View.swift'` must print nothing | every milestone |
| H | `tools/check-localizations.sh` (no missing de) | M1+ |
| J | From the repo root: `git status --short -- . ':!ios-native'` must print nothing (the Expo app is unchanged) | every milestone |
| I | Manual: VoiceOver, AX5, light/dark, Accessibility Inspector on the milestone's flow | every milestone |

---

## 6. Testing strategy

- **Swift Testing:** fast, parameterized tests for:
  - the pure domain engines: status, rating, Tonight's Pick, quick wins, forgotten saves, platform ranking, source classification, title extraction and matching, deep links, IGDB image URLs
  - repositories, against in-memory SwiftData
  - `HTTPClient` through a `URLProtocol` stub (retry, `Retry-After`, timeout)
  - ViewModel implementations, with fake repositories
- **XCUITest:** only the critical flows. Tests use `A11yID` identifiers and launch with `-uiTesting -seed <empty|demo> -stubNetwork -disableAnimations`, so they never hit the network and always start with a fresh in-memory store.
- **Edge Function:** Deno tests for the query builders and validation, plus the curl checks.
- **Previews:** every `#Preview` has to compile, which keeps the Preview ViewModels honest.

---

## 7. Shipping topics from the course (demo scope)

The app isn't submitted to the App Store.

**What we build:**
- **Optional onboarding:** once skipped, it never comes back.
- **Permissions only when needed:** only notifications, if built, and only behind a pre-permission screen.
- **Review prompts:** `requestReview` at happy moments, plus "Rate" and "Send feedback" in Settings.
- **No tracking or analytics.**

**What we explain on one slide:**
- **App Review:** with no accounts there's no account deletion, no Sign in with Apple and no demo account to provide.
- **Privacy:** the label would say "Data Not Collected".
- **A real release would also need:** a privacy manifest, a privacy policy URL, App Store assets, SwiftData schema versioning, and the extensions we cut (widgets, Share Extension, App Intents).

---

## 8. Risks and cuts

**Never cut:**
- the M1 core loop, including remove
- the layered architecture with Preview ViewModels
- the accessibility checklist and the audit test
- Liquid Glass and zoom transitions
- en + de
- the unit tests and the core-loop UI test

**If time runs short, cut in this order:**
1. badges and their polish shader
2. release alerts
3. Popular on your platforms
4. the feeds and the full platform list (the rails stay)
5. the list share card (the game card stays)
6. link import (manual search stays; the Source row still works for games added with a link)

| Risk | Mitigation |
|---|---|
| IGDB rate limit (4 req/s) or a cold start during the live demo | client TTL cache, `Cache-Control` from the proxy, warm-up request before the demo, `-seed demo`, offline-tolerant UI, backup recording |
| Link titles are poor (TikTok and Instagram especially) | always show candidates plus a prefilled search; demo with a YouTube link |
| Stale SwiftData store after a model change | no migrations by design; `ModelContainerFactory` recreates the store; `-resetStore` |
| Swift work disturbing the Expo app | everything stays in `ios-native/`; check J runs every milestone |
| Agent-generated code drifting from the architecture | `AGENTS.md`, the reference feature, check G |
| Fewer "native touch" points without widgets, Siri and the Share Extension | lean on Liquid Glass, zoom transitions, TipKit, ShareLink and the accessibility depth. If time is left after M4, the cheapest add-back is one WidgetKit widget, which runs in the simulator without a paid account. |

---

## 9. Presentation hooks (15-minute live demo)

1. **The core loop (4 min):**
   - Search, add, and the zoom transition into detail.
   - Set the status, drag the progress arc to 100, answer "Mark as completed?" and give a half-star rating.
   - Show the review-prompt policy.
2. **Deciding what to play (2 min):** Tonight's Pick with Start and Shuffle in a glass action row; Quick wins; Because you liked.
3. **Save at discovery (2 min):** paste a YouTube trailer link; the game is found on device and saved with its source ("Open original post").
4. **Accessibility live (3 min):**
   - VoiceOver rating: swipe up for "3.5 of 5 stars, Great".
   - AX5 turns the rails into lists.
   - Reduce Motion turns the zoom into a crossfade.
   - The passing `performAccessibilityAudit` test and the contrast table, including the 55% scrim finding.
5. **Share (1 min):** ShareLink game card, then `simctl openurl` deep link back into the app.
6. **Architecture (2.5 min):**
   - The folder tree and a ViewModel protocol with Impl and Preview, plus an AX5 `#Preview` that needs no network.
   - The Edge Function allowlist: not an open proxy, and no secrets in the app.
   - Dev and Prod schemes side by side, and the test count.
7. **German (0.5 min).**

---

## 10. Milestone order

One milestone per Claude session.

| M | Scope |
|---|---|
| M0 | Project, AGENTS.md, xcconfigs, Edge Function, networking, tokens, localization import |
| M1 | Core loop + remove + backlog + search |
| M2 | Home + Tonight's Pick + detail extras + onboarding + settings + TipKit |
| M3 | Link import + sharing + deep links (+ badges, alerts) |
| M4 | Accessibility and polish pass, rehearsal |

**Rule:** build the milestones in order, so the core loop exists before anything else. Never shorten M4. If a session runs out of context, it commits the finished part and reports where to resume; the next session continues the same milestone.

---

## 11. Open questions

**Answered:**
- **Location:** `ios-native/` in this repo; the Expo app stays intact.
- **Bundle prefix:** `com.andyaziri`.
- **Scope:** a demo that runs on the simulator with the Twitch API; no widgets, Siri or extensions; no migrations; en + de; built by one developer with Claude.

- **Schedule:** no calendar. The milestones run in order (§10).
- **Expo repo:** left completely untouched. The Expo app's `tsc` check will complain about the Deno function, which is accepted (§2.1.1).

**Still open:** none.
