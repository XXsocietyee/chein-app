#!/usr/bin/env bash
# app-dice 组的单独验收：只编译 Dice/ Pet/ Heal/ Feel/ 下的纯 Swift（*/Logic/*.swift），Linux 和 Mac 都能跑，不碰整包、不开 Mac 云机。
# 用法：CheinUI/Checks/dice/check.sh [测试名过滤]，例如 check.sh DieTests
# 测试放 CheinUI/Checks/dice/Tests/<目录>/，每个目录是一个独立目标 <目录>Tests；某个目录还没有 .swift 就跳过，不影响别人。
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"; ui="$(cd "$here/../.." && pwd)"; src="$ui/Sources/L22StoryRun"
work="${DICE_CHECK_DIR:-${TMPDIR:-/tmp}/dice-check}"; rm -rf "$work/Sources" "$work/Tests"; mkdir -p "$work/Sources/L22StoryRun" "$work/Tests"
while IFS= read -r f; do
  if grep -nE '^ *(@preconcurrency +|@testable +)?import +' "$f" | grep -vE 'import +Foundation *$'; then echo "Logic 里只能 import Foundation: $f"; exit 1; fi
  rel="${f#"$src"/}"; cp "$f" "$work/Sources/L22StoryRun/$(echo "$rel" | tr '/' '_')"
done < <(find "$src/Dice" "$src/Pet" "$src/Heal" "$src/Feel" -path '*/Logic/*.swift' 2>/dev/null | sort)
suites=""
for d in "$here"/Tests/*/; do
  n="$(basename "$d")"; [ -n "$(find "$d" -name '*.swift' -print -quit)" ] || continue
  cp -R "$d" "$work/Tests/${n}Tests"
  suites="$suites
    .testTarget(name: \"${n}Tests\", dependencies: [\"L22StoryRun\"], swiftSettings: [.swiftLanguageMode(.v5)]),"
done
cat > "$work/Package.swift" <<P
// swift-tools-version: 6.0
import PackageDescription
let package = Package(name: "DiceCheck", platforms: [.macOS(.v14)], targets: [
    .target(name: "L22StoryRun", swiftSettings: [.swiftLanguageMode(.v5)]),$suites
])
P
cd "$work"; if [ $# -gt 0 ]; then swift test ${DICE_SWIFT_FLAGS:-} --filter "$1"; else swift test ${DICE_SWIFT_FLAGS:-}; fi
