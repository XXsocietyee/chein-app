#!/usr/bin/env python3
"""Fail when App/DesignSystem/CYMPTokens.generated.swift is stale against the mini-program tokens.

The mini-program `chengyinhub-xcx/style/tokens.wxss` (XXsocietyee/chengyin master) is the source of truth for the
app's design values (owner 12-11, docs/cloud-1209/mp-tokens.md). This check regenerates the Swift file in memory and
compares it with the committed one:

  python3 tools/check_mp_tokens.py                        # CI: against docs/design/mp-tokens.snapshot.wxss, or a
                                                          #     chengyin checkout found next to this repo / in
                                                          #     $CHENGYIN_DIR (the snapshot must then match it too)
  python3 tools/check_mp_tokens.py --tokens PATH          # against a given tokens.wxss
  python3 tools/check_mp_tokens.py --snapshot-only        # ignore any chengyin checkout

Fix a failure with `python3 tools/gen_mp_tokens.py --tokens <chengyin>/chengyinhub-xcx/style/tokens.wxss`, which
rewrites both the Swift file and the snapshot; then re-point any app value whose token changed.
"""
import argparse
import difflib
import os
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import gen_mp_tokens  # noqa: E402

ROOT = gen_mp_tokens.ROOT
RELATIVE = Path('chengyinhub-xcx/style/tokens.wxss')


def discover():
    candidates = []
    if os.environ.get('CHENGYIN_DIR'):
        candidates.append(Path(os.environ['CHENGYIN_DIR']) / RELATIVE)
    candidates.append(ROOT.parent / 'chengyin' / RELATIVE)
    for path in candidates:
        if path.is_file():
            return path
    return None


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('--tokens', type=Path, help='a tokens.wxss to check against')
    parser.add_argument('--snapshot-only', action='store_true', help='check only the committed snapshot')
    args = parser.parse_args(argv)

    failures = []
    output = gen_mp_tokens.OUTPUT
    snapshot = gen_mp_tokens.SNAPSHOT
    if not output.is_file():
        print(f'FAIL mp tokens: {output.relative_to(ROOT)} is missing; run tools/gen_mp_tokens.py')
        return 1
    if not snapshot.is_file():
        print(f'FAIL mp tokens: {snapshot.relative_to(ROOT)} is missing; run tools/gen_mp_tokens.py --tokens <tokens.wxss>')
        return 1

    committed = output.read_text(encoding='utf-8')
    snapshot_text = snapshot.read_text(encoding='utf-8')
    expected, tokens, _ = gen_mp_tokens.generate(snapshot_text)
    if expected != committed:
        diff = list(difflib.unified_diff(committed.splitlines(), expected.splitlines(),
                                         'committed', 'regenerated', lineterm='', n=0))
        failures.append(f'{output.relative_to(ROOT)} is stale against {snapshot.relative_to(ROOT)} '
                        f'({len(diff)} diff lines; first: {diff[2] if len(diff) > 2 else "?"})')

    source = None if args.snapshot_only else (args.tokens or discover())
    if args.tokens and not args.tokens.is_file():
        print(f'FAIL mp tokens: {args.tokens} not found')
        return 1
    if source is not None:
        live = source.read_text(encoding='utf-8')
        regenerated, live_tokens, _ = gen_mp_tokens.generate(live)
        if regenerated != committed:
            before = gen_mp_tokens.declarations(gen_mp_tokens.page_block(snapshot_text))
            after = gen_mp_tokens.declarations(gen_mp_tokens.page_block(live))
            changed = sorted(n for n in set(before) | set(after) if before.get(n) != after.get(n))
            sample = ', '.join(changed[:8]) + (' …' if len(changed) > 8 else '')
            failures.append(f'{output.relative_to(ROOT)} is stale against {source}: {len(changed)} token(s) changed '
                            f'({sample or "formatting only"})')

    if failures:
        for failure in failures:
            print(f'FAIL mp tokens: {failure}')
        print('Fix: python3 tools/gen_mp_tokens.py --tokens <chengyin>/chengyinhub-xcx/style/tokens.wxss')
        return 1
    where = f'snapshot + {source}' if source is not None else 'snapshot (no chengyin checkout)'
    print(f'PASS mp tokens: {len(tokens)} tokens, CYMPTokens.generated.swift matches {where}')
    return 0


if __name__ == '__main__':
    sys.exit(main())
