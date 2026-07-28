# Perseus follow-ups — backfill

All five items below are **implemented server-side**. They were never bugs;
they were behaviours this client worked around, written up so the workaround
could be retired rather than have a second one grow on top of it.

What that means for Orion: **nothing is broken by the change, and nothing here
is done yet on the client.** Every new field is optional and the response shape
is unchanged, so the app keeps working exactly as it does today. Adopting them
is a separate piece of work, listed under each item as *client change still to
make*.

Server side: `chasetoyo/perseus`, migration `20260728000001_backfill_idempotency`.

---

## 1. No idempotency key — **fixed**

`FindOverlappingSession` excludes sessions with `status = historical`, so a
retried backfill POST was indistinguishable from a second drive and created a
second session.

**Now:** the request accepts an optional `upload_id`. It identifies one
recording, is unique per user, and a repeat returns the session already created
instead of a new one.

**Client change: done.** `BackfillRequest` sends `RecordedSession.id` as
`upload_id`, and `RecordingUploadController._stateFor` no longer treats a
timeout as terminal. It now routes by permanence instead: a `ServerFailure` in
400–499 other than 408 and 429 parks in `RecordingUploadState.failed`;
everything else — timeouts, network failures, 5xx, and a 401 that survived the
interceptor's refresh-and-replay — goes back to `pending` and retries on its
own.

**Left:** nothing. `RecordingUploadState.failed` is now reached only when the
server rejected the payload in a way retrying cannot fix.

---

## 2. Lap duration came from array order — **fixed**

`closeBackfilledLaps` took a lap's start from whichever sample for that
`lap_number` appeared **first in the uploaded array**, not the earliest
`recorded_at`. An unsorted payload silently produced wrong durations with no
error.

**Now:** lap bounds are derived from `recorded_at` throughout — the earliest
sample in the batch when the lap row is created, then recomputed from the
stored rows when the upload finalizes. Array order no longer affects the result.

**Client workaround, still in place:** `BackfillRequest` sorts every sample by
`recorded_at` ascending in its constructor (`_sortedByRecordedAt`).

**Client change still to make:** none required. The sort is now belt and
braces, and it is worth keeping — it costs nothing and the server no longer
depends on it.

---

## 3. One session per POST, and it couldn't be chunked — **fixed**

Splitting a large session across calls failed twice over: the overlap check
created one session per chunk, and `closeBackfilledLaps` skipped laps that
already had `ended_at`, freezing a boundary-spanning lap at the first chunk's
duration.

**Now:** requests sharing an `upload_id` and numbered with `chunk_index`
accumulate into one session. Laps close and the summary dispatches only when a
request arrives with `final: true`. A `backfill_chunks` row per accepted chunk
makes a replayed chunk a no-op rather than a double insert. Because lap bounds
come from the stored samples rather than the request body, a lap split across
two chunks reports the duration it actually had.

**Client workaround, still in place:** the whole session goes up in one request
with a five-minute timeout (`SessionsApi.backfillTimeout`).

**Client change still to make:** split large recordings into chunks. Worth
doing for the size range this was written about — a 20-minute session at 10 Hz
is 10–15k samples and a few MB, on a paddock connection.

---

## 4. The summary was computed inside the request — **fixed**

Backfill inserted every sample, closed every lap and computed the summary
before responding, which is what made the extended timeout necessary.

**Now:** backfill calls `DispatchIfAbsent` instead of `Compute`, so scoring
runs in the background under the same redis lock a live session uses when the
sweeper closes it. The request returns once the samples are durable.

**Consequence worth knowing:** the session returned from a backfill now
usually has **no summary yet**. `SessionSyncController` already backfills
summaries for sessions missing one, so this needs no client change — but a
screen that reads a summary straight off the backfill response would see null
where it used to see a value. Nothing does that today.

**Client change still to make:** none. The five-minute timeout could come down
once chunking lands, but it is harmless as is.

---

## 5. `elapsed_s` rejected an honest zero — **fixed**

`binding:"required"` on a `float64` meant Go's validator read a genuine `0.0`
— a session's very first sample — as absent, failing the whole request with an
opaque `400 {"error": "invalid payload"}` naming neither field nor sample.

**Now:** the tag is gone. A sample's position is guarded by its own required
tags, and zero round-trips correctly.

**Client workaround, still in place:** `BackfillRequest` and `SessionRecorder`
floor `elapsed_s` at `minimumElapsedSeconds` (0.001s).

**Client change still to make:** drop the floor and send the true elapsed time.
Low priority — a millisecond of error on the out-lap's first sample changes
nothing anyone can measure — but it is a lie in the data that no longer needs
telling.
