#!/usr/bin/env python3
"""Fails when a file uses a public type of a CheinUI module without importing that module.

Xcode reports this only after a full build ("cannot find type 'X' in scope"), and one such file hides every later error.
Reads CheinUI/Sources, CheinUI/Tests, App, Core, LiveActivityWidget and Tests/AppUnitTests as text; takes a few seconds.
Usage: check_module_imports.py [repo root]
"""
import collections
import glob
import os
import re
import sys

SOURCES = "CheinUI/Sources"
TESTS = "CheinUI/Tests"
OTHERS = ("App", "Core", "LiveActivityWidget", "Tests/AppUnitTests")
DECLARATION = re.compile(
    r"^\s*(?:@[A-Za-z]+(?:\([^)]*\))?\s+)*(?:(public|package|open)\s+)?(?:final\s+|indirect\s+|nonisolated\s+)*"
    r"(?:struct|class|enum|actor|protocol|typealias)\s+([A-Z][A-Za-z0-9_]*)", re.M)
IMPORT = re.compile(
    r"^\s*(?:@[a-zA-Z_]+\s+)*(?:public\s+)?import\s+(?:(?:struct|class|enum|protocol|func)\s+)?([A-Za-z0-9_]+)", re.M)
REEXPORT = re.compile(r"@_exported\s+import\s+([A-Za-z0-9_]+)")
WORD = re.compile(r"(?<![.\w])([A-Z][A-Za-z0-9_]+)\b")
# Shorter names are mostly SwiftUI's or generic parameters; our public names carry a prefix.
SHORTEST = 8


def strip(source):
    """Source without comments and string contents."""
    source = re.sub(r'"""(?:.|\n)*?"""', '""', source)
    source = re.sub(r"/\*(?:.|\n)*?\*/", "", source)
    source = re.sub(r"//[^\n]*", "", source)
    return re.sub(r'"(?:\\.|[^"\\\n])*"', '""', source)


def missing_imports(sources):
    """{path: source} -> {path: sorted ["Type (Module)"]}. A CheinUI path is CheinUI/Sources/<Module>/..."""
    text = {path: strip(source) for path, source in sources.items()}
    # A test target counts as a module of its own: its types reach only its own files.
    module = {path: path.split("/")[2] if path.startswith((SOURCES + "/", TESTS + "/")) else None for path in text}
    public, own, outside, reexports = (collections.defaultdict(set) for _ in range(4))
    for path, source in text.items():
        for access, name in DECLARATION.findall(source):
            own[module[path]].add(name)
            if path.startswith(SOURCES + "/") and access in ("public", "open"):
                public[name].add(module[path])
        if module[path]:
            reexports[module[path]].update(REEXPORT.findall(source))
    found = {}
    for path, source in text.items():
        imported = set(IMPORT.findall(source))
        for name in list(imported):
            imported |= reexports.get(name, set())
        hits = set()
        for name in set(WORD.findall(source)):
            modules = public.get(name)
            if not modules or len(name) < SHORTEST or name in own[module[path]] or modules & imported:
                continue
            if re.search(r"<[^>]*\b" + name + r"\s*:", source):  # a generic parameter with that name
                continue
            hits.add(f"{name} ({' or '.join(sorted(modules))})")
        if hits:
            found[path] = sorted(hits)
    return found


def main(root):
    os.chdir(root)
    paths = [p for d in (SOURCES, TESTS) + OTHERS for p in glob.glob(d + "/**/*.swift", recursive=True)]
    if not paths:
        sys.exit("no Swift files found: run this from the repo root")
    sources = {}
    for path in paths:
        with open(path, encoding="utf-8") as handle:
            sources[path] = handle.read()
    found = missing_imports(sources)
    for path in sorted(found):
        print(f"{path}: error: used without importing the module: {', '.join(found[path])}")
    print(f"{len(paths)} files, {len(found)} with a missing import")
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1] if len(sys.argv) > 1 else "."))
