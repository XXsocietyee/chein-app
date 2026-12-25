import Foundation
import CheinDesign
import CheinRoute

struct L17Node: Identifiable {
    let id: String
    var name: CheinCopy
    var address: CheinCopy
    var game: CheinCopy
    var gameID: String
    var minutes: Int
    var symbol: String
    /// Live: the server node id (merchant apply `nodeId`); 0 for samples.
    var serverNodeID: Int = 0
}

struct L17Chapter: Identifiable {
    let id: String
    var title: CheinCopy
    var story: CheinCopy
    /// Live topics only: the server keeps this chapter locked for the viewer (QA-207).
    var locked = false
    var nodes: [L17Node]
}

struct L17Project: Identifiable {
    let id: String
    var kind: String
    var title: CheinCopy
    var status: String
    var when: CheinCopy
    var address: CheinCopy?
    var signups: Int
    var views: Int
    var invite: Bool = false
    var reason: CheinCopy?
    var uses: Int = 0
    var minutes: Int = 0
    var market: String = "none"
    var shortStatus: CheinCopy = L17Copy("", "")
    var price: Int = 39
    var sold: Int = 0
    var acceptsApplications: Bool = false
    var symbol: String
    /// A live row's own cover (server address or bundled path); nil for the samples, whose art is `L17Pic.project`.
    var liveCover: String? = nil
    /// False when the live row has no sign-up / view count (the figure is left out).
    var signupsKnown: Bool = true
    var viewsKnown: Bool = true
}

struct L17Doc: Identifiable {
    let id: String
    var title: CheinCopy
    var summary: CheinCopy
    var time: CheinCopy
    var blocks: [L17Block]
}

enum L17Block {
    case paragraph(CheinCopy)
    case heading(CheinCopy)
    case bullets([CheinCopy])
    case link(CheinCopy, String)
}

struct L17Income: Identifiable {
    let id: String
    var event: Int
    var title: CheinCopy
    var date: CheinCopy
    var income: Bool
    /// Empty when the server sent no amount.
    var amount: String
    /// Currency code from the server; nil for the samples and when it sent none (read as CNY).
    var currency: String? = nil
}

struct L17Game: Identifiable {
    let id: String
    var title: CheinCopy
    var short: CheinCopy
    var group: String
    var minutes: Int
    var people: CheinCopy
    var difficulty: CheinCopy
    var uses: Int
    var symbol: String
    var lead: CheinCopy?
    var rest: CheinCopy?
    /// Server rating text; nil when the live read omitted it.
    var rating: String? = nil
}

struct L17Theme: Identifiable {
    let id: String
    var key: String
    var title: CheinCopy
    var subtitle: CheinCopy
    var kind: CheinCopy
    var productType: Int
    var minutes: Int
    var chapters: Int
    var games: Int
    var author: CheinCopy
    var official: Bool
    var symbol: String
}

struct L17Topic: Identifiable {
    let id: String
    var title: CheinCopy
    var subtitle: CheinCopy
    var type: CheinCopy
    var price: Int
    var hours: Int
    var nodes: Int
    var sold: Int
    var rating: Double
    var author: CheinCopy
    var city: CheinCopy
    var symbol: String
    var look: CheinCopy
    /// Route length in km; 0 when the topic sends none (the 公里 stat is left out).
    var km: Double = 0
}

enum L17Data {
    /// Samples are for previews, CheinHost and tests only. With a live session (or in Release) an empty or unread
    /// live list stays empty, so the page shows its empty state instead of prototype content.
    static var showsSamples: Bool {
        #if DEBUG
        // A `@live` host state draws what Release draws: no sample fallbacks.
        if L17Live.sampleScenario != nil { return false }
        #endif
        return CheinData.samplesAllowed
    }

    /// The live chapters of the page on screen (topic or theme detail), else the samples.
    static var chapters: [L17Chapter] {
        // The key is set only for a live topic / theme; one without chapters must not show the sample chapters.
        if let key = L17LiveCache.chaptersKey { return L17LiveCache.chapters[key] ?? [] }
        return showsSamples ? sampleChapters : []
    }

    /// A live page (`chaptersKey` set) whose server sent no chapters: callers show none, not the samples.
    static var liveChapterless: Bool {
        guard let key = L17LiveCache.chaptersKey else { return false }
        return L17LiveCache.chapters[key]?.isEmpty ?? true
    }

