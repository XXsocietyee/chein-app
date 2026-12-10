#!/usr/bin/env python3
"""G5-journey parity lane: writes Resources/ParityG5Journey.xcstrings.

Chinese copy is verbatim from the mini-program (chengyinhub-xcx, origin/feature/wave2-integrated-1130):
subpackageJourney/pages/settle, subpackageJourney/utils/share-card.js, pages/play/utils/route-card.js and the
roam / team / poi pages in the G5-journey scope. A separate table keeps this lane's keys out of the shared
Localizable.xcstrings. Idempotent; rewrites the table."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TABLE = ROOT / 'Resources' / 'ParityG5Journey.xcstrings'

# key: (en, zh-Hans)
S = {
    # settle/index.wxml footer (overview) and the ticket-poster thumbnail
    'g5j.settle.rateAndShare5s': ('Rate and share in 5 seconds', '5 秒评价与分享'),
    'g5j.settle.ticketCaption': ('Tap to enlarge / save the ticket stub', '点击放大 / 保存纪念票根'),
    'g5j.settle.ticketA11y': ('View and save the memorial ticket poster', '查看并保存纪念票根海报'),
    # settle/index.js DEFAULT_DIMS + wxml st-dim / st-spoiler
    'g5j.settle.dim.story': ('Story & mood', '故事氛围'),
    'g5j.settle.dim.play': ('Gameplay', '互动玩法'),
    'g5j.settle.dim.route': ('Route & places', '路线实景'),
    'g5j.settle.dimScore %@ %lld': ('%1$@ %2$lld points', '%1$@ %2$lld 分'),
    'g5j.settle.spoiler': ('Contains spoilers (marked as a spoiler and folded)', '含剧透内容（标记 [剧透] 折叠防误看）'),
    'g5j.settle.spoilerA11y': ('Contains spoilers, folded automatically to protect others', '包含剧透，自动折叠保护他人'),
    # settle saveSharePoster / _savePosterPath
    'g5j.settle.savePoster': ('Save memorial poster', '保存纪念海报'),
    'g5j.settle.saving': ('Saving…', '正在保存…'),
    'g5j.settle.posterRendering': ('The poster is being made, one moment', '海报生成中，请稍候'),
    'g5j.settle.saved': ('Saved to Photos', '已保存到相册'),
    'g5j.settle.saveFailed': ("Couldn't save, try again", '保存失败，请重试'),
    'g5j.settle.photosTitle': ('Photos access needed', '需要相册权限'),
    'g5j.settle.photosBody': ('Saving the memorial poster needs Photos access. Turn on adding to Photos in Settings; it saves automatically when you come back.', '保存纪念海报需要相册权限，请在设置里打开「保存到相册」，回来会自动保存。'),
    'g5j.settle.openSettings': ('Open Settings', '去设置'),
    'g5j.settle.notNow': ('Not now', '暂不'),
    # share-card.js cardLines kicker / route-card.js ticket header
    'g5j.ticket.cleared': ('Cleared', '已通关'),
    'g5j.ticket.nodes %@': ('Stops %@', '节点 %@'),
    'g5j.ticket.score %lld': ('%lld pts', '%lld 分'),
    'g5j.ticket.rank %lld': ('No. %lld', '第 %lld 名'),
    # pages/play/poi-challenge/index.js _load (fix/1130-ui-b): res.msg || 地点暂时打不开
    'g5j.poi.cannotOpen': ("This place can't be opened right now", '地点暂时打不开'),
}


def unit(value):
    return {'stringUnit': {'state': 'translated', 'value': value}}


def main():
    strings = {}
    for key in sorted(S):
        en, zh = S[key]
        strings[key] = {'extractionState': 'manual', 'localizations': {'en': unit(en), 'zh-Hans': unit(zh)}}
    data = {'sourceLanguage': 'en', 'strings': strings, 'version': '1.0'}
    TABLE.write_text(json.dumps(data, ensure_ascii=False, indent=2, separators=(',', ': ')) + '\n', encoding='utf-8')
    print(f'{TABLE.relative_to(ROOT)}: {len(strings)} keys')


if __name__ == '__main__':
    main()
