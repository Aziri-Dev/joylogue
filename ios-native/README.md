# Joylogue – native SwiftUI demo

A Swift 6 / SwiftUI rebuild of the Joylogue gaming-backlog app for the iOS Advanced course.
**Simulator only, not for production, English + German.** The Expo app in the parent folder is the
specification and is never modified from here. Plan: [`../docs/swift-rewrite-plan.md`](../docs/swift-rewrite-plan.md).
Agent rules: [`AGENTS.md`](AGENTS.md).

## Requirements

- Xcode 27.2 (iOS SDK 27.2) with the iOS 27.2 and 26.3 simulator runtimes
- Deployment target iOS 26.0, Swift 6, strict concurrency `complete`, default actor isolation `MainActor`
- For the proxy: Supabase CLI, Deno 2, `jq`
- Node (only for `tools/import-locales.mjs`), Python 3 (only for `tools/contrast-check.py`)

No package manager and no project generator: `Joylogue.xcodeproj` uses file-system-synchronized
folders, so new files in `Joylogue/`, `JoylogueTests/` or `JoylogueUITests/` need no project edit.

## Layout

```
Config/            Shared.xcconfig (all targets), Joylogue.xcconfig (app target)
Joylogue/          App/, Features/, Shared/, Services/, Resources/ (see AGENTS.md §3)
JoylogueTests/     Swift Testing + Fixtures/*.json recorded from the proxy
JoylogueUITests/   XCUITest: core loop, onboarding, tabs, accessibility audits, screenshot tour
supabase/          Edge Function igdb around functions/_shared/
tools/             import-locales.mjs, check-localizations.sh, check-strings-catalog.sh,
                   contrast-check.py, lint-a11y-hierarchy.py, secret-scan.sh, smoke-proxy.sh
```

## Scheme and configuration

One scheme, **Joylogue** (Debug / Release), one environment. The plan's separate Dev/Prod schemes
were dropped on purpose (see AGENTS.md "Decisions that override the plan").

| Bundle ID | Name | URL scheme | Proxy | Icon |
|---|---|---|---|---|
| `com.andyaziri.joylogue` | Joylogue | `joylogue-swift` | `…/functions/v1/igdb` | `AppIcon` |

Values flow `Config/Joylogue.xcconfig → Info.plist (JL… keys) → AppConfiguration`. The localized
display name lives in `Resources/InfoPlist.xcstrings`.

`SUPABASE_ANON_KEY` in `Config/Joylogue.xcconfig` is the project's **public** anon key (a legacy JWT). It is
public by design. The Twitch credentials and the Supabase secret/service-role key never appear here.

### Launch arguments

