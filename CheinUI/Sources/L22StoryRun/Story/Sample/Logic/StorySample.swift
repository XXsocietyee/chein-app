import Foundation

/// 预览和测试共用的一份样例：虚构主题《最后一件失物》。没有一句来自真实路线。
/// 点数和结局是写死的样子，不是算出来的。宠物的名字一律从 `StoryPet` 取。
public enum StorySample {
    public static let title = "最后一件失物"
    public static let subtitle = "失物招领处今晚关门，还剩一盘没人领的带子"

    // MARK: 状态

    public static let fresh = StoryVitals(hp: 5, stamina: 9, luck: 2)
    public static let low = StoryVitals(hp: 1, stamina: 1, luck: 0)
    public static let golden = StoryVitals(hp: 5, stamina: 10, luck: 5)

    public static let startWon = StoryRoll(shown: 16, need: 11, ok: true, lucky: false)
    public static let startLost = StoryRoll(shown: 4, need: 11, ok: false, lucky: false)
    public static let midWon = StoryRoll(shown: 19, need: 16, ok: true, lucky: false)
    public static let midLost = StoryRoll(shown: 12, need: 16, ok: false, lucky: false)
    public static let midLucky = StoryRoll(shown: 2, need: 16, ok: true, lucky: true)
    public static let endWon = StoryRoll(shown: 24, need: 22, ok: true, lucky: false)
    public static let endLost = StoryRoll(shown: 15, need: 22, ok: false, lucky: false)
    public static let twenty = StoryRoll(shown: 20, need: 22, ok: true, lucky: false)

    public static func snapshot(_ pet: StoryPet = .peng) -> StoryRunSnapshot { StoryRunSnapshot(vitals: fresh, start: startWon, pet: pet) }
    /// 没有掷骰配置的主题。
    public static let noDice = StoryRunSnapshot(vitals: nil)
    public static func won(_ pet: StoryPet = .peng) -> StoryRunSnapshot {
        StoryRunSnapshot(vitals: StoryVitals(hp: 4, stamina: 1, luck: 3), start: startWon, mid: midWon, end: endWon, finished: true, pet: pet)
    }
    public static func lost(_ pet: StoryPet = .peng) -> StoryRunSnapshot {
        StoryRunSnapshot(vitals: low, start: startLost, mid: midLost, end: endLost, finished: true, pet: pet)
    }
    /// 五个宠物各一份。
    public static let pets: [StoryRunSnapshot] = StoryPet.allCases.map { snapshot($0) }

    // MARK: 写过的话

    public static let said = StorySaid(text: "抱上录音机，给她送过河去", after: "你把插头拔下来，绕了三圈，夹在胳膊底下。",
                                       fontSize: 26, lines: ["抱上录音机，", "给她送过河去"], dwell: [1, 0, 3, 7, 2, 9])
    public static let saidWait = StorySaid(text: "把门留着，等她自己来拿", after: "你没有锁门，又把灯拧亮了一点。",
                                           fontSize: 26, lines: ["把门留着，", "等她自己来拿"], dwell: [0, 2, 5, 1, 4])
    public static let saidShort = StorySaid(text: "留下", fontSize: 40, lines: ["留下"], dwell: [9])
    /// 老记录：没有字号，没有断行。
    public static let saidPlain = StorySaid(text: "先把灯关了")
    public static let saidLongest = StorySaid(
        text: "如果她明天还是没有来，我就每天早上替她按一次播放，直到对岸有人回答为止",
        after: "你写得很慢，写完才发现，窗外的雨已经停了。",
        fontSize: 24, lines: ["如果她明天还是没有来，", "我就每天早上替她按一次播放，", "直到对岸有人回答为止"], dwell: Array(0...9))
    /// 支线里写的那一句。
    public static func sideSaid(_ pet: StoryPet = .peng) -> StorySaid {
        StorySaid(text: "在墨点旁边写上「\(pet.name)」", after: "它把纸条看了三遍，然后坐得端端正正。", fontSize: 24,
                  lines: ["在墨点旁边", "写上「\(pet.name)」"], dwell: [2, 2, 6])
    }

