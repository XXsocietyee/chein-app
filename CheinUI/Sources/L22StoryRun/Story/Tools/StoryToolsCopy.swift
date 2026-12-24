import CheinDesign
import SRCore
import SRStory

/// 这几张卡的字。中文照网页和小程序现有的写法。
enum StoryToolsCopy {
    static let close = CheinCopy(zh: "关闭", en: "Close")
    static let loading = CheinCopy(zh: "正在读取", en: "Loading")
    static let failed = CheinCopy(zh: "没有读到", en: "Could not load")
    static let stale = CheinCopy(zh: "断网了，这是上次看到的", en: "Offline. This is from last time")
    static let retry = CheinCopy(zh: "再试一次", en: "Try again")

    static let bag = CheinCopy(zh: "背包", en: "Backpack")
    static let clues = CheinCopy(zh: "本局线索", en: "Clues")
    static let known = CheinCopy(zh: "你已经知道的", en: "What you know so far")
    static func photoCount(_ n: Int) -> CheinCopy { CheinCopy(zh: "\(n) 张", en: "\(n) photos") }
    static let ok = CheinCopy(zh: "好的", en: "OK")
    static let evidence = CheinCopy(zh: "证据卡", en: "Evidence")
    static let hints = CheinCopy(zh: "提示", en: "Hints")
    static func hint(_ stop: String) -> CheinCopy { CheinCopy(zh: "提示 · \(stop)", en: "Hints · \(stop)") }
    static let rewards = CheinCopy(zh: "各站奖励", en: "Rewards")
    static let record = CheinCopy(zh: "我的游玩记录", en: "My record")
    static let recap = CheinCopy(zh: "这一趟", en: "This trip")

    static let seenHints = CheinCopy(zh: "已看过的提示", en: "Hints you’ve seen")
    static let status = CheinCopy(zh: "我的状态", en: "My status")
    static let openBag = CheinCopy(zh: "打开背包", en: "Open backpack")
    static let cast = CheinCopy(zh: "人物表", en: "Characters")
    static let castHead = CheinCopy(zh: "这条线上的人", en: "People on this line")
    static let settings = CheinCopy(zh: "设置", en: "Settings")
    static let settingsHead = CheinCopy(zh: "游玩设置", en: "Play settings")
    static func setting(_ kind: StoryToolsSetting.Kind) -> (name: CheinCopy, note: CheinCopy) {
        switch kind {
        case .motion: (CheinCopy(zh: "动态效果", en: "Motion"), CheinCopy(zh: "章节开场与背景动画", en: "Chapter openings and moving backgrounds"))
        case .bigText: (CheinCopy(zh: "大字号", en: "Larger text"), CheinCopy(zh: "阅读文字放大一档", en: "Story text one size up"))
        case .voice: (CheinCopy(zh: "角色语音", en: "Voices"), CheinCopy(zh: "角色开口说话", en: "Characters speak aloud"))
        case .music: (CheinCopy(zh: "背景音乐", en: "Music"), CheinCopy(zh: "主题配乐", en: "Theme soundtrack"))
        }
    }
    static func axis(_ axis: StoryStatusView.Axis, _ names: StoryStatNames) -> CheinCopy {
        switch axis {
        case .hp: stat(.hp, names); case .sta: stat(.sta, names); case .luck: stat(.luck, names)
        case .eye: CheinCopy(zh: "眼力", en: "Eye"); case .pace: CheinCopy(zh: "脚程", en: "Pace")
        }
    }
    static let walked = CheinCopy(zh: "走过的站", en: "Stops")
    static let firstTry = CheinCopy(zh: "一次答对", en: "First try")

    static let done = CheinCopy(zh: "已完成", en: "Done")
    static let noClue = CheinCopy(zh: "还没有线索", en: "No clues yet")
    static let noEvidence = CheinCopy(zh: "打卡站拍的照片会变成证据卡。", en: "Photos you take at stops become evidence.")
    static let noHint = CheinCopy(zh: "这一站还没用提示", en: "No hints used at this stop")
    static let claimed = CheinCopy(zh: "已领", en: "Claimed")
    static let got = CheinCopy(zh: "已得", en: "Earned")
    static let notYet = CheinCopy(zh: "未到", en: "Not yet")
    static let past = CheinCopy(zh: "以前玩过的", en: "Past runs")

