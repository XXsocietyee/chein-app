#!/usr/bin/env python3
"""G2 pages-ops: MP-verbatim copy for operator pages. Writes new keys to Resources/Localizable.xcstrings and
overrides existing keys wherever they live (Localizable.xcstrings and any Resources/*.fragment.json /
*.xcstrings that already carry the key). Idempotent. Evidence per key: docs/parity-g2/pages-ops.md."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
RES = ROOT / 'Resources'

# key: (en, zh-Hans)
S = {
    # coop/finance (subpackageA/components/scene-merchant-profit/index.wxml:48)
    'cooperation.finance.issue.denied.title': ("You can't view profit share with this role", '当前身份不能查看分润'),
    'cooperation.finance.issue.failed.title': ("Couldn't load profit share", '分润数据加载失败'),
    # coop/settlement-detail (pages/coop/settlement-detail/index.wxml:35)
    'cooperation.settlement.failed': ("Couldn't load settlement details", '结算详情加载失败'),
    # club/topic-detail 结束主题 row (pages/club/topic-detail/index.wxml:534-539)
    'club.gov.action.endTopic': ('End topic', '结束主题'),
    'club.gov.endTopic.subtitle': ('Unredeemed tickets are refunded at full price', '未核销票原价退回'),
    'club.gov.endTopic.footer': ('Redeemed orders are handed to the platform', '已核销订单转平台处理'),
    # publish/fabu cloud-draft result (pages/publish/fabu/index.js:8340); key was referenced but never defined
    'cloudDraft.saved': ('Draft saved to the cloud', '草稿已保存到云端'),
}

# Overrides only: never added to Localizable.xcstrings when the key lives in another table.
O = {
    # publish/fabu bottom bar (pages/publish/fabu/index.wxml:925) — ProjectCloudDraftReceipt table
    'action.saveCloud': ('Save draft', '保存草稿'),
}


def unit(value):
    return {'stringUnit': {'state': 'translated', 'value': value}}


def apply(path, strings, add_missing):
    changed = 0
    for key, (en, zh) in list(S.items()) + list(O.items()):
        entry = strings.get(key)
        if entry is None:
            if not add_missing or key in O:
                continue
            strings[key] = {'extractionState': 'manual', 'localizations': {'en': unit(en), 'zh-Hans': unit(zh)}}
            changed += 1
            continue
        locs = entry.setdefault('localizations', {})
        for lang, value in (('en', en), ('zh-Hans', zh)):
            cur = locs.get(lang)
            if cur and 'variations' in cur:
                continue  # keep plural/device variations untouched
            if (cur or {}).get('stringUnit', {}).get('value') != value:
                locs[lang] = unit(value)
                changed += 1
    return changed


def main():
    total = 0
    main_path = RES / 'Localizable.xcstrings'
    for path in [main_path] + sorted(p for p in RES.glob('*.fragment.json')) + sorted(p for p in RES.glob('*.xcstrings') if p != main_path):
        text = path.read_text(encoding='utf-8')
        if path != main_path and not any('"%s"' % k in text for k in list(S) + list(O)):
            continue
        catalog = json.loads(text)
        n = apply(path, catalog.setdefault('strings', {}), path == main_path)
        if n:
            path.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
            print(f'{path.name}: {n} values')
            total += n
    print(f'{total} values written')


if __name__ == '__main__':
    main()
