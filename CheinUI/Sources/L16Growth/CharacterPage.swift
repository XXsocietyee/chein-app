import SwiftUI
import CheinDesign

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
                if let status = blockedStatus {
                    status
                        .transition(.opacity)
                } else {
                    summary
                    if !template { statRow }
                    // Reference 12-20: 属性 caption over one grouped card of the three attributes.
                    L16CharCaption(text: CheinCopy(zh: "属性", en: "Attributes").text(lang))
                    L16Group {
                        ForEach(Array(l16CharAttrs.enumerated()), id: \.element.id) { offset, attr in
                            if offset > 0 { L16CharHairline() }
                            Button {
                                opens += 1
                                sheet = .attribute(attr)
                            } label: {
                                attrRow(attr)
                            }
                            .buttonStyle(L16Press())
                            .accessibilityHint(Text(CheinCopy(zh: "查看属性说明", en: "Shows what this stat does").text(lang)))
                        }
                    }
                    if !template {
                        L16CharCaption(text: CheinCopy(zh: "本局", en: "This round").text(lang))
                        momentum
                            .transition(.opacity)
                    }
                    L16CharBusyButton(
                        title: CheinCopy(zh: "刷新角色卡", en: "Refresh role card").text(lang),
                        systemName: "arrow.clockwise"
                    ) {
                        bus.say(CheinCopy(zh: "角色卡已刷新", en: "Role card refreshed"), lang: lang)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinRadius.xs)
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
        case "loading":
            return L16CharStatus(spinning: true, title: CheinCopy(zh: "正在读取角色卡", en: "Loading character card"))
        case "missing-param":
            return L16CharStatus(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "链接已失效", en: "Link has expired"), actionTitle: CheinCopy(zh: "返回", en: "Back")) { bus.pop() }
        case "signed-out":
            return L16CharStatus(symbol: "person", title: CheinCopy(zh: "登录后查看本人角色卡", en: "Sign in to view your character card"), actionTitle: CheinCopy(zh: "微信登录", en: "Sign in with WeChat")) {
                bus.push(CheinLink.to("login"), lang: lang)
            }
        case "session-changed":
            return L16CharStatus(symbol: "person", title: CheinCopy(zh: "登录状态已变更", en: "Your sign-in changed"), actionTitle: CheinCopy(zh: "重新加载", en: "Reload"), busy: true) {
                phase = "normal"
            }
        case "no-permission":
            return L16CharStatus(symbol: "lock", title: CheinCopy(zh: "无权查看角色卡", en: "No permission to view character card"), detail: CheinCopy(zh: "只能查看自己参与的主题", en: "You can only view themes you've joined"), actionTitle: CheinCopy(zh: "重新加载", en: "Reload"), busy: true) {
                phase = "normal"
            }
        case "unavailable":
            return L16CharStatus(symbol: "lock", title: CheinCopy(zh: "暂时无法查看该主题", en: "Can't view this theme right now"), detail: CheinCopy(zh: "主题已下架或暂停", en: "Theme unpublished or paused"))
        case "upgrade":
            return L16CharStatus(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "请更新小程序", en: "Please update the mini program"))
        case "error":
            return L16CharStatus(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "角色卡暂时无法读取", en: "Can't load the role card right now"), detail: L16Network.detail, actionTitle: CheinCopy(zh: "重新加载", en: "Reload"), busy: true) {
                phase = "normal"
            }
        default:
            return nil
        }
    }

    // MARK: cards

    /// Reference 12-20: no card — the theme in accent, then 「● 已建立」 (or the template / running line).
    private var summary: some View {
        let tag: CheinCopy = running
            ? CheinCopy(zh: "本局进行中", en: "This round in progress")
            : (template ? CheinCopy(zh: "尚未建卡", en: "No card yet") : CheinCopy(zh: "已建立", en: "Established"))
        return VStack(alignment: .leading, spacing: CheinRadius.xs) {
            Text(CheinCopy(zh: "外滩夜行计划", en: "Bund Night Walk").text(lang))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.accent)
            L16DotLine(dot: template ? CheinColor.textTertiary : CheinColor.success, parts: [tag.text(lang)])
            if template {
                Text(CheinCopy(zh: "以下为角色模板的初始属性，尚未创建角色", en: "These are the initial attributes of the character template; no character has been created yet").text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                CheinButton(CheinCopy(zh: "开始游戏并建卡", en: "Start game and create card").text(lang)) {
                    bus.push(CheinLink.to("play-session"), lang: lang)
                }
                .padding(.top, CheinRadius.xs)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .combine)
    }

    /// Reference 12-20: 「72 /100 体力」 in three equal columns.
    private var statRow: some View {
        HStack(alignment: .top, spacing: CheinRadius.s) {
            ForEach(l16CharAttrs) { attr in
                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .lastTextBaseline, spacing: 2) {
                        Text("\(attr.shown(template: template))")
                            .font(.chein(.title1, weight: .bold).monospacedDigit())
                            .foregroundStyle(CheinColor.textPrimary)
                            .contentTransition(.numericText())
                        Text("/\(attr.max)")
                            .font(.chein(.subhead, weight: .semibold).monospacedDigit())
                            .foregroundStyle(CheinColor.textSecondary)
                    }
                    Text(attr.label.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    /// Reference 12-20 attribute row: semibold name, 「72 / 100」 trailing, an accent bar (segmented when the range
    /// is small), then the 「● 保留范围」 line.
    private func attrRow(_ attr: L16CharAttr) -> some View {
        let shown = attr.shown(template: template)
        return VStack(alignment: .leading, spacing: CheinRadius.s) {
            HStack(alignment: .firstTextBaseline) {
                Text(attr.label.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                Spacer(minLength: CheinSpace.side)
                Text("\(shown) / \(attr.max)")
                    .font(.chein(.body).monospacedDigit())
                    .foregroundStyle(CheinColor.textSecondary)
                    .contentTransition(.numericText(value: Double(shown)))
            }
            L16CharSegments(value: shown - attr.min, total: max(attr.max - attr.min, 1))
            L16DotLine(dot: attr.tone, parts: [attr.scope.text(lang)])
        }
        .padding(CheinSpace.side)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("\(attr.label.text(lang)) \(shown) / \(attr.max)"))
        .accessibilityAddTraits(.isButton)
    }

    private var momentum: some View {
        L16Group {
            momentumRow(CheinCopy(zh: "动量", en: "Momentum"), value: running ? 4 : 2, total: 6)
            L16CharHairline()
            momentumRow(CheinCopy(zh: "午夜钟声", en: "Midnight Chimes"), value: running ? 3 : 1, total: 4)
            L16CharHairline()
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                trait(CheinCopy(zh: "老城区的眼睛", en: "Eyes of the old town"), tag: CheinCopy(zh: "侧面", en: "Side"), detail: CheinCopy(zh: "你记得每一条弄堂的近路。", en: "You remember every shortcut through every lane."))
                trait(CheinCopy(zh: "欠了船夫一个人情", en: "Owe the boatman a favor"), tag: CheinCopy(zh: "本局特质", en: "This round's traits"), detail: CheinCopy(zh: "在码头相关节点可以免费过关一次。", en: "Pass once for free at dock-related nodes."))
            }
            .padding(CheinSpace.side)
        }
    }

    private func momentumRow(_ title: CheinCopy, value: Int, total: Int) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            HStack(alignment: .firstTextBaseline) {
                Text(title.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                Spacer(minLength: CheinSpace.side)
                Text("\(value) / \(total)")
                    .font(.chein(.body).monospacedDigit())
                    .foregroundStyle(CheinColor.textSecondary)
                    .contentTransition(.numericText())
            }
            L16CharSegments(value: value, total: total)
        }
        .padding(CheinSpace.side)
        .accessibilityElement(children: .combine)
    }

    private func trait(_ title: CheinCopy, tag: CheinCopy, detail: CheinCopy) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
            HStack(alignment: .center, spacing: CheinSpace.side) {
                Text(title.text(lang))
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: CheinRadius.xs)
                L16CharChip(text: tag.text(lang))
            }
            Text(detail.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, CheinRadius.xs / 2)
        .accessibilityElement(children: .combine)
    }

    // MARK: sheets

    private var helpSheet: some View {
        L16Sheet(title: CheinCopy(zh: "角色卡是什么", en: "What is a role card"), onConfirm: { sheet = nil }) {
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
        L16Sheet(title: attr.label, onConfirm: { sheet = nil }) {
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

/// Reference 12-20 caption over a group (属性 / 本局): 15 pt semibold grey, 8 pt inside the group's edge.
private struct L16CharCaption: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.chein(.subhead, weight: .semibold))
            .foregroundStyle(CheinColor.textSecondary)
            .padding(.horizontal, CheinSpace.side + CheinRadius.xs)
            .padding(.top, CheinRadius.s)
            .padding(.bottom, -CheinRadius.xs)
            .accessibilityAddTraits(.isHeader)
    }
}

private struct L16CharHairline: View {
    var body: some View {
        Rectangle()
            .fill(CheinColor.separator)
            .frame(height: 0.5)
            .padding(.leading, CheinSpace.side)
            .accessibilityHidden(true)
    }
}

/// Reference 12-20 meter: a 6 pt accent bar on the track, split into equal segments when the range is 10 or less.
private struct L16CharSegments: View {
    let value: Int
    let total: Int

    var body: some View {
        if total <= 10 {
            HStack(spacing: 4) {
                ForEach(0..<total, id: \.self) { i in
                    Capsule()
                        .fill(i < value ? CheinColor.accent : CheinColor.secondaryFill)
                        .frame(height: 6)
                }
            }
            .animation(CheinMotion.pop, value: value)
            .accessibilityHidden(true)
        } else {
            L16CharMeter(fraction: Double(min(max(value, 0), total)) / Double(total), fill: CheinColor.accent)
                .accessibilityHidden(true)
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