    static let sampleChapters: [L17Chapter] = [
        L17Chapter(
            id: "ch1",
            title: L17Copy("第一章 · 门牌上的年份", "Chapter 1 · The year on the house number"),
            story: L17Copy("老城厢的门牌藏着建筑落成的年份。找到它们，拼出第一条线索。", "House numbers in the old city quarter hide the year each building was completed. Find them and piece together the first clue."),
            nodes: [
                L17Node(id: "n1", name: L17Copy("思南公馆", "Sinan Mansions"), address: L17Copy("复兴中路 505 号", "505 Middle Fuxing Road"), game: L17Copy("细节观察", "Detail spotting"), gameID: "g1", minutes: 30, symbol: "eye"),
                L17Node(id: "n2", name: L17Copy("周公馆", "Zhou Residence"), address: L17Copy("思南路 73 号", "73 Sinan Road"), game: L17Copy("秘密问答", "Secret Q&A"), gameID: "g2", minutes: 25, symbol: "questionmark.bubble")
            ]
        ),
        L17Chapter(
            id: "ch2",
            title: L17Copy("第二章 · 消失的钟楼", "Chapter 2 · The vanished clock tower"),
            story: L17Copy("钟楼在 1937 年停摆。沿着钟声曾经传到的街道，找到它留下的痕迹。", "The clock tower stopped in 1937. Follow the streets the bell once reached and find the traces it left."),
            nodes: [
                L17Node(id: "n3", name: L17Copy("上海音乐厅", "Shanghai Concert Hall"), address: L17Copy("延安东路 523 号", "523 Yan'an East Road"), game: L17Copy("音乐角落", "Music corner"), gameID: "sg-music-corner", minutes: 30, symbol: "music.note"),
                L17Node(id: "n4", name: L17Copy("大世界", "The Great World"), address: L17Copy("西藏南路 1 号", "1 Xizang South Road"), game: L17Copy("街头拼图", "Street puzzle"), gameID: "g4", minutes: 35, symbol: "puzzlepiece")
            ]
        ),
        L17Chapter(
            id: "ch3",
            title: L17Copy("第三章 · 年轮的终点", "Chapter 3 · End of the growth rings"),
            story: L17Copy("最后一组数字指向外滩。把所有年份相加，就是答案。", "The last set of digits points to the Bund. Add up all the years to get the answer."),
            nodes: [
                L17Node(id: "n5", name: L17Copy("和平饭店", "Peace Hotel"), address: L17Copy("南京东路 20 号", "20 East Nanjing Road"), game: L17Copy("暗号接头", "Secret code meetup"), gameID: "g3", minutes: 30, symbol: "key"),
                L17Node(id: "n6", name: L17Copy("外滩信号塔", "Bund Signal Tower"), address: L17Copy("中山东二路 1 号", "1 Zhongshan East 2nd Road"), game: L17Copy("拍照时刻", "Photo moment"), gameID: "g5", minutes: 20, symbol: "camera")
            ]
        )
    ]

    static func slicedChapters(nodeBudget: Int) -> [L17Chapter] {
        var left = nodeBudget
        return chapters.compactMap { chapter in
            let take = min(chapter.nodes.count, max(0, left))
            left -= take
            guard take > 0 else { return nil }
            return L17Chapter(id: chapter.id, title: chapter.title, story: chapter.story, nodes: Array(chapter.nodes.prefix(take)))
        }
    }

    /// Live my-project rows once a provider answered, else the samples.
    static var projects: [L17Project] {
        if L17LiveCache.hasProjects {
            return ["topic", "activity", "template"].flatMap { L17LiveCache.projects[$0] ?? [] }
        }
        return showsSamples ? sampleProjects : []
    }

    static let sampleProjects: [L17Project] = [
        L17Project(id: "pj1", kind: "topic", title: L17Copy("城市线索路线", "City clue routes"), status: "进行中", when: L17Copy("", ""), address: nil, signups: 3, views: 28, price: 39, sold: 3, acceptsApplications: true, symbol: "map"),
        L17Project(id: "pj2", kind: "topic", title: L17Copy("外滩夜行档案", "Bund Night Walk archive"), status: "审核中", when: L17Copy("12月20日 – 12月31日", "Dec 20 – Dec 31"), address: nil, signups: 0, views: 4, symbol: "moon.stars"),
        L17Project(id: "pj3", kind: "topic", title: L17Copy("咖啡地图（草稿）", "Coffee map (draft)"), status: "草稿", when: L17Copy("", ""), address: nil, signups: 0, views: 0, symbol: "cup.and.saucer"),
        L17Project(id: "pj4", kind: "topic", title: L17Copy("旧书店漫游", "Used bookstore roaming"), status: "未通过", when: L17Copy("12月14日 全天", "Dec 14, all day"), address: nil, signups: 0, views: 2, reason: L17Copy("封面图包含第三方商标，请替换后重新提交", "The cover image contains a third-party trademark. Please replace it and resubmit"), symbol: "book.closed"),
        L17Project(id: "pj5", kind: "activity", title: L17Copy("外滩夜行 · 周五场", "Bund Night Walk · Friday session"), status: "报名中", when: L17Copy("12月12日 19:30—21:30", "Dec 12, 19:30–21:30"), address: L17Copy("外滩 · 中山东一路 1 号", "The Bund · 1 Zhongshan East 1st Road"), signups: 12, views: 140, price: 68, sold: 12, symbol: "calendar"),
        L17Project(id: "pj6", kind: "template", title: L17Copy("门牌年份观察", "Door plate year observation"), status: "已上架", when: L17Copy("", ""), address: nil, signups: 7, views: 96, uses: 8, minutes: 30, market: "on", shortStatus: L17Copy("通过", "Approved"), symbol: "eye"),
        L17Project(id: "pj7", kind: "template", title: L17Copy("夜跑接力（草稿）", "Night run relay (draft)"), status: "草稿", when: L17Copy("", ""), address: nil, signups: 0, views: 0, uses: 0, minutes: 20, market: "none", shortStatus: L17Copy("草稿", "Drafts"), symbol: "figure.run"),
        L17Project(id: "pj8", kind: "topic", title: L17Copy("思南路年份线索 · 第二站", "Sinan Road year clue · Stop 2"), status: "招募中", when: L17Copy("12月18日 – 1月3日", "Dec 18 – Jan 3"), address: nil, signups: 0, views: 0, invite: true, symbol: "flag")
    ]

    static let topicTemplates: [L17Project] = [
        L17Project(id: "tt1", kind: "topic-template", title: L17Copy("城市线索路线", "City clue routes"), status: "已上架", when: L17Copy("", ""), address: nil, signups: 0, views: 0, symbol: "map")
    ]

    static var docs: [L17Doc] {
        if let live = L17LiveCache.docs, !live.isEmpty || !showsSamples { return live }
        return showsSamples ? sampleDocs : []
    }

