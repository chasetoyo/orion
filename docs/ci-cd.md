# CI/CD

What `.github/workflows/ci.yml` does today, and what's still manual.

---

## What runs now

> **Paused:** merging to `main` does not build or publish the app. The `push`
> trigger in `.github/workflows/testflight.yml` is commented out; uncomment it
> to resume. Until then, start a build by hand from the Actions tab.

Every push to `main` and every PR against it:

* `dart format --output=none --set-exit-if-changed .`
* `flutter analyze`
* `flutter test`

`l10n/generated/` and the drift `*.g.dart` output are committed, so CI never
needs to run `flutter gen-l10n` or `build_runner` on a clean checkout — see
CLAUDE.md.

On push to `main` (not on PRs, to save minutes) and on manual dispatch, two
more jobs run after tests pass:

* **`build_android`** — `flutter build apk --release`, uploaded as a workflow
  artifact. Installable by sideloading for ad-hoc testing today, because
  `android/app/build.gradle.kts` signs the release build type with the debug
  keystore (there's a `TODO` there). It is **not** what you'd upload to Play —
  see below.
* **`build_ios`** — `flutter build ios --release --no-codesign`, zipped and
  uploaded as an artifact. This only proves the iOS build still compiles; an
  unsigned `.app` can't be installed on a device or submitted anywhere. No
  Apple signing identity is configured, so an installable IPA isn't possible
  yet.

Neither job needs Firebase or `config/dev.json` — `AppConfig` and
`firebase_options.dart` both have safe placeholder defaults (see CLAUDE.md,
"Configuration placeholders"). An Android build does need
`android/app/google-services.json`, because the Gradle `google-services` plugin
is applied and the file is gitignored. `tool/e2e/write_google_services.sh`
writes one from the public values in `firebase_options.dart`.

`.github/workflows/nightly-e2e.yml` runs the app against a real Perseus every
night. See [end-to-end-tests.md](end-to-end-tests.md).

---

## Release config

TestFlight builds use `config/prod.json`. `fastlane beta` stops before building
if that file or `ios/Runner/GoogleService-Info.plist` is missing, or if the
config is not a production one. Both files are gitignored, so the TestFlight
workflow writes them from two Actions secrets. Set them once from the repo root,
and again whenever either file changes:

```sh
gh secret set PROD_CONFIG_JSON < config/prod.json
gh secret set GOOGLE_SERVICE_INFO_PLIST < ios/Runner/GoogleService-Info.plist
```

To build by hand instead, pass the file yourself:

```sh
flutter build ipa --release --dart-define-from-file=config/prod.json
```

---

## Dependabot auto-merge

`.github/workflows/dependabot-auto-merge.yml` turns on auto-merge for **minor
and patch updates of pub packages**. Majors, Gradle and GitHub Actions updates
need a human. PR checks never build the native apps, so they say nothing about
a Gradle update, and a plugin that breaks the iOS or Android build shows up in
the next local build, not in the PR.

`.github/dependabot.yml` looks for updates every weekday and puts all minor and
patch updates of one ecosystem in a single PR. Each major gets its own PR.

* The ruleset on `main` does the gating. The workflow refuses to run if the
  three required checks are missing from it.
* The PR must hold exactly one commit, from Dependabot and signed by GitHub.
  A pushed extra commit turns auto-merge off for that PR.
* New versions wait 7 days before Dependabot proposes them. Security updates
  do not wait.
* A merge made this way does not start workflows on `main`, so it does not
  trigger a TestFlight build. The update ships with the next ordinary merge.
* Dependabot runs cannot read Actions secrets, so the PR checks must not need
  any.

To stop one PR, run `gh pr merge --disable-auto <number>`. To stop them all,
disable the workflow in the Actions tab.

---

## What's not automated yet, and why

Both real store distribution paths need secrets this repo doesn't have yet.
Nothing below should be wired up with fake or placeholder credentials — add it
when the accounts exist.

### Android → Play Store / internal testing track

1. Generate a real upload keystore and give `release` its own
   `signingConfig` in `android/app/build.gradle.kts` (stop reusing `debug`).
2. Store the keystore (base64), its password, key alias and key password as
   GitHub Actions secrets.
3. Add a step that decodes the keystore before `flutter build appbundle
   --release`, and upload the `.aab` with a Play publishing action
   (e.g. `r0adkll/upload-google-play`) using a service-account JSON key with
   API access to the Play Console.

Play accepts APKs for closed testing without the full pipeline too — you can
keep handing out the artifact this workflow already produces to testers in
the meantime; just don't ship that debug-signed build to a track.

### iOS → TestFlight

This is the heavier of the two:

1. An active Apple Developer Program membership.
2. A distribution certificate + App Store provisioning profile for
   `com.chasetoyo.orion`. The usual way to manage these in CI is
   [fastlane match](https://docs.fastlane.tools/actions/match/), which stores
   them encrypted in a private git repo.
3. An App Store Connect API key (`.p8` + issuer ID + key ID) so CI can upload
   the build without an interactive Apple ID sign-in.
4. A fastlane lane (or `xcodebuild` + `altool`/`xcrun notarytool` directly)
   that builds a signed archive and calls the App Store Connect API to push
   it to TestFlight.
5. Those secrets — match's repo URL and password/passphrase, the API key
   trio, the team ID — go into GitHub Actions secrets, and `build_ios` swaps
   `--no-codesign` for a real signing step gated behind them.

Until that's set up, `build_ios` staying at "verify it compiles" is
intentional rather than a gap to silently work around.

---

## Alternative: a Flutter-specific CI provider

If setting up match + App Store Connect API keys by hand is more than you
want to take on, tools like Codemagic or Bitrise have first-class Flutter
support and can manage iOS signing for you (including generating certificates
without touching a Mac). They're worth a look before hand-rolling the fastlane
lane above — either path ends at the same place, but they trade some of the
setup work for a hosted product.
