import SwiftUI
import Foundation
#if DEBUG
import CoreImage.CIFilterBuiltins
import CoreTransferable
import UniformTypeIdentifiers
import UIKit
#endif

struct StudioKitEditorValue: Equatable {
    var kind: String
    var a: String
    var b: String

    init(_ kind: String, _ a: String = "", _ b: String = "") {
        self.kind = kind
        self.a = a
        self.b = b
    }

    var hasContent: Bool {
        !kind.isEmpty || !a.isEmpty || !b.isEmpty
    }
}

struct StudioKitEditorFailure: LocalizedError, Equatable {
    let message: String

    init(_ message: String) {
        self.message = message
    }

    var errorDescription: String? { message }
}

enum StudioKitEditorTarget: Equatable {
    case integer(ClosedRange<Int>, String)
    case photo
    case scan
}

enum StudioKitEditorLayout: Equatable {
    case choice
    case outcomes
    case estimate
    case answer
    case empty
    case ordered
    case lines
    case match
    case classify
    case pair
    case trade
    case number(ClosedRange<Int>, String)
    case image
    case icon
    case word
    case mixer
    case window
    case archive(StudioKitEditorTarget)
}

struct StudioKitEditorDefinition {
    let title: String
    let layout: StudioKitEditorLayout
    let limits: ClosedRange<Int>
    let guidance: String
    let example: StudioKitEditorValue

    var hasExample: Bool {
        layout != .empty
    }
}

enum StudioKitEditorGroup: String, CaseIterable, Identifiable {
    case questions = "问答与剧情"
    case relations = "排序、配对与交换"
    case chance = "随机与计时"
    case visual = "图像与文字"
    case creative = "创作与时段"
    case exploration = "探索与档案"

    var id: String { rawValue }

    var kinds: [StudioKitEditorKind] {
        switch self {
        case .questions:
            return [
                .qa, .trueFalse, .predict, .blindTaste, .musicCorner,
                .branch, .profile, .estimate, .typeIn, .note, .diyName
            ]
        case .relations:
            return [
                .sort, .silentOrder, .match, .classify,
                .compare, .pricePair, .barter
            ]
        case .chance:
            return [
                .coinFlip, .diceRoll, .random, .reaction,
                .ballShake, .quietHold, .countdown, .stopwatch
            ]
        case .visual:
            return [
                .imageGuess, .jigsaw, .scratchCard,
                .hiddenObject, .bingo, .hangman
            ]
        case .creative:
            return [.mixer, .shout, .slowTask, .dailySign, .timeWindow]
        case .exploration:
            return [.steps, .walk, .photoCheck, .scan, .compass]
        }
    }
}

enum StudioKitEditorKind: String, CaseIterable, Identifiable {
    case qa, predict, blindTaste, musicCorner, trueFalse
    case branch, profile, estimate, typeIn, note, diyName
    case sort, silentOrder, match, classify, compare, pricePair, barter
    case coinFlip, diceRoll, random
    case reaction, ballShake, quietHold, countdown, stopwatch
    case imageGuess, jigsaw, scratchCard, hiddenObject, bingo, hangman
    case mixer, shout, slowTask, dailySign, timeWindow
    case steps, walk, photoCheck, scan, compass

    var id: String { rawValue }

