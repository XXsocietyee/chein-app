#!/usr/bin/env python3
"""Adds the cloud-1209 strings-play album strings to Resources/Localizable.xcstrings. Idempotent.

Covers App/PlayKitAlbumView.swift (V11 bingo, sticker book, silent order, blind taste and music
corner mini-games). PlayRewardBadgeViews.swift and PlayInPlayTools.swift only switched to
LocaleDisplay.list / LocaleDisplay.distance and need no new keys.
"""
import json
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
from cloud1209_catalog_merge import CATALOG, merge

S = {
    # Bingo
    'playkit.v11.bingo.title': ('City Bingo', '城市九宫格'),
    'playkit.v11.bingo.cell.cafe': ('Corner café aroma', '拐角咖啡香'),
    'playkit.v11.bingo.cell.doorplate': ('Old building plaque', '老建筑门牌'),
    'playkit.v11.bingo.cell.neon': ('Street neon sign', '街头霓虹灯'),
    'playkit.v11.bingo.cell.chalkboard': ('Handwritten chalkboard', '手写小黑板'),
    'playkit.v11.bingo.cell.light': ('Window light', '窗边一束光'),
    'playkit.v11.bingo.cell.cat': ('A street cat', '路遇一只猫'),
    'playkit.v11.bingo.cell.sign': ('Quirky shop sign', '特色招牌字'),
    'playkit.v11.bingo.cell.bookshop': ('Indie bookshop', '独立小书店'),
    'playkit.v11.bingo.cell.photo': ('A photo together', '同框合张影'),
    'playkit.v11.bingo.lineReward': ('Complete a line to check in and unlock', '连成一线即可打卡解锁'),
    'playkit.v11.bingo.cell %lld': ('Square %lld', '格 %lld'),
    'playkit.v11.bingo.lines %lld': ('%lld lines done', '已连成 %lld 条线'),
    'playkit.v11.bingo.hint': ('Tap a square when its task is done. Three in a row wins!', '轻点完成对应任务，三格一线即达标'),
    'playkit.v11.bingo.progress %lld': ('%lld / 9 done', '已完成 %lld / 9'),
    'playkit.v11.bingo.linesBadge %lld': ('%lld lines!', '%lld 线达成'),
    'playkit.v11.bingo.claim': ('Claim bingo progress', '领取九宫格进度'),
    # Sticker book
    'playkit.v11.stickerBook.title': ('My City Stickers', '我的城市贴纸'),
    'playkit.v11.stickerBook.hint': ('Tap an empty slot to place your city sticker', '轻点空槽贴上你的城市贴纸'),
    'playkit.v11.stickerBook.collect': ('Save the whole sticker book', '收好整册贴纸'),
    'playkit.v11.stickerBook.empty': ('Empty slot', '待贴上'),
    'playkit.v11.sticker.cafe.title': ('Afternoon latte', '午后拿铁'),
    'playkit.v11.sticker.cafe.subtitle': ('Corner coffee stand', '街角咖啡站'),
    'playkit.v11.sticker.vinyl.title': ('Vinyl record', '黑胶唱片'),
    'playkit.v11.sticker.vinyl.subtitle': ('Indie record shop', '独立唱片行'),
    'playkit.v11.sticker.neon.title': ('Night neon', '夜色霓虹'),
    'playkit.v11.sticker.neon.subtitle': ('Old-street signs', '老街招牌'),
    'playkit.v11.sticker.camera.title': ('Film shutter', '胶片快门'),
    'playkit.v11.sticker.camera.subtitle': ('Light and shadow keepsake', '光影留念'),
    'playkit.v11.sticker.book.title': ('Pocket bookmark', '口袋书签'),
    'playkit.v11.sticker.book.subtitle': ('Quiet bookshop', '安静书局'),
    'playkit.v11.sticker.tram.title': ('City roam', '城市漫游'),
    'playkit.v11.sticker.tram.subtitle': ('Memories along the line', '沿线记忆'),
    # Silent order
    'playkit.v11.silentOrder.eyebrow': ('Silent order · Staff witness', '沉默点单 · 店员见证制'),
    'playkit.v11.silentOrder.orderTitle': ('An iced Americano, please · Light ice', '请给我一杯冰美式 · 少冰'),
    'playkit.v11.silentOrder.orderDetail': ('No talking! Hold this high-contrast card up to the staff and order with gestures.',
                                            '全程不出声，把这张高对比卡片举给店员看并配合手势点单'),
    'playkit.v11.silentOrder.preset.icedAmericano': ('Iced Americano · Light ice', '一杯冰美式 · 少冰'),
    'playkit.v11.silentOrder.preset.oatLatte': ('Hot latte · Oat milk', '热拿铁 · 换燕麦奶'),
    'playkit.v11.silentOrder.preset.sparkling': ('Sparkling Americano · Add lemon', '气泡美式 · 加柠檬'),
    'playkit.v11.silentOrder.preset.pourOver': ('Pour-over · Staff pick', '手冲单品 · 店员推荐'),
    'playkit.v11.silentOrder.spoke': ('You spoke this round', '本轮已出声'),
    'playkit.v11.silentOrder.silent': ('Silent all the way · Thanks, staff!', '全程静音 · 谢谢店员'),
    'playkit.v11.silentOrder.elapsed %@': ('Performing for %@', '已表演 %@'),
    'playkit.v11.silentOrder.giveUp': ('Give up and speak', '认输说话'),
    'playkit.v11.silentOrder.witnessed': ('Staff witnessed it', '店员已见证'),
    # Blind taste
    'playkit.v11.blindTaste.eyebrow': ('Eyes-closed taster · Blind tasting challenge', '闭眼味觉师 · 盲品挑战'),
    'playkit.v11.blindTaste.title': ('Trust your first sip: pick the flavors you taste', '凭第一口直觉，勾选你尝到的风味'),
    'playkit.v11.blindTaste.mysteryAnswer': ('Ethiopia · Washed, white florals and citrus', '埃塞俄比亚 · 水洗白花与柑橘调'),
    'playkit.v11.blindTaste.note.citrus': ('Citrus acidity', '柑橘果酸'),
    'playkit.v11.blindTaste.note.caramel': ('Caramel and nuts', '焦糖坚果'),
    'playkit.v11.blindTaste.note.floral': ('White florals', '白花清香'),
    'playkit.v11.blindTaste.note.chocolate': ('Dark chocolate finish', '黑巧尾韵'),
    'playkit.v11.blindTaste.note.smoky': ('Smoky wood', '烟熏木质'),
    'playkit.v11.blindTaste.note.tea': ('Sweet tea notes', '清甜茶感'),
    'playkit.v11.blindTaste.step.closeEyes': ('Close your eyes', '闭眼'),
    'playkit.v11.blindTaste.step.sip': ('Take a sip', '小口品尝'),
    'playkit.v11.blindTaste.step.pick': ('Pick flavors', '选风味'),
    'playkit.v11.blindTaste.answer': ('The mystery flavor', '风味谜底'),
    'playkit.v11.blindTaste.record %@': ('Your gut picks: %@', '你的直觉记录：%@'),
    'playkit.v11.blindTaste.submit': ('Submit tasting notes', '提交品鉴笔记'),
    'playkit.v11.blindTaste.reveal': ('Reveal the mystery flavor', '揭晓风味谜底'),
    # Music corner
    'playkit.v11.musicCorner.eyebrow': ('Feel-good music corner', '治愈音乐角'),
    'playkit.v11.musicCorner.trackTitle': ('Rainy Night Corner Radio', '雨夜街角电台'),
    'playkit.v11.musicCorner.artistLine': ("The owner's secret playlist", '店主私藏歌单'),
    'playkit.v11.musicCorner.lyricPrompt': ('Put on your headphones and listen to this melody by the window', '戴上耳机，在窗边听完这一段旋律'),
    'playkit.v11.musicCorner.pause': ('Pause', '暂停播放'),
    'playkit.v11.musicCorner.play': ('Play', '开始播放'),
    'playkit.v11.musicCorner.checkIn': ('Check in at the music corner', '完成音乐角打卡'),
}

PLURALS = {
    'playkit.v11.bingo.lines %lld': ('%lld line done', '%lld lines done'),
    'playkit.v11.bingo.linesBadge %lld': ('%lld line!', '%lld lines!'),
}


def unit(value):
    return {'stringUnit': {'state': 'translated', 'value': value}}


def add_plurals():
    catalog = json.loads(CATALOG.read_text(encoding='utf-8'))
    for key, (one, other) in PLURALS.items():
        catalog['strings'][key]['localizations']['en'] = {'variations': {'plural': {'one': unit(one), 'other': unit(other)}}}
    CATALOG.write_text(json.dumps(catalog, ensure_ascii=False, indent=2, separators=(',', ' : ')) + '\n', encoding='utf-8')


if __name__ == '__main__':
    merge(S, 'cloud-1209 strings-play album')
    add_plurals()
