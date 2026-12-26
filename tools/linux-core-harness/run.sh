#!/usr/bin/env bash
# Linux harness for QuestifyCore + CheinData unit tests (no macOS needed).
#   tools/linux-core-harness/run.sh [after|before]
# Needs a Swift 6.x Linux toolchain on PATH (e.g. the swift:6.2-noble image). `before` runs only the
# baseline XCTest files listed in baseline-tests.txt; `after` (default) adds Tests/CoreTests/T2Units and
# CheinUI/Tests/CheinRouteTests/CheinDataTests.swift and CheinPlaceTimeTests.swift (CheinData.swift and
# CheinPlaceTime.swift are Foundation-only CheinRoute files). Prints per-file line coverage via cov.py.
set -euo pipefail
H="$(cd "$(dirname "$0")" && pwd)"; R="$(cd "$H/../.." && pwd)"; MODE="${1:-after}"
cd "$H"
python3 harness_files.py
python3 prune.py
rm -rf Tests Sources/CheinRoute; mkdir -p Tests/QuestifyCoreTests Tests/CheinRouteTests Sources/CheinRoute
ln -sfn "$R/Resources" Resources
cp "$R/CheinUI/Sources/CheinRoute/CheinData.swift" "$R/CheinUI/Sources/CheinRoute/CheinPlaceTime.swift" "$R/CheinUI/Sources/CheinRoute/CheinPlaceWall.swift" Sources/CheinRoute/
while read -r f; do [ -n "$f" ] && cp "$R/Tests/CoreTests/$f" Tests/QuestifyCoreTests/; done < baseline-tests.txt
echo 'import XCTest' > Tests/CheinRouteTests/Placeholder.swift
if [ "$MODE" = after ]; then
  cp "$R"/Tests/CoreTests/T2Units/*.swift Tests/QuestifyCoreTests/
  cp "$R/CheinUI/Tests/CheinRouteTests/CheinDataTests.swift" "$R/CheinUI/Tests/CheinRouteTests/CheinPlaceTimeTests.swift" "$R/CheinUI/Tests/CheinRouteTests/CheinPlaceWallTests.swift" Tests/CheinRouteTests/
fi
swift test --enable-code-coverage -j "$(nproc)"
python3 cov.py "$(swift test --show-codecov-path)"