    static let sampleDocs: [L17Doc] = [
        L17Doc(
            id: "d1",
            title: L17Copy("新手上路指南", "Getting started guide"),
            summary: L17Copy("第一次玩城市定向？从买票到点亮第一站", "New to City Orienteering? From buying a ticket to lighting your first stop"),
            time: L17Copy("2026-11-20 10:00", "Nov 20, 2026, 10:00"),
            blocks: [
                .paragraph(L17Copy("城市定向把一座城拆成几站，每一站都有一个小玩法。到达地点后打开主题，按提示完成任务，就能解锁下一站。", "City Orienteering splits a city into stops, each with a small game. Open the theme on arrival and finish the task as prompted to unlock the next stop.")),
                .heading(L17Copy("开始之前", "Before you start")),
                .bullets([
                    L17Copy("在首页挑一条主题，买票后它会出现在「我的票夹」。", "Pick a theme on Home. After you buy a ticket, it appears in your ticket wallet."),
                    L17Copy("出发当天打开定位，第一站附近会自动亮起。", "Turn on location on the day. The area near the first stop lights up automatically."),
                    L17Copy("和朋友组队时，每个人都需要一张票。", "When teaming up with friends, everyone needs a ticket.")
                ]),
                .heading(L17Copy("遇到问题", "Having trouble")),
                .paragraph(L17Copy("某一站卡住了，可以点「求助」查看提示；店铺关门或地址变动，在站点页点「反馈」，我们会尽快处理。", "If you're stuck on a stop, tap \"Help\" for hints. If a shop is closed or the address changed, tap \"Report\" on the stop page and we'll handle it quickly."))
            ]
        ),
        L17Doc(
            id: "d2",
            title: L17Copy("自由探索怎么玩", "How Free Explore works"),
            summary: L17Copy("没有固定顺序，按自己的节奏走", "No fixed order. Go at your own pace"),
            time: L17Copy("2026-11-18 16:30", "Nov 18, 2026, 16:30"),
            blocks: [
                .paragraph(L17Copy("自由探索没有固定路线。主题会给出一组站点，你可以按任意顺序到访，每到一站就盖一枚印章。", "Free Explore has no fixed route. The theme gives you a set of stops; visit them in any order and earn a stamp at each one.")),
                .paragraph(L17Copy("集齐指定数量的印章即可完成主题，领取", "Collect the set number of stamps to complete the theme and claim")),
                .link(L17Copy("城市印记", "City stamps"), "badges")
            ]
        ),
        L17Doc(
            id: "d3",
            title: L17Copy("漫游与城市印章", "Roam and city stamps"),
            summary: L17Copy("走过的街区会被点亮", "Blocks you've walked light up"),
            time: L17Copy("2026-11-02 09:15", "Nov 2, 2026, 09:15"),
            blocks: [
                .paragraph(L17Copy("开启漫游后，城瘾会记录你走过的街区，并在地图上点亮它们。在地标附近停留，还能收集城市印章。", "When Roam is on, Chein records the blocks you walk through and lights them up on the map. Stay near a landmark to collect city stamps."))
            ]
        )
    ]

    static var guideTemplates: [L17Game] {
        if let live = L17LiveCache.guideTemplates, !live.isEmpty || !showsSamples { return live }
        return showsSamples ? sampleGuideTemplates : []
    }

    static let sampleGuideTemplates: [L17Game] = [
        L17Game(id: "g1", title: L17Copy("城市线索路线", "City clue routes"), short: L17Copy("沿着老建筑的门牌年份，拼出城市年轮的线索", "Piece together the city's growth rings from the building numbers and years"), group: "city", minutes: 20, people: L17Copy("1-4 人", "1–4 people"), difficulty: L17Copy("简单", "Easy"), uses: 0, symbol: "map"),
        L17Game(id: "g5", title: L17Copy("拍照时刻", "Photo moment"), short: L17Copy("在指定机位复刻一张老照片", "Recreate an old photo from the marked spot"), group: "city", minutes: 15, people: L17Copy("1-8 人", "1–8 people"), difficulty: L17Copy("简单", "Easy"), uses: 1650, symbol: "camera"),
        L17Game(id: "g3", title: L17Copy("暗号接头", "Secret code meetup"), short: L17Copy("向店员说出暗号，换取线索卡", "Say the password to staff to get a clue card"), group: "shop", minutes: 10, people: L17Copy("2-6 人", "2–6 people"), difficulty: L17Copy("简单", "Easy"), uses: 742, symbol: "key")
    ]

    static let games: [L17Game] = [
        L17Game(id: "g1", title: L17Copy("细节观察", "Detail spotting"), short: L17Copy("在建筑上找到指定细节并拍照", "Find the specified detail on the building and photograph it"), group: "city", minutes: 20, people: L17Copy("1-4 人", "1–4 people"), difficulty: L17Copy("简单", "Easy"), uses: 1280, symbol: "eye"),
        L17Game(id: "g2", title: L17Copy("秘密问答", "Secret Q&A"), short: L17Copy("回答与地点有关的问题解锁下一站", "Answer a question about the place to unlock the next stop"), group: "city", minutes: 15, people: L17Copy("1-6 人", "1–6 people"), difficulty: L17Copy("中等", "Medium"), uses: 960, symbol: "questionmark.bubble"),
        L17Game(id: "g3", title: L17Copy("暗号接头", "Secret code meetup"), short: L17Copy("向店员说出暗号，换取线索卡", "Say the password to staff to get a clue card"), group: "shop", minutes: 10, people: L17Copy("2-6 人", "2–6 people"), difficulty: L17Copy("简单", "Easy"), uses: 742, symbol: "key"),
        L17Game(id: "g4", title: L17Copy("街头拼图", "Street puzzle"), short: L17Copy("收集碎片，拼出完整的街区地图", "Collect fragments to piece together the full neighborhood map"), group: "city", minutes: 30, people: L17Copy("1-4 人", "1–4 people"), difficulty: L17Copy("困难", "Hard"), uses: 503, symbol: "puzzlepiece"),
        L17Game(id: "g5", title: L17Copy("拍照时刻", "Photo moment"), short: L17Copy("在指定机位复刻一张老照片", "Recreate an old photo from the marked spot"), group: "city", minutes: 15, people: L17Copy("1-8 人", "1–8 people"), difficulty: L17Copy("简单", "Easy"), uses: 1650, symbol: "camera"),
        L17Game(id: "g6", title: L17Copy("盲品挑战", "Blind tasting challenge"), short: L17Copy("蒙眼品尝，猜出三种味道", "Blindfolded tasting; guess three flavors"), group: "shop", minutes: 20, people: L17Copy("2-6 人", "2–6 people"), difficulty: L17Copy("中等", "Medium"), uses: 388, symbol: "mouth"),
        L17Game(id: "g7", title: L17Copy("城市接力", "City relay"), short: L17Copy("小队分段接力完成路线", "Squad completes the route in relay segments"), group: "team", minutes: 40, people: L17Copy("4-12 人", "4–12 people"), difficulty: L17Copy("中等", "Medium"), uses: 214, symbol: "figure.run"),
        L17Game(id: "g8", title: L17Copy("分支剧情", "Branching story"), short: L17Copy("每个选择通往不同的结局", "Each choice leads to a different ending"), group: "team", minutes: 35, people: L17Copy("1-4 人", "1–4 people"), difficulty: L17Copy("困难", "Hard"), uses: 177, symbol: "book.closed")
    ]

