#!/usr/bin/env python3
"""G8-journey sub-lane S: writes Resources/ParityG8JourneyS.xcstrings.

Chinese copy is verbatim from the mini-program (chengyinhub-xcx, origin/feature/wave2-integrated-1130):
subpackageJourney/pages/settle, subpackageJourney/utils/share-card.js, pages/play/utils/route-card.js and the
roam / team / poi pages in the G5-journey scope. A separate table keeps this lane's keys out of the shared
Localizable.xcstrings. Idempotent; rewrites the table."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TABLE = ROOT / 'Resources' / 'ParityG8JourneyS.xcstrings'

# key: (en, zh-Hans)
S = {
    # key: (en, zh-Hans); zh-Hans verbatim from the mini-program (cite file:line in a comment)
    # components/cy/access-gate/index.wxml:12 (citynode-code guest gate)
    'g8js.voucher.login': ('Sign in to view', '登录后查看'),
    # subpackageRoam/components/cy/scene-roam-session/index.wxml:30
    'g8js.session.noTrack': ('No continuous track was recorded this time', '这次没有记录到连续轨迹'),
    # subpackageRoam/components/cy/scene-roam-session/index.wxml:34
    'g8js.session.replayPlaying %lld': ('Following your footprints · %lld%%', '正在沿足迹前进 · %lld%%'),
    # subpackageMember/components/cy/scene-roam-poi-detail/index.wxml:8
    'g8js.poi.role': ('Official spot · free place challenge', '官方据点 · 免费地点挑战'),
    # scene-roam-poi-detail/index.wxml:39
    'g8js.poi.offline': ('Spot offline; your history is kept', '节点已下线，保留历史记录'),
    'g8js.poi.offlineVoucher': ('Spot offline; your history is kept, and a checked-in coupon can still be shown', '节点已下线，保留历史记录，已打卡待核销的券仍可出码领取'),
    # scene-roam-poi-detail/index.wxml:40
    'g8js.poi.metaPhoto': ('Take a photo on site, answer what you see, collect the badge', '到场拍照，观察答题，收藏勋章'),
    # scene-roam-poi-detail/index.wxml:42
    'g8js.poi.photoPrivacy': ('The photo is only task proof and is never posted to reviews automatically.', '照片仅作任务凭证，不会自动公开到评价。'),
    # scene-roam-poi-detail/index.wxml:45
    'g8js.poi.badge.todo': ('Finish the challenge to collect this place badge', '完成挑战，收藏本地点探索勋章'),
    'g8js.poi.badge.done': ('Place challenge done; the badge is in your collection', '地点挑战已完成，勋章已进入我的收藏'),
    # scene-roam-poi-detail/index.wxml:80
    'g8js.poi.primary.completed': ('Challenge done', '挑战已完成'),
    'g8js.poi.primary.start': ('Start challenge', '开始挑战'),
    # scene-roam-poi-detail/index.wxml:3-4
    'g8js.poi.unavailable': ('Spot not open or offline', '节点未开放或已下线'),
    'g8js.poi.missing': ('This spot could not be found', '找不到这个节点'),
    'g8js.poi.backToMap': ('Back to map', '返回地图'),
    # scene-roam-poi-detail/index.wxml:57-58
    'g8js.poi.basicInfo': ('Basic info', '基本信息'),
    'g8js.poi.merchantName': ('Shop name', '商家名称'),
    'g8js.poi.brandStory': ('Brand story', '品牌故事'),
    # subpackageRoam/nearby/index.wxml:34
    'g8js.nearby.teamsChip': ('Theme teams', '主题队伍'),
    # subpackageRoam/utils/map-layers.js:30
    'g8js.nearby.allPlaces': ('All places', '全部地点'),
    'g8js.nearby.allShops': ('All shops', '全部商家'),
    # subpackageRoam/nearby/index.js:331 (headerText)
    'g8js.nearby.header.base': ('Nearby', '附近'),
    'g8js.nearby.header.teams %lld': (' · %lld teams', ' · %lld 支队伍'),
    'g8js.nearby.header.places %lld': (' · %lld places', ' · %lld 处地点'),
    'g8js.nearby.header.shops %lld': (' · %lld shops', ' · %lld 家商家'),
    'g8js.nearby.header.empty': ('Nearby · 0 spots', '附近 · 0 个节点'),
    # subpackageRoam/nearby/index.wxml:47 (rangeText = 范围 N 公里)
    'g8js.nearby.kmValue %@': ('%@ km', '%@ 公里'),
    'g8js.nearby.listHeader %@ %lld': ('Within %1$@ · %2$lld', '范围 %1$@内 · %2$lld 个'),
    # subpackageRoam/citystamp/index.wxml:45 (textarea aria-label)
    'g8js.stamp.noteLabel': ('Leave a line for the next person', '留一句给下一个人'),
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
