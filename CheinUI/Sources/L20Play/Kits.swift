import CheinDesign
import SwiftUI

struct PlayKitPage: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L20Session

    @ViewBuilder var body: some View {
        let index = PlayKits.order.firstIndex(of: session.state) ?? 0
        let id = PlayKits.order[index]
        PlayScreen(navTitle: "玩法 · 全部", largeTitle: "玩法", trailing: .filter) {
            PlayCard {
                KitHost(id: id, onContinue: { session.report("已记在你的收藏里") })
                    .id(id)
            }
            .padding(.horizontal, CheinSpace.side)
            HStack(spacing: CheinSpace.cardGap) {
                PButton("‹ 上一种", en: "‹ Previous", kind: .secondary, haptic: .selection) { step(-1) }
                PButton("下一种 ›", en: "Next ›", kind: .secondary, haptic: .selection) { step(1) }
            }
            .padding(.horizontal, CheinSpace.side)
            Txt("\(PlayKits.cat[id] ?? "") · \(PlayKits.name[id] ?? "") · \(index + 1)/\(PlayKits.order.count)", en: "\(enCat(id)) · \(enName(id)) · \(index + 1)/\(PlayKits.order.count)", role: .secondary, align: .center)
                .frame(maxWidth: .infinity)
        }
    }

    private func step(_ delta: Int) {
        let order = PlayKits.order
        let index = order.firstIndex(of: session.state) ?? 0
        let next = (index + delta + order.count) % order.count
        session.setState(order[next])
    }

    private func enName(_ id: String) -> String { L20Copy.s(PlayKits.name[id] ?? id).en }
    private func enCat(_ id: String) -> String { L20Copy.s(PlayKits.cat[id] ?? "").en }
}

struct KitIndexSheet: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L20Session

    @ViewBuilder var body: some View {
        SheetScaffold(title: "玩法 · \(PlayKits.order.count) 种") {
            ForEach(PlayKits.cats, id: \.self) { cat in
                Txt(cat, style: .footnote, weight: .semibold, role: .secondary)
                Flow {
                    ForEach(PlayKits.order.filter { PlayKits.cat[$0] == cat }, id: \.self) { id in
                        CheinChip(L20Copy.s(PlayKits.name[id] ?? id).text(lang), isOn: session.state == id) {
                            session.setState(id)
                            session.sheet = nil
                        }
                    }
                }
            }
        }
    }
}

struct KitHost: View {
    let id: String
    var onContinue: () -> Void

    @ViewBuilder var body: some View {
        switch id {
        case "type": TypeKit(onContinue: onContinue)
        case "branch": BranchKit(onContinue: onContinue)
        case "hangman": HangmanKit(onContinue: onContinue)
        case "sort": SortKit(onContinue: onContinue)
        case "match": MatchKit(onContinue: onContinue)
        case "classify": ClassifyKit(onContinue: onContinue)
        case "accusation": AccusationKit(onContinue: onContinue)
        case "estimate": EstimateKit(onContinue: onContinue)
        case "random": RandomKit(onContinue: onContinue)
        case "bingo": BingoKit(onContinue: onContinue)
        case "note": NoteKit(onContinue: onContinue)
        case "pref": PrefKit(onContinue: onContinue)
        case "coop": CoopKit(onContinue: onContinue)
        case "board": BoardKit(onContinue: onContinue)
        case "photo": PhotoKit(title: "永嘉路街角 · 红砖与路牌留影", note: "站在交叉口公共人行道，拍下路牌、红砖老院墙或洋房门头等固定建筑", requirement: "画面包含路牌或红砖墙", onContinue: onContinue)
        case "scan": ScanKit(onContinue: onContinue)
        case "reaction": ReactionKit(onContinue: onContinue)
        case "stopwatch": StopwatchKit(onContinue: onContinue)
        case "countdown": CountdownKit(onContinue: onContinue)
        case "walk": WalkKit(onContinue: onContinue)
        case "compass": CompassKit(onContinue: onContinue)
        case "d20": D20Kit(onContinue: onContinue)
        case "dice": DiceKit(onContinue: onContinue)
        case "coin": CoinKit(onContinue: onContinue)
        default:
            QuizKit(
                lead: nil,
                title: "外滩海关大楼顶上的大钟，每到整点会敲响哪首曲子？",
                options: [
                    ("《东方红》", true, "对，1966 年起报时曲改为《东方红》，2003 年后整点又响起它。"),
                    ("《茉莉花》", false, "《茉莉花》是很多城市的报时曲，但不是海关大楼。"),
                    ("《威斯敏斯特》钟声", false, "建成时确实用它，后来换掉了。")
                ],
                hints: ["想想 1966 年。"],
                onContinue: onContinue
            )
        }
    }
}

struct KitHead: View {
    let kicker: String
    let title: String
    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            Txt(kicker, style: .footnote, weight: .semibold, role: .secondary)
            Txt(title, style: .title3, weight: .bold)
        }
    }
}

struct KitVerdict: View {
    let ok: Bool
    let title: String
    var titleEn: String? = nil
    let bodyText: String
    var bodyEn: String? = nil
    var points: String?
    var item: String?
    var nextTitle: String = "继续"
    var retry: (() -> Void)?
    let onContinue: () -> Void

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            Image(systemName: ok ? "checkmark.circle.fill" : "xmark.circle.fill")
                .font(.chein(.title2))
                .foregroundStyle(ok ? CheinColor.success : CheinColor.destructive)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
            Txt(title, en: titleEn, style: .title3, weight: .bold)
            Txt(bodyText, en: bodyEn, role: .secondary)
            if ok, let points {
                Txt(points, style: .footnote, weight: .semibold, role: .warning)
            }
            if ok, let item {
                Txt(item, style: .footnote, weight: .semibold, role: .success)
            }
            if ok {
                PButton(nextTitle, haptic: .success, action: onContinue)
            } else if let retry {
                PButton("重新作答", kind: .secondary, haptic: .warning, action: retry)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, CheinSpace.cardGap)
    }
}

