#!/usr/bin/env python3
"""train-fix #151: the 圣诞寻树 / chapter-gate copy that the xfer/app branch had as Chinese literals in Swift
(route summary, walk duration, the standard prize, the brush gate's 第N章), now catalog keys with zh-Hans + en,
plus the keys the branch used without catalog entries (walk mode, kit badge, finish recap, souvenir card).
English counts carry plural variations / substitutions in the tools/add_i18n_r1_plurals.py and
tools/add_i18n_r2_substitutions.py format.

Idempotent. Inserts only its own entries into Resources/Localizable.xcstrings, in the catalog's own layout.
"""
import json
import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parents[1]


def unit(value):
    return {'stringUnit': {'state': 'translated', 'value': value}}


def plain(en, zh):
    return {'extractionState': 'manual', 'localizations': {'en': unit(en), 'zh-Hans': unit(zh)}}


def plural(var, arg, one, other):
    return {'argNum': arg, 'formatSpecifier': 'lld',
            'variations': {'plural': {'one': unit(one), 'other': unit(other)}}}


# key: the full catalog entry.
E = {
    # 「第N章」 on the 纸本 brush gate; the argument is 一 … in Chinese, 1 … elsewhere.
    'chapterGate.brush %@': plain('Chapter %@', '第%@章'),
    # Route row: walk distance (km, as the live page), walk time, trees on the route.
    'xmasHunt.route.summary %@ %@ %lld': {
        'extractionState': 'manual',
        'localizations': {
            'en': {**unit('Walk %1$@ km · about %2$@ · %#@tree@'),
                   'substitutions': {'tree': plural('tree', 3, '%arg tree', '%arg trees')}},
            'zh-Hans': unit('走路 %1$@ 公里 · 约 %2$@ · %3$lld 棵树'),
        },
    },
    'xmasHunt.route.paidSuffix %lld': {
        'extractionState': 'manual',
        'localizations': {
            'en': {'variations': {'plural': {'one': unit(' · %lld paid stop'), 'other': unit(' · %lld paid stops')}}},
            'zh-Hans': unit(' · 含 %lld 处收费'),
        },
    },
    'xmasHunt.duration.minutes %lld': plain('%lld min', '%lld 分钟'),
    'xmasHunt.duration.hours %@': plain('%@ hr', '%@ 小时'),
    # Standard prize for the finished card (prototype `XM_PRIZE`).
    'xmasHunt.prize.title': plain('Christmas postcard set (limited edition)', '圣诞限定明信片一套'),
    'xmasHunt.prize.place': plain('partner shops', '活动合作门店'),
    'xmasHunt.prize.until': plain('Dec 31', '12 月 31 日'),
    # 边走边听 walk mode (PlayWalkModeView): the branch used these keys without catalog entries.
    'play.walk.title': plain('Walk & listen', '边走边听'),
    'play.walk.progress %lld %lld': {
        'extractionState': 'manual',
        'localizations': {
            'en': {**unit('%1$lld of %#@stop@ done'),
                   'substitutions': {'stop': plural('stop', 2, '%arg stop', '%arg stops')}},
            'zh-Hans': unit('已完成 %1$lld / %2$lld 站'),
        },
    },
    'play.walk.noStop': plain('No next stop yet', '暂时没有下一站'),
    'play.walk.arrived': plain("You're here", '已到达'),
    'play.walk.minutes %lld': plain('About %lld min', '约 %lld 分钟'),
    'play.walk.close': plain('Leave walk mode', '退出边走边听'),
    # Kit corner badge (PlayKitKindBadge, MP `kindOf`), used without catalog entries on the branch.
    'playkit.badge.qa': plain('Quiz', '问答'),
    'playkit.badge.reason': plain('Puzzle', '推理'),
    'playkit.badge.play': plain('Play', '玩一玩'),
    'playkit.badge.challenge': plain('Challenge', '挑战'),
    'playkit.badge.luck': plain('Luck', '运气'),
    'playkit.badge.scan': plain('Scan', '扫码'),
    # 每一站 finish recap (CYStopRecapList); outcome words match playx.completion.*.
    'finish.recap.title': plain('Every stop', '每一站'),
    'finish.recap.solved': plain('Solved', '正常完成'),
    'finish.recap.assisted': plain('Assisted', '辅助完成'),
    'finish.recap.revealed': plain('Revealed', '已揭示'),
    'finish.recap.skipped': plain('Skipped', '已跳过'),
    'finish.recap.done': plain('Done', '已完成'),
    'finish.recap.open': plain('Not reached', '未到达'),
    # Souvenir card (CYSouvenirCard): front kicker, back heading, VoiceOver flip hint.
    'souvenir.card.kicker': plain('Chein souvenir', '城瘾纪念卡'),
    'souvenir.card.back': plain('This run', '这一程'),
    'souvenir.card.flipHint': plain('Double-tap to flip the card', '轻点两下翻转卡片'),
}


def block(key, value):
    # Same layout as the catalog's Xcode-written entries (`"key" : {`, two-space indent), so the
    # rest of the file is left byte-for-byte as it is.
    text = json.dumps({key: value}, ensure_ascii=False, indent=2, separators=(',', ' : '))
    return ['  ' + line for line in text.splitlines()[1:-1]]


HEAD = re.compile(r'^    ("(?:[^"\\]|\\.)*") ?: ?\{$')


def main():
    path = ROOT / 'Resources/Localizable.xcstrings'
    text = path.read_text(encoding='utf-8')
    catalog = json.loads(text)
    lines = text.split('\n')
    written = 0
    for key, want in sorted(E.items()):
        if catalog['strings'].get(key) == want:
            continue
        starts = [(json.loads(m.group(1)), i) for i, m in ((i, HEAD.match(l)) for i, l in enumerate(lines)) if m]
        new = block(key, want)
        old = next((i for k, i in starts if k == key), None)
        if old is not None:
            end = next(j for j in range(old, len(lines)) if lines[j] in ('    }', '    },'))
            if lines[end].endswith(','):
                new[-1] += ','
            lines[old:end + 1] = new
        else:
            after = next((i for k, i in starts if k > key), None)
            if after is None:
                last = max(i for _, i in starts)
                end = next(j for j in range(last, len(lines)) if lines[j] in ('    }', '    },'))
                lines[end] = '    },'
                lines[end + 1:end + 1] = new
            else:
                new[-1] += ','
                lines[after:after] = new
        written += 1
        catalog = json.loads('\n'.join(lines))
    path.write_text('\n'.join(lines), encoding='utf-8')
    json.loads(path.read_text(encoding='utf-8'))
    print(f'{written} of {len(E)} strings written')


if __name__ == '__main__':
    main()
