"""G2-api-player strings (multi-seat ticket entry code, MP scene-qr-ticket copy verbatim). Idempotent."""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]

S = {
    'verificationCode.phase.chooseSeat': ('Choose the seat to show', '选择本次出示的席位'),
    'ticketSeat.summary %lld': ('This order has %lld seats. One seat is scanned at a time. Confirm your seat number with your group.', '本单共 %lld 席，一次仅核销一席。请与同行人确认席位号。'),
    'ticketSeat.picker': ('Seat for this scan', '本次核销席位号'),
    'ticketSeat.number %lld': ('Seat %lld', '第 %lld 席'),
    'ticketSeat.confirm': ('Confirm seat and create code', '确认席位并生成码'),
    'ticketSeat.verified': ('This seat was already scanned. Do not grant its benefits again.', '此席已核销，请勿重复提供权益'),
    'ticketSeat.change': ('Choose another seat', '重新选择席位'),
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
    # The entry-code view's `verificationCode.*` keys are mirrored in its fragment (test_verification_code_presentation).
    fragment_path = ROOT / 'Resources/VerificationCodeLocalizations.fragment.json'
    fragment = json.loads(fragment_path.read_text(encoding='utf-8'))
    for key in [k for k in S if k.startswith('verificationCode.')]:
        fragment['strings'][key] = strings[key]
    fragment_path.write_text(json.dumps(fragment, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    print(f'{len(S)} g2 api-player strings written')


if __name__ == '__main__':
    main()