struct QuizKit: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L20Session
    var lead: String?
    let title: String
    let options: [(String, Bool, String)]
    let hints: [String]
    var onContinue: () -> Void
    @State private var picked: Int?
    @State private var hintLevel = 0
    @State private var revealed = false
    @State private var tries = 0
    @State private var verdict: (Bool, String, String, String?)?

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            KitHead(kicker: "选项问答", title: title)
            if let lead { Txt(lead, role: .secondary) }
            ForEach(Array(options.enumerated()), id: \.offset) { index, option in
                Tap(action: {
                    guard verdict == nil else { return }
                    picked = index
                }, haptic: .selection) {
                    HStack(alignment: .top, spacing: CheinSpace.cardGap) {
                        Txt(["A", "B", "C", "D"][index], weight: .bold, role: mark(index))
                        Txt(option.0, role: mark(index))
                        Spacer(minLength: 0)
                    }
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                    .padding(.horizontal, CheinSpace.side)
                    .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.m))
                }
            }
            if hintLevel > 0, hintLevel <= hints.count {
                Txt("提示 \(hintLevel)/\(hints.count)　\(hints[hintLevel - 1])", en: "Hint \(hintLevel)/\(hints.count)  \(L20Copy.s(hints[hintLevel - 1]).en)", role: .secondary)
            }
            if verdict == nil, !hints.isEmpty {
                HStack(alignment: .firstTextBaseline, spacing: CheinSpace.cardGap) {
                    Tap(action: revealHint, haptic: .light) {
                        Txt(hintLevel >= hints.count ? "实在解不出，揭示答案" : "要个提示", role: .secondary)
                            .frame(minHeight: CheinHit.minimum, alignment: .leading)
                    }
                    Txt("当前最高 90 解谜分", style: .footnote, role: .secondary)
                    Spacer(minLength: 0)
                }
            }
            GateButton(title: "确认", ready: picked != nil, missing: "先选一个选项", haptic: .medium) { confirm() }
            if let verdict {
                KitVerdict(ok: verdict.0, title: verdict.1, bodyText: verdict.2, points: verdict.0 ? (revealed ? "+15 解谜分" : (tries <= 1 ? "+90 解谜分" : "+60 解谜分")) : nil, item: verdict.3, retry: verdict.0 ? nil : reset, onContinue: onContinue)
            }
        }
    }

    private func mark(_ index: Int) -> Ink {
        guard let verdict, picked == index else { return picked == index ? .inverse : .primary }
        return verdict.0 ? .success : .destructive
    }

    private func confirm() {
        guard verdict?.0 != true else { return }
        guard let picked else { session.report("先选一个选项"); return }
        tries += 1
        let option = options[picked]
        let first = tries == 1
        verdict = (option.1, option.1 ? "对了" : "还差一点", option.2, option.1 && first ? "获得 一张旧明信片" : nil)
    }

    private func revealHint() {
        if hintLevel >= hints.count {
            if let index = options.firstIndex(where: { $0.1 }) {
                picked = index
                revealed = true
                verdict = (true, "看了答案", "这一站记为「看了答案」，解谜分减半。", nil)
            }
        } else {
            hintLevel += 1
        }
    }

    private func reset() {
        verdict = nil
        picked = nil
        revealed = false
    }
}

struct TypeKit: View {
    @EnvironmentObject private var session: L20Session
    var onContinue: () -> Void
    @State private var text = ""
    @State private var hintLevel = 0
    @State private var cool = 0
    @State private var verdict: (Bool, String, String)?
    private let hints = ["传统上海民居大门外圈用坚固的条石围框。", "“库”是“箍”的谐音。"]

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            KitHead(kicker: "文字问答", title: "石库门的“石库”指的是门框的什么材料？打一个字。")
            CheinField("把你找到的字填在这里", text: $text)
            if hintLevel > 0 {
                Txt("提示 \(hintLevel)/\(hints.count)　\(hints[hintLevel - 1])", en: "Hint \(hintLevel)/\(hints.count)  \(L20Copy.s(hints[hintLevel - 1]).en)", role: .secondary)
            }
            if verdict?.0 != true {
                HStack(alignment: .firstTextBaseline, spacing: CheinSpace.cardGap) {
                    Tap(action: revealHint, haptic: .light) {
                        Txt(hintLevel >= hints.count ? "实在解不出，揭示答案" : "要个提示", role: .secondary)
                            .frame(minHeight: CheinHit.minimum, alignment: .leading)
                    }
                    Txt("当前最高 90 解谜分", style: .footnote, role: .secondary)
                    Spacer(minLength: 0)
                }
            }
            PButton(cool > 0 ? "\(cool) 秒后重试" : "提交", en: cool > 0 ? "Retry in \(cool) s" : nil, enabled: cool == 0, reason: cool > 0 ? "线索核对冷却中，5 秒后可再次提交" : nil) {
                guard verdict?.0 != true else { return }
                let trimmed = text.trimmingCharacters(in: .whitespaces)
                guard !trimmed.isEmpty else { session.report("先写下答案"); return }
                let ok = trimmed.contains("石")
                verdict = (ok, ok ? "对了" : "线索核对冷却中", ok ? "“石箍门”——大门外圈的那副石框。" : "线索核对冷却中，5 秒后可再次提交")
                if !ok { cool = 5 }
            }
            if let verdict {
                KitVerdict(ok: verdict.0, title: verdict.1, bodyText: verdict.2, points: verdict.0 ? (verdict.1 == "看了答案" ? "+15 解谜分" : "+90 解谜分") : nil, retry: verdict.0 ? nil : { self.verdict = nil }, onContinue: onContinue)
            }
        }
        .task(id: cool) {
            guard cool > 0 else { return }
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            if cool > 0 { cool -= 1 }
        }
    }

    private func revealHint() {
        if hintLevel >= hints.count {
            text = "石"
            verdict = (true, "看了答案", "这一站记为「看了答案」，解谜分减半。")
        } else {
            hintLevel += 1
        }
    }
}

