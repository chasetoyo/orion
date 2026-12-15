# Handoff: Recording settings — GPS & Engine channels

## Overview
Two settings screens for **Orion**, a lap-timing and telemetry app for track-day drivers.
They control what a session records:

- **GPS** — pick the positioning source (the phone's own GNSS or a paired RaceBox Mini) and see
  live link status, horizontal accuracy, signal strength, satellite count and fix type.
- **Engine channels** — show OBD-II adapter status and let the driver switch individual engine
  channels on or off before a session.

Both screens are reached from the app's settings; each is a full phone screen with a back button.

## About the design files
The files in this bundle are **design references written in HTML** — prototypes that show intended
look and behaviour. They are not production code to copy. The task is to **recreate these screens in
the target codebase's existing environment** (the Orion client is Flutter; React/Vue/SwiftUI would
work the same way) using its established components, theme layer and patterns. Where the codebase
already has an equivalent widget (a switch row, a segmented control, an app bar), use it rather than
porting the HTML markup.

## Fidelity
**High fidelity.** Colours, type, spacing, radii and interaction states are final and should be
matched. All values resolve through the Orion design system's semantic tokens — never hard-code a
hex; use the token names listed under *Design tokens*.

---

## Screens / views

Both screens share a shell:

- Phone frame: 390 × 844 (iPhone 14/15 logical size).
- Background: `--gradient-canvas` (the canvas colour with a faint accent wash at the top).
- **App bar**: 60px tall, flex row, `padding-left: 7px`, `padding-right: 15px`.
  - Back icon button — Orion `back` glyph at 20px, borderless, 44 × 44 hit area.
  - Title — `rl-title-lg`, colour `--ink`, flex: 1. "GPS" / "Engine channels".
  - No hairline under the bar; the body scrolls under nothing (chrome dissolves).
- **Body**: scrolls vertically, `padding: 4px 15px 28px`, `display:flex; flex-direction:column; gap:20px`.
  15px is the Orion page gutter (deliberately not 16).

### Screen 1 — GPS

Purpose: choose where position data comes from and confirm at a glance that it is good enough to
start a session.

**1. Source tiles** — `display:grid; grid-template-columns:1fr 1fr; gap:10px`.

Each tile is a radio-style card, the whole tile is the tap target:
- `border-radius: 20px`, `padding: 14px`, `display:flex; flex-direction:column; gap:10px`.
- Icon at 22px: `device` for Phone, `satellite` for RaceBox.
- Name — `rl-label-lg`.
- Sample rate under the name — numeric face, `rl-label-sm`, colour `--ink-faint`,
  `margin-top: 2px`. Phone reads **1 Hz**, RaceBox reads **25 Hz**.

States:
| | border | background | icon + label colour |
|---|---|---|---|
| selected | `1.5px solid var(--accent)` | `var(--surface-raised)` (accent wash where the system defines one) | `var(--accent)` |
| unselected | `1px solid var(--hairline)` | `var(--surface)` | `var(--ink-muted)` |

Press: shrink to 0.97 and spring back (Orion press convention), 120ms.

**2. Live GPS card** — one card, `border-radius: 26px`, `1px solid var(--hairline)`,
background `--surface`, `padding: 20px`, `display:flex; flex-direction:column; gap:22px`.

Rows top to bottom:

a) **Status row** — flex, `gap: 8px`.
   - Status dot: 7 × 7, `border-radius: 4px`, filled with the link tone.
   - Status label: `rl-label-md`, coloured with the same link tone, `flex: 1`.
   - Device name, right aligned: `rl-label-sm`, numeric face, colour `--ink-faint`
     ("RaceBox Mini" / "iPhone 15 Pro").
   - While connecting or on a weak fix the dot breathes: `opacity 1 → 0.3 → 1`, 900ms,
     `ease-in-out`, infinite. It stops the moment the state settles.

b) **Accuracy + signal row** — flex, `align-items: flex-end`, `justify-content: space-between`, `gap:16px`.
   - Accuracy value: numeric (tabular) face, **52px**, weight 600, `letter-spacing:-0.04em`,
     `line-height:1`, `white-space:nowrap`. Format `±1.8 m` (one decimal, U+00B1). Colour `--ink`
     normally, `--link-pending` on a weak fix, `--ink-faint` when the value is `—`.
     Sizing must come from the widest string the value can become, not the current value —
     tabular figures are mandatory so the number does not shift width as it ticks.
   - Label under it: `rl-label-sm`, uppercase, `letter-spacing: 0.12em`, colour `--ink-faint`,
     `margin-top: 8px`. Text: "ACCURACY".
   - Signal bars, right: five bars, `width: 8px`, `border-radius: 2px`, `gap: 5px`, bottom aligned
     in a 50px box. Heights **16 / 24 / 33 / 42 / 50 px**. Lit bars take the link tone; unlit bars
     are `--hairline`.

