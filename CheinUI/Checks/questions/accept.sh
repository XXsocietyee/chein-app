#!/usr/bin/env bash
# 验收一：状态机和数据，一条命令，十来秒。逐条打印「过 / 不过 / 未到」和规则出处；有「不过」返回 1。
#   accept.sh                      目录旁边有 chengyin 就拿小程序的真代码现算，没有就用存下的期望值
#   accept.sh --chengyin <目录>    指定 chengyin 在哪（要有 origin/feature/dice-gemini-1227-sync）
# 云端没有 Swift，也不装：XCTest 由组长在本机跑（SRQuestionsTests/AcceptState/），这里只标「Swift 未跑」。
set -uo pipefail
here="$(cd "$(dirname "$0")" && pwd)"; node="$here/node/AcceptState"; ui="$(cd "$here/../.." && pwd)"; out="$(mktemp -d)"; trap 'rm -rf "$out"' EXIT
command -v node >/dev/null || { echo "未到	没有 node，什么都没跑"; exit 2; }
# 三样互不相干，一起跑
node "$node/check.mjs" "$@" >"$out/1" 2>&1 & a=$!; "$here/scan.sh" --self-test >"$out/2" 2>&1 & b=$!; "$here/scan.sh" >"$out/3" 2>&1 & c=$!
wait $a; ra=$?; wait $b; rb=$?; wait $c; rc=$?
echo "# 一、状态机、提交的数据、转换层（node，走的是照抄的 JS，不是 Swift）"; cat "$out/1"
echo; echo "# 二、静态检查先证明自己抓得到（故意犯错的样本）"; cat "$out/2"
echo; echo "# 三、静态检查查现在的源码"; cat "$out/3"
echo; echo "# 四、各题的画面和逻辑到了没有（选、撤、连点这些手上的动作只有 XCTest 测得到）"
src="$ui/Sources/L22StoryRun"; tests="$src/StoryRunLogic/Tests/SRQuestionsTests/AcceptState/AcceptStateDeskTests.swift"
while IFS='|' read -r name logic view; do
  if [ ! -f "$src/StoryRunLogic/Sources/SRQuestions/$logic" ]; then s="未到"; why="没有 SRQuestions/$logic"
  elif [ ! -f "$src/Questions/$view" ]; then s="未到"; why="逻辑到了（XCTest 已接上），画面没有 Questions/$view"
  else s="到了"; why="XCTest 已接上，Swift 未跑，不算过"; fi
  printf '%s\t%s\t[第六节第 1 条：Logic 到了自动接上]\t%s\n' "$s" "$name" "$why"
done <<'L' | tee "$out/4"
选择（竹简）|Choice/Bamboo/ChoiceBambooStack.swift|Choice/Bamboo/QZChoiceBambooView.swift
选择（句号）|Choice/Dot/ChoiceDotDesk.swift|Choice/Dot/QZChoiceDotView.swift
多选（竹简）|Choice/Bamboo/ChoiceBambooMulti.swift|Choice/Bamboo/QZChoiceBambooMultiView.swift
选图|Image/ImageDesk.swift|Image/QZImageView.swift
选字|Spell/SpellDesk.swift|Spell/QZSpellView.swift
排序|Order/OrderBoard.swift|Order/QZOrderView.swift
连线|Match/MatchDesk.swift|Match/QZMatchView.swift
分类|Sorting/SortingBoard.swift|Sorting/QZSortingView.swift
剧情|Story/StoryChoiceBoard.swift|Story/QZStoryView.swift
L
n=0; [ -f "$tests" ] && n="$(grep -hE '^ *func test' "$(dirname "$tests")"/*.swift | wc -l | tr -d ' ')"
printf '未到\tXCTest %s 个\t[第四节]\tSwift 未跑，由组长在本机跑：swift test --filter AcceptState\n' "$n"
all="$(cat "$out"/[1234])"; count() { printf '%s\n' "$all" | grep -c "^$1	"; }
echo; echo "合计：过 $(count 过)，不过 $(count 不过)，未到 $(( $(count 未到) + 1 ))。Swift 未跑。"
# 1 是查出了不过；别的非零是脚本自己坏了
for r in $ra $rb $rc; do [ "$r" -gt 1 ] && { echo "有一段脚本没跑完（返回 $r）"; exit 2; }; done
[ $((ra + rb + rc)) -eq 0 ]
