#!/usr/bin/env python3
"""cloud-1211 lane vf-merchant2: catalog keys for the visual-fidelity pass on 13 merchant pages (citynode create,
decor home / ai-npc / coop-setting / gallery / perks, coop center, customer list + detail, game node, verify records,
CRM campaigns, team). zh-Hans copied verbatim from the mini-program (chengyinhub-xcx, master); English per TRANSLATION.md.

Idempotent. Inserts missing keys into Resources/Localizable.xcstrings as text, just before an existing mid-file key
(not at the end of the file, where parallel lanes append), so the rest of the catalog keeps its exact formatting.
"""
import fcntl
import json
import os
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]
CATALOG = ROOT / 'Resources/Localizable.xcstrings'

# key: (en, zh-Hans, comment)
S = {
    "vfm2.customers.search": ("Search", "搜索", "Merchant customer list: placeholder of the search pill (MP customer/index.wxml cy-search)."),
    "vfm2.customers.source": ("Source", "客户来源", "Merchant customer filter sheet: group title for the customer source chips."),
    "vfm2.customers.sourceTime": ("Source dates", "来源时间", "Merchant customer filter sheet: group title for the source date range."),
    "vfm2.customers.allTags": ("All tags", "全部标签", "Merchant customer filter sheet: tag chip that clears the tag filter."),
    "vfm2.customers.viewResults": ("Show results", "查看结果", "Merchant customer filter sheet: primary button that applies the filters and closes the sheet."),
    "vfm2.customerDetail.note %@": ("Note: %@", "备注：%@", "Merchant customer detail, tags and notes card: the latest follow-up note."),
    "vfm2.team.myRole": ("My role", "我的岗位", "Merchant team page, first card: label for the signed-in operator's role."),
    "vfm2.team.inviteCount %lld": ({"one": "%lld invite", "other": "%lld invites"}, "%lld 条", "Merchant team page: count beside the Pending invitations card title (MP team/index 「N 条」)."),
    "vfm2.decor.cityNode": ("Become a city node", "成为城市节点", "Brand center (merchant decor home): row that opens the city-node hub, MP 成为城市节点"),
    "vfm2.perks.pickDate": ("Pick a date", "请选择日期", "Add standing perk form: empty validity box placeholder, MP cy-date-field 请选择日期"),
    "vfm2.gameNode.fact.awaiting": ("Not open yet", "待开场", "Merchant game node hero: player-status fact for a READY station that is not yet playable (MP game-node wxml:50)"),
    "vfm2.gameNode.receipts.replayed": ("Already handled", "已处理过", "Merchant game node recent actions: under an action whose request was already processed (MP game-node wxml:184)"),
    "vfm2.gameNode.recap.completed": ("Normal / fallback completions", "正常完成 / 保底完成", "Merchant game node station recap row label (MP game-node wxml:197)"),
}

# Optional extra fragments: JSON files {key: [en, zh, comment]} in the directory named by VFM2_L10N_FRAGMENTS.
FRAGMENTS = os.environ.get('VFM2_L10N_FRAGMENTS')


def unit(value):
    return {'stringUnit': {'state': 'translated', 'value': value}}


def entry(en, zh, comment):
    # en may be {'one': ..., 'other': ...} for an English plural variation (Chinese has no grammatical plural).
    en_value = {'variations': {'plural': {form: unit(v) for form, v in en.items()}}} if isinstance(en, dict) else unit(en)
    return {
        'comment': comment,
        'extractionState': 'manual',
        'localizations': {
            'en': en_value,
            'zh-Hans': {'stringUnit': {'state': 'translated', 'value': zh}},
        },
    }


def all_strings():
    merged = dict(S)
    if FRAGMENTS:
        for path in sorted(pathlib.Path(FRAGMENTS).glob('*.json')):
            for key, value in json.loads(path.read_text(encoding='utf-8')).items():
                merged.setdefault(key, tuple(value))
    return merged


def main():
    strings_to_add = all_strings()
    with open(CATALOG, 'r+', encoding='utf-8') as handle:
        fcntl.flock(handle, fcntl.LOCK_EX)
        text = handle.read()
        strings = json.loads(text)['strings']
        missing = [k for k in strings_to_add if k not in strings]
        if missing:
            anchor = '\n    "merchant.discover.approvedOnly"'
            at = text.find(anchor)
            assert at > 0, 'anchor key not found'
            blocks = []
            for key in missing:
                body = json.dumps(entry(*strings_to_add[key]), ensure_ascii=False, indent=2)
                body = '\n'.join('    ' + line for line in body.splitlines()).lstrip()
                blocks.append(f'    {json.dumps(key, ensure_ascii=False)}: {body}')
            text = text[:at] + '\n' + ',\n'.join(blocks) + ',' + text[at:]
            json.loads(text)  # still valid
            handle.seek(0)
            handle.write(text)
            handle.truncate()
        fcntl.flock(handle, fcntl.LOCK_UN)
    print(f'{len(missing)} vf-merchant2 strings added ({len(strings_to_add)} total)')


if __name__ == '__main__':
    main()
