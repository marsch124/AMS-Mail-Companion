#!/bin/bash
# Archives and uploads AMS Mail Companion to TestFlight from this Mac.   Tools/release.sh <build number> [ios|mac|both]
# 0.21: the App Store Connect key and the helper are named by environment variables (or in Tools/local.env, which git
# ignores) — never in this public repository:
#   ASC_KEY_PATH  the .p8 key file    ASC_KEY_ID  its key id    ASC_PY  the asc.py helper that knows the issuer id
set -e
cd "$(dirname "$0")/.."
[ -f Tools/local.env ] && . Tools/local.env
BUILD="${1:?build number, e.g. 1}"
WHICH="${2:-mac}"
KEY="${ASC_KEY_PATH:?set ASC_KEY_PATH (see the top of this file)}"
KEYID="${ASC_KEY_ID:?set ASC_KEY_ID (see the top of this file)}"
ASC="${ASC_PY:?set ASC_PY (see the top of this file)}"
ISSUER=$(python3 -c "import importlib.util,sys; s=importlib.util.spec_from_file_location('asc','$ASC'); m=importlib.util.module_from_spec(s); sys.argv=['x']; s.loader.exec_module(m); print(m.issuer())")
OUT="${TMPDIR:-/tmp}/AMSMailCompanion-release"; mkdir -p "$OUT"
xcodegen generate >/dev/null
one() {   # one <name> <destination> [scheme]
  echo "== archive $1 build $BUILD"
  xcodebuild archive -project AMSMailCompanion.xcodeproj -scheme "${3:-AMSMailCompanion}" -destination "$2" \
    -archivePath "$OUT/$1.xcarchive" -derivedDataPath "$OUT/dd-$1" CURRENT_PROJECT_VERSION="$BUILD" \
    -allowProvisioningUpdates -authenticationKeyPath "$KEY" -authenticationKeyID "$KEYID" -authenticationKeyIssuerID "$ISSUER" \
    2>&1 | grep -E "error:|warning: .*provision|ARCHIVE (SUCCEEDED|FAILED)" | sort -u
  echo "== upload $1"
  rm -rf "$OUT/export-$1"
  xcodebuild -exportArchive -archivePath "$OUT/$1.xcarchive" -exportOptionsPlist Tools/ExportOptions.plist -exportPath "$OUT/export-$1" \
    -allowProvisioningUpdates -authenticationKeyPath "$KEY" -authenticationKeyID "$KEYID" -authenticationKeyIssuerID "$ISSUER" \
    2>&1 | grep -E "error:|EXPORT (SUCCEEDED|FAILED)|Upload" | sort -u
}

if [ "$WHICH" != "ios" ]; then one mac "generic/platform=macOS"; fi
if [ "$WHICH" != "mac" ]; then one ios "generic/platform=iOS" AMSMailCompanionMobile; fi
