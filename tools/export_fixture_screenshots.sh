#!/usr/bin/env bash
# Plan A8: shoot every design fixture in zh-Hans, en and en + doubled strings, then export the PNGs.
#
#   tools/export_fixture_screenshots.sh <simulator-udid> [zh-Hans|en|en-pseudo|all] [-- extra xcodebuild args]
#
# Runs `QuestifyUITests/FixtureScreenshotTests/<method>` with `xcodebuild test -only-testing:` on that simulator,
# then `xcrun xcresulttool export attachments` and copies each `<fixture>__<lang>.png` into
# `artifacts/shots/<lang>/` (plus `summary__<lang>.txt`: unknown fixtures, raw keys, placeholder text).
#
# Narrow a run with environment variables (forwarded to the test runner as TEST_RUNNER_<NAME>):
#   FIXTURE_SHOTS_ONLY=d2-home,d2-me   FIXTURE_SHOTS_PREFIX=city-,roam-   FIXTURE_SHOTS_PLAYER_ONLY=1
#   FIXTURE_SHOTS_SHARD=1/4            FIXTURE_SHOTS_SETTLE=1.5
#   FIXTURE_SHOTS_APPEARANCE=light|dark (default: each fixture's shipping appearance)
# Set SKIP_BUILD=1 to reuse the last build-for-testing in DERIVED_DATA (default build/fixture-shots/DerivedData).
# Example: FIXTURE_SHOTS_PREFIX=d2- tools/export_fixture_screenshots.sh "$(xcrun simctl list devices booted -j | jq -r '.devices[][]|.udid' | head -1)" en
set -euo pipefail

usage() { sed -n '2,15p' "$0" | sed 's/^# \{0,1\}//'; exit 64; }
[[ $# -ge 1 && $1 != -h && $1 != --help ]] || usage
UDID=$1; shift
LANGS=${1:-all}; [[ $# -gt 0 ]] && shift
[[ ${1:-} == -- ]] && shift
EXTRA=("$@")

ROOT=$(cd "$(dirname "$0")/.." && pwd)
cd "$ROOT"
DERIVED_DATA=${DERIVED_DATA:-build/fixture-shots/DerivedData}
RESULTS=build/fixture-shots/results
OUT=artifacts/shots
mkdir -p "$RESULTS" "$OUT"

method_for() {
  case $1 in
    zh-Hans) echo testScreenshotsZhHans ;;
    en) echo testScreenshotsEnglish ;;
    en-pseudo) echo testScreenshotsPseudoLong ;;
    *) echo "unknown language '$1' (zh-Hans, en, en-pseudo, all)" >&2; exit 64 ;;
  esac
}
if [[ $LANGS == all ]]; then LANG_LIST=(zh-Hans en en-pseudo); else LANG_LIST=("$LANGS"); fi
for lang in "${LANG_LIST[@]}"; do method_for "$lang" >/dev/null; done

export TEST_RUNNER_FIXTURE_SHOTS=1
for name in FIXTURE_SHOTS_ONLY FIXTURE_SHOTS_PREFIX FIXTURE_SHOTS_PLAYER_ONLY FIXTURE_SHOTS_SHARD FIXTURE_SHOTS_SETTLE FIXTURE_SHOTS_APPEARANCE; do
  if [[ -n ${!name:-} ]]; then export "TEST_RUNNER_${name}=${!name}"; fi
done

DEST="platform=iOS Simulator,id=$UDID"
COMMON=(-project Questify.xcodeproj -scheme QuestifyUITests -destination "$DEST" -derivedDataPath "$DERIVED_DATA")

if [[ ${SKIP_BUILD:-0} != 1 ]]; then
  echo "==> build-for-testing on $UDID"
  xcodebuild build-for-testing "${COMMON[@]}" ${EXTRA[@]+"${EXTRA[@]}"} -quiet
fi

status=0
for lang in "${LANG_LIST[@]}"; do
  method=$(method_for "$lang")
  bundle="$RESULTS/$lang-$(date +%Y%m%d-%H%M%S).xcresult"
  echo "==> $lang: QuestifyUITests/FixtureScreenshotTests/$method -> $bundle"
  # A fixture problem is recorded as a test failure; the screenshots are still exported.
  if ! xcodebuild test-without-building "${COMMON[@]}" ${EXTRA[@]+"${EXTRA[@]}"} \
      -only-testing:"QuestifyUITests/FixtureScreenshotTests/$method" \
      -resultBundlePath "$bundle" -quiet; then
    status=1
    echo "    (test reported problems; see $OUT/$lang/summary__$lang.txt)"
  fi
  [[ -d $bundle ]] || { echo "no result bundle for $lang" >&2; status=2; continue; }

  raw="$RESULTS/$lang-attachments"
  rm -rf "$raw"; mkdir -p "$raw"
  xcrun xcresulttool export attachments --path "$bundle" --output-path "$raw"

  dest="$OUT/$lang"
  rm -rf "$dest"; mkdir -p "$dest"
  python3 - "$raw" "$dest" "$lang" <<'PY'
import json, pathlib, re, shutil, sys
raw, dest, lang = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2]), sys.argv[3]
manifest = json.loads((raw / 'manifest.json').read_text())
# The suggested name is the XCTAttachment name, sometimes with `_<n>_<UUID>` appended before the extension.
pattern = re.compile(r'^(?P<stem>.+?__' + re.escape(lang) + r')(?:_\d+_[0-9A-Fa-f-]+)?(?:\.(?:png|txt))*$')
def walk(node):
    if isinstance(node, dict):
        if 'exportedFileName' in node:
            yield node
        for v in node.values():
            yield from walk(v)
    elif isinstance(node, list):
        for v in node:
            yield from walk(v)
count = 0
for item in walk(manifest):
    name = item.get('suggestedHumanReadableName') or item['exportedFileName']
    m = pattern.match(name)
    if not m:
        continue
    src = raw / item['exportedFileName']
    ext = '.txt' if m.group('stem').startswith('summary__') else '.png'
    shutil.copyfile(src, dest / (m.group('stem') + ext))
    count += ext == '.png'
print(f'    {count} screenshots -> {dest}')
PY
done
exit $status
