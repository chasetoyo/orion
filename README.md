# Orion

The Flutter client for **Orion**, a lap-timing and telemetry app for
track-day drivers. Android and iOS only.

Part of a three-repo system:

| Repo | Role |
|---|---|
| **orion** (this) | Flutter app |
| **perseus** | Go + Echo backend — tracks, sessions, telemetry, profiles |
| **spring** | ELM327 / OBD-II Dart library |

## Getting started

```sh
flutter pub get
flutter analyze
flutter test
flutter run --dart-define-from-file=config/dev.json
```

### Before it will actually sign anyone in

Two sets of placeholders are checked in unfilled, on purpose. The app boots and
runs without them — the sign-in screen loads and reports a clear configuration
error instead of crashing — so you can work on UI before touching Firebase.

**1. Firebase** — `lib/core/config/firebase_options.dart` has empty keys.

```sh
dart pub global activate flutterfire_cli
flutterfire configure --platforms=android,ios \
  --out=lib/core/config/firebase_options.dart
```

Enable the **Email/Password** provider in the Firebase console. The generated
file replaces the placeholder wholesale, so re-add the `isConfigured` getter
afterwards (or drop the guard in `bootstrap.dart`).

**2. Environment** — copy the template and fill it in:

```sh
cp config/dev.json.example config/dev.json
```

For a build that talks to the deployed Perseus, copy `config/prod.json.example`
to `config/prod.json` instead and pass it to the build:

```sh
flutter build ipa --release --dart-define-from-file=config/prod.json
```

Leave `FIREBASE_AUTH_EMULATOR_HOST` out of `prod.json`. It is honoured in
release builds too, and without it the app signs in against real Firebase.

`config/*.json` is gitignored; only the `.example` is tracked. `API_BASE_URL`
points at Perseus — note that Android emulators reach the host machine at
`10.0.2.2`, not `localhost`.

## What's here

The foundation, not the features:

- **Auth flow** — splash, sign in, sign up, email confirmation, password reset,
  persistent session, sign out. Firebase-backed but behind an interface.
- **Services** — `AuthService` and `HttpService` as vendor-neutral interfaces
  with Firebase and Dio implementations; bearer-token injection with one
  refresh-and-retry on 401 and automatic sign-out when a session can't be
  recovered; `Result<T>` / `AppFailure` error model.
- **Shell** — title bar with hamburger drawer, four-tab bottom bar, settings.
- **Profile** — fetch, create and edit against `/api/v1/profile(s)`; a 404 is
  treated as "not set up yet" rather than an error. Photo, name, gender,
  height, weight and birthday, with wheel pickers that follow the imperial or
  metric preference.
- **Tracks** — the circuit catalog synced into a local drift database and
  browsed offline: floating search, sort by distance or name, track-type
  filters, and layouts drawn from each configuration's own geometry.
- **Design system** — light and dark themes, custom `Rl*` widget library,
  bottom sheets in place of dialogs, all strings in `lib/l10n/app_en.arb`.

Sessions and Live are wired up with empty states. Everything else from the
task list — GPS logging, OBD2, the lap timer, analysis, live sharing — is
still to come.

One known gap: the API has no photo **upload** endpoint, only a
`profile_photo_url` setter, so a chosen photo is stored on-device and not
synced. `ProfilePhotoStore` is the seam for adding real hosting; see
[`docs/app-flow.md`](docs/app-flow.md).

## Conventions

**Read [`CLAUDE.md`](CLAUDE.md) before contributing.** It covers the
architecture, the vendor-swappability rule, the auth invariants, the no-dialogs
rule, theming, localization and Dart style — all of which are enforced by
`analysis_options.yaml` where they can be.

[`docs/app-flow.md`](docs/app-flow.md) is the guided tour: screen flow, the
email-confirmation loop, the 401 refresh-and-replay path, the annotated file
tree, and exactly what goes over the wire on launch and sign-in.

The backend contract lives in [`docs/perseus-swagger.json`](docs/perseus-swagger.json).

## CI/CD

GitHub Actions runs format/analyze/test on every push and PR, and builds an
Android APK on pushes to `main`. See [`docs/ci-cd.md`](docs/ci-cd.md) for what
that pipeline does today and what TestFlight/Play Store distribution still
needs.
