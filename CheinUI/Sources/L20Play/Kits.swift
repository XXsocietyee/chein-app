import CheinAssets
import CheinDesign
import CheinRoute
import L19Games
import PhotosUI
import SwiftUI
#if os(iOS)
import UIKit
#endif

// play-kit: the 25 kits of `proto/pages/gameplay/kits.js`, shown one at a time in a glass card
// with ‹ 上一种 / 下一种 › and the 玩法 sheet (filter button). Every kit is live.

struct PlayKitPage: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @EnvironmentObject private var session: L20Session

    var body: some View {
        // CheinHost `<kit>-denied` / `<kit>-ax5` (Debug fixtures): the refused-permission path and Dynamic Type AX5.
        let host = KitHostState(session.state)
        PlayKitGallery()
            .environment(\.kitForcedDenied, host.denied)
            .dynamicTypeSize(host.ax5 ? .accessibility5 : typeSize)
    }
}

private struct PlayKitGallery: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinSessionPage) private var sessionPage
    @Environment(\.dynamicTypeSize) private var typeSize
    @EnvironmentObject private var session: L20Session

    @ViewBuilder var body: some View {
        let state = KitHostState(session.state).kit
        let known = PlayKits.isKnown(state)
        let index = PlayKits.order.firstIndex(of: state) ?? 0
        let id = known ? PlayKits.order[index] : state
        PlayScreen(largeTitle: "玩法 · 全部", trailing: .filter) {
            // `lookWrap`: the gallery sits on the default 星尘 look, below the large title.
            VStack(alignment: .leading, spacing: 0) {
                if sessionPage != nil {
                    Txt("本地练习 · 积分和奖励仅供体验", en: "Local practice · Points and rewards are simulated", style: .footnote, role: .secondary)
                        .padding(.horizontal, CheinSpace.side)
                }
                L20PlayKitGlassCard {
                    if !known {
                        CheinUnavailable(.updateApp)
                    } else if L20Play.needsStation(id, hosted: sessionPage != nil) {
                        StateBox(system: "mappin.slash", title: "暂不可用", detail: "请从正在游玩的站点打开此任务")
                    } else {
                        // 继续 goes on to the next kit, in the app and in CheinHost alike: nothing is saved here.
                        KitHost(id: id, onContinue: { step(1) })
                    }
                }
                .id(id)
                .transition(.opacity)
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinRadius.xs / 2)
                let steps = typeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(spacing: CheinRadius.s))
                    : AnyLayout(HStackLayout(spacing: CheinRadius.s))
                steps {
                    PButton("‹ 上一种", en: "‹ Previous", kind: .secondary, haptic: .selection) { step(-1) }
                    PButton("下一种 ›", en: "Next ›", kind: .secondary, haptic: .selection) { step(1) }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinRadius.s + CheinRadius.xs / 4)
                Txt("\(PlayKits.cat[id] ?? "") · \(PlayKits.name[id] ?? "") · \(index + 1)/\(PlayKits.order.count)", en: "\(enCat(id)) · \(enName(id)) · \(index + 1)/\(PlayKits.order.count)", style: .footnote, role: .secondary, align: .center)
                    .padding(.top, CheinRadius.s)
                    .frame(maxWidth: .infinity)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(alignment: .top) {
                L20KitStardust()
                    .frame(height: L20KitStardust.depth)
                    .offset(y: -CheinRadius.s)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            // The stage reaches up by the same 12 pt; without this it touches the system's large title.
            .padding(.top, CheinRadius.s)
        }
        .animation(CheinMotion.glass, value: id)
        // A note about the last kit never covers the next one.
        .onChange(of: id) { _, _ in session.outcome = nil }
    }

    private func step(_ delta: Int) {
        let order = PlayKits.order
        let index = order.firstIndex(of: KitHostState(session.state).kit) ?? 0
        let next = (index + delta + order.count) % order.count
        session.setState(order[next])
    }

    private func enName(_ id: String) -> String { L20Copy.s(PlayKits.name[id] ?? id).en }
    private func enCat(_ id: String) -> String { L20Copy.s(PlayKits.cat[id] ?? "").en }
}

/// `.gameplay-fam-stardust.gameplay-bg-auto` (proto `gameplay/_common.js`): the near-black 星尘 ground, eight faint
/// stars tiled every 260 × 340 pt and a 10 % accent glow from the top. Drawn still (no drift), so Reduce Motion needs
/// no fallback. It runs past the content so short kits still sit on stars to the bottom of the screen.
fileprivate struct L20KitStardust: View {
    @Environment(\.kitLook) private var look
    static let depth: CGFloat = 1600
    private static let tile = CGSize(width: 260, height: 340)
    /// (x, y) as a fraction of the tile, dot size in pt, white alpha (`#fff8` / `#fff9` / `#fff7` / `#fff6`).
    private static let stars: [(CGFloat, CGFloat, CGFloat, Double)] = [
        (0.12, 0.18, 1, 0.53), (0.72, 0.08, 1, 0.6), (0.40, 0.36, 1.5, 0.47), (0.88, 0.44, 1, 0.4),
        (0.22, 0.62, 1, 0.53), (0.60, 0.74, 1.5, 0.4), (0.08, 0.88, 1, 0.47), (0.92, 0.92, 1, 0.4)
    ]

    var body: some View {
        Canvas { context, size in
            let rect = CGRect(origin: .zero, size: size)
            context.fill(Path(rect), with: .color(look.bg))
            context.fill(Path(rect), with: .radialGradient(
                Gradient(colors: [look.accent.opacity(0.1), .clear]),
                center: CGPoint(x: size.width / 2, y: 0), startRadius: 0, endRadius: size.width * 0.72))
            var y: CGFloat = 0
            while y < size.height {
                var x: CGFloat = 0
                while x < size.width {
                    for star in Self.stars {
                        let d = star.2 * 1.5
                        let dot = CGRect(x: x + star.0 * Self.tile.width - d / 2, y: y + star.1 * Self.tile.height - d / 2, width: d, height: d)
                        context.fill(Path(ellipseIn: dot), with: .color(Color.white.opacity(star.3)))
                    }
                    x += Self.tile.width
                }
                y += Self.tile.height
            }
        }
    }
}

/// The gallery's kit card: `background:rgba(40,40,44,.55); backdrop-filter:blur(20px)` over the page.
fileprivate struct L20PlayKitGlassCard<Content: View>: View {
    @ViewBuilder var content: () -> Content

    @ViewBuilder var body: some View {
        let shape = CheinRadius.continuous(CheinRadius.card)
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            content()
                .padding(.vertical, CheinRadius.xs / 2)
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            ZStack {
                shape.fill(.ultraThinMaterial)
                shape.fill(CheinColor.surface.opacity(0.55))
            }
        }
        .overlay { shape.stroke(CheinColor.secondaryFill.opacity(0.3), lineWidth: 0.5) }
    }
}

/// Sheet `all`: 玩法 · 25 种, grouped by category, small secondary pills.
struct KitIndexSheet: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L20Session

    @ViewBuilder var body: some View {
        SheetScaffold(title: "玩法 · \(PlayKits.order.count) 种") {
            ForEach(PlayKits.cats, id: \.self) { cat in
                // `.gameplay-k`: 12 pt semibold, tertiary ink.
                Txt(cat, style: .caption, weight: .semibold, role: .tertiary)
                    .padding(.top, CheinSpace.cardGap / 2)
                Flow {
                    ForEach(PlayKits.order.filter { PlayKits.cat[$0] == cat }, id: \.self) { id in
                        CheinChip(L20Copy.s(PlayKits.name[id] ?? id).text(lang), isOn: KitHostState(session.state).kit == id) {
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
        case "qa":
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
        default:
            // A kit this build does not know never falls back to another kit.
            CheinUnavailable(.updateApp)
        }
    }
}

/// `.gameplay-kitk` kicker with its line icon on the right, then the 20pt title.
struct KitHead: View {
    let kicker: String
    var kickerEn: String? = nil
    let title: String
    var system: String? = nil

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap / 2) {
            HStack(spacing: CheinSpace.cardGap) {
                Txt(kicker, en: kickerEn, style: .footnote, weight: .semibold, role: .tertiary)
                Spacer(minLength: 0)
                if let system {
                    Image(systemName: system)
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textTertiary)
                        .accessibilityHidden(true)
                }
            }
            if !title.isEmpty {
                Txt(title, style: .title3, weight: .bold)
                    .accessibilityAddTraits(.isHeader)
            }
        }
    }
}

/// `GP.kitVerdict`: centred mark (green ✓ / red ✗), title, body, reward pills, 继续 or 重新作答.
/// `onward`: a miss with no tries left still offers 继续 (no reward), so the player is never stuck.
/// Pops in with the spring; a pass plays the light kit haptic.
struct KitVerdict: View {
    let ok: Bool
    let title: String
    var titleEn: String? = nil
    let bodyText: String
    var bodyEn: String? = nil
    var points: String?
    var item: String?
    var reward: Bool = true
    var showMark: Bool = true
    var nextTitle: String = "继续"
    var retry: (() -> Void)?
    var onward: Bool = false
    let onContinue: () -> Void
    @Environment(\.cheinLang) private var lang
    @State private var landed = 0

    @ViewBuilder var body: some View {
        VStack(spacing: CheinSpace.cardGap / 2) {
            if showMark {
                ZStack {
                    Circle().fill(ok ? CheinColor.success : CheinColor.destructive)
                    Image(systemName: ok ? "checkmark" : "xmark")
                        .font(.chein(.title2, weight: .bold))
                        .foregroundStyle(ok ? CheinColor.primaryText : CheinColor.textPrimary)
                }
                .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                .accessibilityHidden(true)
            }
            Txt(title, en: titleEn, style: .title3, weight: .bold, align: .center)
                .frame(maxWidth: .infinity)
            if !bodyText.isEmpty {
                Txt(bodyText, en: bodyEn, role: .secondary, align: .center)
                    .frame(maxWidth: .infinity)
            }
            if ok && reward {
                Flow {
                    FidAPill(text: points ?? "+30 解谜分")
                    if let item { FidAPill(text: item, role: .success) }
                }
                .frame(maxWidth: .infinity)
            }
            if ok || onward {
                PButton(nextTitle, haptic: .light, action: onContinue)
                    .padding(.top, CheinSpace.cardGap / 2)
            } else if let retry {
                PButton("重新作答", kind: .secondary, haptic: .light, action: retry)
                    .padding(.top, CheinSpace.cardGap / 4)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, CheinSpace.side)
        .accessibilityElement(children: .contain)
        .fidAPop()
        .cheinHaptic(.light, trigger: ok ? landed : 0)
        .onAppear {
            landed += 1
            // VoiceOver hears the result the moment it lands, not only when the player swipes to it.
            let head = lang == .en ? (titleEn ?? L20Copy.s(title).en) : title
            let tail = bodyText.isEmpty ? "" : (lang == .en ? (bodyEn ?? L20Copy.s(bodyText).en) : bodyText)
            KitSpeak.say(tail.isEmpty ? head : head + (lang == .en ? ". " : "，") + tail)
        }
    }
}

/// The 要个提示 row: reveals hints one by one, then 实在解不出，揭示答案.
private struct FidAHintRow: View {
    let level: Int
    let count: Int
    let action: () -> Void

    @ViewBuilder var body: some View {
        HStack(alignment: .center, spacing: CheinSpace.cardGap) {
            Tap(action: action, haptic: .light) {
                Txt(level >= count ? "实在解不出，揭示答案" : "要个提示", style: .footnote, weight: .semibold, role: .secondary)
                    .frame(minHeight: CheinHit.minimum, alignment: .leading)
                    .contentShape(Rectangle())
            }
            Txt("当前最高 90 解谜分", style: .footnote, role: .tertiary)
            Spacer(minLength: 0)
        }
    }
}

struct QuizKit: View {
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
        VStack(alignment: .leading, spacing: CheinSpace.cardGap / 2) {
            KitHead(kicker: "选项问答", title: title, system: "bubble.left")
            if let lead { Txt(lead, style: .subhead, role: .secondary) }
            ForEach(Array(options.enumerated()), id: \.offset) { index, option in
                FidAOption(label: option.0, badge: ["A", "B", "C", "D"][index], mark: mark(index)) { pick(index) }
            }
            if hintLevel > 0, hintLevel <= hints.count {
                FidAHint(text: "提示 \(hintLevel)/\(hints.count)　\(hints[hintLevel - 1])", en: "Hint \(hintLevel)/\(hints.count)  \(L20Copy.s(hints[hintLevel - 1]).en)")
            }
            if verdict?.0 != true, !hints.isEmpty {
                FidAHintRow(level: hintLevel, count: hints.count, action: revealHint)
            }
            // QA-327: once a result is up, only its own button (重新作答 or 继续) is the main action.
            if verdict == nil {
                PButton("确认", haptic: .medium) { confirm() }
            }
            if let verdict {
                KitVerdict(ok: verdict.0, title: verdict.1, bodyText: verdict.2, points: revealed ? "+15 解谜分" : (tries <= 1 ? "+90 解谜分" : "+60 解谜分"), item: verdict.3, retry: verdict.0 ? nil : reset, onContinue: onContinue)
                    .id("\(tries)-\(revealed)")
            }
        }
        .animation(CheinMotion.push, value: hintLevel)
    }

