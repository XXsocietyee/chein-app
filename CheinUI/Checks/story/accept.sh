#!/usr/bin/env bash
# 本组验收，一条命令：先跑 check.sh（纯 Swift 测试），再跑静态检查。逐条打印「编号 · 条目 · 过 / 没过 / 未验 · 原因」。
# 有「没过」返回 1；加 --strict 时，还有「未验」返回 2（交付前用）。约一分钟内出结果，测试超过 ACCEPT_TIMEOUT 秒（默认 300）算没过。
set -uo pipefail
here="$(cd "$(dirname "$0")" && pwd)"; strict=0; [ "${1:-}" = "--strict" ] && strict=1
log="$(mktemp "${TMPDIR:-/tmp}/story.XXXXXX")"; out="$(mktemp "${TMPDIR:-/tmp}/story.XXXXXX")"; trap 'rm -f "$log" "$out"' EXIT
t() { if command -v timeout >/dev/null; then timeout "${ACCEPT_TIMEOUT:-300}" "$@"; else "$@"; fi; }

if ! command -v swift >/dev/null; then echo "T01 · check.sh 纯 Swift 测试 · 未验 · 未跑：这台机器没有 swift" | tee -a "$out"
elif t bash "$here/check.sh" >"$log" 2>&1; then
  n="$(grep -oE 'Executed [0-9]+ tests?' "$log" | grep -oE '[0-9]+' | sort -n | tail -1)"
  if [ "${n:-0}" -gt 0 ]; then echo "T01 · check.sh 纯 Swift 测试 · 过 · $n 个测试，0 失败"; else echo "T01 · check.sh 纯 Swift 测试 · 未验 · 退出码 0，但一个测试都没跑"; fi | tee -a "$out"
else code=$?; echo "T01 · check.sh 纯 Swift 测试 · 没过 · 退出码 $code：$(grep -E 'error:|只能 import' "$log" | head -3 | tr '\n' ' ')" | tee -a "$out"; tail -40 "$log" >&2; fi

if PYTHONDONTWRITEBYTECODE=1 python3 "$here/accept_static.py" >"$log" 2>&1; then cat "$log" | tee -a "$out"
else cat "$log" | tee -a "$out"; grep -q ' · 没过 · ' "$log" || echo "S99 · 静态检查脚本 · 没过 · 脚本自己出错了" | tee -a "$out"; fi

no="$(grep -c ' · 没过 · ' "$out")"; un="$(grep -c ' · 未验 · ' "$out")"; ok="$(grep -c ' · 过 · ' "$out")"
echo "合计：过 $ok，没过 $no，未验 $un。人来验的条目见 ACCEPT.md。"
[ "$no" -gt 0 ] && exit 1; [ $strict = 1 ] && [ "$un" -gt 0 ] && exit 2; exit 0
