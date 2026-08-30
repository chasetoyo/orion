# Session type and free drive — what Orion needs to build

Perseus now has a `session_type` field (`circuit` | `hill_climb` | `free_drive`
| `drag`), chosen by the driver **before** the session starts. Nothing on the
client sends it yet, and nothing on the client can start a session without a
track — this is the handoff for the piece that's still Orion's to build.

Server side: `chasetoyo/perseus`, branch `update-sessions`, migration
`20260829000001_session_type.sql`. Read that migration and
`internal/model/model.go`'s `SessionType` block before starting — this doc
summarizes the contract but the source is the source.

**Status:** done, both sides. The checklists below are kept as the record of
what was built; see the closing note for the design fork's resolution.

---

## The contract, as it exists today

`POST /sessions/backfill` now requires `session_type` in the body — one of
`"circuit"`, `"hill_climb"`, `"free_drive"`, `"drag"`. Missing or unrecognised
values 400 with `model.ErrBadRequest`. It behaves like `track_config_id` and
`vehicle_id`: resolved only on the request that creates the session, ignored
on later chunks of an in-progress upload.

`track_config_id` stays independent and optional — a `circuit` session
requires one in practice (there's no lap timing without a start line), but the
server does not enforce that pairing. `hill_climb` and `drag` are
point-to-point disciplines that may reference a track config or may not;
`free_drive` is defined by carrying no lap-timing expectation, not by having
no track config. Don't infer type from whether a track is attached — send it
explicitly.

Every `GET` that returns a `Session` now includes `session_type` in the JSON.
`GET /sessions` also accepts an optional `?session_type=` filter.

---

## 1. Wire and local models

- [x] `services/api/models/backfill_request.dart` — `BackfillRequest` needs a
      required `sessionType` field, serialized as `"session_type"` in
      `toJson()`. `BackfillRequest.fromRecording` needs to pull it from
      `RecordedSession`.
- [x] `services/database/recorded_session.dart` — `RecordedSession` needs a
      `sessionType` field (not nullable — this is chosen before recording
      starts, same reasoning as `trackConfigId` being nullable *is* the
      free-drive signal today, except type is never absent).
- [x] `services/database/stored_session.dart` — `StoredSession` needs
      `sessionType` too, for whatever the server sync writes back.
- [x] `services/database/drift/session_tables.dart` (and the recording-side
      table in `drift/recording_tables.dart`) — add a `session_type` column.
      This is a schema migration: bump the drift schema version, add the
      migration step, then `dart run build_runner build`. Check
      `app_database.g.dart` regenerates cleanly.
- [x] `services/api/models/api_session.dart` — decode `session_type` off the
      wire like every other field, through `JsonReader` per the house rule (Go
      omits zero values, so treat it as absent-able even though the server
      always sends it now).

Pick a Dart representation for the enum consistent with how `TrackType`/other
Perseus enums are already modeled in this codebase — check for an existing
pattern before inventing one.

## 2. A place to choose the session type, up front

This is the actual gap. Nothing today lets a driver say "I'm free driving" —
`LapTimerScreen` assumes `circuit` unconditionally by requiring a
`SelectedTrack` before Start is even reachable.

- [x] Decide the entry point. Two shapes to weigh:
      - A picker sheet before Start, when no track constrains the choice yet
        (`circuit` implies picking a track next; the other three don't).
      - A separate "Free Drive" (and maybe hill climb / drag) action
        alongside the existing track-based timer, rather than folding
        everything into one screen's state machine.
      Given `LapTimerScreen`'s whole shape — `_NoTrack`, `_TrackReady`,
      `SelectedTrack` — assumes a track exists, a bolt-on branch inside it is
      likely to fight the existing states more than a parallel entry point
      would. Recommend confirming this with the user before committing either
      way; it's a real design fork, not a implementation detail.
- [x] Whatever the entry point, it has to produce a `sessionType` before
      `SessionRecorder.start` is called, since that's what get written into
      `RecordedSession` and eventually the backfill payload.

## 3. `SessionRecorder` / `LapTimerSetup` — a trackless recording path

`lib/features/lap_timer/application/session_recorder.dart` and
`selected_track_controller.dart`:

- [x] `LapTimerSetup` (`session_recorder.dart:32-45`) currently requires a
      non-null `trackConfigId` and `startLine`. Needs a shape that also
      accepts a `sessionType` and allows both to be absent — or a second
      constructor/variant for the trackless case. `SelectedTrack.setup`
      (`selected_track_controller.dart:35-43`) is the only place that builds
      one today; it'll need a sibling for non-circuit sessions, or to be
      generalized.
- [x] `SessionRecorder.start` (`session_recorder.dart:192`) takes
      `LapTimerSetup` as required non-nullable — needs to accept the trackless
      variant and skip:
      - `LapCrossingDetector` (`_detector`) — never armed when there's no
        start line, so `_applyCrossing` never fires and every sample stays on
        `lapNumber == 0` for the whole drive. This is what makes the summary
        and playback screens (see below) work with zero further changes.
      - the bounds-exit auto-stop (`_applyBounds`, `_hasLeftForGood`,
        `boundsExitGrace`) — there's no `GeoBounds` without a track config, so
        a trackless session just runs until the driver presses Stop.
- [x] `_recordSample` (`session_recorder.dart:512`) already takes `lapNumber`
      as a plain int parameter from the caller — no change needed there
      itself, just confirm the caller passes `0` unconditionally when
      untimed.
- [x] `_store.startRecording` (called at `session_recorder.dart:205`) needs
      the new `sessionType` argument threaded through to
      `RecordingStore`/`DriftSessionStore`.

## 4. Backend fields the app now must always send

- [x] `SessionsApi`/wherever the backfill POST is assembled needs
      `session_type` present on every request once `BackfillRequest` requires
      it (§1). This is a **required-field rollout**, not an additive one —
      make sure every code path that builds a `BackfillRequest` sets it before
      shipping, or every upload from an old build (or a missed call site)
      breaks with a 400 the driver can't fix.
- [x] Existing local recordings created before this change need a
      `sessionType`. On the drift migration (§1), backfill existing rows to
      `circuit` — matches what Perseus did for the same reason on its side.

## 5. What does NOT need to change — verified against the current code

- [x] Nothing. `SessionAnalysisController._analyse`
      (`session_analysis_controller.dart:134-141`) already drops every sample
      with `lapNumber <= 0`, so an all-lap-0 free drive naturally produces no
      sector analysis — the screen shows a plain empty state. This is correct
      today and needs no change once free drive exists.
- [x] Nothing, for the raw-data viewer. `LapPlaybackScreen` builds its map
      trace from raw sample positions via `TrackProjection.forPoints` and
      needs no track geometry; mini-sector tones degrade to neutral gray with
      no split lines. `SessionSummaryScreen._lapSlivers` doesn't filter the
      out-lap out of the list, and `StoredLap.isClosed` just checks
      `durationMs != null` — Perseus's `closeBackfilledLaps` closes lap 0 from
      sample timestamps alone, track or no track. So once §2 and §3 land, a
      free drive shows up as a session with one "Out lap" row, tappable
      straight into the full-drive map/graph view, with no summary/playback
      screen changes required.

## 6. Rough edges worth fixing while in this code

- [x] `SessionSummaryScreen._SummaryBody`
      (`session_summary_screen.dart:196-202`) shows a "scoring in progress"
      empty state forever when `session.hasSummary` is false, since nothing
      calls `ComputeSummary` for a trackless session. Once `sessionType` is
      known client-side, branch this: a non-circuit session should say
      something like "no lap scoring for this session" instead of implying a
      score is still coming.
- [x] Consider surfacing `sessionType` somewhere in `SessionRow`/session list
      — today every row implies a circuit lap-timing session (track name,
      lap count). A free drive with no track will show
      `sessionsUnknownTrack`, which reads as a sync problem rather than an
      intentional free drive. A small icon or label disambiguates that for
      free.

## 7. Strings and tests

- [x] New ARB entries for whatever picker/entry-point UI gets built (§2), plus
      the "no lap scoring" copy from §6. Run `flutter gen-l10n` after.
- [x] `session_recorder_test.dart` (if it exists) and anything constructing
      `LapTimerSetup` directly will need updating for the new
      required/optional shape.
- [x] A test for the trackless path end to end is worth having: start a
      recording with no `LapTimerSetup` track fields, feed it fixes, stop it,
      confirm samples land all at lap 0 and the backfill payload carries
      `session_type` and no crash on `TrackProjection`/`LapAnalysis` with an
      empty geometry.

---

## Open design question to raise with the user before starting §2

Session type is driver-selected, but the current screen (`LapTimerScreen`)
is built entirely around "pick a track, then time it." Free drive, hill climb
and drag don't fit that shape at all. Building §2 without first settling
whether this is one screen with branches or a separate flow risks a second
implementation attempt. Flag it rather than guessing.

---

## How the design fork was resolved

**A parallel entry point, reached from a chooser above the branch.** The
discipline is picked from a row of chips at the head of `LapTimerScreen`
(`SessionTypeBar`), which sits *outside* the track state machine; below it the
screen is either `_CircuitBody` — the old `_Settling`/`_NoTrack`/`_TrackReady`
switch, untouched — or `_UntimedBody`, which shares only the device-status row,
the pending-upload list and the Start bar. Nothing was bolted into
`_TrackReady`, and the two footers share their hardware gates through
`_clearHardwareGates` rather than duplicating them.

**Only `circuit` and `free_drive` are offered** — `SessionType.selectable`,
deliberately narrower than `values`. All four still decode off the wire, so a
session created elsewhere displays rather than crashes; but hill climb and drag
need staging, a run counter and point-to-point splits before a chip for them
would be anything other than an ordinary recording under a different name.

**A free drive attaches no track.** The server takes `track_config_id` and
`session_type` independently and would accept both, but the selected layout
belongs to the *lap timer* — filing a drive to the shops under Summit Point
because the timer was pointed there would put it in that circuit's session
list. `LapTimerSetup.untimed` still accepts a config id, since the contract
allows it and a point-to-point discipline would want one; nothing in this build
passes it.

The choice is persisted (`SessionTypeController`), and a stored value this
build no longer offers is coerced to the nearest one it does.

`LapTimerSetup` gained a second constructor, `LapTimerSetup.untimed`, rather
than making the circuit fields nullable everywhere: `startLine == null` is the
single fact the recorder branches on, and `timesLaps` names it. The stopwatch
reads the same flag — an untimed session loses the last-lap and best-lap tiles
entirely, shows the running session clock where the delta would be, and leaves Stop
alone in the bottom row, since a lap counter would read zero all afternoon and
the elapsed clock is already the readout above it.