    static var shelfGames: [L17Game] {
        if let live = L17LiveCache.shelfGames, !live.isEmpty || !showsSamples { return live }
        return showsSamples ? sampleShelfGames : []
    }

    static let sampleShelfGames: [L17Game] = [
        shelf("今晚的暗号", "Tonight's code word", "说出暗号拿奖励", "Say the code word, take the reward", "shop", "key", "对店员说出一句话。", "One line to the staff."),
        shelf("老板的秘密题", "The owner's secret", "答对店铺小问题", "Answer the shop's little question", "shop", "questionmark.bubble", nil, nil),
        shelf("拍下这一刻", "Capture this moment", "一张照片过关", "One photo clears it", "city", "camera", "把这一刻拍下来。", "Take a picture of this moment."),
        shelf("收集这枚风味印章", "Collect this flavor stamp", "到店集印章", "Stamp it in the shop", "shop", "seal", nil, nil),
        shelf("新品盲测局", "New-product blind test", "抢先试新品", "Try the new item first", "shop", "mouth", nil, nil),
        shelf("今日搭配任务", "Today's outfit task", "搭出今日风格", "Put together today's look", "shop", "tshirt", nil, nil),
        shelf("集合点亮", "Gather and light", "到点领身份", "Arrive and take a role", "team", "person.3", nil, nil),
        shelf("小队竞速点亮", "Squad race to light", "抢先点亮目标", "Light the target first", "team", "flag.checkered", "谁先到，谁点亮。", "Whoever arrives first lights it."),
        shelf("街角谜题", "Corner riddle", "找线索解暗号", "Find the clue, crack the code", "city", "puzzlepiece", nil, nil),
        shelf("城市取景任务", "City framing task", "按主题拍一张", "Shoot one frame for the theme", "city", "camera.viewfinder", "拍下今天的城市。", "Photograph the city today."),
        shelf("城市接力棒", "City baton", "解题传给下一队", "Solve it and pass it on", "team", "arrow.triangle.swap", nil, nil),
        shelf("今日角色任务", "Today's role", "抽身份做任务", "Draw a role and do the task", "team", "theatermasks", nil, nil),
        shelf("招牌菜限时盲猜", "Signature dish sprint", "限时猜菜名", "Name the dish before time runs out", "shop", "fork.knife", "60 秒猜出招牌。", "Sixty seconds to name the house dish."),
        shelf("咖啡风味人格", "Coffee flavor personality", "两题测风味", "Two questions, one flavor", "shop", "cup.and.saucer", "测测你的咖啡人格。", "Find your coffee personality."),
        shelf("分支故事接力", "Branching story relay", "轮流讲故事", "Take turns telling the story", "team", "text.book.closed", "轮到你讲下一段。", "Your turn for the next beat."),
        shelf("细节观察挑战", "Detail challenge", "90 秒找细节", "Find the detail in 90 seconds", "city", "eye", nil, nil),
        shelf("一桌任务宾果", "Table bingo", "同桌破冰", "Break the ice at the table", "team", "square.grid.3x3", "三项任务，一桌人。", "Three tasks, one table."),
        shelf("小队能量接力", "Squad energy relay", "小队答题接力", "The squad answers in relay", "team", "bolt", nil, nil),
        shelf("闭眼味觉师", "Eyes-closed taster", "闭眼猜味道", "Guess the taste with your eyes closed", "shop", "mouth", "闭上眼，尝一口。", "Close your eyes. Taste once."),
        shelf("沉默点单", "Silent order", "不说话点单", "Order without speaking", "shop", "speaker.slash", nil, nil),
        shelf("便利店调酒师", "Corner-store bartender", "调一杯起个名", "Mix a drink and name it", "shop", "wineglass", nil, nil),
        shelf("治愈音乐角", "Comfort music corner", "听完一首歌", "Stay for one song", "shop", "music.note", nil, nil),
        shelf("午夜电台", "Midnight radio", "只在深夜开放", "Open only after dark", "shop", "radio", nil, nil),
        shelf("低碳行动", "Low-carbon action", "步数换爪印", "Steps become paw prints", "city", "figure.walk", nil, nil),
        shelf("今日城市签", "Today's city slip", "每天一张签", "One slip a day", "city", "scroll", nil, nil)
    ]

    static var themes: [L17Theme] {
        if let live = L17LiveCache.themes, !live.isEmpty || !showsSamples { return live }
        return showsSamples ? sampleThemes : []
    }

