#!/bin/sh
# Xcode Cloud runs this after every xcodebuild of every action. Setup page: docs/ci/xcode-cloud-setup.md.
#
#   Any workflow, after a failed xcodebuild: print the unique compiler errors (file:line: error: text) at the very
#     end of the log, read from CI_RESULT_BUNDLE_PATH with xcresulttool. Never changes the build result.
#   'Batch compile' (and any unknown or missing workflow name): nothing else.
#   'Release tests': once per run, after a successful build-for-testing of QuestifyAppUnitTests-Shard01 (the
#     source is still there), the Core tests (swift test, QuestifyCoreTests). Their result is printed, not enforced.
#   'TestFlight internal' and 'Release trial': after a successful archive, stop if the archived app does not carry
#     QuestifyCityGamesPreview = YES and the games folder, as scripts/release/archive.sh does for RELEASE_CHANNEL=testflight.
# Nothing here runs git or reads a secret. Safe to run twice.
set +e
status="${CI_XCODEBUILD_EXIT_CODE:-0}"
root="${CI_PRIMARY_REPOSITORY_PATH:-.}"

if [ "${status}" != "0" ]; then
  if [ -n "${CI_RESULT_BUNDLE_PATH:-}" ] && [ -e "${CI_RESULT_BUNDLE_PATH}" ] && [ -f "${root}/tools/xcode_cloud_errors.py" ]; then
    python3 -B "${root}/tools/xcode_cloud_errors.py" "${CI_RESULT_BUNDLE_PATH}" "${root}"
  else
    echo "note: no readable result bundle (CI_RESULT_BUNDLE_PATH='${CI_RESULT_BUNDLE_PATH:-}'); no error summary."
  fi
  exit 0
fi

case "${CI_WORKFLOW:-}" in
  "Release tests")
    if [ "${CI_XCODE_SCHEME:-}" = "QuestifyAppUnitTests-Shard01" ] && [ "${CI_XCODEBUILD_ACTION:-}" = "build-for-testing" ]; then
      cd "${root}" || exit 0
      if swift test; then
        echo "Core tests (QuestifyCoreTests) passed."
      else
        echo "warning: Core tests (swift test) failed; see above. Not enforced here."
      fi
    fi
    ;;
  "TestFlight internal"|"Release trial")
    [ "${CI_XCODEBUILD_ACTION:-}" = "archive" ] || exit 0
    if [ -z "${CI_ARCHIVE_PATH:-}" ] || [ ! -d "${CI_ARCHIVE_PATH}" ]; then
      echo "error: ci_post_xcodebuild.sh: CI_ARCHIVE_PATH '${CI_ARCHIVE_PATH:-}' is not a directory; cannot check the TestFlight channel." >&2
      exit 1
    fi
    # Prints "<QuestifyCityGamesPreview> <YES|NO: games folder in the app>".
    found=$(python3 - "${CI_ARCHIVE_PATH}" <<'PY'
import pathlib, plistlib, sys
apps = sorted(pathlib.Path(sys.argv[1], 'Products', 'Applications').glob('*.app/Info.plist'))
value = plistlib.loads(apps[0].read_bytes()).get('QuestifyCityGamesPreview', '') if apps else ''
games = 'YES' if apps and (apps[0].parent / 'games').is_dir() else 'NO'
print(f'{value or "-"} {games}')
PY
)
    value=${found% *}
    games=${found#* }
    if [ "${value}" != "YES" ]; then
      echo "error: ci_post_xcodebuild.sh: archived app has QuestifyCityGamesPreview='${value}', expected 'YES' for the TestFlight channel. Not distributing." >&2
      exit 1
    fi
    # As scripts/release/archive.sh: the game files go with the switch.
    if [ "${games}" != "YES" ]; then
      echo "error: ci_post_xcodebuild.sh: archived app has no games folder, but the TestFlight channel turns the city games on. Not distributing." >&2
      exit 1
    fi
    echo "Archived app has QuestifyCityGamesPreview=YES and the games folder (RELEASE_CHANNEL=testflight)."
    ;;
esac
exit 0
