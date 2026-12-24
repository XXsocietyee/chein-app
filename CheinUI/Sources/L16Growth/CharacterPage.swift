import SwiftUI
import CheinDesign
import CheinRoute

/// proto/pages/member/growth.js · `character` (/subpackageMember/character/index).
/// Large title 我的角色卡, nav ⓘ → 角色卡是什么 sheet, a summary card per state, three attribute cards
/// (bar / stars / number, each opens its own sheet), the momentum + traits card, and a busy 刷新角色卡 button.

private struct L16CharAttr: Identifiable {
    let key: String
    let label: CheinCopy
    let symbol: String
    let tone: Color
    let value: Int
    let min: Int
    let max: Int
    let kind: String
    let scope: CheinCopy
    let about: CheinCopy
    let level: CheinCopy?
    var id: String { key }

    /// Template cards show the template's starting value (stars 1, bar full, number 0).
    func shown(template: Bool) -> Int {
        guard template else { return value }
        if kind == "stars" { return 1 }
        if kind == "bar" { return max }
        return 0
    }
}

private let l16CharAttrs: [L16CharAttr] = [
    L16CharAttr(key: "stamina", label: CheinCopy(zh: "体力", en: "Stamina"), symbol: "bolt.fill", tone: CheinColor.success, value: 72, min: 0, max: 100, kind: "bar", scope: CheinCopy(zh: "每局重置", en: "Resets each round"), about: CheinCopy(zh: "走路、爬楼和夜间任务会消耗体力，补给点可以恢复。", en: "Walking, climbing stairs, and night tasks use stamina. Supply points restore it."), level: nil),
    L16CharAttr(key: "courage", label: CheinCopy(zh: "勇气", en: "Courage"), symbol: "star.fill", tone: CheinColor.warning, value: 3, min: 0, max: 5, kind: "stars", scope: CheinCopy(zh: "同主题跨局保留", en: "Kept across rounds of the same theme"), about: CheinCopy(zh: "决定你能否进入「夜行」支线。", en: "Decides whether you can enter the “Night Walk” branch."), level: CheinCopy(zh: "胆大心细", en: "Bold and careful")),
    L16CharAttr(key: "clue", label: CheinCopy(zh: "线索", en: "Clues"), symbol: "magnifyingglass", tone: CheinColor.accent, value: 7, min: 0, max: 20, kind: "number", scope: CheinCopy(zh: "每局重置", en: "Resets each round"), about: CheinCopy(zh: "解谜时可以用线索换取提示。", en: "You can trade clues for hints while solving."), level: nil),
]

private enum L16CharSheet: Identifiable {
    case help
    case attribute(L16CharAttr)
    var id: String {
        switch self {
        case .help: "help"
        case .attribute(let attr): attr.key
        }
    }
}

/// `.chip` / `.chip.green` from proto.css: white text on a grey pill, or green text on a green tint.
private struct L16CharChip: View {
    let text: String
    var green = false

    var body: some View {
        Text(text)
            .font(.chein(.caption, weight: .medium))
            .foregroundStyle(green ? CheinColor.success : CheinColor.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
            .multilineTextAlignment(.center)
            .padding(.horizontal, CheinRadius.s)
            .padding(.vertical, CheinRadius.xs / 2)
            .background(green ? CheinColor.success.opacity(0.16) : CheinColor.secondaryFill, in: Capsule())
    }
}

struct CharacterPage: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @EnvironmentObject private var bus: L16Bus
    let state: String
    @State private var phase: String
    @State private var sheet: L16CharSheet?
    @State private var opens = 0

    init(state: String) {
        self.state = state
        _phase = State(initialValue: state)
    }

    private var title: CheinCopy { CheinCopy(zh: "我的角色卡", en: "My character cards") }
    private var template: Bool { phase == "template" }
    private var running: Bool { phase == "running" }

