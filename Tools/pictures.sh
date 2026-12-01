#!/bin/bash
# Draws every screen (invented mail, day and night) into a folder.   Tools/pictures.sh <folder>   (ONLY=all-inboxes,search-in for some)
# Builds a look-check copy with its own bundle id, unsigned and without the sandbox, so it never meets an installed copy.
set -e
cd "$(dirname "$0")/.."
OUT="${1:?folder for the pictures}"; mkdir -p "$OUT"
xcodegen generate >/dev/null
xcodebuild build -project AMSMailCompanion.xcodeproj -scheme AMSMailCompanion -destination 'platform=macOS' -derivedDataPath build-look \
  PRODUCT_BUNDLE_IDENTIFIER=com.schabbauer.AMSMailCompanion.lookcheck CODE_SIGN_IDENTITY=- CODE_SIGN_ENTITLEMENTS="" 2>&1 | grep -E "error: |BUILD (SUCCEEDED|FAILED)" | sort -u
"build-look/Build/Products/Debug/AMS Mail Companion.app/Contents/MacOS/AMS Mail Companion" --demo --pictures "$OUT" ${ONLY:+--only "$ONLY"} -ApplePersistenceIgnoreState YES &
PID=$!; for i in $(seq 1 600); do kill -0 $PID 2>/dev/null || break; sleep 1; done; kill $PID 2>/dev/null || true
ls "$OUT" | wc -l
