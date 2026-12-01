#!/usr/bin/env python3
"""G8-journey sub-lane R: writes Resources/ParityG8JourneyR.xcstrings.

Chinese copy is verbatim from the mini-program (chengyinhub-xcx, origin/feature/wave2-integrated-1130):
subpackageJourney/pages/settle, subpackageJourney/utils/share-card.js, pages/play/utils/route-card.js and the
roam / team / poi pages in the G5-journey scope. A separate table keeps this lane's keys out of the shared
Localizable.xcstrings. Idempotent; rewrites the table."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TABLE = ROOT / 'Resources' / 'ParityG8JourneyR.xcstrings'

# key: (en, zh-Hans)
S = {
    # key: (en, zh-Hans); zh-Hans verbatim from the mini-program (cite file:line in a comment)
    # pages/roam/index.js:1775 _recoveryFailure (NOT_FOUND, finish requested, no pending tiles) + wxml:931 settle__minor-act
    'g8jr.unstarted.note': ('No explored tiles have been reported yet, so this session has not started. Your local record is kept; keep exploring and finish later.',
                            '尚未产生已上报的探索格子，本次会话还未建立；本机记录已保留，可继续探索后再结束'),
    'g8jr.unstarted.continue': ('Continue this exploration', '继续本次探索'),
    # pages/roam/index.wxml:409 pc-action 确认到点 / :411 pc-action--done 已到达 / :408 pc-hint 靠近后可确认地点
    'g8jr.place.confirm': ('Confirm arrival', '确认到点'),
    'g8jr.place.arrived': ('Arrived', '已到达'),
    # pages/roam/index.wxml:460 roam-visit-card__status (checkinOk) 打卡成功 · 可拍照留邮票
    'g8jr.shop.checkedIn': ('Checked in · take a photo for a stamp', '打卡成功 · 可拍照留邮票'),
    # pages/roam/index.wxml:550 pcard__rules aria-label 查看玩法说明 (info button on the goal row)
    'g8jr.hud.rules': ('How to play', '查看玩法说明'),
    # pages/roam/index.js:780 passport stamp tile value when the local read fails
    'g8jr.passport.stampUnreadable': ('Local stamps unavailable', '本机邮票暂不可读'),
    # App-only rule line, rewritten so it names the MP button 确认到点 (wxml:409) instead of the old 我到了
    'g8jr.rule.arrival': ('Near a place, tap “Confirm arrival”, or check in at a shop.', '到达附近地点后点「确认到点」，或在商家处探店打卡。'),
}


def unit(value):
    return {'stringUnit': {'state': 'translated', 'value': value}}


def main():
    strings = {}
    for key in sorted(S):
        en, zh = S[key]
        strings[key] = {'extractionState': 'manual', 'localizations': {'en': unit(en), 'zh-Hans': unit(zh)}}
    data = {'sourceLanguage': 'en', 'strings': strings, 'version': '1.0'}
    TABLE.write_text(json.dumps(data, ensure_ascii=False, indent=2, separators=(',', ': ')) + '\n', encoding='utf-8')
    print(f'{TABLE.relative_to(ROOT)}: {len(strings)} keys')


if __name__ == '__main__':
    main()