    private func mark(_ index: Int) -> FidAOptionMark {
        if revealed, options[index].1 { return .correct }
        guard picked == index else { return .idle }
        guard let verdict else { return .selected }
        return verdict.0 ? .correct : .wrong
    }

    /// `qa-pick`: picking again after a miss clears the red verdict.
    private func pick(_ index: Int) {
        guard verdict?.0 != true else { return }
        verdict = nil
        picked = index
    }

    private func confirm() {
        guard verdict?.0 != true else { return }
        guard let picked else { session.report("先选一个选项"); return }
        tries += 1
        let option = options[picked]
        verdict = (option.1, option.1 ? "对了" : "还差一点", option.1 ? option.2 : (option.2.isEmpty ? "再想想，答案就在附近" : option.2), option.1 && tries == 1 ? "获得 一张旧明信片" : nil)
    }

    private func revealHint() {
        if hintLevel >= hints.count {
            revealed = true
            verdict = (true, "看了答案", "这一站记为「看了答案」，解谜分减半。", nil)
        } else {
            hintLevel += 1
        }
    }

    private func reset() {
        verdict = nil
        picked = nil
    }
}

struct TypeKit: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L20Session
    var onContinue: () -> Void
    @State private var text = ""
    @State private var hintLevel = 0
    @State private var cool = 0
    @State private var revealed = false
    @State private var verdict: (Bool, String, String)?
    @FocusState private var focused: Bool
    private let hints = ["传统上海民居大门外圈用坚固的条石围框。", "“库”是“箍”的谐音。"]

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap / 2) {
            KitHead(kicker: "文字问答", title: "石库门的“石库”指的是门框的什么材料？打一个字。", system: "bubble.left")
            // The return key submits; 提交 and the return key both end editing so the result is not under the keyboard.
            CheinTextField(L20Copy.s("把你找到的字填在这里").text(lang), text: $text, submitLabel: .done, focus: $focused, onSubmit: submit)
                .accessibilityLabel(Text(L20Copy.s("答案").text(lang)))
                .toolbar {
                    ToolbarItemGroup(placement: .keyboard) {
                        Spacer()
                        Button(L20Copy.s("完成").text(lang)) { focused = false }
                    }
                }
            if hintLevel > 0 {
                FidAHint(text: "提示 \(hintLevel)/\(hints.count)　\(hints[hintLevel - 1])", en: "Hint \(hintLevel)/\(hints.count)  \(L20Copy.s(hints[hintLevel - 1]).en)")
            }
            if verdict?.0 != true {
                FidAHintRow(level: hintLevel, count: hints.count, action: revealHint)
                PButton(cool > 0 ? "\(cool) 秒后重试" : "提交", en: cool > 0 ? "Retry in \(cool) s" : nil, enabled: cool == 0, reason: cool > 0 ? "线索核对冷却中，5 秒后可再次提交" : nil) { submit() }
            }
            if let verdict {
                KitVerdict(ok: verdict.0, title: verdict.1, bodyText: verdict.2, points: verdict.0 ? (revealed ? "+15 解谜分" : "+90 解谜分") : nil, retry: verdict.0 ? nil : { self.verdict = nil }, onContinue: onContinue)
            }
        }
        .animation(CheinMotion.push, value: hintLevel)
        .task(id: cool) {
            guard cool > 0 else { return }
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            if cool > 0 { cool -= 1 }
        }
    }

    /// 提交 and the return key. An empty answer only shows 先写下答案, as before.
    private func submit() {
        guard cool == 0, verdict?.0 != true else { return }
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { session.report("先写下答案"); return }
        focused = false
        let ok = trimmed.contains("石")
        verdict = (ok, ok ? "对了" : "线索核对冷却中", ok ? "“石箍门”——大门外圈的那副石框。" : "线索核对冷却中，5 秒后可再次提交")
        if !ok { cool = 5 }
    }

    private func revealHint() {
        if hintLevel >= hints.count {
            focused = false
            text = "石"
            revealed = true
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
        VStack(alignment: .leading, spacing: CheinSpace.cardGap / 2) {
            KitHead(kicker: "分支剧情", title: "门楼下的十分钟之约", system: "point.topleft.down.to.point.bottomright.curvepath")
            Txt("三种告别都轻柔体面，选一个最符合你心意的收尾吧。")
                .padding(.bottom, CheinSpace.cardGap / 2)
            ForEach(choices, id: \.0) { choice in
                FidAOption(label: choice.0, system: "chevron.right", mark: picked == choice.0 ? .selected : .idle) {
                    guard end == nil else { return }
                    picked = choice.0
                    end = (choice.1, choice.2)
                }
                .disabled(end != nil)
                .opacity(end != nil && picked != choice.0 ? 0.5 : 1)
            }
            Txt("不判对错，所以没有次数、没有对错色。", style: .footnote, role: .secondary)
            if let end {
                KitVerdict(ok: true, title: end.0, bodyText: end.1, points: "+30 解谜分", onContinue: onContinue)
            }
        }
    }
}

/// Small 52pt-wide secondary pill used by 逐字猜词.
private struct FidALetter: View {
    let text: String
    let action: () -> Void

    @ViewBuilder var body: some View {
        Tap(action: action, haptic: .selection) {
            Txt(text, weight: .semibold, align: .center)
                .frame(minWidth: CheinSpace.cta, minHeight: CheinHit.minimum)
                .background(CheinColor.secondaryFill, in: Capsule())
        }
    }
}

struct HangmanKit: View {
    @Environment(\.cheinLang) private var lang
    var onContinue: () -> Void
    @State private var letter = ""
    @State private var verdict: (Bool, String, String)?
    private let letters = ["高", "成", "慎", "嘉", "安"]

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap / 2) {
            KitHead(kicker: "逐字猜词", title: "弄堂口那块牌子上写的是什么？", system: "pencil")
            HStack(spacing: CheinSpace.cardGap / 2) {
                slot("步", blank: false)
                slot(letter, blank: true)
                slot("里", blank: false)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, CheinSpace.cardGap / 2)
            // VoiceOver reads the sign as one word with the gap: 步、空、里.
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(lang == .en ? "Sign: Bu, blank, Li" : "牌子：步，空格，里"))
            .accessibilityValue(Text(letter.isEmpty ? "" : (lang == .en ? "Filled with \(letter)" : "填了 \(letter)")))
            Flow {
                ForEach(letters, id: \.self) { item in
                    FidALetter(text: item) {
                        guard verdict?.0 != true else { return }
                        withAnimation(CheinMotion.pop) { letter = item }
                        let ok = item == "高"
                        verdict = (ok, ok ? "步高里" : "不是这个字", ok ? "1930 年建成，中法双语牌楼。" : "提示：步步高升。")
                    }
                }
            }
            .frame(maxWidth: .infinity)
            if let verdict {
                KitVerdict(ok: verdict.0, title: verdict.1, bodyText: verdict.2, retry: { self.verdict = nil }, onContinue: onContinue)
                    .id(letter)
            }
        }
    }

    private func slot(_ text: String, blank: Bool) -> some View {
        let shape = CheinRadius.continuous(CheinRadius.s)
        return Txt(text.isEmpty ? " " : text, style: .title1, weight: .bold, align: .center)
            .frame(minWidth: CheinSpace.cta + CheinRadius.xs / 2, minHeight: CheinSpace.fieldHeight + CheinRadius.xs / 2)
            .background(blank ? Color.clear : CheinColor.secondaryFill, in: shape)
            .overlay {
                if blank {
                    shape.stroke(CheinColor.textTertiary, style: StrokeStyle(lineWidth: CheinRadius.xs / 4, dash: [CheinRadius.xs / 2, CheinRadius.xs / 2]))
                }
            }
    }
}

struct SortKit: View {
    @Environment(\.cheinLang) private var lang
    var onContinue: () -> Void
    private let items = [("东方明珠落成", "1994"), ("外滩开埠", "1843"), ("大世界开业", "1917"), ("国际饭店落成", "1934")]
    @State private var order = [0, 1, 2, 3]
    @State private var verdict: (Bool, String, String)?
    @State private var dropTarget: Int?
    @State private var moves = 0

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap / 2) {
            KitHead(kicker: "排序", title: "按年代从早到晚排好", system: "line.3.horizontal.decrease")
                .cheinHaptic(.selection, trigger: moves)
            ForEach(Array(order.enumerated()), id: \.element) { index, item in
                let row = items[item]
                HStack(spacing: CheinSpace.cardGap / 2) {
                    Txt("\(index + 1)", en: "\(index + 1)", weight: .bold)
                        .frame(minWidth: CheinSpace.side + CheinRadius.xs / 4)
                    Txt("\(row.0) \(row.1)", en: "\(L20Copy.s(row.0).en) \(row.1)", style: .subhead)
                    Spacer(minLength: 0)
                    arrow("arrow.up", label: "上移") { move(index, -1) }
                    arrow("arrow.down", label: "下移") { move(index, 1) }
                }
                .padding(.leading, CheinRadius.s)
                .padding(.trailing, CheinRadius.xs)
                .frame(minHeight: CheinSpace.cta + CheinRadius.xs / 2)
                .background(CheinColor.primaryFill.opacity(dropTarget == item ? 0.16 : 0.07), in: CheinRadius.continuous(CheinRadius.s))
                // VoiceOver: one element per row, position + event, moved with the rotor's 上移 / 下移 actions.
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(lang == .en ? "\(L20Copy.s(row.0).en) \(row.1)" : "\(row.0) \(row.1)"))
                .accessibilityValue(Text(lang == .en ? "Position \(index + 1) of \(order.count)" : "第 \(index + 1) 位，共 \(order.count) 位"))
                .accessibilityHint(Text(L20Copy.both("向上或向下轻扫选择上移、下移", "Swipe up or down to pick Move up or Move down").text(lang)))
                .accessibilityAction(named: Text(L20Copy.s("上移").text(lang))) { move(index, -1) }
                .accessibilityAction(named: Text(L20Copy.s("下移").text(lang))) { move(index, 1) }
                .contentShape(.dragPreview, CheinRadius.continuous(CheinRadius.s))
                // Long-press and drag a row onto another to reorder (system drag and drop); ↑ ↓ stay for one-step moves.
                .draggable(String(item))
                .dropDestination(for: String.self) { dropped, _ in
                    guard let first = dropped.first, let from = Int(first) else { return false }
                    return drop(from, onto: item)
                } isTargeted: { on in
                    dropTarget = on ? item : (dropTarget == item ? nil : dropTarget)
                }
            }
            // QA-327: 确认顺序 only while no result is up; a move after a miss clears the result and brings it back.
            if verdict == nil {
                PButton("确认顺序") { grade() }
                    .padding(.top, CheinSpace.cardGap / 4)
            }
            if let verdict {
                KitVerdict(ok: verdict.0, title: verdict.1, bodyText: verdict.2, bodyEn: verdict.0 ? nil : KitSort.left(inverted).en, retry: { self.verdict = nil }, onContinue: onContinue)
            }
        }
    }

    /// QA-325: every pair of rows in the wrong order, not only neighbours (1994, 1843, 1917, 1934 gives 3).
    private var inverted: Int {
        KitSort.outOfOrder(order.map { Int(items[$0].1) ?? 0 })
    }

    private func arrow(_ system: String, label: String, action: @escaping () -> Void) -> some View {
        Tap(action: action, haptic: .selection) {
            Image(systemName: system)
                .font(.chein(.footnote, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinHit.minimum - CheinRadius.xs, height: CheinHit.minimum - CheinRadius.xs)
                .background(CheinColor.secondaryFill, in: Circle())
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(Text(L20Copy.s(label).text(lang)))
    }

    private func move(_ index: Int, _ delta: Int) {
        let next = index + delta
        guard order.indices.contains(next) else { return }
        withAnimation(CheinMotion.push) { order.swapAt(index, next) }
        if verdict?.0 == false { verdict = nil }
        let row = items[order[next]]
        KitSpeak.say(lang == .en ? "\(L20Copy.s(row.0).en), position \(next + 1)" : "\(row.0)，第 \(next + 1) 位")
    }

    private func drop(_ item: Int, onto target: Int) -> Bool {
        guard item != target, let from = order.firstIndex(of: item), let to = order.firstIndex(of: target) else { return false }
        withAnimation(CheinMotion.push) {
            order.move(fromOffsets: IndexSet(integer: from), toOffset: to > from ? to + 1 : to)
        }
        dropTarget = nil
        moves += 1
        if verdict?.0 == false { verdict = nil }
        return true
    }

    private func grade() {
        let ok = inverted == 0
        verdict = (ok, ok ? "顺序对了" : "顺序不对", ok ? "1843 → 1917 → 1934 → 1994" : KitSort.left(inverted).zh)
    }
}

struct MatchKit: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @EnvironmentObject private var session: L20Session
    var onContinue: () -> Void
    private let left = ["霞飞路", "福开森路", "贝当路"]
    private let right = [("衡山路", 2), ("淮海中路", 0), ("武康路", 1)]
    @State private var picked: Int?
    @State private var pairs: [Int: Int] = [:]
    @State private var numbers: [Int: Int] = [:]
    @State private var nextPair = 0
    @State private var verdict: (Bool, String, String)?
    @State private var dropTarget: Int?

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap / 2) {
            KitHead(kicker: "连线", title: "把旧路名和今天的路名配起来", system: "point.topleft.down.to.point.bottomright.curvepath")
            // AX sizes: the two columns stack (old names, then today's) so long names never clip; tap-tap still pairs them.
            let columns = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinSpace.cardGap))
                : AnyLayout(HStackLayout(alignment: .top, spacing: CheinSpace.cardGap / 2))
            columns {
                VStack(spacing: CheinSpace.cardGap / 2) {
                    ForEach(Array(left.enumerated()), id: \.offset) { index, name in
                        FidAOption(label: name, badge: numbers[index].map(String.init), mark: picked == index ? .selected : .idle) {
                            guard pairs[index] == nil, verdict == nil else { return }
                            picked = index
                        }
                        .opacity(pairs[index] != nil ? 0.6 : 1)
                        .accessibilityValue(Text(pairs[index].map { key in pairedText(right.first(where: { $0.1 == key })?.0 ?? "") } ?? ""))
                        .accessibilityHint(Text(L20Copy.both("选中后，再选今天的路名配对", "Select, then pick today's name to pair it").text(lang)))
                        // Drag a left name onto its match on the right (system drag and drop); tap-tap still works.
                        .draggable(String(index))
                    }
                }
                VStack(spacing: CheinSpace.cardGap / 2) {
                    ForEach(right, id: \.0) { name, key in
                        FidAOption(label: name, badge: rightBadge(key).map(String.init), mark: dropTarget == key ? .selected : .idle) {
                            guard verdict == nil, !pairs.values.contains(key) else { return }
                            guard let picked else { session.report("先点左边一项"); return }
                            link(picked, key)
                        }
                        .opacity(pairs.values.contains(key) ? 0.6 : 1)
                        .accessibilityValue(Text(pairs.first(where: { $0.value == key }).map { pairedText(left[$0.key]) } ?? ""))
                        .dropDestination(for: String.self) { dropped, _ in
                            guard verdict == nil, !pairs.values.contains(key), let first = dropped.first, let from = Int(first), pairs[from] == nil else { return false }
                            link(from, key)
                            return true
                        } isTargeted: { on in
                            dropTarget = on ? key : (dropTarget == key ? nil : dropTarget)
                        }
                    }
                }
            }
            if verdict == nil {
                PButton("提交") {
                    guard pairs.count == left.count else { session.report("还有没连上的"); return }
                    grade()
                }
            }
            if let verdict {
                KitVerdict(ok: verdict.0, title: verdict.1, bodyText: verdict.2, retry: { pairs = [:]; numbers = [:]; nextPair = 0; self.verdict = nil }, onContinue: onContinue)
            }
        }
    }

    private func link(_ left: Int, _ key: Int) {
        nextPair += 1
        pairs[left] = key
        numbers[left] = nextPair
        picked = nil
        dropTarget = nil
    }

    private func pairedText(_ other: String) -> String {
        lang == .en ? "Paired with \(L20Copy.s(other).en)" : "已配对 \(other)"
    }

    private func rightBadge(_ key: Int) -> Int? {
        guard let left = pairs.first(where: { $0.value == key })?.key else { return nil }
        return numbers[left]
    }

    private func grade() {
        let ok = pairs[0] == 0 && pairs[1] == 1 && pairs[2] == 2
        verdict = (ok, ok ? "全部连对" : "有连错的", ok ? "霞飞路=淮海中路，福开森路=武康路，贝当路=衡山路" : "点「重新作答」再连一次")
    }
}