c) **Stat tiles** — `grid-template-columns:1fr 1fr; gap:10px`. Each: `border-radius: 16px`,
   background `--surface-raised`, `padding: 12px 14px`, flex row, `gap: 10px`.
   - Left: icon at 18px, colour `--ink-faint` — `satellite` for satellites, `target` for fix.
   - Right: value in numeric face, 18px, weight 600, colour `--ink`; label under it `rl-label-sm`,
     colour `--ink-faint`. Labels: "Satellites", "Fix".
   - Satellite count only exists on RaceBox; on Phone the value is an em-dash `—`.

d) **Reconnect button** — only when the RaceBox link is down. Secondary variant, compact size,
   full width, label "Reconnect".

### Screen 2 — Engine channels

Purpose: confirm the OBD-II adapter is live and choose which channels the session records.

**1. Adapter card** — `border-radius: 26px`, `1px solid var(--hairline)`, background `--surface`,
`padding: 20px`, column, `gap: 20px`.
   - Header row, `gap: 12px`:
     - Icon well: 42 × 42, `border-radius: 14px`, background `--surface-raised`, centred
       `car` glyph at 20px, colour `--ink`.
     - Adapter name — `rl-label-lg`, colour `--ink` ("Vgate iCar Pro").
     - Under it, `margin-top: 3px`, a 6 × 6 status dot + `rl-label-sm` status text, both in the
       link tone: "Connected" (`--link-up`) or "Not connected" (`--link-down`).
   - Stat tiles: `grid-template-columns:1fr 1fr; gap:10px`, `border-radius:16px`,
     background `--surface-raised`, `padding: 12px 14px`. Value in numeric face 18px/600,
     label `rl-label-sm` `--ink-faint`.
     - "Battery" — adapter-reported voltage, e.g. `12.4 V`; `—` when not connected.
     - "Channels on" — count of enabled channels over the total, e.g. `3/5`.

**2. Channel list** — one card, `border-radius: 26px`, `1px solid var(--hairline)`,
background `--surface`, `padding: 4px 16px`. Five switch rows separated by 1px `--hairline`
rules. Each row: label + muted subtitle + switch, 52px minimum height.

| Label | Subtitle | Default |
|---|---|---|
| Engine speed | RPM · 10 Hz | on |
| Throttle | % · 10 Hz | on |
| Wheel speed | mph · 10 Hz | on |
| Coolant | °F · 1 Hz | off |
| Intake air | °F · 1 Hz | off |

When no adapter is connected the whole list drops to `opacity: 0.45` and its switches are
inert. No explanatory copy is shown — the adapter card above already states the situation.

---

## Interactions & behaviour

- **Source selection** (GPS): tapping a tile switches the source immediately; the live card
  re-resolves. No confirmation, no sheet.
- **Reconnect**: sets the link to *Connecting* (pulsing amber dot, values become `—`), then
  *Connected* when the device answers. In the prototype this is a 1.4s timer; in production it is
  the real BLE reconnect result, with a failure returning to *Not connected*.
- **Accuracy ticks live** — the prototype refreshes the value every 1.6s; production should update
  on each position fix.
- **Channel switches** update the "Channels on" count immediately; the setting applies to the next
  session.
- **Press feedback**: no ripples. Everything tappable shrinks and springs back — 0.97 for cards and
  tiles, 0.90 for icon buttons — over 120ms with a slight overshoot on release. Each press fires a
  light selection haptic.
- **Reduced motion** removes the breathing dot rather than shortening it.
- There is no hover state on the phone screens.

### GPS state model

Source is `phone` or `racebox`. The card resolves like this:

| Condition | Status | Tone | Accuracy | Satellites | Fix | Bars |
|---|---|---|---|---|---|---|
| Phone source | Connected | `--link-up` | ±4.5–5.9 m | — | 3D | 3/5 |
| RaceBox, connecting | Connecting | `--link-pending` (pulsing) | — | — | — | 0/5 |
| RaceBox, no link | Not connected | `--link-down` | — | — | — | 0/5 |
| RaceBox, < 8 sats | Weak fix | `--link-pending` (pulsing) | ±7.2 m | count | 2D | 1–2/5 |
| RaceBox, ≥ 8 sats | Connected | `--link-up` | ±1.1–3.4 m | count | 3D | 3–5/5 |