    var definition: StudioKitEditorDefinition {
        func make(
            _ title: String,
            _ layout: StudioKitEditorLayout,
            _ limits: ClosedRange<Int>,
            _ guidance: String,
            _ a: String = "",
            _ b: String = ""
        ) -> StudioKitEditorDefinition {
            StudioKitEditorDefinition(
                title: title,
                layout: layout,
                limits: limits,
                guidance: guidance,
                example: StudioKitEditorValue(rawValue, a, b)
            )
        }

        switch self {
        case .qa:
            return make(
                "知识问答", .choice, 2...8,
                "填写 2～8 个不同选项，指定一个正确答案。",
                "东\n南\n西\n北", "东"
            )
        case .predict:
            return make(
                "结果预测", .choice, 2...8,
                "填写 2～8 个可能的结果，指定与剧情一致的结果。",
                "信件送达\n信件退回\n信件暂存", "信件送达"
            )
        case .blindTaste:
            return make(
                "盲猜风味", .choice, 2...6,
                "填写 2～6 个风味选项，指定目标风味。可根据文字线索作答。",
                "柠檬香\n薄荷香\n桂花香", "桂花香"
            )
        case .musicCorner:
            return make(
                "音乐角", .choice, 3...8,
                "填写 3～8 个音乐相关选项，指定正确项。请在题目中提供辨认线索。",
                "钢琴\n小提琴\n长笛", "钢琴"
            )
        case .trueFalse:
            return make(
                "判断题", .choice, 2...2,
                "填写两个互不相同的判断选项，指定正确项。",
                "正确\n错误", "正确"
            )
        case .branch:
            return make(
                "剧情分支", .outcomes, 2...4,
                "填写 2～4 个选择，每项配一条独立后果。玩家只会看到所选分支的后果。",
                "沿河散步\n走进书店",
                "你在河边发现了一张旧明信片。\n你在书架旁找到了一本旅行笔记。"
            )
        case .profile:
            return make(
                "偏好画像", .outcomes, 2...6,
                "填写 2～6 个偏好选择及各自的反馈。每条反馈为单行，最多 300 个字符。",
                "记录沿途风景\n寻找街角故事\n整理旅行路线",
                "你善于观察细节，收藏了一幅街景。\n你乐于倾听，听到了一段街巷往事。\n你喜欢规划，绘制了一张散步地图。"
            )
        case .estimate:
            return make(
                "数字估算", .estimate, 1...1,
                "填写一个公开单位。目标整数和允许误差各为 0～999999，误差为 0 时须完全相等。",
                "分钟", "60|2"
            )
        case .typeIn:
            return make(
                "输入短答", .answer, 0...0,
                "填写一条 1～80 个字符的保密答案。玩家须输入相同的文字。",
                "", "春风"
            )
        case .note:
            return make(
                "封存短笺", .empty, 0...0,
                "无需填写额外材料。短笺内容由玩家自行保留，玩法只确认封存动作。"
            )
        case .diyName:
            return make(
                "自由命名", .empty, 0...0,
                "无需填写额外材料。玩家自行命名，玩法只确认命名动作，不收集名字。"
            )
        case .sort:
            return make(
                "顺序排列", .ordered, 2...8,
                "按正确顺序填写 2～8 项。展示时会打乱，玩家需要还原顺序。",
                "清晨\n正午\n黄昏\n深夜"
            )
        case .silentOrder:
            return make(
                "默契排序", .ordered, 2...8,
                "按预期顺序填写 2～8 项。可用题目说明排序依据，展示时会打乱。",
                "播种\n发芽\n开花\n结果"
            )
        case .match:
            return make(
                "左右配对", .match, 2...4,
                "填写 2～4 对对应内容。左右两列的所有文字都须不同，展示时右列会打乱。",
                "春天|桃花\n夏天|荷花\n秋天|桂花\n冬天|梅花"
            )
        case .classify:
            return make(
                "双组分类", .classify, 2...8,
                "填写 2～8 项，为每项指定甲组或乙组。两组都须有内容，请在题目中说明分组标准。",
                "苹果|甲\n梨子|甲\n胡萝卜|乙\n黄瓜|乙"
            )
        case .compare:
            return make(
                "比较双选", .pair, 2...8,
                "填写 2～8 个不同选项，指定符合比较条件的两项。",
                "三角形\n正方形\n长方形\n圆形", "正方形|长方形"
            )
        case .pricePair:
            return make(
                "价格配对", .pair, 2...8,
                "填写 2～8 个不同的物品或价签，指定符合题意的两项。",
                "铅笔 2 元\n橡皮 3 元\n笔记本 6 元\n书签 4 元",
                "铅笔 2 元|橡皮 3 元"
            )
        case .barter:
            return make(
                "物品交换", .trade, 2...4,
                "分别填写 2～4 件持有物品和同样数量的可换物品。各选一件作为正确交换，两列可跨行选择。",
                "蓝色书签\n绿色卡片\n纸风车\n折纸船", "蓝色书签|折纸船"
            )
        case .coinFlip:
            return make(
                "抛硬币", .lines, 2...2,
                "填写两个不同的结果。开题时随机确定其中一个结果。",
                "正面\n反面"
            )
        case .diceRoll:
            return make(
                "掷骰子", .lines, 6...6,
                "依次填写六个不同的骰面结果。开题时随机确定结果。",
                "一点\n两点\n三点\n四点\n五点\n六点"
            )
        case .random:
            return make(
                "随机抽取", .lines, 2...8,
                "填写 2～8 个不同的候选结果。开题时随机抽取一项。",
                "寻找一扇窗\n观察一片叶子\n记录一种颜色"
            )
        case .reaction:
            return make(
                "反应挑战", .number(300...10000, "毫秒"), 0...0,
                "设置 300～10000 毫秒的反应时限。支持无障碍替代操作，不作为竞赛成绩。",
                "", "1500"
            )
        case .ballShake:
            return make(
                "摇动挑战", .number(3...24, "次"), 0...0,
                "设置 3～24 次目标。玩家也可使用点按方式完成。",
                "", "8"
            )
        case .quietHold:
            return make(
                "静止保持", .number(2...15, "秒"), 0...0,
                "设置 2～15 秒的保持时间。无障碍模式点按即可计时，无需持续按住或保持手机静止。",
                "", "5"
            )
        case .countdown:
            return make(
                "倒计时挑战", .number(3...30, "秒"), 0...0,
                "设置 3～30 秒的完成时限。支持无障碍替代操作。",
                "", "10"
            )
        case .stopwatch:
            return make(
                "秒表挑战", .number(2...30, "秒"), 0...0,
                "设置 2～30 秒的目标时间，允许相差 500 毫秒。支持无障碍替代操作。",
                "", "6"
            )
        case .imageGuess:
            return make(
                "看图猜物", .image, 2...6,
                "选择一个内置图标，再填写 2～6 个不同选项。正确项必须是文字选项。",
                "moon\n月亮\n太阳\n星星", "月亮"
            )
        case .jigsaw:
            return make(
                "九宫格拼图", .icon, 0...0,
                "选择一个内置图标。玩法会将图标分为九块，无需上传图片。",
                "boat"
            )
        case .scratchCard:
            return make(
                "刮刮卡", .lines, 1...1,
                "填写一条公开卡片文字。玩家刮开至少 60% 后可完成，请勿放入保密信息。",
                "愿今天有一段轻松的散步时光"
            )
        case .hiddenObject:
            return make(
                "寻找目标", .choice, 3...8,
                "填写 3～8 个不同物件，指定需要寻找的目标。目标位置会作为玩法参数使用。",
                "纸船\n风筝\n铃铛\n木盒", "铃铛"
            )
        case .bingo:
            return make(
                "九宫格连线", .lines, 9...9,
                "从左到右、从上到下填写九个不同格子。横、竖或斜向连成三格即可。",
                "树叶\n长椅\n路灯\n窗户\n花盆\n石阶\n招牌\n自行车\n邮筒"
            )
        case .hangman:
            return make(
                "猜字拼词", .word, 5...16,
                "填写 5～16 个互异单字，再组成 2～8 字答案。每个字按一个 Unicode 标量计算，答案可重复使用卡组中的字。",
                "春\n风\n花\n月\n夜\n雨", "春风"
            )
        case .mixer:
            return make(
                "声音混合", .mixer, 2...4,
                "填写 2～4 条不同的音轨，为每轨指定 0～3 档的目标档位。",
                "雨声\n风声\n鸟鸣", "2|1|3"
            )
        case .shout:
            return make(
                "发声挑战", .empty, 0...0,
                "无需填写额外材料。玩家可以选择发声或四次点按。"
            )
        case .slowTask:
            return make(
                "慢动作任务", .number(2...30, "秒"), 0...0,
                "设置 2～30 秒的最低持续时间，在题目中说明要完成的动作。",
                "", "8"
            )
        case .dailySign:
            return make(
                "每日签到", .empty, 0...0,
                "无需填写日期。使用开题时的北京时间日期，跨天仍沿用该日期，不作为真实出勤记录。"
            )
        case .timeWindow:
            return make(
                "限时窗口", .window, 2...2,
                "按北京时间填写开启和关闭时间，格式为 HH:mm。包含开启时刻，不含关闭时刻，可跨夜。另设两项随时可答的档案选项。",
                "09:00\n17:30\n上午十点\n晚上八点", "上午十点"
            )
        case .steps:
            return make(
                "步数探索", .archive(.integer(5...300, "步")), 2...2,
                "设置 5～300 步的目标，并为不使用步数功能的玩家提供两项档案选择。",
                "步行记录\n静坐记录", "30|步行记录"
            )
        case .walk:
            return make(
                "距离探索", .archive(.integer(10...300, "米")), 2...2,
                "设置 10～300 米的目标，并提供两项档案选择。",
                "沿河步道\n室内展厅", "100|沿河步道"
            )
        case .photoCheck:
            return make(
                "图像识别", .archive(.photo), 2...2,
                "选择要识别的图形类别，并提供两项档案选择。编辑时不访问相机或相册。",
                "长方形画框\n圆形花坛", "0|长方形画框"
            )
        case .scan:
            return make(
                "指定码扫描", .archive(.scan), 2...2,
                "填写指定码的后缀，仅限 3～24 位大写英文字母或数字。另设两项档案选择，勿在公开材料中写入指定码。",
                "蓝色标记\n绿色标记", "CHEIN-RIVER7|蓝色标记"
            )
        case .compass:
            return make(
                "方向探索", .archive(.integer(0...359, "度")), 2...2,
                "填写 0～359 度的磁北方位角，允许圆周误差 15 度。另设两项档案选择。",
                "正东\n正西", "90|正东"
            )
        }
    }
}

enum StudioKitEditorIcon: String, CaseIterable, Identifiable {
    case moon, sun, star, leaf, key, boat, bird, clock, door, bell

    var id: String { rawValue }

    var title: String {
        switch self {
        case .moon: return "月亮"
        case .sun: return "太阳"
        case .star: return "星星"
        case .leaf: return "树叶"
        case .key: return "钥匙"
        case .boat: return "小船"
        case .bird: return "小鸟"
        case .clock: return "时钟"
        case .door: return "门"
        case .bell: return "铃铛"
        }
    }
}

struct StudioKitEditorRow: Identifiable, Equatable {
    let id: Int
    var text = ""
    var detail = ""
    var selected = false
    var alternateSelected = false
}