    static let sampleThemes: [L17Theme] = [
        theme("st-treasure-hunter", "城市藏宝猎人", "外滩秘宝猎人", "Bund treasure hunter", "沿外滩寻找失落的藏宝图", "Hunt the Bund for a lost treasure map", 1, 150, 3, 6, "map"),
        theme("st-anomaly-coordinate", "异常事务局：不存在的坐标", "异常事务局：不存在的坐标", "Coordinates that should not exist", "城市里出现了不该存在的坐标", "Coordinates showed up that the city should not have", 1, 120, 3, 5, "scope"),
        theme("st-apocalypse-broadcast", "末日广播：最后一座中继站", "末日广播：最后一座中继站", "The last relay station", "在信号中断前找到最后的中继站", "Find the last relay before the signal dies", 1, 180, 3, 6, "antenna.radiowaves.left.and.right"),
        theme("st-time-pollution", "时间污染：被删除的今天", "时间污染：被删除的今天", "The deleted today", "把被删除的一天找回来", "Get the deleted day back", 1, 100, 3, 5, "clock.arrow.circlepath"),
        theme("st-flavor-tour", "风味巡游", "街头寻味猎人", "Street flavor hunter", "一条巷子一口味道", "One lane, one flavor", 2, 240, 4, 4, "fork.knife"),
        theme("st-midlife-day", "不惑之年", "四十岁出逃指南", "A guide to leaving at forty", "把一天过成一部短片", "Live one day like a short film", 2, 180, 4, 4, "film"),
        theme("st-prebuilt-life", "预制人生", "反预制人生实验", "An experiment against the script", "今天偏离标准答案一次", "Miss the standard answer once today", 2, 180, 4, 4, "square.dashed"),
        theme("st-heat-escape", "高温末日逃生", "高温末日逃生", "Heatwave escape", "浦东四座室内方舟", "Four indoor arks in Pudong", 2, 360, 4, 4, "sun.max"),
        theme("st-old-movie", "上海像一部旧电影", "苏州河胶片计划", "Suzhou Creek on film", "沿苏州河寻找四个镜头", "Find four shots along Suzhou Creek", 2, 300, 4, 4, "film.stack"),
        theme("st-life-backup", "生活不掉线", "城市离线生存册", "An offline survival booklet", "断网一下午，也能过得很好", "An afternoon offline can still be a good one", 1, 90, 2, 4, "wifi.slash"),
        theme("st-shanghai-slice", "上海生活切片", "魔都折叠切片", "Folded slices of the city", "把城市折成五个切面", "Fold the city into five slices", 1, 120, 3, 5, "square.split.2x2"),
        theme("st-midlife-forty", "四十正当时", "重启人生游乐场", "A playground for starting over", "给人生按一次重启键", "Hit restart on a life once", 2, 200, 4, 4, "arrow.clockwise"),
        theme("st-fe-move", "一起动起来", "城市多巴胺开跑", "A dopamine run through the city", "跑起来，城市就亮了", "Run, and the city lights up", 2, 90, 3, 3, "figure.run"),
        theme("st-fe-coffee", "咖啡散步", "梧桐咖啡漫游局", "Plane-tree coffee roam", "梧桐树下走三家店", "Three cafés under the plane trees", 2, 120, 3, 3, "cup.and.saucer"),
        theme("st-fe-tea", "茶里偷闲", "偷闲茶馆奇遇", "A stolen hour in a teahouse", "一壶茶的工夫", "The time it takes to finish a pot", 2, 100, 3, 3, "cup.and.heat.waves"),
        theme("st-fe-craft", "周末做点东西", "周末造物实验室", "Weekend making lab", "周末亲手做一件东西", "Make one thing with your hands this weekend", 2, 180, 3, 3, "hammer"),
        theme("st-fe-date", "今天认真约会", "心动双人漫游记", "A two-person side quest", "两个人的城市支线", "A city side quest for two", 2, 150, 3, 3, "heart"),
        theme("st-fe-friends", "朋友别只在群里", "逃离微信群面基局", "Leave the group chat", "把群聊搬到街上", "Move the group chat onto the street", 2, 160, 3, 3, "bubble.left.and.bubble.right"),
        theme("st-fe-style", "穿出新心情", "街头换装变身局", "A street costume change", "换一身衣服换一种心情", "Change clothes, change the mood", 2, 120, 3, 3, "tshirt"),
        theme("st-fe-night", "夜猫子城市生活", "午夜霓虹漫游者", "Midnight neon wanderer", "夜里的城市另有一张地图", "The city at night has another map", 2, 140, 3, 3, "moon.stars")
    ]

    /// Live catalog topics once a provider answered, else the samples.
    static var topics: [L17Topic] {
        let live: [L17Topic] = L17LiveCache.topicOrder.compactMap { L17LiveCache.topics[$0] }
        return live.isEmpty && showsSamples ? sampleTopics : live
    }

