#!/usr/bin/env bash
# app-dice 组的单独验收：只编译 Dice/ Pet/ Heal/ Feel/ Route/ Passport/ 下的纯 Swift（*/Logic/*.swift）、进场的路线和时刻、SRCore，Linux 和 Mac 都能跑，不碰整包、不开 Mac 云机。
# 用法：CheinUI/Checks/dice/check.sh [测试名过滤]，例如 check.sh DieTests
# 测试放 CheinUI/Checks/dice/Tests/<目录>/，每个目录是一个独立目标 <目录>Tests；某个目录还没有 .swift 就跳过，不影响别人。
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"; ui="$(cd "$here/../.." && pwd)"; src="$ui/Sources/L22StoryRun"
work="${DICE_CHECK_DIR:-${TMPDIR:-/tmp}/dice-check}"; rm -rf "$work/Sources" "$work/Tests"; mkdir -p "$work/Sources/L22StoryRun" "$work/Tests"
while IFS= read -r f; do
  if grep -nE '^ *(@preconcurrency +|@testable +)?import +' "$f" | grep -vE 'import +Foundation *$'; then echo "Logic 里只能 import Foundation: $f"; exit 1; fi
  rel="${f#"$src"/}"; cp "$f" "$work/Sources/L22StoryRun/$(echo "$rel" | tr '/' '_')"
done < <(find "$src/Dice" "$src/Pet" "$src/Heal" "$src/Feel" "$src/Route" "$src/Passport" -path '*/Logic/*.swift' 2>/dev/null | sort)
# 进场的路线和时刻也是纯算的。Mac 上连用到 CoreGraphics 的一起验，Linux 上只验 Foundation 那几份。
define=""; [ "$(uname)" = Darwin ] && define=', .define("ENTER_CHECK"), .define("SR_ENTER")'
for f in "$src"/Enter/*.swift; do
  if grep -qE '^ *import +(SwiftUI|MetalKit|Metal|UIKit|SR|Chein)|^#if' "$f"; then continue; fi
  if [ "$(uname)" != Darwin ] && grep -qE '^ *import +CoreGraphics' "$f"; then continue; fi
  cp "$f" "$work/Sources/L22StoryRun/Enter_$(basename "$f")"
done
# 服务器的一站怎么交给宠物，也从这里验：那一份要认得 RunState，所以把 SRCore 和样例一起编。
cp "$src/Host/StoryHostPetLeg.swift" "$work/Sources/L22StoryRun/"; cp -R "$src/StoryRunLogic/Sources/SRCore" "$src/StoryRunLogic/Sources/SRSamples" "$work/Sources/"
[ -d "$here/ref" ] && cp -R "$here/ref" "$work/"
suites=""
for d in "$here"/Tests/*/; do
  n="$(basename "$d")"; [ -n "$(find "$d" -name '*.swift' -print -quit)" ] || continue
  if [ "$n" = Launch ]; then
    # 票夹交给游玩页的那一份：只编这一个文件，叫 CheinRoute。它要 CoreGraphics，Linux 上跳过，别的目录照跑。
    if [ "$(uname)" != Darwin ]; then echo "跳过 LaunchTests：CheinGameLaunch.swift 要 CoreGraphics，只能在 Mac 上验"; continue; fi
    mkdir -p "$work/Sources/CheinRoute"; cp "$ui/Sources/CheinRoute/CheinGameLaunch.swift" "$work/Sources/CheinRoute/"
    cp -R "$d" "$work/Tests/LaunchTests"
    suites="$suites
    .target(name: \"CheinRoute\", swiftSettings: [.swiftLanguageMode(.v5)]),
    .testTarget(name: \"LaunchTests\", dependencies: [\"CheinRoute\"], swiftSettings: [.swiftLanguageMode(.v5)]),"
    continue
  fi
  cp -R "$d" "$work/Tests/${n}Tests"
  suites="$suites
    .testTarget(name: \"${n}Tests\", dependencies: [\"L22StoryRun\", \"SRSamples\"], swiftSettings: [.swiftLanguageMode(.v5)$define]),"
done
cat > "$work/Package.swift" <<P
// swift-tools-version: 6.0
import PackageDescription
let package = Package(name: "DiceCheck", platforms: [.macOS(.v14)], targets: [
    .target(name: "SRCore", swiftSettings: [.swiftLanguageMode(.v5)]),
    .target(name: "SRSamples", dependencies: ["SRCore"], resources: [.copy("Resources/samples.json")], swiftSettings: [.swiftLanguageMode(.v5)]),
    .target(name: "L22StoryRun", dependencies: ["SRCore"], swiftSettings: [.swiftLanguageMode(.v5)]),$suites
])
P
export DICE_SRC="$src"   # 查源码写法的用例从这里读
cd "$work"; if [ $# -gt 0 ]; then swift test ${DICE_SWIFT_FLAGS:-} --filter "$1"; else swift test ${DICE_SWIFT_FLAGS:-}; fi
