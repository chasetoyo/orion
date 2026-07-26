# Perseus follow-ups — backfill

Everything the lap timer needs from `POST /api/v1/sessions/backfill` already
works. This is not a list of bugs; it's a list of behaviours the client
currently works around, written up so a future change to Perseus itself can
retire the workaround rather than add a second one on top of it.

None of this is implemented server-side by this change. The client-side
workaround for each item is named so the two stay linked.

---

## 1. No idempotency key

`FindOverlappingSession` excludes sessions with `status = historical`, so a
retried backfill POST is indistinguishable from a second drive and creates a
second session. There's nothing in the request or response to detect a
duplicate after the fact.

**Client workaround:** the recorder never retries automatically after a
`TimeoutFailure` — that's the one failure where the original request may have
already been accepted. It's parked in `RecordingUploadState.failed` and only
retried on an explicit user tap (`RecordingUploadController.retry`). Every
other transport failure is safely retried, because a real connection refusal
or DNS failure means the server never saw the request.

**Fix:** accept a client-generated idempotency key (the recorder's local
`RecordedSession.id` is already a good candidate) on the backfill route, keyed
per-user, so a retried request with the same key returns the original
session rather than creating another one.

---

## 2. Lap duration comes from array order, not timestamps

`closeBackfilledLaps` takes a lap's start time from whichever sample for that
`lap_number` appears **first in the uploaded array** — not the sample with the
earliest `recorded_at`. An unsorted payload silently produces wrong lap
durations with no error.

**Client workaround:** `BackfillRequest` sorts every sample by `recorded_at`
ascending in its constructor (`_sortedByRecordedAt`), unconditionally. There is
no path from a recording to a request that skips this.

**Fix:** derive lap boundaries from `recorded_at`, not array position. The
client already sends a timestamp on every sample; the server should trust it
over ordering.

---

## 3. One session per POST, and it can't be chunked

Splitting a large session across multiple backfill calls doesn't work for two
independent reasons: `FindOverlappingSession` (see #1) would create one session
per chunk instead of appending to the first, and `closeBackfilledLaps` skips
any lap that already has `ended_at` set — so a lap split across a chunk
boundary freezes at whatever duration the first chunk gave it.

**Client workaround:** the whole session goes up in a single request. At 10 Hz
a 20-minute track session is on the order of 10–15k samples (a few MB), and the
request carries a five-minute timeout (`SessionsApi.backfillTimeout`) instead
of the transport's ordinary 30-second one, since the server inserts every
sample and computes the summary synchronously before responding.

**Fix:** either a bulk insert path that accepts multiple requests for the same
session (needs #1 to identify "the same session" in the first place), or a
streaming/chunked upload endpoint that assembles the samples server-side
before running lap closure and summary computation once, at the end.

---

## 4. The summary is computed synchronously inside the request

Backfill inserts every sample, closes every lap, and computes the session
summary all inside the HTTP request. For a session at the top of the size
range in #3, that's thousands of row inserts plus the scoring pass before the
response can return.

**Client workaround:** none beyond the extended timeout in #3. If the request
fails partway through, the app has no way to know how much of it landed.

**Fix:** insert and return quickly (202-style), and compute the summary in the
background the way it already works for live sessions — `SessionSyncController`
already backfills summaries for sessions that don't have one yet, so a
historical session missing its summary at first is a state the client already
knows how to handle.

---

## 5. `elapsed_s` rejects an honest zero

`elapsed_s` has `binding:"required"` on a `float64` field. Go's binding
validator treats the zero value of any type as "absent" for a `required` tag,
so a session's first sample — genuinely zero seconds in — fails Go's binding
validation, and the whole request comes back as an opaque `400 {"error":
"invalid payload"}` with nothing pointing at which field or sample caused it.

**Client workaround:** `BackfillRequest` and `SessionRecorder` both floor
`elapsed_s` at `minimumElapsedSeconds` (0.001s) rather than ever sending an
exact `0.0`.

**Fix:** drop `binding:"required"` from `elapsed_s` — a sample's position is
guarded by its own required tags, and an absent `elapsed_s` versus an honest
zero are already distinguishable by the field simply being present in the
JSON body either way. Bulk-insert bugs are painful enough to debug without an
error message that doesn't say which sample or field failed validation.
