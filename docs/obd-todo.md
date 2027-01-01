# OBD: what is left

Capture, storage, upload and export are done and pushed. A session polls the
paired adapter, readings ride along with the position samples, and they reach
the RaceRender CSV. Perseus needed no change — it has accepted `obd` as jsonb
the whole time.

What follows is everything that is *not* done, in the order worth doing it.

**Status.** Sections 1, 2 and 4 are complete. What is left is four checks that
need real hardware (§3).

---

## 1. Loose ends in what was built

Small, self-contained, all in Orion.

- [x] **Surface retired channels in the editor.**
      `ObdSnapshot.retired` is decoded in `spring_bluetooth_service.dart`, carried
      through `ObdCollector.retired` (`services/obd/obd_collector.dart:53`) — and
      then dropped. `ObdChannelsState` has no `retired` field and
      `obd_channels_screen.dart` never reads one. A channel the car refuses
      currently produces an empty CSV column with nothing anywhere explaining
      why. The string `obdChannelsRetired` is already written for this.
      *Done:* the recorder writes the refused names at the end of a session
      (`obd.retiredChannels`), the editor marks those rows, and a channel test
      revises the verdict either way. The full sentence overflowed the row, so
      it became a two-word marker plus `obdChannelsRetiredHint` above the list.

- [x] **Show the duplicate-name refusal.**
      `ObdChannelsController.upsertCustom` returns `false` on a name clash, and
      both callers in `obd_channels_screen.dart` (`_addCustom`, `_editCustom`)
      discard the result. The sheet closes and nothing happens. String
      `obdChannelDuplicateName` is written and unused.
      *Done:* the clash now sets `DuplicateChannelNameFailure` on state, which
      the screen already renders — the return value alone was invisible.

- [x] **Delete or wire up the dead ARB strings.**
      `obdChannelsRetired`, `obdChannelDelete`, `obdChannelDuplicateName`,
      `obdChannelsEmptyTitle` are in `app_en.arb` with no reference in `lib/`.
      *Done:* the first two are now used; `obdChannelDelete` and
      `obdChannelsEmptyTitle` were cuts and are deleted, along with
      `devicesAllPaired`, which the disabled `+` made unnecessary.

- [x] **Reach the channel editor without an adapter paired.**
      The only route in is tapping a VEEPEAK card on the devices screen, so
      channels cannot be reviewed or pre-configured before pairing.
      *Done:* a Recording section in Settings pushes the same screen.

## 2. Feature gaps

- [x] **OBD data appears nowhere in the app.**
      *Done, in lap playback.* A view toggle swaps between the map and a
      multi-series graph over one playhead, a picker chooses which channels
      plot and which one paints the map line, and the selected channels' values
      read out live at the scrubber position. Built-in channels (speed, the two
      G axes, altitude) sit alongside whatever engine channels the lap
      captured, so a lap driven without an adapter still has something to plot.

      The blocker was storage, not UI: `ApiTelemetrySample.obd` parsed and the
      synced cache dropped it, so schema v5 gives `SampleRows` an `obd` column.
      Sparse readings are carried forward for the graph — **forward only, never
      interpolated between two readings**, since an engine channel is a step
      function and a smooth ramp would draw a curve the car never reported.

- [x] **Enforce one device per type, in Perseus and in Orion** — see §4. This is
      the one with a real trap in it today, and it touches two repos.

- [x] **`elm327_obd_vehicle_pids` (Subaru) still uses the closure form.**
      *Done:* declared as `subaruPidDefinitions`, with the `CustomPid` form
      generated from it so there is one definition rather than two that drift.

## 3. Blocked on hardware

None of these can be done in a sandbox — they are the whole of what is left
besides the decision above. Everything OBD ultimately rests on the first one.

- [ ] **Verify `elm327Profile`'s GATT UUIDs** (`fff0`/`fff1`/`fff2`) against real
      Veepeak firmware. Spring's own comment in
      `packages/elm327_obd_bluetooth/lib/src/bluetooth_transport.dart` says they
      are "commonly-referenced, not verified". If they are wrong, nothing OBD
      works and the fix is a new `DeviceProfile` from a BLE scanner.