    static let sampleTopics: [L17Topic] = [
        L17Topic(id: "t1", title: L17Copy("老建筑年份线索", "Old Building Date Hunt"), subtitle: L17Copy("沿着城市年轮，找到建筑细节与街区故事", "Read the city's growth rings in building details and street stories"), type: L17Copy("城市定向", "City Orienteering"), price: 39, hours: 4, nodes: 6, sold: 128, rating: 4.8, author: L17Copy("城瘾官方", "Chein Official"), city: L17Copy("上海", "Shanghai"), symbol: "building.columns", look: L17Copy("城市", "City")),
        L17Topic(id: "t2", title: L17Copy("街头寻味猎人", "Street Food Hunter"), subtitle: L17Copy("一条巷子一口味道", "One alley, one flavor"), type: L17Copy("自由探索", "Free Explore"), price: 39, hours: 4, nodes: 5, sold: 342, rating: 4.9, author: L17Copy("寻味城市小队", "Taste the City squad"), city: L17Copy("上海", "Shanghai"), symbol: "fork.knife", look: L17Copy("纸本", "On paper")),
        L17Topic(id: "t3", title: L17Copy("高温末日逃生", "Heatwave Escape"), subtitle: L17Copy("浦东四座室内方舟", "Four indoor arks in Pudong"), type: L17Copy("自由探索", "Free Explore"), price: 59, hours: 6, nodes: 4, sold: 86, rating: 4.7, author: L17Copy("城瘾官方", "Chein Official"), city: L17Copy("上海", "Shanghai"), symbol: "sun.max", look: L17Copy("末世", "Apocalypse")),
        L17Topic(id: "t4", title: L17Copy("苏州河胶片计划", "Suzhou Creek Film Project"), subtitle: L17Copy("沿苏州河寻找四个镜头", "Find four shots along Suzhou Creek"), type: L17Copy("自由探索", "Free Explore"), price: 49, hours: 5, nodes: 4, sold: 64, rating: 4.6, author: L17Copy("苏州河摄影社", "Suzhou Creek Photo Club"), city: L17Copy("上海", "Shanghai"), symbol: "camera", look: L17Copy("星尘", "Stardust")),
        L17Topic(id: "t5", title: L17Copy("中年的一天", "A day in midlife"), subtitle: L17Copy("把一天过成一部短片", "Turn a day into a short film"), type: L17Copy("城市剧情", "City story"), price: 39, hours: 3, nodes: 5, sold: 51, rating: 4.5, author: L17Copy("城瘾官方", "Chein Official"), city: L17Copy("上海", "Shanghai"), symbol: "film", look: L17Copy("城市", "City")),
        L17Topic(id: "t6", title: L17Copy("异常坐标", "Anomalous coordinates"), subtitle: L17Copy("城市里出现了不该存在的坐标", "A coordinate that shouldn't exist appears in the city"), type: L17Copy("城市定向", "City Orienteering"), price: 0, hours: 2, nodes: 3, sold: 210, rating: 4.4, author: L17Copy("城瘾官方", "Chein Official"), city: L17Copy("上海", "Shanghai"), symbol: "scope", look: L17Copy("纸本", "On paper"))
    ]

    static let income: [L17Income] = [
        L17Income(id: "i1", event: 1, title: L17Copy("城市线索路线 · 门票分润", "City clue routes · Ticket revenue share"), date: L17Copy("今天", "Today"), income: true, amount: "23.40"),
        L17Income(id: "i2", event: 2, title: L17Copy("品牌合作 · 外滩夜行", "Brand collab · Bund Night Walk"), date: L17Copy("昨天", "Yesterday"), income: true, amount: "120.00"),
        L17Income(id: "i3", event: 3, title: L17Copy("提现", "Withdraw"), date: L17Copy("12月6日", "Dec 6"), income: false, amount: "200.00"),
        L17Income(id: "i4", event: 1, title: L17Copy("城市线索路线 · 门票分润", "City clue routes · Ticket revenue share"), date: L17Copy("12月5日", "Dec 5"), income: true, amount: "23.40"),
        L17Income(id: "i5", event: 2, title: L17Copy("品牌合作 · 咖啡地图", "Brand collab · Coffee map"), date: L17Copy("12月2日", "Dec 2"), income: true, amount: "86.00"),
        L17Income(id: "i6", event: 5, title: L17Copy("邀请奖励", "Invite rewards"), date: L17Copy("11月28日", "Nov 28"), income: true, amount: "10.00")
    ]

    static let moreIncome: [L17Income] = [
        L17Income(id: "i7", event: 1, title: L17Copy("老建筑年份线索 · 门票分润", "Old building year clues · ticket revenue share"), date: L17Copy("11月21日", "Nov 21"), income: true, amount: "31.20"),
        L17Income(id: "i8", event: 2, title: L17Copy("活动分润 · 苏州河胶片计划", "Event revenue share · Suzhou Creek Film Project"), date: L17Copy("11月18日", "Nov 18"), income: true, amount: "45.00")
    ]

    static let incomeSeries = [86.2, 140.0, 64.5, 212.8, 168.3, 262.8]
    static let withdrawSeries = [0.0, 100.0, 0.0, 300.0, 0.0, 200.0]
    static let months: [CheinCopy] = [
        L17Copy("7月", "Jul"), L17Copy("8月", "Aug"), L17Copy("9月", "Sep"),
        L17Copy("10月", "Oct"), L17Copy("11月", "Nov"), L17Copy("12月", "Dec")
    ]
    static let sources: [(CheinCopy, Double, String)] = [
        (L17Copy("主题售卖", "Theme sales"), 46.8, "normal"),
        (L17Copy("活动分润", "Event revenue share"), 206, "brand"),
        (L17Copy("邀请奖励", "Invite rewards"), 10, "normal")
    ]

    static let balance = "1,286.40"
    static let withdrawable = 1086.40

    static let regs: [(String, CheinCopy, CheinCopy, CheinCopy, String)] = [
        ("r1", L17Copy("阿柚", "Ayou"), L17Copy("12月9日 20:14", "Dec 9, 20:14"), L17Copy("已付款", "Paid"), "39.00"),
        ("r2", L17Copy("林小舟", "Lin Xiaozhou"), L17Copy("12月8日 13:02", "Dec 8, 13:02"), L17Copy("已核销", "Redeemed"), "39.00"),
        ("r3", L17Copy("Momo", "Momo"), L17Copy("12月6日 09:47", "Dec 6, 09:47"), L17Copy("已付款", "Paid"), "39.00")
    ]

    static func project(_ id: String) -> L17Project {
        let pool = projects
        // Not-found ids land on a sample only as a non-optional placeholder; live pages gate on their own read.
        return pool.first { $0.id == id } ?? pool.first ?? sampleProjects[0]
    }