struct BranchKit: View {
    var onContinue: () -> Void
    @State private var picked: String?
    @State private var end: (String, String)?
    private let choices = [
        ("今天不用猫主持", "结局 · 今天不用猫主持", "四点二十，门楼底下不用胖猫当借口。"),
        ("她自己定了时间", "结局 · 她自己定了时间", "群里冒出一排“早就等着你开口啦”。"),
        ("三条不用回的消息", "结局 · 三条不用回的消息", "她把三条消息一条一条看完。")
    ]

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            KitHead(kicker: "分支剧情", title: "门楼下的十分钟之约")
            Txt("三种告别都轻柔体面，选一个最符合你心意的收尾吧。")
            ForEach(choices, id: \.0) { choice in
                Tap(action: {
                    guard end == nil else { return }
                    picked = choice.0
                    end = (choice.1, choice.2)
                }, haptic: .selection) {
                    Txt(choice.0, role: picked == choice.0 ? .inverse : .primary)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                        .padding(.horizontal, CheinSpace.side)
                        .background(picked == choice.0 ? CheinColor.primaryFill : CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.m))
                }
                .disabled(end != nil && picked != choice.0)
            }
            Txt("不判对错，所以没有次数、没有对错色。", role: .secondary)
            if let end {
                KitVerdict(ok: true, title: end.0, bodyText: end.1, points: "+30 解谜分", onContinue: onContinue)
            }
        }
    }
}

struct HangmanKit: View {
    var onContinue: () -> Void
    @State private var letter = ""
    @State private var verdict: (Bool, String, String)?
    private let letters = ["高", "成", "慎", "嘉", "安"]

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            KitHead(kicker: "逐字猜词", title: "弄堂口那块牌子上写的是什么？")
            HStack(spacing: CheinSpace.cardGap) {
                slot("步", filled: true)
                slot(letter, filled: !letter.isEmpty)
                slot("里", filled: true)
            }
            .frame(maxWidth: .infinity)
            Flow {
                ForEach(letters, id: \.self) { item in
                    PButton(item, kind: .secondary, haptic: .selection) {
                        letter = item
                        let ok = item == "高"
                        verdict = (ok, ok ? "步高里" : "不是这个字", ok ? "1930 年建成，中法双语牌楼。" : "提示：步步高升。")
                    }
                }
            }
            if let verdict {
                KitVerdict(ok: verdict.0, title: verdict.1, bodyText: verdict.2, retry: { self.verdict = nil; letter = "" }, onContinue: onContinue)
            }
        }
    }

    private func slot(_ text: String, filled: Bool) -> some View {
        Txt(text.isEmpty ? " " : text, style: .title2, weight: .bold, align: .center)
            .frame(minWidth: CheinHit.minimum, minHeight: CheinSpace.fieldHeight)
            .background(filled ? CheinColor.secondaryFill : CheinColor.ground, in: CheinRadius.continuous(CheinRadius.m))
            .overlay { CheinRadius.continuous(CheinRadius.m).stroke(CheinColor.textTertiary, lineWidth: CheinRadius.xs) }
    }
}

struct SortKit: View {
    @Environment(\.cheinLang) private var lang
    var onContinue: () -> Void
    @State private var rows = [("东方明珠落成", "1994"), ("外滩开埠", "1843"), ("大世界开业", "1917"), ("国际饭店落成", "1934")]
    @State private var verdict: (Bool, String, String)?

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            KitHead(kicker: "排序", title: "按年代从早到晚排好")
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                HStack {
                    Txt("\(index + 1)", weight: .bold)
                    Txt("\(row.0) \(row.1)", en: "\(L20Copy.s(row.0).en) \(row.1)")
                    Spacer(minLength: 0)
                    Tap(action: { move(index, -1) }, haptic: .selection) {
                        Image(systemName: "chevron.up").frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    }
                    .accessibilityLabel(Text(L20Copy.s("上移").text(lang)))
                    Tap(action: { move(index, 1) }, haptic: .selection) {
                        Image(systemName: "chevron.down").frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    }
                    .accessibilityLabel(Text(L20Copy.s("下移").text(lang)))
                }
                .foregroundStyle(CheinColor.textPrimary)
            }
            PButton("确认顺序") { grade() }
            if let verdict {
                KitVerdict(ok: verdict.0, title: verdict.1, bodyText: verdict.2, retry: { self.verdict = nil }, onContinue: onContinue)
            }
        }
    }

    private func move(_ index: Int, _ delta: Int) {
        let next = index + delta
        guard rows.indices.contains(next) else { return }
        rows.swapAt(index, next)
    }

    private func grade() {
        let years = rows.map { Int($0.1) ?? 0 }
        let ok = zip(years, years.dropFirst()).allSatisfy { $0 <= $1 }
        let bad = zip(years, years.dropFirst()).filter { $0 > $1 }.count
        verdict = (ok, ok ? "顺序对了" : "顺序不对", ok ? "1843 → 1917 → 1934 → 1994" : "还有 \(bad) 处颠倒")
    }
}