    // MARK: 站

    /// 本机上不存在的文件，用来看图没下来时的样子；不指向任何服务器。
    public static let missingImage = URL(fileURLWithPath: "/story-sample/tape.jpg")
    public static let lockedReason = "先走完上一站"
    public static let longestStopName = "阁楼最里面那只写着「易碎，请轻放，谢谢」的旧木箱子"

    /// 每一种站点状态各一个。
    public static let everyStop: [StoryStop] = [
        StoryStop(id: 101, name: "阁楼的箱子", state: .locked(lockedReason)),
        StoryStop(id: 102, name: "没有签的那一件", state: .open),
        StoryStop(id: 103, name: "洇开的两个字", state: .arrived),
        StoryStop(id: 104, name: "断成四截的带子", state: .checking),
        StoryStop(id: 105, name: "登记簿上的四个人", state: .done(.none)),
        StoryStop(id: 106, name: "洇开的两个字", state: .done(.text("渡口"))),
        StoryStop(id: 107, name: "没有签的那一件", state: .done(.image(missingImage))),
        StoryStop(id: 108, name: "天亮以前", state: .done(.said([said]))),
        StoryStop(id: 109, name: "天亮以前", state: .done(.said([saidWait, saidLongest]))),
        StoryStop(id: 110, name: longestStopName, state: .open),
    ]

    // MARK: 支线

    public static func side(_ pet: StoryPet = .peng, done: Bool = false) -> StorySide {
        StorySide(id: "side", name: "纸条上的规矩",
                  lines: ["纸条是上一任看店的人留的，写给接班的人：", "「有三样东西，不用等人来领，你自己留着。」"],
                  gift: "你在登记簿上添了一行：\(pet.name)，已领走。", done: done, answer: done ? .said([sideSaid(pet)]) : .none)
    }

    // MARK: 三章

    /// 八站的名字和做完以后留下的答案，按顺序。
    static let stops: [(name: String, answer: StoryAnswer)] = [
        ("没有签的那一件", .image(missingImage)), ("洇开的两个字", .text("渡口")), ("断成四截的带子", .text("末班船")),
        ("登记簿上的四个人", .text("收音机、台灯、邮票、录音带")), ("阁楼的箱子", .text("写着名字的课本、绣着地址的手帕")), ("十一年", .text("她以为带子没送到")),
        ("隔着一条河", .text("带子里的那句话")), ("天亮以前", .said([said])),
    ]

    /// 路上那一掷和支线此刻的样子。
    enum Road { case hidden, waiting, won(StoryRoll, sideDone: Bool), lost(StoryRoll) }

