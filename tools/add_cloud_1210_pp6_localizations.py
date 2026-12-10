#!/usr/bin/env python3
"""cloud-1210 lane pp6: catalog keys for the page-structure parity pass (mini-program pages → native screens).

zh-Hans is copied verbatim from chengyinhub-xcx; English follows TRANSLATION.md. Idempotent. Inserts missing keys
into Resources/Localizable.xcstrings as text just before the existing `publishModes.abandon.confirm` key (not at the
end of the file, where parallel lanes append), so the rest of the catalog keeps its exact formatting.
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]
CATALOG = ROOT / 'Resources/Localizable.xcstrings'

# key: (en, zh-Hans, comment)
S = {
    "pp6.fabu.castCount %lld": ("%lld characters", "%lld 位", "topic editor (MP fabu) 角色 entry card under 模式/票务 — how many cast members the topic has; en needs plural variation (one: %lld character / other: %lld characters)"),
    "pp6.favorites.node.share": ("Share place", "分享据点", "VoiceOver label of the share button on a saved place card (mylike 据点 tab)"),
    "pp6.poiChallenge.stopwatchKicker %@": ("Count in your head and stop at %@", "心里默数，在第 %@停下", "PlayKitTimedChallengeView stopwatch title line under the eyebrow when the server sends no kicker; %@ is the target like 10 秒 / 10 sec (MP playkit-stopwatch .sw__t)"),
    "pp6.privacy.agreeLead": ("I've read and agree to", "我已阅读并同意", "Privacy page, pending state: checkbox label before the two document links"),
    "pp6.privacy.guideDoc": ("Privacy Guide", "《隐私保护指引》", "Privacy page, pending state: link that opens the privacy guide"),
    "pp6.privacy.serviceDoc": ("User Service Agreement", "《用户服务协议》", "Privacy page, pending state: link that opens the user service agreement"),
    "pp6.privacy.serviceDoc.a11y": ("Read the User Service Agreement", "阅读用户服务协议", "Privacy page: VoiceOver label of the service agreement link"),
    "pp6.privacy.viewGuide": ("View the Privacy Guide", "查看《隐私保护指引》", "Privacy page, settled state: link that opens the privacy guide"),
    "pp6.privacy.viewGuide.a11y": ("View the user privacy guide", "查看用户隐私保护指引", "Privacy page: VoiceOver label of the privacy guide link"),
    "pp6.templateIntro.navFailedDetail": ("The create page didn't open. Try again.", "创建页面没有打开，请重试", "Create-a-play intro: inline error line under the title, above Retry"),
    "pp6.templateIntro.navFailedTitle": ("Couldn't open the create page", "创建页面没有打开", "Create-a-play intro: inline error title when the editor failed to open"),
}

# English plural variations (one/other) for count keys.
PLURAL_EN = {
    'pp6.fabu.castCount %lld': ('%lld character', '%lld characters'),
}


def unit(value):
    return {'stringUnit': {'state': 'translated', 'value': value}}


def entry(key, en, zh, comment):
    en_loc = unit(en)
    if key in PLURAL_EN:
        one, other = PLURAL_EN[key]
        en_loc = {'variations': {'plural': {'one': unit(one), 'other': unit(other)}}}
    return {
        'comment': comment,
        'extractionState': 'manual',
        'localizations': {'en': en_loc, 'zh-Hans': unit(zh)},
    }


def main():
    text = CATALOG.read_text(encoding='utf-8')
    strings = json.loads(text)['strings']
    missing = [k for k in S if k not in strings]
    if missing:
        anchor = '\n    "publishModes.abandon.confirm"'
        at = text.find(anchor)
        assert at > 0, 'anchor key not found'
        blocks = []
        for key in missing:
            body = json.dumps(entry(key, *S[key]), ensure_ascii=False, indent=2)
            body = '\n'.join('    ' + line for line in body.splitlines()).lstrip()
            blocks.append(f'    {json.dumps(key, ensure_ascii=False)}: {body}')
        text = text[:at] + '\n' + ',\n'.join(blocks) + ',' + text[at:]
        json.loads(text)  # still valid
        CATALOG.write_text(text, encoding='utf-8')
    print(f'{len(missing)} pp6 strings added ({len(S)} total)')


if __name__ == '__main__':
    main()
