import Foundation

/// MP `pages/templatedetail/shelf/index.js` `decorateTopic` / `decorateGame` and `shelf/art.js` + `shelf/game-covers.js`
/// card copy. The mini-program composes these strings in JS, so the Chinese text is ported verbatim here (with an English
/// pair, the same zh/en convention as `DiscoveryShelfTag`) and the app picks one by locale.
public enum TemplateShelfCardCopy {
    public struct Pair: Equatable {
        public let zh: String
        public let en: String
        public init(_ zh: String, _ en: String) { self.zh = zh; self.en = en }
        public func text(chinese: Bool) -> String { chinese ? zh : en }
    }

    /// MP topic-detail `chapterNo` (index.js:27): a chapter name starting with 「第」 carries its own number.
    public static let selfOrdinalPrefix = "第"

    // MARK: Topic cards (shelf/index.js:45-68)

    /// `typeName`: `productType === 1` is 城市定向, anything else 自由探索.
    public static func topicType(_ productType: Int?) -> Pair {
        productType == 1 ? Pair("城市定向", "City orienteering") : Pair("自由探索", "Free exploration")
    }
    /// `typeCls` 'city' / 'free'.
    public static func topicIsCity(_ productType: Int?) -> Bool { productType == 1 }

    /// `fmtSec`: whole minutes rounded; nothing under half a minute; 「N 分钟」 under an hour, else 「H 小时」 plus 「M 分」.
    public static func duration(seconds: Int?) -> Pair? {
        let minutes = Int((Double(seconds ?? 0) / 60).rounded())
        guard minutes > 0 else { return nil }
        if minutes < 60 { return Pair("\(minutes) 分钟", "\(minutes) min") }
        let hours = minutes / 60, rest = minutes % 60
        return Pair("\(hours) 小时" + (rest > 0 ? "\(rest) 分" : ""), "\(hours) h" + (rest > 0 ? " \(rest) min" : ""))
    }

    /// `meta`: 实验预览 (or 实验模板 on the merchant `light` shelf for an EXPERIMENTAL template), 「N 章」 only when there is
    /// more than one chapter, 「N 个玩法」, then the duration — joined by 「 · 」. The server status is the only source of the
    /// experimental mark; a missing status is neither experimental nor verified.
    public static func topicMeta(previewOnly: Bool, templateStatus: String?, chapterCount: Int, gameCount: Int?,
                                 totalSeconds: Int?, merchantShelf: Bool) -> Pair {
        var parts: [Pair] = []
        if previewOnly { parts.append(Pair("实验预览", "Experimental preview")) }
        else if merchantShelf && templateStatus == "EXPERIMENTAL" { parts.append(Pair("实验模板", "Experimental template")) }
        if chapterCount > 1 { parts.append(Pair("\(chapterCount) 章", "\(chapterCount) chapters")) }
        if let games = gameCount, games != 0 {
            parts.append(Pair("\(games) 个玩法", games == 1 ? "1 game" : "\(games) games"))
        }
        if let time = duration(seconds: totalSeconds) { parts.append(time) }
        return Pair(parts.map(\.zh).joined(separator: " · "), parts.map(\.en).joined(separator: " · "))
    }

    public static func topicMeta(_ item: DiscoveryTopicTemplate, merchantShelf: Bool) -> Pair {
        topicMeta(previewOnly: item.previewOnly, templateStatus: item.templateStatus, chapterCount: item.chapterCount,
                  gameCount: item.gameCount, totalSeconds: item.totalTime, merchantShelf: merchantShelf)
    }

    // MARK: Game cards (art.js GROUPS / FEATURED_GAMES, game-covers.js GAMES)

    /// `art.js` GROUPS: key, name and the prototype group colour (#FF9F0A / #0A84FF / #30D158 = system orange / blue / green).
    public enum Group: String, CaseIterable {
        case shop, team, city
        public var name: Pair {
            switch self {
            case .shop: return Pair("到店互动", "In-store")
            case .team: return Pair("小队协作", "Team play")
            case .city: return Pair("城市探索", "City exploration")
            }
        }
    }

    /// `game-covers.js` GAMES column 2: the play's shelf group.
    public static func group(_ title: String?) -> Group? {
        games[key(title)].flatMap { Group(rawValue: $0.group) }
    }
    /// `game-covers.js` GAMES column 3: the one-line short intro under the title (`r16__short`, `ap__short`, `gg__short`).
    public static func short(_ title: String?) -> Pair? { games[key(title)]?.short }