struct ClassifyKit: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L20Session
    var onContinue: () -> Void
    private let clues = ["扇骨磨得发亮的折扇", "钴蓝色水彩痕", "毛笔字启事"]
    private let people = ["周伯", "林眠", "小苏"]
    private let answers = [0, 1, 0]
    /// `P.ui.chips` selects the first chip of each row.
    @State private var picks = [0, 0, 0]
    @State private var verdict: (Bool, CheinCopy, CheinCopy)?

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap / 2) {
            KitHead(kicker: "分类", title: "每条证据归到一个人", system: "line.3.horizontal.decrease")
            ForEach(Array(clues.enumerated()), id: \.offset) { index, clue in
                VStack(alignment: .leading, spacing: CheinSpace.cardGap / 2) {
                    Txt(clue, style: .subhead)
                    Flow(spacing: CheinRadius.xs) {
                        ForEach(Array(people.enumerated()), id: \.offset) { person, name in
                            CheinChip(L20Copy.s(name).text(lang), isOn: picks[index] == person) {
                                picks[index] = person
                                if verdict?.0 == false { verdict = nil }
                            }
                            .accessibilityAddTraits(picks[index] == person ? .isSelected : [])
                        }
                    }
                }
                .padding(CheinRadius.s)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(CheinColor.primaryFill.opacity(0.07), in: CheinRadius.continuous(CheinRadius.card))
            }
            if verdict?.0 != true {
                PButton("提交") {
                    guard picks.allSatisfy({ $0 >= 0 }) else { session.report("每条证据都选一个人"); return }
                    grade()
                }
            }
            if let verdict {
                KitVerdict(ok: verdict.0, title: verdict.1.zh, titleEn: verdict.1.en, bodyText: verdict.2.zh, bodyEn: verdict.2.en, retry: { self.verdict = nil }, onContinue: onContinue)
            }
        }
    }

    /// The title counts the wrong rows; the text names only those rows, never a right one or the right person.
    private func grade() {
        let wrong = KitClassify.wrongRows(picks, answers: answers)
        let copy = KitClassify.verdict(wrong: wrong, clues: clues.map(L20Copy.s))
        verdict = (wrong.isEmpty, copy.title, copy.body)
    }
}

struct AccusationKit: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @EnvironmentObject private var session: L20Session
    var onContinue: () -> Void
    private let people = [("周伯", "“顺路就是顺路。”", true), ("林眠", "“它答应过要来的。”", false), ("小苏", "“我只是来送猫粮。”", false)]
    @State private var picked: Int?
    @State private var armed = false
    @State private var verdict: (Bool, String, String)?

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap / 2) {
            KitHead(kicker: "指认结案", title: "三张启事，是谁先贴的？", system: "person")
            // AX sizes: the three suspects stack instead of sharing one row.
            let suspects = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(spacing: CheinSpace.cardGap / 2))
                : AnyLayout(HStackLayout(alignment: .top, spacing: CheinSpace.cardGap / 2))
            suspects {
                ForEach(Array(people.enumerated()), id: \.offset) { index, person in
                    Tap(action: {
                        guard verdict == nil else { return }
                        picked = index
                        armed = false
                    }, haptic: .selection) {
                        VStack(alignment: .leading, spacing: CheinSpace.cardGap / 2) {
                            Txt(person.0, weight: .bold)
                            Txt(person.1, style: .footnote, role: .secondary)
                            Spacer(minLength: 0)
                        }
                        .padding(CheinSpace.cardGap)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 2, alignment: .topLeading)
                        .background(cardFill(index), in: CheinRadius.continuous(CheinRadius.s))
                        .overlay {
                            CheinRadius.continuous(CheinRadius.s)
                                .stroke(cardStroke(index), lineWidth: CheinRadius.xs * 0.1875)
                        }
                    }
                    .accessibilityAddTraits(picked == index ? .isSelected : [])
                }
            }
            .animation(CheinMotion.glass, value: picked)
            // QA-326: no 指认后不能更改 here: this kit only runs in the 玩法 gallery (KitHost), where a wrong accusation
            // offers 重新作答, and that button explains itself.
            Txt("已获证词 3 条", style: .footnote, role: .secondary)
            if let verdict {
                KitVerdict(ok: verdict.0, title: verdict.1, bodyText: verdict.2, retry: {
                    picked = nil
                    armed = false
                    self.verdict = nil
                }, onContinue: onContinue)
            } else {
                let name = picked.map { people[$0].0 } ?? ""
                PButton(armed ? "确认指认 \(name)？" : "指认", en: armed ? "Confirm you're accusing \(L20Copy.s(name).en)?" : nil, haptic: armed ? .heavy : .medium) {
                    guard let picked else { session.report("先选一个人"); return }
                    if !armed { armed = true; return }
                    let person = people[picked]
                    verdict = (person.2, person.2 ? "真相大白" : "指认错了", person.2 ? "扇面上的毛笔字，和右边那张启事是一个笔路。" : "他有不在场的理由。")
                    armed = false
                }
            }
        }
    }

    private func cardStroke(_ index: Int) -> Color {
        guard picked == index else { return CheinColor.secondaryFill }
        guard let verdict else { return CheinColor.textPrimary }
        return verdict.0 ? CheinColor.success : CheinColor.destructive
    }

    private func cardFill(_ index: Int) -> Color {
        guard picked == index, let verdict else { return CheinColor.surface }
        return verdict.0 ? CheinColor.success.opacity(0.14) : CheinColor.destructive.opacity(0.12)
    }
}

/// `.gameplay-lcd`: 56pt mono, tabular digits.
private struct FidALCD: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let text: String
    var role: Ink = .primary

    @ViewBuilder var body: some View {
        Text(text)
            .font(.chein(.largeTitle, weight: .bold).monospaced())
            // Tabular digits in every state, so the reading does not change width when the stopwatch stops.
            .monospacedDigit()
            .foregroundStyle(role.color)
            .contentTransition(.numericText())
            .scaleEffect(typeSize.isAccessibilitySize ? 1 : 1.6)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight + CheinRadius.card)
            .padding(.vertical, CheinRadius.xs)
            .accessibilityLabel(Text(text))
    }
}

struct EstimateKit: View {
    @Environment(\.cheinSessionPage) private var sessionPage
    @Environment(\.cheinLang) private var lang
    var onContinue: () -> Void
    @State private var value = 80.0
    @State private var locked: Int?

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap / 2) {
            KitHead(kicker: "猜数字", title: "步高里一共有多少户人家？", system: "info.circle")
            FidALCD(text: "\(Int(value))")
            Slider(value: $value, in: 10...200, step: 1)
                .tint(CheinColor.accent)
                .disabled(locked != nil)
                .accessibilityLabel(Text(L20Copy.s("估计数量").text(lang)))
                .cheinHaptic(.selection, trigger: Int(value) / 10)
            if sessionPage != nil {
                if let locked {
                    KitVerdict(ok: true, title: "你猜有 \(locked) 户", titleEn: "Your guess: \(locked) households", bodyText: "本地练习，不会发送开奖通知。", bodyEn: "Local practice. No notification will be sent.", reward: false, showMark: false, nextTitle: "好", onContinue: onContinue)
                } else {
                    PButton("确认猜测", en: "Confirm guess") { locked = Int(value) }
                }
            } else {
                Txt("答案与容差都不下发 · 明天 10:00 揭晓", style: .footnote, role: .secondary)
                PButton("押这个数", enabled: locked == nil, reason: locked == nil ? nil : "已押注，揭晓后通知你") { locked = Int(value) }
                if let locked {
                    KitVerdict(ok: true, title: "已押 \(locked) 户", titleEn: "Staked \(locked) households", bodyText: "竞猜不当场出结果，揭晓后通知你。", reward: false, showMark: false, nextTitle: "好", onContinue: onContinue)
                }
            }
        }
    }
}

struct RandomKit: View {
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.dynamicTypeSize) private var typeSize
    var onContinue: () -> Void
    @State private var count = 0
    @State private var flipped = false
    @State private var shown = 0
    @State private var done = false
    private let cards: [(String, String, Ink)] = [
        ("去找一扇蓝色的门", "拍下它，再找一个同行者交换一个发现。", .warning),
        ("问一位店主一个问题", "问他这条街以前叫什么。", .destructive),
        ("数一数梧桐", "从这里到下一个路口有几棵？", .accent)
    ]

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap / 2) {
            KitHead(kicker: "城市随机卡", title: "翻开一张，照着做", system: "sparkles")
            ZStack {
                face
                    .opacity(flipped ? 0 : 1)
                back
                    .opacity(flipped ? 1 : 0)
                    .rotation3DEffect(.degrees(reduce ? 0 : 180), axis: (x: 0, y: 1, z: 0))
            }
            .frame(minHeight: PlayMeasure.tile + CheinSpace.rowHeight - CheinRadius.xs)
            .frame(height: typeSize.isAccessibilitySize ? nil : PlayMeasure.tile + CheinSpace.rowHeight - CheinRadius.xs)
            // Reduce Motion: the card cross-fades to its back instead of turning over.
            .rotation3DEffect(.degrees(flipped && !reduce ? 180 : 0), axis: (x: 0, y: 1, z: 0), perspective: 0.6)
            .accessibilityElement(children: .combine)
            PButton(count >= 2 ? "完成" : "翻开一张", haptic: .rigid) { draw() }
                .padding(.top, CheinSpace.cardGap / 2)
            Txt("已翻开 \(count) / 2", en: "Revealed \(count) / 2", style: .footnote, role: .secondary)
            if done {
                KitVerdict(ok: true, title: "两张都翻过了", bodyText: "得分 40", bodyEn: "Score 40", points: "+40 解谜分", onContinue: onContinue)
            }
        }
    }

    private var face: some View {
        Text("？")
            .font(.chein(.title1, weight: .heavy))
            .foregroundStyle(CheinColor.textPrimary)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(KitPaint.cardFace, in: CheinRadius.continuous(CheinRadius.card))
    }

    private var back: some View {
        let card = cards[max(shown, 0) % cards.count]
        return VStack(alignment: .leading, spacing: CheinSpace.cardGap / 2) {
            Txt("行动", style: .footnote, weight: .semibold, role: .inverse)
            Txt(card.0, style: .title3, weight: .bold, role: .inverse)
            Txt(card.1, role: .inverse)
            Spacer(minLength: 0)
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(KitPaint.cardBacks[max(shown, 0) % KitPaint.cardBacks.count], in: CheinRadius.continuous(CheinRadius.card))
    }

    /// `rand-go`: un-flip, swap the card, flip again (0.52 s ease), two draws, then the verdict.
    private func draw() {
        guard !done else { return }
        if count >= 2 { done = true; return }
        let n = count
        count += 1
        if flipped {
            withAnimation(reduce ? CheinMotion.glass : CheinMotion.sheet) { flipped = false }
            Task {
                try? await Task.sleep(nanoseconds: 200_000_000)
                shown = n
                withAnimation(reduce ? CheinMotion.glass : CheinMotion.sheet) { flipped = true }
            }
        } else {
            shown = n
            withAnimation(reduce ? CheinMotion.glass : CheinMotion.sheet) { flipped = true }
        }
    }
}