    static func game(_ id: String?) -> L17Game {
        if let id, let live = L17LiveCache.games[id] { return live }
        let pool = games + shelfGames + guideTemplates
        if let id, let found = pool.first(where: { $0.id == id }) { return found }
        if !showsSamples {
            return L17Game(id: id ?? "", title: L17Copy("", ""), short: L17Copy("", ""), group: "city", minutes: 0, people: L17Copy("", ""), difficulty: L17Copy("", ""), uses: 0, symbol: "sparkles")
        }
        return games[0]
    }

    static func theme(_ id: String?) -> L17Theme {
        if let id, let found = themes.first(where: { $0.id == id }) { return found }
        return themes.first ?? sampleThemes[0]
    }

    static func topic(_ id: String?) -> L17Topic {
        if let id, let live = L17LiveCache.topics[id] { return live }
        let pool = topics
        if let id, let found = pool.first(where: { $0.id == id }) { return found }
        return pool.first ?? sampleTopics[0]
    }

    /// Prototype `findTopicAny(undefined)` resolves to the first live topic.
    static var previewTheme: L17Theme {
        let topic = topics.first ?? sampleTopics[0]
        return L17Theme(
            id: topic.id,
            key: topic.id,
            title: topic.title,
            subtitle: topic.subtitle,
            kind: topic.type,
            productType: 1,
            minutes: topic.hours * 60,
            chapters: showsSamples ? 3 : chapters.count,
            games: topic.nodes,
            author: topic.author,
            official: true,
            symbol: topic.symbol
        )
    }

    static func doc(_ id: String?) -> L17Doc {
        if let id, let found = docs.first(where: { $0.id == id }) { return found }
        return docs.first ?? sampleDocs[0]
    }

    static func detail(of game: L17Game) -> L17GameDetail {
        let title = game.title.zh
        let method: Int
        if title.contains("观察") || title.contains("宾果") || title.contains("人格") || title.contains("盲") || title.contains("签") || title.contains("味") {
            method = 3
        } else if title.contains("暗号") || title.contains("秘密") || title.contains("谜") || title.contains("接力") || title.contains("故事") || title.contains("剧情") {
            method = 1
        } else if title.contains("拍") || title.contains("取景") || title.contains("照") {
            method = 0
        } else {
            method = 0
        }
        let methodName: CheinCopy
        let question: CheinCopy?
        let options: [CheinCopy]
        switch method {
        case 3:
            methodName = L17Copy("选择题验证", "Multiple-choice verification")
            if title.contains("观察") {
                question = L17Copy("门楣上刻着的建成年份是哪一年？", "What year is carved on the lintel?")
                options = [L17Copy("1912 年", "1912"), L17Copy("1924 年", "1924"), L17Copy("1930 年", "1930"), L17Copy("1937 年", "1937")]
            } else if title.contains("味") || title.contains("盲") || title.contains("菜") || title.contains("宾果") {
                question = L17Copy("杯里的第一种味道是什么？", "What's the first flavor in the cup?")
                options = [L17Copy("柑橘", "Citrus"), L17Copy("焦糖", "Caramel"), L17Copy("茉莉", "Jasmine"), L17Copy("烟熏", "Smoky")]
            } else {
                question = L17Copy("你更想在哪种时刻喝一杯？", "At what moment would you rather have a drink?")
                options = [L17Copy("清晨出门前", "Early morning before heading out"), L17Copy("午后发呆时", "When you're zoning out in the afternoon"), L17Copy("傍晚散步后", "After the evening stroll"), L17Copy("深夜收工后", "After finishing work late at night")]
            }
        case 1:
            methodName = L17Copy("文字验证", "Text verification")
            question = title.contains("暗号")
                ? L17Copy("对店员说出今晚的暗号", "Tell the staff tonight's code word")
                : L17Copy("这一站的答案是什么？", "What's the answer at this stop?")
            options = []
        default:
            if title.contains("拍") || title.contains("取景") || title.contains("照") {
                methodName = L17Copy("拍照验证", "Photo verification")
            } else {
                methodName = L17Copy("定位验证", "Location verification")
            }
            question = nil
            options = []
        }
        let scenes: [CheinCopy]
        let icons: [String]
        let materials: [CheinCopy]
        switch game.group {
        case "shop":
            scenes = [L17Copy("咖啡茶饮", "Coffee and tea"), L17Copy("美食餐饮", "Food and dining"), L17Copy("城市街区", "City blocks")]
            icons = ["cup.and.saucer", "fork.knife", "building.2"]
            materials = [L17Copy("任务卡", "Task card"), L17Copy("店铺小礼品", "Shop freebie"), L17Copy("印章", "Stamps")]
        case "team":
            scenes = [L17Copy("娱乐游戏", "Entertainment & gaming"), L17Copy("亲子家庭", "Families"), L17Copy("商务团建", "Corporate team building")]
            icons = ["gamecontroller", "figure.2.and.child.holdinghands", "briefcase"]
            materials = [L17Copy("队伍号码牌", "Team number bib"), L17Copy("计时器", "Timer"), L17Copy("任务卡", "Task card")]
        default:
            scenes = [L17Copy("城市街区", "City blocks"), L17Copy("摄影拍照", "Photography"), L17Copy("文化历史", "Culture and history")]
            icons = ["building.2", "camera", "building.columns"]
            materials = [L17Copy("手机", "Phone"), L17Copy("充电宝", "Power bank")]
        }
        let ratingValue = 4.4 + Double((game.uses % 6)) / 10
        let rating = String(format: "%.1f", ratingValue)
        let comments = max(1, game.uses / 9)
        let descZH = "\(game.lead?.zh ?? game.short.zh)\(game.rest?.zh ?? "。")把「\(game.title.zh)」放进你的路线或门店活动里：玩家到点后打开任务卡，按规则完成就能点亮这一站。适合 \(game.people.zh) 一起玩，单局约 \(game.minutes) 分钟，不需要额外搭建场地，店员只要记住一句话就能接待。"
        let descEN = "\(game.lead?.en ?? game.short.en) \(game.rest?.en ?? "") Drop “\(game.title.en)” into a route or a shop event. Players open the task card on arrival and light the stop when they finish. It suits \(game.people.en), takes about \(game.minutes) minutes, and needs no extra set. Staff only have to remember one line."
        let rules: [CheinCopy] = [
            L17Copy("到达节点后打开任务卡，先读完本关说明", "After reaching the stop, open the quest card and read this level's instructions first"),
            L17Copy("按提示完成「\(game.title.zh)」任务：\(game.short.zh)", "Follow the prompt for “\(game.title.en)”: \(game.short.en)"),
            method == 0
                ? L17Copy("在指定位置拍照或定位打卡，提交给系统核验", "Take a photo or check in at the set spot and submit for verification")
                : L17Copy("提交答案，系统即时核验对错", "Submit your answer for instant checking"),
            L17Copy("通过后点亮节点，领取下一条线索或奖励", "Once approved, the stop lights up and you get the next clue or reward"),
            L17Copy("超时未完成可以跳过，本关不计入通关勋章", "If it times out you can skip. This stage doesn't count toward the clear badge")
        ]
        return L17GameDetail(
            description: L17Copy(descZH, descEN),
            rules: rules,
            method: method,
            methodName: methodName,
            question: question,
            options: options,
            scenes: scenes,
            sceneIcons: icons,
            materials: materials,
            rating: rating,
            comments: comments,
            story: L17Copy("我们想让玩家在十几分钟里，真正停下来看一眼身边的城市 —— 规则越简单，大家越愿意抬头。", "We want players to really stop and look at the city around them in just a dozen minutes. The simpler the rules, the more people look up.")
        )
    }

