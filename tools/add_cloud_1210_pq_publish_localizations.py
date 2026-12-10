#!/usr/bin/env python3
"""cloud-1210 lane pq-publish: catalog keys for the second page-structure pass (story leave confirm, my-project ops
menu, publish sheet 返回). zh-Hans copied from the mini-program (chengyinhub-xcx, master); English per TRANSLATION.md.

Idempotent. Inserts missing keys into Resources/Localizable.xcstrings as text, just before an existing mid-file key
(not at the end of the file, where parallel lanes append), so the rest of the catalog keeps its exact formatting.
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]
CATALOG = ROOT / 'Resources/Localizable.xcstrings'

# key: (en, zh-Hans, comment)
S = {
    "pqPublish.story.leave.row": ("Back to the topic list", "回到主题列表", "Story page ⋯ menu row that asks before leaving the story (MP play tools-sheet tsh-row--leave)"),
    "pqPublish.story.leave.title": ("Back to the topic list?", "回到主题列表？", "Story page leave confirm title (MP pages/play leavePop)"),
    "pqPublish.story.leave.body": ("Your progress is saved at this stop. Come back and pick up right here.", "进度会保存在这一站，回来时从这里继续。", "Story page leave confirm body (MP pages/play leavePop)"),
    "pqPublish.story.leave.confirm": ("Back to topic", "回到主题", "Story page leave confirm primary button (MP leavePop 回到主题)"),
    "pqPublish.story.leave.stay": ("Stay in the story", "留在故事里", "Story page leave confirm secondary button (MP leavePop 留在故事里)"),
    "pqPublish.myProject.saveAs": ("Save as template", "另存为模板", "My projects card ··· menu row, and the title / primary of its confirm (MP myproject 另存为模板)"),
    "pqPublish.myProject.saveAs.cancel": ("Cancel", "取消", "My projects save-as-template confirm: secondary button (MP modal 取消)"),
    "pqPublish.myProject.saveAs.done": ("Saved as a topic template", "已另存为主题模板", "Toast after 另存为模板 succeeds (MP myproject _postSaveAsTemplate)"),
    "pqPublish.myProject.saveAs.failed": ("Couldn't save as a template", "另存为模板失败", "Toast when 另存为模板 fails without a server message (MP myproject _postSaveAsTemplate)"),
    "pqPublish.publishSheet.back": ("Back", "返回", "Publish sheet last row: closes the sheet (MP cy-publish-sheet ps__quick-action--return)"),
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
    print(f'{len(missing)} pq-publish strings added ({len(S)} total)')


if __name__ == '__main__':
    main()
