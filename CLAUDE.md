# Orion — Flutter app

Rules of the house. Read before writing code; these are not suggestions, and a
change that breaks one of them should be argued for explicitly rather than
slipped in.

## What this is

The Flutter client for **Orion**, a lap-timing and telemetry app for
track-day drivers. Targets **Android and iOS only** — no web, macOS, Windows or
Linux. Do not add those platform folders.

Sibling repositories:

| Repo | Role |
|---|---|
| `chasetoyo/orion` | this app |
| `chasetoyo/perseus` | Go + Echo backend, PostgreSQL, Firebase token verification |
| `chasetoyo/spring` | ELM327 / OBD-II Dart library (`elm327_obd`, `elm327_obd_bluetooth`) |

The OBD2 layer is **not** reimplemented here. When OBD work starts, depend on
Spring's packages via a git or path dependency.

---

## Architecture

```
lib/
  main.dart              entry point; nothing but bootstrap + runApp
  bootstrap.dart         pre-runApp setup, returns ProviderScope overrides
  app.dart               MaterialApp: themes, l10n, AuthGate

  core/                  cross-cutting, feature-agnostic
    config/              AppConfig (dart-defines), firebase_options (placeholder)
    localization/        context.strings extension
    result/              Result<T>, AppFailure hierarchy
    storage/             KeyValueStore interface + implementations
    theme/               palette, typography, spacing, gradients, ThemeData

  l10n/                  app_en.arb + generated/ (do not hand-edit generated/)

  services/              the outside world, always behind an interface
    auth/                AuthService + Firebase implementation
    http/                HttpService + Dio implementation
    api/                 typed Perseus clients and models
    database/            TrackStore + drift implementation
    location/            LocationService + geolocator implementation
    maps/                MapTileSource + OpenStreetMap, OpenFreeMap roads,
                         Mapbox satellite
    media/               PhotoPicker + ProfilePhotoStore
    export/              FileExporter, PictureSharer: files and pictures out
    files/               DocumentPicker: the platform's file browser;
                         SharedDocuments: files other apps share to Orion
    diagnostics/         AppLog: keeps every `debugPrint` in a shareable file;
                         CrashReporter + Crashlytics implementation
    analytics/           Analytics, AnalyticsEvent + Firebase implementation

  features/<name>/
    application/         controllers, providers, no widgets
    presentation/        screens and feature-local widgets

  widgets/               the shared `Rl*` widget library
```

**Dependency direction:** `features` → `services` → `core`. Never the reverse.
`core` imports nothing from `features` or `services` except the generated
strings.

---

## The swappability rule

The app depends on **interfaces**, never on vendors.

* `AuthService` (`services/auth/auth_service.dart`) is the app's entire
  dependency on an identity provider. `package:firebase_auth` may be imported
  **only** inside `services/auth/firebase/`. Replacing Firebase means writing
  one new class and changing one line in `services/auth/auth_providers.dart`.
* `HttpService` (`services/http/http_service.dart`) is the app's entire
  dependency on an HTTP client. `package:dio` may be imported **only** inside
  `services/http/dio/`. Same deal: one new class, one line in
  `services/http/http_providers.dart`.
* `KeyValueStore` wraps preferences the same way, as do `PhotoPicker` and
  `ProfilePhotoStore` (`package:image_picker` only in `services/media/`),
  `DocumentPicker` (`package:file_selector` only in `services/files/`),
  `TrackStore` (`package:drift` only in `services/database/drift/`) and
  `LocationService` (`package:geolocator` only in `services/location/`).
* `PictureSharer` sends a session picture out (`package:share_plus` only in
  `services/export/`), with our own native code opening one app directly:
  `PictureSharePlugin.swift` and `PictureShare.kt`. Android can hand a picture
  to any app; iOS only to Messages, because Instagram, Facebook and Snapchat
  want a registered app ID there. The phone's own menu covers the rest.
* `SharedDocuments` is backed by our own native code, not a package:
  `SharedDocumentsPlugin.swift` and `SharedDocuments.kt` / `ShareActivity.kt`.
  A shared file is untrusted. It gets the size limit and the server's checks a
  picked one gets, and Android refuses links to Orion's own files.
