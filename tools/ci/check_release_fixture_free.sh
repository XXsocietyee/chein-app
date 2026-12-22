#!/usr/bin/env bash
# F11 Release proof: the DEBUG fixture world must not reach a Release product.
# Usage: tools/ci/check_release_fixture_free.sh path/to/Questify.app
# Fails when the bundle holds a fixture file, or any binary in it holds a fixture launch argument, fixture file
# name or fixture type name. Prints what it checked so the CI log is the evidence.
set -euo pipefail
app="${1:?usage: $0 Questify.app}"
[ -d "$app" ] || { echo "error: no app at $app" >&2; exit 2; }
status=0
echo "== Release product: $app"
files=$(find "$app" -type f \( -name 'fixture-*-1224.json' -o -name 'gameplay-fixture-*.json' \) -print)
if [ -n "$files" ]; then echo "error: fixture files bundled in Release:"; echo "$files"; status=1; else echo "ok: no fixture JSON in the bundle"; fi
[ -d "$app/DebugFixtures" ] && { echo "error: DebugFixtures/ bundled in Release"; status=1; }
# Extended regexes. Lane providers are named L<nn><Lane>FixtureData (plus CheinCommunityFixtureData).
markers=('--fixture-(world|role|domains)' 'fixture-[a-z]+-1224' 'gameplay-fixture-1220'
         'CheinFixture(World|Node|Install|Role|Domain|Copy)' 'L[0-9]{2}[A-Za-z]+FixtureData' 'CheinCommunityFixtureData'
         'FixtureWorldRegistration')
# Every Mach-O in the bundle (main binary, frameworks, extensions).
bins=$(find "$app" -type f -perm -u+x ! -name '*.sh' -print; find "$app" -type f -name '*.dylib' -print)
for bin in $bins; do
  file "$bin" | grep -q 'Mach-O' || continue
  for m in "${markers[@]}"; do
    if strings -a "$bin" | grep -Eq -- "$m"; then echo "error: '$m' found in ${bin#$app/}"; status=1; fi
  done
  echo "checked ${bin#$app/}"
done
# Resource bundles (SwiftPM) and plists too.
for m in "${markers[@]}"; do
  hits=$(grep -rlE --binary-files=text -- "$m" "$app" 2>/dev/null || true)
  if [ -n "$hits" ]; then echo "error: '$m' in:"; echo "$hits"; status=1; fi
done
[ $status -eq 0 ] && echo "PASS: Release product holds no fixture world code or data (${#markers[@]} markers)"
exit $status
