#!/usr/bin/env python3
"""cloud-1211 lane vf-templates-publish: catalog keys for the visual-fidelity pass on the template / publish / guide /
asset-center pages (owner 12-11: >=98% like the mini-program). zh-Hans copied from the mini-program (chengyinhub-xcx,
master); English per TRANSLATION.md.

Idempotent. Inserts missing keys into Resources/Localizable.xcstrings as text, just before an existing mid-file key
(not at the end of the file, where parallel lanes append), so the rest of the catalog keeps its exact formatting.
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]
CATALOG = ROOT / 'Resources/Localizable.xcstrings'

# key: (en, zh-Hans, comment)
S = {
    "vfTP.myProject.op.cancelTopic": ("Cancel topic and refund", "取消主题并退款", "我的项目 card ··· ops sheet row for a topic (MP subpackageA/pages/myproject/index.wxml opsSheet canCancel, biz topic)"),
    "vfTP.myProject.op.cancelActivity": ("Cancel activity", "取消活动", "我的项目 card ··· ops sheet row for an activity (MP subpackageA/pages/myproject/index.wxml opsSheet canCancel, biz activity)"),
    "vfTP.templateMine.marketPrefix": ("Square: ", "广场：", "我的项目 模板 tab card, prefix of the Square review note under the title; the server note follows (MP subpackageA/pages/myproject/index.wxml mp-stats 广场：{{item.marketReason}})"),
    "vfTP.fabu.chapters": ("Chapters", "章节", "Section title above the chapter cards on the topic editor's first page (MP pages/publish/fabu/index.wxml .slopes-section-tit)"),
    "vfTP.fabu.createNode": ("Create stop", "创建节点", "Primary small button at the foot of a chapter card that adds a stop (MP pages/publish/fabu/index.wxml .slopes-chapter-actions)"),
    "vfTP.templateEditor.removeGameplay.a11y": ("Remove the game module", "移除玩法模块", "VoiceOver label of the 「移除」 link beside the 玩法 section title in the template editor (MP pages/publish/temp/index.wxml:85 aria-label)"),
    "vfTP.templateEditor.participation.a11y": ("Choose how players join", "选择参与方式", "VoiceOver label of the 参与方式 field in the template editor (MP pages/publish/temp/index.wxml:110 aria-label)"),
    "vfTP.templateEditor.join.direct": ("Join directly", "直接参与", "参与方式 option: start without scanning or arriving (MP pages/publish/temp/r5-editor.js PARTICIPATION)"),
    "vfTP.templateEditor.join.gps": ("Arrive at the spot", "定位到达", "参与方式 option: starts once the player reaches the stop (MP pages/publish/temp/r5-editor.js PARTICIPATION)"),
    "vfTP.templateEditor.saveAsMine": ("Save to my games first", "先保存为我的玩法", "Last row of the 模板信息 card in the template editor (MP pages/publish/temp/index.wxml:1387 .cg-sq-name)"),
}


def entry(en, zh, comment):
    return {
        'comment': comment,
        'extractionState': 'manual',
        'localizations': {
            'en': {'stringUnit': {'state': 'translated', 'value': en}},
            'zh-Hans': {'stringUnit': {'state': 'translated', 'value': zh}},
        },
    }


def main():
    text = CATALOG.read_text(encoding='utf-8')
    strings = json.loads(text)['strings']
    missing = [k for k in S if k not in strings]
    if missing:
        anchor = '\n    "playx.phase.paused"'
        at = text.find(anchor)
        assert at > 0, 'anchor key not found'
        blocks = []
        for key in missing:
            body = json.dumps(entry(*S[key]), ensure_ascii=False, indent=2)
            body = '\n'.join('    ' + line for line in body.splitlines()).lstrip()
            blocks.append(f'    {json.dumps(key, ensure_ascii=False)}: {body}')
        text = text[:at] + '\n' + ',\n'.join(blocks) + ',' + text[at:]
        json.loads(text)  # still valid
        CATALOG.write_text(text, encoding='utf-8')
    print(f'{len(missing)} vf-templates-publish strings added ({len(S)} total)')


if __name__ == '__main__':
    main()
