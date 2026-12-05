#!/usr/bin/env python3
"""cloud-1205 onboarding lane: strings for the first-launch flow (App/DesignSystem/CYOnboarding.swift) and its
permission rows and replay row.

Idempotent. Writes Resources/Localizable.xcstrings (the catalog that ships) and mirrors any key that already
exists in a Resources/*.fragment.json so a later regeneration cannot bring the old copy back.
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]

# key: (en, zh-Hans)
S = {
    # Step 1 (fog): the hint is now a button as well; VoiceOver label of the disc
    'onboarding.welcome.hint': ('Drag or tap to clear the fog', '拖动或点一下，拨开迷雾'),
    'onboarding.fog.label': ('City map under fog', '迷雾中的城市地图'),
    # Step 3 (quests and mini-games on real streets)
    'onboarding.quests.eyebrow': ('Play', '玩法'),
    'onboarding.quests.title': ('Quests and mini-games, out on real streets', '任务和小游戏，就在真实街头'),
    'onboarding.quests.done': ('Quest started', '任务开始'),
    # Step 5 (permissions): one row per permission, reason and control
    'onboarding.permissions.eyebrow': ('Permissions', '权限'),
    'onboarding.permissions.title': ('You choose what to turn on', '开哪些，你说了算'),
    'onboarding.permissions.location': ('Location', '定位'),
    'onboarding.permissions.location.reason': ('While you use the app, to light up where you walk', '仅在使用 App 期间，用来点亮你走过的地方'),
    'onboarding.permissions.notifications': ('Notifications', '通知'),
    'onboarding.permissions.notifications.reason': ('Only reminders you turn on. No marketing', '只提醒你打开的事项，不发营销通知'),
    'onboarding.permissions.camera': ('Camera', '相机'),
    'onboarding.permissions.camera.reason': ('For stamp photos and scanning codes', '用于拍印章照片和扫码'),
    'onboarding.permissions.allow': ('Allow', '允许'),
    'onboarding.permissions.openSettings': ('Open Settings', '打开设置'),
    'onboarding.permissions.on': ('On', '已开启'),
    'onboarding.permissions.whenNeeded': ('Asked when first needed', '第一次用到时再问'),
    'onboarding.permissions.unknown': ('Not read yet', '尚未读取'),
    # Settings › About
    'onboarding.replay': ('Replay intro', '重看引导'),
}


def unit(value):
    return {'stringUnit': {'state': 'translated', 'value': value}}


def write(path, strings_only_existing):
    catalog = json.loads(path.read_text(encoding='utf-8'))
    strings = catalog.get('strings')
    if not isinstance(strings, dict):
        return 0
    changed = 0
    for key, (en, zh) in S.items():
        if key in strings and 'localizations' in strings[key]:
            strings[key]['localizations']['en'] = unit(en)
            strings[key]['localizations']['zh-Hans'] = unit(zh)
            changed += 1
        elif not strings_only_existing:
            strings[key] = {'extractionState': 'manual', 'localizations': {'en': unit(en), 'zh-Hans': unit(zh)}}
            changed += 1
    if changed:
        path.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    return changed


def main():
    total = write(ROOT / 'Resources/Localizable.xcstrings', False)
    for fragment in sorted((ROOT / 'Resources').glob('*.fragment.json')):
        write(fragment, True)
    print(f'{total} cloud-1205 onboarding strings written')


if __name__ == '__main__':
    main()
