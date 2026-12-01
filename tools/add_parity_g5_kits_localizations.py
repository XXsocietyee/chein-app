#!/usr/bin/env python3
"""parity/g5-kits strings (docs/parity-g5/kits.md; MP chengyinhub-xcx/pages/playkit on feature/wave2-integrated-1130). Idempotent."""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]

# key: (en, zh-Hans)
S = {
    # pages/playkit/style + playkit-{sort,match,classify,hangman}/index.wxml `pk-cd__t`
    'playkit.cooldown.noticeSubmit %lld': ('Clue check cooling down. You can submit again in %lld s', '线索核对冷却中，%lld 秒后可再次提交'),
    # playkit-qa/index.wxml:155-158, playkit-blindtaste/index.wxml:36-38
    'playkit.cooldown.noticeAnswer %lld': ('Clue check cooling down. You can answer again in %lld s', '线索核对冷却中，%lld 秒后可再次作答'),
    # qa / sort / match / classify CTA and aria
    'playkit.cooldown.retryIn %lld': ('Retry in %lld s', '%lld 秒后重试'),
    'playkit.cooldown.a11y %lld': ('Cooling down: %lld s', '冷却中 %lld 秒'),
    # hangman / blindTaste CTA and aria
    'playkit.cooldown.retryShort %lld': ('Retry in %llds', '%llds 后可重试'),
    'playkit.cooldown.a11ySubmit %lld': ('You can submit in %lld s', '%lld 秒后可提交'),
    'playkit.cooldown.a11yConfirm %lld': ('You can confirm in %lld s', '%lld 秒后可确认'),
    # playkit-qa/index.wxml:9 qa__multi-tag (8234bf29)
    'playkit.qa.multiTag': ('Multiple', '多选'),
    # playkit-qa/index.js onCta / settle (670ab662)
    'playkit.qa.reselect': ('Choose again', '重新选择'),
    # playkit-qa/index.wxml evidence table
    'playkit.qa.tableCue': ('Tap a row to strike it · tap the circle on the right to pick', '点行划掉 · 点右侧圆圈选中'),
    'playkit.qa.pickHeader': ('Pick', '选'),
    'playkit.qa.rule.expanded': ('Expanded', '已展开'),
    'playkit.qa.rule.collapsed': ('Collapsed', '已收起'),
    # playkit-qa/index.wxml:22 qa__ref (wx:elif imageUrl)
    'playkit.reference.remoteFallback': ('Blocked off or cannot find it? See the on-site reference photo', '现场被围挡/找不到？查看实景参考图继续'),
    'playkit.reference.remoteFallbackA11y': ('Blocked off or cannot find it — see the on-site reference photo to continue', '现场被围挡或找不到，查看实景参考图继续'),
    # playkit-hangman/index.wxml:51 overLimit (670ab662)
    'playkit.hangman.overLimit %lld': ('At most %lld characters', '最多填 %lld 个字'),
    # playkit-qa/index.js photo CTA (670ab662)
    'playkit.photo.uploading': ('Uploading…', '上传中…'),
    'playkit.photo.uploadRetry': ('Retry', '重试'),
    # play-verdict/index.wxml:30 pv__cue (670ab662)
    'playVerdict.cue': ('Tap anywhere to continue', '轻点任意处继续'),
    # play-help.wxml:27-35 hint charge ritual (wave2 hintChallenge)
    'playHelp.charge.title %@': ('Charge to unlock · %@', '充能解锁提示 · %@'),
    'playHelp.charge.orb %lld': ('Tap the signal orb to charge, now at %lld%%', '轻点信号球充能，当前进度 %lld%%'),
    'playHelp.charge.prompt %lld': ('Shake the phone or tap the orb to charge: %lld', '摇一摇手机或轻点光球 %lld 次充能'),
    'playHelp.charge.cancel': ('Cancel charging', '取消充能'),
}


def unit(value):
    return {'stringUnit': {'state': 'translated', 'value': value}}


def main():
    path = ROOT / 'Resources/Localizable.xcstrings'
    catalog = json.loads(path.read_text(encoding='utf-8'))
    strings = catalog['strings']
    for key, (en, zh) in S.items():
        if key in strings and 'localizations' in strings[key]:
            strings[key]['localizations']['en'] = unit(en)
            strings[key]['localizations']['zh-Hans'] = unit(zh)
        else:
            strings[key] = {'extractionState': 'manual', 'localizations': {'en': unit(en), 'zh-Hans': unit(zh)}}
    path.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    print(f'{len(S)} G5 kits strings written')


if __name__ == '__main__':
    main()
