#!/usr/bin/env python3
"""Check that the 4 shared shard schemes cover every QuestifyAppUnitTests class.

Xcode Cloud ("PR tests") and .github/workflows/ios-tests-hosted.yml run the unit
tests as four schemes, QuestifyAppUnitTests-Shard01...04. Each scheme points at
a test plan that *skips* the classes of the other shards, so a class runs in
every shard whose plan does not list it.

Fails (exit 1) when:
  * a shard scheme or its test plan is missing, not shared (xcshareddata), or
    does not test the QuestifyAppUnitTests target;
  * a Swift file under Tests/AppUnitTests that declares an XCTest class is not
    in Questify.xcodeproj (so no scheme can run it);
  * an XCTest class (direct XCTestCase subclass or a subclass of an in-tree
    test base) is skipped by all 4 plans, i.e. it runs in no shard.

Warns (exit 0, or 1 with --strict) when a class runs in more than one shard
(plans are stale: rerun `python3 tools/generate_project.py`, keep only the
xctestplan changes) or a plan skips a class that no longer exists.

Reads files only; needs no Xcode.
"""
import argparse
import json
import pathlib
import re
import sys
import xml.etree.ElementTree as ET

ROOT = pathlib.Path(__file__).resolve().parents[1]
PROJECT = ROOT / 'Questify.xcodeproj'
SHARED = PROJECT / 'xcshareddata'
SHARDS = [f'Shard{i:02d}' for i in range(1, 5)]
TARGET = 'QuestifyAppUnitTests'

# Independent of tools/generate_project.py on purpose: a generator bug must not
# hide itself. Comments are stripped so a commented-out class does not count.
CLASS_DECL = re.compile(
    r'(?m)^[ \t]*(?:@\w+(?:\([^)\n]*\))?\s+)*'
    r'(?:(?:public|internal|fileprivate|private|final|open|nonisolated)\s+)*'
    r'class\s+([A-Za-z_]\w*)\s*(?:<[^>{\n]*>)?\s*:\s*([A-Za-z_][\w.]*)'
)
BLOCK_COMMENT = re.compile(r'/\*.*?\*/', re.S)
LINE_COMMENT = re.compile(r'//[^\n]*')


def strip_comments(text):
    return LINE_COMMENT.sub('', BLOCK_COMMENT.sub('', text))


def test_classes(root=ROOT):
    """Return {class name: file path} for every XCTest class in the app-unit tree."""
    declared = {}  # name -> (base, path)
    for path in sorted((root / 'Tests/AppUnitTests').rglob('*.swift')):
        for name, base in CLASS_DECL.findall(strip_comments(path.read_text(encoding='utf-8'))):
            declared.setdefault(name, (base.split('.')[-1], path))
    tests = {}
    grew = True
    while grew:
        grew = False
        for name, (base, path) in declared.items():
            if name not in tests and (base == 'XCTestCase' or base in tests):
                tests[name] = path
                grew = True
    return tests


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.split('\n\n')[0])
    parser.add_argument('--strict', action='store_true', help='also fail on duplicates and stale skips')
    args = parser.parse_args(argv)
    errors, warnings = [], []

    skipped = {}
    for label in SHARDS:
        scheme_path = SHARED / 'xcschemes' / f'{TARGET}-{label}.xcscheme'
        plan_name = f'{TARGET}-{label}.xctestplan'
        plan_path = SHARED / 'xctestplans' / plan_name
        if not scheme_path.is_file():
            errors.append(f'{scheme_path.relative_to(ROOT)} missing (schemes must be shared in xcshareddata)')
            continue
        refs = [node.get('reference', '') for node in ET.parse(scheme_path).findall('TestAction/TestPlans/TestPlanReference')]
        if not any(ref.endswith('/xcshareddata/xctestplans/' + plan_name) for ref in refs):
            errors.append(f'{scheme_path.name} does not reference {plan_name}')
        if not plan_path.is_file():
            errors.append(f'{plan_path.relative_to(ROOT)} missing')
            continue
        targets = json.loads(plan_path.read_text(encoding='utf-8')).get('testTargets', [])
        unit = [t for t in targets if t.get('target', {}).get('name') == TARGET]
        if len(unit) != 1:
            errors.append(f'{plan_name} must test {TARGET} exactly once')
            continue
        if unit[0].get('selectedTests'):
            errors.append(f'{plan_name} uses selectedTests; shards must use skippedTests so new classes are never dropped')
        skipped[label] = {entry.split('/')[0] for entry in unit[0].get('skippedTests', [])}

    tests = test_classes()
    if not tests:
        errors.append('no XCTest classes found under Tests/AppUnitTests')
    pbxproj = (PROJECT / 'project.pbxproj').read_text(encoding='utf-8')
    for path in sorted(set(tests.values())):
        relative = path.relative_to(ROOT).as_posix()
        if f'"path" = "{relative}"' not in pbxproj and f'path = {relative};' not in pbxproj and f'path = "{relative}";' not in pbxproj:
            errors.append(f'{relative}: not in Questify.xcodeproj, so it is in no shard (run tools/generate_project.py)')

    counts = [0] * len(SHARDS)
    if len(skipped) == len(SHARDS):
        for name, path in sorted(tests.items()):
            runs = [label for label in SHARDS if name not in skipped[label]]
            for label in runs:
                counts[SHARDS.index(label)] += 1
            relative = path.relative_to(ROOT).as_posix()
            if not runs:
                errors.append(f'{relative}: {name} is skipped by all 4 shard plans, so it never runs')
            elif len(runs) > 1:
                warnings.append(f'{relative}: {name} runs in {len(runs)} shards ({", ".join(runs)}); plans are stale')
        for label in SHARDS:
            for name in sorted(skipped[label] - set(tests)):
                warnings.append(f'{TARGET}-{label}.xctestplan skips {name}, which is not an XCTest class here')

    for line in warnings:
        print('warning: ' + line)
    for line in errors:
        print('error: ' + line)
    print(f'check_test_shards: {len(tests)} classes in {len(set(tests.values()))} files; '
          f'per shard {", ".join(map(str, counts))}; {len(errors)} errors, {len(warnings)} warnings')
    return 1 if errors or (args.strict and warnings) else 0


if __name__ == '__main__':
    sys.exit(main())
