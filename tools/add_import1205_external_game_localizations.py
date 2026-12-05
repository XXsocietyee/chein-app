#!/usr/bin/env python3
"""import-1205 strings: 外部游戏 in the play-template editor (picker item, import card, gameplay block, advanced
fields, stub 试玩, publish / draft toasts and issues).

Idempotent. Writes Resources/Localizable.xcstrings the same way as tools/add_cloud1205_sheet_card_localizations.py.
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]
P = 'templateExternalGame.'

# key: (en, zh-Hans)
S = {
    'category': ('External game', '外部游戏'),
    'item.title': ('External game', '外部游戏'),
    'item.summary': ('Import a finished mini game; it goes live after review', '导入做好的小游戏，审核后上线'),
    'item.badge': ('Review', '审核'),
    'title.picker': ('Choose gameplay', '选择玩法'),
    'title.import': ('Import game', '导入游戏'),
    # VoiceOver label of the result page; its visible header stays title.import.
    'title.result': ('Import complete', '导入完成'),
    'back': ('Back to gameplays', '返回选择玩法'),
    'source.link': ('Link', '链接'),
    'source.scan': ('Scan', '扫码'),
    'source.file': ('File', '文件'),
    'scan.hint': ("Scan the game's QR code", '扫描游戏的二维码'),
    'file.hint': ('Choose a .zip game package', '选择一个 .zip 游戏包'),
    'link.prompt': ('https:// game link', 'https:// 游戏链接'),
    'problem.https': ('Only https links can be read', '只能读取 https 链接'),
    'problem.payment': ("The game contains payment code, so it can't be used", '游戏里有收款代码，不能用'),
    'import.note': ('Imported games go to review first; players see them once approved', '导入后先送审，通过后玩家才能玩到'),
    'meta %@ %@': ('Version %1$@ · %2$@', '版本 %1$@ · %2$@'),
    'button.next': ('Next', '下一步'),
    'button.done': ('Done', '完成'),
    'button.read': ('Read', '读取'),
    'button.scan': ('Open scanner', '打开扫码'),
    'button.file': ('Choose file', '选择文件'),
    'button.reading': ('Reading', '正在读取'),
    'button.checking': ('Checking', '正在检查'),
    'button.accepted': ('Ready', '可以用'),
    'button.retry': ('Read again', '重新读取'),
    'game': ('Game', '游戏'),
    'game.missing': ('Not imported yet', '还没导入'),
    'game.import': ('Import', '导入'),
    'game.replace': ('Replace', '更换'),
    'passScore': ('Pass score', '过关分数'),
    'passScore.rule %lld': ('A score of %lld or more is a success; less is a failure', '得分够 %lld 分算成功，不够算失败'),
    'tryPlay': ('Try with these settings', '按这份配置试玩'),
    'feedback': ('Result feedback', '结果反馈'),
    'feedback.step1': ('The player opens the game and plays a round', '玩家打开游戏玩一局'),
    'feedback.step2': ('Reaching the pass score is a success; falling short is a failure', '得分够过关分数是成功，不够是失败'),
    'feedback.step3': ('The player sees the success or failure feedback, then carries on', '玩家看到成功或失败的反馈，然后继续'),
    'feedback.success': ('Success feedback', '成功反馈'),
    'feedback.failure': ('Failure feedback', '失败反馈'),
    'feedback.success.prompt': ('Success feedback text', '成功反馈的文字'),
    'feedback.failure.prompt': ('Failure feedback text', '失败反馈的文字'),
    'feedback.success.image': ('Add a success feedback picture', '添加成功反馈配图'),
    'feedback.failure.image': ('Add a failure feedback picture', '添加失败反馈配图'),
    'permissions': ('The game may use', '游戏能用的'),
    'permission.save': ('Save progress', '存档'),
    'permission.haptics': ('Haptics', '震动'),
    'age': ('Age rating', '适合年龄'),
    'stubPlay.badge': ('Sample round (local stand-in)', '示例试玩（本地占位）'),
    'stubPlay.pass %lld': ('Pass score: %lld', '过关分数 %lld 分'),
    'stubPlay.score': ('Score 1 point', '得 1 分'),
    'stubPlay.end': ('End the round', '结束这一局'),
    'stubPlay.success': ('Success', '成功'),
    'stubPlay.failure': ('Failure', '失败'),
    'stubPlay.again': ('Play again', '再玩一次'),
    'publish.submitted': ('Sent for review; players see it once approved', '已提交审核，通过后玩家可见'),
    'draft.saved': ('Draft saved on this device', '草稿已保存在本机'),
    'issue.game': ('No game imported yet', '还没导入游戏'),
    'issue.passScore': ("The pass score isn't one of the options", '过关分数不在可选范围'),
}


def unit(value):
    return {'stringUnit': {'state': 'translated', 'value': value}}


# Keys an earlier run of this script wrote that the UI no longer uses.
RETIRED = ['feedback.reward', 'feedback.step2 %lld', 'check.payment', 'check.size', 'check.review']


def main():
    path = ROOT / 'Resources/Localizable.xcstrings'
    catalog = json.loads(path.read_text(encoding='utf-8'))
    strings = catalog['strings']
    for suffix in RETIRED:
        strings.pop(P + suffix, None)
    for suffix, (en, zh) in S.items():
        entry = strings.setdefault(P + suffix, {'extractionState': 'manual', 'localizations': {}})
        entry.setdefault('localizations', {})
        entry['localizations']['en'] = unit(en)
        entry['localizations']['zh-Hans'] = unit(zh)
    path.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    print(f'{len(S)} external-game strings written')


if __name__ == '__main__':
    main()