    static func record(_ row: StoryRecordRow) -> CheinCopy {
        switch row {
        case .time(let m): CheinCopy(zh: "已玩 \(m) 分钟", en: "\(m) min played")
        case .stops(let done, let all): CheinCopy(zh: "完成 \(done) / \(all) 站", en: "\(done) of \(all) stops done")
        case .answers(let first, let wrong): CheinCopy(zh: "一次答对 \(first) 题 · 答错 \(wrong) 次", en: "\(first) right first time · \(wrong) wrong")
        case .photos(let n): CheinCopy(zh: "拍照 \(n) 张", en: "\(n) photos")
        }
    }
    /// 格子里的一个字，只给中文；英文用图标。
    static func mark(_ row: StoryRecordRow) -> String {
        switch row { case .time: "时"; case .stops: "站"; case .answers: "答"; case .photos: "照" }
    }
    static func symbol(_ row: StoryRecordRow) -> String {
        switch row { case .time: "clock"; case .stops: "mappin"; case .answers: "checkmark"; case .photos: "camera" }
    }

    // MARK: 背包
    static let items = CheinCopy(zh: "物品", en: "Items")
    static let clueTab = CheinCopy(zh: "线索", en: "Clues")
    static let tasks = CheinCopy(zh: "任务", en: "Tasks")
    static func used(_ n: Int, _ all: Int) -> CheinCopy { CheinCopy(zh: "已用 \(n) / \(all) 格", en: "\(n) of \(all) slots") }
    static let bagEmpty = CheinCopy(zh: "背包还是空的", en: "Nothing in here yet")
    static let waiting = CheinCopy(zh: "待领取", en: "Waiting for room")
    static let take = CheinCopy(zh: "装进背包", en: "Put in")
    static let use = CheinCopy(zh: "使用", en: "Use")
    static let keep = CheinCopy(zh: "收着", en: "Keep")
    static let drop = CheinCopy(zh: "丢弃", en: "Drop")
    static let back = CheinCopy(zh: "返回背包", en: "Back to backpack")
    static let effect = CheinCopy(zh: "效果", en: "Effect")
    static let slots = CheinCopy(zh: "占格", en: "Slots")
    static let from = CheinCopy(zh: "来自", en: "From")
    static let going = CheinCopy(zh: "正在前往", en: "On the way")
    static let ahead = CheinCopy(zh: "还没到", en: "Not there yet")
    static let recover = CheinCopy(zh: "去恢复", en: "Recover")
    /// 掷骰这一局的三个数。HP 的名字只从 `StoryHPName` 来。
    static func stat(_ kind: StatKind, _ names: StoryStatNames) -> CheinCopy {
        switch kind {
        case .hp: CheinCopy(zh: names.hp, en: names.hp)
        case .sta: CheinCopy(zh: "体力", en: "Stamina")
        case .luck: CheinCopy(zh: names.luck ?? "幸运", en: names.luck ?? "Luck")
        }
    }
    static func zero(_ kind: StatKind, _ names: StoryStatNames) -> CheinCopy {
        let name = stat(kind, names)
        return CheinCopy(zh: StoryHPName.line("{hp}归零了", name.zh), en: "Out of \(kind == .hp ? name.en : name.en.lowercased())")
    }
    static func effect(_ effect: StoryThing.Effect, _ names: StoryStatNames) -> CheinCopy? {
        switch effect {
        case .stat(let kind, let d): let name = stat(kind, names); return CheinCopy(zh: "\(name.zh) +\(d)", en: "\(name.en) +\(d)")
        case .keepsake: return CheinCopy(zh: "纪念品，不能使用", en: "A keepsake")
        case .text(let text): return CheinCopy(zh: text, en: text)
        case .none: return nil
        }
    }
    static func block(_ block: StoryBagView.Block, _ names: StoryStatNames) -> CheinCopy {
        switch block {
        case .bagFull: CheinCopy(zh: "背包满了，先用掉或丢掉一件", en: "Backpack full. Use or drop something first")
        case .statFull(let kind): CheinCopy(zh: StoryHPName.line("{hp}已经是满的", stat(kind, names).zh), en: "\(stat(kind, names).en) already full")
        }
    }
    static func gained(_ thing: StoryThing) -> CheinCopy {
        let n = thing.count > 1 ? " ×\(thing.count)" : ""
        return CheinCopy(zh: "获得 \(thing.name)\(n)", en: "Got \(thing.name)\(n)")
    }
    static func loaded(_ thing: StoryThing, _ names: StoryStatNames) -> CheinCopy {
        guard let what = effect(thing.effect, names) else { return CheinCopy(zh: "已装进背包", en: "In your backpack") }
        return CheinCopy(zh: "\(what.zh) · 已装进背包", en: "\(what.en) · in your backpack")
    }
    static let waits = CheinCopy(zh: "背包满了，先放在待领取", en: "Backpack full. Kept for you")

