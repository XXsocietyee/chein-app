#!/usr/bin/env python3
"""Adds the cloud-1209 strings-play runtime strings to Resources/Localizable.xcstrings. Idempotent."""
import json
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
from cloud1209_catalog_merge import CATALOG, merge

S = {
    # App/PlayPrefabRuntimeView.swift: scene kicker and mood chip (PrefabSceneEditorialMeta)
    'playx.prefab.meta.kicker.prologue': ('Prefab Life · Prologue', '预制人生 · 序章'),
    'playx.prefab.meta.kicker.register': ('Newborn registration', '新生儿登记'),
    'playx.prefab.meta.kicker.boot': ('System boot', '系统启动'),
    'playx.prefab.meta.kicker.walk': ('Stop 1', '第 1 站'),
    'playx.prefab.meta.kicker.hall': ('On site', '在现场'),
    'playx.prefab.meta.kicker.birth': ('01 Birth', '01 出生'),
    'playx.prefab.meta.kicker.dream1': ('The first dream', '第一个梦'),
    'playx.prefab.meta.kicker.learning': ('02 Learning', '02 学习'),
    'playx.prefab.meta.kicker.dream2': ('The second dream', '第二个梦'),
    'playx.prefab.meta.kicker.career': ('It felt like a single blink', '好像只是眨了一下眼'),
    'playx.prefab.meta.kicker.work': ('03 Work', '03 工作'),
    'playx.prefab.meta.kicker.dream3': ('The third dream', '第三个梦'),
    'playx.prefab.meta.kicker.flow': ('Finale · Identity archive', '终章 · 身份归档'),
    'playx.prefab.meta.cosmos.none': ('Nothing', '无'),
    'playx.prefab.meta.cosmos.waking': ('Waking', '醒来'),
    'playx.prefab.meta.cosmos.city': ('City', '城市'),
    'playx.prefab.meta.cosmos.afternoon': ('Afternoon', '午后'),
    'playx.prefab.meta.cosmos.chalkDust': ('Chalk dust', '粉笔灰'),
    'playx.prefab.meta.cosmos.stillness': ('Stillness', '静止'),
    'playx.prefab.meta.cosmos.blink': ('Blink', '眨眼'),
    'playx.prefab.meta.cosmos.fluorescent': ('Fluorescent light', '日光灯'),
    # App/PlayPrefabRuntimeView.swift: choice card tags
    'playx.prefab.tag.direct': ('Same path', '沿原路'),
    'playx.prefab.tag.luck': ('Luck +1', '幸运 +1'),
    'playx.prefab.tag.keepGoing': ('Keep going', '继续前进'),
    'playx.prefab.tag.luckPhoto': ('Luck +1 · Photo', '幸运 +1 · 拍照'),
    'playx.prefab.tag.checkInPhoto': ('On-site check-in · Photo', '现场签到 · 拍照'),
    'playx.prefab.tag.observe': ('Observe', '观察'),
    'playx.prefab.tag.thoughtAfternoon': ('Thought · Afternoon', '念头 · 午后'),
    'playx.prefab.tag.silence': ('Silence', '沉默'),
    'playx.prefab.tag.windowView': ('Window view', '窗外影像'),
    'playx.prefab.tag.ledger': ('Into the log', '写入台账'),
    'playx.prefab.tag.quiz %lld': ('Q%lld/3', '题 %lld/3'),
    'playx.prefab.tag.logObservation': ('Log it', '记录观察'),
    'playx.prefab.tag.rule9': ('Rule DC 9', '规则 DC 9'),
    'playx.prefab.tag.rule10': ('Rule DC 10', '规则 DC 10'),
    'playx.prefab.tag.lookOutside': ('Look outside', '看向窗外'),
    'playx.prefab.tag.flow10': ('Flow DC 10', '心流 DC 10'),
    'playx.prefab.tag.flow11': ('Flow DC 11', '心流 DC 11'),
    'playx.prefab.tag.skip': ('Skip', '跳过'),
    'playx.prefab.tag.lookAway': ('Look away', '移开目光'),
    'playx.prefab.tag.precision10': ('Precision DC 10', '精确 DC 10'),
    'playx.prefab.tag.pin': ('Pin the spot', '贴上坐标'),
    'playx.prefab.tag.career': ('Career', '职业'),
    'playx.prefab.tag.comply': ('Comply', '顺从'),
    'playx.prefab.tag.screenPhoto': ('Screen slice · Photo', '屏幕切片 · 拍照'),
    # App/PlayPrefabRuntimeView.swift: identity card, ending guide and share text
    'playx.prefab.identity.archive %@': ('Identity file · %@', '身份档案 · %@'),
    'playx.prefab.share.anonymous': ('Anonymous walker', '匿名行者'),
    'playx.prefab.share.header %@': ('Prefab Life identity archive · %@', '《预制人生》身份归档 · %@'),
    'playx.prefab.share.button %@': ('Share identity title “%@”', '分享身份称号「%@」'),
    'playx.prefab.ending.current': ('Your current lean', '当前倾向'),
    'playx.prefab.share.quote.0': ('“Look, I am standing straight, my hands by my sides.”', '“你看，我现在站得直直的，双手贴在裤缝边。”'),
    'playx.prefab.share.quote.1': ('“A younger you takes over. They stand straighter than you.”', '“接手的是一个更年轻的你。他站得比你更直。”'),
    'playx.prefab.share.quote.2': ('“The world allows you to exist, but will not fully accept you.”', '“世界允许你存在，却不会完全接纳你。”'),
    'playx.prefab.share.quote.3': ('“Unattached, the mind arises.”', '“他无所住，生其心。”'),
    'playx.prefab.share.quote.4': ('“Look. I am standing straight.” Then it walks out of the screen.', '“你看。我现在站得直直的。”——然后它走出了屏幕。'),
    'playx.prefab.share.quote.5': ('“V1.9. Begin.”', '“V1.9 · 开始吧。”'),
    # App/PlayHUD.swift: HUD distance (PlayHUDGeometry.distanceText)
    'playHUD.distance.m %lld': ('%lld m', '%lld 米'),
    'playHUD.distance.km %@': ('%@ km', '%@ 公里'),
    # App/PlayHUD.swift: in-play operating system sheet (CYPlayOperatingSystemSheet)
    'playHUD.os.privateBuild': ('PRIVATE BUILD / Only you can see this', 'PRIVATE BUILD / 仅自己可见'),
    'playHUD.os.title': ('My new-life operating system', '我的新生活操作系统'),
    'playHUD.os.currentStop': ('Current stop', '当前任务站'),
    'playHUD.os.progress': ('Progress', '任务进度'),
    'playHUD.os.exploring': ('Exploring now', '探索进行中'),
    'playHUD.os.quickControls': ('Quick controls', '快捷控制台'),
    'playHUD.os.hint.subtitle': ("See this stop's hint ladder", '查看当前站线索阶梯'),
    'playHUD.os.clues.title': ('Stops & clues', '站点与线索'),
    'playHUD.os.backpack.title': ('Explorer backpack', '探索背包'),
    'playHUD.os.backpack.subtitle': ('Items, clues and stats', '道具、线索与状态值'),
    'playHUD.os.team.title': ('Team channel', '队伍频道'),
    'playHUD.os.team.subtitle': ('Live sync with your team', '与队友实时同步'),
    'playHUD.os.tools.subtitle': ('Chapters & display settings', '章节与界面偏好'),
    'playHUD.os.safety.title': ('Safety help', '安全求助'),
    'playHUD.os.safety.subtitle': ('Emergency tips, pause anytime', '紧急指引与随时暂停'),
    'playHUD.os.safetyCard.title': ('Explore safely', '安全探索指引'),
    'playHUD.os.safetyCard.body': (
        'Watch for traffic and keep to well-lit streets at night. If you feel unwell or something unexpected happens, '
        'pause the route right away and head to a bright public place. In an emergency, call 110 / 120.',
        '城市探索优先注意交通与夜间照明。如遇不适或突发状况，请立即暂停路线并前往明亮公共场所；紧急情况请拨打 110 / 120。'),
    'playHUD.os.tags': ('Explorer profile tags', '探索画像标签'),
    'playHUD.os.revoke': ('Revoke', '撤回'),
    'playHUD.os.results': ('Stop results', '节点结果'),
    'playHUD.os.next7Days': ('Next 7 days', '未来 7 天'),
    'playHUD.os.next30Days': ('Next 30 days', '未来 30 天'),
    'playHUD.os.anchors %lld': ('3 km life circle · %lld anchors', '3km 生活圈 · %lld 个锚点'),
    # App/PlayGameStageViews.swift: PlayKitIssueReportMenu subtle label
    'playkit.issue.subtleLabel': ('Having trouble? Report issue', '遇到问题？反馈异常'),
    # App/ChapterStoryView.swift: audio transcript line
    'chapterStory.transcript.line %@': ('Transcript: %@', '文字稿：%@'),
}

PLURAL_EN = {
    'playHUD.os.anchors %lld': ('3 km life circle · %lld anchor', '3 km life circle · %lld anchors'),
}

if __name__ == '__main__':
    merge(S, 'cloud-1209 strings-play runtime')
    catalog = json.loads(CATALOG.read_text(encoding='utf-8'))
    for key, (one, other) in PLURAL_EN.items():
        catalog['strings'][key]['localizations']['en'] = {'variations': {'plural': {
            'one': {'stringUnit': {'state': 'translated', 'value': one}},
            'other': {'stringUnit': {'state': 'translated', 'value': other}},
        }}}
    CATALOG.write_text(json.dumps(catalog, ensure_ascii=False, indent=2, separators=(',', ' : ')) + '\n', encoding='utf-8')
