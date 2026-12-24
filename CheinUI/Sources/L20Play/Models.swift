import CheinDesign
import Foundation

/// Layout stands in for prototype sizes that have no CheinDesign token.
/// Media blocks are stacks of `CheinSpace.rowHeight` and `CheinSpace.sectionTop`.
enum PlayMeasure {
    static var map: CGFloat { CheinSpace.rowHeight * 5 }
    static var hero: CGFloat { CheinSpace.rowHeight * 5 + CheinSpace.sectionTop }
    static var tile: CGFloat { CheinSpace.rowHeight * 3 }
    static var medal: CGFloat { CheinSpace.rowHeight * 3 + CheinSpace.side }
    static var recap: CGFloat { CheinSpace.rowHeight * 3 + CheinSpace.sectionTop }
    static var code: CGFloat { CheinSpace.rowHeight * 3 }
    /// One page edge for the large title, the cards and the docked buttons, paper pages included (HTML: one edge).
    static func edge(paper: Bool) -> CGFloat { CheinSpace.side }
}

enum PlayKits {
    static let order = [
        "qa", "type", "branch", "hangman", "sort", "match", "classify", "accusation",
        "estimate", "random", "bingo", "note", "pref", "coop", "board", "photo",
        "scan", "reaction", "stopwatch", "countdown", "walk", "compass", "d20", "dice", "coin"
    ]

    /// `normal` (no kit picked) opens the first kit; any other id this build does not ship shows 需要更新 App.
    static func isKnown(_ id: String) -> Bool { id.isEmpty || id == "normal" || order.contains(id) }

    static let name: [String: String] = [
        "qa": "选项问答", "type": "文字问答", "branch": "分支剧情", "hangman": "逐字猜词",
        "sort": "排序", "match": "连线", "classify": "分类", "accusation": "指认",
        "estimate": "猜数字", "random": "抽卡", "bingo": "九宫格", "note": "留言",
        "pref": "偏好题组", "coop": "多人协作", "board": "排行榜", "photo": "拍照打卡",
        "scan": "扫码参与", "reaction": "变色就点", "stopwatch": "精准停表", "countdown": "倒计时",
        "walk": "计步挑战", "compass": "罗盘指向", "d20": "D20 三档难度", "dice": "掷骰子", "coin": "抛硬币"
    ]

    static let cat: [String: String] = [
        "qa": "问答", "type": "问答", "branch": "问答", "hangman": "问答",
        "sort": "推理", "match": "推理", "classify": "推理", "accusation": "推理",
        "estimate": "互动", "random": "互动", "bingo": "互动", "note": "互动",
        "pref": "互动", "coop": "互动", "board": "互动", "photo": "挑战",
        "scan": "营销", "reaction": "挑战", "stopwatch": "挑战", "countdown": "挑战",
        "walk": "挑战", "compass": "挑战", "d20": "决定", "dice": "决定", "coin": "决定"
    ]

    static let cats = ["问答", "推理", "互动", "挑战", "决定", "营销"]
}

struct ShopSpot: Identifiable {
    let id: Int
    let name: String
    let perk: String
    let photo: String
    var crowd: String { id == 1 ? "排队中，建议先去别家" : "可前往" }
    var waiting: String { id == 1 ? "6" : "2" }
    var minutes: String { id == 1 ? "25" : "—" }
}

enum Shops {
    static let all: [ShopSpot] = [
        ShopSpot(id: 0, name: "一只猫咖啡", perk: "白袜团长的第一个饭碗", photo: "ch-9914611"),
        ShopSpot(id: 1, name: "慎成里面包房", perk: "红砖里弄口的老面包", photo: "ch-9914612"),
        ShopSpot(id: 2, name: "嘉澜庭花店", perk: "第 48 页的花", photo: "ch-9914613"),
        ShopSpot(id: 3, name: "步高里书店", perk: "", photo: "cover-9913601"),
        ShopSpot(id: 4, name: "永嘉路照相馆", perk: "拍一张合照", photo: "cover-9914301"),
        ShopSpot(id: 5, name: "老洋房茶室", perk: "", photo: "cover-9914001")
    ]
}

enum OpenKind {
    case open, soon, closed
}

struct ExploreNode: Identifiable {
    let id: String
    let name: String
    let chapter: String
    let play: String
    let open: String
    let openKind: OpenKind
    let distance: String
    let hook: String
    let gameTitle: String
    let gameBody: String
    let kind: String
    let crowd: String?

