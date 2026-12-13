import Foundation
import CheinAssets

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
        guard let path, CheinAssets.exists(path) else { return nil }
        return path
    }
}

extension L17Project {
    var cover: String? { L17Pic.project(id) }
}

extension L17Topic {
    var cover: String? { L17Pic.topic(id) }
}

extension L17Game {
    var cover: String? { L17Pic.game(id: id, titleZH: title.zh) }
}

extension L17Theme {
    var cover: String? { L17Pic.theme(id) }
}

extension L17Node {
    var cover: String? { L17Pic.node(id) }
}

extension L17Chapter {
    var cover: String { L17Pic.chapter(id) }
}

extension L17Character {
    var face: String { L17Pic.face(id) }
}
