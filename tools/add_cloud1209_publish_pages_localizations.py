#!/usr/bin/env python3
"""cloud-1209 publish-pages: strings for the publish/fabu and publish/temp parity pieces.

MP sources: chengyinhub-xcx pages/publish/fabu/index.wxml (story undo bar, 分支任务 / 图片组 cards, 待编排区,
录入地点) and pages/publish/temp/index.wxml (添加卡片, 在图上点出每个目标, 还没有添加玩法模块).

Idempotent. Appends missing keys to Resources/Localizable.xcstrings as text, so the rest of the catalog keeps its
exact bytes (no re-serialisation churn for the many open PRs that touch it).
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]

# key: (en, zh-Hans) or (en_plural_dict, zh-Hans)
S = {
    # temp/index.wxml:1559-1562 empty module list.
    'templateAuthor.modules.empty': ('No gameplay module yet', '还没有添加玩法模块'),
    'templateAuthor.modules.add': ('Add a module', '添加模块'),
    # TemplateAuthoringView labels that were locale.pick literals.
    'templateAuthor.r1209.preview': ('Preview', '查看预览'),
    'templateAuthor.r1209.highlights': ('Highlights', '玩法看点'),
    'templateAuthor.r1209.materials': ('Materials', '所需材料'),
    'templateAuthor.r1209.venueType': ('Venue type', '商铺类型'),
    'templateAuthor.r1209.categories': ('Categories', '玩法类别'),
    'templateAuthor.r1209.removeCategory': ('Remove category', '删除类别'),
    'templateAuthor.r1209.addCategory': ('Add category', '添加类别'),
    'templateAuthor.r1209.modules': ('Gameplay modules', '玩法模块'),
    'templateAuthor.r1209.participation': ('How players join', '玩家怎么参与'),
    'templateAuthor.r1209.choose': ('Choose', '选择'),
    'templateAuthor.r1209.gameplay': ('Gameplay', '玩法'),
    'templateAuthor.r1209.core': ('Core', '核心'),
    'templateAuthor.r1209.change': ('Change', '更换'),
    'templateAuthor.r1209.done': ('Done', '完成'),
    # TemplateAuthoringView locale.pick pairs the base re-introduced (lane-rebase).
    'templateAuthor.r1209.select': ('Select', '请选择'),
    'templateAuthor.r1209.templateInfo': ('Template info', '模板信息'),
    'templateAuthor.r1209.gameRules': ('Game rules', '玩法规则'),
    'templateAuthor.r1209.categoryNumber %lld': ('Category #%lld', '类别 #%lld'),
    'templateAuthor.r1209.allModulesAdded': ('Every module is already added', '全部模块已添加'),
    'templateAuthor.r1209.leave': ('Leave', '退出'),
    'templateAuthor.r1209.on': ('On', '已开启'),
    'templateAuthor.r1209.off': ('Off', '未开启'),
    # TemplateAuthoringView optional module rows and 玩家怎么参与 modes (were hard-coded Chinese).
    'templateAuthor.r1209.module.reward': ('Completion reward', '完成奖励'),
    'templateAuthor.r1209.module.story': ('Stop story', '节点剧情'),
    'templateAuthor.r1209.module.voice': ('Voice announcement', '语音播报'),
    'templateAuthor.r1209.module.feedback': ('Result feedback', '结果反馈'),
    'templateAuthor.r1209.module.tools': ('Tools & advanced settings', '工具与高级设置'),
    'templateAuthor.r1209.join.direct': ('Start right away', '直接进入'),
    'templateAuthor.r1209.join.direct.detail': ('Players open the stop and start playing', '玩家点开节点即可直接开始'),
    'templateAuthor.r1209.join.scan': ('Scan to join', '扫码参与'),
    'templateAuthor.r1209.join.scan.detail': ('Scanning the on-site QR code starts the game', '扫描现场二维码后触发玩法'),
    'templateAuthor.r1209.join.gps': ('Arrive to unlock', '到达定位'),
    'templateAuthor.r1209.join.gps.detail': ('Unlocks once players reach the set location', '到达指定定位范围后解锁'),
    # fabu index.wxml:821-825, index.js:2347 已移到第 N 位 / 撤销.
    'projectStory.undo.moved %lld': ('Moved to spot %lld', '已移到第 %lld 位'),
    'projectStory.undo.deleted': ('Deleted', '已删除'),
    'projectStory.undo.action': ('Undo', '撤销'),
    # fabu index.wxml:586-597 分支任务 card.
    'projectStory.branch.noQuestion': ('Write the question players answer', '还没写问题'),
    'projectStory.branch.emptyOption': ('Branch not written yet', '还没写这条分支'),
    # fabu index.wxml:574-584 图片组 card.
    'projectStory.gallery.filled %lld %lld': ('%1$lld of %2$lld picked', '已选 %1$lld/%2$lld 张'),
    # fabu index.wxml:228-249 待编排区.
    'projectPending.count %lld': ({'one': '%lld material not in a chapter yet', 'other': '%lld materials not in a chapter yet'},
                                  '%lld 个素材尚未进入章节'),
    'projectPending.heading': ('Pending', '待编排区'),
    'projectPending.state.ready': ('Place set · waiting for a chapter', '地点已设置 · 待归入章节'),
    'projectPending.state.needsPlace': ("Needs a place · can't publish yet", '待选地点 · 不能发布'),
    # fabu index.wxml:211, 232 录入地点 / 继续录入地点.
    'projectPlaceCapture.enter': ('Add a place', '录入地点'),
    'projectPlaceCapture.continue': ('Add another place', '继续录入地点'),
    'projectPlaceCapture.title': ('Add a place', '录入地点'),
    'projectPlaceCapture.note': ('Save the place now and put it into a chapter later.',
                                 '先把地点录进来，之后再放进章节。'),
}


def unit(value):
    return {'stringUnit': {'state': 'translated', 'value': value}}


def entry(en, zh):
    if isinstance(en, dict):
        en_loc = {'variations': {'plural': {k: unit(v) for k, v in en.items()}}}
    else:
        en_loc = unit(en)
    return {'extractionState': 'manual', 'localizations': {'en': en_loc, 'zh-Hans': unit(zh)}}


def main():
    path = ROOT / 'Resources/Localizable.xcstrings'
    text = path.read_text(encoding='utf-8')
    strings = json.loads(text)['strings']
    missing = [k for k in S if k not in strings]
    if not missing:
        print('cloud-1209 publish-pages strings already present')
        return
    tail = '\n  },\n  "version"'
    at = text.rfind(tail)
    assert at > 0, 'catalog layout changed'
    chunks = []
    for key in missing:
        body = json.dumps(entry(*S[key]), ensure_ascii=False, indent=2, separators=(',', ' : '))
        body = '\n'.join('    ' + line if i else line for i, line in enumerate(body.split('\n')))
        chunks.append('    ' + json.dumps(key, ensure_ascii=False) + ' : ' + body)
    text = text[:at] + ',\n' + ',\n'.join(chunks) + text[at:]
    json.loads(text)
    path.write_text(text, encoding='utf-8')
    print(f'{len(missing)} cloud-1209 publish-pages strings written')


if __name__ == '__main__':
    main()