- [ ] **Two concurrent BLE links** (RaceBox + adapter). First time the app holds
      two at once; the discovery lock in `SpringBluetoothService._find` exists
      for exactly this and has never met real hardware. The standby sweep makes
      this likelier, not rarer, so `_releaseStandby`
      handing the link over cleanly when a session starts is part of what needs
      watching here.
- [ ] **Measure the real poll rate** and tune `minInterval` per channel and
      `PidPoller.maxConsecutiveFailures` against an actual adapter.
- [ ] **Open a real export in RaceRender** and confirm the ` *OBD` columns
      interpolate as their own traces from the sparse cells.

## 4. Device pairing: what is and is not enforced

Verified against the code, not from memory.

### One device to one account — yes, with a caveat

`internal/db/migrations/20260729000001_devices.sql`:

```sql
CREATE UNIQUE INDEX idx_devices_mac_address ON devices (mac_address);
```

No `user_id` in the index, so it is **global**. A second account POSTing the
same hardware id trips `23505`, which
`internal/repository/device_repository.go` maps to `model.ErrConflict` → 409,
and Orion no longer expects that 409: the cloud stopped returning it. The one
left is a second device of a type (`DeviceTypeConflictFailure`). Unpairing is a hard delete (there is no
`deleted` column on `devices`), so a device genuinely frees up for someone else
once removed.

**The caveat: the guarantee is only as strong as the identifier.** The identity
ladder in `SpringBluetoothService._resolveIdentity` resolves differently per
device family:

| Device | Rung | Same id on every phone? | Truly one account? |
|---|---|---|---|
| RaceBox | 1 — serial from the advertised name | Yes | **Yes, always** |
| ELM327 / VEEPEAK, paired from Android | 2 — `remoteId`, the real MAC | Yes | Yes |
| ELM327 / VEEPEAK, paired from iOS | 3 — Core Bluetooth UUID | **No** — per app install | **No** |

So the same physical dongle paired from two different iPhones produces two
different identifiers and **both accounts can hold it**. That is the accepted
limitation recorded when the ladder was designed: cheap ELM327 hardware
publishes nothing about itself, and iOS does not expose a MAC. RaceBox is
unaffected because rung 1 always wins.

### One device per device type — no, nothing enforces this

- Perseus has no unique index on `(user_id, device_type)`.
- `device_service.go` validates the type code and nothing else.
- Orion's `pairing_controller.dart` has no per-type guard.
- `device_kind_sheet.dart` always offers both types.

A user can pair two VEEPEAKs, or two RaceBoxes, and both cards will show.

**Where it actually bites** is which one gets *used*.
`DevicesController._rememberDevices` (`devices_controller.dart:107`) takes
`firstOrNull` per type and writes that one hardware id to local storage. The
list arrives `ORDER BY created_at DESC`, so "first" means **most recently
paired** — pairing a second adapter silently switches which one every future
session records from, with nothing in the UI saying so.

### Decided: enforce one per type, on both sides — done

One device of each type per account. The server is the authority; the app stops
the user reaching a request it knows will be refused.

Do Perseus first — the app leaning on a rule the backend does not hold would be
worse than today, where at least nothing pretends.

**Perseus**

- [x] Migration adding `CREATE UNIQUE INDEX idx_devices_user_type ON devices
      (user_id, device_type);`. Devices are hard-deleted, so no partial index is
      needed. **Check for existing duplicates first** — the index creation fails
      on a table that already violates it, and a failed migration on a live
      database is a worse morning than a query.
- [x] Distinguish the two conflicts. `device_repository.go` currently maps every
      `23505` to `model.ErrConflict`, so "someone else owns this hardware" and
      "you already paired one of these" would come back identically. Inspect the
      `pgconn.PgError.ConstraintName` and return a distinct sentinel, so the 409
      body says which.