struct MatchKit: View {
    @EnvironmentObject private var session: L20Session
    var onContinue: () -> Void
    private let left = ["霞飞路", "福开森路", "贝当路"]
    private let right = [("衡山路", 2), ("淮海中路", 0), ("武康路", 1)]
    @State private var picked: Int?
    @State private var pairs: [Int: Int] = [:]
    @State private var numbers: [Int: Int] = [:]
    @State private var nextPair = 0
    @State private var verdict: (Bool, String, String)?

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            KitHead(kicker: "连线", title: "把旧路名和今天的路名配起来")
            HStack(alignment: .top, spacing: CheinSpace.cardGap) {
                VStack(spacing: CheinSpace.cardGap) {
                    ForEach(Array(left.enumerated()), id: \.offset) { index, name in
                        choice(name, on: picked == index || pairs[index] != nil, badge: numbers[index]) { picked = index }
                    }
                }
                VStack(spacing: CheinSpace.cardGap) {
                    ForEach(right, id: \.0) { name, key in
                        choice(name, on: pairs.values.contains(key), badge: rightBadge(key)) {
                            guard let picked else { session.report("先点左边一项"); return }
                            nextPair += 1
                            pairs[picked] = key
                            numbers[picked] = nextPair
                            self.picked = nil
                        }
                    }
                }
            }
            GateButton(title: "提交", ready: pairs.count == left.count, missing: "还有没连上的") { grade() }
            if let verdict {
                KitVerdict(ok: verdict.0, title: verdict.1, bodyText: verdict.2, retry: { pairs = [:]; numbers = [:]; self.verdict = nil }, onContinue: onContinue)
            }
        }
    }

    private func choice(_ name: String, on: Bool, badge: Int?, action: @escaping () -> Void) -> some View {
        Tap(action: action, haptic: .selection) {
            HStack(spacing: CheinSpace.cardGap) {
                if let badge {
                    Txt("\(badge)", en: "\(badge)", weight: .bold, role: on ? .inverse : .accent)
                }
                Txt(name, role: on ? .inverse : .primary)
            }
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            .padding(.horizontal, CheinSpace.side)
            .background(on ? CheinColor.primaryFill : CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.m))
        }
    }

    private func rightBadge(_ key: Int) -> Int? {
        guard let left = pairs.first(where: { $0.value == key })?.key else { return nil }
        return numbers[left]
    }

    private func grade() {
        let ok = pairs[0] == 0 && pairs[1] == 1 && pairs[2] == 2
        if !ok {
            pairs = [:]
            numbers = [:]
        }
        verdict = (ok, ok ? "全部连对" : "有连错的", ok ? "霞飞路=淮海中路，福开森路=武康路，贝当路=衡山路" : "点「重新作答」再连一次")
    }
}

struct ClassifyKit: View {
    @Environment(\.cheinLang) private var lang
    var onContinue: () -> Void
    private let clues = ["扇骨磨得发亮的折扇", "钴蓝色水彩痕", "毛笔字启事"]
    private let people = ["周伯", "林眠", "小苏"]
    private let answers = [0, 1, 0]
    @State private var picks = [-1, -1, -1]
    @State private var verdict: (Bool, String, String)?

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            KitHead(kicker: "分类", title: "每条证据归到一个人")
            ForEach(Array(clues.enumerated()), id: \.offset) { index, clue in
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    Txt(clue)
                    HStack {
                        ForEach(Array(people.enumerated()), id: \.offset) { person, name in
                            CheinChip(L20Copy.s(name).text(lang), isOn: picks[index] == person) { picks[index] = person }
                        }
                    }
                }
            }
            GateButton(title: "提交", ready: picks.allSatisfy { $0 >= 0 }, missing: "先选一个选项") { grade() }
            if let verdict {
                KitVerdict(ok: verdict.0, title: verdict.1, bodyText: verdict.2, retry: { self.verdict = nil }, onContinue: onContinue)
            }
        }
    }

    private func grade() {
        let ok = zip(picks, answers).allSatisfy { $0 == $1 }
        verdict = (ok, ok ? "分对了" : "有一条分错了", ok ? "折扇和毛笔字都是周伯的笔路。" : "再看看毛笔字的笔路。")
    }
}

struct AccusationKit: View {
    @EnvironmentObject private var session: L20Session
    var onContinue: () -> Void
    private let people = [("周伯", "“顺路就是顺路。”", true), ("林眠", "“它答应过要来的。”", false), ("小苏", "“我只是来送猫粮。”", false)]
    @State private var picked: Int?
    @State private var armed = false
    @State private var verdict: (Bool, String, String)?

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            KitHead(kicker: "指认结案", title: "三张启事，是谁先贴的？")
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CheinSpace.cardGap), count: 3), spacing: CheinSpace.cardGap) {
                ForEach(Array(people.enumerated()), id: \.offset) { index, person in
                    Tap(action: { picked = index; armed = false }, haptic: .selection) {
                        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                            Txt(person.0, weight: .bold, role: picked == index ? .inverse : .primary)
                            Txt(person.1, style: .footnote, role: picked == index ? .inverse : .secondary)
                        }
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 2, alignment: .topLeading)
                        .padding(CheinSpace.side)
                        .background(picked == index ? CheinColor.primaryFill : CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.m))
                    }
                }
            }
            Txt("已获证词 3 条 · 指认后不能更改", role: .secondary)
            if let verdict {
                KitVerdict(ok: verdict.0, title: verdict.1, bodyText: verdict.2, onContinue: onContinue)
            } else {
                let name = picked.map { people[$0].0 }
                GateButton(title: armed ? "确认指认 \(name ?? "")？" : "指认", ready: picked != nil, missing: "先选一个人") {
                    guard let picked else { session.report("先选一个人"); return }
                    if !armed { armed = true; return }
                    let person = people[picked]
                    verdict = (person.2, person.2 ? "真相大白" : "指认错了", person.2 ? "扇面上的毛笔字，和右边那张启事是一个笔路。" : "他有不在场的理由。")
                }
            }
        }
    }
}

