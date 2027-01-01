#!/usr/bin/env bash
# 本组的规则测试：只编译 StoryRunLogic 里的纯 Swift，不碰界面、不开 Mac 云机。
# 用法：CheinUI/Checks/story/check.sh [测试名过滤]。本机几组共用一把锁时，把跑测试的命令放进 STORY_TEST。
set -euo pipefail
logic="$(cd "$(dirname "$0")/../../Sources/L22StoryRun/StoryRunLogic" && pwd)"
if [ -n "${STORY_TEST:-}" ]; then exec $STORY_TEST "$logic" SRStoryTests; fi
exec swift test --package-path "$logic" --filter "${1:-SRStoryTests}"
