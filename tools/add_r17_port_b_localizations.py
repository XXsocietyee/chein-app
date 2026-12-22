#!/usr/bin/env python3
"""r17 port, lane B: strings for L11, L09 and L14 (chengyin docs/delivery/r17).
Idempotent: re-running rewrites the same values."""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]

# key: (en, zh-Hans)
S = {
    # L11
    'playkit.accusation.statementsWrong': ("The reasoning doesn't hold yet. Keep investigating.", '推理还不成立，继续调查'),
    'playkit.accusation.statements': ('Your reasoning', '你的推理'),
    'playkit.accusation.pickStatement': ('Choose', '请选择'),
    'playkit.closeHint %lld': ('Close: %lld or fewer wrong', '很接近了：%lld 处或更少错误'),
    # L09
    'playx.answer.cooldown %lld': ('Try again in %lld s', '%lld 秒后再试'),
    'playHelp.arrivalFree': ('Free on arrival', '到站免费'),
    'playHelp.locked': ('Try once first', '先试一次'),
    'playHelp.confirm.answer': ('This stop scores 0', '这一站记 0 分'),
    'playHelp.confirm.answerCost %lld': ('Viewing uses %lld points. This stop scores 0', '查看将消耗 %lld 积分，这一站记 0 分'),
    'playHelp.direction': ("Can't find the place?", '找不到地方？'),
    'playHelp.direction.free': ('Free directions', '免费导航'),
    'playHelp.receipt.wrongDeduction': ('Wrong answers', '答错扣分'),
    'playHelp.ready': ('Hint ready', '可以看提示了'),
    # L14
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
    'deduce.dir.N': ('North', '北'),
    'deduce.dir.NE': ('Northeast', '东北'),
    'deduce.dir.E': ('East', '东'),
    'deduce.dir.SE': ('Southeast', '东南'),
    'deduce.dir.S': ('South', '南'),
    'deduce.dir.SW': ('Southwest', '西南'),
    'deduce.dir.W': ('West', '西'),
    'deduce.dir.NW': ('Northwest', '西北'),
}


KIT = ['playkit.accusation.statementsWrong', 'playkit.accusation.statements', 'playkit.accusation.pickStatement', 'playkit.closeHint %lld']


def unit(value):
    return {'stringUnit': {'state': 'translated', 'value': value}}


def main():
    path = ROOT / 'Resources/Localizable.xcstrings'
    catalog = json.loads(path.read_text(encoding='utf-8'))
    strings = catalog['strings']
    for key, (en, zh) in S.items():
        if key in strings and 'localizations' in strings[key]:
            strings[key]['localizations']['en'] = unit(en)
            strings[key]['localizations']['zh-Hans'] = unit(zh)
        else:
            strings[key] = {'extractionState': 'manual', 'localizations': {'en': unit(en), 'zh-Hans': unit(zh)}}
    path.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    # The kit screens' own catalog lists every visible kit literal (Tests/ContractChecks/test_playkit_native_screens.py).
    kit_path = ROOT / 'Resources/PlayKitScreenLocalizations.fragment.json'
    kit = json.loads(kit_path.read_text(encoding='utf-8'))
    for key in KIT:
        en, zh = S[key]
        kit['strings'][key] = {'extractionState': 'manual', 'localizations': {'en': unit(en), 'zh-Hans': unit(zh)}}
    kit_path.write_text(json.dumps(kit, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    print(f'{len(S)} r17 port B strings written')


if __name__ == '__main__':
    main()
