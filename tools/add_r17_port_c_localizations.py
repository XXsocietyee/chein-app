#!/usr/bin/env python3
"""r17 port lane C strings (L18 keepGoing, 零提示, L23 precise-location path). Text insertion, so the rest of
Resources/Localizable.xcstrings keeps its bytes. Idempotent."""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]
CATALOG = ROOT / 'Resources/Localizable.xcstrings'

# key: (en, zh-Hans)
NEW = {
    'playkit.qa.keepGoing': ('On the right track', '方向对了'),
    'mp.settle.flawless': ('No hints', '零提示'),
    'mp.settle.flawlessSub': ('Full marks at every stop', '全站满分'),
}
# key: (old en, new en, old zh-Hans, new zh-Hans)
CHANGED = {
    'playArrival.rejected.ARRIVE_ACCURACY_LOW': (
        'Location is not accurate. Try again.',
        'Location is not accurate enough. Try again in an open spot, and turn on Precise Location for this app in Settings › Privacy & Security › Location Services.',
        '定位不准，再试一次',
        '定位不准，到空旷处再试一次；并在「设置 › 隐私与安全性 › 定位服务」里为本 App 打开「精确位置」。'),
}


def entry(key, en, zh):
    unit = lambda value: {'stringUnit': {'state': 'translated', 'value': value}}
    value = {'extractionState': 'manual', 'localizations': {'en': unit(en), 'zh-Hans': unit(zh)}}
    body = json.dumps(value, ensure_ascii=False, indent=2).replace('\n', '\n    ')
    return f'    {json.dumps(key)}: {body},\n'


def main():
    text = CATALOG.read_text(encoding='utf-8')
    strings = json.loads(text)['strings']
    head = '  "strings": {\n'
    assert text.count(head) == 1
    added = ''.join(entry(key, *value) for key, value in NEW.items() if key not in strings)
    text = text.replace(head, head + added)
    for key, (old_en, new_en, old_zh, new_zh) in CHANGED.items():
        start = text.index(f'    {json.dumps(key)}: {{')
        end = text.index('\n    }', start)
        block = text[start:end]
        for old, new in ((old_en, new_en), (old_zh, new_zh)):
            block = block.replace(json.dumps(old, ensure_ascii=False), json.dumps(new, ensure_ascii=False))
        text = text[:start] + block + text[end:]
    final = json.loads(text)['strings']
    for key, (en, zh) in {**NEW, **{k: (v[1], v[3]) for k, v in CHANGED.items()}}.items():
        got = final[key]['localizations']
        assert (got['en']['stringUnit']['value'], got['zh-Hans']['stringUnit']['value']) == (en, zh), key
    CATALOG.write_text(text, encoding='utf-8')
    print('ok')


if __name__ == '__main__':
    main()
