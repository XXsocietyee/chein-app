#!/usr/bin/env python3
"""cloud-1209 liquid-social lane (Liquid Dark pass): social-area field labels and placeholders.

Idempotent. Inserts only missing keys into Resources/Localizable.xcstrings, each next to its
sorted neighbour and in the catalog's own `"key" : value` layout, so the file is not rewritten.
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]
CATALOG = ROOT / 'Resources/Localizable.xcstrings'

# key: (en, zh-Hans). An en value that is a dict holds plural cases.
S = {
    # Club AI design sheet inputs (ClubHomeView CYClubAIDesignSheet), now CYField capsules
    'club.ai.input.placeholder': ("e.g. Jing'an, couples, evening city walk, 90 min", '例如：静安 情侣 夜间 Citywalk 90分钟'),
    'club.ai.style.label': ('Channel style (optional)', '频道风格（选填）'),
    'club.ai.duration.label': ('Duration (min)', '时长（分钟）'),
    # Team report sheet receipts (TeamReportReasonSheet), formerly locale.pick literals
    'teamReport.why.network': ('Network error. The report was not submitted. You can try again.', '网络异常，举报没有提交成功，可以再试一次'),
    'teamReport.why.missingTeam': ('Team information is missing. Go back and open it again.', '队伍信息缺失，请返回后重新打开'),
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
    print(f'{added} liquid-social strings added ({len(S)} defined)')


if __name__ == '__main__':
    main()
