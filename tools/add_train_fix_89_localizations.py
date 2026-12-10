#!/usr/bin/env python3
"""train-fix #89 strings: player share cards (camera-scannable QR, save / copy, eyebrows, roam session card) and the
live object-card rename failure line. Regenerates the keys #89 added after its rebase onto the merge train.

Idempotent. Inserts or replaces each entry in Resources/Localizable.xcstrings in place (Xcode ` : ` style, at its
sorted position) so the rest of the catalog keeps its bytes.
"""
import json
import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parents[1]

# key: (en, zh-Hans)
S = {
    'playerGap.card.renameFailed': ('Rename failed. Try again.', '改名没成功，请稍后重试'),
    'playerShare.session.generating': ('Generating the footprint card', '正在生成足迹卡'),
    'playerShare.session.save': ('Save to Photos', '保存到相册'),
    'playerShare.session.back': ('Back to this roam', '返回本次漫游'),
    'playerShare.session.complete': ('This roam is complete', '已完成本次漫游'),
    'playerShare.session.km': ('km', 'km'),
    'playerShare.session.fallbackTitle': ('City roam footprint', '城市漫游足迹'),
    'playerShare.qr': ('Scan to open', '扫码打开'),
    'playerShare.saved': ('Saved to Photos', '已保存到相册'),
    'playerShare.saveFailed': ("Couldn't save. Try again.", '保存失败，请重试'),
    'playerShare.copy': ('Copy link', '复制链接'),
    'playerShare.copied': ('Link copied', '已复制链接'),
    'playerShare.inviteLink': ('My invite link', '我的邀请链接'),
    'playerShare.shareImage': ('Share image', '分享图片'),
    'playerShare.clubEyebrow': ('Club', '俱乐部'),
    'playerShare.topicEyebrow': ('Topic', '主题'),
    'playerShare.teamEyebrow': ('Invite teammates', '邀请队友'),
    'playerShare.inviteEyebrow': ('Invite a friend', '邀请好友'),
    'playerShare.recapEyebrow': ('Cleared', '已通关'),
}


def entry_text(key, en, zh):
    entry = {'extractionState': 'manual', 'localizations': {
        'en': {'stringUnit': {'state': 'translated', 'value': en}},
        'zh-Hans': {'stringUnit': {'state': 'translated', 'value': zh}},
    }}
    body = json.dumps({key: entry}, ensure_ascii=False, indent=2, separators=(',', ' : '))
    # Drop the outer braces and indent the block to the `strings` level.
    inner = body.split('\n')[1:-1]
    return ['  ' + line for line in inner]


KEY_LINE = re.compile(r'^    "((?:[^"\\]|\\.)*)"\s?: \{$')


def upsert(lines, key, block):
    starts = [(i, json.loads('"' + m.group(1) + '"')) for i, line in enumerate(lines) if (m := KEY_LINE.match(line))]
    for n, (i, existing) in enumerate(starts):
        if existing == key:
            end = i
            while not re.match(r'^    \},?$', lines[end]):
                end += 1
            comma = lines[end].endswith(',')
            lines[i:end + 1] = block[:-1] + [block[-1] + (',' if comma else '')]
            return
    for i, existing in starts:
        if existing > key:
            lines[i:i] = block[:-1] + [block[-1] + ',']
            return
    raise SystemExit(f'no insertion point for {key}')


def main():
    path = ROOT / 'Resources/Localizable.xcstrings'
    lines = path.read_text(encoding='utf-8').split('\n')
    for key, (en, zh) in S.items():
        upsert(lines, key, entry_text(key, en, zh))
    text = '\n'.join(lines)
    json.loads(text)
    path.write_text(text, encoding='utf-8')
    print(f'{len(S)} train-fix #89 strings written')


if __name__ == '__main__':
    main()