    static func money(_ value: Double) -> String {
        decimal(value, grouping: true)
    }

    /// Amount typed into the withdraw field. Grouping commas would fail `Double` parsing.
    static func plain(_ value: Double) -> String {
        decimal(value, grouping: false)
    }

    private static func decimal(_ value: Double, grouping: Bool) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = Locale(identifier: "en_US")
        formatter.usesGroupingSeparator = grouping
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 2
        return formatter.string(from: NSNumber(value: value)) ?? String(format: "%.2f", value)
    }

    private static func shelf(_ zh: String, _ en: String, _ shortZH: String, _ shortEN: String, _ group: String, _ symbol: String, _ leadZH: String?, _ leadEN: String?) -> L17Game {
        let def = group == "team"
            ? (25, L17Copy("小队 2-6 人", "Squad of 2-6"), L17Copy("中等", "Medium"))
            : group == "shop"
                ? (10, L17Copy("1-4 人", "1–4 people"), L17Copy("简单", "Easy"))
                : (15, L17Copy("单人可玩", "Playable solo"), L17Copy("简单", "Easy"))
        let index = zh.count
        return L17Game(
            id: "sg-\(en.lowercased().replacingOccurrences(of: " ", with: "-").replacingOccurrences(of: "'", with: ""))",
            title: L17Copy(zh, en),
            short: L17Copy(shortZH, shortEN),
            group: group,
            minutes: def.0,
            people: def.1,
            difficulty: def.2,
            uses: 120 + ((index * 137) % 900),
            symbol: symbol,
            lead: leadZH == nil ? nil : L17Copy(leadZH ?? "", leadEN ?? ""),
            rest: nil
        )
    }

    private static func theme(_ id: String, _ key: String, _ titleZH: String, _ titleEN: String, _ subZH: String, _ subEN: String, _ type: Int, _ minutes: Int, _ chapters: Int, _ games: Int, _ symbol: String) -> L17Theme {
        L17Theme(
            id: id,
            key: key,
            title: L17Copy(titleZH, titleEN),
            subtitle: L17Copy(subZH, subEN),
            kind: type == 1 ? L17Copy("城市定向", "City Orienteering") : L17Copy("自由探索", "Free Explore"),
            productType: type,
            minutes: minutes,
            chapters: chapters,
            games: games,
            author: L17Copy("城瘾", "Chein"),
            official: true,
            symbol: symbol
        )
    }
}

struct L17GameDetail {
    var description: CheinCopy
    var rules: [CheinCopy]
    var method: Int
    var methodName: CheinCopy
    var question: CheinCopy?
    var options: [CheinCopy]
    var scenes: [CheinCopy]
    var sceneIcons: [String]
    var materials: [CheinCopy]
    var rating: String
    var comments: Int
    var story: CheinCopy
}

func L17StatusCopy(_ status: String) -> CheinCopy {
    switch status {
    case "进行中": return L17Copy("进行中", "In progress")
    case "报名中": return L17Copy("报名中", "Open for sign-ups")
    case "已上架": return L17Copy("已上架", "Listed")
    case "审核中": return L17Copy("审核中", "Under review")
    case "未通过": return L17Copy("未通过", "Didn't pass")
    case "草稿": return L17Copy("草稿", "Drafts")
    case "已下架": return L17Copy("已下架", "Unlisted")
    case "已取消": return L17Copy("已取消", "Canceled")
    case "招募中": return L17Copy("招募中", "Recruiting")
    case "通过": return L17Copy("通过", "Approved")
    case "已结束": return L17Copy("已结束", "Ended")
    case "未开始": return L17Copy("未开始", "Not started")
    case "未知": return L17Copy("状态未知", "Status unknown")
    default: return L17Copy(status, status)
    }
}

func L17MarketCopy(_ market: String) -> CheinCopy {
    switch market {
    case "on": return L17Copy("广场已上架", "Listed on Plaza")
    case "off": return L17Copy("广场已下架", "Unlisted from Plaza")
    case "review": return L17Copy("广场审核中", "Plaza review in progress")
    default: return L17Copy("未提交广场", "Not submitted to Plaza")
    }
}