* `MapTileSource` is the app's entire dependency on a map provider — `RlMap`
  asks it for tiles and never names one. The OpenStreetMap URL template lives
  only in `services/maps/osm/`, and its attribution is not optional: showing
  credit is a condition of using the tiles, so `RlMap` always paints it.
  Lap replays use `replayTileSourceProvider`: Mapbox satellite (only in
  `services/maps/mapbox/`) when `MAPBOX_TOKEN` is set, else OpenStreetMap.
* The free drive map, replay included, is `roadMapTileSourceProvider`:
  OpenFreeMap's shapes (only in `services/maps/openfreemap/`), painted on the
  phone in the palette's `map*` colours. Free, no key, and it can be served from
  our own machine by changing one address. Always show its three credits
  (`roadMapCredits`).
* `CrashReporter` and `Analytics` report from release builds with a prod config
  and nowhere else (`package:firebase_crashlytics` only in
  `services/diagnostics/firebase/`, `package:firebase_analytics` only in
  `services/analytics/firebase/`). Every event is a constructor on
  `AnalyticsEvent`: kinds and counts, never a name, an email, a place or a lap
  time. Both wait for the driver's yes (`usageSharingProvider`), asked for by
  `UsageConsentGate` and changed in Settings > Privacy. A new screen's route needs a `RouteSettings` name, or its visits aren't
  counted. See `docs/crash-reports-and-analytics.md`.
* The transport gets its bearer tokens through `AuthTokenProvider`, so it knows
  nothing about auth. The bridge is `AuthTokenProviderAdapter`, and the
  dependency runs auth → http, never the other way.

If you find yourself importing a vendor package outside its designated folder,
the design is wrong, not the rule.

## Errors

* Services **never throw across their boundary.** They return `Result<T>`
  (`Ok` / `Err`) carrying an `AppFailure`.
* `AppFailure.describe(strings)` produces the user-facing message. Widgets call
  that; they never switch on the failure type to pick copy.
* Provider-specific error codes are mapped to the neutral `AuthFailureReason`
  enum at the vendor boundary.
* **Two messages cover everything the driver can't act on.** No answer is
  "No connection. Check your network and try again." (`ConnectionFailure`); any
  error from the server is "Something went wrong. Please try again."
  (`UnexplainedFailure`). Never word one by status code, and never say that the
  server is busy or refused. An error the driver can fix gets its own type.
* **Every one of them comes with a way to try again.** A screen that couldn't
  load is an `RlFailureState`; a failed action leaves its own button ready.

## State

* **Riverpod.** Services and controllers are exposed as providers so tests can
  override them; see `test/support/fake_auth_service.dart`.
* Screens do **not** navigate on sign-in or sign-out. They change auth state;
  `AuthGate` watches the stream and swaps the tree. One source of truth.

## Auth invariants

`docs/app-flow.md` has the diagrams. The rules that must not be broken:

* **`AuthGate` is the only place that decides signed-out / unconfirmed /
  signed-in.** Nothing else may push or pop a route in response to auth state.
* **An unconfirmed email gets no further than `VerifyEmailScreen`.** There is no
  "continue anyway", and no other screen may be reachable around it.
* **`AuthService.refreshUser()` must emit on `authStateChanges` even when
  nothing changed.** Email confirmation has no push hook — the controller polls
  and the gate reacts to the emission, so a silent refresh would strand the user
  on the confirmation screen.
* **A session the provider says is over is signed out**, in
  `AuthTokenProviderAdapter`. A token that couldn't be fetched for any other
  reason — offline, rate limited, a fault at the provider — signs nobody out,
  and neither does a 403, a 429 or a 5xx from the launch check.
* **One retry on 401, never a loop.** Refresh, replay once, and if that is
  rejected too, sign out.
* Controllers that own a `Timer` must give their state value equality and skip
  no-op writes. An idle tick that rebuilds the screen schedules a frame forever,
  which burns battery and makes `pumpAndSettle` hang in tests.

---

## UI rules

**Do not make it look like a default Flutter app, and do not make it look like
AI generated it.**

* **Custom widgets first.** Use the `Rl*` library in `lib/widgets/`. Do not use
  `ElevatedButton`, `TextButton`, `OutlinedButton`, `ListTile`,
  `BottomNavigationBar`, `NavigationBar` or a stock `AppBar` in feature code. If
  a shared widget is missing, add it to `lib/widgets/` rather than styling
  Material inline.
