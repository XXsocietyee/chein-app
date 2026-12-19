#!/usr/bin/env python3
"""Run Tests/ContractChecks with unittest and fail when failures + errors exceed the ratchet.

Usage: contract_ratchet.py MAX [--list PATH]
Lower MAX whenever the real count drops; never raise it to absorb a new failure.
"""
import argparse
import io
import os
import sys
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("max", type=int)
    parser.add_argument("--list", help="write the failing test ids here, one per line")
    args = parser.parse_args()

    os.chdir(ROOT)
    suite = unittest.defaultTestLoader.discover(os.path.join(ROOT, "Tests", "ContractChecks"))
    stream = io.StringIO()
    result = unittest.TextTestRunner(stream=stream, verbosity=0).run(suite)
    failing = sorted({str(test) for test, _ in result.failures + result.errors})
    count = len(result.failures) + len(result.errors)

    if args.list:
        with open(args.list, "w", encoding="utf-8") as handle:
            handle.write("\n".join(failing) + "\n")
    summary = (f"contract checks: ran {result.testsRun}, failures {len(result.failures)}, "
               f"errors {len(result.errors)}, skipped {len(result.skipped)}; "
               f"failing {count} vs ratchet {args.max}")
    print(summary)
    step_summary = os.environ.get("GITHUB_STEP_SUMMARY")
    if step_summary:
        with open(step_summary, "a", encoding="utf-8") as handle:
            handle.write(f"### Contract-check ratchet\n\n{summary}\n")
    if count > args.max:
        print(stream.getvalue()[-20000:])
        print(f"FAIL: {count} failing contract checks is above the ratchet {args.max}.", file=sys.stderr)
        return 1
    if count < args.max:
        print(f"Ratchet can drop: lower it from {args.max} to {count} in .github/workflows/contract-ratchet.yml.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