struct BingoKit: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    var onContinue: () -> Void
    private let names = ["永嘉路", "慎成里", "嘉澜庭", "襄阳南路", "步高里", "建国西路", "陕西南路", "衡山路", "复兴中路"]
    @State private var on: Set<Int> = [0, 1, 4]
    @State private var won = false
    private let lines = [[0, 1, 2], [3, 4, 5], [6, 7, 8], [0, 3, 6], [1, 4, 7], [2, 5, 8], [0, 4, 8], [2, 4, 6]]

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap / 2) {
            KitHead(kicker: "九宫格", title: "走到一处点亮一格，连成一线就换奖", system: "qrcode")
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CheinSpace.cardGap / 2), count: 3), spacing: CheinSpace.cardGap / 2) {
                ForEach(Array(names.enumerated()), id: \.offset) { index, name in
                    let lit = on.contains(index)
                    Button {
                        toggle(index)
                    } label: {
                        VStack(alignment: .leading, spacing: 0) {
                            Text(String(format: "%02d", index + 1))
                                .font(.chein(.caption, weight: .semibold).monospacedDigit())
                                .foregroundStyle(lit ? CheinColor.primaryText : CheinColor.textSecondary)
                            Spacer(minLength: 0)
                            Txt(name, style: .footnote, role: lit ? .inverse : .primary)
                        }
                        .padding(CheinSpace.cardGap / 2)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        .modifier(KitSquare(on: !typeSize.isAccessibilitySize))
                        .background(lit ? CheinColor.primaryFill : CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
                    }
                    .buttonStyle(FidABingoPress())
                    .cheinHaptic(.selection, trigger: lit)
                    .accessibilityAddTraits(lit ? .isSelected : [])
                }
            }
            .animation(CheinMotion.glass, value: on)
            Txt("点一格走过去", style: .footnote, role: .secondary, align: .center).frame(maxWidth: .infinity)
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

/// `.gameplay-cellb:active` scale 0.94 on the spring.
private struct FidABingoPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(CheinMotion.pop, value: configuration.isPressed)
    }
}

struct FidANote: Identifiable {
    let id = UUID()
    let copy: CheinCopy

    init(sample: String) { copy = L20Copy.s(sample) }
    init(verbatim text: String) { copy = L20Copy.both(text, text) }
}

enum L20Note {
    static let choices = ["到此一游", "这里很安静", "猫猫好胖"]
    static let limit = 60

    static func text(_ draft: String, fallback: String) -> String {
        let typed = draft.prefix(limit).trimmingCharacters(in: .whitespacesAndNewlines)
        return typed.isEmpty ? fallback : typed
    }
}

struct NoteKit: View {
    @Environment(\.cheinSessionPage) private var sessionPage
    @Environment(\.cheinLang) private var lang
    var onContinue: () -> Void
    @State private var notes = [FidANote(sample: "猫在三号门口晒太阳。"), FidANote(sample: "慎成里的阿婆人很好。")]
    @State private var draft = ""
    @State private var chip = L20Note.choices[0]
    @ScaledMetric(relativeTo: .subheadline) private var inputHeight: CGFloat = 96
    @FocusState private var focused: Bool
    @State private var posted = false

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Group {
                if sessionPage != nil {
                    Txt("留言仅在本次练习中可见", en: "Your note is visible only in this practice session", role: .secondary)
                } else {
                    KitHead(kicker: "留言", title: "给下一个路过的人留一句", system: "pencil")
                }
            }
            .padding(.bottom, 13)
            ForEach(Array(notes.enumerated()), id: \.element.id) { index, note in
                let fresh = posted && index == 0
                HStack(alignment: .firstTextBaseline, spacing: 0) {
                    Txt(copy: note.copy, style: .footnote)
                    if fresh {
                        Txt(" · 刚刚", en: " · Just now", style: .footnote, role: .secondary)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, CheinSpace.cardGap * 0.625)
                .frame(maxWidth: .infinity, minHeight: 38, alignment: .leading)
                .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
                .overlay {
                    if fresh {
                        CheinRadius.continuous(CheinRadius.s).stroke(CheinColor.success, lineWidth: 1)
                    }
                }
                .padding(.bottom, 6)
                .transition(.asymmetric(insertion: .offset(y: CheinSpace.titleToContent).combined(with: .opacity), removal: .opacity))
            }
            phrases
            input
            PButton("留下") {
                focused = false
                let line = L20Note.text(draft, fallback: L20Copy.s(chip).text(lang))
                withAnimation(CheinMotion.push) {
                    notes.insert(FidANote(verbatim: line), at: 0)
                    draft = ""
                    posted = true
                }
            }
            .accessibilityHint(Text(lang == .en ? "Leave this note" : "留下这条留言"))
            .padding(.top, CheinSpace.cardGap)
            .padding(.bottom, posted ? CheinSpace.cardGap / 2 : 0)
            if posted {
                if sessionPage != nil {
                    PButton("下一种 ›", en: "Next ›", action: onContinue)
                } else {
                    KitVerdict(ok: true, title: "留言已贴上", bodyText: "后面的人会看到它", points: "+10 解谜分", onContinue: onContinue)
                        .id(notes.count)
                }
            }
        }
    }

    private var phrases: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(L20Note.choices, id: \.self) { item in
                    let selected = chip == item
                    Button { chip = item } label: {
                        Txt(item, style: .subhead, weight: selected ? .semibold : .medium, role: selected ? .inverse : .primary)
                            .padding(.horizontal, CheinSpace.side)
                            .frame(minHeight: 36)
                            .background(selected ? CheinColor.primaryFill : CheinColor.textPrimary.opacity(0.08), in: Capsule())
                            .overlay {
                                if !selected { Capsule().strokeBorder(CheinColor.textPrimary.opacity(0.14), lineWidth: 0.5) }
                            }
                            .padding(.vertical, 6)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(PlayPressStyle())
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
        .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
    }

    private var input: some View {
        let prompt = L20Copy.s("写一句只属于你的话").text(lang)
        let shape = CheinRadius.continuous(CheinRadius.s)
        return TextField(prompt, text: $draft, axis: .vertical)
            .focused($focused)
            .lineLimit(3)
            .font(.chein(.subhead))
            .foregroundStyle(CheinColor.textPrimary)
            .padding(.vertical, 12)
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: max(96, inputHeight), alignment: .topLeading)
            .background(CheinColor.textPrimary.opacity(0.06), in: shape)
            .overlay {
                shape.strokeBorder(CheinColor.textPrimary.opacity(focused ? 1 : 0.14), lineWidth: 1.5)
                    .allowsHitTesting(false)
            }
            .contentShape(Rectangle())
            .onTapGesture { focused = true }
            .accessibilityLabel(prompt)
            .onChange(of: draft) { _, next in
                if next.count > L20Note.limit { draft = String(next.prefix(L20Note.limit)) }
            }
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button(L20Copy.s("完成").text(lang)) { focused = false }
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
    /// One set of answers per question (the prototype reused the first set for all three).
    private let options = [
        ["安静坐着", "一直在走", "和人聊天"],
        ["林荫小路", "热闹老街", "沿河步道"],
        ["一个人走", "带上一位朋友", "到时再说"]
    ]

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap / 2) {
            KitHead(kicker: "装机校准 \(step) / 3", kickerEn: "Setup calibration \(step) / 3", title: titles[min(step, 3) - 1])
                .id(step)
                .transition(.opacity)
            ForEach(options[min(step, 3) - 1], id: \.self) { option in
                FidAOption(label: option, badge: "", mark: picked == option ? .selected : .idle) {
                    guard !done else { return }
                    picked = option
                }
            }
            if !done {
                PButton("下一步") {
                    guard picked != nil else { session.report("先选一个"); return }
                    if step >= 3 {
                        done = true
                    } else {
                        withAnimation(CheinMotion.glass) {
                            step += 1
                            picked = nil
                        }
                    }
                }
            } else {
                KitVerdict(ok: true, title: "收下本站建议", bodyText: "慢一点，坐在口袋广场的长椅上。", reward: false, onContinue: onContinue)
            }
        }
    }
}

struct CoopKit: View {
    var onContinue: () -> Void
    @State private var waiting = true
    @State private var pinging = false

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap / 2) {
            KitHead(kicker: "多人协作 · 第 2 / 3 轮", title: "三个人各拿一块碎片")
            KitKV(name: "我", role: "侦察员", value: "已完成本轮")
            KitKV(name: "林野", role: "记录员", value: "已完成本轮")
            KitKV(name: "阿青", role: "解码员", value: waiting ? "等待中…" : "已完成本轮")
                .animation(CheinMotion.glass, value: waiting)
            if waiting {
                FidABusyButton(title: "提醒阿青", busy: pinging) {
                    pinging = true
                    Task {
                        try? await Task.sleep(nanoseconds: 1_200_000_000)
                        pinging = false
                        waiting = false
                    }
                }
                .padding(.top, CheinSpace.cardGap / 2)
            } else {
                KitVerdict(ok: true, title: "本轮协作完成", bodyText: "三块碎片拼出了下一站的方向", points: "+40 解谜分", onContinue: onContinue)
            }
        }
    }
}

struct BoardKit: View {
    var onContinue: () -> Void
    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap / 2) {
            KitHead(kicker: "本局榜单", title: "同行者榜")
            KitKV(name: "1 · 第一队", value: "320 分", valueEn: "320 pts")
            KitKV(name: "2 · 河岸队", value: "280 分", valueEn: "280 pts")
            KitKV(name: "3 · 我们", value: "240 分", valueEn: "240 pts")
            Txt("当前得分 240 · 再答对一站就能超过河岸队", style: .footnote, role: .secondary)
            PButton("知道了", kind: .secondary, action: onContinue)
        }
    }
}

