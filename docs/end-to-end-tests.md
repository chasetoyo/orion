# End-to-end tests

`integration_test/nightly_test.dart` drives the whole app against a real
Perseus: the real server, a real Postgres and Redis, and the Firebase Auth
emulator for sign-in. `.github/workflows/nightly-e2e.yml` runs it every night
at 1:17 AM Pacific (2:17 AM in summer) on an Android emulator. GitHub can start
a scheduled run late: the first one began eight hours after its time.

Each night starts from the latest `main` of Orion and of Perseus and an empty
database, and everything is thrown away afterwards. **It never touches the live
server.** `tool/e2e/start_perseus.sh` refuses a database or a Redis that isn't
on the same machine. It isn't a pull request check, so it never holds up a
merge.

## What it covers

| Flow | What has to be true |
|---|---|
| Accounts | Sign up, confirm the email, sign out and sign back in. |
| Phone GPS | A four-lap drive reaches Perseus with the right lap times, and the app opens its summary. It gets no overall score: Perseus withholds that from a drive recorded once a second. On Android the emulator itself is moved, so the positions come through Android's own location service. |
| Lost connection | The connection drops halfway through an upload, stays down for a retry, then drops again after Perseus has stored the drive. Once it is back there is one session, with every sample and lap the phone had. |
| RaceBox and OBD-II | Both are paired through the app. The RaceBox loses power for six seconds in lap 2 and reconnects. All five laps are right to a tenth, there is one gap, engine speed and throttle were saved, and the drive gets a driver score. |
| Following and sharing | Two drivers, one in the app and one straight on Perseus. A private profile is only found by its whole username, and shows nothing until its driver accepts. A session opens read-only, closes within 30 seconds of being made private, and again when its driver deletes their account. |

The drives are made up: a six-turn circuit in the Nevada desert, driven in real
time by `integration_test/support/test_circuit.dart`. Their true lap times are
known, which is what the results are checked against.

## What it can't catch

* **Real Bluetooth.** An emulator has no radio. The RaceBox packets and adapter
  replies are the real formats, decoded by the real Spring code, but nothing
  tests pairing, range or a phone's Bluetooth stack.
* **iPhone behaviour.** Only Android runs nightly.
* **The phone locked or in a pocket.** The app stays on screen throughout.
* **Google's and Mapbox's services**, and the live server's own settings. The
  emulator has no Google Play services, which most Android phones use for
  location: on a new emulator it restarts itself in the middle of a drive.

## When it fails

GitHub emails whoever last changed the schedule. The run's page has an artifact
with the screenshots, the server's log, the sign-in emulator's log and the
phone's log, kept for seven days. Perseus is always the latest `main`, so check
its recent merges as well as Orion's.

GitHub switches off scheduled runs in a public repository after 60 days with no
commits. The Actions tab has a button to switch them back on.

## Running it by hand

Needs a Perseus checkout, Go, Node, `jq`, `dbmate` and `firebase-tools`, with an
empty local Postgres and a Redis:

```sh
createdb orion_e2e
DATABASE_URL="postgres://localhost:5432/orion_e2e?sslmode=disable" \
  DBMATE="$(which dbmate)" tool/e2e/start_perseus.sh ../perseus
```

It uses ports 8080 and 9099, so stop your own Perseus and auth emulator first.
Then copy `config/test.json.example` to `config/test.json`. On an iOS simulator
both addresses are `127.0.0.1`, and on an Android emulator both are `10.0.2.2`.

```sh
flutter drive --driver=test_driver/integration_test.dart \
  --target=integration_test/nightly_test.dart -d <device> \
  --dart-define-from-file=config/test.json
```

On an iOS simulator the phone's positions are handed to the app directly,
because a test can't move the simulator. An Android emulator has to be on port
5554, with an empty `~/.emulator_console_auth_token` when it starts, and the app
needs its permissions granted first. `tool/e2e/start_emulator.sh` and
`tool/e2e/run_android.sh` do both on Linux.

The sharing flow also runs with no phone, in about two minutes. Sign-in's
plugin, location and the map are stood in for. Everything else is the app's own.

```sh
flutter test test/live/sharing_test.dart \
  --dart-define-from-file=config/test.json
```

`flutter test` on its own skips it.

To stop the servers afterwards:

```sh
kill $(cat /tmp/orion-e2e/perseus.pid /tmp/orion-e2e/firebase.pid)
dropdb orion_e2e
```