    /// `art.js` FEATURED_GAMES: the 玩法 tab hero blurb — a white lead sentence, then the grey rest.
    public static func featuredBlurb(_ title: String?) -> (lead: Pair, rest: Pair)? {
        featured[key(title)]
    }

    private static func key(_ title: String?) -> String { (title ?? "").trimmingCharacters(in: .whitespacesAndNewlines) }

    private static let games: [String: (group: String, short: Pair)] = [
        "今晚的暗号": ("shop", Pair("说出暗号拿奖励", "Say the code, get a reward")),
        "老板的秘密题": ("shop", Pair("答对店铺小问题", "Answer the shop's question")),
        "拍下这一刻": ("city", Pair("一张照片过关", "One photo to clear")),
        "收集这枚风味印章": ("shop", Pair("到店集印章", "Collect stamps in store")),
        "新品盲测局": ("shop", Pair("抢先试新品", "Try new items first")),
        "今日搭配任务": ("shop", Pair("搭出今日风格", "Style today's look")),
        "集合点亮": ("team", Pair("到点领身份", "Arrive and get a role")),
        "小队竞速点亮": ("team", Pair("抢先点亮目标", "Light the target first")),
        "街角谜题": ("city", Pair("找线索解暗号", "Find clues, crack the code")),
        "城市取景任务": ("city", Pair("按主题拍一张", "Shoot one on the theme")),
        "城市接力棒": ("team", Pair("解题传给下一队", "Solve and pass it on")),
        "今日角色任务": ("team", Pair("抽身份做任务", "Draw a role, do the task")),
        "招牌菜限时盲猜": ("shop", Pair("限时猜菜名", "Guess the dish in time")),
        "咖啡风味人格": ("shop", Pair("两题测风味", "Two questions, one flavour")),
        "分支故事接力": ("team", Pair("轮流讲故事", "Take turns telling the story")),
        "细节观察挑战": ("city", Pair("90 秒找细节", "Spot details in 90 seconds")),
        "一桌任务宾果": ("team", Pair("同桌破冰", "Break the ice at the table")),
        "小队能量接力": ("team", Pair("小队答题接力", "Team quiz relay")),
        "闭眼味觉师": ("shop", Pair("闭眼猜味道", "Taste with your eyes closed")),
        "沉默点单": ("shop", Pair("不说话点单", "Order without speaking")),
        "便利店调酒师": ("shop", Pair("调一杯起个名", "Mix a drink and name it")),
        "治愈音乐角": ("shop", Pair("听完一首歌", "Listen to one song")),
        "午夜电台": ("shop", Pair("只在深夜开放", "Open late at night only")),
        "低碳行动": ("city", Pair("步数换爪印", "Trade steps for paw prints")),
        "今日城市签": ("city", Pair("每天一张签", "One city card a day"))
    ]

    private static let featured: [String: (lead: Pair, rest: Pair)] = [
        "一桌任务宾果": (Pair("三项任务，一桌人。", "Three tasks, one table. "),
                    Pair("等餐时抽三张卡，同桌一起完成。", "Draw three cards while you wait and finish them together.")),
        "分支故事接力": (Pair("轮到你讲下一段。", "Your turn to tell the next part. "),
                    Pair("2–4 人接力，故事走向由你们决定。", "2–4 players take turns and decide where the story goes.")),
        "招牌菜限时盲猜": (Pair("60 秒猜出招牌。", "Guess the signature in 60 seconds. "),
                     Pair("看三条线索，抢先说出店里的招牌菜。", "Read three clues and be first to name the house special.")),
        "闭眼味觉师": (Pair("闭上眼，尝一口。", "Close your eyes and taste. "),
                   Pair("从四个选项里猜出杯里是什么。", "Pick what's in the cup from four options.")),
        "城市取景任务": (Pair("拍下今天的城市。", "Capture today's city. "),
                    Pair("按主题找画面，一张照片就过关。", "Find a shot on the theme; one photo clears it.")),
        "小队竞速点亮": (Pair("谁先到，谁点亮。", "First to arrive lights it. "),
                    Pair("和队友分头出发，抢先点亮目标点。", "Split up with your team and light the target first.")),
        "拍下这一刻": (Pair("把这一刻拍下来。", "Capture this moment. "),
                   Pair("一张照片，完成今天的城市任务。", "One photo completes today's city task.")),
        "咖啡风味人格": (Pair("测测你的咖啡人格。", "Find your coffee personality. "),
                    Pair("两道选择题，抽一张专属风味卡。", "Two choices draw your own flavour card."))
    ]
}