private enum StudioKitEditorText {
    static func normalized(_ value: String) -> String {
        value
            .precomposedStringWithCanonicalMapping
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func lines(_ value: String) -> [String] {
        value.components(separatedBy: .newlines)
            .map(normalized)
            .filter { !$0.isEmpty }
    }

    static func parts(_ value: String) -> [String] {
        value.components(separatedBy: "|").map(normalized)
    }

    static func field(
        _ value: String,
        name: String,
        maximum: Int = 80
    ) throws -> String {
        let result = normalized(value)
        guard !result.isEmpty else {
            throw StudioKitEditorFailure("请填写\(name)。")
        }
        guard result.unicodeScalars.count <= maximum else {
            throw StudioKitEditorFailure("\(name)最多允许 \(maximum) 个字符。")
        }
        guard !result.unicodeScalars.contains(where: {
            $0.value == 124 ||
            CharacterSet.controlCharacters.contains($0) ||
            CharacterSet.newlines.contains($0)
        }) else {
            throw StudioKitEditorFailure("\(name)请使用单行文字，不能包含竖线或控制字符。")
        }
        return result
    }

    static func integer(
        _ value: String,
        range: ClosedRange<Int>,
        name: String
    ) throws -> String {
        let result = normalized(value)
        guard !result.isEmpty,
              result.utf8.count <= String(range.upperBound).utf8.count,
              result.utf8.allSatisfy({ (48...57).contains($0) }),
              result == "0" || !result.hasPrefix("0"),
              let number = Int(result),
              range.contains(number) else {
            throw StudioKitEditorFailure(
                "\(name)须为 \(range.lowerBound)～\(range.upperBound) 的整数，不能带符号或多余的前导零。"
            )
        }
        return result
    }

    static func time(_ value: String, name: String) throws -> String {
        let result = normalized(value)
        let bytes = Array(result.utf8)
        guard bytes.count == 5,
              bytes[2] == 58,
              [0, 1, 3, 4].allSatisfy({ (48...57).contains(bytes[$0]) }),
              let hour = Int(result.prefix(2)),
              let minute = Int(result.suffix(2)),
              (0...23).contains(hour),
              (0...59).contains(minute) else {
            throw StudioKitEditorFailure("\(name)请使用 24 小时制 HH:mm 格式，例如 09:05。")
        }
        return result
    }

    static func scanSuffix(_ value: String) throws -> String {
        let result = normalized(value)
        guard (3...24).contains(result.utf8.count),
              result.utf8.allSatisfy({
                  (65...90).contains($0) || (48...57).contains($0)
              }) else {
            throw StudioKitEditorFailure("指定码后缀须为 3～24 位大写英文字母或数字。")
        }
        return result
    }

    static func requireUnique(_ values: [String]) throws {
        guard Set(values).count == values.count else {
            throw StudioKitEditorFailure("公开卡片存在重复内容，请为每张卡片填写不同的文字。")
        }
    }
}

struct StudioKitEditorDraft: Equatable {
    let kind: StudioKitEditorKind
    var rows: [StudioKitEditorRow]
    var target = ""
    var tolerance = ""
    var answer = ""
    var icon = ""
    var opening = ""
    var closing = ""
    private var nextID: Int

    var definition: StudioKitEditorDefinition {
        kind.definition
    }

    init(kind: StudioKitEditorKind) {
        self.kind = kind
        let count = kind.definition.limits.lowerBound
        rows = (0..<count).map { StudioKitEditorRow(id: $0) }
        nextID = count
    }

    // 无法无歧义还原的旧稿交由外层保留，只有作者明确选择重填后才建立新稿。
    init?(reading value: StudioKitEditorValue) {
        guard let kind = StudioKitEditorKind(rawValue: value.kind) else {
            return nil
        }
        self.init(kind: kind)

        var cards = StudioKitEditorText.lines(value.a)
        let secret = StudioKitEditorText.normalized(value.b)
        if cards.isEmpty && secret.isEmpty {
            return
        }

        var details: [String] = []
        var selected: [String] = []
        var alternate: String?
        let layout = definition.layout

        switch layout {
        case .choice:
            if !secret.isEmpty { selected = [secret] }

        case .outcomes:
            details = StudioKitEditorText.lines(secret)
            guard details.isEmpty || details.count == cards.count else {
                return nil
            }

        case .estimate:
            if !secret.isEmpty {
                let parts = StudioKitEditorText.parts(secret)
                guard parts.count == 2 else { return nil }
                target = parts[0]
                tolerance = parts[1]
            }

        case .answer, .word:
            answer = secret

        case .empty, .ordered, .lines:
            guard secret.isEmpty else { return nil }

        case .match, .classify:
            guard secret.isEmpty else { return nil }
            var names: [String] = []
            for card in cards {
                let parts = StudioKitEditorText.parts(card)
                guard parts.count == 2 else { return nil }
                if layout == .classify,
                   !["", "甲", "乙"].contains(parts[1]) {
                    return nil
                }
                names.append(parts[0])
                details.append(parts[1])
            }
            cards = names

        case .pair:
            if !secret.isEmpty {
                selected = StudioKitEditorText.parts(secret)
                guard selected.count == 2,
                      Set(selected).count == 2 else { return nil }
            }

        case .trade:
            guard cards.count.isMultiple(of: 2) else { return nil }
            let half = cards.count / 2
            details = Array(cards.suffix(half))
            cards = Array(cards.prefix(half))
            if !secret.isEmpty {
                let parts = StudioKitEditorText.parts(secret)
                guard parts.count == 2 else { return nil }
                selected = [parts[0]]
                alternate = parts[1]
            }

        case .number:
            target = secret

        case .image, .icon:
            if !cards.isEmpty {
                let first = cards.removeFirst()
                guard StudioKitEditorIcon(rawValue: first) != nil else {
                    return nil
                }
                icon = first
            }
            if layout == .icon {
                guard secret.isEmpty else { return nil }
            } else if !secret.isEmpty {
                selected = [secret]
            }

        case .mixer:
            if !secret.isEmpty {
                details = StudioKitEditorText.parts(secret)
                guard details.count == cards.count,
                      details.allSatisfy({ ["", "0", "1", "2", "3"].contains($0) }) else {
                    return nil
                }
            }

        case .window:
            if !cards.isEmpty {
                guard cards.count >= 2 else { return nil }
                opening = cards.removeFirst()
                closing = cards.removeFirst()
            }
            if !secret.isEmpty { selected = [secret] }

        case .archive(let type):
            if !secret.isEmpty {
                let parts = StudioKitEditorText.parts(secret)
                guard parts.count == 2 else { return nil }
                switch type {
                case .integer:
                    target = parts[0]
                case .photo:
                    guard ["", "0", "1", "2"].contains(parts[0]) else {
                        return nil
                    }
                    target = parts[0]
                case .scan:
                    guard parts[0].hasPrefix("CHEIN-") else { return nil }
                    target = String(parts[0].dropFirst(6))
                }
                if !parts[1].isEmpty { selected = [parts[1]] }
            }
        }

        guard cards.count <= definition.limits.upperBound,
              details.isEmpty || details.count == cards.count else {
            return nil
        }
        for choice in selected {
            guard !choice.isEmpty,
                  cards.filter({ $0 == choice }).count == 1 else {
                return nil
            }
        }
        if let alternate {
            guard !alternate.isEmpty,
                  details.filter({ $0 == alternate }).count == 1 else {
                return nil
            }
        }

        let count = max(cards.count, definition.limits.lowerBound)
        rows = (0..<count).map { index in
            let name = index < cards.count ? cards[index] : ""
            let detail = index < details.count ? details[index] : ""
            return StudioKitEditorRow(
                id: index,
                text: name,
                detail: detail,
                selected: selected.contains(name),
                alternateSelected: alternate != nil && alternate == detail
            )
        }
        nextID = count
    }

    var canAdd: Bool {
        rows.count < definition.limits.upperBound
    }

    var canRemove: Bool {
        rows.count > definition.limits.lowerBound
    }

    mutating func addRow() {
        guard canAdd else { return }
        rows.append(StudioKitEditorRow(id: nextID))
        nextID += 1
    }

    mutating func removeRow(id: Int) {
        guard canRemove,
              let index = rows.firstIndex(where: { $0.id == id }) else {
            return
        }
        rows.remove(at: index)
    }

    mutating func moveRow(id: Int, by offset: Int) {
        guard definition.layout == .ordered,
              offset == -1 || offset == 1,
              let index = rows.firstIndex(where: { $0.id == id }),
              rows.indices.contains(index + offset) else {
            return
        }
        rows.swapAt(index, index + offset)
    }