- [x] Tests for both conflicts, and regenerate `docs/perseus-swagger.json` —
      then re-copy it into Orion, where the committed copy is a snapshot.

**Orion**

- [x] `device_kind_sheet.dart` takes the paired types and **disables the row for
      a type already held** — greyed, `onTap: null`, with a short "Already
      paired" note. Disabled rather than hidden: a driver who wonders where
      RaceBox went is worse off than one who can see it and see why.
      Needs a new ARB string, and `RlListRow` has no disabled treatment yet
      (`tone: palette.inkFaint` plus a null tap is probably enough).
- [x] When **every** supported type is paired, the `+` action in the app bar and
      the empty state's "Add device" should be disabled too, rather than opening
      a sheet with nothing selectable.
- [x] Still handle the 409 on the way back. The client-side gate is a courtesy,
      not the rule: a second phone can pair the same type between this device's
      last list fetch and its POST.
- [x] Once this holds, `_rememberDevices`'s `firstOrNull` stops being ambiguous
      — there is only ever one. Leave it, but drop the "most recently paired
      silently wins" caveat from its comment.
- [x] Tests: the sheet disables a paired type; a 409 surfaces rather than being
      swallowed; and `devices_controller_test.dart` covers a list that somehow
      contains two of a type (old data, or a server without the index yet)
      without crashing.

## 5. Out of scope

- VBO export — dropped deliberately; CSV only.

---

## What the enforcement work actually changed

Perseus (`2cc8610`):

* `20260801000001_one_device_per_type.sql` — `idx_devices_user_type`, with the
  duplicate-detection query in a comment rather than a `DELETE`. Verified by
  building the previous schema and migrating it.
* `model.ErrDeviceTypeConflict`, and `pgErrConstraint` so a 23505 can say which
  rule it broke. `deviceConflict` falls back to the MAC meaning, so an older
  database behaves exactly as it used to.
* Repository tests run against a real Postgres. The `test/` package needs
  Firebase credentials this sandbox does not have — it compiles and vets, but
  its two new cases have not been executed here.

Orion (`this commit`):

* `showDeviceKindSheet` takes the paired types and disables those rows; the `+`
  action and the empty state's action disable when nothing is left to pair.


---

## Playback channels, as built

* **Storage.** Schema v5 adds `SampleRows.obd`. A cache table, so the existing
  drop-and-recreate covers it — but every already-synced session re-fetches its
  samples once on upgrade.
* **`features/sessions/application/playback_channel.dart`** — one
  `PlaybackChannel` type over both sources, `channelsForLap` taking the union of
  what the lap itself captured, and `fillObdForward`.
* **`widgets/rl_channel_chart.dart`** — each series normalised to its own range,
  because engine RPM and a lateral-G trace on one scale would flatten the G
  trace onto the floor. Doubles as a scrub target.
* **Colours.** `AppPalette.channelSeries` and `channelRampCool`/`Hot`, kept
  clear of green/red/purple: those already mean faster/slower/session-best on
  this exact screen, and a throttle trace in that green would read as a lap
  time.
* **Selection** persists under `playback.channels` and `playback.mapChannel`,
  separate from `obd.channels` — that one is the *recording* list, and turning
  a trace off should not stop it being captured.
* **Presets, capped at three traces.** `PlaybackPreset` names four combinations
  — handling, power, engine effort, temperatures — and a preset whose channels
  the lap never recorded is shown unavailable rather than plotting two of its
  three. Handling is all built-ins, so it works on any lap ever driven. The cap
  refuses a fourth channel instead of silently dropping one: a driver who does
  not notice which trace vanished is reading a graph that no longer says what
  they think it does.
* **The fastest lap reads green** in the summary's lap list, not the purple the
  mini-sector strip uses. Purple there means "nothing has been quicker through
  this corner"; the lap row *is* the time to beat. `CLAUDE.md` carries the
  distinction so the rule and the code agree.

