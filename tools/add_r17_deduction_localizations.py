#!/usr/bin/env python3
"""Adds the r17 #18 deduction kit strings (casebook, testimony, street sequence) to Resources/Localizable.xcstrings. Idempotent."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
S = {
    'playkit.kind.casebook': ('Casebook', '卷宗'),
    'playkit.kind.testimony': ('Testimony', '证言'),
    'playkit.kind.streetSeq': ('Street sequence', '街道序列'),
    'deduce.casebook.submit': ('Close the casebook', '合上卷宗'),
    'deduce.casebook.done': ('Case set in ink', '卷宗定稿'),
    'deduce.casebook.panelDone': ('This sentence is set in ink', '这一句定稿了'),
    'deduce.casebook.wrongKind': ("That card doesn't fit this blank", '这张卡放不进这个空'),
    'deduce.casebook.sentence %lld': ('Sentence %lld', '第 %lld 句'),
    'deduce.casebook.blank': ('Blank', '空格'),
    'deduce.unowned': ('Not found yet', '还没拿到'),
    'deduce.retry': ('Not yet', '还不对'),
    'deduce.ended': ('This round is over', '结束了'),
    'deduce.continue': ('Continue', '继续'),
    'deduce.reset': ('Start over', '重来'),
    'deduce.cooldown %lld': ('Try again in %lld s', '%lld 秒后可再试'),
    'deduce.testimony.press': ('Press', '追问'),
    'deduce.testimony.present': ('Present', '出示'),
    'deduce.testimony.previous': ('Previous', '上一句'),
    'deduce.testimony.next': ('Next', '下一句'),
    'deduce.testimony.credibility %lld %lld': ('Credibility %1$lld of %2$lld', '可信度 %1$lld/%2$lld'),
    'deduce.testimony.restart': ('The testimony starts over.', '证言重新开始。'),
    'deduce.testimony.contradiction': ('Contradiction!', '矛盾！'),
    'deduce.street.right': ("That's the way", '走对了'),
    'deduce.street.capture': ('Hold to record this direction', '按住记下这个方向'),
    'deduce.street.useTap': ('Tap instead', '改用点选'),
    'deduce.street.noSensor': ('No compass reading', '读不到方向'),
    'deduce.street.progress %lld %lld': ('%1$lld of %2$lld', '%1$lld/%2$lld'),
    'deduce.dir.N': ('North', '北'), 'deduce.dir.NE': ('Northeast', '东北'), 'deduce.dir.E': ('East', '东'), 'deduce.dir.SE': ('Southeast', '东南'),
    'deduce.dir.S': ('South', '南'), 'deduce.dir.SW': ('Southwest', '西南'), 'deduce.dir.W': ('West', '西'), 'deduce.dir.NW': ('Northwest', '西北'),
}


def unit(value):
    return {'stringUnit': {'state': 'translated', 'value': value}}


def main():
    path = ROOT / 'Resources/Localizable.xcstrings'
    catalog = json.loads(path.read_text(encoding='utf-8'))
    strings = catalog['strings']
    for key, (en, zh) in S.items():
        strings[key] = {'extractionState': 'manual', 'localizations': {'en': unit(en), 'zh-Hans': unit(zh)}}
    path.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    print(f'{len(S)} r17 deduction strings written')


if __name__ == '__main__':
    main()
