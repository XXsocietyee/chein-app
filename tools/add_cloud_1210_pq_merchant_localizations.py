#!/usr/bin/env python3
"""cloud-1210 lane pq-merchant: catalog keys for the second page-structure parity pass on the merchant pages
(topic merchantinfo, merchant apply / predict / aftercare / reviews / citynode / decor / ai-npc / coop-setting /
gallery / customer list / customer detail). zh-Hans copied verbatim from the mini-program (chengyinhub-xcx, master);
English per TRANSLATION.md.

Idempotent. Inserts missing keys into Resources/Localizable.xcstrings as text, just before an existing mid-file key
(not at the end of the file, where parallel lanes append), so the rest of the catalog keeps its exact formatting.
"""
import fcntl
import json
import os
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]
CATALOG = ROOT / 'Resources/Localizable.xcstrings'

# key: (en, zh-Hans, comment)
S = {
}

# Working fragments (only used while the lane is in progress): JSON files {key: [en, zh, comment]}.
FRAGMENTS = os.environ.get('PQM_L10N_FRAGMENTS')


def entry(en, zh, comment):
    return {
        'comment': comment,
        'extractionState': 'manual',
        'localizations': {
            'en': {'stringUnit': {'state': 'translated', 'value': en}},
            'zh-Hans': {'stringUnit': {'state': 'translated', 'value': zh}},
        },
    }


def all_strings():
    merged = dict(S)
    if FRAGMENTS:
        for path in sorted(pathlib.Path(FRAGMENTS).glob('*.json')):
            for key, value in json.loads(path.read_text(encoding='utf-8')).items():
                merged.setdefault(key, tuple(value))
    return merged


def main():
    strings_to_add = all_strings()
    with open(CATALOG, 'r+', encoding='utf-8') as handle:
        fcntl.flock(handle, fcntl.LOCK_EX)
        text = handle.read()
        strings = json.loads(text)['strings']
        missing = [k for k in strings_to_add if k not in strings]
        if missing:
            anchor = '\n    "npcQuick.publicRules.title"'
            at = text.find(anchor)
            assert at > 0, 'anchor key not found'
            blocks = []
            for key in missing:
                body = json.dumps(entry(*strings_to_add[key]), ensure_ascii=False, indent=2)
                body = '\n'.join('    ' + line for line in body.splitlines()).lstrip()
                blocks.append(f'    {json.dumps(key, ensure_ascii=False)}: {body}')
            text = text[:at] + '\n' + ',\n'.join(blocks) + ',' + text[at:]
            json.loads(text)  # still valid
            handle.seek(0)
            handle.write(text)
            handle.truncate()
        fcntl.flock(handle, fcntl.LOCK_UN)
    print(f'{len(missing)} pq-merchant strings added ({len(strings_to_add)} total)')


if __name__ == '__main__':
    main()