struct EstimateKit: View {
    @Environment(\.cheinLang) private var lang
    var onContinue: () -> Void
    @State private var value = 80.0
    @State private var locked: Int?

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            KitHead(kicker: "猜数字", title: "步高里一共有多少户人家？")
            Txt("\(Int(value))", en: "\(Int(value))", style: .largeTitle, weight: .bold, align: .center)
                .frame(maxWidth: .infinity)
            Slider(value: $value, in: 10...200, step: 1)
                .tint(CheinColor.textPrimary)
                .disabled(locked != nil)
                .accessibilityLabel(Text(L20Copy.s("估计数量").text(lang)))
            Txt("答案与容差都不下发 · 明天 10:00 揭晓", role: .secondary)
            PButton("押这个数", enabled: locked == nil) { locked = Int(value) }
            if let locked {
                KitVerdict(ok: true, title: "已押 \(locked) 户", titleEn: "Staked \(locked) households", bodyText: "竞猜不当场出结果，揭晓后通知你。", nextTitle: "好", onContinue: onContinue)
            }
        }
    }
}

struct RandomKit: View {
    var onContinue: () -> Void
    @State private var count = 0
    @State private var done = false
    private let cards = [
        ("去找一扇蓝色的门", "拍下它，再找一个同行者交换一个发现。"),
        ("问一位店主一个问题", "问他这条街以前叫什么。"),
        ("数一数梧桐", "从这里到下一个路口有几棵？")
    ]

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            KitHead(kicker: "城市随机卡", title: "翻开一张，照着做")
            PlayCard {
                if count == 0 {
                    Txt("？", style: .largeTitle, weight: .bold, align: .center).frame(maxWidth: .infinity)
                } else {
                    Txt("行动", style: .footnote, weight: .bold, role: .warning)
                    Txt(cards[min(count, cards.count) - 1].0, style: .title3, weight: .bold)
                    Txt(cards[min(count, cards.count) - 1].1, role: .secondary)
                }
            }
            Txt("已翻开 \(min(count, 2)) / 2", en: "Revealed \(min(count, 2)) / 2", role: .secondary)
            PButton(count >= 2 ? "完成" : "翻开一张", haptic: .rigid) {
                if count >= 2 { done = true } else if !done { count += 1 }
            }
            if done {
                KitVerdict(ok: true, title: "两张都翻过了", bodyText: "得分 40", points: "+40 解谜分", onContinue: onContinue)
            }
        }
    }
}

struct BingoKit: View {
    var onContinue: () -> Void
    private let names = ["永嘉路", "慎成里", "嘉澜庭", "襄阳南路", "步高里", "建国西路", "陕西南路", "衡山路", "复兴中路"]
    @State private var on: Set<Int> = [0, 1, 4]
    @State private var won = false
    private let lines = [[0, 1, 2], [3, 4, 5], [6, 7, 8], [0, 3, 6], [1, 4, 7], [2, 5, 8], [0, 4, 8], [2, 4, 6]]

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            KitHead(kicker: "九宫格", title: "走到一处点亮一格，连成一线就换奖")
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CheinSpace.cardGap), count: 3), spacing: CheinSpace.cardGap) {
                ForEach(Array(names.enumerated()), id: \.offset) { index, name in
                    Tap(action: { toggle(index) }, haptic: .selection) {
                        VStack {
                            Txt(String(format: "%02d", index + 1), style: .caption, role: on.contains(index) ? .inverse : .secondary)
                            Txt(name, style: .footnote, weight: .semibold, role: on.contains(index) ? .inverse : .primary, align: .center)
                        }
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
                        .background(on.contains(index) ? CheinColor.primaryFill : CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.m))
                    }
                }
            }
            Txt("演示：点一格 = 走到那里", role: .secondary, align: .center).frame(maxWidth: .infinity)
            if won {
                KitVerdict(ok: true, title: "连成一线", bodyText: "凭这一屏去柜台换奖", item: "获得 城市徽章", onContinue: onContinue)
            }
        }
    }

    private func toggle(_ index: Int) {
        if on.contains(index) { on.remove(index) } else { on.insert(index) }
        won = lines.contains { $0.allSatisfy { on.contains($0) } }
    }
}

struct NoteKit: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L20Session
    var onContinue: () -> Void
    @State private var notes = ["猫在三号门口晒太阳。", "慎成里的阿婆人很好。"]
    @State private var draft = ""
    @State private var chip: String?
    @State private var posted = false
    private let chips = ["到此一游", "这里很安静", "猫猫好胖"]

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            KitHead(kicker: "留言", title: "给下一个路过的人留一句")
            ForEach(Array(notes.enumerated()), id: \.offset) { index, note in
                HStack(alignment: .firstTextBaseline, spacing: CheinSpace.cardGap) {
                    Txt(note, role: .secondary)
                    if posted && index == 0 {
                        Txt(" · 刚刚", en: " · Just now", style: .footnote, role: .secondary)
                    }
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(CheinSpace.side)
                .background(posted && index == 0 ? CheinColor.secondaryFill : CheinColor.ground, in: CheinRadius.continuous(CheinRadius.m))
                .transition(.move(edge: .top).combined(with: .opacity))
            }
            .animation(CheinMotion.push, value: notes.count)
            Flow {
                ForEach(chips, id: \.self) { item in
                    CheinChip(L20Copy.s(item).text(lang), isOn: chip == item) { chip = item }
                }
            }
            NoteField(prompt: "写一句只属于你的话", text: $draft)
            if posted {
                KitVerdict(ok: true, title: "留言已贴上", bodyText: "后面的人会看到它", points: "+10 解谜分", onContinue: onContinue)
            } else {
                GateButton(title: "留下", ready: !(draft.trimmingCharacters(in: .whitespaces).isEmpty && chip == nil), missing: "先写一句") {
                    let line = draft.trimmingCharacters(in: .whitespaces).isEmpty ? (chip ?? "") : draft
                    guard !line.isEmpty else { session.report("先写一句"); return }
                    withAnimation(CheinMotion.push) {
                        notes.insert(line, at: 0)
                        draft = ""
                        posted = true
                    }
                }
            }
        }
    }
}

