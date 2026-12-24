import Foundation
import CheinAssets
import SwiftUI
import CheinDesign

/// Prototype pictures for the topics lane (`proto/pages/topic-template/_common.js`, `projects.js`,
/// `template.js`, `topic.js`). Paths are relative to `assets/`, exactly as the prototype writes them.
enum L17Pic {
    static func cover(_ slug: String) -> String { "topic-template/covers/" + slug + ".jpg" }
    static let routeCity = "topic-template/route_city_cover.jpg"
    static let avatar = "avatar.jpg"
    static let clubHero = "club_apply_hero.jpg"

    /// `D.projects[].cover` (+ pj8 from projects.js).
    static func project(_ id: String) -> String? {
        switch id {
        case "pj1", "tt1": return routeCity
        case "pj2": return cover("topic-fe-night")
        case "pj3": return cover("topic-fe-coffee")
        case "pj4": return cover("topic-old-movie")
        case "pj5": return "fe-night.jpg"
        case "pj6": return cover("game-detail-observation")
        case "pj7": return cover("game-relay")
        case "pj8": return cover("topic-life-backup")
        default:
            if id.hasPrefix("tt-") { return project(String(id.dropFirst(3))) }
            return nil
        }
    }

    /// `D.topics[].cover`.
    static func topic(_ id: String) -> String? {
        switch id {
        case "t1": return cover("topic-old-movie")
        case "t2": return cover("topic-flavor-tour")
        case "t3": return cover("topic-heat-escape")
        case "t4": return cover("topic-shanghai-slice")
        case "t5": return cover("topic-midlife-day")
        case "t6": return cover("topic-anomaly-coordinate")
        default: return nil
        }
    }

    /// `D.games[].cover` by id.
    private static let gameSlugs: [String: String] = [
        "g1": "game-detail-observation", "g2": "game-secret-question", "g3": "game-secret-code",
        "g4": "game-street-puzzle", "g5": "game-photo-moment", "g6": "game-blind-taste",
        "g7": "game-relay", "g8": "game-branch-story"
    ]

    /// template.js `SHELF_GAMES`: title → cover slug.
    private static let shelfSlugs: [String: String] = [
        "今晚的暗号": "secret-code", "老板的秘密题": "secret-question", "拍下这一刻": "photo-moment",
        "收集这枚风味印章": "flavor-stamp", "新品盲测局": "blind-test", "今日搭配任务": "style-mission",
        "集合点亮": "gather", "小队竞速点亮": "team-race", "街角谜题": "street-puzzle",
        "城市取景任务": "city-camera", "城市接力棒": "relay", "今日角色任务": "role-mission",
        "招牌菜限时盲猜": "signature-dish", "咖啡风味人格": "coffee-personality", "分支故事接力": "branch-story",
        "细节观察挑战": "detail-observation", "一桌任务宾果": "table-bingo", "小队能量接力": "team-energy",
        "闭眼味觉师": "blind-taste", "沉默点单": "silent-order", "便利店调酒师": "diy-drink",
        "治愈音乐角": "music-corner", "午夜电台": "midnight-radio", "低碳行动": "low-carbon",
        "今日城市签": "daily-city-sign", "音乐角落": "music-corner"
    ]

    static func game(id: String, titleZH: String) -> String? {
        // projects.js TPLS: the guide's 城市线索路线 template uses the route cover.
        if titleZH == "城市线索路线" { return routeCity }
        if let slug = shelfSlugs[titleZH] { return cover("game-" + slug) }
        if let slug = gameSlugs[id] { return cover(slug) }
        if id == "sg-music-corner" { return cover("game-music-corner") }
        return nil
    }

    /// template.js `THEMES`: id `st-<slug>` → `covers/topic-<slug>.jpg`; live topics fall back to `D.topics`.
    static func theme(_ id: String) -> String? {
        if id.hasPrefix("st-") { return cover("topic-" + String(id.dropFirst(3))) }
        return topic(id)
    }

