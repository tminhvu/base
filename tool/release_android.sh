#!/usr/bin/env bash
# The Play release in one go, so its Dart symbols are never left behind:
#
#   1. builds the prod app bundle with the Dart symbols split out;
#   2. zips those symbols next to the bundle as `symbols-<version>.zip`,
#      with their BuildIds in `symbols-<version>.txt`;
#   3. uploads them to the prod Crashlytics app (read from
#      `android/app/src/prod/google-services.json`, or `CRASHLYTICS_APP_ID`).
#
#   bash tool/release_android.sh
#
# Optionally enforce a branch with `RELEASE_BRANCH=main bash tool/release_android.sh`.
# The upload needs the Firebase CLI signed in (`firebase login`) as an account
# that can upload Crashlytics symbols to that project; without it the script
# still builds and zips, then stops with an error so the upload is done by hand.
#
# Without these symbols a crash or ANR from the release shows our Dart code
# as bare addresses. Crashlytics only reads the uploaded copy: keep the zip
# too (copy it off the build machine), so a dump from anywhere else — Play
# Console, a bug report — can still be read.
set -euo pipefail

cd "$(dirname "$0")/.."

readonly google_services='android/app/src/prod/google-services.json'
readonly symbols_dir='build/symbols'
readonly bundle_dir='build/app/outputs/bundle/prodRelease'

if [[ -n "${RELEASE_BRANCH:-}" ]]; then
  branch="$(git rev-parse --abbrev-ref HEAD)"
  if [[ "$branch" != "$RELEASE_BRANCH" ]]; then
    echo "error: on '$branch'; expected branch '$RELEASE_BRANCH'." >&2
    exit 1
  fi
fi

if [[ ! -f "$google_services" ]]; then
  echo "error: missing $google_services — add the prod Firebase config first." >&2
  exit 1
fi

crashlytics_app="${CRASHLYTICS_APP_ID:-}"
if [[ -z "$crashlytics_app" ]]; then
  crashlytics_app="$(sed -n 's/.*"mobilesdk_app_id"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$google_services" | head -n 1)"
fi
if [[ -z "$crashlytics_app" ]]; then
  echo "error: could not read mobilesdk_app_id from $google_services (or set CRASHLYTICS_APP_ID)." >&2
  exit 1
fi

version="$(sed -n 's/^version: *//p' pubspec.yaml | tr '+' '_')"
if [[ -z "$version" ]]; then
  echo 'error: no version in pubspec.yaml.' >&2
  exit 1
fi

# An older build's symbols must never be zipped or uploaded as this one's.
rm -rf "$symbols_dir"

flutter build appbundle --flavor prod -t lib/main_prod.dart \
  --target-platform android-arm,android-arm64 \
  --split-debug-info="$symbols_dir"

zip_path="$bundle_dir/symbols-$version.zip"
ids_path="$bundle_dir/symbols-$version.txt"

# The BuildId a dump names (`libapp.so (BuildId: …)`) tells which zip reads
# it.
{
  echo "version $version · commit $(git rev-parse --short HEAD)"
  for file in "$symbols_dir"/*.symbols; do
    echo "$(basename "$file"): $(file -b "$file" | grep -o 'BuildID\[[^]]*\]=[0-9a-f]*' || echo 'BuildId not read')"
  done
} > "$ids_path"

rm -f "$zip_path"
if command -v zip > /dev/null; then
  (cd "$symbols_dir" && zip -q -r "$OLDPWD/$zip_path" .)
elif command -v powershell.exe > /dev/null; then
  powershell.exe -NoProfile -Command \
    "Compress-Archive -Path '$symbols_dir/*' -DestinationPath '$zip_path'"
else
  echo "error: neither zip nor PowerShell found; $symbols_dir is not zipped." >&2
  exit 1
fi

echo "bundle:  $bundle_dir/app-prod-release.aab"
echo "symbols: $zip_path"
echo "ids:     $ids_path"

if ! firebase crashlytics:symbols:upload --app="$crashlytics_app" "$symbols_dir"; then
  echo >&2
  echo "error: the Dart symbols did NOT reach Crashlytics." >&2
  echo "Upload them before shipping, from a signed-in Firebase CLI:" >&2
  echo "  firebase crashlytics:symbols:upload --app=$crashlytics_app $symbols_dir" >&2
  echo "(or unzip $zip_path somewhere and upload that folder)." >&2
  exit 1
fi

echo 'Dart symbols uploaded to Crashlytics.'