struct PrefKit: View {
    @EnvironmentObject private var session: L20Session
    var onContinue: () -> Void
    @State private var step = 1
    @State private var picked: String?
    @State private var done = false
    private let titles = ["今天你更想要哪一种下午？", "你更愿意走哪条路？", "要不要带上一个人？"]
    private let options = ["安静坐着", "一直在走", "和人聊天"]

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            KitHead(kicker: "装机校准 \(step) / 3", title: titles[min(step, 3) - 1])
            if done {
                KitVerdict(ok: true, title: "收下本站建议", bodyText: "慢一点，坐在口袋广场的长椅上。", onContinue: onContinue)
            } else {
                ForEach(options, id: \.self) { option in
                    Tap(action: { picked = option }, haptic: .selection) {
                        Txt(option, role: picked == option ? .inverse : .primary)
                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                            .padding(.horizontal, CheinSpace.side)
                            .background(picked == option ? CheinColor.primaryFill : CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.m))
                    }
                }
                GateButton(title: "下一步", ready: picked != nil, missing: "先选一个") {
                    guard picked != nil else { session.report("先选一个"); return }
                    if step >= 3 { done = true } else { step += 1; picked = nil }
                }
            }
        }
    }
}

struct CoopKit: View {
    var onContinue: () -> Void
    @State private var waiting = true
    @State private var pinging = false

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            KitHead(kicker: "多人协作 · 第 2 / 3 轮", title: "三个人各拿一块碎片")
            KV(key: "我 · 侦察员", value: "已完成本轮")
            KV(key: "林野 · 记录员", value: "已完成本轮")
            KV(key: "阿青 · 解码员", value: waiting ? "等待中…" : "已完成本轮")
            if waiting {
                PButton("提醒阿青", enabled: !pinging, haptic: .medium) {
                    pinging = true
                    Task {
                        try? await Task.sleep(nanoseconds: 1_200_000_000)
                        waiting = false
                    }
                }
            } else {
                KitVerdict(ok: true, title: "本轮协作完成", bodyText: "三块碎片拼出了下一站的方向", points: "+40 解谜分", onContinue: onContinue)
            }
        }
    }
}

struct BoardKit: View {
    var onContinue: () -> Void
    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            KitHead(kicker: "本局榜单", title: "同行者榜")
            KV(key: "1 · 第一队", value: "320 分")
            KV(key: "2 · 河岸队", value: "280 分")
            KV(key: "3 · 我们", value: "240 分")
            Txt("当前得分 240 · 再答对一站就能超过河岸队", role: .secondary)
            PButton("知道了", kind: .secondary, action: onContinue)
        }
    }
}

struct PhotoKit: View {
    let title: String
    let note: String
    let requirement: String
    var onContinue: () -> Void
    @State private var shot = false
    @State private var verdict: (Bool, String, String)?

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            KitHead(kicker: "拍照打卡", title: title)
            Txt(note, role: .secondary)
            ZStack {
                CheinRadius.continuous(CheinRadius.card)
                    .fill(shot ? CheinColor.secondaryFill : CheinColor.ground)
                    .frame(height: PlayMeasure.tile)
                if !shot {
                    VStack(spacing: CheinSpace.cardGap) {
                        Image(systemName: "camera").font(.chein(.title2)).foregroundStyle(CheinColor.textSecondary)
                        Txt(requirement, role: .secondary, align: .center)
                    }
                    .padding(CheinSpace.side)
                } else {
                    Txt("照片已在取景框里", role: .secondary)
                }
            }
            .overlay { CheinRadius.continuous(CheinRadius.card).stroke(CheinColor.textTertiary, lineWidth: CheinRadius.xs) }
            HStack(spacing: CheinSpace.cardGap) {
                PButton(shot ? "重新拍摄" : "拍照上传", kind: .secondary, haptic: .medium) { shot = true }
                GateButton(title: "提交", ready: shot, missing: "先拍一张") {
                    guard verdict == nil else { return }
                    verdict = (true, "照片已通过", "红砖配梧桐，开场仪式感有了。")
                }
            }
            if let verdict {
                KitVerdict(ok: verdict.0, title: verdict.1, bodyText: verdict.2, item: verdict.0 ? "获得 街角明信片" : nil, retry: { shot = false; self.verdict = nil }, onContinue: onContinue)
            }
        }
    }
}

struct ScanKit: View {
    var onContinue: () -> Void
    @State private var scanning = false
    @State private var done = false

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            KitHead(kicker: "扫码参与", title: "扫描现场的二维码")
            ZStack {
                CheinColor.ground.frame(height: PlayMeasure.tile)
                FixtureCode()
                if scanning && !done {
                    Txt("扫描中…", weight: .semibold, role: .success)
                }
            }
            .clipShape(CheinRadius.continuous(CheinRadius.card))
            Txt("扫完即完成，没有限时、没有次数。", role: .secondary)
            PButton(scanning ? "扫描中…" : "扫码", enabled: !scanning, haptic: .rigid) {
                scanning = true
                Task {
                    try? await Task.sleep(nanoseconds: 1_000_000_000)
                    scanning = false
                    done = true
                }
            }
            if done {
                KitVerdict(ok: true, title: "已到达", bodyText: "扫到了这一站的二维码", points: "+20 解谜分", onContinue: onContinue)
            }
        }
    }
}

