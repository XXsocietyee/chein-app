#!/usr/bin/env bash
# Release archive + IPA export for generic iOS (arm64).
# Requires RELEASE_CONFIRM=deploy-now. Runs preflight gates first, reads the
# team ID from existing Xcode Release project settings (never hard-coded),
# generates ExportOptions.plist (app-store-connect, automatic signing), exports
# the IPA, and prints dSYM paths. Never uploads automatically.
#
# RELEASE_CHANNEL=app-store (default)  the build that may be submitted; the local city games stay closed.
# RELEASE_CHANNEL=testflight           signed-in players may open the local city games (owner 2026-12-22). The export is
#                                      marked TestFlight-internal-only, so Apple refuses it for the App Store.
set -euo pipefail

if [[ "${RELEASE_CONFIRM:-}" != "deploy-now" ]]; then
  echo "error: refusing to archive; set RELEASE_CONFIRM=deploy-now to confirm release archive." >&2
  exit 1
fi

RELEASE_CHANNEL="${RELEASE_CHANNEL:-app-store}"
case "$RELEASE_CHANNEL" in
  app-store) CITY_GAMES_PREVIEW=NO ;;
  testflight) CITY_GAMES_PREVIEW=YES ;;
  *)
    echo "error: RELEASE_CHANNEL must be app-store or testflight, got '$RELEASE_CHANNEL'." >&2
    exit 1
    ;;
esac

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
PROJECT="$ROOT/Questify.xcodeproj"
SCHEME="Questify"
CONFIGURATION="Release"

if ! command -v xcodebuild >/dev/null 2>&1; then
  echo "error: xcodebuild is required to archive and export." >&2
  exit 1
fi

# Run all preflight gates and Release assertions before building.
"$SCRIPT_DIR/preflight.sh"

# Read DEVELOPMENT_TEAM from the existing project Release build settings.
BUILD_SETTINGS="$(xcodebuild -project "$PROJECT" -scheme "$SCHEME" -configuration "$CONFIGURATION" -destination "generic/platform=iOS" -showBuildSettings)"
TEAM_ID="$(printf '%s\n' "$BUILD_SETTINGS" | awk -F' = ' '/^[[:space:]]*DEVELOPMENT_TEAM = / { print $2; exit }' | tr -d '[:space:]')"
if [[ ! "$TEAM_ID" =~ ^[A-Z0-9]{10}$ ]]; then
  echo "error: invalid or missing DEVELOPMENT_TEAM in project Release settings: '$TEAM_ID'" >&2
  exit 1
fi

MARKETING_VERSION="$(printf '%s\n' "$BUILD_SETTINGS" | awk -F' = ' '/^[[:space:]]*MARKETING_VERSION = / { print $2; exit }' | tr -d '[:space:]')"
BUILD_NUMBER="$(printf '%s\n' "$BUILD_SETTINGS" | awk -F' = ' '/^[[:space:]]*CURRENT_PROJECT_VERSION = / { print $2; exit }' | tr -d '[:space:]')"

RELEASE_DIR="${RELEASE_OUT_DIR:-$ROOT/.build/release}"
ARCHIVE_PATH="$RELEASE_DIR/Questify.xcarchive"
EXPORT_DIR="$RELEASE_DIR/export"
EXPORT_OPTIONS_PLIST="$RELEASE_DIR/ExportOptions.plist"

rm -rf "$ARCHIVE_PATH" "$EXPORT_DIR"
mkdir -p "$RELEASE_DIR" "$EXPORT_DIR"

python3 -B - "$EXPORT_OPTIONS_PLIST" "$TEAM_ID" "$RELEASE_CHANNEL" <<'PY'
import plistlib, sys
out_path, team_id, channel = sys.argv[1], sys.argv[2], sys.argv[3]
payload = {
    "method": "app-store-connect",
    "signingStyle": "automatic",
    "teamID": team_id,
    "destination": "export",
    "uploadSymbols": True,
    "stripSwiftSymbols": True,
    "manageAppVersionAndBuildNumber": False,
    "testFlightInternalTestingOnly": channel == "testflight",
}
with open(out_path, "wb") as handle:
    plistlib.dump(payload, handle)
