import SwiftUI
import CheinDesign

private struct L16Attr: Identifiable {
    let key: String
    let label: CheinCopy
    let symbol: String
    let tone: L16Tone
    let value: Int
    let min: Int
    let max: Int
    let kind: String
    let scope: CheinCopy
    let about: CheinCopy
    let level: CheinCopy?
    var id: String { key }

    func shown(template: Bool) -> Int {
        guard template else { return value }
        if kind == "stars" { return 1 }
        if kind == "bar" { return max }
        return 0
    }
}

private let characterAttrs: [L16Attr] = [
    L16Attr(key: "stamina", label: CheinCopy(zh: "体力", en: "Stamina"), symbol: "bolt", tone: .success, value: 72, min: 0, max: 100, kind: "bar", scope: CheinCopy(zh: "每局重置", en: "Resets each round"), about: CheinCopy(zh: "走路、爬楼和夜间任务会消耗体力，补给点可以恢复。", en: "Walking, climbing stairs, and night tasks use stamina. Supply points restore it."), level: nil),
    L16Attr(key: "courage", label: CheinCopy(zh: "勇气", en: "Courage"), symbol: "star", tone: .warning, value: 3, min: 0, max: 5, kind: "stars", scope: CheinCopy(zh: "同主题跨局保留", en: "Kept across rounds of the same theme"), about: CheinCopy(zh: "决定你能否进入「夜行」支线。", en: "Decides whether you can enter the “Night Walk” branch."), level: CheinCopy(zh: "胆大心细", en: "Bold and careful")),
    L16Attr(key: "clue", label: CheinCopy(zh: "线索", en: "Clues"), symbol: "magnifyingglass", tone: .accent, value: 7, min: 0, max: 20, kind: "number", scope: CheinCopy(zh: "每局重置", en: "Resets each round"), about: CheinCopy(zh: "解谜时可以用线索换取提示。", en: "You can trade clues for hints while solving."), level: nil),
]

private enum CharacterSheet: Identifiable {
    case help
    case attribute(L16Attr)
    var id: String {
        switch self {
        case .help: "help"
        case .attribute(let attr): attr.key
        }
    }
}

