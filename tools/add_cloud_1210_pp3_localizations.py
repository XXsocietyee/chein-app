#!/usr/bin/env python3
"""cloud-1210 pp3 lane (page structure parity with the mini-program): zh-Hans verbatim from the
mini-program pages, English per TRANSLATION.md.

Idempotent. Inserts only missing keys into Resources/Localizable.xcstrings, each next to its
sorted neighbour and in the catalog's own `"key" : value` layout, so the file is not rewritten.
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]
CATALOG = ROOT / 'Resources/Localizable.xcstrings'

# key: (en, zh-Hans).
S = {
    # Club topic-detail console: first-load skeleton label (MP topic-detail wxml:23 loading-label)
    'club.topic.loading': ('Loading activity details', '正在加载活动详情'),
    # Home hero: secondary capsule that opens the ticket wallet (MP hx-cta 我的票夹)
    'homeFeed.hero.myTickets': ('My tickets', '我的票夹'),
    # Home: club card body (MP sec-club)
    'homeFeed.join.club.body': ('Start a club, take members along city topics and host meetups. Sign-ups, check-ins and settlement all happen in Chein.', '建一个俱乐部，带成员去走城市主题、办线下活动。成员报名、签到和结算都在城瘾里完成。'),
    # Home: club card lead line (MP sec-club)
    'homeFeed.join.club.lead': ('Bring your people together.', '把同好聚在一起。'),
    # Home: club card title and hero menu capsule (MP sec-club)
    'homeFeed.join.club.title': ('Become a club', '成为俱乐部'),
    # Home: publish card body (MP sec-pub)
    'homeFeed.join.publish.body': ("Pick a few places in a city and give each one a game: puzzles, photo check-ins, quizzes, treasure hunts. String them into a route, write a story that belongs only there, and that's your city topic.", '在一座城里挑几个地点，给每个地点配一个玩法——解谜、拍照打卡、问答、寻物，多个玩法串成一条路线，再写一段只属于那里的故事，就是你的城市主题。'),
    # Home: publish card title (MP sec-pub)
    'homeFeed.join.publish.title': ('Publish your city topic', '发布你的城市主题'),
    # Home: merchant card body (MP sec-shop)
    'homeFeed.join.shop.body': ("Players follow routes right to your door to check in, linger and spend. Once you join, your shop shows up on nearby players' maps and topics.", '玩家沿着路线走到你店门口，打卡、停留、消费。入驻后你的店会出现在附近玩家的地图和主题里。'),
    # Home: merchant card lead line (MP sec-shop)
    'homeFeed.join.shop.lead': ('Make your shop a city landmark.', '让你的店成为城市据点。'),
    # Home hero menu capsule: jumps to the 推荐主题 rail (MP HOME_MENU)
    'homeFeed.menu.picks': ("Featured topics", '推荐主题'),
    # Home: 附近活动 section when nearby and upcoming are both empty (MP cy-empty)
    'homeFeed.nearby.empty': ('No topics nearby yet', '附近暂时没有主题'),
    # Me → 成就 tab: empty state when every growth metric is zero (MP profileMetricState empty)
    'member.achievements.empty': ('Your growth starts with your first exploration', '成长记录从第一次探索开始'),
    # Me → 成就 tab: points-rank row label (MP pc-rank)
    'member.achievements.rank': ('Overall points rank', '总积分排名'),
    # Nearby merchants (coop/nearby): toast when tapping a merchant card that has no Chein profile yet
    'nearbyMerchant.unlisted.toast': ('Not on Chein yet — give them a call', '这家还没在平台建档，先电话联系'),
}
def unit(value):
    return {'stringUnit': {'state': 'translated', 'value': value}}


def entry(en, zh):
    if isinstance(en, dict):
        en_loc = {'variations': {'plural': {case: unit(value) for case, value in en.items()}}}
    else:
        en_loc = unit(en)
    return {'extractionState': 'manual', 'localizations': {'en': en_loc, 'zh-Hans': unit(zh)}}


def block(key, value):
    body = json.dumps(value, ensure_ascii=False, indent=2, separators=(',', ' : '))
    body = body.replace('\n', '\n    ')
    return '    ' + json.dumps(key, ensure_ascii=False) + ' : ' + body


def main():
    text = CATALOG.read_text(encoding='utf-8')
    existing = json.loads(text)['strings']
    order = sorted(existing)
    added = 0
    for key in sorted(S):
        if key in existing:
            continue
        en, zh = S[key]
        # Insert before the first existing key that sorts after this one (keeps the diff local).
        after = next((k for k in order if k > key), None)
        new = block(key, entry(en, zh))
        if after is None:
            marker = '\n  },\n  "version"'
            index = text.rindex(marker)
            text = text[:index] + ',\n' + new + text[index:]
        else:
            quoted = '\n    ' + json.dumps(after, ensure_ascii=False)
            index = text.find(quoted + ' : {')
            if index < 0:
                index = text.index(quoted + ': {')
            text = text[:index] + '\n' + new + ',' + text[index:]
        order.append(key)
        order.sort()
        existing[key] = True
        added += 1
    json.loads(text)
    CATALOG.write_text(text, encoding='utf-8')
    print(f'{added} pp3 strings added ({len(S)} defined)')


if __name__ == '__main__':
    main()
