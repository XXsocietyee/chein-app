#!/usr/bin/env python3
"""Earnings pages: a return reads over what is shown; ledger pages never add a row twice."""
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
SOURCE = (ROOT / "CheinUI/Sources/L17Topics/Earnings.swift").read_text(encoding="utf-8")


def main() -> int:
    failures = []
    returns = re.findall(r"\.task \{ if liveValue != nil \{ await refresh\(\) \} else \{ await reload\(\) \} \}", SOURCE)
    if len(returns) != 2:
        failures.append("earnings and earnings-analysis must read over shown values when they appear again")
    if re.search(r"^\s*\.task \{ await reload\(\) \}", SOURCE, re.M):
        failures.append("a bare reload on appear blanks shown earnings")
    if "seen.insert(row.id).inserted" not in SOURCE or "liveRows += added" not in SOURCE:
        failures.append("income-detail must not append rows it already shows")
    if "liveRows += rows" in SOURCE:
        failures.append("income-detail appends a page without removing repeated rows")
    if "!(page > 1 && !rows.isEmpty && added.isEmpty)" not in SOURCE:
        failures.append("a later page with nothing new must end the list")
    for failure in failures:
        print("FAIL:", failure)
    if failures:
        return 1
    print("OK")
    return 0


if __name__ == "__main__":
    sys.exit(main())