    /// `img` of the node in `zz-platform.js` FE.nodes (path under `assets/`).
    var photo: String {
        switch id {
        case "n1": return "gameplay/ch-9914611.jpg"
        case "n2": return "gameplay/ch-9914612.jpg"
        case "n3": return "gameplay/ch-9914613.jpg"
        case "n4": return "gameplay/cover-9914301.jpg"
        case "n5": return "gameplay/cover-9914001.jpg"
        default: return "gameplay/cover-9913601.jpg"
        }
    }

    var actions: [String] {
        switch kind {
        case "choice": return ["选一个答案", "扫码到店", "拍照证明"]
        case "answer": return ["写下答案", "扫码到店", "拍照证明"]
        case "qr": return ["扫城瘾码", "拍照证明", "输入编号"]
        default: return ["拍照证明", "从相册选", "扫码到店"]
        }
    }
}

enum ExplorePack {
    static let title = "自由探索 · 城市附近发现"
    static let sub = "6 家小店 · 30 天内任意顺序"
    static let nodes: [ExploreNode] = [
        ExploreNode(id: "n1", name: "一只猫咖啡", chapter: "第一章", play: "手冲一杯 · 店猫陪坐", open: "营业中", openKind: .open, distance: "320 m", hook: "店猫芋圆认得常来的人，你还不算。坐满二十分钟它会过来闻你一下。", gameTitle: "店猫观察", gameBody: "在店里找到芋圆，拍一张它的照片。", kind: "photo", crowd: nil),
        ExploreNode(id: "n2", name: "慎成里面包房", chapter: "第二章", play: "下午茶套餐 · 葱油卷", open: "营业中", openKind: .open, distance: "540 m", hook: "下午三点出炉的葱油卷，五点前就卖完。", gameTitle: "猜面包", gameBody: "老板会给你一块切片，猜出它是哪一款。", kind: "choice", crowd: "排队中，建议先去别家"),
        ExploreNode(id: "n3", name: "嘉澜庭花店", chapter: "第三章", play: "一束小花 · 第 48 页", open: "即将打烊", openKind: .soon, distance: "780 m", hook: "门口一桶一桶的洋桔梗，店主会把第 48 页的诗夹进花里。", gameTitle: "第 48 页", gameBody: "翻到店里那本诗集的第 48 页，写下第一句。", kind: "answer", crowd: nil),
        ExploreNode(id: "n4", name: "永嘉路照相馆", chapter: "第四章", play: "一张老照片明信片", open: "营业中", openKind: .open, distance: "1.1 km", hook: "柜台抽屉里有一沓 1980 年代的底片，可以挑一张冲出来。", gameTitle: "扫码到店", gameBody: "扫柜台上的城瘾码，领一张明信片。", kind: "qr", crowd: nil),
        ExploreNode(id: "n5", name: "老洋房茶室", chapter: "第五章", play: "一壶单丛 · 花园位", open: "休息中", openKind: .closed, distance: "1.4 km", hook: "花园里那棵广玉兰比房子还老。", gameTitle: "闻香", gameBody: "三只杯子里各是什么茶？", kind: "choice", crowd: nil),
        ExploreNode(id: "n6", name: "步高里书店", chapter: "第六章", play: "旧书换书 · 一枚书签", open: "营业中", openKind: .open, distance: "1.6 km", hook: "带一本你读完的书来，可以换走架上任意一本。", gameTitle: "换一本书", gameBody: "拍下你换走的那本书的封面。", kind: "photo", crowd: nil)
    ]

    static func node(_ id: String) -> ExploreNode {
        nodes.first { $0.id == id } ?? nodes[0]
    }
}

struct Mate {
    let name: String
    let role: String
    let status: String
    let ticket: String
    var here: Bool { status.hasPrefix("在") }
}

enum Squad {
    static let people: [Mate] = [
        Mate(name: "老周", role: "领队", status: "在老码头", ticket: "已核销"),
        Mate(name: "阿柚", role: "", status: "离站 80 m", ticket: "已核销"),
        Mate(name: "林野", role: "", status: "离站 240 m", ticket: "待核销"),
        Mate(name: "探索者", role: "我", status: "在老码头", ticket: "已核销")
    ]
    static let stops = ["外滩源", "外白渡桥", "老码头", "十六铺", "董家渡"]
}

struct RecapFix {
    let mode: String
    let modeName: String
    let title: String
    let when: String
    let km: String
    let mins: String
    let line: String
    let glyph: String
    let stats: [(String, String)]
    let stamps: [String]?
    /// Seals collected on this run (`rec.stamps`); the recap lights that many discs (default 4) and the replay counts them (default 5).
    var seals: Int? = nil
}

