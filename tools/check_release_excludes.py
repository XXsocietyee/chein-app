#!/usr/bin/env python3
"""Release-exclusion gate: DEBUG fixtures, test-host switches and CheinHost-only code stay out of Release.

Two modes.

Source mode (default, Linux, no build). Projects every Swift file a Release build of the
Questify app compiles, with DEBUG and TEST unset and the Release EXCLUDED_SOURCE_FILE_NAMES
applied:
  * the Questify app target's own Sources phase (Questify.xcodeproj),
  * the QuestifyCore package (Core/),
  * the CheinUI package (CheinUI/Sources/) that the app links,
  * the Live Activity widget extension (LiveActivityWidget/).
It fails when a forbidden token survives in that projection (comments dropped, string literals
kept), when a Resources/DebugFixtures file is not on the Release exclusion list, when a CheinHost
file is part of the Questify project, or when a CheinUI package target bundles a fixture.

Product mode (`--product <path>` one or more times; macOS CI after a Release build). Walks a built
.app / .appex / .xcarchive / extracted .ipa and fails when a debug fixture file is bundled or when
a forbidden token is present in any file of the product, binaries included.

Exit 0 on PASS, 1 on any finding.
"""
from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

TOOLS_DIR = Path(__file__).resolve().parent
ROOT = TOOLS_DIR.parent
sys.path.insert(0, str(TOOLS_DIR))

import check_design_fixture_release_exclusion as exclusion  # noqa: E402
from check_release_preflight import release_projection_no_debug_no_test  # noqa: E402

# Tokens that must not exist in Release-compiled Swift or in a Release build product.
FORBIDDEN_TOKENS = (
    "gameplay-fixture-1220",
    "--fixture-world",
    "--e2e-test-host",
    "--design-fixture",
    "--debug-use-production",
    "E2ETestHostOverride",
    "E2ETestHostTransport",
    "DesignFixtureRegistry",
    "DesignFixtureReleaseExclusionAudit",
    "CheinHostApp",
    "CheinHost.xcodeproj",
    "DebugFixtures/",
)
# Identifier-shaped tokens are matched on word boundaries; the rest as plain substrings.
_IDENT = re.compile(r"^[A-Za-z_][A-Za-z0-9_]*$")

# Bundled-file names that must not appear in a Release product.
FORBIDDEN_FILE_PATTERNS = (
    re.compile(r"^gameplay-fixture-.*\.json$"),
    re.compile(r"^DebugFixtures$"),
    re.compile(r"^CheinHost(App)?(\..*)?$"),
    re.compile(r"^.*DesignFixture.*$"),
    # City play sample stories (Debug only, owner 12-22).
    re.compile(r"^StudioStories$"),
)

# Resource folders bundled only in Debug: each must be on the Release exclusion list (tools/generate_project.py
# debug_only_resource_folders). tools/check_release_sample_data.py checks the same folders.
DEBUG_ONLY_RESOURCE_FOLDERS = ("Resources/StudioStories",)

RELEASE_SWIFT_DIRS = ("Core", "CheinUI/Sources", "LiveActivityWidget")


def _token_patterns():
    out = []
    for token in FORBIDDEN_TOKENS:
        if _IDENT.match(token):
            out.append((token, re.compile(r"(?<![A-Za-z0-9_])" + re.escape(token) + r"(?![A-Za-z0-9_])")))
        else:
            out.append((token, re.compile(re.escape(token))))
    return out


TOKEN_PATTERNS = _token_patterns()


def release_swift_sources(root: Path) -> tuple[list[str], set[str]]:
    """Relative paths of every Swift file in a Release build, and the Release exclusion names."""
    project = exclusion.parse_project((root / "Questify.xcodeproj/project.pbxproj").read_text(encoding="utf-8"))
    objects, target = exclusion.app_target(project)
    settings = exclusion.configuration(objects, target, "Release").get("buildSettings", {})
    excluded = set(exclusion.exclusion_tokens(settings.get("EXCLUDED_SOURCE_FILE_NAMES", "")))
    paths = {rel for rel in exclusion.app_swift_sources(objects, target) if Path(rel).name not in excluded}
    for folder in RELEASE_SWIFT_DIRS:
        base = root / folder
        if base.is_dir():
            paths.update(str(p.relative_to(root)) for p in base.rglob("*.swift"))
    return sorted(paths), excluded


def release_active(text: str):
    return release_projection_no_debug_no_test(text)


