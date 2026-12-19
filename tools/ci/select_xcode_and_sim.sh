#!/usr/bin/env bash
# Selects the newest /Applications/Xcode*.app (>= MIN_XCODE_MAJOR) and, unless
# NEED_SIM=false, the iPhone 17 (or newest iPhone) on the newest iOS runtime.
# Writes ok/version/udid to $GITHUB_OUTPUT; ok=false (exit 0) means "not run",
# reported as a warning, never as a pass.
set -euo pipefail
: "${MIN_XCODE_MAJOR:=26}"
: "${NEED_SIM:=true}"
: "${SCHEME:=tests}"
out="${GITHUB_OUTPUT:-/dev/stdout}"
summary="${GITHUB_STEP_SUMMARY:-/dev/stderr}"

best=""; best_version="0"
for app in /Applications/Xcode*.app; do
  [ -d "$app" ] || continue
  [ -L "$app" ] && continue
  version=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$app/Contents/Info.plist" 2>/dev/null || true)
  [ -n "$version" ] || continue
  echo "found $app ($version)"
  if [ "$(printf '%s\n%s\n' "$best_version" "$version" | sort -V | tail -n1)" = "$version" ] && [ "$version" != "$best_version" ]; then
    best="$app"; best_version="$version"
  fi
done
if [ -z "$best" ]; then
  echo "::warning title=No Xcode on runner::No /Applications/Xcode*.app on this image; nothing tested."
  echo "### ${SCHEME}: NOT RUN (no Xcode on runner)" >> "$summary"
  echo "ok=false" >> "$out"; exit 0
fi
if [ "${best_version%%.*}" -lt "$MIN_XCODE_MAJOR" ]; then
  echo "::warning title=Xcode too old — tests not run::Newest Xcode is $best_version, project needs >= $MIN_XCODE_MAJOR."
  echo "### ${SCHEME}: NOT RUN (Xcode $best_version < $MIN_XCODE_MAJOR)" >> "$summary"
  echo "ok=false" >> "$out"; exit 0
fi
sudo xcode-select -s "$best/Contents/Developer"
xcodebuild -version
echo "version=$best_version" >> "$out"

if [ "$NEED_SIM" != "true" ]; then
  echo "ok=true" >> "$out"; exit 0
fi

devices_json="${RUNNER_TEMP:-/tmp}/devices.json"
xcrun simctl list devices available -j > "$devices_json"
udid=$(python3 - "$devices_json" <<'PY'
import json, re, sys
devices = json.load(open(sys.argv[1]))['devices']
def version(runtime):
    m = re.search(r'iOS-(\d+)-(\d+)(?:-(\d+))?$', runtime)
    return tuple(int(x or 0) for x in m.groups()) if m else None
runtimes = sorted((v, r) for r in devices if (v := version(r)) and any(d['name'].startswith('iPhone') for d in devices[r]))
if not runtimes:
    sys.exit(0)
v, runtime = runtimes[-1]
phones = [d for d in devices[runtime] if d['name'].startswith('iPhone')]
pick = next((d for d in phones if d['name'] == 'iPhone 17'), None) \
    or next((d for d in phones if d['name'].startswith('iPhone 17')), None) \
    or sorted(phones, key=lambda d: d['name'])[-1]
print(f"{pick['udid']} {pick['name']} (iOS {'.'.join(map(str, v))})", file=sys.stderr)
print(pick['udid'])
PY
)
if [ -z "$udid" ]; then
  echo "::warning title=No iOS simulator::Xcode $best_version has no iOS simulator runtime on this image. Tests NOT run."
  echo "### ${SCHEME}: NOT RUN (no iOS simulator runtime)" >> "$summary"
  echo "ok=false" >> "$out"; exit 0
fi
echo "udid=$udid" >> "$out"
echo "ok=true" >> "$out"
