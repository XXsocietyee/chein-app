#!/usr/bin/env python3
"""Sample-data gate: no hard-coded demo people, avatars, contact details or sample sets in Release code.

Scans the same Release Swift projection as tools/check_release_excludes.py (Questify app target
with Release exclusions, Core/, CheinUI/Sources/, LiveActivityWidget/; DEBUG and TEST unset;
comments dropped). Also skipped: `#Preview { ... }` bodies, `PreviewProvider` types, and CheinHost/.

Families (string literals only, except `container`):
  name     placeholder personas: 张三/李四/王五, John/Jane Doe, 测试用户, Demo User, ...
  avatar   stock or placeholder image hosts: pravatar, randomuser, picsum, placehold, unsplash, ...
  phone    China mobile numbers (plain or masked 138****0000) and US 555-01xx numbers,
           except the published support line in OFFICIAL_NUMBERS
  email    addresses at example.com / test.com / demo.com, or demo@ / test@
  lorem    lorem ipsum filler
  container  Release-visible `static let|var` sample sets in a `*Fixtures`/`*Sample(s)`/`*Demo`/`*Mock`
           type or in a file whose name says Fixture/Sample/Demo/Mock

Findings already present when this gate landed are counted in tools/release_sample_data_baseline.json
(file -> family -> count). The gate fails when any count rises or a new file/family appears, and
reports counts that fell so the baseline can be lowered (`--write` rewrites it). It never lets a
finding in the avatar, name or lorem families into the baseline: those fail outright.
A line can opt out with a trailing `// release-sample-ok: <reason>` comment (the reason is required).

Exit 0 on PASS, 1 on any new finding.
"""
from __future__ import annotations

import argparse
import json
import re
import sys
from collections import defaultdict
from pathlib import Path

TOOLS_DIR = Path(__file__).resolve().parent
ROOT = TOOLS_DIR.parent
sys.path.insert(0, str(TOOLS_DIR))

from check_release_excludes import DEBUG_ONLY_RESOURCE_FOLDERS, release_active, release_swift_sources  # noqa: E402

BASELINE = ROOT / "tools/release_sample_data_baseline.json"

# The operator's published customer-service line (Settings > About, legal copy). Not demo data.
OFFICIAL_NUMBERS = {"15229020419"}

STRING_RE = re.compile(r'"((?:\\.|[^"\\])*)"')
FAMILIES = {
    "name": re.compile(
        r"张三|李四|王五|赵六|测试用户|测试账号|演示账号|演示用户|示例用户|"
        r"\b(?:John|Jane) Doe\b|\b(?:Demo|Test|Sample|Fake) (?:User|Player|Member)\b"),
    "avatar": re.compile(
        r"pravatar\.cc|randomuser\.me|picsum\.photos|placehold\.(?:co|it)|placeholder\.com|"
        r"unsplash\.com|ui-avatars\.com|dummyimage\.com|robohash\.org|dicebear\.com|"
        r"thispersondoesnotexist|loremflickr|placekitten|fakeimg\.pl", re.I),
    "phone": re.compile(
        r"(?<![\w.])(?:\+?86[ -]?)?(1[3-9]\d[ -]?\d{4}[ -]?\d{4})(?!\w)|"
        r"(?<!\d)1[3-9]\d\*{4}\d{4}(?!\d)|555-01\d\d|\(555\)"),
    "email": re.compile(r"[\w.+-]+@(?:example\.(?:com|org|net)|test\.com|demo\.com)\b|\b(?:demo|test)@", re.I),
    "lorem": re.compile(r"lorem ipsum|dolor sit amet", re.I),
}
HARD_FAIL = {"name", "avatar", "lorem"}
SAMPLE_WORD = re.compile(r"Fixture|Sample|Demo|Mock", re.I)
SAMPLE_TYPE_RE = re.compile(r"\b(?:enum|struct|class|extension)\s+(\w*(?:Fixtures?|Samples?|Demo|Mocks?)\w*)\b")
# A non-empty collection literal (`= []` and `= [:]` are not sample data).
STATIC_SET_RE = re.compile(r"\bstatic\s+(?:let|var)\s+\w+\s*(?::\s*\[[^\]]+\])?\s*=\s*\[(?!\s*:?\s*\])")
OPT_OUT_RE = re.compile(r"//\s*release-sample-ok:\s*\S")
PREVIEW_START_RE = re.compile(r"^#Preview\b|\bstruct\s+\w+\s*:\s*PreviewProvider\b")


def _strip_previews(active):
    """Drop `#Preview` bodies and PreviewProvider types (brace-matched on comment-free code)."""
    out, depth, skipping, opened = [], 0, False, False
    for number, code, raw in active:
        if not skipping and PREVIEW_START_RE.search(code):
            skipping, depth, opened = True, 0, False
        if skipping:
            body = STRING_RE.sub('""', code)
            depth += body.count("{") - body.count("}")
            opened = opened or "{" in body
            if opened and depth <= 0:
                skipping = False
            continue
        out.append((number, code, raw))
    return out