struct ReactionKit: View {
    var onContinue: () -> Void
    @State private var phase = "idle"
    @State private var round = 0
    @State private var label = "点一下开始"
    @State private var labelEn: String? = nil
    @State private var lastMs = 0
    @State private var goAt = Date()
    @State private var done = false
    @State private var wait: Task<Void, Never>?

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            KitHead(kicker: "变色就点", title: "屏幕一变色就点")
            Tap(action: tap, haptic: .rigid) {
                Txt(label, en: labelEn, style: .title3, weight: .bold, role: phase == "go" ? .inverse : .primary, align: .center)
                    .frame(maxWidth: .infinity, minHeight: PlayMeasure.tile)
                    .background(phase == "go" ? CheinColor.success : CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.card))
            }
            Txt("三轮 · \(round) / 3", en: "Three rounds · \(round) / 3", role: .secondary, align: .center)
                .frame(maxWidth: .infinity)
            if done {
                KitVerdict(ok: true, title: "三轮完成", bodyText: "最好成绩 \(lastMs) 毫秒", bodyEn: "Best time \(lastMs) ms", onContinue: onContinue)
            }
        }
    }

    private func tap() {
        if done { return }
        if phase == "idle" || phase == "shown" {
            phase = "wait"
            label = "等变绿…"
            labelEn = nil
            wait?.cancel()
            let delay = UInt64.random(in: 900_000_000...2_500_000_000)
            wait = Task {
                try? await Task.sleep(nanoseconds: delay)
                if Task.isCancelled { return }
                goAt = Date()
                phase = "go"
                label = "点！"
                labelEn = "Tap!"
            }
        } else if phase == "wait" {
            wait?.cancel()
            phase = "idle"
            label = "太早了，再来"
            labelEn = "Too early, come back"
        } else if phase == "go" {
            let ms = max(1, Int(Date().timeIntervalSince(goAt) * 1000))
            lastMs = ms
            round += 1
            phase = round >= 3 ? "done" : "shown"
            if round >= 3 { done = true }
            label = "\(ms) 毫秒 · 再点一次"
            labelEn = "\(ms) ms · Tap again"
        }
    }
}

struct StopwatchKit: View {
    var onContinue: () -> Void
    @State private var running = false
    @State private var started = Date()
    @State private var shown = "0.00"
    @State private var left = 3
    @State private var tried = false
    @State private var verdict: (Bool, String, String, String)?

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            KitHead(kicker: "精准停表", title: "停在 10.00 秒")
            TimelineView(.periodic(from: .now, by: 0.05)) { context in
                let elapsed = context.date.timeIntervalSince(started)
                let text = running ? (elapsed < 3 ? String(format: "%.2f", elapsed) : "?.??") : shown
                Txt(text, en: text, style: .largeTitle, weight: .bold, align: .center)
                    .frame(maxWidth: .infinity)
            }
            Txt("容差 ±0.20 秒 · 还能停 \(left) 次", en: "Within ±0.20 s · \(left) stops left", role: .secondary, align: .center)
                .frame(maxWidth: .infinity)
            if let verdict {
                KitVerdict(
                    ok: verdict.0,
                    title: verdict.1,
                    titleEn: verdict.0 ? nil : "Off by \(verdict.3) s",
                    bodyText: verdict.2,
                    bodyEn: verdict.0 ? verdict.3 : nil,
                    retry: left > 0 ? { self.verdict = nil } : nil,
                    onContinue: onContinue
                )
            }
            PButton(running ? "停" : (tried ? "再来" : "开始"), haptic: .rigid) { toggle() }
        }
    }

    private func toggle() {
            if !running {
                started = Date()
                running = true
                tried = true
                verdict = nil
            } else {
            running = false
            let value = Date().timeIntervalSince(started)
            shown = String(format: "%.2f", value)
            left = max(0, left - 1)
            let ok = abs(value - 10) <= 0.2
            let gap = String(format: "%.2f", abs(value - 10))
            verdict = (ok, ok ? "正中！" : "差了 \(gap) 秒", ok ? "\(shown) 秒" : (left > 0 ? "再试一次" : "次数用完了"), ok ? "\(shown) s" : gap)
        }
    }
}

struct CountdownKit: View {
    var onContinue: () -> Void
    @State private var left = 60
    @State private var found = 0
    @State private var running = false
    @State private var verdict: (Bool, String, String)?

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            KitHead(kicker: "倒计时", title: "60 秒内找到三个红色邮筒")
            Txt("\(left)", en: "\(left)", style: .largeTitle, weight: .bold, role: .inverse, align: .center)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
                .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.card))
            HStack(spacing: CheinSpace.cardGap) {
                PButton("找到一个 (\(found)/3)", en: "Found one (\(found)/3)", kind: .secondary) {
                    guard verdict == nil else { return }
                    found += 1
                    if found >= 3 { verdict = (true, "三个都找到了", "剩余 \(left) 秒") }
                }
                PButton("开始", enabled: !running) { running = true }
            }
            if let verdict {
                KitVerdict(
                    ok: verdict.0,
                    title: verdict.1,
                    bodyText: verdict.2,
                    bodyEn: verdict.0 ? "\(left) s left" : "Found \(found) / 3",
                    onContinue: onContinue
                )
            }
        }
        .task(id: running) {
            guard running else { return }
            while left > 0, verdict == nil {
                try? await Task.sleep(nanoseconds: 300_000_000)
                if Task.isCancelled { return }
                left = max(0, left - 3)
            }
            if verdict == nil { verdict = (false, "时间到", "找到 \(found) / 3 个") }
        }
    }
}

