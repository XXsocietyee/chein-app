#!/usr/bin/env python3
"""Add the cloud-1211 lane vf-topic-play (visual fidelity with the mini-program) strings.

zh-Hans copied verbatim from chengyinhub-xcx; en per TRANSLATION.md. Idempotent.
"""
import json
from pathlib import Path

CATALOG = Path(__file__).resolve().parent.parent / 'Resources' / 'Localizable.xcstrings'

S = {
    "playx.coupon.mark": ("Coupon", "券", "Play page coupon toast: the bold mark before 已放入卡券包 (MP index.wxml:159 .ct-mark)"),
    "playx.poi.gap %lld": ("%lld m to go", "还差 %lld 米", "POI challenge: floating capsule on the photo/quiz screen when the player is still outside the check-in radius (MP .pc-page__gap gapText), followed by 导航"),
    "pqm.merchantinfo.circle.confirmReviewed": ("Confirm this run's supply is reviewed", "确认本实例供给已复核", "Merchant topic workspace, 30天供给复核 section, secondary button that opens the circle-supply review"),
    "pqm.merchantinfo.sales.nodesFilled": ("Stops filled", "已招节点", "Merchant topic workspace (MP merchantinfo project-host), 售卖 metric card label under the filled-stop count"),
    "vf1211.topic.story.chapterLabel %@": ("Chapter %@", "第%@章", "Topic detail 剧情 tab, small label over a chapter card title; argument is the spelled-out chapter number (一/二… in Chinese, 1/2… in English). MP chapterLabel"),
    "vf1211.topic.story.finalChapter": ("Finale", "终章", "Topic detail 剧情 tab, label over the last chapter card when the topic has 3+ chapters (MP chapterLabel 终章)"),
    "vf1211.topic.story.pageLabel %lld": ("Page %lld", "第%lld页", "Topic detail 剧情 tab, free exploration passport card label (MP 第N页)"),
}
PLURAL = {
    "vf1211.topic.story.shops %lld": {
        "plural": {
            "one": [
                "%lld shop",
                "%lld 家商家"
            ],
            "other": [
                "%lld shops",
                "%lld 家商家"
            ]
        },
        "comment": "Topic detail 剧情 tab, story-head meta line for free exploration (MP storyMeta 「N 家商家」)"
    }
}


def unit(value):
    return {'stringUnit': {'state': 'translated', 'value': value}}


def entry(en, zh, comment):
    return {
        'comment': comment,
        'extractionState': 'manual',
        'localizations': {'en': unit(en), 'zh-Hans': unit(zh)},
    }


def plural_entry(spec):
    p = spec['plural']
    return {
        'comment': spec['comment'],
        'extractionState': 'manual',
        'localizations': {
            'en': {'variations': {'plural': {form: unit(v[0]) for form, v in p.items()}}},
            'zh-Hans': {'variations': {'plural': {form: unit(v[1]) for form, v in p.items()}}},
        },
    }


def main():
    text = CATALOG.read_text(encoding='utf-8')
    strings = json.loads(text)['strings']
    wanted = {k: entry(*v) for k, v in S.items()}
    wanted.update({k: plural_entry(v) for k, v in PLURAL.items()})
    missing = sorted(k for k in wanted if k not in strings)
    if missing:
        anchor = '\n    "club.gov.changed"'
        at = text.find(anchor)
        assert at > 0, 'anchor key not found'
        blocks = []
        for key in missing:
            body = json.dumps(wanted[key], ensure_ascii=False, indent=2)
            body = '\n'.join('    ' + line for line in body.splitlines()).lstrip()
            blocks.append(f'    {json.dumps(key, ensure_ascii=False)}: {body}')
        text = text[:at] + '\n' + ',\n'.join(blocks) + ',' + text[at:]
        json.loads(text)  # still valid
        CATALOG.write_text(text, encoding='utf-8')
    print(f'{len(missing)} vf-topic-play strings added ({len(wanted)} total)')


if __name__ == '__main__':
    main()