enum Recaps {
    static let explore = RecapFix(mode: "explore", modeName: "自由探索", title: "城市附近发现", when: "昨天 15:20", km: "2.2", mins: "74", line: "6 家里体验了 4 家 · 集到 4 枚印章", glyph: "探", stats: [("4", "枚印章"), ("4/6", "家已体验"), ("2.2", "公里")], stamps: ExplorePack.nodes.map { String($0.name.prefix(4)) })
    static let monopoly = RecapFix(mode: "monopoly", modeName: "城市大富翁", title: "徐汇梧桐区", when: "12月9日", km: "1.8", mins: "35", line: "+64 城币 · 声望 +3 · 新占 1 店", glyph: "店", stats: [("+64", "城币"), ("+3", "声望"), ("1", "新占店铺")], stamps: nil)
    static let orient = RecapFix(mode: "orient", modeName: "城市定向", title: "老建筑年份线索", when: "12月7日", km: "3.2", mins: "96", line: "6/6 站 · 第 3 章 · 通关", glyph: "定", stats: [("6/6", "站点"), ("3", "章节"), ("1", "新邮票")], stamps: nil)
    static let score = RecapFix(mode: "score", modeName: "计分定向", title: "徐汇梧桐区定向", when: "12月2日", km: "2.6", mins: "41", line: "120 分 · 全场第 2", glyph: "分", stats: [("120", "总分"), ("5/5", "检查点"), ("第 2", "全场")], stamps: nil)

    static func forState(_ state: String) -> RecapFix {
        switch state {
        case "explore": return explore
        case "monopoly": return monopoly
        case "orient": return orient
        case "score": return score
        default: return explore
        }
    }
}

struct HubGame {
    let mode: String
    let title: String
    let en: String
    let tag: String
    let rule: String
    let ink: Ink
    let page: String
    /// `.r4-game` seal glyph and its one line (proto `zzzz-r4-1219f.js` GAMES).
    var glyph: String = ""
    var line: String = ""
    var lineEN: String = ""
}

enum HubGames {
    static let all: [HubGame] = [
        HubGame(mode: "orient", title: "城市定向", en: "CITY ORIENTEERING", tag: "主题路线 · 按顺序", rule: "跟着主题故事一站一站走：到点打卡、解谜，过章节门开下一章。也可以玩限时的计分定向。", ink: .warning, page: "play-session", glyph: "定", line: "跟着故事，一站一站解锁", lineEN: "Follow the story, one stop at a time"),
        HubGame(mode: "explore", title: "自由探索", en: "FREE EXPLORE", tag: "主题卡包 · 不分先后", rule: "拆开主题卡包，几家互补的店和地点一次发给你。想去哪家先去哪家，体验一家盖一枚章。", ink: .accent, page: "fe-play", glyph: "探", line: "几家好店，想去哪家先去哪家", lineEN: "A few good shops, in any order you like"),
        HubGame(mode: "monopoly", title: "城市大富翁", en: "CITY MONOPOLY", tag: "仅 App", rule: "街上的店就是地产格。到店拍照打卡占下它，别人来打卡付你租金；对手的店用 d20 挑战。", ink: .destructive, page: "monopoly", glyph: "店", line: "到店打卡，占下整条街", lineEN: "Check in at shops and take the whole street")
    ]

    static let rules: [String: [(String, String)]] = [
        "orient": [("主题路线", "按故事顺序走站点，下一站写在故事里。"), ("打卡", "到点 40 米内打卡，解谜或拍照完成本站。"), ("章节门", "每章结束有一座黑色三棱镜，过关进入下一章。"), ("计分定向", "检查点顺序不限，越快分越高。")],
        "explore": [("卡包", "每个主题是一包卡：拆开后，几家店和地点同时发到你面前。"), ("不分先后", "没有第几站，也不要求一天走完。想去哪家先去哪家。"), ("到店", "到店后出示核销码给商家扫，或完成店里的小任务。"), ("集章", "体验一家，卡面盖一枚章。集满就能领主题奖励。")],
        "monopoly": [("占店", "到店门口拍照打卡并停留 60 秒，空店就归你。"), ("租金", "别人来你的店打卡会付租金；你去别人的店也要付。"), ("声望", "去别人店打卡赚声望，可解锁挑战、发帖、收购报价。"), ("挑战", "对手的店用金色 d20 挑战，赢了就易主。"), ("风化", "7 天没人来，租金减半；15 天没人来，店会被收回。")]
    ]

    static let history: [RecapFix] = [Recaps.explore, Recaps.monopoly, Recaps.orient, Recaps.score]
}