struct WalkKit: View {
    @EnvironmentObject private var session: L20Session
    var onContinue: () -> Void
    @State private var left = 1200
    @State private var done = false

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            KitHead(kicker: "计步挑战", title: "还差多少步")
            Txt("\(left)", en: "\(left)", style: .largeTitle, weight: .bold, role: .warning, align: .center)
                .frame(maxWidth: .infinity)
            Txt("目标是商家配的，玩家改不得 · 低碳 +12 g", role: .secondary, align: .center)
                .frame(maxWidth: .infinity)
            if done {
                KitVerdict(ok: true, title: "走够了", bodyText: "一共走了 1200 步", onContinue: onContinue)
            } else {
                PButton("同步微信运动") {
                    left = max(0, left - 400)
                    if left == 0 { done = true } else { session.report("又走了 400 步") }
                }
            }
        }
    }
}

struct CompassKit: View {
    var onContinue: () -> Void
    @State private var angle = 0
    @State private var done = false

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            KitHead(kicker: "罗盘指向", title: "朝外滩的方向转身")
            ZStack {
                Circle().stroke(CheinColor.textTertiary, lineWidth: CheinRadius.xs)
                Txt("N", weight: .bold).offset(y: -CheinSpace.rowHeight)
                Capsule()
                    .fill(CheinColor.sealInk)
                    .frame(width: CheinRadius.xs, height: CheinSpace.rowHeight)
                    .rotationEffect(.degrees(Double(angle)))
            }
            .frame(width: PlayMeasure.tile, height: PlayMeasure.tile)
            .frame(maxWidth: .infinity)
            Txt("转动手机 · 注意脚下和车辆", role: .secondary, align: .center).frame(maxWidth: .infinity)
            if done {
                KitVerdict(ok: true, title: "已对准", bodyText: "你已经对准过这个方向了", onContinue: onContinue)
            }
            PButton(angle == 0 ? "开始" : "再转一点", haptic: .rigid) {
                angle += 40
                if angle >= 120 { done = true }
            }
        }
    }
}

struct D20Kit: View {
    @Environment(\.cheinLang) private var lang
    var onContinue: () -> Void
    private let levels = [("简单 DC 8", 8), ("普通 DC 12", 12), ("困难 DC 16", 16)]
    @State private var picked = 1
    @State private var roll: Int?
    @State private var verdict: (Bool, String, String)?

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            KitHead(kicker: "D20 检定", title: "翻过院墙看一眼（难度 12）")
            Flow {
                ForEach(Array(levels.enumerated()), id: \.offset) { index, level in
                    CheinChip(L20Copy.s(level.0).text(lang), isOn: picked == index) { picked = index }
                }
            }
            Txt(roll.map(String.init) ?? "20", en: roll.map(String.init) ?? "20", style: .largeTitle, weight: .bold, align: .center)
                .frame(maxWidth: .infinity)
            PButton("掷骰", haptic: .rigid) {
                let value = Int.random(in: 1...20)
                roll = value
                let dc = levels[picked].1
                let ok = value >= dc
                verdict = (ok, ok ? "成了" : "没过", "掷出 \(value)，需要 ≥ \(dc)")
            }
            if let verdict {
                KitVerdict(ok: verdict.0, title: verdict.1, bodyText: verdict.2, bodyEn: roll.map { "Rolled \($0), needs at least \(levels[picked].1)" }, retry: { self.verdict = nil }, onContinue: onContinue)
            }
        }
    }
}

struct DiceKit: View {
    var onContinue: () -> Void
    @State private var faces = (3, 4)
    @State private var rolled = false
    private let table = ["2–3 买一杯咖啡", "4–5 拍一扇窗", "6–7 问路一次", "8–9 找一只猫", "10–11 唱一句", "12 请同行吃糖"]

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            KitHead(kicker: "掷骰子", title: "掷到几，就做第几件事")
            HStack(spacing: CheinSpace.sectionTop) {
                die(faces.0)
                die(faces.1)
            }
            .frame(maxWidth: .infinity)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CheinSpace.cardGap), count: 3), spacing: CheinSpace.cardGap) {
                ForEach(table, id: \.self) { item in
                    Txt(item, style: .caption, align: .center)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .padding(CheinSpace.side)
                        .background(CheinColor.ground, in: CheinRadius.continuous(CheinRadius.m))
                }
            }
            if rolled {
                KitVerdict(ok: true, title: "点数和 \(faces.0 + faces.1)", titleEn: "Total \(faces.0 + faces.1)", bodyText: "照着格子做吧", onContinue: onContinue)
            }
            PButton("掷骰子", haptic: .rigid) {
                faces = (Int.random(in: 1...6), Int.random(in: 1...6))
                rolled = true
            }
        }
    }

    private func die(_ value: Int) -> some View {
        Txt("\(value)", en: "\(value)", style: .largeTitle, weight: .bold, align: .center)
            .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
            .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.m))
    }
}

struct CoinKit: View {
    var onContinue: () -> Void
    @State private var face: String?
    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            KitHead(kicker: "抛硬币", title: "正面左转，反面右转")
            Txt(face ?? "?", en: face.map { L20Copy.s($0).en } ?? "?", style: .largeTitle, weight: .bold, align: .center)
                .frame(maxWidth: .infinity, minHeight: PlayMeasure.tile)
                .background(CheinColor.secondaryFill, in: Circle())
            HStack(spacing: CheinSpace.cardGap) {
                Txt("正面 · 左转去慎成里", align: .center).frame(maxWidth: .infinity).padding(CheinSpace.side).background(CheinColor.ground, in: CheinRadius.continuous(CheinRadius.m))
                Txt("反面 · 右转去嘉澜庭", align: .center).frame(maxWidth: .infinity).padding(CheinSpace.side).background(CheinColor.ground, in: CheinRadius.continuous(CheinRadius.m))
            }
            if let face {
                KitVerdict(ok: true, title: face == "正" ? "正面" : "反面", bodyText: face == "正" ? "左转去慎成里" : "右转去嘉澜庭", onContinue: onContinue)
            }
            PButton("抛", haptic: .rigid) { face = Bool.random() ? "正" : "反" }
        }
    }
}