PY

# The Xcode Apple ID session on this Mac is expired, so automatic signing has to
# use the API key. Accept this script's names or the ASC_* / APP_STORE_CONNECT_API_*
# names from ~/.appstoreconnect/env.sh. Never print the key or its path.
if [[ -z "${APP_STORE_CONNECT_KEY_ID:-}" && -n "${ASC_KEY_ID:-}" ]]; then
  APP_STORE_CONNECT_KEY_ID="$ASC_KEY_ID"
fi
if [[ -z "${APP_STORE_CONNECT_ISSUER_ID:-}" && -n "${ASC_ISSUER_ID:-}" ]]; then
  APP_STORE_CONNECT_ISSUER_ID="$ASC_ISSUER_ID"
fi
if [[ -z "${APP_STORE_CONNECT_KEY_PATH:-}" && -n "${ASC_KEY_PATH:-}" ]]; then
  APP_STORE_CONNECT_KEY_PATH="$ASC_KEY_PATH"
fi
if [[ -z "${APP_STORE_CONNECT_KEY_ID:-}" && -n "${APP_STORE_CONNECT_API_KEY_ID:-}" ]]; then
  APP_STORE_CONNECT_KEY_ID="$APP_STORE_CONNECT_API_KEY_ID"
fi
if [[ -z "${APP_STORE_CONNECT_ISSUER_ID:-}" && -n "${APP_STORE_CONNECT_API_ISSUER_ID:-}" ]]; then
  APP_STORE_CONNECT_ISSUER_ID="$APP_STORE_CONNECT_API_ISSUER_ID"
fi
if [[ -z "${APP_STORE_CONNECT_KEY_PATH:-}" && -n "${APP_STORE_CONNECT_API_KEY_PATH:-}" ]]; then
  APP_STORE_CONNECT_KEY_PATH="$APP_STORE_CONNECT_API_KEY_PATH"
fi
if [[ -z "${APP_STORE_CONNECT_KEY_PATH:-}" || -z "${APP_STORE_CONNECT_KEY_ID:-}" || -z "${APP_STORE_CONNECT_ISSUER_ID:-}" ]]; then
  echo "error: refusing to archive without the App Store Connect API key. Set APP_STORE_CONNECT_KEY_ID, APP_STORE_CONNECT_ISSUER_ID, and APP_STORE_CONNECT_KEY_PATH." >&2
  exit 1
fi
if [[ ! -f "$APP_STORE_CONNECT_KEY_PATH" ]]; then
  echo "error: APP_STORE_CONNECT_KEY_PATH does not exist." >&2
  exit 1
fi
AUTH_ARGS=(
  -authenticationKeyPath "$APP_STORE_CONNECT_KEY_PATH"
  -authenticationKeyID "$APP_STORE_CONNECT_KEY_ID"
  -authenticationKeyIssuerID "$APP_STORE_CONNECT_ISSUER_ID"
)