struct ArrivalFix {
    let meters: Int
    let accuracy: Int
    let x: CGFloat
    let y: CGFloat
    let tone: Ink
    let tag: String
    let highlight: Bool
    let title: String
    let body: String
}

enum Arrivals {
    static let station = "老码头 · 第 3 站"
    static let address = "黄浦区中山南路 505 号"
    static let chapter = "第三章 · 老码头的灯"

    static let all: [String: ArrivalFix] = [
        "approaching": ArrivalFix(meters: 286, accuracy: 18, x: 0.30, y: 0.78, tone: .warning, tag: "还差 236 米", highlight: false, title: "往老码头走", body: "沿中山南路向南 236 米 · 红色铸铁路灯处"),
        "in-range": ArrivalFix(meters: 32, accuracy: 9, x: 0.49, y: 0.52, tone: .success, tag: "已在站点旁", highlight: true, title: "你已在站点旁", body: "绿圈就是站点范围。确认你就在门口，再按住盖印。"),
        "too-far": ArrivalFix(meters: 612, accuracy: 22, x: 0.14, y: 0.90, tone: .destructive, tag: "太远了", highlight: false, title: "离站点还太远", body: "现在离老码头 612 米，超出了 300 米的开局范围。到附近再试，或者换一条离你近的路线。"),
        "weak-gps": ArrivalFix(meters: 140, accuracy: 260, x: 0.40, y: 0.60, tone: .warning, tag: "定位不准", highlight: false, title: "定位不准", body: "现在的精度是 ±260 米，超过 200 米就无法判断你在哪。到开阔处等几秒，或直接扫现场的码到达。"),
        "guard": ArrivalFix(meters: 41, accuracy: 11, x: 0.48, y: 0.53, tone: .destructive, tag: "未通过平台核验", highlight: false, title: "本次到达未通过平台核验", body: "请重新获取定位，或使用现场扫码。此结果不是作弊判定。"),
        "appeal": ArrivalFix(meters: 41, accuracy: 11, x: 0.48, y: 0.53, tone: .warning, tag: "申诉中", highlight: false, title: "可以申诉", body: "可读取原局申诉资格并提交理由；当前尚未提交申诉。"),
        "appeal-sent": ArrivalFix(meters: 41, accuracy: 11, x: 0.48, y: 0.53, tone: .warning, tag: "申诉已提交", highlight: false, title: "申诉已提交", body: "人工复核一般 24 小时内完成，结果会出现在通知里。你可以先继续下一站，这一站的进度会保留。"),
        "pending": ArrivalFix(meters: 28, accuracy: 8, x: 0.49, y: 0.51, tone: .warning, tag: "结果待确认", highlight: true, title: "结果待确认", body: "网络不稳，服务器还没回复。我们不会把它当成失败。"),
        "passed": ArrivalFix(meters: 18, accuracy: 7, x: 0.50, y: 0.49, tone: .success, tag: "已到达", highlight: true, title: "已到达老码头", body: "第三章 · 老码头的灯 已解锁。故事会告诉你下一站。")
    ]
}

struct SensorKit {
    let id: String
    let title: String
    let detail: String
}

enum Sensors {
    static let kits: [SensorKit] = [
        SensorKit(id: "compass", title: "指南针", detail: "转到正北，找到钟楼的方向"),
        SensorKit(id: "shake", title: "摇一摇", detail: "用力摇，把信从瓶里摇出来"),
        SensorKit(id: "quiet", title: "静默", detail: "保持安静 10 秒，听见老码头的钟"),
        SensorKit(id: "steps", title: "数步数", detail: "沿河走 120 步"),
        SensorKit(id: "facedown", title: "扣下手机", detail: "把手机扣在桌上 15 秒，像在等一封信"),
        SensorKit(id: "tilt", title: "翻转卡片", detail: "把手机翻过来，看卡的背面")
    ]
}

enum BenefitUnits {
    static let rows: [(String, String, String)] = [
        ("第一章 · 红砖街角", "可用", "一杯手冲 · 店猫陪坐"),
        ("第二章 · 嘉澜庭", "已预约", "一束小花 · 第 48 页"),
        ("第三章 · 步高里", "已使用", "一张老照片明信片")
    ]
    static let stores = ["一只猫咖啡", "慎成里面包房", "嘉澜庭花店"]
    static let dates = ["12月13日 周五", "12月14日 周六", "12月15日 周日", "12月16日 周一"]
    static let times = ["10:00", "12:00", "14:00", "16:00", "18:00"]
}
