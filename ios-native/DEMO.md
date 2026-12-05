# Joylogue native – 15-minute demo script

The live demo from plan §9, step by step. Run every command from `ios-native/`. Device: the
**iPhone 17 Pro (iOS 27.2)** simulator, dark appearance (the app's default).

```bash
cd ios-native
SIM='iPhone 17 Pro'
PRIMARY='platform=iOS Simulator,name=iPhone 17 Pro,OS=27.2'
APP=com.andyaziri.joylogue
```

## Before the talk (10 minutes ahead)

1. **Build and install** a fresh Debug build:

   ```bash
   xcrun simctl boot "$SIM" 2>/dev/null; open -a Simulator
   xcodebuild -project Joylogue.xcodeproj -scheme Joylogue -destination "$PRIMARY" -derivedDataPath build/demo build
   xcrun simctl install booted build/demo/Build/Products/Debug-iphonesimulator/Joylogue.app
   ```

2. **Warm up the proxy** (a cold Edge Function plus a fresh Twitch token can take a few seconds;
   the first request pays for it, not the audience). Uses only the public anon key from the
   xcconfig, never printed:

   ```bash
   tools/smoke-proxy.sh            # search "hades" + the negative checks, or just:
   ANON=$(grep -E '^SUPABASE_ANON_KEY' Config/Joylogue.xcconfig | sed 's/.*= *//')
   for q in balatro astro%20bot; do
     curl -s -o /dev/null -w "%{http_code} %{time_total}s\n" \
       "https://zbbmxypfrlbgfegekrrp.supabase.co/functions/v1/igdb/search?q=$q&limit=20" \
       -H "apikey: $ANON" -H "Authorization: Bearer $ANON"
   done
   ```

   Both lines must print `200`. Anything else: see "Fallbacks".

3. **Seed the demo backlog** and get past onboarding once (`-resetStore` also resets onboarding):

   ```bash
   xcrun simctl launch booted $APP -resetStore -seed demo
   ```

   Tap **Skip for now**. Home shows Tonight's Pick (Helldivers 2) and the rails.

4. **Rehearse the deep-link prompt.** A link opened with `simctl openurl` shows the system's
   "Open in “Joylogue”?" alert (in the M4 checks it appeared again on later links, so expect it
   on stage too):

   ```bash
   xcrun simctl openurl booted "joylogue-swift://tonight"
   ```

   Tap **Open**. It's system UI, not the app: say so and tap Open.

5. **Relaunch clean** for the talk (same store, onboarding already done):

   ```bash
   xcrun simctl terminate booted $APP
   xcrun simctl launch booted $APP -seed demo
   ```

6. Open in a second window: Xcode with `Joylogue.xcodeproj`, `Features/Rating/` and
   `supabase/functions/_shared/catalog.ts`; Accessibility Inspector (Xcode → Open Developer Tool)
   targeting the simulator; a terminal in `ios-native/`.

Links used on stage (copy them into the simulator's pasteboard with
`echo -n '<link>' | xcrun simctl pbcopy booted` just before pasting):

| Purpose | Link | Expected |
|---|---|---|
| YouTube trailer (step 3) | `https://www.youtube.com/watch?v=wHMNQzLG_Jg` | oEmbed "Astro Bot - Announcement Trailer \| PS5 Games" → **Astro Bot** (matched) |
| Store page (optional) | `https://store.steampowered.com/app/2379780/Balatro/` | "Balatro on Steam" → **Balatro** |
| Deep link (step 5) | `joylogue-swift://game/1942` | The Witcher 3 detail on the current tab |

## The script

### 1. The core loop (4 min)

1. **Search** tab → type `Balatro` (live results come from the IGDB proxy).
2. Tap the Balatro row: the cover **zooms** into the detail (matched transition).
3. **Save** (success haptic after the write) → **Status** menu → **Playing**.
4. Tap the progress card → drag the **arc** round to 100 (or the stepper +). At 100 the app asks
   **"Mark as completed?"** → **Mark completed** → **Rate game**.
5. Tap/drag the stars to **4.5** ("Masterpiece"), **Save**.
6. Talking point, the review-prompt policy (`RatingManager`): only after a *completed* game is
   rated, never on the first launch, never in a session with a failure toast, once per version.
   (Today's rating may show the system prompt; that's the policy working.)

### 2. Deciding what to play (2 min)

1. **Home**: Tonight's Pick with **Start playing** (opaque pill) and **Shuffle** (glass circle)
   in one `GlassEffectContainer`. Tap Shuffle twice, then Start playing ("Now playing …").
2. Scroll: **Quick wins** (short want-to-play games, from playtime data), **Because you liked**
   (built from your top-rated game), **Still on your wishlist** (saved 14+ days ago).

### 3. Save at discovery (2 min)

1. Home toolbar → **link** button (the TipKit tip points at it).
2. Paste the YouTube trailer (see the table) → **Find this game** (or the system **Paste** button, then Find): the title comes from YouTube's
   oEmbed, the game is matched on device (no AI service) against the proxy's search.
3. **Add to backlog**: the **"Found in the Wild"** badge reveal follows (first game saved from a
   link; "First Save" was earned silently by the seeded backlog). **Done** → **View details** →
   the **Source** row: "Saved from YouTube · Open original post".

### 4. Accessibility live (3 min)

1. **VoiceOver rating.** There is no VoiceOver in the simulator: in Accessibility Inspector pick
   the rating control (detail → **Rate**). It is one element, value "3.5 of 5 stars, Great";
   use **Actions → Increment/Decrement** (= swipe up/down) and the speaker button to hear it.
2. **AX5**: `xcrun simctl ui booted content_size accessibility-extra-extra-extra-large` (live).
   The Home rails become vertical lists, grids drop to one column, nothing truncates.
   Back: `xcrun simctl ui booted content_size large`.
3. **Reduce Motion**: Settings app → Accessibility → Motion → Reduce Motion **on**, back to
   Joylogue, tap a cover: the zoom becomes the standard push; toasts and the badge reveal fade
   instead of moving. Turn it off again.
4. **The audit test and the contrast table**:

   ```bash
   xcodebuild -project Joylogue.xcodeproj -scheme Joylogue -destination "$PRIMARY" \
     -only-testing:JoylogueUITests/AccessibilityAuditTests/testHomeAuditDark test   # ~1 min after a build
   python3 tools/contrast-check.py   # plan §3.1, incl. finding 4: white text needs a ≥ 55 % scrim
   ```

   (Or show the green test run recorded beforehand.)

### 5. Share (1 min)

1. On any game detail: toolbar **Share** → the share sheet previews the 1080 × 1350 card (always
   dark, fixed text size, deep link in the text).
2. Close it, then from the terminal: `xcrun simctl openurl booted "joylogue-swift://game/1942"`
   → The Witcher 3 opens on the current tab; Back returns to where you were.

### 6. Architecture (2.5 min)

- Folder tree: `App/` (composition root, router, deep links), `Features/<Feature>/`, `Shared/`,
  `Services/`. Show `Features/Rating/RatingViewModel.swift`: protocol + `Impl` + `Preview`;
  `RatingSheet` is generic over the protocol; its **AX5 `#Preview`** renders without a store or
  network.
- The Edge Function (`supabase/functions/_shared/`): fixed routes and genre/platform allowlists,
  Apicalypse queries built server-side; not an open proxy. Twitch credentials exist only as
  function secrets; the app only holds the public anon key (`tools/secret-scan.sh`).
- One scheme, one xcconfig; the test count from the last full run (see the M4 report).

### 7. German (0.5 min)

```bash
xcrun simctl terminate booted $APP
xcrun simctl launch booted $APP -AppleLanguages "(de)" -AppleLocale de_DE
```

Home and Backlog in German (plurals: "1 Spiel" / "3 Spiele"). Back to English: relaunch without
the two arguments.

## Fallbacks

| Problem | What to do |
|---|---|
| **Offline / venue Wi-Fi down** | Relaunch with fixtures: `xcrun simctl launch booted $APP -seed demo -stubNetwork`. Search answers from the recorded fixtures (type `Hades`), link import resolves the fixture links (`https://www.youtube.com/watch?v=YZZFlcE0fWE` → Hades), the backlog and detail work. Covers aren't loaded under stubs. To *show* the offline state on purpose: `-simulateOffline` (banner + "You're offline" with Retry). |
| **Rate limit / slow proxy** ("Too many requests", "This is taking too long") | Wait 2–3 s and tap **Retry** (IGDB allows 4 req/s; the proxy retries 408/429/5xx itself). Results already loaded are cached by the client. Don't type fast in Search (it debounces, but each new query is a request). If it persists, switch to `-stubNetwork` as above. |
| **"Open in “Joylogue”?"** appears on stage | Expected with `simctl openurl`: tap **Open**. |
| A tip popover (Shuffle, link button) is showing | Tap ✕ or anywhere outside it; tips come back until used ("Show tips again" in Settings resets them). |
| A badge reveal covers the screen | **Done**; reveals queue one after the other. |
| The link import can't find a title | It falls back to Search, prefilled, with the link kept as the source: search and add from there. |
| Something looks stuck | `xcrun simctl terminate booted $APP && xcrun simctl launch booted $APP -seed demo` (the seed resets the library in a second). |
| Nothing works | Play the backup recording (below). |

## Backup recording

A full scripted run of this demo (live proxy, `-seed demo`) is driven by the opt-in
`DemoRehearsalTests` and recorded with `simctl`:

```bash
DEVICE=<udid of the recording simulator>
xcrun simctl io "$DEVICE" recordVideo --codec h264 --force ~/Movies/joylogue-demo-backup.mp4 &
REC=$!
TEST_RUNNER_DEMO=1 xcodebuild -project Joylogue.xcodeproj -scheme Joylogue \
  -destination "platform=iOS Simulator,id=$DEVICE" -parallel-testing-enabled NO \
  -only-testing:JoylogueUITests/DemoRehearsalTests test
kill -INT $REC
```

The video covers steps 1, 2, 3, 5, the AX5 Home and German; VoiceOver, Reduce Motion and the
terminal parts are narrated live. The M4 rehearsal recording (iPhone 17 Pro, iOS 27.2, live
proxy, about 4 minutes) is at `~/Movies/joylogue-demo-backup.mp4`, outside the repository.