    mutating func select(id: Int, alternate: Bool = false) {
        guard let index = rows.firstIndex(where: { $0.id == id }) else {
            return
        }
        let layout = definition.layout

        if alternate {
            guard layout == .trade else { return }
            for i in rows.indices {
                rows[i].alternateSelected = i == index
            }
            return
        }

        switch layout {
        case .pair:
            if rows[index].selected {
                rows[index].selected = false
            } else if rows.filter(\.selected).count < 2 {
                rows[index].selected = true
            }

        case .choice, .image, .trade, .window, .archive:
            for i in rows.indices {
                rows[i].selected = i == index
            }

        default:
            break
        }
    }

    mutating func appendCharacter(id: Int) {
        guard definition.layout == .word,
              let row = rows.first(where: { $0.id == id }) else {
            return
        }
        let character = StudioKitEditorText.normalized(row.text)
        let current = StudioKitEditorText.normalized(answer)
        guard character.unicodeScalars.count == 1,
              current.unicodeScalars.count < 8 else {
            return
        }
        answer = current + character
    }

    mutating func removeLastCharacter() {
        guard definition.layout == .word else { return }
        var scalars = StudioKitEditorText.normalized(answer).unicodeScalars
        guard !scalars.isEmpty else { return }
        scalars.removeLast()
        answer = String(scalars)
    }

    func encoded() throws -> StudioKitEditorValue {
        let spec = definition
        guard spec.limits.contains(rows.count) else {
            throw StudioKitEditorFailure("材料数量不符合当前玩法要求，请调整后重试。")
        }

        let names = try rows.enumerated().map { index, row in
            try StudioKitEditorText.field(
                row.text,
                name: spec.layout == .estimate ? "公开单位" : "第 \(index + 1) 项"
            )
        }
        try StudioKitEditorText.requireUnique(names)

        func chosen(_ count: Int = 1) throws -> String {
            let indices = rows.indices.filter { rows[$0].selected }
            guard indices.count == count else {
                throw StudioKitEditorFailure(
                    count == 1 ? "请选择一个正确项。" : "请选择两个不同的正确项。"
                )
            }
            return indices.map { names[$0] }.joined(separator: "|")
        }

        func chosenIcon() throws -> String {
            guard let choice = StudioKitEditorIcon(rawValue: icon) else {
                throw StudioKitEditorFailure("请选择一个内置图标。")
            }
            return choice.rawValue
        }

        var publicLines = names
        var secret = ""

        switch spec.layout {
        case .choice:
            secret = try chosen()

        case .outcomes:
            let consequences = try rows.enumerated().map { index, row in
                try StudioKitEditorText.field(
                    row.detail,
                    name: "第 \(index + 1) 项的剧情后果",
                    maximum: 300
                )
            }
            secret = consequences.joined(separator: "\n")

        case .estimate:
            let number = try StudioKitEditorText.integer(
                target, range: 0...999999, name: "目标值"
            )
            let margin = try StudioKitEditorText.integer(
                tolerance, range: 0...999999, name: "允许误差"
            )
            secret = "\(number)|\(margin)"

        case .answer:
            secret = try StudioKitEditorText.field(answer, name: "短答答案")

        case .empty, .ordered, .lines:
            break

        case .match:
            let right = try rows.enumerated().map { index, row in
                try StudioKitEditorText.field(
                    row.detail, name: "第 \(index + 1) 对的右侧文字"
                )
            }
            try StudioKitEditorText.requireUnique(names + right)
            publicLines = rows.indices.map { "\(names[$0])|\(right[$0])" }

        case .classify:
            let groups = rows.map(\.detail)
            guard groups.allSatisfy({ $0 == "甲" || $0 == "乙" }) else {
                throw StudioKitEditorFailure("请为每一项选择甲组或乙组。")
            }
            guard Set(groups) == Set(["甲", "乙"]) else {
                throw StudioKitEditorFailure("甲组和乙组都至少需要一项。")
            }
            publicLines = rows.indices.map { "\(names[$0])|\(groups[$0])" }

        case .pair:
            secret = try chosen(2)

        case .trade:
            let exchange = try rows.enumerated().map { index, row in
                try StudioKitEditorText.field(
                    row.detail, name: "第 \(index + 1) 件可换物品"
                )
            }
            publicLines = names + exchange
            try StudioKitEditorText.requireUnique(publicLines)
            let held = rows.indices.filter { rows[$0].selected }
            let received = rows.indices.filter { rows[$0].alternateSelected }
            guard held.count == 1, received.count == 1 else {
                throw StudioKitEditorFailure("请分别选择一件持有物品和一件换取物品。")
            }
            secret = "\(names[held[0]])|\(exchange[received[0]])"

        case .number(let range, _):
            secret = try StudioKitEditorText.integer(
                target, range: range, name: "目标值"
            )

        case .image:
            publicLines = [try chosenIcon()] + names
            try StudioKitEditorText.requireUnique(publicLines)
            secret = try chosen()

        case .icon:
            publicLines = [try chosenIcon()]

        case .word:
            guard names.allSatisfy({ $0.unicodeScalars.count == 1 }) else {
                throw StudioKitEditorFailure("字卡每项只能填写一个 Unicode 标量。")
            }
            let word = try StudioKitEditorText.field(
                answer, name: "拼词答案", maximum: 8
            )
            guard (2...8).contains(word.unicodeScalars.count) else {
                throw StudioKitEditorFailure("拼词答案须包含 2～8 个字。")
            }
            let pool = Set(names)
            guard word.unicodeScalars.allSatisfy({ pool.contains(String($0)) }) else {
                throw StudioKitEditorFailure("答案中有字未出现在字卡里，请检查字卡和答案。")
            }
            secret = word

        case .mixer:
            let levels = try rows.enumerated().map { index, row in
                try StudioKitEditorText.integer(
                    row.detail, range: 0...3, name: "第 \(index + 1) 轨档位"
                )
            }
            secret = levels.joined(separator: "|")

        case .window:
            let start = try StudioKitEditorText.time(opening, name: "开启时间")
            let end = try StudioKitEditorText.time(closing, name: "关闭时间")
            guard start != end else {
                throw StudioKitEditorFailure("开启时间和关闭时间不能相同。")
            }
            publicLines = [start, end] + names
            try StudioKitEditorText.requireUnique(publicLines)
            secret = try chosen()

        case .archive(let type):
            let parameter: String
            switch type {
            case .integer(let range, _):
                parameter = try StudioKitEditorText.integer(
                    target, range: range, name: "探索目标"
                )
            case .photo:
                guard ["0", "1", "2"].contains(target) else {
                    throw StudioKitEditorFailure("请选择图像识别类别。")
                }
                parameter = target
            case .scan:
                let suffix = try StudioKitEditorText.scanSuffix(target)
                parameter = "CHEIN-" + suffix
                guard !names.contains(where: {
                    $0.range(of: parameter, options: .caseInsensitive) != nil
                }) else {
                    throw StudioKitEditorFailure("档案选项不能包含保密指定码。")
                }
            }
            let correct = try chosen()
            secret = "\(parameter)|\(correct)"
        }

        return StudioKitEditorValue(
            kind.rawValue,
            publicLines.joined(separator: "\n"),
            secret
        )
    }

    @MainActor
    func validated() throws -> StudioKitEditorValue {
        guard StudioKitRules.kinds.contains(kind.rawValue) else {
            throw StudioKitEditorFailure("当前版本不支持此玩法，请重新选择。")
        }
        let value = try encoded()
        if let issue = StudioKitRules.issue(value.kind, value.a, value.b) {
            throw StudioKitEditorFailure(
                issue.isEmpty ? "玩法设置未通过检查，请核对后重试。" : issue
            )
        }
        return value
    }
}

struct StudioKitEditorSession: Equatable {
    let original: StudioKitEditorValue
    let initialDraft: StudioKitEditorDraft?
    var draft: StudioKitEditorDraft?

    init(_ value: StudioKitEditorValue) {
        original = value
        let decoded = StudioKitEditorDraft(reading: value)
        initialDraft = decoded
        draft = decoded
    }