* **No dialogs.** No `showDialog`, no `AlertDialog`. Confirmations, pickers and
  detail overlays go through `showRlSheet` / `RlSheet` in
  `lib/widgets/rl_sheet.dart`. Errors appear inline as an `RlNotice`, next to
  whatever produced them.
* **Gradients stay simple.** Two stops, one hue family, low contrast — see
  `AppGradients`. No multi-colour washes, no neon.
* **Both themes are first-class.** Every colour comes from `context.palette`
  (`AppPalette`), which resolves per brightness. Never hard-code a `Color` in a
  widget; add a semantic slot to `AppPalette` instead. Check both themes before
  calling a screen done.
* **Delta colours are fixed by the product spec:** green faster, red slower,
  purple session best. They are identical in light and dark. Don't reuse them
  for anything else. Purple is the *mini-sector* best — "nothing has been
  quicker through here". A whole lap that is the session's fastest is **green**
  on the summary and in the lap times, because there it is the time to beat
  rather than a delta against one.
* **Spacing and radii come from `AppSpacing` / `AppRadii`.** No loose numbers in
  layout code.
* **Pickers are spinners, in a sheet.** `showRlSpinnerSheet` — never
  `showDatePicker`, which is a dialog. Dependent columns go through
  `columnsBuilder` so an impossible value can't be returned.
* **Measurements are stored metric and displayed per `UnitSystem`.** Convert at
  the edges through `Distance` / `Speed`; never store a display unit, and never
  default an unset field into the payload.
* **Custom painting over assets** for marks and motifs, so they inherit the
  palette and scale cleanly.

## Strings

* **Every user-visible string lives in `lib/l10n/app_en.arb`.** No exceptions,
  including error copy, empty states and button labels.
* Read them as `context.strings.<key>` (the `StringsContextX` extension).
* After editing the ARB, run `flutter gen-l10n`. The generated output in
  `lib/l10n/generated/` is committed and excluded from analysis; never edit it
  by hand.

## Dart style

* **`const` wherever possible.** `prefer_const_*` are configured as **errors**,
  not hints. Constructors are `const` unless they can't be.
* Explicit types on locals and collection literals (`<Widget>[…]`) — this
  codebase favours legibility over inference.
* Single quotes, trailing commas, relative imports within `lib/`.
* Constructors first in a class; `always_declare_return_types` on.
* Widgets stay small. A `build` longer than a screenful should be split into
  private widget classes, not helper methods returning `Widget`.
* Comments explain **why**, not what. Don't narrate the code.

---

## Configuration placeholders

Two things are intentionally unfilled, and the app is built to boot without
them rather than crash:

1. **`lib/core/config/firebase_options.dart`** — empty API keys. Replace with
   `flutterfire configure --platforms=android,ios`. Until then
   `DefaultFirebaseOptions.isConfigured` is false, `bootstrap` skips Firebase,
   and `UnconfiguredAuthService` stands in — the sign-in screen loads and
   reports a clear configuration error on submit.
2. **`AppConfig`** — build-time values from `--dart-define`. Copy
   `config/dev.json.example` to `config/dev.json` and run with
   `--dart-define-from-file=config/dev.json`. `config/*.json` is gitignored.

Neither file should ever be committed with real secrets.

---

## Commands

```sh
flutter pub get
flutter gen-l10n                 # after editing lib/l10n/app_en.arb
dart run build_runner build      # after editing drift tables
dart format .                    # before every flutter test / flutter analyze / commit
flutter analyze                  # must be clean; warnings are not acceptable
flutter test
flutter run --dart-define-from-file=config/dev.json

# integration tests: fakes by default, or the real Perseus and auth emulator
flutter drive --driver=test_driver/integration_test.dart \
  --target=integration_test/auth_flow_test.dart -d <device> \
  [--dart-define-from-file=config/test.json]   # copy config/test.json.example
```

`integration_test/nightly_test.dart` runs the whole app against a real Perseus
every night (`docs/end-to-end-tests.md`). It needs a server, so it has no fakes
mode. Keep it to flows that cross both sides; one screen belongs in
`screens_test.dart` or a widget test.

`flutter analyze` clean and `flutter test` green are the bar for any change.
Run `dart format .` first, every time — not just on files you touched. A
partial-repo `dart format` reformats whatever else has drifted since the last
run and buries the real diff in whitespace noise; formatting the whole tree
on every pass keeps that drift at zero instead of letting it accumulate for
someone else to trip over.