/// `K.photo`: dashed viewfinder → 拍照上传 (0.7 s busy) → 重新拍摄 + 提交 (0.9 s busy) → verdict.
/// `reject` mirrors `data-reject="1"`: the first photo is turned down, the retake passes.
struct PhotoKit: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.kitForcedDenied) private var forcedDenied
    let title: String
    let note: String
    let requirement: String
    var reject: Bool = false
    var onContinue: () -> Void
    @State private var shots = 0
    @State private var taking = false
    @State private var sending = false
    @State private var verdict: (Bool, String, String)?
    /// The player's own picture (camera or library); `nil` shows the fixture shot.
    @State private var image: Image?
    @State private var choosing = false
    @State private var camera = false
    @State private var library = false
    @State private var item: PhotosPickerItem?

    @ViewBuilder var body: some View {
        let shape = CheinRadius.continuous(CheinRadius.m)
        VStack(alignment: .leading, spacing: CheinSpace.cardGap / 2) {
            KitHead(kicker: "拍照打卡", title: title, system: "camera.fill")
            Txt(note, style: .subhead, role: .secondary)
                .padding(.bottom, CheinSpace.cardGap / 4)
            ZStack {
                if shots == 0 {
                    shape
                        .fill(CheinColor.surface)
                        .overlay { PoiStripes().clipShape(shape) }
                        .overlay {
                            shape.stroke(CheinColor.textTertiary, style: StrokeStyle(lineWidth: CheinRadius.xs * 0.1875, dash: [CheinRadius.xs * 0.75, CheinRadius.xs / 2]))
                        }
                    VStack(spacing: CheinSpace.cardGap / 2) {
                        Image(systemName: "camera.fill")
                            .font(.chein(.title1))
                            .foregroundStyle(CheinColor.textPrimary)
                        Txt(requirement, style: .footnote, role: .secondary, align: .center)
                    }
                    .padding(CheinSpace.side)
                    .transition(.opacity)
                } else if let image {
                    Color.clear
                        .overlay { image.resizable().scaledToFill() }
                        .clipShape(shape)
                        .accessibilityElement()
                        .accessibilityLabel(Text(L20Copy.s("已拍摄的照片").text(lang)))
                        .transition(.opacity)
                } else {
                    CheinPicture("gameplay/ch-9914611.jpg")
                        .clipShape(shape)
                        .accessibilityElement()
                        .accessibilityLabel(Text(L20Copy.s("已拍摄的照片").text(lang)))
                        .transition(.opacity)
                }
            }
            .frame(height: PlayMeasure.tile + CheinSpace.side + CheinRadius.xs / 2)
            .animation(CheinMotion.glass, value: shots)
            PhotoKitActions {
                FidABusyButton(title: shots > 0 ? "重新拍摄" : "拍照上传", kind: .secondary, busy: taking, enabled: !sending && verdict?.0 != true) { take() }
                    // Anchored here, so the popover points at the button that was tapped, not at the whole kit.
                    .background { sourceDialog }
                FidABusyButton(title: "提交", busy: sending, enabled: shots > 0 && !taking && verdict?.0 != true) { submit() }
            }
            .padding(.top, CheinSpace.cardGap / 4)
            if cameraOff && shots == 0 {
                // Camera refused: the library photo is judged by the same requirement, so it is not an easier path.
                Txt("相机未开启 · 可以从相册选一张在这里拍的照片，审核标准相同", en: "Camera is off · Choose a photo you took here; it's checked the same way", style: .footnote, role: .secondary)
            }
            if let verdict {
                KitVerdict(ok: verdict.0, title: verdict.1, bodyText: verdict.2, item: verdict.0 ? "获得 街角明信片" : nil, retry: { self.verdict = nil }, onContinue: onContinue)
                    .id(shots * 10 + (verdict.0 ? 1 : 0))
            }
        }
        .photosPicker(isPresented: $library, selection: $item, matching: .images)
        .onChange(of: item) { _, next in
            guard let next else { return }
            taking = true
            Task {
                let data = try? await next.loadTransferable(type: Data.self)
                taking = false
                item = nil
                guard let data, let picked = Self.image(data) else { return }
                land(picked)
            }
        }
        #if os(iOS)
        .fullScreenCover(isPresented: $camera) {
            L20PoiCamera { jpeg, _, _ in
                camera = false
                guard let jpeg, let picked = Self.image(jpeg) else { return }
                land(picked)
            }
            .ignoresSafeArea()
        }
        #endif
    }

    /// Camera refused in Settings (or CheinHost `photo-denied`): 拍照上传 offers the library only.
    private var cameraOff: Bool { forcedDenied || KitSensors.cameraDenied }

    /// 拍照上传: the system camera when the device has one, the photo library otherwise; the prototype's
    /// scripted shot remains only as the CheinHost fixture. The app's accent (AccentColor, a red) tinted these
    /// plain actions like destructive ones, so the dialog takes the label colour instead.
    private var sourceDialog: some View {
        Color.clear
            .accessibilityHidden(true)
            .confirmationDialog(L20Copy.s("拍照上传").text(lang), isPresented: $choosing, titleVisibility: .hidden) {
                if KitSensors.cameraAvailable && !cameraOff {
                    Button(L20Copy.both("拍照", "Take photo").text(lang)) { camera = true }
                }
                Button(L20Copy.both("从相册选择", "Choose from library").text(lang)) { library = true }
                if KitSensors.scriptedFallback {
                    Button(L20Copy.both("使用示例照片", "Use sample photo").text(lang)) { fixtureShot() }
                }
                Button(L20Copy.both("取消", "Cancel").text(lang), role: .cancel) {}
            }
            .tint(CheinColor.textPrimary)
    }

    private func take() {
        guard !taking else { return }
        verdict = nil
        choosing = true
    }

    /// CheinHost / preview fixture: the prototype's 0.7 s `photo-take` with the sample street-corner shot.
    private func fixtureShot() {
        taking = true
        Task {
            try? await Task.sleep(nanoseconds: 700_000_000)
            taking = false
            image = nil
            shots += 1
        }
    }

    private func land(_ picked: Image) {
        withAnimation(CheinMotion.glass) {
            image = picked
            shots += 1
        }
    }

    static func image(_ data: Data) -> Image? {
        #if os(iOS)
        guard let ui = UIImage(data: data) else { return nil }
        return Image(uiImage: ui)
        #else
        return nil
        #endif
    }

    private func submit() {
        guard !sending, shots > 0 else { return }
        sending = true
        Task {
            try? await Task.sleep(nanoseconds: 900_000_000)
            sending = false
            let ok = !(reject && shots < 2)
            verdict = (ok, ok ? "照片已通过" : "还差一点", ok ? "红砖配梧桐，开场仪式感有了。" : "画面里没看到路牌，请重新拍摄照片")
        }
    }
}

struct ScanKit: View {
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.cheinLang) private var lang
    @Environment(\.kitForcedDenied) private var forcedDenied
    @EnvironmentObject private var session: L20Session
    var onContinue: () -> Void
    @State private var scanning = false
    @State private var done = false
    @State private var sweep = false
    /// VisionKit is running inside the viewfinder (device with a camera and DataScanner support).
    @State private var live = false
    /// The camera prompt was refused in this session.
    @State private var refused = false
    /// 手动输入: the 6 digits printed under the code (`play-scan` `manual`), the equal path without a camera.
    @State private var manual = false
    @State private var code = ""

    /// No camera to scan with: refused, restricted, or a device without DataScanner (CheinHost `scan-denied`).
    private var cameraOff: Bool { forcedDenied || refused || KitSensors.cameraDenied }
    private var noScanner: Bool { !KitSensors.scannerAvailable && !KitSensors.scriptedFallback }

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap / 2) {
            KitHead(kicker: "扫码参与", title: manual ? "输入现场编号" : "扫描现场的二维码", system: "qrcode")
            if manual {
                if !done { manualEntry }
            } else if cameraOff || noScanner {
                if !done { blocked }
            } else {
                viewfinder
                Txt("扫完即完成，没有限时、没有次数。", style: .footnote, role: .secondary)
                if !done {
                    FidABusyButton(title: scanning ? "扫描中…" : "扫码", busy: scanning && !live, haptic: .rigid) { scan() }
                }
            }
            if done {
                KitVerdict(ok: true, title: "已到达", bodyText: manual ? "现场编号对上了" : "扫到了这一站的二维码", bodyEn: manual ? "The on-site number matches" : nil, points: "+20 解谜分", onContinue: onContinue)
            }
        }
        .cheinHaptic(.success, trigger: done)
        .animation(CheinMotion.glass, value: live)
        .animation(CheinMotion.glass, value: manual)
    }

    private var viewfinder: some View {
        ZStack {
            CheinColor.ground
            #if os(iOS)
            if live {
                KitQRScanner { _ in
                    live = false
                    scanning = false
                    done = true
                }
                .transition(.opacity)
            }
            #endif
            CheinRadius.continuous(CheinRadius.card)
                .stroke(CheinColor.textPrimary.opacity(0.8), lineWidth: CheinRadius.xs * 0.375)
                .frame(width: PlayMeasure.tile - CheinRadius.xs * 2, height: PlayMeasure.tile - CheinRadius.xs * 2)
            GeometryReader { proxy in
                Rectangle()
                    .fill(CheinColor.success)
                    .frame(width: proxy.size.width * 0.6, height: CheinRadius.xs / 4)
                    .position(x: proxy.size.width / 2, y: proxy.size.height * (sweep ? 0.72 : 0.3))
            }
            .allowsHitTesting(false)
            if scanning && !live {
                Txt("扫描中…", weight: .semibold, role: .success)
            }
        }
        .frame(height: PlayMeasure.tile + CheinSpace.rowHeight - CheinSpace.cardGap)
        .clipShape(CheinRadius.continuous(CheinRadius.card))
        .onAppear {
            guard !reduce else { return }
            withAnimation(CheinMotion.sheet.speed(0.25).repeatForever(autoreverses: true)) { sweep = true }
        }
        .accessibilityHidden(true)
    }

    /// `play-scan` `denied`: lock, why, 手动输入 (and 去设置开启 when the camera was refused rather than missing).
    private var blocked: some View {
        VStack(spacing: CheinSpace.cardGap) {
            Image(systemName: "lock.fill")
                .font(.chein(.title3))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                .background(CheinColor.secondaryFill, in: Circle())
                .accessibilityHidden(true)
            Txt(cameraOff ? "需要相机权限" : "这台设备不能扫码", en: cameraOff ? "Camera permission needed" : "This device can't scan codes", style: .title3, weight: .bold, align: .center)
                .accessibilityAddTraits(.isHeader)
            Txt("扫码要用相机。你也可以手动输入码下方的 6 位数字。", en: "Scanning needs the camera. You can also enter the 6 digits below the code.", style: .subhead, role: .secondary, align: .center)
            PButton("手动输入", en: "Enter manually") { manual = true }
            if cameraOff {
                PButton("去设置开启", en: "Turn on in Settings", kind: .secondary) { KitSettings.open() }
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity)
        .background(CheinColor.primaryFill.opacity(0.07), in: CheinRadius.continuous(CheinRadius.card))
    }

    /// `play-scan` `manual`: the same six digits a scan would read, so it is as hard as finding the code.
    private var manualEntry: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap / 2) {
            Txt("码牌下方有 6 位数字，比如 380 512。", en: "There are 6 digits below the code, e.g. 380 512.", style: .subhead, role: .secondary)
            VStack(alignment: .leading, spacing: 0) {
                Txt("现场编号", en: "On-site number", style: .caption, weight: .semibold, role: .secondary)
                    .accessibilityHidden(true)
                TextField(lang == .zh ? "例如：380512" : "e.g. 380512", text: $code)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(minHeight: CheinHit.minimum)
                    .modifier(FidBNumberPad())
                    .onChange(of: code) { _, next in
                        let digits = String(next.filter(\.isNumber).prefix(6))
                        if digits != next { code = digits }
                    }
                    .accessibilityLabel(Text(L20Copy.both("现场编号", "On-site number").text(lang)))
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.xs)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            PButton("确认到达", en: "Confirm arrival", enabled: code.count == 6, reason: code.count == 6 ? nil : "先输入 6 位现场编号") { done = true }
                .padding(.top, CheinSpace.cardGap / 4)
            if !cameraOff && !noScanner {
                PButton("改用扫码", en: "Scan instead", kind: .secondary) { manual = false }
            }
        }
    }

    private func scan() {
        if live {
            live = false
            scanning = false
            return
        }
        if KitSensors.scannerAvailable {
            // Ask for the camera first, so a refusal lands on 手动输入 instead of a black viewfinder.
            Task {
                if await KitSensors.requestCamera() {
                    scanning = true
                    live = true
                } else {
                    refused = true
                }
            }
        } else if KitSensors.scriptedFallback {
            // CheinHost / simulator fixture (and Debug `--fixture-world`): the prototype's 1 s `scan-go`.
            scanning = true
            Task {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                scanning = false
                done = true
            }
        } else {
            manual = true
        }
    }
}

struct ReactionKit: View {
    @Environment(\.cheinLang) private var lang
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
        VStack(alignment: .leading, spacing: CheinSpace.cardGap / 2) {
            KitHead(kicker: "变色就点", title: "屏幕一变色就点", system: "sparkles")
            Button(action: tap) {
                Txt(label, en: labelEn, style: .title1, weight: .heavy, role: phase == "wait" || phase == "go" ? .inverse : .primary, align: .center)
                    .padding(CheinSpace.side)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 7 - CheinSpace.side)
                    .background(pad, in: CheinRadius.continuous(CheinRadius.l))
                    .contentShape(CheinRadius.continuous(CheinRadius.l))
            }
            .buttonStyle(PlayPressStyle())
            .cheinHaptic(phase == "go" ? .rigid : .light, trigger: label)
            .accessibilityLabel(Text(labelEn != nil && lang == .en ? (labelEn ?? label) : L20Copy.s(label).text(lang)))
            Txt("三轮 · \(round) / 3", en: "Three rounds · \(round) / 3", style: .footnote, role: .secondary, align: .center)
                .frame(maxWidth: .infinity)
            if done {
                KitVerdict(ok: true, title: "三轮完成", bodyText: "最好成绩 \(lastMs) 毫秒", bodyEn: "Best time \(lastMs) ms", onContinue: onContinue)
            }
        }
        .onDisappear { wait?.cancel() }
    }

    /// idle / shown = grey, waiting = red, go = green (`.gameplay-react` / `.wait` / `.go`).
    private var pad: Color {
        switch phase {
        case "wait": return CheinColor.textTertiary
        case "go": return CheinColor.success
        default: return CheinColor.secondaryFill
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
                KitSpeak.say(lang == .en ? "Tap!" : "点！")
            }
        } else if phase == "wait" {
            wait?.cancel()
            phase = "idle"
            label = "太早了，再来"
            labelEn = "Too early, try again"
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
        VStack(alignment: .leading, spacing: CheinSpace.cardGap / 2) {
            KitHead(kicker: "精准停表", title: "停在 10.00 秒", system: "timer")
            TimelineView(.periodic(from: .now, by: 0.03)) { context in
                let elapsed = context.date.timeIntervalSince(started)
                FidALCD(text: running ? (elapsed < 3 ? String(format: "%.2f", elapsed) : "?.??") : shown)
            }
            Txt("容差 ±0.20 秒 · 还能停 \(left) 次", en: "Within ±0.20 s · \(left) stops left", style: .footnote, role: .secondary, align: .center)
                .frame(maxWidth: .infinity)
            // One retry control at a time: 开始 / 停 / 再来 while no result shows, then only the result's own action.
            let control = KitRetry.control(result: verdict?.0, triesLeft: left)
            if control == .main {
                PButton(running ? "停" : (tried ? "再来" : "开始"), enabled: running || left > 0, reason: left == 0 && !running ? "次数用完了" : nil, haptic: .rigid) { toggle() }
            }
            if let verdict {
                KitVerdict(
                    ok: verdict.0,
                    title: verdict.1,
                    titleEn: verdict.0 ? nil : "Off by \(verdict.3) s",
                    bodyText: verdict.2,
                    bodyEn: verdict.0 ? "\(verdict.3) s" : nil,
                    retry: control == .verdict ? { self.verdict = nil } : nil,
                    onward: control == .onward,
                    onContinue: onContinue
                )
                .id(left)
            }
        }
    }

    private func toggle() {
        if !running {
            guard left > 0 else { return }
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
            verdict = (ok, ok ? "正中！" : "差了 \(gap) 秒", ok ? "\(shown) 秒" : (left > 0 ? "再试一次" : "次数用完了"), ok ? shown : gap)
        }
    }
}