    var hasChanges: Bool {
        draft != initialDraft
    }

    var hasUnreadableOriginal: Bool {
        original.hasContent && initialDraft == nil
    }

    mutating func choose(
        _ kind: StudioKitEditorKind,
        confirmed: Bool
    ) -> Bool {
        if draft?.kind == kind { return true }
        guard confirmed || (!original.hasContent && !hasChanges) else {
            return false
        }
        if let initialDraft, initialDraft.kind == kind {
            draft = initialDraft
        } else {
            draft = StudioKitEditorDraft(kind: kind)
        }
        return true
    }

    @MainActor
    mutating func useExample(confirmed: Bool) throws {
        guard confirmed else {
            throw StudioKitEditorFailure("请先确认是否填入样例。")
        }
        guard let kind = draft?.kind,
              kind.definition.hasExample,
              let example = StudioKitEditorDraft(reading: kind.definition.example) else {
            throw StudioKitEditorFailure("当前玩法没有可填入的样例。")
        }
        _ = try example.validated()
        draft = example
    }

    @MainActor
    func prepared(for current: StudioKitEditorValue) throws -> StudioKitEditorValue {
        guard current == original else {
            throw StudioKitEditorFailure("场景中的玩法设置已更新，请重新载入后再编辑。")
        }
        guard let draft else {
            throw StudioKitEditorFailure("请先选择一种玩法。")
        }
        return try draft.validated()
    }
}

struct StudioSceneEditorState {
    enum Exit: Equatable {
        case back
        case game(StudioStory.Game)
    }

    var working: StudioKitEditorSession?
    private(set) var pendingExit: Exit?

    var hasUnappliedChanges: Bool {
        working?.hasChanges == true
    }

    mutating func requestExit(
        _ exit: Exit,
        from game: StudioStory.Game,
        discarding: Bool = false
    ) -> Bool {
        guard exit != .game(game),
              pendingExit == nil || pendingExit == exit else { return false }
        guard !hasUnappliedChanges || discarding else {
            pendingExit = exit
            return false
        }
        pendingExit = nil
        working = nil
        return true
    }

    mutating func cancelExit() {
        pendingExit = nil
    }
}

private enum StudioKitEditorConfirmation {
    case choose(StudioKitEditorKind)
    case example(StudioKitEditorKind)
    case discard
    case reload

    var title: String {
        switch self {
        case .choose(let kind):
            return "切换到“\(kind.definition.title)”？"
        case .example:
            return "填入玩法样例？"
        case .discard:
            return "撤销本次修改？"
        case .reload:
            return "重新载入当前场景？"
        }
    }

    var message: String {
        switch self {
        case .choose:
            return "将放弃当前未应用的填写内容。原场景在点击“应用玩法设置”前保持不变，题目、反馈和提示会保留。"
        case .example:
            return "样例会替换当前玩法的材料和答案草稿，不会修改题目、反馈或提示。请核对题意后再应用。"
        case .discard:
            return "将放弃尚未应用的修改，恢复场景中原有的玩法设置。"
        case .reload:
            return "将放弃本编辑器内未应用的修改，读取场景中最新的玩法设置。"
        }
    }

    var button: String {
        switch self {
        case .choose: return "确认切换"
        case .example: return "确认填入"
        case .discard: return "撤销修改"
        case .reload: return "重新载入"
        }
    }
}

// Snapshot of the unapplied editor fields. No project, run, answer callback or device games.
struct StudioKitEditorPreview: Identifiable {
    enum Medium: Equatable { case visual, audio }
    let medium: Medium
    let board: StudioKitBoard
    let levels: [Int]
    var id: UUID { board.challengeId }

    static func medium(for kind: StudioKitEditorKind) -> Medium? {
        switch kind {
        case .imageGuess, .jigsaw, .scratchCard, .hiddenObject, .bingo, .hangman: .visual
        case .musicCorner, .mixer: .audio
        default: nil
        }
    }

    @MainActor
    init(session: StudioKitEditorSession, source: StudioKitEditorValue, prompt: String) throws {
        let value = try session.prepared(for: source)
        guard let kind = session.draft?.kind, let medium = Self.medium(for: kind) else {
            throw StudioKitEditorFailure("此玩法不支持材料预览。")
        }
        let title = prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? kind.definition.title : prompt
        guard let board = StudioKitRules.open(value.kind, value.a, value.b, prompt: title,
                                              challengeId: UUID(), now: Date()),
              StudioKitProjection.valid(board, prompt: title) else {
            throw StudioKitEditorFailure("无法预览，请检查题目和玩法设置。")
        }
        self.medium = medium
        self.board = board
        // Only the mixer needs the author's private settings to render the intended sound.
        levels = kind == .mixer ? StudioKitEditorText.parts(value.b).compactMap { Int($0) } : []
    }
}

@MainActor
struct StudioKitEditor: View {
    @Binding var scene: StudioStory.Scene

    @Binding var working: StudioKitEditorSession?
    @State private var confirmation: StudioKitEditorConfirmation? = nil
    @State private var confirmationSource: StudioKitEditorValue? = nil
    @State private var failure: String? = nil
    @State private var applied: StudioKitEditorValue? = nil
    @State private var preview: StudioKitEditorPreview?

    private var source: StudioKitEditorValue {
        StudioKitEditorValue(scene.items, scene.clueA, scene.clueB)
    }

    private var session: StudioKitEditorSession {
        working ?? StudioKitEditorSession(source)
    }

    var body: some View {
        if scene.game == .kit {
            let current = session
            let conflict = current.original != source

            selectionSection(current, conflict: conflict)

            if !conflict, let draft = current.draft {
                StudioKitEditorFields(
                    draft: draftBinding(draft, original: current.original)
                )
                .id(draft.kind)
                .privacySensitive()

                applicationSection(current)
            }
        }
    }

    private func selectionSection(
        _ current: StudioKitEditorSession,
        conflict: Bool
    ) -> some View {
        Section {
            if conflict {
                Label("场景设置已发生变化", systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.orange)
                Text("为避免覆盖其他修改，当前草稿暂时保留。重新载入后可继续编辑。")
                    .font(.footnote)
                Button("重新载入场景设置") {
                    request(.reload)
                }
            } else {
                kindMenu(current)

                if current.hasUnreadableOriginal && current.draft == nil {
                    originalDisclosure(current.original)
                }

                if let draft = current.draft {
                    Text(draft.definition.guidance)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    if draft.definition.hasExample {
                        Button {
                            request(.example(draft.kind))
                        } label: {
                            Label("填入一组样例", systemImage: "doc.on.clipboard")
                        }
                    }
                }

                if current.hasChanges {
                    Label("有未应用的修改", systemImage: "pencil")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Button("撤销本次修改", role: .destructive) {
                        request(.discard)
                    }
                }

                if current.draft == nil, let failure {
                    failureLabel(failure)
                }
            }
        } header: {
            Text("互动玩法")
        } footer: {
            Text("编辑完成后请点击“应用玩法设置”，再由外层保存场景。题目、反馈和提示在原位置编辑。")
        }
        .alert(
            confirmation?.title ?? "请确认",
            isPresented: Binding(
                get: { confirmation != nil },
                set: { if !$0 { confirmation = nil } }
            ),
            presenting: confirmation
        ) { action in
            Button(action.button, role: .destructive) {
                perform(action)
            }
            Button("取消", role: .cancel) {}
        } message: { action in
            Text(action.message)
        }
    }

