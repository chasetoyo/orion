# OBD: what is left

Capture, storage, upload and export are done and pushed. A session polls the
paired adapter, readings ride along with the position samples, and they reach
the RaceRender CSV. Perseus needed no change — it has accepted `obd` as jsonb
the whole time.

What follows is everything that is *not* done, in the order worth doing it.

---

## 1. Loose ends in what was built

Small, self-contained, all in Orion.

- [ ] **Surface retired channels in the editor.**
      `ObdSnapshot.retired` is decoded in `spring_bluetooth_service.dart`, carried
      through `ObdCollector.retired` (`services/obd/obd_collector.dart:53`) — and
      then dropped. `ObdChannelsState` has no `retired` field and
      `obd_channels_screen.dart` never reads one. A channel the car refuses
      currently produces an empty CSV column with nothing anywhere explaining
      why. The string `obdChannelsRetired` is already written for this.

- [ ] **Show the duplicate-name refusal.**
      `ObdChannelsController.upsertCustom` returns `false` on a name clash, and
      both callers in `obd_channels_screen.dart` (`_addCustom`, `_editCustom`)
      discard the result. The sheet closes and nothing happens. String
      `obdChannelDuplicateName` is written and unused.

- [ ] **Delete or wire up the dead ARB strings.**
      `obdChannelsRetired`, `obdChannelDelete`, `obdChannelDuplicateName`,
      `obdChannelsEmptyTitle` are in `app_en.arb` with no reference in `lib/`.
      (The first two are wanted by the items above; the other two are probably
      just cuts.)

- [ ] **Reach the channel editor without an adapter paired.**
      The only route in is tapping a VEEPEAK card on the devices screen, so
      channels cannot be reviewed or pre-configured before pairing.

## 2. Feature gaps

- [ ] **OBD data appears nowhere in the app.**
      Not on the session summary, not on lap playback — only in the exported
      CSV. `grep -ril obd lib/features/sessions/` matches nothing but the CSV
      builder. Decide whether that is intended before building anything.

- [ ] **Enforce one device per type, in Perseus and in Orion** — see §4. This is
      the one with a real trap in it today, and it touches two repos.

- [ ] **`elm327_obd_vehicle_pids` (Subaru) still uses the closure form.**
      Its one `CustomPid` was never converted to `PidDefinition`, so it cannot
      reach the channel list. `byteCount: 1, scale: 0.1` expresses it.

## 3. Blocked on hardware

None of these can be done in a sandbox. Everything OBD ultimately rests on the
first one.

- [ ] **Verify `elm327Profile`'s GATT UUIDs** (`fff0`/`fff1`/`fff2`) against real
      Veepeak firmware. Spring's own comment in
      `packages/elm327_obd_bluetooth/lib/src/bluetooth_transport.dart` says they
      are "commonly-referenced, not verified". If they are wrong, nothing OBD
      works and the fix is a new `DeviceProfile` from a BLE scanner.
- [ ] **Two concurrent BLE links** (RaceBox + adapter). First time the app holds
      two at once; the discovery lock in `SpringBluetoothService._find` exists
      for exactly this and has never met real hardware.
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
and Orion shows `pairingAlreadyPaired`. Unpairing is a hard delete (there is no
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

### Decided: enforce one per type, on both sides

One device of each type per account. The server is the authority; the app stops
the user reaching a request it knows will be refused.

Do Perseus first — the app leaning on a rule the backend does not hold would be
worse than today, where at least nothing pretends.

**Perseus**

- [ ] Migration adding `CREATE UNIQUE INDEX idx_devices_user_type ON devices
      (user_id, device_type);`. Devices are hard-deleted, so no partial index is
      needed. **Check for existing duplicates first** — the index creation fails
      on a table that already violates it, and a failed migration on a live
      database is a worse morning than a query.
- [ ] Distinguish the two conflicts. `device_repository.go` currently maps every
      `23505` to `model.ErrConflict`, so "someone else owns this hardware" and
      "you already paired one of these" would come back identically. Inspect the
      `pgconn.PgError.ConstraintName` and return a distinct sentinel, so the 409
      body says which.
- [ ] Tests for both conflicts, and regenerate `docs/perseus-swagger.json` —
      then re-copy it into Orion, where the committed copy is a snapshot.

**Orion**

- [ ] `device_kind_sheet.dart` takes the paired types and **disables the row for
      a type already held** — greyed, `onTap: null`, with a short "Already
      paired" note. Disabled rather than hidden: a driver who wonders where
      RaceBox went is worse off than one who can see it and see why.
      Needs a new ARB string, and `RlListRow` has no disabled treatment yet
      (`tone: palette.inkFaint` plus a null tap is probably enough).
- [ ] When **every** supported type is paired, the `+` action in the app bar and
      the empty state's "Add device" should be disabled too, rather than opening
      a sheet with nothing selectable.
- [ ] Still handle the 409 on the way back. The client-side gate is a courtesy,
      not the rule: a second phone can pair the same type between this device's
      last list fetch and its POST.
- [ ] Once this holds, `_rememberDevices`'s `firstOrNull` stops being ambiguous
      — there is only ever one. Leave it, but drop the "most recently paired
      silently wins" caveat from its comment.
- [ ] Tests: the sheet disables a paired type; a 409 surfaces rather than being
      swallowed; and `devices_controller_test.dart` covers a list that somehow
      contains two of a type (old data, or a server without the index yet)
      without crashing.

## 5. Out of scope

- VBO export — dropped deliberately; CSV only.