struct CountdownKit: View {
    var onContinue: () -> Void
    /// Prototype `cd-go`: 60 → 0 in 3-second steps every 0.3 s (a 6 s round).
    private static let step = 0.3
    @State private var startedAt: Date?
    @State private var frozen = 60
    @State private var found = 0
    @State private var verdict: (Bool, String, String)?

    private var running: Bool { startedAt != nil && verdict == nil }

    private func left(at date: Date) -> Int {
        guard let startedAt, verdict == nil else { return frozen }
        return KitCountdown.left(elapsed: date.timeIntervalSince(startedAt), step: Self.step)
    }

    /// 找到一个 counts only while the countdown runs (not before 开始, not after the result).
    private var canFind: Bool { KitCountdown.counts(started: startedAt != nil, finished: verdict != nil) }

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap / 2) {
            KitHead(kicker: "倒计时", title: "60 秒内找到三个红色邮筒", system: "timer")
            TimelineView(.periodic(from: startedAt ?? .now, by: Self.step)) { context in
                let value = left(at: context.date)
                FidALCD(text: "\(value)", role: .inverse)
                    .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.card))
                    .contentTransition(.numericText(countsDown: true))
                    .animation(CheinMotion.glass, value: value)
            }
            let control = KitRetry.control(result: verdict?.0, triesLeft: nil)
            if control == .main {
                VStack(spacing: CheinSpace.cardGap / 2) {
                    PButton("找到一个 (\(found)/3)", en: "Found one (\(found)/3)", kind: .secondary, enabled: canFind, reason: canFind ? nil : "先点开始", haptic: .light) { findOne() }
                    PButton("开始", enabled: !running, reason: running ? "倒计时进行中" : nil) {
                        startedAt = Date()
                    }
                }
                .padding(.top, CheinSpace.cardGap / 4)
            }
            if let verdict {
                KitVerdict(
                    ok: verdict.0,
                    title: verdict.1,
                    bodyText: verdict.2,
                    bodyEn: verdict.0 ? "\(frozen) s left" : "Found \(found) / 3",
                    retry: control == .verdict ? { startedAt = nil; frozen = KitCountdown.start; found = 0; self.verdict = nil } : nil,
                    onContinue: onContinue
                )
            }
        }
        // Time-up lands once, when the timeline reaches zero.
        .task(id: startedAt) {
            guard let startedAt else { return }
            let end = startedAt.addingTimeInterval(Self.step * 20)
            let wait = end.timeIntervalSinceNow
            if wait > 0 { try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000)) }
            guard !Task.isCancelled, self.startedAt == startedAt, verdict == nil else { return }
            finish(ok: false)
        }
    }

    private func findOne() {
        guard canFind else { return }
        found += 1
        if found >= 3 { finish(ok: true) }
    }

    private func finish(ok: Bool) {
        frozen = left(at: Date())
        verdict = ok ? (true, "三个都找到了", "剩余 \(frozen) 秒") : (false, "时间到", "找到 \(found) / 3 个")
    }
}

struct WalkKit: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.kitForcedDenied) private var forcedDenied
    @EnvironmentObject private var session: L20Session
    var onContinue: () -> Void
    private static let goal = 1200
    /// One step ≈ 0.75 m: the distance path asks for the same walk, 900 m.
    private static let stride = 0.75
    @StateObject private var pedometer = KitPedometer()
    @StateObject private var distance = KitDistance()
    /// Fixture steps (prototype `walk-go`: −400 per sync) in CheinHost / previews only.
    @State private var fixtureSteps = 0
    @State private var done = false

    /// Motion & Fitness refused or no pedometer: the walk is measured by location instead (equal distance).
    private var motionOff: Bool {
        forcedDenied || pedometer.denied || (!KitSensors.fixture && (KitSensors.motionDenied || !KitSensors.stepsAvailable))
    }
    private var live: Bool { pedometer.running || distance.running }
    private var walked: Int {
        if distance.running || distance.meters > 0 { return Int(distance.meters / Self.stride) }
        return pedometer.running ? pedometer.steps : fixtureSteps
    }
    private var left: Int { max(0, Self.goal - walked) }

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap / 2) {
            KitHead(kicker: "计步挑战", title: "还差多少步")
            FidALCD(text: "\(left)", role: .warning)
                .contentTransition(.numericText(countsDown: true))
                .animation(CheinMotion.push, value: left)
                .shadow(color: CheinColor.warning.opacity(0.8), radius: CheinSpace.cardGap * 0.75)
                .background(KitPaint.stepsGround, in: CheinRadius.continuous(CheinRadius.m))
                .accessibilityLabel(Text(lang == .en ? "\(left) \(left == 1 ? "step" : "steps") to go" : "还差 \(left) 步"))
            Txt("目标是商家配的，玩家改不得 · 低碳 +12 g", style: .footnote, role: .secondary, align: .center)
                .frame(maxWidth: .infinity)
            if done {
                KitVerdict(ok: true, title: "走够了", bodyText: "一共走了 1200 步", onContinue: onContinue)
            } else if motionOff && distance.denied {
                // Both refused: nothing can measure the walk, so the only way on is to turn one of them on.
                Txt("计步要用运动与健身权限，或用定位按距离算（900 米）。在设置里开启任一项即可。", en: "Counting needs Motion & Fitness, or Location to measure the distance (900 m). Turn on either in Settings.", style: .footnote, role: .warning)
                PButton("去设置开启", en: "Turn on in Settings") { KitSettings.open() }
            } else {
                if motionOff {
                    Txt("运动与健身未开启 · 改用定位按距离算，走 900 米同样完成", en: "Motion & Fitness is off · Location measures the distance instead; walking 900 m counts the same", style: .footnote, role: .secondary)
                }
                PButton(live ? "计步中 · 走起来" : (motionOff ? "开始按距离计步" : "同步 iPhone 步数"), en: live ? "Counting steps · keep walking" : (motionOff ? "Start counting by distance" : "Sync iPhone steps"), enabled: left > 0 && !live) { sync() }
            }
        }
        .onChange(of: left) { _, next in
            guard next == 0, !done else { return }
            pedometer.stop()
            distance.stop()
            Task {
                try? await Task.sleep(nanoseconds: 650_000_000)
                done = true
            }
        }
        // Motion refused at the prompt: carry on by distance without a second tap.
        .onChange(of: pedometer.denied) { _, denied in
            if denied, !KitSensors.fixture { distance.start() }
        }
        .onDisappear {
            pedometer.stop()
            distance.stop()
        }
    }

    private func sync() {
        if KitSensors.fixture {
            // CheinHost / previews: the prototype's scripted sync. `walk-denied` shows the distance path only.
            guard !forcedDenied else { return }
            let next = min(Self.goal, fixtureSteps + 400)
            withAnimation(CheinMotion.push) { fixtureSteps = next }
            if next < Self.goal { session.report("又走了 400 步") }
        } else if !motionOff {
            // CoreMotion: count real steps from now until the merchant's goal is reached.
            pedometer.start()
        } else {
            // No pedometer or Motion & Fitness refused: the same walk, measured by location.
            distance.start()
        }
    }
}

struct CompassKit: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.kitForcedDenied) private var forcedDenied
    @Environment(\.dynamicTypeSize) private var typeSize
    var onContinue: () -> Void
    @StateObject private var heading = KitHeading()
    /// Fixture needle (prototype `compass-go`: +40° per tap, aligned at 120°).
    @State private var fixtureAngle = 0.0
    @State private var started = false
    @State private var done = false
    @State private var heldSince: Date?
    /// The compass gave no reading within 3 s of 开始 (no magnetometer, interference, refused).
    @State private var silent = false
    /// Manual dial (`play-sensor` compass: 向左转 / 向右转): the way the player says they face, starting at 130°.
    @State private var manualHeading = 130.0

    /// 永嘉路 (the kit's station) → 外滩.
    private static let target = KitBearing.bearing(fromLat: 31.2079, lon: 121.4537, toLat: KitBearing.bund.lat, lon: KitBearing.bund.lon)
    private static let window = 15.0
    private var live: Bool { heading.degrees != nil }
    /// No usable compass: the dial is turned by hand to the same ±15° window (CheinHost `compass-denied`).
    private var manual: Bool { forcedDenied || silent || (!KitSensors.fixture && !KitSensors.headingAvailable) }
    private var facing: Double? { manual ? manualHeading : heading.degrees }
    /// Needle angle on screen: where 外滩 is relative to the way the phone points.
    private var needle: Double {
        if let facing { return KitBearing.delta(Self.target, facing) }
        return fixtureAngle
    }
    private var aligned: Bool { (live || manual) && abs(needle) <= Self.window }

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap / 2) {
            KitHead(kicker: "罗盘指向", title: "朝外滩的方向转身", system: "location.north.line")
            ZStack(alignment: .top) {
                // The dial turns against the heading so N keeps pointing north.
                ZStack(alignment: .top) {
                    Circle().stroke(CheinColor.textTertiary, lineWidth: CheinRadius.xs / 4)
                    Txt("N", en: "N", weight: .bold)
                        .padding(.top, CheinRadius.xs)
                }
                .rotationEffect(.degrees(-(facing ?? 0)))
                .animation(reduce || !manual ? nil : CheinMotion.pop, value: manualHeading)
                VStack(spacing: 0) {
                    Rectangle().fill(CheinColor.textPrimary)
                    Rectangle().fill(CheinColor.textTertiary)
                }
                .frame(width: CheinRadius.xs / 2, height: PlayMeasure.tile / 2 - CheinSpace.side + CheinRadius.xs)
                .clipShape(Capsule())
                .rotationEffect(.degrees(needle))
                .animation(reduce ? nil : CheinMotion.pop, value: needle)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .frame(width: PlayMeasure.tile + CheinSpace.side, height: PlayMeasure.tile + CheinSpace.side)
            .frame(maxWidth: .infinity)
            .padding(.vertical, CheinSpace.cardGap / 2)
            .accessibilityElement()
            .accessibilityLabel(Text(L20Copy.both("罗盘", "Compass").text(lang)))
            .accessibilityValue(Text(reading))
            // VoiceOver: swipe up / down turns the manual dial 15°, like 向右转 / 向左转.
            .accessibilityAdjustableAction { direction in
                guard manual, !done else { return }
                switch direction {
                case .increment: turn(Self.window)
                case .decrement: turn(-Self.window)
                @unknown default: break
                }
            }
            .cheinHaptic(.selection, trigger: aligned)
            if manual {
                Txt(reading, style: .subhead, weight: .semibold, align: .center)
                    .frame(maxWidth: .infinity)
                    .accessibilityHidden(true)
                Txt("指南针用不了 · 按左右转动表盘，对准外滩的方向", en: "Compass unavailable · Turn the dial left or right until it points to the Bund", style: .footnote, role: .secondary, align: .center)
                    .frame(maxWidth: .infinity)
                if !done {
                    let turns = typeSize.isAccessibilitySize
                        ? AnyLayout(VStackLayout(spacing: CheinRadius.s))
                        : AnyLayout(HStackLayout(spacing: CheinRadius.s))
                    turns {
                        PButton("向左转", en: "Turn left", kind: .secondary, haptic: .selection) { turn(-Self.window) }
                        PButton("向右转", en: "Turn right", kind: .secondary, haptic: .selection) { turn(Self.window) }
                    }
                }
            } else {
                Txt("转动手机 · 注意脚下和车辆", style: .footnote, role: .secondary, align: .center).frame(maxWidth: .infinity)
                if !done {
                    PButton(started ? (live ? "转向红色指针" : "再转一点") : "开始", en: started ? (live ? "Turn toward the red needle" : nil) : nil, enabled: !(started && live), haptic: .rigid) { tap() }
                }
            }
            if done {
                KitVerdict(ok: true, title: "已对准", bodyText: "你已经对准过这个方向了", onContinue: onContinue)
            }
        }
        // CoreLocation heading: aligned once the needle stays within ±15° for a second.
        .onChange(of: heading.degrees) { _, _ in
            guard live, !manual, !done else { return }
            if abs(needle) <= Self.window {
                if let since = heldSince {
                    if Date().timeIntervalSince(since) >= 1 { align() }
                } else {
                    heldSince = Date()
                }
            } else {
                heldSince = nil
            }
        }
        .onDisappear { heading.stop() }
    }

    /// `朝向 230° · 离目标还差 130°` (play-sensor), with 外滩 as the target.
    private var reading: String {
        guard let facing else { return L20Copy.both("罗盘", "Compass").text(lang) }
        let face = Int((facing.truncatingRemainder(dividingBy: 360) + 360).truncatingRemainder(dividingBy: 360).rounded())
        let off = Int(abs(needle).rounded())
        if aligned { return lang == .en ? "Facing \(face)° · aimed at the Bund" : "朝向 \(face)° · 对准外滩了" }
        return lang == .en ? "Facing \(face)° · \(off)° from the Bund" : "朝向 \(face)° · 离外滩还差 \(off)°"
    }

    private func turn(_ delta: Double) {
        guard !done else { return }
        manualHeading = (manualHeading + delta + 360).truncatingRemainder(dividingBy: 360)
        KitSpeak.say(reading)
        if aligned {
            Task {
                try? await Task.sleep(nanoseconds: 500_000_000)
                if aligned { align() }
            }
        }
    }

    private func tap() {
        if !started {
            started = true
            if KitSensors.headingAvailable && !KitSensors.fixture {
                heading.start()
                // No reading in 3 s: fall back to the manual dial instead of a dead needle.
                Task {
                    try? await Task.sleep(nanoseconds: 3_000_000_000)
                    if heading.degrees == nil {
                        heading.stop()
                        silent = true
                    }
                }
                return
            }
        }
        withAnimation(CheinMotion.pop) { fixtureAngle += 40 }
        if fixtureAngle >= 120 { align() }
    }

    private func align() {
        guard !done else { return }
        heading.stop()
        done = true
    }
}

