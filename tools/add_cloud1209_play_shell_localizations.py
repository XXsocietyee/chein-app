#!/usr/bin/env python3
"""cloud-1209 play-shell strings (branch cloud/1209-play-shell): the keys PR #52 (`parity/g1-play-shell`) needs that
the base does not have yet. MP copy verbatim for zh-Hans; en follows TRANSLATION.md.

Idempotent. Edits Resources/Localizable.xcstrings as text in the catalog's own Xcode layout (`"key" : {`): a missing
key is added before the end of the `strings` object, a key whose values differ has just its own block rewritten, so
the rest of the file stays byte for byte. The result is checked with json.load.
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]

# key: (en, zh-Hans) or (en plural dict {'one': …, 'other': …}, zh-Hans)
S = {
    # 首站 sheet-note (MP pages/play/index.wxml), radius from PlayArrivalPolicy.startRadiusMeters
    'playArrival.start.hint.mp %lld': ('First stop not reached yet. Only the start checks that you are within %lld m of it, or scan the code to arrive.',
                                       '首站尚未到达：仅开局需在起点 %lld 米内核验定位，或扫码到达。'),
    # 完成 banner, mode 2 (MP pages/play/index.wxml .banner)
    'playx.finish.banner.shopDay': ('This round of exploring is done', '本轮探索已完成'),
    'playx.finish.banner.shopDay.claim': ('See what today brought', '看看这一天的收获'),
    # 游玩工具 人物表 / 各站奖励 subtitles (MP pages/play/index.wxml:406, :414)
    'playTools.cast.subtitle': ('Everyone on this route', '这条线上的人'),
    'playTools.rewards.subtitle %lld': ({'one': '%lld stop done', 'other': '%lld stops done'}, '已完成 %lld 站'),
    # play-location-once.js GUIDE confirmText
    'playArrival.location.settings': ('Open Settings', '去设置'),
    # 本局线索 station rows (MP pages/play/index.wxml gmod__node)
    'playx.player.nodeIndex %lld': ('Stop %lld', '节点 %lld'),
    'playx.player.lockedClue': ("Finish the earlier stops to unlock your role's clue", '完成前置节点后解锁本角色线索'),
    'playx.player.fallbackCompleted': ("Fallback finish · not on the leaderboard", '保底完成 · 不计入榜单分'),
    'playx.player.hintLevel %lld': ('See hint %lld', '查看第 %lld 级提示'),
    'playx.player.revealFallback': ('Reveal the answer · fallback finish, not on the leaderboard', '揭示答案 · 记为保底完成，不计入榜单分'),
    'playx.player.paused': ('Stop paused', '本站暂停'),
    'playx.player.paused.fallback': ('Stop paused · backup task on', '本站暂停 · 已启用替代行动'),
    'playx.player.paused.reason %@': ('Reason · %@', '原因 · %@'),
    'playx.player.paused.resume %@': ('Back around · %@', '预计恢复 · %@'),
    'playx.player.paused.goTo %@': ('Go to %@', '前往 %@'),
    'playx.player.paused.refund': ('For a refund, contact Chein support', '如需退款请联系平台客服'),
    # 本局成绩 (MP play-overlays.wxml scoreOv, play-hud-overlays.js scoreScreen)
    'playScore.loading': ('Reading your score…', '正在读取成绩'),
    'playScore.failed': ("Your score didn't load", '成绩暂时没有读到'),
    'playScore.final': ('Final place', '最终名次'),
    'playScore.provisional': ('For now', '暂列'),
    'playScore.rank %lld': ('No. %lld', '第 %lld 名'),
    'playScore.score': ('Score', '得分'),
    'playScore.elapsed': ('Time', '用时'),
    'playScore.nodes': ('Stops done', '完成节点'),
    'playScore.breakdown': ('Score breakdown', '得分明细'),
    'playScore.board': ('Ranking', '排行'),
    'playScore.you': ('You', '你'),
    'playScore.companion': ('Companion', '同行者'),
    'playScore.dispute': ('Dispute', '申诉'),
    'playScore.dispute.a11y': ('Dispute the score', '申诉成绩'),
    'playScore.reviewing': ('In review', '审核中'),
    'playScore.photos %lld': ('Photos × %lld', '照片 × %lld'),
    'playScore.dim.TASK': ('Stops reached', '到达节点'),
    'playScore.dim.TASK.count %lld': ('Stops reached × %lld', '到达节点 × %lld'),
    'playScore.dim.PUZZLE': ('Puzzles', '解谜'),
    'playScore.dim.BONUS': ('Bonus', '奖励'),
    'playScore.dim.PENALTY': ('Penalty', '处罚'),
    'playScore.dim.ADJUSTMENT': ('Adjustment', '调整'),
    # advanced-game (MP pages/play/components/advanced-game/index.wxml)
    'playx.advanced.preparing': ('Getting the game ready…', '正在准备玩法…'),
    'playx.advanced.random.title': ('Random cards', '随机卡'),
    'playx.advanced.random.count %lld %lld': ('%1$lld of %2$lld turned', '已翻开 %1$lld / %2$lld'),
    'playx.advanced.random.draw': ('Turn one over', '翻开一张'),
    'playx.advanced.random.drawing': ('Turning…', '翻开中…'),
    # 地点卡 .sheet-dist (MP pages/play/index.wxml)
    'playPlace.distance': ('Away', '距离'),
    'playPlace.walk': ('Min walk', '分钟步行'),
    'playPlace.hours': ('Open', '开放'),
    # .rolecard fallback line (MP index.js roleCard.desc) and 勋章颁发 woo__coupon
    'playx.player.role.fallback': ("This is your role tonight. Watch for your role's clues and move the round forward with your team.",
                                   '这是你今晚的身份。留意角色线索，和队友一起推进本局。'),
    'playx.reward.couponWithMedal': ('A coupon came with it · show it in store', '同时到账一张券 · 到店出示核销'),
    # 游玩工具 我的游玩记录 / 本局线索 (MP pages/play/index.wxml:404, :411)
    'playTools.records.subtitle': ('Time, stops and answers', '用时、站数和答题'),
    'playTools.gameModule': ('Clues this round', '本局线索'),
    'playTools.gameModule.subtitle': ('The answers and choices you already know', '你已经知道的答案和选择'),
    # 偏好题组 .pref-consent / .pref-inherit (MP pages/play/index.wxml)
    'playx.preference.saveTagAsk': ('Save as my topic tag?', '保存为我的主题标签？'),
    'playx.preference.sendTo %@': ('Shared with: %@', '传给：%@'),
    'playx.preference.revocable': ('You can take it back on the finish page any time.', '保存后仍可在完局页随时撤回。'),
    'playx.preference.saveTag': ('Save', '确认保存'),
    'playx.preference.confirmedShort': ('Confirmed', '已确认'),
    'playx.preference.correctAsk': ('Result off? Change the tag level', '结果不准？改一下标签档位'),
    'playx.preference.inheritEyebrow': ('Carried over from the last stop', '已沿用上一站选择'),
    'playx.preference.inheritTitle': ('Use the conditions you confirmed', '沿用你确认过的条件'),
    'playx.preference.reuseGenerate': ("Use them for this stop's suggestion", '沿用，直接生成本站建议'),
    # 本局线索 submit toast (MP index.js f945f086)
    'playerSubmission.toast.submitted': ('Task sent', '任务已提交'),
    'playerSubmission.toast.recorded': ('Evidence saved', '证据已记录'),
}

IND = '  '


def q(text):
    return json.dumps(text, ensure_ascii=False)


def unit(value, depth):
    pad = IND * depth
    return (f'{{\n{pad}{IND}"stringUnit" : {{\n{pad}{IND}{IND}"state" : "translated",\n'
            f'{pad}{IND}{IND}"value" : {q(value)}\n{pad}{IND}}}\n{pad}}}')


def plural(forms, depth):
    pad = IND * depth
    rows = ',\n'.join(f'{pad}{IND}{IND}{IND}{q(k)} : {unit(v, depth + 3)}' for k, v in forms.items())
    return (f'{{\n{pad}{IND}"variations" : {{\n{pad}{IND}{IND}"plural" : {{\n{rows}\n'
            f'{pad}{IND}{IND}}}\n{pad}{IND}}}\n{pad}}}')


def entry(key, en, zh):
    en_text = plural(en, 4) if isinstance(en, dict) else unit(en, 4)
    return (f'{IND * 2}{q(key)} : {{\n{IND * 3}"extractionState" : "manual",\n{IND * 3}"localizations" : {{\n'
            f'{IND * 4}"en" : {en_text},\n{IND * 4}"zh-Hans" : {unit(zh, 4)}\n{IND * 3}}}\n{IND * 2}}}')


def localized(en, zh):
    def one(value):
        if isinstance(value, dict):
            return {'variations': {'plural': {k: {'stringUnit': {'state': 'translated', 'value': v}}
                                              for k, v in value.items()}}}
        return {'stringUnit': {'state': 'translated', 'value': value}}
    return {'en': one(en), 'zh-Hans': one(zh)}


def block_span(text, key):
    """Start and end offsets of `"key" : {…}` (either spacing around the colon) inside the strings object."""
    decoder = json.JSONDecoder()
    for marker in (f'\n{IND * 2}{q(key)} : {{', f'\n{IND * 2}{q(key)}: {{'):
        at = text.find(marker)
        if at != -1:
            start = at + 1
            brace = at + len(marker) - 1
            _, end = decoder.raw_decode(text, brace)
            return start, end
    raise KeyError(key)


def main():
    path = ROOT / 'Resources/Localizable.xcstrings'
    text = path.read_text(encoding='utf-8')
    existing = json.loads(text)['strings']
    table = S
    changed = 0
    for key, (en, zh) in table.items():
        if key in existing and existing[key].get('localizations') != localized(en, zh):
            start, end = block_span(text, key)
            text = text[:start] + entry(key, en, zh) + text[end:]
            changed += 1
    missing = [(k, v) for k, v in table.items() if k not in existing]
    if missing:
        tail = '\n  },\n  "version" : "1.0"\n}'
        assert text.rstrip('\n').endswith(tail), 'unexpected catalog tail'
        cut = text.rstrip('\n').rfind(tail)
        block = ',\n'.join(entry(k, en, zh) for k, (en, zh) in missing)
        text = text[:cut] + ',\n' + block + text[cut:]
    if missing or changed:
        path.write_text(text, encoding='utf-8')
    catalog = json.loads(path.read_text(encoding='utf-8'))
    for key, (en, zh) in table.items():
        assert catalog['strings'][key]['localizations'] == localized(en, zh), key
    print(f'{len(missing)} added, {changed} updated ({len(table)} play-shell strings)')


if __name__ == '__main__':
    main()