def check_sources(root: Path = ROOT) -> list[str]:
    failures: list[str] = []
    sources, excluded = release_swift_sources(root)

    for rel in sources:
        path = root / rel
        if not path.is_file():
            failures.append(f"{rel}: listed as a Release source but missing")
            continue
        if rel.startswith("CheinHost/"):
            failures.append(f"{rel}: CheinHost source compiled into the Questify app")
            continue
        active, errors = release_active(path.read_text(encoding="utf-8", errors="replace"))
        failures.extend(f"{rel}: preprocessor error: {e}" for e in errors)
        for number, code, _raw in active:
            for token, pattern in TOKEN_PATTERNS:
                if pattern.search(code):
                    failures.append(f"{rel}:{number}: {token!r} is reachable in a Release build")

    # Debug fixture resources: every one must be on the Release exclusion list.
    for fixture in sorted((root / "Resources/DebugFixtures").glob("*")):
        if fixture.is_file() and fixture.name not in excluded:
            failures.append(f"Resources/DebugFixtures/{fixture.name} is not in the Questify Release EXCLUDED_SOURCE_FILE_NAMES")

    for folder in DEBUG_ONLY_RESOURCE_FOLDERS:
        if (root / folder).is_dir() and Path(folder).name not in excluded:
            failures.append(f"{folder} is Debug only but not in the Questify Release EXCLUDED_SOURCE_FILE_NAMES")

    # CheinHost is its own project; none of its files may be referenced by Questify.xcodeproj.
    pbx = (root / "Questify.xcodeproj/project.pbxproj").read_text(encoding="utf-8")
    if re.search(r'"path" = "CheinHost/', pbx) or re.search(r"\bpath = CheinHost/", pbx):
        failures.append("Questify.xcodeproj references a CheinHost/ file")

    # CheinUI package resources must not bundle fixtures (SwiftPM has no Debug-only resources).
    package = root / "CheinUI/Package.swift"
    if package.is_file():
        for match in re.finditer(r"\.(?:copy|process)\(\"([^\"]+)\"\)", package.read_text(encoding="utf-8")):
            if re.search(r"fixture", match.group(1), re.I):
                failures.append(f"CheinUI/Package.swift bundles {match.group(1)!r} as a resource in every configuration")
    for found in (root / "CheinUI/Sources").rglob("gameplay-fixture-*.json") if (root / "CheinUI/Sources").is_dir() else ():
        failures.append(f"{found.relative_to(root)}: fixture inside a CheinUI package target would ship in Release")
    return failures



def check_product(product: Path) -> list[str]:
    failures: list[str] = []
    if not product.exists():
        return [f"{product}: build product not found"]
    byte_tokens = [(t, t.encode("utf-8")) for t in FORBIDDEN_TOKENS]
    files = [product] if product.is_file() else sorted(p for p in product.rglob("*"))
    for path in files:
        name = path.name
        rel = path.relative_to(product) if path != product else Path(name)
        if any(p.match(name) for p in FORBIDDEN_FILE_PATTERNS):
            failures.append(f"{product.name}/{rel}: debug-only file bundled in a Release product")
        if not path.is_file() or path.is_symlink():
            continue
        try:
            data = path.read_bytes()
        except OSError as exc:
            failures.append(f"{product.name}/{rel}: unreadable ({exc})")
            continue
        for token, raw in byte_tokens:
            if raw in data:
                failures.append(f"{product.name}/{rel}: contains {token!r}")
    return failures


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n", 1)[0])
    parser.add_argument("--root", type=Path, default=ROOT)
    parser.add_argument("--product", type=Path, action="append", default=[],
                        help="Release .app/.appex/.xcarchive/unzipped .ipa to scan (repeatable)")
    parser.add_argument("--skip-source", action="store_true", help="only scan --product paths")
    args = parser.parse_args(argv)

    failures: list[str] = []
    scanned = []
    if not args.skip_source:
        failures += check_sources(args.root)
        scanned.append("Release source projection")
    for product in args.product:
        failures += check_product(product)
        scanned.append(str(product))
    if not scanned:
        parser.error("nothing to check")
    if failures:
        print("FAIL release excludes:")
        for item in failures:
            print("  -", item)
        return 1
    print("PASS release excludes: no DEBUG fixture, test-host switch or CheinHost-only code in " + ", ".join(scanned))
    return 0


if __name__ == "__main__":
    sys.exit(main())
