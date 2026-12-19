#!/usr/bin/env python3
"""Forbidden production host gate: no tracked text file may contain the production DB host IPv4.

Port of the backend repository's ``ci/forbidden_hosts_gate.py``. This repository is public, so:
  * scan every file listed by ``git ls-files`` (files with a NUL byte in the first 8 KiB are binary
    and skipped);
  * find every IPv4 literal, canonicalise it (drop leading zeros) and hash it with SHA-256;
  * fail when a digest is on the deny-list (``tools/forbidden_hosts.py`` built-in digests plus
    ``QUESTIFY_EXTRA_FORBIDDEN_HOSTS``).
The gate holds no plain-text address and only prints file:line plus a digest prefix.

Git history still contains the address; this gate only protects the current tree. The real
mitigation is keeping the production database off the public internet.

Usage:
  python3 tools/forbidden_hosts_gate.py [repo-root]
  python3 -m unittest tools.tests.test_forbidden_hosts_gate
"""
from __future__ import annotations

import re
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import forbidden_hosts  # noqa: E402

# Not directly after a digit or ".digit", so version strings like 1.2.3.4.5 do not yield a slice.
IPV4 = re.compile(rb"(?<![0-9.])((?:[0-9]{1,3}\.){3}[0-9]{1,3})(?![0-9]|\.[0-9])")
BINARY_SNIFF_BYTES = 8192


def canonical_ipv4(raw: bytes) -> str | None:
    octets = raw.decode("ascii").split(".")
    if any(int(o) > 255 for o in octets):
        return None
    return ".".join(str(int(o)) for o in octets)


def tracked_files(root: Path) -> list[str]:
    out = subprocess.run(["git", "ls-files", "-z"], cwd=root, check=True, capture_output=True).stdout
    return [p for p in out.decode("utf-8", "surrogateescape").split("\0") if p]


def scan(root: Path, hashes: frozenset[str]) -> list[tuple[str, int, str]]:
    hits = []
    for rel in tracked_files(root):
        path = root / rel
        if not path.is_file() or path.is_symlink():
            continue
        data = path.read_bytes()
        if b"\0" in data[:BINARY_SNIFF_BYTES]:
            continue
        for match in IPV4.finditer(data):
            address = canonical_ipv4(match.group(1))
            if address is None:
                continue
            digest = forbidden_hosts.sha256_hex(address)
            if digest in hashes:
                hits.append((rel, data.count(b"\n", 0, match.start()) + 1, digest))
    return hits


def main(argv=None) -> int:
    argv = sys.argv[1:] if argv is None else argv
    root = Path(argv[0]) if argv else Path(__file__).resolve().parents[1]
    hits = scan(root, forbidden_hosts.digests())
    if not hits:
        print("forbidden host gate: PASS (no tracked IPv4 literal matches the deny-list)")
        return 0
    print("forbidden host gate: FAIL - production host address found (public repository):")
    for rel, line, digest in hits:
        print(f"  {rel}:{line}  sha256:{digest[:12]}...")
    print("  Fix: write 'the production DB host (digest in tools/forbidden_hosts.py)' in docs; "
          "compare by digest in code (ForbiddenProductionHost / forbidden_hosts.py).")
    return 1


if __name__ == "__main__":
    sys.exit(main())