| Argument | Effect |
|---|---|
| `-uiTesting` | UI-test mode: fresh in-memory store, `-stubNetwork`, a separate preferences suite, no onboarding gate, tips hidden, no review prompt, tab bar never minimizes |
| `-stubNetwork` | IGDB answers come from the bundled fixtures (`FixtureIGDBService`), link titles from `Fixtures/link-metadata.json`; cover images are not loaded |
| `-simulateOffline` | Every IGDB request fails as offline and the offline banner shows (demo/screenshots of the offline state) |
| `-seed empty\|demo` | Replaces the library with nothing or the 12-game demo backlog (`PreviewFixtures`) before the first screen |
| `-resetStore` | Deletes the on-disk store and resets the preferences (onboarding, platforms) |
| `-disableAnimations` | Turns UIKit and SwiftUI animations off (UI tests) |
| `-onboarding` | Under `-uiTesting`, shows the onboarding gate (UI tests of the gate) |
| `-badgeReveals` | Under `-uiTesting`, shows badge reveals (off by default so they don't cover other flows) |
| `-appearance dark\|light\|system` | Overrides the default dark appearance |
| `-designTokens` | Debug builds: shows the design-token catalog instead of the app |

Example: `xcrun simctl launch booted com.andyaziri.joylogue -seed demo -stubNetwork`.

## Build, run, test

```bash
cd ios-native
PRIMARY='platform=iOS Simulator,name=iPhone 17 Pro,OS=27.2'
MINOS='platform=iOS Simulator,name=iPhone 17e,OS=26.3.1'   # the 26.3 runtime reports 26.3.1

xcodebuild -project Joylogue.xcodeproj -scheme "Joylogue" -destination "$PRIMARY" build test
xcodebuild -project Joylogue.xcodeproj -scheme "Joylogue" -configuration Release -destination "$MINOS" build
xcodebuild -project Joylogue.xcodeproj -scheme "Joylogue" -destination "$PRIMARY" -only-testing:JoylogueTests test
xcodebuild -project Joylogue.xcodeproj -scheme "Joylogue" -destination "$PRIMARY" -only-testing:JoylogueUITests/AccessibilityAuditTests test
```

If a simulator is missing, create it, e.g.
`xcrun simctl create "iPhone 17e" com.apple.CoreSimulator.SimDeviceType.iPhone-17e com.apple.CoreSimulator.SimRuntime.iOS-26-3`.

UI tests launch with `-uiTesting -stubNetwork -disableAnimations -seed <empty|demo>` and
`-AppleLocale en_US` (see `JoylogueUITests/UITestApp.swift`): `CoreLoopUITests` (search → add →
Playing → progress 100 → complete → rate 4.5 → Completed → remove by swipe and through Edit),
`OnboardingUITests` (skip; the full flow to Completed), `RootTabsUITests`, `HomeUITests`
(`testTonightsPick`: shuffle wraps, the pick survives a relaunch, Start playing moves on),
`SettingsUITests`, `GameDetailExtrasUITests` (screenshot viewer), `BrowseUITests`,
`DeepLinkUITests` (`game/1942`, `backlog/completed`, an invalid link, `tonight`),
`LinkImportUITests` (YouTube match saved with its source, candidates, invalid link and the Search
fallback, `add?url=`), `SharingUITests` (share sheet from detail, a status list and Settings),
`BadgesUITests` (reveal → gallery → detail) and `AccessibilityAuditTests` (every M1–M3 screen,
light and dark; the tolerated system findings are listed in AGENTS.md).

**Deep links.** With the app running: `xcrun simctl openurl booted "joylogue-swift://game/1942"`
(also `backlog/playing`, `tonight`, `add?url=<percent-encoded link>`).

**Share cards.** `TEST_RUNNER_SHARE_CARD_DUMP=<folder>` makes `ShareCardRendererTests` write the
rendered PNGs there for a visual check.

**Screenshot tour (opt-in).** `ScreenshotTourTests` captures every M1, M2 and M3 screen in dark,
light and AX5 (`testTour*`, `testM2Tour*`, `testM3Tour*`), the empty/error/offline states
(`testStatesTour*`, `testOffline`) and the core loop against the live proxy. Each shot also
attaches the accessibility hierarchy (`<name>.txt`); `python3 tools/lint-a11y-hierarchy.py <export>`
lints them for the VoiceOver rules. `TEST_RUNNER_UITEST_LANGUAGE=de` runs any UI-test class in
German, `TEST_RUNNER_UITEST_CONTENT_SIZE=AX5` at the largest text size:

```bash
TEST_RUNNER_SCREENSHOTS=1 xcodebuild -project Joylogue.xcodeproj -scheme "Joylogue" \
  -destination "$PRIMARY" -only-testing:JoylogueUITests/ScreenshotTourTests test -resultBundlePath /tmp/tour.xcresult
xcrun xcresulttool export attachments --path /tmp/tour.xcresult --output-path /tmp/tour
```

**Accessibility settings.** Increase Contrast, Reduce Transparency and Bold Text are simulator
settings (see AGENTS.md "Accessibility settings in tests"); run the audit class on a dedicated
simulator with them on and `-parallel-testing-enabled NO`.

**Live UI checks and the demo (opt-in).** `LiveFlowTests` (`TEST_RUNNER_LIVE_UI=1`) runs link import
(a YouTube trailer and a Steam page), share cards with real covers and `simctl openurl` against the
live proxy; `DemoRehearsalTests` (`TEST_RUNNER_DEMO=1`) drives the demo for the backup recording.
The demo script, links and fallbacks are in [`DEMO.md`](DEMO.md).

**Live test (opt-in).** `LiveIGDBTests` calls the real `igdb` search and only runs when
`RUN_LIVE_TESTS=1` reaches the test process. `xcodebuild` forwards `TEST_RUNNER_`-prefixed variables:

```bash
TEST_RUNNER_RUN_LIVE_TESTS=1 xcodebuild -project Joylogue.xcodeproj -scheme "Joylogue" \
  -destination "$PRIMARY" -only-testing:JoylogueTests/LiveIGDBTests test
```

## IGDB proxy (Supabase Edge Function)

Project `zbbmxypfrlbgfegekrrp`. One thin entry point, `functions/igdb/index.ts`, wraps the handler
in `functions/_shared/`:

- `igdb-client.ts`: Twitch client-credentials token cached in module scope, refreshed 300 s early;
  IGDB calls with a 12 s timeout and 2 attempts on 408/429/5xx (Retry-After ≤ 2 s, else 300 ms·2ⁿ).
- `validation.ts`, `catalog.ts`: per-route validation and the genre/platform allowlists.
- `queries.ts`: Apicalypse builders (the client never sends queries).
- `normalize.ts`: the JSON shapes of `lib/igdb.ts`.
- `handler.ts`: routing, auth, errors `{ "error", "code" }`, logging of route template, status and
  duration only (no query strings, no IPs).

Routes (GET only; anything else → 404, other methods → 405):
`/search?q=&limit=&offset=`, `/games/:id`, `/genre/:id`, `/platform/:slug`,
`/upcoming?limit=&days=`, `/recommendations/:id?limit=`, `/playtimes?ids=1,2,3`.

**Secrets.** `TWITCH_CLIENT_ID` and `TWITCH_CLIENT_SECRET` are already set as function secrets and
are only read with `Deno.env.get()`. Never set, print or read them back.

Fixtures in `JoylogueTests/Fixtures/` were recorded from the (since removed) `igdb-dev` function,
which ran the identical handler; re-record them from `igdb` when the shapes change.

**Auth.** The project's public key is a legacy anon JWT, so the function is deployed with
`verify_jwt = true` (see `supabase/config.toml`): the gateway verifies the `Authorization: Bearer`
JWT and the handler (`auth: gateway-jwt`) additionally requires an `apikey` header equal to it.
If the project ever switches to `sb_publishable_…` keys only, deploy with `--no-verify-jwt` and
create the handler with `auth: { kind: "apikey", acceptedKeys }` so it compares `apikey` itself;
the app then stops sending the Bearer header automatically (`AppConfiguration.anonKeyIsLegacyJWT`).

```bash
cd ios-native   # always run the Supabase CLI from here (it writes supabase/.temp/)
deno fmt --check supabase/functions && deno lint supabase/functions
deno check supabase/functions/*/index.ts
deno test supabase/functions/tests/
supabase functions deploy igdb --project-ref zbbmxypfrlbgfegekrrp
tools/smoke-proxy.sh               # search "hades" + 400/404/405/401 checks
```

`tools/smoke-proxy.sh` fetches only the anon/publishable key into a shell variable and never prints it.

## Localization (en + de)

```bash
node tools/import-locales.mjs      # ../localization/resources.ts → Resources/Localizable.xcstrings
tools/check-localizations.sh       # fails if any key lacks German
```

The importer keeps en and de, skips the cut social/Pro keys, converts `{{var}}` to `%@`/`%lld`
(positional in values when there are several), adds plural variations for `{{count}}` strings
(merging pairs such as "{{count}} game"/"{{count}} games"), merges `tools/locales/app-strings.json`
(strings the Swift app added) and keeps any other keys already in the catalog.

## Other checks

```bash
python3 tools/contrast-check.py    # reproduces the plan §3.1 ratios and checks the color sets (incl. Increase Contrast)
tools/check-strings-catalog.sh     # after a build: every string in the code is in Localizable.xcstrings
tools/secret-scan.sh               # sources + built Joylogue.app: TWITCH_, client_secret, sb_secret_, service_role
grep -rlE 'import SwiftData|URLSession' Joylogue/Features --include='*View.swift'   # must print nothing
git -C .. status --short -- . ':!ios-native'                                       # must print nothing
```