    private func kindMenu(_ current: StudioKitEditorSession) -> some View {
        let supported = Set(StudioKitRules.kinds)
        return Menu {
            ForEach(StudioKitEditorGroup.allCases) { group in
                let choices = group.kinds.filter { supported.contains($0.rawValue) }
                if !choices.isEmpty {
                    Menu(group.rawValue) {
                        ForEach(choices) { kind in
                            Button {
                                choose(kind)
                            } label: {
                                if current.draft?.kind == kind {
                                    Label(kind.definition.title, systemImage: "checkmark")
                                } else {
                                    Text(kind.definition.title)
                                }
                            }
                        }
                    }
                }
            }
        } label: {
            HStack {
                Text("选择玩法")
                Spacer()
                Text(current.draft?.definition.title ?? "请选择")
                    .multilineTextAlignment(.trailing)
                Image(systemName: "chevron.up.chevron.down")
                    .accessibilityHidden(true)
            }
        }
        .accessibilityHint("按类别选择互动玩法")
    }

    private func originalDisclosure(_ value: StudioKitEditorValue) -> some View {
        DisclosureGroup("查看原稿（含保密配置）") {
            VStack(alignment: .leading, spacing: 8) {
                Text("原玩法标识")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(verbatim: value.kind.isEmpty ? "未填写" : value.kind)
                Text("原材料")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(verbatim: value.a.isEmpty ? "未填写" : value.a)
                Text("原保密配置")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(verbatim: value.b.isEmpty ? "未填写" : value.b)
            }
            .privacySensitive()
        }
        .accessibilityHint("原稿无法安全拆分，确认切换并应用后才会替换原稿")
    }

    private func applicationSection(
        _ current: StudioKitEditorSession
    ) -> some View {
        Section {
            if let kind = current.draft?.kind, let medium = StudioKitEditorPreview.medium(for: kind) {
                Button {
                    do {
                        preview = try StudioKitEditorPreview(session: session, source: source, prompt: scene.prompt)
                        failure = nil
                    } catch {
                        failure = error.localizedDescription
                    }
                } label: {
                    if medium == .audio {
                        Label("试听草稿", systemImage: "speaker.wave.2")
                    } else {
                        Label("预览草稿画面", systemImage: "eye")
                    }
                }
                .accessibilityIdentifier("studio.kit.preview")
                .sheet(item: $preview) { previewContent($0) }
                .onChange(of: source) { _, _ in preview = nil }
            }

            if let failure {
                failureLabel(failure)
            } else if applied == source && !current.hasChanges {
                Label("玩法设置已通过检查并应用", systemImage: "checkmark.circle")
                    .foregroundStyle(.green)
                    .font(.subheadline)
                #if DEBUG
                if let draft = current.draft, draft.kind == .scan {
                    StudioKitScanQRView(value: source).id(draft.target)
                }
                #endif
            }

            Button {
                apply()
            } label: {
                Label(
                    failure == nil ? "应用玩法设置" : "重新检查并应用",
                    systemImage: "checkmark.circle"
                )
            }
        } footer: {
            Text("公开文字每项 1～80 个 Unicode 标量，不能重复、换行或包含竖线。正确项和保密规则仅用于作者配置。")
        }
    }

    private func previewContent(_ snapshot: StudioKitEditorPreview) -> some View {
        VStack {
            HStack {
                Text("功能测试 · 待 UI 设计").font(.footnote)
                Spacer()
                Button("关闭预览") { preview = nil }
                    .accessibilityIdentifier("studio.kit.preview.close")
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(verbatim: snapshot.board.prompt).font(.headline)
                    switch snapshot.medium {
                    case .visual:
                        StudioKitVisual(board: snapshot.board, submit: nil)
                    case .audio:
                        Text("声音按音轨顺序合成，名称只作标签。").font(.footnote)
                        StudioKitRhythm(authorBoard: snapshot.board, levels: snapshot.levels)
                    }
                }
            }
        }
        .padding()
        .privacySensitive()
        .environment(\.studioKitSelection, nil)
    }

    private func failureLabel(_ message: String) -> some View {
        Label(message, systemImage: "exclamationmark.circle")
            .font(.subheadline)
            .foregroundStyle(.red)
            .accessibilityLabel("检查未通过，\(message)")
    }

    private func draftBinding(
        _ fallback: StudioKitEditorDraft,
        original: StudioKitEditorValue
    ) -> Binding<StudioKitEditorDraft> {
        Binding(
            get: {
                guard let working,
                      working.original == original,
                      let draft = working.draft,
                      draft.kind == fallback.kind else {
                    return fallback
                }
                return draft
            },
            set: { updated in
                guard scene.game == .kit,
                      source == original else { return }
                var current = session
                guard current.original == original,
                      current.draft?.kind == updated.kind else { return }
                current.draft = updated
                update(current)
            }
        )
    }

    private func update(_ current: StudioKitEditorSession) {
        working = current.hasChanges ? current : nil
        failure = nil
        applied = nil
    }

    private func request(_ action: StudioKitEditorConfirmation) {
        confirmationSource = source
        confirmation = action
    }

    private func choose(_ kind: StudioKitEditorKind) {
        guard scene.game == .kit,
              StudioKitRules.kinds.contains(kind.rawValue) else { return }
        var current = session
        guard current.original == source,
              current.draft?.kind != kind else { return }
        if current.choose(kind, confirmed: false) {
            update(current)
        } else {
            request(.choose(kind))
        }
    }

    private func perform(_ action: StudioKitEditorConfirmation) {
        guard scene.game == .kit else { return }

        if case .reload = action {
            working = nil
            failure = nil
            applied = nil
            return
        }

        guard confirmationSource == source,
              session.original == source else {
            failure = "场景已更新，请重新载入后重试。"
            return
        }

        var current = session
        switch action {
        case .choose(let kind):
            guard StudioKitRules.kinds.contains(kind.rawValue) else {
                failure = "当前版本不支持此玩法，请重新选择。"
                return
            }
            if current.choose(kind, confirmed: true) {
                update(current)
            }

        case .example(let kind):
            guard current.draft?.kind == kind else { return }
            do {
                try current.useExample(confirmed: true)
                update(current)
            } catch {
                failure = error.localizedDescription
            }

        case .discard, .reload:
            working = nil
            failure = nil
            applied = nil
        }
    }

    private func apply() {
        guard scene.game == .kit else { return }
        let current = session

        do {
            let value = try current.prepared(for: source)
            guard scene.game == .kit, source == current.original else {
                throw StudioKitEditorFailure("场景已更新，请重新载入后重试。")
            }

            // 只写入本编辑器拥有的三个字段，使用当前场景保留外层最新编辑。
            if current.hasChanges {
                var updated = scene
                updated.items = value.kind
                updated.clueA = value.a
                updated.clueB = value.b
                scene = updated
            }

            working = nil
            failure = nil
            applied = source
        } catch {
            applied = nil
            failure = error.localizedDescription
        }
    }
}

#if DEBUG
@MainActor
struct StudioKitScanQRCode {
    let image: UIImage
    let png: Data

    init?(_ value: StudioKitEditorValue) {
        guard let draft = StudioKitEditorDraft(reading: value),
              draft.kind == .scan,
              let checked = try? draft.validated(),
              let code = StudioKitEditorText.parts(checked.b).first,
              code == StudioKitEditorText.parts(value.b).first else {
            return nil
        }

        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(code.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage,
              let modules = CIContext().createCGImage(output, from: output.extent) else {
            return nil
        }

        // 整数倍放大并保留四个模块的白边，避免打印时边缘模糊。
        let pixelsPerModule = 40
        let margin = 4 * pixelsPerModule
        let size = modules.width * pixelsPerModule
        let side = size + 2 * margin
        guard let bitmap = CGContext(
            data: nil, width: side, height: side,
            bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceGray(),
            bitmapInfo: CGImageAlphaInfo.none.rawValue
        ) else { return nil }
        bitmap.setFillColor(gray: 1, alpha: 1)
        bitmap.fill(CGRect(x: 0, y: 0, width: side, height: side))
        bitmap.interpolationQuality = .none
        bitmap.draw(modules, in: CGRect(x: margin, y: margin, width: size, height: size))

        guard let cgImage = bitmap.makeImage() else { return nil }
        let image = UIImage(cgImage: cgImage)
        guard let png = image.pngData() else { return nil }
        self.image = image
        self.png = png
    }
}

private struct StudioKitScanPNG: Transferable {
    let data: Data

