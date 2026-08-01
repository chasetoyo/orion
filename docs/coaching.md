# Per-sector coaching

What a session's telemetry is turned into, and — just as important — what it
is not allowed to claim.

## The rule everything follows from

**The time delta is the truth; the score is a reading of it.**

Every factor is measured against a reference lap that actually happened, never
against an absolute target. There is no "good" cornering speed in the
abstract, only faster or slower than something the driver has already driven.
That is deliberately *not* the shape of the server's session scores
(`perseus/internal/service/summary_computer.go`), which divide by fixed
constants — 85 mph, 0.30 G — and so say more about the car than the driver.
Those still power the radar on the summary; nothing here uses them.

## The unit

One **sector**, from `LapAnalysis.sectorTimesFor`:

* the track config's `split_lines` when the layout has them, or
* three equal-distance thirds when it doesn't.

A derived third is **not** a timing sector and the screen says so
(`analysisDerivedSectors`). Distance, not time, is what gets divided — a slow
corner keeps whatever share of the lap's length it actually occupies, so two
laps stay comparable at each boundary instead of being sliced by a clock that
ran at different speeds for each of them.

Each sector is split again into three equal-distance **phases** —
braking / cornering / exit. Their durations sum exactly to the sector's, which
is why the per-factor deltas add up to the sector delta shown above them. That
is honest attribution rather than a model: no coefficient decides how much of
the loss "belongs" to braking, the clock does.

## The factors

| Factor | Score from | Explained by |
|---|---|---|
| Braking | delta through phase 1 | peak deceleration vs the reference's |
| Cornering | delta through phase 2 | minimum speed vs the reference's |
| Exit | delta through phase 3 | speed leaving the sector |
| Consistency | spread of this sector's times across the session | that spread, as a percentage |
| Line | mean distance from the reference's path | that distance, in metres |

`score = 10 × (1 − delta ÷ (reference × 10%))`, clamped. Ten means matched or
beat the reference; zero means a tenth slower through that phase, which is a
different corner rather than a rough edge.

**Consistency and line deliberately carry no time delta.** They describe the
same sector from another angle, and giving them a share would double-count it.

The weakest factor that actually costs time becomes the sector's one line of
coaching. Copy lives in `app_en.arb` and is chosen in the presentation layer —
`sector_analysis.dart` deals in numbers and carries no English.

## What the hardware can and cannot say

Measured: position, speed, longitudinal and lateral G, altitude, plus whatever
OBD channels were logged.

**Braking is inferred from deceleration, not read from a brake sensor** — it
includes engine braking and downhill sections, and a 0.15 G floor keeps a lift
or a slight gradient from being reported as a brake application that never
happened. **Steering angle, brake pressure and gear are not available at all**;
they need a CAN bus rather than the OBD-II port. Nothing in the analysis may
claim them, and the screen states the limitation once at the bottom rather than
beside every figure.

## Where the data comes from

Server-sourced, like the export, and **only when asked**. Pulling a whole
session's samples is the eager fetch `SessionsApi.samples` exists to avoid, so
the screen opens with a button rather than a spinner. Fetched samples are
written through the local cache on the way past, so a lap opened in playback
afterwards is already warm.

The subject is the session's quickest lap. Coaching a slow lap against a fast
one mostly says "drive faster"; a driver's best against what they have already
proven possible names something they can take.

## Reference

* **Default** — the quickest pass through each sector, whichever lap owned it.
  The theoretical lap: every one of those times has been driven, just never in
  the same lap.
* **Chosen** — any lap in the session, picked in a sheet and persisted per
  session under `analysis.reference.<sessionId>`.

## Not done

* **A reference lap from a *different* session.** The picker lists this
  session's laps only. Cross-session comparison means fetching a second
  session's samples and matching layouts, and it is not built.
* **Per-corner analysis.** Track configs already carry `corners` as apex
  points, and a corner is the unit a driver can actually act on — a sector
  spans several. The scoring engine would not change, only how the lap is cut.
* **Any cross-user benchmark.** Everything is self-referential by design.
