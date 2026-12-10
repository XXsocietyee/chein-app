#!/usr/bin/env python3
"""cloud-1210 burn5: catalog keys for strings that were hard-coded (`locale.pick`, inline CJK) in the burn5 files.

Idempotent. Each new key is inserted as a text block at its case-insensitive sorted position in
Resources/Localizable.xcstrings, so the rest of the catalog keeps its bytes (no reformat, minimal merge surface).
Existing keys are left untouched.
"""
import bisect
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CATALOG = ROOT / 'Resources/Localizable.xcstrings'

# key: (en, zh-Hans)
S = {
    # App/ClubManagementView.swift
    'club.management.refreshing': ('Updating join requests…', '正在更新入会申请…'),
    'club.management.stat.pending': ('Pending', '待审批'),
    'club.management.stat.members': ('Members', '成员'),
    'club.management.stat.policy': ('Joining', '入会方式'),
    'club.management.stat.review': ('By review', '需审核'),
    'club.management.stat.open': ('Open', '公开'),
    # App/SquareCloudComposerView.swift
    'square.cloud.announce.regular': ('Regular post', '普通动态'),
    'square.cloud.announce.on': ('On', '已开启'),
    'square.cloud.announce.set': ('Post as an announcement', '设为公告'),
    # App/PlayerGapViews.swift
    'playerGap.card.renameNetwork': ('Network hiccup. Try again.', '网络异常，请重试'),
    # App/ProfileComplaintPreparationView.swift
    'profile.complaint.signInAgain': ('Please sign in again', '请重新登录'),
}


def block(key, en, zh):
    entry = {'extractionState': 'manual', 'localizations': {
        'en': {'stringUnit': {'state': 'translated', 'value': en}},
        'zh-Hans': {'stringUnit': {'state': 'translated', 'value': zh}},
    }}
    body = json.dumps(entry, ensure_ascii=False, indent=2, separators=(',', ' : '))
    lines = body.split('\n')
    out = ['    ' + json.dumps(key, ensure_ascii=False) + ' : ' + lines[0]]
    out += ['    ' + line for line in lines[1:]]
    return out


def main():
    text = CATALOG.read_text(encoding='utf-8')
    keys = list(json.loads(text)['strings'])
    lines = text.split('\n')
    added = 0
    for key, (en, zh) in S.items():
        if key in keys:
            continue
        lowered = [k.lower() for k in keys]
        i = bisect.bisect_right(lowered, key.lower())
        new = block(key, en, zh)
        if i < len(keys):
            nxt = keys[i]
            prefixes = ('    ' + json.dumps(nxt, ensure_ascii=False) + ' :', '    ' + json.dumps(nxt, ensure_ascii=False) + ':')
            at = next(n for n, line in enumerate(lines) if line.startswith(prefixes))
            new[-1] += ','
            lines[at:at] = new
        else:
            # Append after the last entry of "strings".
            last = keys[-1]
            prefixes = ('    ' + json.dumps(last, ensure_ascii=False) + ' :', '    ' + json.dumps(last, ensure_ascii=False) + ':')
            start = next(n for n, line in enumerate(lines) if line.startswith(prefixes))
            end = next(n for n in range(start + 1, len(lines)) if lines[n].startswith('    }'))
            lines[end] = lines[end] + ','
            lines[end + 1:end + 1] = new
        keys.insert(i, key)
        added += 1
    out = '\n'.join(lines)
    catalog = json.loads(out)  # must stay valid JSON
    for key, (en, zh) in S.items():
        assert catalog['strings'][key]['localizations']['zh-Hans']['stringUnit']['value'] == zh
    CATALOG.write_text(out, encoding='utf-8')
    print(f'burn5: {added} added, {len(S) - added} already present')


if __name__ == '__main__':
    main()
