#!/usr/bin/env bash
# 本组的单独验收：只编译 Story/ 与 Card/ 下的纯 Swift（*/Logic/*.swift），Linux 和 Mac 都能跑，不碰整包、不开 Mac 云机。
# 用法：CheinUI/Checks/story/check.sh [测试名过滤]
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"; ui="$(cd "$here/../.." && pwd)"; src="$ui/Sources/L22StoryRun"
work="${STORY_CHECK_DIR:-${TMPDIR:-/tmp}/story-check}"; rm -rf "$work/Sources" "$work/Tests"; mkdir -p "$work/Sources/StoryLogic" "$work/Tests/StoryLogicTests"
while IFS= read -r f; do
  if grep -nE '^ *(@preconcurrency +)?import +' "$f" | grep -vE 'import +Foundation *$'; then echo "只能 import Foundation: $f"; exit 1; fi
  rel="${f#"$src"/}"; cp "$f" "$work/Sources/StoryLogic/$(echo "$rel" | tr '/' '_')"
done < <(find "$src/Story" "$src/Card" -path '*/Logic/*.swift' 2>/dev/null | sort)
find "$here/Tests" -name '*.swift' -exec cp {} "$work/Tests/StoryLogicTests/" \; 2>/dev/null || true
cat > "$work/Package.swift" <<'P'
// swift-tools-version: 6.0
import PackageDescription
let package = Package(name: "StoryCheck", platforms: [.macOS(.v14)], targets: [
    .target(name: "StoryLogic", swiftSettings: [.swiftLanguageMode(.v5)]),
    .testTarget(name: "StoryLogicTests", dependencies: ["StoryLogic"], swiftSettings: [.swiftLanguageMode(.v5)]),
])
P
cd "$work"; if [ $# -gt 0 ]; then swift test ${STORY_SWIFT_FLAGS:-} --filter "$1"; else swift test ${STORY_SWIFT_FLAGS:-}; fi