    // MARK: 这一趟
    static func outOf(_ full: Int) -> CheinCopy { CheinCopy(zh: "分 / \(full)", en: "of \(full)") }
    static func fact(_ fact: StoryRecapView.Fact) -> (value: String, name: CheinCopy) {
        switch fact {
        case .stops(let done, let all): ("\(done)/\(all)", CheinCopy(zh: "走过的站", en: "Stops"))
        case .kilometres(let km): (km, CheinCopy(zh: "公里", en: "km"))
        case .minutes(let m): ("\(m)", CheinCopy(zh: "分钟", en: "min"))
        case .first(let n): ("\(n)", CheinCopy(zh: "一次答对", en: "First try"))
        }
    }
    static let dice = CheinCopy(zh: "掷过的骰子", en: "Your dice")
    static let ending = CheinCopy(zh: "本局结局", en: "Your ending")
    static let eyes = CheinCopy(zh: "他们怎么看你", en: "What they think of you")
    static let companion = CheinCopy(zh: "同伴", en: "Your companion")
    static let medals = CheinCopy(zh: "成就", en: "Achievements")
    static func verdict(_ v: StoryRecapView.Verdict) -> CheinCopy {
        switch v {
        case .knows: CheinCopy(zh: "这条街你比我还熟，下回换你带我走。", en: "You know this street better than I do. Next time, you lead.")
        case .steady: CheinCopy(zh: "走得稳，看得细。有几处你停下来多看了一眼，我都记着。", en: "Steady feet, sharp eyes. I noticed where you stopped for a second look.")
        case .walked: CheinCopy(zh: "路是走完了，有些地方还可以再来一趟慢慢看。", en: "You made it to the end. Some corners deserve another, slower visit.")
        case .slow: CheinCopy(zh: "不急，这条街不会跑，改天我们再走一遍。", en: "No rush. The street isn’t going anywhere. We’ll walk it again.")
        }
    }
    static func chip(_ chip: StoryRecapView.Chip, _ names: StoryStatNames) -> CheinCopy {
        switch chip {
        case .allFirst: CheinCopy(zh: "全程一次答对", en: "All right first time")
        case .noHint: CheinCopy(zh: "没用一条提示", en: "No hints used")
        case .hints(let n): CheinCopy(zh: "用了 \(n) 条提示", en: "\(n) hints used")
        case .fullHeart: CheinCopy(zh: StoryHPName.line("{hp}全满", names.hp), en: "\(names.hp) full")
        case .photos(let n): CheinCopy(zh: "拍了 \(n) 张", en: "\(n) photos")
        case .medal(let name): CheinCopy(zh: name, en: name)
        }
    }
    static func sky(_ sky: StoryPinSky) -> CheinCopy {
        switch sky {
        case .storm: CheinCopy(zh: "雷暴", en: "Storm"); case .rain: CheinCopy(zh: "雨", en: "Rain"); case .snow: CheinCopy(zh: "雪", en: "Snow")
        case .clear: CheinCopy(zh: "晴", en: "Clear"); case .fog: CheinCopy(zh: "雾", en: "Fog")
        }
    }
    static func line(_ n: Int) -> CheinCopy { CheinCopy(zh: "\(n)号线", en: "Line \(n)") }
    static let checked = CheinCopy(zh: "已检 ✓", en: "OK ✓")
    static let starRing = CheinCopy(zh: "星 图", en: "STAR CHART")
    static func stamps(_ look: Look) -> CheinCopy {
        switch look {
        case .paper: CheinCopy(zh: "路上的邮票", en: "Stamps")
        case .stardust: CheinCopy(zh: "星图徽章", en: "Star badges")
        case .survival: CheinCopy(zh: "天气徽章", en: "Weather badges")
        case .cyber: CheinCopy(zh: "一路的车票", en: "Tickets")
        }
    }
    static func stampCount(_ got: Int, _ all: Int, _ look: Look) -> CheinCopy {
        CheinCopy(zh: "\(got) / \(all) \(look == .cyber ? "张" : "枚")", en: "\(got) / \(all)")
    }
}