    /// topic.js `TD.chapterImgs`.
    static func chapter(_ id: String) -> String {
        switch id {
        case "ch2": return cover("topic-time-pollution")
        case "ch3": return cover("topic-life-backup")
        default: return cover("topic-old-movie")
        }
    }

    static func chapter(index: Int) -> String {
        let all = ["ch1", "ch2", "ch3"]
        return chapter(all[max(0, min(index, all.count - 1))])
    }

    /// topic.js `TD.nodeImgs`.
    static func node(_ id: String) -> String? {
        switch id {
        case "n1": return cover("game-detail-observation")
        case "n2": return cover("game-secret-question")
        case "n3": return cover("game-music-corner")
        case "n4": return cover("game-street-puzzle")
        case "n5": return cover("game-secret-code")
        case "n6": return cover("game-photo-moment")
        default: return nil
        }
    }

    /// topic.js `TD.merchants[].img`.
    static func merchant(_ id: String) -> String {
        switch id {
        case "m2": return cover("topic-fe-coffee")
        case "m3": return cover("topic-fe-tea")
        default: return cover("topic-fe-craft")
        }
    }

    /// topic.js `TD.cast[].face`.
    static func face(_ id: String) -> String {
        switch id {
        case "c2": return cover("game-style-mission")
        case "c3": return cover("game-relay")
        default: return cover("game-midnight-radio")
        }
    }

    /// topic.js `TD.gallery`.
    static let gallery: [String] = [cover("topic-old-movie"), cover("topic-time-pollution"), cover("topic-life-backup")]

    /// projects.js appeal attachments / topic.js review & vote photo pool.
    static let photoPool: [String] = ["fe-night.jpg", "flavor-tour.jpg", "shanghai-slice.jpg", "city-camera.jpg", "heat-escape.jpg", "midlife-day.jpg"]

    static func usable(_ path: String?) -> String? {
        guard let path, CheinAssets.isBundled(path) else { return nil }
        return path
    }
}

extension L17Project {
    var cover: String? { liveCover ?? L17Pic.project(id) }
}

extension L17Topic {
    var cover: String? { L17LiveCache.covers[id] ?? L17Pic.topic(id) }
}

extension L17Game {
    var cover: String? {
        let own = L17Pic.game(id: id, titleZH: title.zh)
        #if DEBUG
        // A scripted live answer fills only a gap: it never replaces a cover the sample art already has.
        if own == nil { return L17Pic.liveSampleCover(title.zh) }
        #endif
        return own
    }
}

extension L17Theme {
    var cover: String? {
        let own = L17Pic.theme(id)
        #if DEBUG
        if own == nil { return L17Pic.liveSampleCover(key) ?? L17Pic.liveSampleCover(title.zh) }
        #endif
        return own
    }
}

extension L17Pic {
    /// A live row's cover: the server sends none for these rows, so nil, except a scripted answer's (DEBUG).
    static func liveRowCover(_ title: String) -> String? {
        #if DEBUG
        return liveSampleCover(title)
        #else
        return nil
        #endif
    }
}

extension L17Node {
    var cover: String? { L17Pic.node(id) }
}

extension L17Chapter {
    /// A live chapter shows its own picture, else its topic's cover, never sample art.
    var cover: String? {
        if let url = L17LiveCache.covers[id] { return url }
        guard id.hasPrefix("live-"), let cut = id.range(of: "-ch") else { return L17Pic.chapter(id) }
        return L17LiveCache.covers[String(id[id.startIndex..<cut.lowerBound])]
    }

    /// Server chapter time when sent, else the sum of its stops.
    var minutes: Int { L17LiveCache.chapterMinutes[id] ?? nodes.reduce(0) { $0 + $1.minutes } }
}

extension L17Character {
    var face: String { L17Pic.face(id) }
}