Bars from satellite count: ≥20 → 5, ≥14 → 4, ≥10 → 3, ≥6 → 2, else 1; 0 when there is no link.
Accuracy band from satellite count: ≥20 → ~1.1 m, ≥12 → ~1.8 m, ≥8 → ~3.4 m, else ~7.2 m.
(The prototype derives accuracy from the count for demonstration; production reads the device's
reported horizontal accuracy directly and uses the count only for the bars.)

## State

| State | Type | Notes |
|---|---|---|
| `gpsSource` | `'phone' \| 'racebox'` | persisted; applies to the next session |
| `raceboxLink` | `'ready' \| 'connecting' \| 'down'` | from the BLE layer |
| `satellites` | `number` | RaceBox only |
| `accuracy` | `number` (metres) | live from the active source |
| `obdConnected` | `boolean` | from the OBD-II layer |
| `batteryVolts` | `number` | adapter reported |
| `channels` | `{ rpm, throttle, speed, coolant, intake: boolean }` | persisted |

## Design tokens

All from the Orion design system — resolve through the semantic slot, never the raw hex.

**Colour slots**: `--canvas`, `--surface`, `--surface-raised`, `--hairline`, `--ink`,
`--ink-muted`, `--ink-faint`, `--accent`, `--gradient-canvas`.
**Link states**: `--link-up` #3B9E82 · `--link-pending` #C08A2E · `--link-down` #8A96A2
(identical in both themes; "down" is a muted slate, not a red — a device that is not connected is
idle, not faulty).
**Accent**: #0E74AF light, #6FC3F2 dark.

**Themes**: both are first class. The dark theme is applied by `data-theme="dark"` on an ancestor;
every colour in these screens resolves from the slots above, so no per-theme overrides are needed.

**Type**: Sora (display) · Instrument Sans (UI) · JetBrains Mono (telemetry / numerals).
Classes used: `rl-title-lg` (app bar title), `rl-label-lg` (tile and row names),
`rl-label-md` (status), `rl-label-sm` (captions, uppercase eyebrows), `rl-numeric`
(every figure). Hero accuracy is 52px/600/−0.04em; stat values 18px/600; uppercase eyebrows carry
`letter-spacing: 0.12em`.

**Spacing**: 4pt scale — 2 / 4 / 8 / 10 / 12 / 14 / 16 / 20 / 22 / 28; page gutter **15px**.

**Radii**: 26 cards · 20 source tiles · 16 stat tiles · 14 icon well · 44 phone frame.

**Elevation**: none on these screens. Cards separate by hairline and tone.
No blur — glass is reserved for bars floating over full-bleed content.

**Motion**: 120ms press, 200ms selection change, 900ms breathing dot, 1400ms simulated reconnect.
Curves: `cubic-bezier(0.2,0,0,1)` entering, easeOutCubic for on-screen state changes,
easeOutBack only on press release.

## Assets

No images. Every glyph is from Orion's own 54-icon set (`RlIcon`) — `back`, `device`,
`satellite`, `target`, `car`. **Do not substitute Material, Lucide or Heroicons**; the app read as
a stock Flutter app precisely because its chrome was borrowed. No emoji anywhere.

## Screenshots

`screenshots/` — `all-screens.png` (all four side by side), `gps-light.png`, `gps-dark.png`,
`engine-light.png`, `engine-dark.png` (each phone at 2×).

## Files

| File | What it is |
|---|---|
| `Recording Screen.dc.html` | The screen itself. Takes `page` (`gps` \| `engine`) and `obdState` (`ready` \| `down`); contains all layout, state logic and the GPS state model. |
| `Recording Settings.dc.html` | Gallery page — mounts the screen four times: GPS and Engine channels, each in light and dark. |
| `Timer Screen.dc.html` | Context: the timer screen these settings are reached from, for device-status conventions. |
| `screenshots/` | Reference captures of all four screens. |
| `support.js` | Runtime for the HTML prototypes. Not part of the design. |

The Orion design system source (tokens, components, icon set) lives in the project's
`_ds/orion-design-system-…/` folder; the app's own widget library is the `Rl*` set in the
Flutter client.
