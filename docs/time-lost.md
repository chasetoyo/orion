# Time lost and Turns

What a session's telemetry says about where time went, and what it is not
allowed to claim.

## The time delta is the truth

Everything is measured against something the driver has already driven. There
is no "good" cornering speed in the abstract. Only clean laps set a best, but
every raced lap is shown.

## Where a lap is

A lap is matched to the layout's driving line by position (`DrivingLine`,
`LapTrace`), so two laps are compared over the same piece of road. A share of
the lap's own distance drifts when one of them runs wide. Where the position
was lost, there is no figure.

## Time lost

`SessionTimeLost`. The best time in each sector together make the optimal lap,
and a lap's loss is its time less that. Sectors are the ones Perseus timed.
Gaps are taken between the times as printed, so the figures on screen add up.

When the GPS was lost at a sector line, Perseus times neither side of it.
`sectorSpans` gives those sectors one time together, from the end of the sector
before to the start of the one after. It is shown and compared with their best
times added up, but it never holds a best or counts towards the optimal lap.

## Turns

`SessionTurns`. A turn runs from halfway to the apex before it to halfway to
the one after, so the turns share out the whole lap. It costs what the middle
one of the clean laps took, less the quickest. Three clean laps are needed.

"See your line" opens those two laps on the Line tab at that turn.

## Phone GPS

At more than half a second between fixes, one turn is about a tenth out, which
is most of what a turn costs. Turns then shows sectors instead, to a tenth.

## What the hardware cannot say

**Braking is inferred from deceleration, not read from a brake sensor.**
Steering angle, brake pressure and gear are not available at all: they need a
CAN bus rather than the OBD-II port. Nothing may claim them.
