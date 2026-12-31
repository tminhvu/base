#!/usr/bin/env bash
# ios/scripts/copy-google-service.sh
#
# Invoked as an Xcode "Run Script" build phase to copy the flavor-scoped
# GoogleService-Info.plist into the built app bundle. See
# ios/README-firebase.md.
#
# The Xcode CONFIGURATION variable is one of:
#   Debug-dev / Profile-dev / Release-dev
#   Debug-prod / Profile-prod / Release-prod
# We derive the flavor from the suffix ("-dev" → dev, "-prod" → prod).
#
# A dev build without its plist goes on without Firebase, so a new app runs
# before its Firebase projects exist. Prod never does: a store build would send
# no crash reports, and nobody would notice.

set -euo pipefail

SRC_ROOT="${SRCROOT:-$(cd "$(dirname "$0")/.." && pwd)}"

case "${CONFIGURATION:-}" in
  *-dev)   FLAVOR="dev"  ;;
  *-prod)  FLAVOR="prod" ;;
  *)
    echo "error: copy-google-service.sh — unknown CONFIGURATION '${CONFIGURATION:-<unset>}'." >&2
    echo "       Expected suffix -dev or -prod. Add matching xcconfig configurations in Xcode." >&2
    exit 1
    ;;
esac

SRC="${SRC_ROOT}/config/${FLAVOR}/GoogleService-Info.plist"
DST="${BUILT_PRODUCTS_DIR}/${PRODUCT_NAME}.app/GoogleService-Info.plist"

if [ ! -f "${SRC}" ] && [ "${FLAVOR}" = "dev" ]; then
  echo "warning: no Firebase in this dev build: ${SRC} is missing." >&2
  # One of an earlier build would still be read.
  rm -f "${DST}"
  exit 0
fi

if [ ! -f "${SRC}" ]; then
  echo "error: ${SRC} not found — drop the ${FLAVOR} plist into ios/config/${FLAVOR}/." >&2
  exit 1
fi

echo "Copying ${SRC} → ${DST}"
cp "${SRC}" "${DST}"
