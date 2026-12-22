#!/usr/bin/env python3
"""check_plain_async_image.py — a CheinUI picture must say what it shows when it does not load.

Rejects a plain `AsyncImage(` or `CheinAsyncImage(` in Swift files under the given paths unless the call reads the failure itself
(`.failure` or `phase.error`). Use `CheinRemotePicture` (CheinAssets), which keeps the frame's size and shows a stand-in
while loading, when the load fails and when there is no address.

  python3 check_plain_async_image.py CheinUI/Sources

Escape hatch: `// async-image-ok: <reason>` on the line or the line above. Exit codes: 0 ok, 1 found, 2 usage.
"""
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from check_default_styling import call_and_chain, strip_code  # noqa: E402

OPEN = re.compile(r"(?<![\w])(?:Chein)?AsyncImage\s*(?=\()")
HANDLES_FAILURE = re.compile(r"\.failure\b|\.error\b")
EXEMPT = "async-image-ok:"
# The shared component is where the states are handled.
SHARED = "CheinAssets/CheinRemotePicture.swift"


def findings(text):
    code, lines = strip_code(text), text.split("\n")
    for match in OPEN.finditer(code):
        body, _ = call_and_chain(code, match.end())
        line = code.count("\n", 0, match.start()) + 1
        if HANDLES_FAILURE.search(body) or any(EXEMPT in row for row in lines[max(0, line - 2):line]):
            continue
        yield line


def main(paths):
    if not paths:
        print(__doc__)
        return 2
    found, scanned = [], 0
    for path in paths:
        files = [path] if os.path.isfile(path) else [os.path.join(d, f) for d, _, fs in os.walk(path) for f in fs]
        for name in sorted(files):
            if not name.endswith(".swift") or name.replace(os.sep, "/").endswith(SHARED):
                continue
            scanned += 1
            with open(name, encoding="utf-8") as handle:
                found += [f"{name}:{line}" for line in findings(handle.read())]
    if not scanned:
        print("no Swift files found")
        return 2
    for hit in found:
        print(f"{hit}: plain image load without a failure state; use CheinRemotePicture")
    print(f"files scanned: {scanned}  plain AsyncImage: {len(found)}  {'FAIL' if found else 'PASS'}")
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
