#!/usr/bin/env bash
# Writes android/app/google-services.json for a build that has none.
#
# The Gradle plugin refuses to build without the file, and it is gitignored.
# Everything it needs is already public in lib/core/config/firebase_options.dart.
set -euo pipefail
cd "$(dirname "$0")/../.."

out=android/app/google-services.json
if [[ -e $out ]]; then
  echo "$out is already there, leaving it alone."
  exit 0
fi

android=$(sed -n '/FirebaseOptions android/,/);/p' \
  lib/core/config/firebase_options.dart)
value() { sed -n "s/.*$1: '\(.*\)'.*/\1/p" <<< "$android"; }

jq -n \
  --arg number "$(value messagingSenderId)" \
  --arg project "$(value projectId)" \
  --arg bucket "$(value storageBucket)" \
  --arg app "$(value appId)" \
  --arg key "$(value apiKey)" \
  --arg package "$(sed -n 's/.*applicationId = "\(.*\)".*/\1/p' android/app/build.gradle.kts)" \
  '{
    project_info: {
      project_number: $number, project_id: $project, storage_bucket: $bucket
    },
    client: [{
      client_info: {
        mobilesdk_app_id: $app,
        android_client_info: {package_name: $package}
      },
      oauth_client: [],
      api_key: [{current_key: $key}],
      services: {appinvite_service: {other_platform_oauth_client: []}}
    }],
    configuration_version: "1"
  }' > "$out"
echo "Wrote $out."
