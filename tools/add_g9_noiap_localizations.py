"""G9-noiap strings (owner 2026-12-01, v1 without in-app purchase). Neutral copy only: nothing points to buying
elsewhere (App Store Review Guidelines 3.1.1 / 3.1.3). Idempotent."""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]

S = {
    'registration.noiap.chooseAvailableTicket': ('Choose an available ticket', '请选择可报名的票种'),
    'mp.pass.tab.mine': ('My pass', '我的通行证'),
    'mp.pass.empty.mine': ('No pass yet', '暂无通行证'),
}


def unit(value):
    return {'stringUnit': {'state': 'translated', 'value': value}}


def main():
    path = ROOT / 'Resources/Localizable.xcstrings'
    catalog = json.loads(path.read_text(encoding='utf-8'))
    strings = catalog['strings']
    for key, (en, zh) in S.items():
        strings[key] = {'extractionState': 'manual', 'localizations': {'en': unit(en), 'zh-Hans': unit(zh)}}
    path.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    print(f'{len(S)} g9 noiap strings written')


if __name__ == '__main__':
    main()