def scan_text(rel: str, text: str):
    """Yield (family, line, match) for one file's Release-visible, non-preview code."""
    active, _errors = release_active(text)
    active = _strip_previews(active)
    file_is_sample = bool(SAMPLE_WORD.search(Path(rel).stem))
    in_sample_type = 0
    sample_depth = 0
    for number, code, raw in active:
        if OPT_OUT_RE.search(raw):
            continue
        literals = STRING_RE.findall(code)
        for family, pattern in FAMILIES.items():
            for literal in literals:
                for match in pattern.finditer(literal):
                    hit = match.group(0)
                    if family == "phone" and re.sub(r"\D", "", hit)[-11:] in OFFICIAL_NUMBERS:
                        continue
                    yield family, number, hit
        bare = STRING_RE.sub('""', code)
        if SAMPLE_TYPE_RE.search(bare) and "{" in bare:
            in_sample_type, sample_depth = 1, 0
        if in_sample_type:
            sample_depth += bare.count("{") - bare.count("}")
        if (file_is_sample or in_sample_type) and STATIC_SET_RE.search(bare):
            yield "container", number, bare.strip()[:80]
        if in_sample_type and sample_depth <= 0:
            in_sample_type = 0


def scan(root: Path = ROOT):
    counts: dict[str, dict[str, int]] = defaultdict(lambda: defaultdict(int))
    examples: dict[tuple[str, str], list[str]] = defaultdict(list)
    sources, _ = release_swift_sources(root)
    for rel in sources:
        if rel.startswith("CheinHost/"):
            continue
        path = root / rel
        if not path.is_file():
            continue
        for family, number, hit in scan_text(rel, path.read_text(encoding="utf-8", errors="replace")):
            counts[rel][family] += 1
            if len(examples[(rel, family)]) < 3:
                examples[(rel, family)].append(f"{rel}:{number}: {hit}")
    return {k: dict(v) for k, v in counts.items()}, examples


def load_baseline(path: Path) -> dict:
    if not path.exists():
        return {}
    return json.loads(path.read_text(encoding="utf-8")).get("files", {})


def write_baseline(path: Path, counts: dict) -> None:
    keep = {rel: {f: n for f, n in sorted(fam.items()) if f not in HARD_FAIL}
            for rel, fam in sorted(counts.items())}
    keep = {rel: fam for rel, fam in keep.items() if fam}
    payload = {
        "_comment": "Hard-coded sample data in Release code when tools/check_release_sample_data.py landed. "
                    "Counts may only go down. Move the data behind #if DEBUG, #Preview or CheinHost, or "
                    "feed it from the service, then run the tool with --write.",
        "files": keep,
    }
    path.write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def compare(counts: dict, baseline: dict, examples) -> tuple[list[str], list[str]]:
    failures, lowered = [], []
    for rel, families in sorted(counts.items()):
        for family, n in sorted(families.items()):
            allowed = 0 if family in HARD_FAIL else baseline.get(rel, {}).get(family, 0)
            if n > allowed:
                failures.append(f"{rel}: {n} {family} finding(s), baseline allows {allowed}")
                failures.extend("    " + e for e in examples[(rel, family)])
    for rel, families in sorted(baseline.items()):
        for family, allowed in sorted(families.items()):
            n = counts.get(rel, {}).get(family, 0)
            if n < allowed:
                lowered.append(f"{rel}: {family} {allowed} -> {n}")
    return failures, lowered


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n", 1)[0])
    parser.add_argument("--root", type=Path, default=ROOT)
    parser.add_argument("--baseline", type=Path, default=BASELINE)
    parser.add_argument("--write", action="store_true", help="rewrite the baseline from the current tree")
    args = parser.parse_args(argv)

    counts, examples = scan(args.root)
    # Sample stories (city play, owner 12-22) are bundled resources, not Swift: they must stay Debug only.
    _, excluded = release_swift_sources(args.root)
    resource_failures = [f"{folder}: sample stories would ship in Release (not in the Release EXCLUDED_SOURCE_FILE_NAMES)"
                         for folder in DEBUG_ONLY_RESOURCE_FOLDERS
                         if any((args.root / folder).glob("*")) and Path(folder).name not in excluded]
    if args.write:
        write_baseline(args.baseline, counts)
    baseline = load_baseline(args.baseline)
    failures, lowered = compare(counts, baseline, examples)
    failures = resource_failures + failures
    total = sum(sum(f.values()) for f in counts.values())
    if failures:
        print("FAIL release sample data (new hard-coded demo data in Release code):")
        for item in failures:
            print("  -", item)
        print("Move it behind #if DEBUG, into a #Preview or CheinHost, or load it from the service.")
        return 1
    if lowered:
        print("Baseline can be lowered (run with --write):")
        for item in lowered:
            print("  -", item)
    print(f"PASS release sample data: {total} known finding(s) in {len(counts)} file(s), none new")
    return 0


if __name__ == "__main__":
    sys.exit(main())
