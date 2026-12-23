#!/usr/bin/env bash
# 验收二：版面、旁白、减弱动态。一条命令，不联网、不改产品代码，node 部分几秒。
#   CheinUI/Checks/questions/layout.sh [chengyin 的 proto/dice-run 检出目录]
# 逐条打印「过 / 不过 / 未到」；有一条不过就非零退出。有 swift 才跑 Swift 那部分（只筛 AcceptLayoutTests），没有就标「Swift 未跑」。
set -uo pipefail
here="$(cd "$(dirname "$0")" && pwd)"; mine="$here/node/AcceptLayout"; pkg="$here/../../Sources/L22StoryRun/StoryRunLogic"; bad=0
command -v node >/dev/null || { echo "不过  没有 node，版面和旁白都没查"; exit 2; }
echo "== 版面"; if [ $# -gt 0 ]; then node "$mine/check.mjs" --proto "$1" || bad=1; else node "$mine/check.mjs" || bad=1; fi
echo; echo "== 旁白、减弱动态"; node "$mine/voice.mjs" || bad=1
echo; echo "== Swift"
if command -v swift >/dev/null; then
  if swift test --package-path "$pkg" --scratch-path "${TMPDIR:-/tmp}/questions-layout-build" --filter AcceptLayoutTests; then echo "过  Swift 版面测试"; else echo "不过  Swift 版面测试"; bad=1; fi
else echo "Swift 未跑（这台机器没有 swift）"; fi
echo; echo "界面没有编译过、没有在真机上看过：清单见 $here/voice-list.md"
[ $bad = 0 ] && echo "全部过" || echo "有不过的，见上面每条后面的 文件:行"
exit $bad