/// A thrown die (`.gameplay-rolling`, 1.2 s / 0.9 s in the prototype), done with springs instead of a looped
/// keyframe: it lifts, tumbles on two axes, drops back with a bounce and squashes on landing. `throwID` starts a
/// throw, `landed` settles it. Reduce Motion: no lift or spin, only the landing.
struct KitToss: ViewModifier {
    let throwID: Int
    let landed: Int
    var direction: Double = 1
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var spin = 0.0
    @State private var tilt = 0.0
    @State private var lift: CGFloat = 0
    @State private var squash: CGFloat = 1

    func body(content: Content) -> some View {
        content
            .rotation3DEffect(.degrees(tilt), axis: (x: 1, y: 0.35, z: 0), perspective: 0.6)
            .rotationEffect(.degrees(spin))
            .scaleEffect(x: 2 - squash, y: squash, anchor: .bottom)
            .offset(y: lift)
            .onChange(of: throwID) { _, _ in
                guard !reduce else { return }
                withAnimation(.easeOut(duration: 0.32)) { lift = -CheinSpace.rowHeight }
                withAnimation(.interpolatingSpring(stiffness: 22, damping: 5.5)) {
                    spin += 720 * direction
                    tilt += 720
                }
                Task {
                    try? await Task.sleep(nanoseconds: 320_000_000)
                    withAnimation(.interpolatingSpring(stiffness: 260, damping: 11)) { lift = 0 }
                }
            }
            .onChange(of: landed) { _, _ in
                guard !reduce else { return }
                squash = 0.86
                withAnimation(.interpolatingSpring(stiffness: 420, damping: 14)) { squash = 1 }
            }
    }
}

struct D20Kit: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    var onContinue: () -> Void
    private let levels = [("简单 DC 8", 8), ("普通 DC 12", 12), ("困难 DC 16", 16)]
    @State private var picked = 1
    @State private var roll: Int?
    @State private var rolling = false
    @State private var verdict: (Bool, String, String, Int)?
    @State private var detailEn: String?
    @State private var throwID = 0
    @State private var landed = 0

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap / 2) {
            // The difficulty is the chip below, so the title carries no number of its own.
            KitHead(kicker: "D20 检定", title: "翻过院墙看一眼", system: "dice")
            Flow(spacing: CheinRadius.xs) {
                ForEach(Array(levels.enumerated()), id: \.offset) { index, level in
                    CheinChip(L20Copy.s(level.0).text(lang), isOn: picked == index) {
                        guard verdict?.0 != true, !rolling else { return }
                        picked = index
                        verdict = nil
                    }
                    .accessibilityAddTraits(picked == index ? .isSelected : [])
                }
            }
            .disabled(verdict?.0 == true)
            let lost = verdict?.0 == false
            ZStack {
                if lost {
                    face.saturation(0).colorMultiply(CheinColor.d20Lost)
                } else {
                    face.shadow(color: CheinColor.d20Shadow, radius: CheinSpace.titleToContent, y: CheinRadius.s)
                }
                Text(roll.map(String.init) ?? "20")
                    .font(.chein(.largeTitle, weight: .heavy).width(.condensed).monospacedDigit())
                    .foregroundStyle(CheinColor.d20Ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .frame(maxWidth: CheinHit.minimum)
                    .opacity(rolling ? 0 : 1)
            }
            .frame(width: CheinSpace.rowHeight * 2 - CheinRadius.xs / 2, height: CheinSpace.rowHeight * 2 - CheinRadius.xs / 2)
            .modifier(KitToss(throwID: throwID, landed: landed))
            .frame(maxWidth: .infinity)
            .padding(.vertical, CheinSpace.cardGap)
            .accessibilityLabel(Text(roll.map(String.init) ?? "20"))
            .cheinHaptic(verdict?.0 == false ? .warning : .heavy, trigger: landed)
            let control = KitRetry.control(result: verdict?.0, triesLeft: nil)
            if control == .main {
                PButton("掷骰", enabled: !rolling, haptic: .rigid) { throwDie() }
            }
            if let verdict {
                KitVerdict(ok: verdict.0, title: verdict.1, bodyText: verdict.2, bodyEn: detailEn, retry: control == .verdict ? { self.verdict = nil } : nil, onContinue: onContinue)
                    .id(roll ?? 0)
            }
        }
    }

    private var face: some View {
        // Preserve the 100 × 100 SVG viewBox and object-bounding-box gradient from GP.d20.
        Canvas { context, size in
            context.scaleBy(x: size.width / 100, y: size.height / 100)
            func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
            var outline = Path()
            outline.addLines([p(50, 3), p(93, 27), p(93, 73), p(50, 97), p(7, 73), p(7, 27)])
            outline.closeSubpath()
            context.fill(outline, with: .linearGradient(
                Gradient(colors: [CheinColor.d20Light, CheinColor.d20Gold]),
                startPoint: p(7, 3), endPoint: p(93, 97)
            ))
            context.stroke(outline, with: .color(CheinColor.d20Rim), lineWidth: 1.5)

            let seam = CheinColor.d20Seam
            var center = Path()
            center.addLines([p(50, 22), p(76, 66), p(24, 66)])
            center.closeSubpath()
            context.fill(center, with: .color(CheinColor.d20Facet))
            context.stroke(center, with: .color(seam), lineWidth: 1)

            var edges = Path()
            for (from, to) in [
                (p(50, 3), p(50, 22)), (p(93, 27), p(76, 66)), (p(7, 27), p(24, 66)),
                (p(50, 97), p(76, 66)), (p(50, 97), p(24, 66)),
                (p(93, 73), p(76, 66)), (p(7, 73), p(24, 66))
            ] {
                edges.move(to: from)
                edges.addLine(to: to)
            }
            edges.move(to: p(7, 27))
            edges.addLine(to: p(50, 22))
            edges.addLine(to: p(93, 27))
            context.stroke(edges, with: .color(seam), lineWidth: 1)
        }
        .accessibilityHidden(true)
    }

    private func throwDie() {
        guard !rolling else { return }
        verdict = nil
        rolling = true
        throwID += 1
        let dc = levels[picked].1
        // The story rule (L19StoryRules): seeded, reproducible, with the backpack's and role's bonuses; owner decision
        // 19: a natural 20 always succeeds and a natural 1 always fails.
        let result = L19KitDice.roll(checkID: "kit.d20.\(dc)", target: dc)
        let bonus = L19KitDice.bonusLine(result, lang: .zh)
        let bonusEn = L19KitDice.bonusLine(result, lang: .en)
        Task {
            try? await Task.sleep(nanoseconds: reduce ? 150_000_000 : 1_200_000_000)
            rolling = false
            let value = result.natural
            roll = value
            let ok = result.outcome.passed
            let signed = result.bonus < 0 ? "− \(-result.bonus)" : "+ \(result.bonus)"
            let rolled = result.bonus == 0 ? "掷出 \(value)" : "掷出 \(value) \(signed)\(bonus.map { "（\($0)）" } ?? "")"
            let rolledEn = result.bonus == 0 ? "Rolled \(value)" : "Rolled \(value) \(signed)\(bonusEn.map { " (\($0))" } ?? "")"
            let detail = value == 20 ? "天然 20，自动成功" : value == 1 ? "天然 1，自动失败" : "\(rolled)，需要 ≥ \(dc)"
            detailEn = value == 20 ? "Natural 20, automatic success" : value == 1 ? "Natural 1, automatic failure" : "\(rolledEn), needs at least \(dc)"
            verdict = (ok, ok ? "成了" : "没过", detail, dc)
            landed += 1
        }
    }
}

/// White die with pips (`GP.d6`).
private struct FidADie: View {
    let value: Int

    @ViewBuilder var body: some View {
        let pips: [Int: Set<Int>] = [1: [4], 2: [0, 8], 3: [0, 4, 8], 4: [0, 2, 6, 8], 5: [0, 2, 4, 6, 8], 6: [0, 2, 3, 5, 6, 8]]
        let on = pips[value] ?? []
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CheinRadius.xs / 2), count: 3), spacing: CheinRadius.xs / 2) {
            ForEach(0..<9, id: \.self) { index in
                Circle()
                    .fill(on.contains(index) ? CheinColor.primaryText : Color.clear)
                    .aspectRatio(1, contentMode: .fit)
            }
        }
        .padding(CheinSpace.cardGap * 0.75)
        .frame(width: CheinSpace.rowHeight + CheinSpace.titleToContent - CheinRadius.xs / 4, height: CheinSpace.rowHeight + CheinSpace.titleToContent - CheinRadius.xs / 4)
        .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.m))
        .shadow(color: CheinColor.ground.opacity(0.45), radius: CheinSpace.cardGap, y: CheinSpace.cardGap * 0.9)
        // QA-339: the dice button reads the two faces in one label; a lone face would only say "4".
        .accessibilityHidden(true)
    }
}

struct DiceKit: View {
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.cheinLang) private var lang
    var onContinue: () -> Void
    @State private var faces = (3, 4)
    @State private var rolled = false
    @State private var rolling = false
    @State private var throwID = 0
    @State private var landed = 0
    /// Same order as `KitDice.rows`.
    private let table = ["2–3 买一杯咖啡", "4–5 拍一扇窗", "6–7 问路一次", "8–9 找一只猫", "10–11 唱一句", "12 请同行吃糖"]

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap / 2) {
            KitHead(kicker: "掷骰子", title: "掷到几，就做第几件事", system: "dice")
            Button(action: throwDice) {
                HStack(spacing: 18) {
                    FidADie(value: faces.0).modifier(KitToss(throwID: throwID, landed: landed))
                        .frame(maxWidth: .infinity)
                    FidADie(value: faces.1).modifier(KitToss(throwID: throwID, landed: landed, direction: -1))
                        .frame(maxWidth: .infinity)
                }
                .padding(.vertical, 10)
            }
            .buttonStyle(PlayPressStyle())
            .cheinHaptic(.rigid, trigger: throwID)
            .cheinHaptic(.heavy, trigger: landed)
            .accessibilityLabel(Text(diceLabel.text(lang)))
            .accessibilityHint(Text(L20Copy.both("轻点两下掷骰子", "Double-tap to roll the dice").text(lang)))
            // AX sizes: the table reads as one column instead of three cramped ones.
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CheinSpace.cardGap / 2), count: typeSize.isAccessibilitySize ? 1 : 3), spacing: CheinSpace.cardGap / 2) {
                ForEach(Array(table.enumerated()), id: \.offset) { index, item in
                    // QA-339: the row the sum lands on gets the selected look of FidAOption (primary-ink border) and .isSelected.
                    let on = hit == index
                    Txt(item, style: .caption, weight: on ? .bold : nil)
                        .padding(CheinSpace.cardGap / 2)
                        .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
                        .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.card))
                        .overlay {
                            CheinRadius.continuous(CheinRadius.card)
                                .stroke(on ? CheinColor.textPrimary : Color.clear, lineWidth: CheinRadius.xs * 0.1875)
                        }
                        .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            .animation(CheinMotion.glass, value: hit)
            PButton("掷骰子", enabled: !rolling, haptic: .rigid) { throwDice() }
                .padding(.top, CheinSpace.cardGap / 4)
            if rolled {
                let task = hit.map { table[$0] } ?? ""
                KitVerdict(ok: true, title: "点数和 \(faces.0 + faces.1)", titleEn: "Total \(faces.0 + faces.1)", bodyText: "这一格：\(task)", bodyEn: "Your square: \(L20Copy.s(task).en)", reward: false, onContinue: onContinue)
                    .id(throwID)
            }
        }
    }

    /// The table row of the shown sum, nil before the first throw and while the dice are in the air.
    private var hit: Int? {
        rolled ? KitDice.row(sum: faces.0 + faces.1) : nil
    }

    private var diceLabel: CheinCopy {
        if rolling { return L20Copy.both("骰子，正在掷", "Dice, rolling") }
        guard rolled else { return L20Copy.both("骰子，还没掷", "Dice, not rolled yet") }
        return L20Copy.both("骰子，\(faces.0) 和 \(faces.1)", "Dice, \(faces.0) and \(faces.1)")
    }

    private func throwDice() {
        guard !rolling else { return }
        throwID += 1
        rolled = false
        rolling = true
        let next = (Int.random(in: 1...6), Int.random(in: 1...6))
        Task {
            try? await Task.sleep(nanoseconds: reduce ? 100_000_000 : 900_000_000)
            rolling = false
            faces = next
            rolled = true
            landed += 1
        }
    }
}