extension L17Pic {
    static func icon(_ name: String) -> String { "topic-template/" + name + ".png" }

    /// template.js `sec(A('3d/…' | 'cat/…'))`: section-heading icon for each heading symbol the lane uses.
    static func section(_ symbol: String) -> String? {
        switch symbol {
        case "book.closed": return icon("3d/book")
        case "list.number": return icon("cat/fun")
        case "magnifyingglass": return icon("3d/magnifier")
        case "building.2": return icon("cat/city")
        case "flashlight.on": return icon("3d/flashlight")
        case "shippingbox", "mappin.and.ellipse": return icon("cat/travel")
        case "lightbulb": return icon("3d/bulb")
        case "star": return icon("3d/star")
        default: return nil
        }
    }

    /// template.js `SCENE_ICON_RULES` → `cat/<key>.png`.
    private static let sceneRules: [([String], String)] = [
        (["运动", "健身", "徒步", "户外", "跑"], "sport"), (["科技", "数码", "电子"], "tech"),
        (["咖啡", "茶饮", "饮品"], "coffee"), (["美食", "烹饪", "餐", "吃"], "food"),
        (["娱乐", "游戏", "达人", "电竞"], "fun"), (["宠物"], "pet"), (["商务", "职场", "办公"], "biz"),
        (["世界", "旅行", "旅游"], "world"), (["出行", "交通", "驾"], "travel"),
        (["戏剧", "演出", "剧场", "表演", "话剧"], "stage"), (["文化", "历史", "人文", "博物", "古迹"], "culture"),
        (["设计", "美学", "艺术", "文艺", "手作"], "art"), (["衣物", "洗护", "服饰"], "cloth"),
        (["家政", "维修"], "repair"), (["亲子", "家庭", "儿童"], "family"), (["摄影", "拍照", "影像"], "photo"),
        (["城市", "街区", "城区", "商圈"], "city")
    ]

    static func scene(_ name: String) -> String {
        for (words, key) in sceneRules where words.contains(where: { name.contains($0) }) {
            return icon("cat/" + key)
        }
        return icon("cat/other")
    }
}

/// A prototype icon picture drawn `object-fit: contain`, or the SF symbol when it is not bundled.
struct L17PicIcon: View {
    let symbol: String
    let picture: String?
    var style: CheinTextStyle = .body
    var color: Color = CheinColor.textPrimary

    var body: some View {
        if let path = L17Pic.usable(picture) {
            CheinPicture(path, mode: .fit)
        } else {
            L17Icon(name: symbol, style: style, color: color)
        }
    }
}

extension L17Pic {
    /// template.js `TOPIC_TAG_GROUPS` / `GAME_TAG_GROUPS` icons (`cat/<icon>.png`).
    private static let topicTagIcons: [String: String] = [
        "explore": "city", "story": "culture", "survival": "other", "puzzle": "fun", "life": "repair",
        "scifi": "tech", "nostalgia": "stage", "calm": "coffee", "solo": "travel", "date": "art",
        "newcomer": "world", "local": "family", "t1h": "sport", "t2h": "photo", "halfday": "culture", "multiday": "world"
    ]
    private static let gameTagIcons: [String: String] = [
        "promo": "biz", "plugin": "city", "icebreak": "fun", "teambuild": "family", "riddle": "tech", "quiz": "culture",
        "blind": "food", "photo": "photo", "relay": "sport", "roleplay": "stage", "collect": "art", "silent": "other",
        "sport": "sport", "versus": "fun", "taste": "food", "music": "stage", "fashion": "cloth", "cafe": "coffee",
        "dining": "food", "bar": "world", "store": "biz", "street": "travel", "shop": "coffee", "team": "family", "city": "city"
    ]

    static func tag(_ key: String, game: Bool) -> String? {
        let name = game ? gameTagIcons[key] : topicTagIcons[key]
        return name.map { icon("cat/" + $0) }
    }
}