struct CharacterPage: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var bus: L16Bus
    let state: String
    @State private var phase: String
    @State private var sheet: CharacterSheet?
    @State private var refreshing = false
    @State private var refreshed = 0
    @State private var reloaded = 0

    init(state: String) {
        self.state = state
        _phase = State(initialValue: state)
    }

    private var title: CheinCopy { CheinCopy(zh: "我的角色卡", en: "My character cards") }

    var body: some View {
        L16Page(title: title, trail: {
            L16IconButton(systemName: "info.circle", label: CheinCopy(zh: "说明", en: "Description")) {
                sheet = .help
            }
        }) {
            if let status = blockedStatus {
                status
            } else if phase == "normal" || phase == "running" || phase == "template" {
                summary
                ForEach(characterAttrs) { attr in
                    Button {
                        sheet = .attribute(attr)
                    } label: {
                        attrCard(attr)
                    }
                    .buttonStyle(L16Press())
                }
                if phase != "template" {
                    momentum
                }
                if refreshing {
                    ProgressView()
                        .tint(CheinColor.textPrimary)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                } else {
                    L16ActionButton(title: CheinCopy(zh: "刷新角色卡", en: "Refresh role card").text(lang), systemName: "arrow.clockwise") {
                        refreshing = true
                        Task { @MainActor in
                            try? await Task.sleep(nanoseconds: 900_000_000)
                            refreshing = false
                            refreshed += 1
                            bus.say(CheinCopy(zh: "角色卡已刷新", en: "Role card refreshed"), lang: lang)
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                }
            }
        }
        .cheinHaptic(.success, trigger: reloaded)
        .cheinHaptic(.success, trigger: refreshed)
        .sheet(item: $sheet) { item in
            switch item {
            case .help:
                L16Sheet(title: CheinCopy(zh: "角色卡是什么", en: "What is a role card")) {
                    Text(CheinCopy(zh: "部分主题会给你一张角色卡。属性会随你在城市里的选择变化，影响能解锁的支线与结局。", en: "Some themes give you a role card. Stats change with your choices in the city and affect which side quests and endings you can unlock.").text(lang))
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    CheinButton(CheinCopy(zh: "知道了", en: "Got it").text(lang)) {
                        sheet = nil
                    }
                }
                .l16SheetChrome()
            case .attribute(let attr):
                L16Sheet(title: attr.label) {
                    labeled(CheinCopy(zh: "当前", en: "Current").text(lang), "\(attr.value) / \(attr.max)")
                    labeled(CheinCopy(zh: "保留范围", en: "Scope kept").text(lang), attr.scope.text(lang))
                    Text(attr.about.text(lang))
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    CheinButton(CheinCopy(zh: "知道了", en: "Got it").text(lang)) {
                        sheet = nil
                    }
                }
                .l16SheetChrome()
            }
        }
    }

    private var blockedStatus: L16Status? {
        switch phase {
        case "loading":
            return L16Status(spinning: true, title: CheinCopy(zh: "正在读取角色卡", en: "Loading character card"))
        case "missing-param":
            return L16Status(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "链接已失效", en: "Link has expired"), actionTitle: CheinCopy(zh: "返回", en: "Back")) { bus.pop() }
        case "signed-out":
            return L16Status(symbol: "person", title: CheinCopy(zh: "登录后查看本人角色卡", en: "Sign in to view your character card"), actionTitle: CheinCopy(zh: "登录", en: "Sign in")) { bus.push(CheinLink.to("login"), lang: lang) }
        case "no-permission":
            return L16Status(symbol: "lock", title: CheinCopy(zh: "无权查看角色卡", en: "No permission to view character card"), detail: CheinCopy(zh: "只能查看自己参与的主题", en: "You can only view themes you've joined"), actionTitle: CheinCopy(zh: "重新加载", en: "Reload")) { reload() }
        case "unavailable":
            return L16Status(symbol: "lock", title: CheinCopy(zh: "暂时无法查看该主题", en: "Can't view this theme right now"), detail: CheinCopy(zh: "主题已下架或暂停", en: "Theme unpublished or paused"))
        case "error":
            return L16Status(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "角色卡暂时无法读取", en: "Can't load the role card right now"), detail: L16Network.detail, actionTitle: CheinCopy(zh: "重新加载", en: "Reload")) { reload() }
        default:
            return nil
        }
    }

    private var summary: some View {
        let template = phase == "template"
        let running = phase == "running"
        let headline: CheinCopy = template
            ? CheinCopy(zh: "角色模板", en: "Role templates")
            : CheinCopy(zh: "本人角色卡", en: "Your character card")
        let tag: CheinCopy = running
            ? CheinCopy(zh: "本局进行中", en: "This round in progress")
            : (template ? CheinCopy(zh: "尚未建卡", en: "No card yet") : CheinCopy(zh: "已建立", en: "Established"))
        let body: CheinCopy = template
            ? CheinCopy(zh: "以下为角色模板的初始属性，尚未创建角色", en: "These are the initial attributes of the character template; no character has been created yet")
            : (running
                ? CheinCopy(zh: "属性定义已随本局冻结", en: "Attribute definitions are frozen for this round")
                : CheinCopy(zh: "属性以当前已保存的记录为准", en: "Attributes follow the latest saved record"))
        return L16Card {
            HStack(alignment: .firstTextBaseline, spacing: CheinSpace.side) {
                Text(headline.text(lang))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: CheinSpace.side)
                L16Tag(text: tag.text(lang), tone: running ? .success : .secondary)
            }
            Text(body.text(lang))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            if template {
                CheinButton(CheinCopy(zh: "开始游戏并建卡", en: "Start game and create card").text(lang)) {
                    bus.push(CheinLink.to("play-session"), lang: lang)
                }
            }
        }
    }

    private func attrCard(_ attr: L16Attr) -> some View {
        let template = phase == "template"
        let shown = attr.shown(template: template)
        let span = max(attr.max - attr.min, 1)
        let fraction = Double(shown - attr.min) / Double(span)
        return L16Card {
            HStack(spacing: CheinSpace.side) {
                Image(systemName: attr.symbol)
                    .font(.chein(.title3))
                    .foregroundStyle(attr.tone.color)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                Text(attr.label.text(lang))
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                Spacer(minLength: CheinSpace.side)
                Text("\(shown)")
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
            }
            if attr.kind == "bar" {
                L16Meter(fraction: fraction, fill: attr.tone.color)
            }
            if attr.kind == "stars" {
                HStack(spacing: CheinRadius.xs) {
                    ForEach(0..<attr.max, id: \.self) { i in
                        Image(systemName: "star")
                            .font(.chein(.title3))
                            .foregroundStyle(i < shown ? attr.tone.color : CheinColor.textTertiary)
                    }
                    Spacer(minLength: 0)
                }
            }
            HStack {
                Text(attr.scope.text(lang))
                Spacer(minLength: CheinSpace.side)
                Text(rangeCopy(attr).text(lang))
            }
            .font(.chein(.footnote))
            .foregroundStyle(CheinColor.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            if let level = attr.level, !template {
                Text(level.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityLabel(Text(attr.label.text(lang)))
    }

    private func rangeCopy(_ attr: L16Attr) -> CheinCopy {
        switch (attr.min, attr.max) {
        case (0, 100):
            CheinCopy(zh: "范围 0–100", en: "Radius 0–100")
        case (0, 5):
            CheinCopy(zh: "范围 0–5", en: "Radius 0–5")
        case (0, 20):
            CheinCopy(zh: "范围 0–20", en: "Radius 0–20")
        default:
            CheinCopy(zh: "范围 \(attr.min)–\(attr.max)", en: "Radius \(attr.min)–\(attr.max)")
        }
    }

    private var momentum: some View {
        let running = phase == "running"
        return L16Card {
            HStack {
                Text(CheinCopy(zh: "动量", en: "Momentum").text(lang))
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                Spacer()
                Text(running ? "4 / 6" : "2 / 6")
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
            }
            L16Meter(fraction: running ? 0.66 : 0.33, fill: CheinColor.accent)
            HStack {
                Text(CheinCopy(zh: "午夜钟声", en: "Midnight Chimes").text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textPrimary)
                Spacer()
                Text(running ? "3 / 4" : "1 / 4")
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
            }
            L16Meter(fraction: running ? 0.75 : 0.25, fill: CheinColor.warning)
            trait(CheinCopy(zh: "老城区的眼睛", en: "Eyes of the old town"), tag: CheinCopy(zh: "侧面", en: "Side"), detail: CheinCopy(zh: "你记得每一条弄堂的近路。", en: "You remember every shortcut through every lane."))
            trait(CheinCopy(zh: "欠了船夫一个人情", en: "Owe the boatman a favor"), tag: CheinCopy(zh: "本局特质", en: "This round's traits"), detail: CheinCopy(zh: "在码头相关节点可以免费过关一次。", en: "Pass once for free at dock-related nodes."))
        }
    }

    private func trait(_ title: CheinCopy, tag: CheinCopy, detail: CheinCopy) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            HStack(alignment: .firstTextBaseline, spacing: CheinSpace.side) {
                Text(title.text(lang))
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: CheinSpace.side)
                L16Tag(text: tag.text(lang))
            }
            Text(detail.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func reload() {
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            phase = "normal"
            reloaded += 1
        }
    }

    private func labeled(_ name: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(name)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
            Spacer(minLength: CheinSpace.side)
            Text(value)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .multilineTextAlignment(.trailing)
        }
    }
}