    /// 三章正文。`state` 给出每一站（1...8）此刻的样子。
    static func chapters(pet: StoryPet, road: Road, state: (Int) -> StoryStop.State) -> [StoryChapter] {
        let me = pet.name
        func text(_ id: String, _ t: String) -> StoryBlock { StoryBlock(id: id, kind: .text(t)) }
        func stop(_ n: Int) -> StoryBlock { StoryBlock(id: "stop-\(n)", kind: .stop(StoryStop(id: n, name: stops[n - 1].name, state: state(n)))) }
        func image(_ id: String, _ alt: String, _ aspect: Double) -> StoryBlock { StoryBlock(id: id, kind: .image(nil, alt: alt, aspect: aspect)) }

        var one = [
            image("1-a", "空了大半的货架，最里头亮着一点红灯", 1.5),
            text("1-b", "今晚是失物招领处的最后一夜。\n明早八点，搬东西的车就到。"),
            text("1-c", "你只要做一件事：天亮以前，把架子上的东西送走。\n\(me)说它也能帮忙。它挑了最轻的那把伞。"),
            stop(1),
            text("1-d", "是个姑娘的声音，后面全是沙沙声。\n\(me)贴在喇叭上，一动不动。"),
            stop(2),
            text("1-e", "你把录音机拎到柜台中间。\n它比看上去沉，底下还粘着一点干了的水草。"),
            stop(3),
            text("1-f", "架子顶上轻轻响了一声，有张纸条飘下来，落在\(me)头上"),
        ]
        switch road {
        case .hidden: break
        case .waiting: one.append(StoryBlock(id: "1-roll", kind: .rollEntry(label: "砸到我了！要不要看看写的什么？")))
        case .won(let roll, let done):
            one.append(StoryBlock(id: "1-roll", kind: .roll(roll)))
            one.append(StoryBlock(id: "1-side", kind: .side(side(pet, done: done))))
        case .lost(let roll):
            one.append(StoryBlock(id: "1-roll", kind: .roll(roll)))
            one.append(text("1-miss", "\(me)把纸条顶在头上走了两步，一阵风从门缝里进来，纸条飘进了柜子底下。"))
        }
        let two = [
            image("2-a", "一张旧明信片，邮戳盖花了", 1.4),
            text("2-b", "登记簿里夹着一张明信片，寄给「失物招领处」。\n「我丢了一盘带子。不急，等我回来拿。」"),
            text("2-c", "没有名字，也没有地址。\n可是来过的人，簿子上都有。"),
            stop(4),
            text("2-d", "阿禾。她来的那天，带子还没送到。\n去阁楼的楼梯很长，\(me)走两级，歇一级。"),
            stop(5),
            text("2-e", "河对岸，十七号。\n你走到窗边，把窗帘拉开了。"),
            stop(6),
        ]
        let three = [
            image("3-a", "窗台上的录音机，喇叭朝着河", 0.8),
            text("3-b", "你把录音机抱到窗台上，喇叭朝着河。\n\(me)跟着跳上来，一屁股坐在了电灯开关上。"),
            text("3-c", "屋里黑了一下，又亮了。\n你们俩谁也没说话，一起看着对岸。"),
            stop(7),
            text("3-d", "过了很久，对岸传来一声：「听得见。」\n\(me)一下子站得笔直。"),
            stop(8),
        ]
        return [StoryChapter(id: "c1", number: 1, name: "最后一夜", blocks: one),
                StoryChapter(id: "c2", number: 2, name: "簿子上的名字", blocks: two),
                StoryChapter(id: "c3", number: 3, name: "对岸的灯", blocks: three)]
    }

    /// 刚开始的三章：第一站能去，后面的都没解锁。
    public static func chapters(_ pet: StoryPet = .peng) -> [StoryChapter] {
        chapters(pet: pet, road: .hidden) { $0 == 1 ? .open : .locked(lockedReason) }
    }

    /// 每一种块、每一种站点状态都在这一章里，只给看样子用。
    public static func everything(_ pet: StoryPet = .peng) -> StoryChapter {
        var blocks = [
            StoryBlock(id: "x-text", kind: .text("架子上的东西都挂着签。\n只有最里头那一件，没有。")),
            StoryBlock(id: "x-image", kind: .image(nil, alt: "货架最里头的录音机", aspect: 1.5)),
            StoryBlock(id: "x-image-missing", kind: .image(missingImage, alt: "一盘断过又接上的带子", aspect: 0.75)),
        ]
        blocks += everyStop.map { StoryBlock(id: "x-stop-\($0.id)", kind: .stop($0)) }
        let side = Self.side(pet)
        let sideDone = StorySide(id: "side-done", name: side.name, lines: side.lines, gift: side.gift, done: true, answer: .said([sideSaid(pet)]))
        blocks += [
            StoryBlock(id: "x-entry-text", kind: .text("有张纸条飘下来，落在\(pet.name)头上")),
            StoryBlock(id: "x-entry", kind: .rollEntry(label: "要不要看看写的什么？")),
            StoryBlock(id: "x-roll-won", kind: .roll(midWon)),
            StoryBlock(id: "x-roll-lost", kind: .roll(midLost)),
            StoryBlock(id: "x-roll-lucky", kind: .roll(midLucky)),
            StoryBlock(id: "x-side", kind: .side(side)),
            StoryBlock(id: "x-side-done", kind: .side(sideDone)),
        ]
        return StoryChapter(id: "x", number: 1, name: "最后一夜", blocks: blocks)
    }

