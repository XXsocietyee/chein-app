#!/usr/bin/env bash
# 题目源码的静态检查。每条报「不过 规则 文件:行 原文」，有一条就返回 1。
#   scan.sh                       查现在这份源码，再查 HEAD 比集成分支多改了哪些文件
#   scan.sh --branch origin/dice/a5-9   只查那个分支改了哪些文件（自己的目录以 briefs/ 里写的为准）
#   scan.sh --self-test           拿故意犯错的样本证明每条规则都抓得到
exec node "$(cd "$(dirname "$0")" && pwd)/node/AcceptState/scan.mjs" "$@"