    nonisolated static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { item in
            item.data
        }
        .suggestedFileName("CHEIN-QR.png")
    }
}

@MainActor
private struct StudioKitScanQRView: View {
    let value: StudioKitEditorValue
    @State private var qrCode: StudioKitScanQRCode?
    @State private var failed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let qrCode {
                let image = Image(uiImage: qrCode.image)
                image
                    .resizable()
                    .interpolation(.none)
                    .scaledToFit()
                    .frame(maxWidth: 240)
                    .accessibilityLabel("指定码二维码")

                Text("打印时保留四周白边，只在获准的地方放置。二维码可复制，不能证明到场。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)

                ShareLink(
                    item: StudioKitScanPNG(data: qrCode.png),
                    preview: SharePreview("指定码二维码", image: image)
                ) {
                    Label("分享打印用 PNG 图片", systemImage: "square.and.arrow.up")
                }

                Button("收起二维码") { self.qrCode = nil }
            } else {
                Button {
                    qrCode = StudioKitScanQRCode(value)
                    failed = qrCode == nil
                } label: {
                    Label("生成指定码二维码", systemImage: "qrcode")
                }
                if failed {
                    Text("二维码生成失败，请检查玩法设置后重试。")
                        .font(.footnote)
                        .foregroundStyle(.red)
                }
            }
        }
        .buttonStyle(.borderless)
        .privacySensitive()
    }
}
#endif

@MainActor
private struct StudioKitEditorFields: View {
    @Binding var draft: StudioKitEditorDraft
    @State private var removalID: Int? = nil

    private var layout: StudioKitEditorLayout {
        draft.definition.layout
    }

    var body: some View {
        configurationSection

        if draft.definition.limits.upperBound > 0 {
            materialsSection
        }

        if layout == .word {
            wordSection
        }
    }