    var body: some View {
        L16Page(title: title, trail: {
            L16IconButton(systemName: "info.circle", label: CheinCopy(zh: "说明", en: "Description")) {
                sheet = .help
            }
        }) {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                if phase == "loading" {
                    L16DetailBones()
                        .transition(.opacity)
                } else if let status = blockedStatus {
                    status
                        .transition(.opacity)
                } else {
                    hero
                    // The page has no activity or topic id to start a play with (the play page needs one), so the button
                    // is for previews and the review host only; in Release it is hidden. The live app never shows this
                    // page (L16Dest.liveTargetID / growthSessionID open the participation list instead).
                    if template, CheinData.samplesAllowed {
                        CheinButton(CheinCopy(zh: "开始游戏并建卡", en: "Play and create card").text(lang)) {
                            bus.push(CheinLink.to("play-session"), lang: lang)
                        }
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.top, CheinRadius.xs)
                    }
                    attributes
                    if !template {
                        momentum
                            .transition(.opacity)
                    }
                    L16CharBusyButton(
                        title: CheinCopy(zh: "刷新角色卡", en: "Refresh card").text(lang),
                        style: .link
                    ) {
                        bus.say(CheinCopy(zh: "角色卡已刷新", en: "Role card refreshed"), lang: lang)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, CheinSpace.side)
                }
            }
            .animation(reduceMotion ? nil : CheinMotion.push, value: phase)
        }
        .cheinHaptic(.selection, trigger: opens)
        .l16Sheet(item: $sheet) { item in
            switch item {
            case .help:
                helpSheet
            case .attribute(let attr):
                attrSheet(attr)
            }
        }
    }

    // MARK: states

    private var blockedStatus: L16CharStatus? {
        switch phase {
        case "missing-param":
            return L16CharStatus(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "链接已失效", en: "Link expired"), actionTitle: CheinCopy(zh: "返回", en: "Back")) { bus.pop() }
        case "signed-out":
            return L16CharStatus(symbol: "person", title: CheinCopy(zh: "登录后查看角色卡", en: "Sign in to see your card"), actionTitle: CheinCopy(zh: "微信登录", en: "Sign in with WeChat")) {
                bus.push(CheinLink.to("login"), lang: lang)
            }
        case "session-changed":
            return L16CharStatus(symbol: "lock", title: CheinCopy(zh: "登录状态已变更", en: "Signed-in account changed"), actionTitle: CheinCopy(zh: "重新加载", en: "Reload"), busy: true) {
                phase = "normal"
            }
        case "no-permission":
            return L16CharStatus(symbol: "lock", title: CheinCopy(zh: "无权查看角色卡", en: "You can’t view this card"), detail: CheinCopy(zh: "只能查看自己参与的主题", en: "Only topics you played"), actionTitle: CheinCopy(zh: "重新加载", en: "Reload"), busy: true) {
                phase = "normal"
            }
        case "unavailable":
            return L16CharStatus(symbol: "lock", title: CheinCopy(zh: "暂时无法查看该主题", en: "Can't view this theme right now"), detail: CheinCopy(zh: "主题已下架或暂停", en: "Theme unpublished or paused"))
        case "upgrade":
            return L16CharStatus(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "需要更新 App", en: "Update required"))
        case "error":
            return L16CharStatus(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "角色卡没有加载出来", en: "Couldn’t load the card"), detail: L16Network.detail, actionTitle: CheinCopy(zh: "重新加载", en: "Reload"), busy: true) {
                phase = "normal"
            }
        default:
            return nil
        }
    }

    // MARK: hero (`.g5-kick` + status + `R.stats`, three columns)

    private var hero: some View {
        let status: (CheinCopy, Color) = running
            ? (CheinCopy(zh: "本局进行中", en: "In play"), CheinColor.accent)
            : (template ? (CheinCopy(zh: "尚未建卡", en: "Not created"), CheinColor.textTertiary) : (CheinCopy(zh: "已建立", en: "Created"), CheinColor.success))
        return VStack(alignment: .leading, spacing: 0) {
            L16Kicker(text: CheinCopy(zh: "外滩夜行计划", en: "Bund Night Walk").text(lang)) {
                bus.push(CheinLink.to("topic-detail"), lang: lang)
            }
            L16DotStatus(word: status.0.text(lang), tone: status.1)
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinRadius.xs / 4)
            L16StatGrid(stats: l16CharAttrs.map { attr in
                L16Stat(value: "\(attr.shown(template: template))", unit: "/\(attr.max)", label: attr.label.text(lang))
            }) { index in
                opens += 1
                sheet = .attribute(l16CharAttrs[index])
            }
        }
    }

    // MARK: 属性 (one `.r5-list` of `.g5-meter` rows)

    private var attributes: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            L16GroupTitle(text: CheinCopy(zh: "属性", en: "Attributes").text(lang))
            L16ListCard {
                ForEach(Array(l16CharAttrs.enumerated()), id: \.element.id) { index, attr in
                    if index > 0 { L16Hairline() }
                    Button {
                        opens += 1
                        sheet = .attribute(attr)
                    } label: {
                        meter(attr)
                    }
                    .buttonStyle(L16Press())
                    .accessibilityHint(Text(CheinCopy(zh: "查看属性说明", en: "Shows what this stat does").text(lang)))
                }
            }
        }
    }

    /// `.g5-meter`: name and `72 / 100`, an accent bar (ticks for small ranges), the scope as a coloured dot.
    private func meter(_ attr: L16CharAttr) -> some View {
        let shown = attr.shown(template: template)
        let span = max(attr.max - attr.min, 1)
        let fraction = Double(shown - attr.min) / Double(span)
        return VStack(alignment: .leading, spacing: CheinRadius.s - CheinRadius.xs / 4) {
            HStack(alignment: .firstTextBaseline) {
                Text(attr.label.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                Spacer(minLength: CheinSpace.side)
                Text("\(shown) / \(attr.max)")
                    .font(.chein(.body))
                    .monospacedDigit()
                    .foregroundStyle(CheinColor.textSecondary)
                    .contentTransition(.numericText(value: Double(shown)))
            }
            if attr.kind == "stars" {
                L16Ticks(lit: shown, total: attr.max)
            } else {
                L16Bar(fraction: fraction)
            }
            L16DotStatus(word: attr.scope.text(lang), tone: attr.tone)
        }
        .padding(.horizontal, L16Metric.rowInset)
        .padding(.vertical, CheinSpace.side)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("\(attr.label.text(lang)) \(shown) / \(attr.max)"))
        .accessibilityAddTraits(.isButton)
    }

    // MARK: 本局 (momentum ticks) + 特质 (seal rows)

    private var momentum: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            L16GroupTitle(text: CheinCopy(zh: "本局", en: "This run").text(lang))
            L16ListCard {
                tickRow(CheinCopy(zh: "动量", en: "Momentum"), lit: running ? 4 : 2, total: 6)
                L16Hairline()
                tickRow(CheinCopy(zh: "午夜钟声", en: "Midnight bell"), lit: running ? 3 : 1, total: 4)
            }
            L16GroupTitle(text: CheinCopy(zh: "特质", en: "Traits").text(lang))
            L16ListCard {
                trait(glyph: "眼", CheinCopy(zh: "老城区的眼睛", en: "Eyes of the old town"), detail: CheinCopy(zh: "侧面 · 记得每条弄堂的近路", en: "Trait · knows every shortcut"))
                L16Hairline(leading: L16Metric.rowInset + L16Metric.tile + CheinRadius.s + CheinRadius.xs / 4)
                trait(glyph: "船", CheinCopy(zh: "欠了船夫一个人情", en: "A favour from the boatman"), detail: CheinCopy(zh: "本局特质 · 码头节点免费过关一次", en: "Run trait · one free pass at the docks"))
            }
        }
    }

    private func tickRow(_ title: CheinCopy, lit: Int, total: Int) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.s - CheinRadius.xs / 4) {
            HStack(alignment: .firstTextBaseline) {
                Text(title.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                Spacer(minLength: CheinSpace.side)
                Text("\(lit) / \(total)")
                    .font(.chein(.body))
                    .monospacedDigit()
                    .foregroundStyle(CheinColor.textSecondary)
                    .contentTransition(.numericText())
            }
            L16Ticks(lit: lit, total: total)
        }
        .padding(.horizontal, L16Metric.rowInset)
        .padding(.vertical, CheinSpace.side)
        .accessibilityElement(children: .combine)
    }

    private func trait(glyph: String, _ title: CheinCopy, detail: CheinCopy) -> some View {
        HStack(spacing: CheinRadius.s + CheinRadius.xs / 4) {
            L16SealTile(glyph: glyph, size: L16Metric.tile, rotation: -3)
            VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                Text(title.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(detail.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(minHeight: L16Metric.rowHeight)
        .padding(.horizontal, L16Metric.rowInset)
        .accessibilityElement(children: .combine)
    }

    // MARK: sheets

    private var helpSheet: some View {
        L16Sheet(title: CheinCopy(zh: "角色卡是什么", en: "What is a role card"), fits: true, onConfirm: { sheet = nil }) {
            Text(CheinCopy(zh: "部分主题会给你一张角色卡。属性会随你在城市里的选择变化，影响能解锁的支线与结局。", en: "Some themes give you a role card. Stats change with your choices in the city and affect which side quests and endings you can unlock.").text(lang))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            CheinButton(CheinCopy(zh: "知道了", en: "Got it").text(lang), haptic: .light) {
                sheet = nil
            }
        }
    }

    private func attrSheet(_ attr: L16CharAttr) -> some View {
        L16Sheet(title: attr.label, fits: true, onConfirm: { sheet = nil }) {
            VStack(spacing: 0) {
                L16CharKV(name: CheinCopy(zh: "当前", en: "Current").text(lang), value: "\(attr.value) / \(attr.max)")
                L16CharKV(name: CheinCopy(zh: "保留范围", en: "Scope kept").text(lang), value: attr.scope.text(lang))
            }
            Text(attr.about.text(lang))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            CheinButton(CheinCopy(zh: "知道了", en: "Got it").text(lang), haptic: .light) {
                sheet = nil
            }
        }
    }
}

/// `.member-stars`: filled stars, lit ones in the attribute colour, the rest dim. They pop in one after
/// another when the card appears and spring when the count changes.
private struct L16CharStars: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let count: Int
    let lit: Int
    let tone: Color
    @State private var appeared = false

    var body: some View {
        HStack(spacing: CheinRadius.xs / 2) {
            ForEach(0..<count, id: \.self) { i in
                Image(systemName: "star.fill")
                    .font(.chein(.title3))
                    .foregroundStyle(i < lit ? tone : CheinColor.secondaryFill)
                    .scaleEffect(appeared || reduceMotion || i >= lit ? 1 : 0.4)
                    .animation(reduceMotion ? nil : CheinMotion.pop.delay(Double(i) * 0.05), value: appeared)
                    .animation(reduceMotion ? nil : CheinMotion.pop, value: lit)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, CheinRadius.xs / 2)
        .accessibilityHidden(true)
        .onAppear { appeared = true }
    }
}