While iterating, run only the test files touching what changed (e.g.
`flutter test test/widgets/rl_button_test.dart`), not the whole suite —
the full run is slow enough to break flow and isn't needed to check a
single fix. Do not run the full `flutter test` unless you think you broke
a lot of things. Otherwise it is sufficient to run unit tests.

## Track authoring

**A driver authors timing lines. A driver does not draw the track's shape.**

`LapCrossingDetector` takes one start line and nothing else, so corners and a
driving line were never timing inputs — they are illustration, and a lap's own
GPS trace is a better one than anyone can tap out on a phone. The corner tool
is gone from the editor. `corners` stays in `TrackGeometry` and
`TrackOutline`: half the seeded catalog has no driving line and is drawn from
its apexes.

* `TrackEditorScreen` is four steps — start, finish, sectors, name — and **not
  one-way**. Back walks them in reverse, the step's own button walks them
  forward, and nothing a step placed is lost by leaving it. Naming is the last
  thing left to decide, so the button under the name saves and leaves; there
  is no review step reading the map back to a driver who is looking at it.
  Step 4 is an in-tree panel rather than a sheet, because a sheet is a route
  and the header has to stay live behind it, and it does not dim the map. The
  panel pads itself over the keyboard: `resizeToAvoidBottomInset` is off,
  because a viewport that resizes re-frames the map's camera on every frame of
  the keyboard's slide.
* A track is **car, kart, or both** — `authorableTrackTypes`. RC stays a
  catalog type and a filter, and a seeded RC track keeps it, but the editor
  never offers it. Clearing every type is allowed and kills the save rather
  than being refused: a control that ignores a tap reads as broken.
* **A published layout's geometry is not editable.** Timing lines are what a
  season of laps was measured against, so there is no `EditConfig` target —
  a layout drawn wrong is deleted and drawn again, taking its laps with it.
  `EditTrack` (name and types) stays.
* Step 2's resting state is a question, not a tool. `finishArmed` gates it: a
  tap places nothing until "Place a line" says a finish line is wanted, so a
  circuit driver never draws one by accident. No finish line *is* the finish
  line.
* **Start, finish and sector are told apart by form, not hue** — solid,
  chequered band, dashed and numbered. Green, red and purple are lap deltas,
  and colour alone fails in glare. `TimingLinePainter` is the single
  implementation, shared by the editor and the track map.
* **The start line's arrow is earned, not assumed.** A line's endpoint order is
  whichever post the author tapped first, so it says nothing about which way a
  lap runs. The direction comes from `TrackOutline.startLineTravel` — the chord
  of the driving line that passes through the start line, in the order it was
  driven — handed to `TimingLinePainter.line` as a screen-space `travel` vector
  so the sign is taken in one space and no projection's handedness has to be
  reasoned about. No driving line, no arrow: the editor and every layout
  awaiting its first backfill draw a plain solid line, because an arrow guessed
  from endpoint order is wrong half the time.
* A layout with no outline still draws its lines. `TrackMapOverlay` takes an
  optional `TrackOutline` plus the lines, and `TrackMapScreen` frames on the
  lines' own bounds when there is no shape.
* `TrackLayoutMark`'s ring is the **not-driven-yet** state, not missing data.
  Every undriven track reads the same on purpose: a dotted generic loop would
  be mistaken for the real outline.
* `DrivingLineBackfill` closes the loop — after a session upload succeeds,
  `DrivingLineBackfillController` decimates the first completed lap with
  Ramer–Douglas–Peucker, fits Catmull-Rom handles and PATCHes
  `sample_driving_line`. First lap wins, only on layouts this driver owns, and
  **failure is silent and retryable**: a missed backfill costs a drawing, not
  a session. The renderer needs no changes — it already prefers a driving line.

---

## Saved sessions

Opening a session saves all of it, and every screen reads the phone's copy
first (`features/sessions/application/saved_session_data.dart`).

* **Only opened sessions are downloaded.** The exceptions are the route on a
  free drive's list row, and the laps and telemetry of a session a driver picks
  comparison lap from, plus the laps of the session holding their best there.
* A saved answer is current while the session's `computed_at` is the one it was
  saved under. An outdated one is still shown until its replacement arrives.
