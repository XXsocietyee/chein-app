#!/usr/bin/env python3
"""parity/g1-template: MP-verbatim strings for the template shelf, detail and authoring-entry pages. Idempotent."""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]

S = {
    # MP pages/templatedetail/shelf/index.wxml:131 featured game card pill.
    'discovery.shelf.use': ('Use', '使用'),
    # MP pages/templatedetail/topic-preview/index.js buildChecks (keys were referenced but never catalogued).
    'topic.template.preview.about': ('About %@', '约 %@'),
    'topic.template.preview.firstAbout': ('First round about %@', '首局约 %@'),
    'topic.template.preview.chapterNames': ('%@', '%@'),
    # MP subpackageMember/market/library: cy-skeleton default loadingLabel (key was used but never catalogued) and network failure.
    'passLibrary.loading': ('Loading content', '正在加载内容'),
    # MP pages/templatedetail/templatedetail.wxml:194 / js:77-81 section and stat copy.
    'discovery.template.story': ("Creator's note", '创作者说'),
    'discovery.template.useCount': ('Uses', '采用次数'),
    # MP templatedetail.wxml:135-192: difficulty chip, 包含内容 / 节点 header, 「N 个预览」, untitled fallback 「玩法」.
    'discovery.templateDetail.difficultyChip %@': ('Difficulty %@', '难度 %@'),
    'discovery.template.contents': ('Contents', '包含内容'),
    'discovery.template.nodes': ('Stops', '节点'),
    'discovery.template.previewCount %lld': ('%lld previews', '%lld 个预览'),
    'discovery.templateDetail.untitled': ('Game', '玩法'),
    # MP pages/club/topic-story/index.wxml:82-88: toggle arrows (English unchanged) and the split plays header.
    'club.story.expand': ('Read full story', '展开全文 ▾'),
    'club.story.collapse': ('Collapse story', '收起 ▴'),
    'club.story.expand.a11y': ('Read full story', '展开本章剧情全文'),
    'club.story.collapse.a11y': ('Collapse story', '收起本章剧情'),
    'club.story.chapterPlaysTitle': ('Chapter gameplay', '本章玩法'),
    'club.story.playCount %lld': ('%lld', '%lld 个'),
    # MP publish editor (fabu index.js:115-118 add bar, pro-editor-policy.js:73): block labels that rendered as raw keys,
    # 段落 for the text add, and the story-game template validation.
    'projectEdit.rich.kind.gallery': ('Images', '图片'),
    'projectEdit.rich.kind.branch': ('Branch', '分支'),
    'projectEdit.rich.kind.line': ('Dialogue', '对白'),
    'projectEdit.rich.kind.divider': ('Divider', '分割线'),
    'projectEdit.addText': ('Paragraph', '段落'),
    'projectEdit.validation.storyGameTemplate': ('Choose or create a game template first.', '请先选择或创建玩法模板'),
    # MP publish editor 「添加」 bar (fabu index.js:115-118, theme-cast.js:9, wxml:487 aria 「添加{{label}}」, 827-845).
    'projectEdit.add.text': ('Paragraph', '段落'),
    'projectEdit.add.line': ('Dialogue', '对白'),
    'projectEdit.add.gallery': ('Images', '图片'),
    'projectEdit.add.audio': ('Audio', '音频'),
    'projectEdit.add.play': ('Game', '玩法'),
    'projectEdit.add.branch': ('Branch', '分支'),
    'projectEdit.add.divider': ('Divider', '分割线'),
    'projectEdit.add.a11y %@': ('Add %@', '添加%@'),
    'projectEdit.add.playChoice': ('Choose or create a game template', '选择或创建玩法模板'),
    'projectEdit.add.playPick': ('Choose a game template', '选择玩法模板'),
    'projectEdit.add.playCreate': ('Create a game template', '创建玩法模板'),
    'projectEdit.add.speakerTitle': ('Who is speaking', '谁在说话'),
    'passLibrary.network': ('Network error. Please try again.', '网络异常，请重试'),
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
    print(f'{len(S)} parity-g1-template strings written')


if __name__ == '__main__':
    main()
