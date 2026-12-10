#!/usr/bin/env python3
"""cloud-1210 lane pp2: catalog keys for the club pages whose native structure now follows the mini-program
(pages/club/{create,edit,detail,customers,customer-detail,settlement,notify,enroll,event-ops,governance,roles,
group-code,join-requests}). zh-Hans is copied verbatim from chengyinhub-xcx; English follows TRANSLATION.md.

Idempotent. Inserts missing keys into Resources/Localizable.xcstrings as text, just before the existing
`club.phoneCall.label %@` key (not at the end of the file, where parallel lanes append), so the rest of the
catalog keeps its exact formatting.
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]
CATALOG = ROOT / 'Resources/Localizable.xcstrings'

# key: (en, zh-Hans, comment)
S = {
}


def entry(en, zh, comment):
    return {
        'comment': comment,
        'extractionState': 'manual',
        'localizations': {
            'en': {'stringUnit': {'state': 'translated', 'value': en}},
            'zh-Hans': {'stringUnit': {'state': 'translated', 'value': zh}},
        },
    }


def main():
    text = CATALOG.read_text(encoding='utf-8')
    strings = json.loads(text)['strings']
    missing = [k for k in sorted(S) if k not in strings]
    if missing:
        anchor = '\n    "club.phoneCall.label %@"'
        at = text.find(anchor)
        assert at > 0, 'anchor key not found'
        blocks = []
        for key in missing:
            body = json.dumps(entry(*S[key]), ensure_ascii=False, indent=2)
            body = '\n'.join('    ' + line for line in body.splitlines()).lstrip()
            blocks.append(f'    {json.dumps(key, ensure_ascii=False)}: {body}')
        text = text[:at] + '\n' + ',\n'.join(blocks) + ',' + text[at:]
        json.loads(text)  # still valid
        CATALOG.write_text(text, encoding='utf-8')
    print(f'{len(missing)} pp2 strings added ({len(S)} total)')


if __name__ == '__main__':
    main()