* A new per-session endpoint gets a `SavedPiece`, and a line in
  `SavedSessionData.download` if a screen needs it offline.
* **A schema upgrade never drops these tables.** Add a column with its own step.

---

## Following and sharing

Drivers follow each other and see each other's sessions. `features/sharing/`
has the screens, and `docs/sharing.md` in Perseus the rules.

* **Perseus decides who sees what, and the app never guesses.** It answers 404
  both for what isn't there and for what this driver may not see, so no copy
  says which it was.
* **Another driver's session has the id `shared:<uuid>`** (`SharedSessionId`).
  `ApiEndpoints` sends such an id to the read-only `/shared/sessions` routes,
  and `savedSessionDataFor` to memory. The session screens take either kind.
* **Nothing of another driver's is written to the phone.** A copy would outlive
  their taking it back. `SharedSessionCache` is emptied when the session closes.
* `sharedSessionProvider` asks again every 30 seconds, on return to the app, and
  on any 404. Once the session is gone, `SharedSessionScreen` closes whatever is
  open over it and says so. Losing signal closes nothing.
* **A new per-session screen must work read-only**, and text on one never says
  "your" about the driving: it may be somebody else's.
* A profile starts private and a free drive does too. Going public is confirmed
  first. There are no push notifications: requests show as a dot on the menu.

---

## Backend contract

Perseus is documented by `docs/perseus-swagger.json` (a copy of the backend's
generated spec). Route paths live in `services/api/api_endpoints.dart` — add
there, not inline. Auth is `Authorization: Bearer <ID token>` on every `/api/v1`
route; the interceptor handles attachment, one refresh-and-retry on 401, and
sign-out on a second 401.

Go omits zero values from JSON, so treat almost every field as absent-able and
read it through the `JsonReader` extension in `services/api/models/json.dart`.

The track geometry columns (`start_line`, `split_lines`, `corners`,
`sample_driving_line`) are `json.RawMessage` passthroughs — the server never
inspects them, so **their shape is a client-side contract**. Parse them
defensively through `services/api/models/track_geometry.dart`, and keep the
test fixtures copied from real seed rows so a shape change breaks a test rather
than a screen.

**The list endpoint never reports deletions** (it hard-filters `deleted =
false`), so `updated_after` can only add or change rows. Each page also carries
`catalog_count`; when it differs from what the phone holds, `TrackSyncController`
fetches `/tracks/ids` and drops what is not in it. Both must send the same
filters. There is no periodic full sync, and adding one back needs a reason.

**A session too short to keep is never uploaded by default.** Under 30 seconds
or 200 metres with no completed lap (`session_minimum.dart`), `stop()` leaves
the recording open and the stopwatch asks: Discard, or Save anyway. If the app
dies before the answer, the next launch deletes it.

**A circuit session that never crosses the start line is kept as a free
drive.** `stop()` changes its type, and the upload does it for one the app died
in the middle of. It is never dropped: the driver was told it was saved.

**Lap timing is the client's to report, not the server's to infer.** Perseus
can only rebuild a lap from `MIN`/`MAX` of the samples carrying its number,
which loses the gap between laps and cannot tell a finished lap from an
abandoned one. So `RecordedLapRows` records every boundary as it happens and
`BackfillRequest` sends the `laps` array:

* A lap is closed **by a crossing and by nothing else.** Stopping the recorder
  never closes the lap that was running. That unclosed last lap is the in-lap,
  and marking it finished is how a half-lap becomes a personal best and then
  the benchmark for every later session at the track.
* A circuit session ends itself after 90 seconds outside the track
  (`boundsExitGrace`), or once the car is parked: after 30 seconds standing the
  End sheet opens, and with no answer the session ends 2 minutes later. Parking
  counts **only once a lap has begun**, so waiting on the grid ends nothing.
* `duration_ms` is the interval the timer measured and the driver was shown,
  to the millisecond. Never `ended_at - started_at` recomputed.
* Every lap goes, lap 0 included; any lap omitted falls back to sample bounds.
* The array must satisfy the server's rules before it is sent
  (`BackfillRequest._rejectionReason`). A 400 rejects the whole upload and
  parks the drive in `failed`, so a bookkeeping bug drops the lap timing and
  keeps the session, rather than the other way round.