    /// 最长的文字：章名、正文、站名、支线都拉满。
    public static func longest(_ pet: StoryPet = .peng) -> StoryChapter {
        let long = """
        登记簿的最后几页写得很密，字也越来越小，像是怕纸不够用。有人丢过一只左手的手套，来问了三回，第四回把右手的那只也留下了，说这样它们至少在一块儿。\
        有人丢过一把钥匙，却想不起来是哪扇门的；看店的人陪着在镇上试了一个下午，最后打开的是一间谁也没去过的储藏室，里面整整齐齐放着十二把一模一样的椅子。\
        还有人什么也没丢，只是下雨天进来坐一会儿，临走时在簿子上写：丢了一个下午，不用找。\(pet.name)把这一行看了很久，然后把自己的那把伞往前推了推。
        """
        let last = "雨停的时候，屋檐还在滴水。你把簿子合上，又翻开，确认那一页没有粘住；再合上，再翻开。\(pet.name)没有催你。"
        return StoryChapter(id: "long", number: 12, name: "登记簿最后几页上写得很小很小的那些字", blocks: [
            StoryBlock(id: "l-a", kind: .text([long, last, long].joined(separator: "\n"))),
            StoryBlock(id: "l-stop", kind: .stop(StoryStop(id: 201, name: longestStopName, state: .open))),
            StoryBlock(id: "l-b", kind: .text(long)),
            StoryBlock(id: "l-said", kind: .stop(StoryStop(id: 202, name: longestStopName, state: .done(.said([saidLongest, saidLongest]))))),
            StoryBlock(id: "l-side", kind: .side(StorySide(id: "l-side", name: "上一任看店的人写给下一任的十一条规矩和一条不算规矩的话",
                                                           lines: [long], gift: last))),
        ])
    }

    // MARK: 结局

    private static func ending(_ id: String, _ name: String, _ perfect: Bool?, _ texts: [String]) -> StoryEnding {
        StoryEnding(id: id, name: name, blocks: texts.enumerated().map { StoryBlock(id: "\(id)-\($0.offset)", kind: .text($0.element)) }, perfect: perfect)
    }
    private static let after = "后来那间屋子改成了早餐铺。窗台上留着一台录音机，每天七点五十，有人在里面说一句：「听得见。」"
    private static func waitTexts(_ me: String) -> [String] {
        ["七点五十，有人推门进来，头发还是湿的。\n她看了一眼录音机，先蹲下去，摸了摸\(me)。", "登记簿的最后一行，是她自己签的名。"]
    }
    private static func carryTexts(_ me: String) -> [String] {
        ["十七号的门没关，灯下摆着一只空盒子，大小刚刚好。\n她说：「放这儿吧。我每天都把它擦一遍。」", "回去的路上，\(me)走得很慢，一直在听。"]
    }

    public static func perfect(_ pet: StoryPet = .peng) -> StoryEnding { ending("carry-good", "你送过了河", true, carryTexts(pet.name) + [after]) }
    public static func regret(_ pet: StoryPet = .peng) -> StoryEnding {
        ending("carry-bad", "你送过了河", false,
               ["走到桥上，天就亮了。十七号的灯灭了，门上挂着锁。\n你把录音机放在门口，补上了那张一直没写的签：\n「阿禾的。不急，等你回来拿。」"])
    }
    public static func perfectWait(_ pet: StoryPet = .peng) -> StoryEnding { ending("wait-good", "她自己来拿", true, waitTexts(pet.name) + [after]) }
    public static func regretWait(_ pet: StoryPet = .peng) -> StoryEnding {
        ending("wait-bad", "她自己来拿", false,
               ["八点，车来了，她还没到。\n你把录音机放在门口的台阶上，底下压着登记簿，翻在她那一页。\n车开出去很远，\(pet.name)还趴在后窗上看。"])
    }
    /// 没有掷骰：不分圆满和遗憾。
    public static func plainEnding(_ pet: StoryPet = .peng) -> StoryEnding { ending("carry", "你送过了河", nil, carryTexts(pet.name)) }
    public static func endings(_ pet: StoryPet = .peng) -> [StoryEnding] {
        [perfect(pet), regret(pet), perfectWait(pet), regretWait(pet), plainEnding(pet)]
    }
}