Two layout bugs surfaced while testing this and were fixed rather than worked
around: `RlSheet` could not scroll, so any sheet with more rows than fit painted
the debug stripes; and a long value in `RlListRow`'s trailing slot overflowed
the row.

---

## Reconnecting paired devices

Before this, a link was only ever opened by pairing or by starting a session,
so every card read "Not connected" until a driver committed to a recording. The
status was accurate and useless: the one moment you want to know whether the
RaceBox on the dash is awake is *before* the green flag, not after.

* **`BluetoothService.connect(hardwareId, type)`** — the standby link. Scans,
  connects, holds it open, publishes the link state. It matches a device
  through the same `_matches` used by `raceBoxFixes` and `obdReadings`, which
  is now written once: two copies of that rule is how standby comes to hold a
  link a session then reports it cannot find.
* **Standby always yields.** Both recording streams call `_releaseStandby`
  before opening their own client. Two centrals on one peripheral is how a BLE
  stack ends up refusing both, and the session is the one that matters.
* **The sweep runs on launch, for the adapter only, and reports nothing.** A GPS
  device runs on a battery, so it is linked by a session or a tap on Connect and
  let go two minutes after a session ends or the app is left
  (`DeviceConnectionController.restDelay`).
  `DeviceConnectionController` is watched by `HomeShell`, the same lifetime as
  the upload scheduler and for the same reason. It reads which devices are
  paired from `KeyValueStore`, not from the devices endpoint — a driver opening
  the app in the paddock has no signal, and the endpoint would simply fail. A
  failure is recorded but the list never renders it: opening the app across
  town from the car is not an error.
* **Discovery is sequential.** The platform scan is a process-wide singleton,
  so two in flight cancel each other. `_find`'s lock already serialises them;
  the controller looping rather than racing keeps the state legible as well.
* **Both recording streams now set `connecting` before the scan**, not after
  it. A card reading "not connected" for the full twelve-second scan window
  while the app is actively looking was simply wrong.

### The forgotten-device case

New failure reason, `BluetoothFailureReason.deviceNotFound`: a scan completed
and nothing answered to that identifier. It is deliberately distinct from
`connectionFailed`, because it is the only one that can mean the *pairing* is
stale rather than the device being switched off.

This is the repair for the iOS limitation already recorded above. Neither a
RaceBox nor a VEEPEAK encrypts its characteristics — there is no LTK to lose
and no OS pairing dialog to get past — so forgetting a device in system
settings does not, on its own, stop Orion talking to it. What it can do is
retire the **Core Bluetooth UUID**, which is rung 3 of the identity ladder and
a fact about that pairing rather than about the device. The hardware is then
sitting there advertising and unrecognisable, and no amount of retrying fixes
it: the only repair is a new identifier, which means a new pairing.

So `DeviceDetailScreen` offers "Pair again" — and only on `deviceNotFound`.
Suggesting it for a device that is merely out of range would teach drivers to
unpair hardware that was never broken. It removes the Perseus row first,
because one device per type per account means the registration would otherwise
be refused as a duplicate, then `pushReplacement`s the pairing screen: the
device this screen describes no longer exists, so there is nothing to come
back to.

### What the driver sees

* **`DeviceLinkPill`**, shared by the card and the detail screen, breathes
  while connecting. Twelve seconds of a static "Connecting" chip is
  indistinguishable from one that has hung. The ticker runs only in that state
  — an idle pulse would schedule frames forever — and it honours Reduce Motion.
  It also means `pumpAndSettle` never returns while a device is connecting;
  tests covering that state `pump` a fixed duration instead.
* **Every card is tappable now**, not just an adapter. A RaceBox that would not
  connect previously offered nothing at all to do about it.
* **`DeviceDetailScreen`** carries the status, a Connect button while
  disconnected, the last failure inline as an `RlNotice`, the channel list for
  an adapter, and Remove. The failure is hidden while a fresh attempt is in
  flight, so nobody reads about the try before the one they are watching.
