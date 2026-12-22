#!/usr/bin/env python3
"""Production hosts that must never be contacted, stored only as SHA-256 digests.

This repository is public, so the production database host is never written here in plain text
(same scheme as the backend repository's ``ci/forbidden_hosts_gate.py``; Swift twin:
``ForbiddenProductionHost`` in ``Core/RegionalEndpointAllowlistAudit.swift``). Guards hash
candidates and compare digests instead of literals:

* ``is_forbidden_host(host)`` replaces ``host == <literal>`` / ``host in {<literal>, ...}``;
* ``contains_forbidden_host(text)`` replaces ``<literal> in text`` by hashing every
  IPv4-shaped substring of ``text``.

Extra hosts may be supplied via ``QUESTIFY_EXTRA_FORBIDDEN_HOSTS`` (comma separated). Tests use it
to plant a documentation-range (TEST-NET) address and drive the same digest path.
"""
from __future__ import annotations

import hashlib
import os

PRODUCTION_DB_HOST_SHA256 = "d8c695fe7dd5f6ffc048b72c96621f7e7d13d3ec23b76aab523514183e7474d9"
BUILT_IN_SHA256 = frozenset({PRODUCTION_DB_HOST_SHA256})
EXTRA_HOSTS_ENV = "QUESTIFY_EXTRA_FORBIDDEN_HOSTS"
REDACTED_LABEL = "the production DB host (digest in tools/forbidden_hosts.py)"
_DIGITS = "0123456789"


def sha256_hex(text: str) -> str:
    return hashlib.sha256(text.encode("utf-8")).hexdigest()


def digests(environ=None) -> frozenset[str]:
    environ = os.environ if environ is None else environ
    extra = {sha256_hex(entry.strip().lower())
             for entry in environ.get(EXTRA_HOSTS_ENV, "").split(",") if entry.strip()}
    return BUILT_IN_SHA256 | frozenset(extra)


def is_forbidden_host(host: str, environ=None) -> bool:
    """Exact comparison: true when ``host`` is a forbidden host."""
    return sha256_hex(host) in digests(environ)


def ipv4_shaped_substrings(text: str):
    """Yield every ``d{1,3}.d{1,3}.d{1,3}.d{1,3}`` substring (all starts, all octet widths)."""
    for start, char in enumerate(text):
        if char not in _DIGITS:
            continue
        frontier = [start]
        for octet in range(4):
            following = []
            for position in frontier:
                cursor = position
                while cursor < len(text) and cursor - position < 3 and text[cursor] in _DIGITS:
                    cursor += 1
                    if octet == 3:
                        following.append(cursor)
                    elif cursor < len(text) and text[cursor] == ".":
                        following.append(cursor + 1)
            frontier = following
        for end in frontier:
            yield text[start:end]


def contains_forbidden_host(text: str, environ=None) -> bool:
    """Substring comparison: true when any IPv4-shaped substring of ``text`` is a forbidden host."""
    hashes = digests(environ)
    return any(sha256_hex(candidate) in hashes for candidate in ipv4_shaped_substrings(text))