    @ViewBuilder
    private var configurationSection: some View {
        switch layout {
        case .estimate:
            Section("估算规则") {
                numberField("目标整数", text: $draft.target, unit: "")
                numberField("允许误差", text: $draft.tolerance, unit: "")
            }

        case .answer:
            Section("保密答案") {
                textField("短答原文", text: $draft.answer)
            }

        case .number(let range, let unit):
            Section("目标设置") {
                targetNumber(range: range, unit: unit)
            }

        case .image, .icon:
            Section("公开图标") {
                Picker("选择图标", selection: $draft.icon) {
                    Text("请选择").tag("")
                    ForEach(StudioKitEditorIcon.allCases) { icon in
                        Text(icon.title).tag(icon.rawValue)
                    }
                }
                .pickerStyle(.menu)
            }

        case .window:
            Section {
                timeField("开启时间", text: $draft.opening)
                timeField("关闭时间", text: $draft.closing)
            } header: {
                Text("北京时间")
            } footer: {
                Text("例如 22:00 至 06:00 表示跨夜开放。")
            }

        case .archive(let type):
            Section {
                archiveTarget(type)
            } header: {
                Text("探索目标")
            } footer: {
                Text("玩家也可以通过下方档案题完成玩法。")
            }

        case .empty:
            Section("材料设置") {
                Label("此玩法无需额外材料或答案", systemImage: "info.circle")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

        default:
            EmptyView()
        }
    }

    private func targetNumber(
        range: ClosedRange<Int>,
        unit: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            numberField("目标值", text: $draft.target, unit: unit)
            Text("允许范围 \(range.lowerBound)～\(range.upperBound) \(unit)")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private func archiveTarget(_ type: StudioKitEditorTarget) -> some View {
        switch type {
        case .integer(let range, let unit):
            targetNumber(range: range, unit: unit)

        case .photo:
            Picker("识别类别", selection: $draft.target) {
                Text("请选择").tag("")
                Text("矩形").tag("0")
                Text("文字").tag("1")
                Text("条码").tag("2")
            }
            .pickerStyle(.menu)

        case .scan:
            VStack(alignment: .leading, spacing: 6) {
                Text("保密指定码")
                    .font(.subheadline)
                HStack {
                    Text(verbatim: "CHEIN-")
                        .font(.body.monospaced())
                    TextField("大写字母或数字", text: $draft.target)
                        .textFieldStyle(.roundedBorder) // default-ok: plain text entry inside a game/studio panel; the kit has no TextFieldStyle (city-play port)
                        .keyboardType(.asciiCapable)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .accessibilityLabel("指定码后缀")
                }
                Text("固定前缀已添加，只需填写后缀。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func numberField(
        _ label: String,
        text: Binding<String>,
        unit: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.subheadline)
            HStack {
                TextField("请输入整数", text: text)
                    .keyboardType(.numberPad)
                    .textFieldStyle(.roundedBorder) // default-ok: plain text entry inside a game/studio panel; the kit has no TextFieldStyle (city-play port)
                    .autocorrectionDisabled()
                    .accessibilityLabel(unit.isEmpty ? label : "\(label)，单位\(unit)")
                if !unit.isEmpty {
                    Text(unit)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func timeField(_ label: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.subheadline)
            TextField("HH:mm", text: text)
                .textFieldStyle(.roundedBorder) // default-ok: plain text entry inside a game/studio panel; the kit has no TextFieldStyle (city-play port)
                .keyboardType(.numbersAndPunctuation)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .accessibilityLabel(label)
                .accessibilityHint("使用两位小时、英文冒号和两位分钟")
        }
    }

    private func textField(
        _ label: String,
        text: Binding<String>
    ) -> some View {
        TextField(label, text: text)
            .textFieldStyle(.roundedBorder) // default-ok: plain text entry inside a game/studio panel; the kit has no TextFieldStyle (city-play port)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .accessibilityLabel(label)
    }

    private var sectionTitle: String {
        switch layout {
        case .choice, .image, .pair:
            return "公开选项与正确项"
        case .outcomes:
            return "公开选择与保密后果"
        case .estimate:
            return "公开单位"
        case .ordered:
            return "按正确顺序填写"
        case .match:
            return "对应关系"
        case .classify:
            return "材料与分组"
        case .trade:
            return "持有物品与可换物品"
        case .word:
            return "公开字卡"
        case .mixer:
            return "音轨与目标档位"
        case .window, .archive:
            return "档案选项与正确项"
        case .lines:
            switch draft.kind {
            case .bingo: return "九宫格内容"
            case .scratchCard: return "卡片文字"
            default: return "候选结果"
            }
        default:
            return "公开材料"
        }
    }

    private var sectionFooter: String {
        let range = draft.definition.limits
        let count = draft.rows.count

        if layout == .pair {
            return "已选 \(draft.rows.filter(\.selected).count) / 2 项。再次点按已选项可以取消选择。"
        }
        if layout == .trade {
            return "每列已有 \(count) 件，最多 \(range.upperBound) 件。删除一行会同时删除该行的两件物品。"
        }
        if layout == .outcomes {
            return "公开选择每项最多 80 个字符。每条保密后果为单行，最多 300 个字符。"
        }
        if range.lowerBound == range.upperBound {
            return "共需填写 \(range.lowerBound) 项。"
        }
        return "已添加 \(count) 项，需要 \(range.lowerBound)～\(range.upperBound) 项。"
    }

    private var materialsSection: some View {
        Section {
            ForEach(draft.rows) { row in
                if let index = draft.rows.firstIndex(where: { $0.id == row.id }) {
                    rowEditor(row, index: index)
                }
            }

            if draft.canAdd {
                Button {
                    draft.addRow()
                } label: {
                    Label(addTitle, systemImage: "plus.circle")
                }
            }
        } header: {
            Text(sectionTitle)
        } footer: {
            Text(sectionFooter)
        }
        .alert(
            layout == .trade ? "删除这一行的两件物品？" : "删除这一项？",
            isPresented: Binding(
                get: { removalID != nil },
                set: { if !$0 { removalID = nil } }
            ),
            presenting: removalID
        ) { id in
            Button("删除", role: .destructive) {
                draft.removeRow(id: id)
            }
            Button("取消", role: .cancel) {}
        } message: { _ in
            Text("该项填写的内容和选择会从当前草稿中移除。")
        }
    }

    private var addTitle: String {
        switch layout {
        case .match: return "添加一对"
        case .trade: return "两列各添加一件物品"
        case .word: return "添加字卡"
        case .mixer: return "添加音轨"
        case .outcomes: return "添加选择与后果"
        default: return "添加一项"
        }
    }

    private func rowBinding(
        _ row: StudioKitEditorRow,
        _ keyPath: WritableKeyPath<StudioKitEditorRow, String>
    ) -> Binding<String> {
        let kind = draft.kind
        return Binding(
            get: {
                guard draft.kind == kind,
                      let current = draft.rows.first(where: { $0.id == row.id }) else {
                    return row[keyPath: keyPath]
                }
                return current[keyPath: keyPath]
            },
            set: { value in
                guard draft.kind == kind,
                      let index = draft.rows.firstIndex(where: { $0.id == row.id }) else {
                    return
                }
                draft.rows[index][keyPath: keyPath] = value
            }
        )
    }

    private func rowTitle(_ index: Int) -> String {
        let number = index + 1
        switch layout {
        case .estimate: return "单位名称"
        case .outcomes: return "选择 \(number)"
        case .match: return "第 \(number) 对"
        case .trade: return "第 \(number) 行"
        case .word: return "字卡 \(number)"
        case .mixer: return "音轨 \(number)"
        case .window, .archive: return "档案选项 \(number)"
        case .ordered: return "第 \(number) 步"
        case .lines:
            switch draft.kind {
            case .bingo: return "第 \(index / 3 + 1) 行，第 \(index % 3 + 1) 列"
            case .scratchCard: return "公开卡片文字"
            case .diceRoll: return "骰面 \(number)"
            default: return "结果 \(number)"
            }
        default:
            return "选项 \(number)"
        }
    }

    private func rowEditor(
        _ row: StudioKitEditorRow,
        index: Int
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(rowTitle(index))
                    .font(.subheadline.weight(.medium))
                Spacer()
                if draft.canRemove {
                    Button("删除", role: .destructive) {
                        removalID = row.id
                    }
                    .accessibilityLabel("删除\(rowTitle(index))")
                }
            }

            rowContents(row, index: index)

            if layout == .ordered {
                movementControls(row, index: index)
            }
        }
        .buttonStyle(.borderless)
        .padding(.vertical, 4)
    }

    @ViewBuilder
    private func rowContents(
        _ row: StudioKitEditorRow,
        index: Int
    ) -> some View {
        let main = rowBinding(row, \.text)
        let detail = rowBinding(row, \.detail)
        let number = index + 1

        switch layout {
        case .match:
            textField("第 \(number) 对左侧文字", text: main)
            textField("第 \(number) 对右侧文字", text: detail)

        case .trade:
            textField("持有物品 \(number)", text: main)
            selectionButton(row, index: index, alternate: false)
            textField("可换物品 \(number)", text: detail)
            selectionButton(row, index: index, alternate: true)

        case .outcomes:
            textField("公开选择 \(number)", text: main)
            Text("保密剧情后果")
                .font(.caption)
                .foregroundStyle(.secondary)
            TextField("仅向选择此项的玩家展示", text: detail, axis: .vertical)
                .lineLimit(2...5)
                .textFieldStyle(.roundedBorder) // default-ok: plain text entry inside a game/studio panel; the kit has no TextFieldStyle (city-play port)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .accessibilityLabel("选择 \(number) 的保密剧情后果")
            Text("\(row.detail.unicodeScalars.count) / 300")
                .font(.caption)
                .foregroundStyle(.secondary)

        case .classify:
            textField("待分类文字 \(number)", text: main)
            Picker("第 \(number) 项所属组", selection: detail) {
                Text("未选").tag("")
                Text("甲组").tag("甲")
                Text("乙组").tag("乙")
            }
            .pickerStyle(.segmented) // default-ok: short two-way choice inside a game/studio panel (city-play port)

        case .mixer:
            textField("音轨名称 \(number)", text: main)
            Picker("第 \(number) 轨目标档位", selection: detail) {
                Text("未选").tag("")
                ForEach(0...3, id: \.self) { level in
                    Text("\(level) 档").tag(String(level))
                }
            }
            .pickerStyle(.menu)

        case .word:
            textField("单字 \(number)", text: main)
            Button {
                draft.appendCharacter(id: row.id)
            } label: {
                Label("加入答案", systemImage: "plus.circle")
            }
            .disabled(
                StudioKitEditorText.normalized(row.text).unicodeScalars.count != 1 ||
                StudioKitEditorText.normalized(draft.answer).unicodeScalars.count >= 8
            )
            .accessibilityLabel("将第 \(number) 张字卡加入答案")

        case .choice, .pair, .image, .window, .archive:
            textField(rowTitle(index), text: main)
            selectionButton(row, index: index, alternate: false)

        case .estimate:
            textField("例如分钟、米、件", text: main)

        default:
            textField(rowTitle(index), text: main)
        }
    }

    private func selectionButton(
        _ row: StudioKitEditorRow,
        index: Int,
        alternate: Bool
    ) -> some View {
        let selected = alternate ? row.alternateSelected : row.selected
        let pairFull = layout == .pair &&
            !selected &&
            draft.rows.filter(\.selected).count >= 2
        let title: String
        let context: String

        if layout == .trade {
            title = alternate
                ? (selected ? "已选为换取物品" : "选为换取物品")
                : (selected ? "已选为持有物品" : "选为持有物品")
            context = alternate ? "可换物品 \(index + 1)" : "持有物品 \(index + 1)"
        } else if layout == .pair {
            title = selected ? "取消正确项" : "选为正确项"
            context = rowTitle(index)
        } else {
            title = selected ? "已选为正确项" : "选为正确项"
            context = rowTitle(index)
        }

        return Button {
            draft.select(id: row.id, alternate: alternate)
        } label: {
            Label(
                title,
                systemImage: selected ? "checkmark.circle.fill" : "circle"
            )
        }
        .disabled(pairFull)
        .accessibilityLabel("\(context)，\(title)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func movementControls(
        _ row: StudioKitEditorRow,
        index: Int
    ) -> some View {
        HStack(spacing: 24) {
            Button {
                draft.moveRow(id: row.id, by: -1)
            } label: {
                Label("上移", systemImage: "arrow.up")
            }
            .disabled(index == 0)
            .accessibilityLabel("将第 \(index + 1) 项上移")

            Button {
                draft.moveRow(id: row.id, by: 1)
            } label: {
                Label("下移", systemImage: "arrow.down")
            }
            .disabled(index == draft.rows.count - 1)
            .accessibilityLabel("将第 \(index + 1) 项下移")
        }
    }

    private var wordSection: some View {
        Section {
            textField("保密拼词答案", text: $draft.answer)
            Text("已填写 \(StudioKitEditorText.normalized(draft.answer).unicodeScalars.count) / 8 字")
                .font(.caption)
                .foregroundStyle(.secondary)

            Button {
                draft.removeLastCharacter()
            } label: {
                Label("删除答案末字", systemImage: "delete.left")
            }
            .disabled(draft.answer.isEmpty)
        } header: {
            Text("拼词答案")
        } footer: {
            Text("可按顺序点按字卡下的“加入答案”，也可以直接输入。修改字卡后请重新核对答案。")
        }
    }
}