# This Mac compiles @Observable / @State only with the plugin sandbox off, and only one
# xcodebuild may run at a time. Callers wrap this script in lockf on
# ~/Library/Caches/chein-build/.build.lock. The external drive disconnects, so DerivedData
# stays on the internal disk: one lane folder, no second compilation cache.
DERIVED_DATA_PATH="${QUESTIFY_DERIVED_DATA_PATH:-$HOME/Library/Caches/chein-build/dd-launch}"
case "$DERIVED_DATA_PATH" in
  /Volumes/iOS_Dev_Drive|/*/iOS_Dev_Drive/*)
    echo "error: refusing DerivedData on /Volumes/iOS_Dev_Drive ($DERIVED_DATA_PATH)" >&2
    exit 1
    ;;
esac

echo "==> Archiving $SCHEME ($CONFIGURATION, generic/platform=iOS, arm64, version=$MARKETING_VERSION ($BUILD_NUMBER), team=$TEAM_ID, channel=$RELEASE_CHANNEL)"
# Leave the identity unset. Automatic signing during archive is for development,
# and Xcode rejects CODE_SIGN_IDENTITY=Apple Distribution on that step. Do not
# set CODE_SIGNING_ALLOWED=NO here either.
xcodebuild \
  -jobs 6 \
  -IDEPackageSupportDisableManifestSandbox=YES \
  -IDEPackageSupportDisablePluginExecutionSandbox=YES \
  -project "$PROJECT" \
  -scheme "$SCHEME" \
  -configuration "$CONFIGURATION" \
  -destination "generic/platform=iOS" \
  ARCHS=arm64 \
  -derivedDataPath "$DERIVED_DATA_PATH" \
  -archivePath "$ARCHIVE_PATH" \
  -allowProvisioningUpdates \
  ${AUTH_ARGS[@]+"${AUTH_ARGS[@]}"} \
  ONLY_ACTIVE_ARCH=YES \
  COMPILATION_CACHE_ENABLE_CACHING=NO \
  COMPILER_INDEX_STORE_ENABLE=NO \
  INDEX_ENABLE_DATA_STORE=NO \
  VALIDATE_CAS_EXEC=/usr/bin/true \
  "QUESTIFY_CITY_GAMES_PREVIEW=$CITY_GAMES_PREVIEW" \
  'OTHER_SWIFT_FLAGS=$(inherited) -disable-sandbox' \
  clean archive

# The archived app must carry the channel's value before anything is exported.
BUILT_PLIST="$(find "$ARCHIVE_PATH/Products/Applications" -maxdepth 2 -name Info.plist | head -n 1)"
BUILT_VALUE="$(/usr/libexec/PlistBuddy -c 'Print :QuestifyCityGamesPreview' "$BUILT_PLIST" 2>/dev/null || true)"
if [[ "$BUILT_VALUE" != "$CITY_GAMES_PREVIEW" ]]; then
  echo "error: archived app has QuestifyCityGamesPreview='$BUILT_VALUE', expected '$CITY_GAMES_PREVIEW' for $RELEASE_CHANNEL." >&2
  exit 1
fi
# The game files go with the switch: none in the App Store build, all of them in the TestFlight one.
GAMES_IN_APP=NO
[[ -d "$(dirname "$BUILT_PLIST")/games" ]] && GAMES_IN_APP=YES
if [[ "$GAMES_IN_APP" != "$CITY_GAMES_PREVIEW" ]]; then
  echo "error: archived app contains the city games folder: $GAMES_IN_APP, expected $CITY_GAMES_PREVIEW for $RELEASE_CHANNEL." >&2
  exit 1
fi

echo "==> Exporting IPA with $EXPORT_OPTIONS_PLIST"
xcodebuild \
  -exportArchive \
  -archivePath "$ARCHIVE_PATH" \
  -exportPath "$EXPORT_DIR" \
  -exportOptionsPlist "$EXPORT_OPTIONS_PLIST" \
  -allowProvisioningUpdates \
  ${AUTH_ARGS[@]+"${AUTH_ARGS[@]}"}

IPA_PATH="$(find "$EXPORT_DIR" -maxdepth 2 -name "*.ipa" | sort | head -n 1)"
if [[ -z "$IPA_PATH" ]]; then
  echo "error: exportArchive did not produce an .ipa under $EXPORT_DIR" >&2
  exit 1
fi

DSYMS="$(find "$ARCHIVE_PATH/dSYMs" -maxdepth 2 -name "*.dSYM" | sort)"
if [[ -z "$DSYMS" ]]; then
  echo "error: no .dSYM bundles found under $ARCHIVE_PATH/dSYMs" >&2
  exit 1
fi

echo "ARCHIVE_PATH=$ARCHIVE_PATH"
echo "EXPORT_OPTIONS_PLIST=$EXPORT_OPTIONS_PLIST"
echo "IPA_PATH=$IPA_PATH"
echo "VERSION=${MARKETING_VERSION} (${BUILD_NUMBER})"
echo "RELEASE_CHANNEL=$RELEASE_CHANNEL"
echo "DSYM_PATHS:"
printf '%s\n' "$DSYMS"
