#!/usr/bin/env python3
"""train-fix #92 strings: the theme and gameplay editor parity (chapter video errors, branch trust count, 抽卡 cards,
hidden-object targets, 添加模块, 九宫格 / 以物换物 / 调音台 in the gameplay picker and editor).

Idempotent. Adds each key with en + zh-Hans (state translated) to Resources/Localizable.xcstrings. New keys are
inserted as text at the end of the `strings` table in the catalog's Xcode layout (`"key" : value`), so the rest of
the file is left byte-for-byte as it was; a key that already exists is rewritten in place only when its value changed.
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]
CATALOG = ROOT / 'Resources/Localizable.xcstrings'

# key: (en, zh-Hans)
S = {
    # App/ProjectEditDetailForms.swift chapter video
    'projectEdit.chapterVideo.pickFailed': ("Couldn't pick that video. Try again", '无法选择视频，请重试'),
    'projectEdit.chapterVideo.posterUnreadable': ("Couldn't read the video's cover. Try another file", '无法读取视频封面，请更换文件'),
    'projectEdit.chapterVideo.uploadFailed': ('Video upload failed. Try again', '视频上传失败，请重试'),
    'projectEdit.chapterVideo.posterUploadFailed': ('Cover upload failed. Try again', '封面上传失败，请重试'),
    # App/ProjectEditRichStoryForms.swift branch option
    'projectEdit.story.branch.trust %lld': ('Trust %lld', '信任 %lld'),
    # App/TemplateCreatorConfigurationView.swift 抽卡 and 找东西
    'creator.random.addCard.title': ('Add card', '添加卡片'),
    'creator.random.cardNumber %lld': ('Item %lld', '物品 %lld'),
    'creator.delete': ('Delete', '删除'),
    'templateHotspots.scene.prompt': ('Tap the picture to place each target', '在图上点出每个目标'),
    'templateHotspots.scene.needsLink': ('Add the scene image link above first, then come back to mark spots', '先填上面的场景图地址，再回来标位置'),
    'templateHotspots.scene.a11y': ('Mark target spots on the scene', '在场景图上标出目标位置'),
    'templateHotspots.label.prompt': ('Target name, e.g. the ginger cat on the windowsill', '目标名，如 窗台上的橘猫'),
    'templateHotspots.armed': ('Tap a spot on the picture', '点图上的位置'),
    'templateHotspots.arm.a11y %lld': ('Mark the spot for target %lld', '标出目标 %lld 的位置'),
    'templateHotspots.notLoaded': ("The picture hasn't loaded yet. Try again in a moment", '图还没加载好，过一下再标'),
    # App/TemplateAuthoringView.swift 添加模块, 九宫格, 以物换物, 调音台 (also the picker items)
    'templateAuthor.addModule.rewardDetail': ('Coupons / badges', '优惠券 / 勋章'),
    'templateAuthor.addModule.leave.a11y': ('Leave Add a module', '退出添加模块'),
    'templateAuthor.addModule.done.a11y': ('Finish adding modules', '完成添加模块'),
    'templateAuthor.bingo.title': ('Bingo', '九宫格'),
    'templateAuthor.bingo.summary': ('Each spot you reach lights a square; make a line to win a reward', '走到一处点亮一格，连成线就换奖'),
    'templateAuthor.bingo.badge': ('Topic-wide', '主题级'),
    'templateAuthor.bingo.settings': ('Set up Bingo on the topic editor page', '九宫格在主题编辑页配置'),
    'templateAuthor.barter.title': ('Barter', '以物换物'),
    'templateAuthor.barter.summary': ('Trade backpack items to reach the goal', '用背包里的东西换到目标'),
    'templateAuthor.barter.titlePrompt': ('Barter puzzle title', '换物题标题'),
    'templateAuthor.barter.itemName': ('Item name', '物品名称'),
    'templateAuthor.barter.addItem.title': ('Add item', '添加物品'),
    'templateAuthor.mixer.title': ('Mixer', '调音台'),
    'templateAuthor.mixer.summary': ('Bring the muted tracks back', '把静音的音轨找回来'),
    'templateAuthor.mixer.titlePrompt': ('Mixer title', '调音台标题'),
}


def unit(value):
    return {'stringUnit': {'state': 'translated', 'value': value}}


def entry(en, zh):
    return {'extractionState': 'manual', 'localizations': {'en': unit(en), 'zh-Hans': unit(zh)}}


def render(key, value):
    body = json.dumps(value, ensure_ascii=False, indent=2, separators=(',', ' : '))
    body = body.replace('\n', '\n    ')
    return '    ' + json.dumps(key, ensure_ascii=False) + ' : ' + body


def main():
    raw = CATALOG.read_text(encoding='utf-8')
    catalog = json.loads(raw)
    strings = catalog['strings']
    changed = {k: v for k, v in S.items() if strings.get(k) != entry(*v)}
    existing = [k for k in changed if k in strings]
    if existing:
        # Rare path: an existing key's text changed. Rewrite the whole catalog in its Xcode layout.
        for key in existing:
            strings[key] = entry(*S[key])
        raw = json.dumps(catalog, ensure_ascii=False, indent=2, separators=(',', ' : ')) + '\n'
    fresh = [k for k in changed if k not in strings]
    if fresh:
        marker = '\n  },\n  "version"'
        at = raw.rindex(marker)
        block = ',\n'.join(render(k, entry(*S[k])) for k in fresh)
        raw = raw[:at] + ',\n' + block + raw[at:]
    json.loads(raw)
    CATALOG.write_text(raw, encoding='utf-8')
    print(f'{len(S)} strings checked, {len(fresh)} added, {len(existing)} updated')


if __name__ == '__main__':
    main()
