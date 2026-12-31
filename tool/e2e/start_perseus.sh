#!/usr/bin/env bash
# Starts a throwaway Perseus for the end-to-end tests: the real server, on an
# empty database, with the Firebase Auth emulator standing in for sign-in.
#
#   tool/e2e/start_perseus.sh <path to a perseus checkout> [work directory]
#
# Needs an EMPTY Postgres at $DATABASE_URL and a Redis at $REDIS_URL, plus go,
# node, openssl, jq, curl and (unless $DBMATE names one) a Linux host. The
# server and the emulator keep running after this returns; their logs and
# process ids are in the work directory.
set -euo pipefail

perseus=$(cd "${1:?path to a perseus checkout}" && pwd)
work=${2:-/tmp/orion-e2e}
mkdir -p "$work"
work=$(cd "$work" && pwd)

: "${DATABASE_URL:?an empty Postgres database}"
: "${REDIS_URL:=redis://localhost:6379}"

# The project the app is built for. The emulator only accepts tokens and
# accounts for the project it was started with. Nothing reaches the real one.
project=$(sed -n "s/.*projectId: '\(.*\)'.*/\1/p" \
  "$(dirname "$0")/../../lib/core/config/firebase_options.dart" | head -1)

# These tests write accounts and drives, so refuse anything but this machine.
for url in "$DATABASE_URL" "$REDIS_URL"; do
  if ! [[ $url =~ ^[a-z]+://([^@/]*@)?(localhost|127\.0\.0\.1)(:|/|$) ]]; then
    echo "Refusing to start: the database and Redis must be on this machine." >&2
    exit 1
  fi
done

wait_for() {
  local what=$1 url=$2
  for _ in $(seq 90); do
    curl -fsS -o /dev/null "$url" 2>/dev/null && return
    sleep 1
  done
  echo "$what did not start. Its log:" >&2
  tail -50 "$work/$what.log" >&2
  exit 1
}

# The Admin SDK signs with a private key even when it talks to the emulator, so
# it gets one that opens nothing.
jq -n --arg project "$project" \
  --arg key "$(openssl genrsa 2048 2>/dev/null)" '{
    type: "service_account",
    project_id: $project,
    private_key_id: "e2e",
    private_key: $key,
    client_email: "e2e@\($project).iam.gserviceaccount.com",
    client_id: "0",
    auth_uri: "https://accounts.google.com/o/oauth2/auth",
    token_uri: "https://oauth2.googleapis.com/token"
  }' > "$work/service-account.json"

(
  cd "$perseus/firebase"
  nohup "${FIREBASE:-firebase}" emulators:start --only auth \
    --project "$project" > "$work/firebase.log" 2>&1 &
  echo $! > "$work/firebase.pid"
)

dbmate=${DBMATE:-$work/dbmate}
if [[ ! -x $dbmate ]]; then
  curl -fsSL -o "$dbmate" \
    https://github.com/amacneil/dbmate/releases/latest/download/dbmate-linux-amd64
  chmod +x "$dbmate"
fi
DATABASE_URL=$DATABASE_URL "$dbmate" --no-dump-schema \
  --migrations-dir "$perseus/internal/db/migrations" up > "$work/migrate.log"

(cd "$perseus" && go build -o "$work/perseus" ./cmd/api)

wait_for firebase http://127.0.0.1:9099/

(
  # Perseus reads a .env from its working directory. There isn't one here.
  cd "$work"
  DATABASE_URL=$DATABASE_URL \
  REDIS_URL=$REDIS_URL \
  PORT=8080 \
  RATE_LIMIT=10000-M \
  FIREBASE_SERVICE_ACCOUNT="$work/service-account.json" \
  FIREBASE_API_KEY=fake-api-key \
  FIREBASE_AUTH_EMULATOR_HOST=127.0.0.1:9099 \
  GOOGLE_IDENTITY_TOOLKIT_API=http://127.0.0.1:9099/identitytoolkit.googleapis.com \
  JOBS_LOCAL_TOKEN=orion-e2e \
  JOBS_DISPATCHER=http \
  JOBS_URL=http://127.0.0.1:8080/internal/jobs/run \
    nohup "$work/perseus" > "$work/perseus.log" 2>&1 &
  echo $! > "$work/perseus.pid"
)
wait_for perseus http://127.0.0.1:8080/health

echo "Perseus $(git -C "$perseus" rev-parse --short HEAD) is ready on 8080, sign-in on 9099."
