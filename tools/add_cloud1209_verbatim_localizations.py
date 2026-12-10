#!/usr/bin/env python3
"""cloud-1209 verbatim-en strings (branch cloud/1209-verbatim-en).

Keys for the player-facing Chinese that `Text(verbatim:)` and `?? "…"` defaults used to show as is in English mode
(tools/check_l10n.py rule 4, "verbatim CJK"). Same approach as add_cloud1209_gameplay_localizations.py.

Idempotent. Edits Resources/Localizable.xcstrings as text in the catalog's own Xcode layout (`"key" : {`): a missing
key is added before the end of the `strings` object, a key whose values differ has just its own block rewritten, so
the rest of the file stays byte for byte. The result is checked with json.load.
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]

# key: (en, zh-Hans) or (en plural dict {'one': …, 'other': …}, zh-Hans)
VERBATIM = {
    # CityNodeRedeemView: the redeem receipt and the pending-redemption guidance.
    'cityRedeem.unverifiedServerHeading': ('Server reply (not yet confirmed as this receipt)', '服务返回（尚未确认为本次回执）'),
    'cityRedeem.pending.resultNotCleared': (
        "The server gave a clear result, but this phone couldn't clear its pending redemption, so the same block "
        "stays in place. Don't redeem again; contact the platform.",
        '服务已返回明确结果，但本机待办未能清除，仍保持原有阻断范围。不要重复核销；请联系平台处理。'),
    'cityRedeem.pending.storageUnreadable': (
        "This phone can't read or save its pending redemption, so nothing was sent. Check the phone's storage and "
        "contact the platform; pending items are never cleared automatically.",
        '本机核销待办无法读取或保存，本次未提交。请检查本机存储并联系平台处理；不会自动清除已有待办。'),
    'cityRedeem.pending.otherTargetsOK': (
        'You can still redeem other players or stops. Refreshing the code, scanning again or signing in again never '
        'resends the same target.',
        '可以核销其他玩家或节点；刷新短码、重新扫码或重新登录都不会重发同一目标。'),
    # CYDesignedCover: the watermark letter when a cover has no title (城 / C for Chein).
    'designedCover.initialFallback': ('C', '城'),
    # SearchMapExplorerGapView: list header above the nearby results.
    'searchMap.nearby.resultsNearest %lld': (
        {'one': '%lld result nearby · nearest first', 'other': '%lld results nearby · nearest first'},
        '附近共 %lld 个结果 · 最近'),
    # Native author tools (check fields, passive rules, shared recovery).
    'nativeAuthor.check.unreadable': ('Unreadable', '不可读取'),
    'nativeAuthor.check.unlabeledModifier': ('Modifier with no description', '未填写说明的修正'),
    'nativeAuthor.draft.retrySave': ('Retry saving draft', '重试保存原完整项目草稿'),
    'nativeAuthor.draft.confirmSave': ('Save full draft', '确认保存原完整项目草稿'),
    # WalletIncomeDayText: fallback when LocaleDisplay cannot format the day.
    'wallet.income.monthDay %lld %lld': ('%1$lld/%2$lld', '%1$lld月%2$lld日'),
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
    table = dict(VERBATIM)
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
    print(f'{len(missing)} added, {changed} updated ({len(table)} verbatim-en strings)')


if __name__ == '__main__':
    main()