struct CoinKit: View {
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.cheinLang) private var lang
    var onContinue: () -> Void
    @State private var face: String?
    @State private var spin = 0.0
    @State private var flipping = false
    @State private var tosses = 0
    @State private var landed = 0
    @State private var lift: CGFloat = 0

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap / 2) {
            KitHead(kicker: "抛硬币", title: "正面左转，反面右转", system: "sparkles")
            Button(action: toss) {
                Txt(face ?? "?", en: face == nil ? "?" : (face == "正" ? "H" : "T"), style: .title2, weight: .heavy, role: .inverse, align: .center)
                    // QA-339: the button reads 硬币，… instead of a lone "?".
                    .accessibilityHidden(true)
                    .frame(width: CheinSpace.rowHeight * 2 - CheinRadius.xs / 2, height: CheinSpace.rowHeight * 2 - CheinRadius.xs / 2)
                    .background(
                        RadialGradient(colors: [CheinColor.primaryFill.opacity(0.6), CheinColor.warning], center: UnitPoint(x: 0.35, y: 0.3), startRadius: 0, endRadius: CheinSpace.rowHeight * 2),
                        in: Circle()
                    )
                    .background(CheinColor.warning, in: Circle())
                    .shadow(color: CheinColor.warning.opacity(0.35), radius: CheinSpace.side, y: CheinSpace.cardGap * 0.6)
                    .rotation3DEffect(.degrees(spin), axis: (x: 0, y: 1, z: 0))
                    .scaleEffect(1 + lift / (CheinSpace.rowHeight * 4))
                    .offset(y: -lift)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(PlayPressStyle())
            .cheinHaptic(.rigid, trigger: tosses)
            .cheinHaptic(.medium, trigger: landed)
            .accessibilityLabel(Text(coinLabel.text(lang)))
            .accessibilityHint(Text(L20Copy.both("轻点两下抛硬币", "Double-tap to toss the coin").text(lang)))
            let sides = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(spacing: CheinSpace.cardGap / 2))
                : AnyLayout(HStackLayout(spacing: CheinSpace.cardGap / 2))
            sides {
                side("正面 · 左转去慎成里", on: hit == 0)
                side("反面 · 右转去嘉澜庭", on: hit == 1)
            }
            .padding(.top, CheinSpace.cardGap / 2)
            .animation(CheinMotion.glass, value: hit)
            PButton("抛", enabled: !flipping, haptic: .rigid) { toss() }
                .padding(.top, CheinSpace.cardGap / 4)
            if let face, !flipping {
                KitVerdict(ok: true, title: face == "正" ? "正面" : "反面", bodyText: face == "正" ? "左转去慎成里" : "右转去嘉澜庭", reward: false, onContinue: onContinue)
                    .id(tosses)
            }
        }
    }

    /// The card of the landed face, nil before the first toss and while the coin is in the air.
    private var hit: Int? {
        guard let face, !flipping else { return nil }
        return KitCoin.card(face: face)
    }

    private var coinLabel: CheinCopy {
        if flipping { return L20Copy.both("硬币，正在抛", "Coin, in the air") }
        switch face {
        case "正": return L20Copy.both("硬币，正面", "Coin, heads")
        case "反": return L20Copy.both("硬币，反面", "Coin, tails")
        default: return L20Copy.both("硬币，还没抛", "Coin, not tossed yet")
        }
    }

    /// QA-339: the card of the landed face gets the selected look of FidAOption (primary-ink border) and .isSelected.
    private func side(_ text: String, on: Bool) -> some View {
        Txt(text, style: .subhead, weight: on ? .bold : nil, align: .center)
            .padding(CheinSpace.cardGap)
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.m))
            .overlay {
                CheinRadius.continuous(CheinRadius.m)
                    .stroke(on ? CheinColor.textPrimary : Color.clear, lineWidth: CheinRadius.xs * 0.1875)
            }
            .accessibilityAddTraits(on ? .isSelected : [])
    }

    /// `coin-go`: four full turns in 0.9 s, then the face lands.
    private func toss() {
        guard !flipping else { return }
        tosses += 1
        flipping = true
        let heads = Bool.random()
        if !reduce {
            // Four full turns (`rotateY(1440deg)` over 0.9 s) on a spring, thrown up and caught.
            withAnimation(.interpolatingSpring(stiffness: 30, damping: 8)) { spin += 1440 }
            withAnimation(.easeOut(duration: 0.4)) { lift = CheinSpace.rowHeight }
            Task {
                try? await Task.sleep(nanoseconds: 400_000_000)
                withAnimation(.interpolatingSpring(stiffness: 240, damping: 12)) { lift = 0 }
            }
        }
        Task {
            try? await Task.sleep(nanoseconds: reduce ? 50_000_000 : 900_000_000)
            face = heads ? "正" : "反"
            flipping = false
            landed += 1
        }
    }
}

// MARK: - Kit rules (pure, tested in L20PlayTests/KitRulesTests)

/// Which retry control a kit shows: the kit's own start / roll button, 重新作答 on a missed result, 继续 on a miss
/// with no tries left, or nothing but 继续 after a win. Only one of them is on screen at a time.
enum KitRetry: Equatable {
    case main
    case verdict
    case onward
    case finished

    /// `result`: nil while no result is shown, true for a win. `triesLeft`: nil when the kit has no limit.
    static func control(result: Bool?, triesLeft: Int?) -> KitRetry {
        guard let result else { return .main }
        if result { return .finished }
        if let triesLeft, triesLeft <= 0 { return .onward }
        return .verdict
    }
}

/// 倒计时: 60 → 0 in 3-second steps every `step` seconds; 找到一个 only counts while the countdown runs.
enum KitCountdown {
    static let start = 60

    static func left(elapsed: TimeInterval, step: TimeInterval) -> Int {
        guard elapsed > 0, step > 0 else { return start }
        return max(0, start - Int(elapsed / step) * 3)
    }

    static func counts(started: Bool, finished: Bool) -> Bool {
        started && !finished
    }
}

/// 分类: the rows whose pick is not the answer, and a result that names only those rows (never the right person).
enum KitClassify {
    static func wrongRows(_ picks: [Int], answers: [Int]) -> [Int] {
        zip(picks, answers).enumerated().filter { $0.element.0 != $0.element.1 }.map(\.offset)
    }

    static func verdict(wrong: [Int], clues: [CheinCopy]) -> (title: CheinCopy, body: CheinCopy) {
        guard !wrong.isEmpty else {
            return (L20Copy.s("分对了"), L20Copy.s("折扇和毛笔字都是周伯的笔路。"))
        }
        let rows = wrong.filter { clues.indices.contains($0) }.map { clues[$0] }
        if rows.count == clues.count {
            return (L20Copy.both("\(rows.count) 条都分错了", "All \(rows.count) are in the wrong group"),
                    L20Copy.both("每一条都再看看该归谁。", "Look again at who each one belongs to."))
        }
        let title = rows.count == 1
            ? L20Copy.s("有一条分错了")
            : L20Copy.both("有 \(rows.count) 条分错了", "\(rows.count) \(rows.count == 1 ? "is" : "are") in the wrong group")
        let zh = rows.map { "「\($0.zh)」" }.joined(separator: "和")
        let en = rows.map { "“\($0.en)”" }.joined(separator: " and ")
        return (title, L20Copy.both("再看看\(zh)该归谁。", "Look again at who \(en) \(rows.count == 1 ? "belongs" : "belong") to."))
    }
}

/// 排序 (QA-325): pairs of rows in the wrong order. Four rows give 0 to 6; a one-step move in the right
/// direction lowers it by exactly one, and 0 means solved.
enum KitSort {
    static func outOfOrder(_ years: [Int]) -> Int {
        var count = 0
        for first in years.indices {
            for second in years.indices where second > first && years[first] > years[second] {
                count += 1
            }
        }
        return count
    }

    /// 还有 n 处颠倒, with the English singular for one.
    static func left(_ count: Int) -> CheinCopy {
        L20Copy.both("还有 \(count) 处颠倒", count == 1 ? "1 pair is out of order" : "\(count) pairs are out of order")
    }
}

/// 掷骰子 (QA-339): the table row for a sum of two dice. Every sum from 2 to 12 is in exactly one row.
enum KitDice {
    static let rows: [ClosedRange<Int>] = [2...3, 4...5, 6...7, 8...9, 10...11, 12...12]

    static func row(sum: Int) -> Int? {
        rows.firstIndex { $0.contains(sum) }
    }
}

/// 抛硬币 (QA-339): 正 is the left card (左转去慎成里), 反 the right one (右转去嘉澜庭).
enum KitCoin {
    static func card(face: String) -> Int? {
        switch face {
        case "正": return 0
        case "反": return 1
        default: return nil
        }
    }
}

/// A square cell below the accessibility text sizes; at AX sizes the cell grows with its text instead of clipping.
struct KitSquare: ViewModifier {
    let on: Bool

    @ViewBuilder func body(content: Content) -> some View {
        if on {
            content.aspectRatio(1, contentMode: .fit)
        } else {
            content.frame(minHeight: CheinSpace.rowHeight * 2)
        }
    }
}

/// `.gameplay-kv`: bold name (with ` · role` in ink2), the value small in ink2 on the right, a hairline under each row.
struct KitKV: View {
    @Environment(\.cheinLang) private var lang
    let name: String
    var role: String?
    let value: String
    var valueEn: String?
    var last = false

    @ViewBuilder var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: CheinSpace.cardGap) {
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Txt(name, style: .footnote, weight: .bold)
                if let role {
                    Txt(" · \(role)", en: " · \(L20Copy.s(role).en)", style: .footnote, role: .secondary)
                }
            }
            Spacer(minLength: CheinSpace.side)
            Txt(value, en: valueEn, style: .footnote, role: .secondary, align: .trailing)
        }
        .frame(minHeight: CheinHit.minimum)
        .overlay(alignment: .bottom) {
            if !last { Rectangle().fill(CheinColor.separator).frame(height: 0.5) }
        }
        // VoiceOver: 我，侦察员 · 已完成本轮, without the visual ` · ` separator read as a pause and a dot.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(spokenName))
        .accessibilityValue(Text(valueEn.map { lang == .en ? $0 : value } ?? L20Copy.s(value).text(lang)))
    }

    private var spokenName: String {
        let who = L20Copy.s(name).text(lang)
        guard let role else { return who }
        return who + (lang == .en ? ", " : "，") + L20Copy.s(role).text(lang)
    }
}

/// The photo slot's diagonal hatching (proto `.gameplay-photo-slot`: 45° stripes at low contrast).
struct PoiStripes: View {
    var body: some View {
        Canvas { context, size in
            let step: CGFloat = 22
            var x: CGFloat = -size.height
            while x < size.width {
                var path = Path()
                path.move(to: CGPoint(x: x, y: size.height))
                path.addLine(to: CGPoint(x: x + size.height, y: 0))
                context.stroke(path, with: .color(CheinColor.textPrimary.opacity(0.04)), lineWidth: step / 2)
                x += step
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// 拍照上传 + 提交 under the photo kit: stacked in the kit gallery (prototype `play-kit` photo), side by side on the
/// place challenge (`poi-challenge` photo, `photoKitInlineActions`); stacked again at accessibility text sizes.
struct PhotoKitActions<Content: View>: View {
    @Environment(\.photoKitInlineActions) private var inline
    @Environment(\.dynamicTypeSize) private var typeSize
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        if inline && !typeSize.isAccessibilitySize {
            HStack(spacing: CheinSpace.cardGap / 2) { content }
        } else {
            VStack(spacing: CheinSpace.cardGap / 2) { content }
        }
    }
}

private struct PhotoKitInlineActionsKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// The photo kit's two actions sit side by side (poi-challenge) instead of stacked (play-kit).
    var photoKitInlineActions: Bool {
        get { self[PhotoKitInlineActionsKey.self] }
        set { self[PhotoKitInlineActionsKey.self] = newValue }
    }
}
