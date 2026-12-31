# Crash reports and analytics

Firebase Crashlytics and Google Analytics, both in the `perseus-b1d4c` project.

## When it reports

Only a build that isn't a debug build **and** has `"ENVIRONMENT": "prod"`. That
is what TestFlight ships. Dev builds, tests and the nightly run send nothing.

Both start switched off in `Info.plist` and `AndroidManifest.xml`, and
`bootstrap.dart` switches them on. It also switches them off, because Firebase
remembers the last answer between installs.

And only once the driver has allowed it. `UsageConsentGate` asks the first time
such a build opens, and Settings > Privacy changes the answer. It covers both,
belongs to the phone, and is kept through a sign-out. Until then, and after a no,
nothing is collected, and a crash from before a yes is deleted rather than sent.
A problem report is the driver's own message, so it always goes.

## What a crash report holds

* The error and its stack trace, from Dart or from native code.
* The last 64 kB of the app log, the same lines as Settings > About > Share App
  Log. `Orion/…` lines stay on the phone: they are the raw answers from the car,
  which can include its VIN.
* The account's Firebase id. Never an email or a name.

A session the server refuses for good is reported too, as a non-fatal, because
it is a drive stuck on someone's phone.

## What is counted

Every event is in `lib/services/analytics/analytics_event.dart`. Screens are
counted by `ScreenReporter` from each route's `RouteSettings` name; the sign-in
screens and the three tabs come from `homeScreenNameProvider`. The track wizard
names every step, so a funnel shows where drivers give up.

Analytics runs without the advertising ID: `fastlane beta` sets
`FIREBASE_ANALYTICS_WITHOUT_ADID`, and the Android manifest removes the
permission.

## Problem reports

Settings > Report a problem sends the driver's note with the whole app log,
`Orion/…` lines included, to Perseus. It works in every build, and the page says
what the log holds. Read them with `scripts/problem-reports.sh` in the Perseus
repo.

## Readable stack traces

* **Dart:** nothing to do while builds don't use `--obfuscate`.
* **iOS native:** the "Upload Crash Symbols" build phase, on release builds.
* **Android native:** the Crashlytics Gradle plugin uploads the mapping file
  during a release build, which therefore needs a network.

## Before the first store release

* Turn on Google Analytics for the Firebase project, then download both config
  files again and update the `GOOGLE_SERVICE_INFO_PLIST` secret
  (see [ci-cd.md](ci-cd.md)).
* Declare crash data, usage data and the user id in App Store Connect's privacy
  section and in Play's data safety form.
* Publish the privacy policy, which covers all of this ([website.md](website.md)).
  A change to what is collected, or for how long, changes the policy too.
