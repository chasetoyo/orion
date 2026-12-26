# Per-sector coaching

What a session's telemetry is turned into, and — just as important — what it
is not allowed to claim.

## The rule everything follows from

**The time delta is the truth.**

Everything is measured against a pass that actually happened, never against an
absolute target. There is no "good" cornering speed in the abstract, only
faster or slower than something the driver has already driven. There are no
0-10 scores here: a driver can act on a time and a speed, not on a 6.4.

## The unit

One **sector**, from `LapAnalysis.sectorTimesFor`:

* the track config's `split_lines` when the layout has them, or
* three equal-distance thirds when it doesn't.

A derived third is **not** a timing sector, so the screen calls it a part of
the lap (`analysisPart`). Distance, not time, is what gets divided — a slow
corner keeps whatever share of the lap's length it actually occupies, so two
laps stay comparable at each boundary instead of being sliced by a clock that
ran at different speeds for each of them.

Each sector is split again into three equal-distance **phases**: entry, middle
and exit. Their durations sum exactly to the sector's, which is why the three
figures on a card add up to the one above them.

## The tip

A card names one change, for the phase that lost the most time. The tip is
chosen by the measurement as well as the time (`PhaseVerdict.tip`), so it can
never contradict the figures beside it:

| Phase | Measurement | Lower than the quicker pass | Already matches |
|---|---|---|---|
| Entry | peak braking, G | brake harder | brake later |
| Middle | lowest speed | carry more speed | less time at the slowest point |
| Exit | leaving speed | power sooner | power sooner, same speed reached later |

Entry has two more cases: the quicker pass did not brake (brake less), and
neither did (carry more speed in).

A sector within 50 ms of the reference is on pace and gets no tip.

## The screen

The advice comes first and the data is one tap behind it. Each losing card
shows the time lost, the change to make, and the two measurements behind it.
"Show speed data" opens the speed chart and the time by phase. Choosing what to
compare against sits below the cards.

## The pictures

* **Track map** (`SectorLossMap`): the analysed lap, red where a phase lost at
  least 50 ms and thicker the more it lost, green where it gained. Tapping a
  sector's number scrolls to its card.
* **Speed chart** (`SectorSpeedChart`): this lap over the quicker pass, on a
  distance axis so one x position is one place on the track. It opens on the
  widest speed gap in the costliest phase; dragging reads both laps anywhere.

Copy lives in `app_en.arb` and is chosen in the presentation layer;
`sector_analysis.dart` deals in numbers and carries no English.

## What the hardware can and cannot say

Measured: position, speed, longitudinal and lateral G, altitude, plus whatever
OBD channels were logged.

**Braking is inferred from deceleration, not read from a brake sensor** — it
includes engine braking and downhill sections, and a 0.15 G floor keeps a lift
or a slight gradient from being reported as a brake application that never
happened. **Steering angle, brake pressure and gear are not available at all**;
they need a CAN bus rather than the OBD-II port. Nothing in the analysis may
claim them.

## Where the data comes from

The session's saved telemetry, which opening a session already downloads, so
the analysis runs as the screen opens.

Only **clean, closed laps** count. An unclosed in-lap covers part of the track,
and its short total would pass for the quickest lap of the day. Two are needed:
one lap is its own best everywhere, which says nothing.

The subject is the session's quickest clean lap. Coaching a slow lap against a
fast one mostly says "drive faster"; a driver's best against what they have
already proven possible names something they can take.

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
