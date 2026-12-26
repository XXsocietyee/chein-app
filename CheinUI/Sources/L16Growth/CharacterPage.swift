import SwiftUI
import CheinDesign
import CheinRoute

/// proto/pages/member/growth.js · `character` (/subpackageMember/character/index).
/// Large title 我的角色卡, nav ⓘ → 角色卡 sheet, a summary card per state, three attribute cards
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
    /// The server's own value: also a card not made yet carries its starting value.
    var live = false
    var id: String { key }

    /// Template cards show the template's starting value (stars 1, bar full, number 0).
    func shown(template: Bool) -> Int {
        guard template, !live else { return value }
        if kind == "stars" { return 1 }
        if kind == "bar" { return max }
        return 0
    }
}

extension L16CharAttr {
    /// A live attribute in the page's row: the server sends no explanation (`about` stays empty) and no colour.
    init(_ item: L16LiveCharacterAttribute) {
        let stars = item.kind == "stars" && item.min == 0 && (1...10).contains(item.max)
        self.init(
            key: item.key, label: L16LiveMap.same(item.label), symbol: "", tone: CheinColor.textSecondary,
            value: item.value, min: item.min, max: item.max, kind: stars ? "stars" : "bar",
            scope: item.kept ? CheinCopy(zh: "同主题跨局保留", en: "Kept across runs of the same theme")
                : CheinCopy(zh: "每局重置", en: "Resets each run"),
            about: L16LiveMap.same(""), level: item.level.map(L16LiveMap.same), live: true
        )
    }
}

private let l16CharAttrs: [L16CharAttr] = [
    L16CharAttr(key: "stamina", label: CheinCopy(zh: "体力", en: "Stamina"), symbol: "bolt.fill", tone: CheinColor.success, value: 72, min: 0, max: 100, kind: "bar", scope: CheinCopy(zh: "每局重置", en: "Resets each run"), about: CheinCopy(zh: "走路、爬楼和夜间任务会消耗体力，补给点可以恢复。", en: "Walking, climbing stairs, and night tasks use stamina. Supply points restore it."), level: nil),
    L16CharAttr(key: "courage", label: CheinCopy(zh: "勇气", en: "Courage"), symbol: "star.fill", tone: CheinColor.warning, value: 3, min: 0, max: 5, kind: "stars", scope: CheinCopy(zh: "同主题跨局保留", en: "Kept across runs of the same theme"), about: CheinCopy(zh: "决定你能否进入「夜行」支线。", en: "Decides whether you can enter the “Night Walk” branch."), level: CheinCopy(zh: "胆大心细", en: "Bold and careful")),
    L16CharAttr(key: "clue", label: CheinCopy(zh: "线索", en: "Clues"), symbol: "magnifyingglass", tone: CheinColor.accent, value: 7, min: 0, max: 20, kind: "number", scope: CheinCopy(zh: "每局重置", en: "Resets each run"), about: CheinCopy(zh: "解谜时可以用线索换取提示。", en: "You can trade clues for hints while solving."), level: nil),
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
    /// The theme whose card is read (digits).
    let topicID: String?
    @State private var phase: String
    @State private var sheet: L16CharSheet?
    @State private var opens = 0
    /// The live card (L16GrowthData); nil keeps the prototype sample.
    @State private var live: L16LiveCharacter?
    @State private var liveTick = 0
    @State private var refreshing = false

    init(state: String, topicID: String? = nil) {
        self.state = state
        self.topicID = topicID
        // Live (or Release): the frame waits for the read; the prototype sample is never drawn first.
        _phase = State(initialValue: Self.readsLive ? "loading" : state)
    }

    /// The page shows only the read card: a live provider is registered, or samples are not allowed.
    private static var readsLive: Bool { L16Live.data != nil || !CheinData.samplesAllowed }

    /// Failures that are a state of their own; anything else is 加载失败, or keeps the card already shown.
    static let refusals: Set<String> = ["signed-out", "no-permission", "not-open", "missing-param", "session-changed", "unavailable", "upgrade"]

    static func phase(for card: L16LiveCharacter) -> String {
        if card.created { return card.running ? "running" : "normal" }
        // No card yet, and nothing the theme would start one with.
        return card.attributes.isEmpty && card.momentum == nil && card.clocks.isEmpty && card.traits.isEmpty ? "empty" : "template"
    }

    /// `refreshing`: a pull or 刷新角色卡, which keeps the card while reading and after a failed read. `says`: the
    /// button's own answer once the new card is there.
    private func loadLive(refreshing: Bool = false, says: Bool = false) async {
        guard Self.readsLive else { return }
        guard let data = L16Live.data, data.isSignedIn else { live = nil; phase = "signed-out"; return }
        guard let topicID else { phase = "missing-param"; return }
        if live == nil { phase = "loading" }
        let result = await data.character(topicID: topicID)
        guard !Task.isCancelled else { return }
        switch result {
        case .loaded(let card):
            live = card
            phase = Self.phase(for: card)
            if says { bus.say(CheinCopy(zh: "角色卡已刷新", en: "Card refreshed"), lang: lang) }
        case .empty:
            live = nil
            phase = "empty"
        case .failed(let message):
            if Self.refusals.contains(message) {
                live = nil
                phase = message
            } else if live == nil {
                phase = "error"
            } else if refreshing {
                bus.say(L16Network.refreshFailed, lang: lang)
            }
        case .loading:
            break
        }
    }

    /// 重新加载 of a state box: a new read; the sample page just shows its card.
    private func reload() {
        if Self.readsLive { liveTick += 1 } else { phase = "normal" }
    }

    /// 开始游戏并建卡 opens the theme's play, which needs the theme's id. The sample has none and is for previews only.
    private var play: (() -> Void)? {
        if Self.readsLive {
            guard let topicID else { return nil }
            return { bus.push(CheinLink.to("play-session"), params: ["topicId": topicID], lang: lang) }
        }
        return { bus.push(CheinLink.to("play-session"), lang: lang) }
    }

    private var attrs: [L16CharAttr] {
        if let live { return live.attributes.map { L16CharAttr($0) } }
        return Self.readsLive ? [] : l16CharAttrs
    }

    private var title: CheinCopy { CheinCopy(zh: "我的角色卡", en: "My character") }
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
                } else if phase == "not-open" {
                    CheinUnavailable()
                } else if let status = blockedStatus {
                    status
                        .transition(.opacity)
                } else {
                    hero
                    if template, let play {
                        CheinButton(CheinCopy(zh: "开始游戏并建卡", en: "Play and create card").text(lang), action: play)
                            .padding(.horizontal, CheinSpace.side)
                            .padding(.top, CheinRadius.xs)
                    }
                    if !attrs.isEmpty { attributes }
                    if !template {
                        momentum
                            .transition(.opacity)
                    }
                    refreshButton
                        .frame(maxWidth: .infinity)
                        .padding(.top, CheinSpace.side)
                }
            }
            .animation(reduceMotion ? nil : CheinMotion.push, value: phase)
        }
        // The card changes with every stop of a run: pull to read it again.
        .refreshable { if live != nil { await loadLive(refreshing: true) } }
        .task(id: liveTick) { await loadLive() }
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

    /// 刷新角色卡: live it reads the card again and says so only after the answer; the sample acts it out.
    @ViewBuilder
    private var refreshButton: some View {
        let title = CheinCopy(zh: "刷新角色卡", en: "Refresh card").text(lang)
        if Self.readsLive {
            L16Link(title: title, centered: true, quiet: true) {
                guard !refreshing else { return }
                refreshing = true
                Task { @MainActor in
                    await loadLive(refreshing: true, says: true)
                    refreshing = false
                }
            }
            .disabled(refreshing)
            .l16LoadingValue(refreshing)
        } else {
            L16CharBusyButton(title: title, style: .link) {
                bus.say(CheinCopy(zh: "角色卡已刷新", en: "Card refreshed"), lang: lang)
            }
        }
    }

    // MARK: states

    private var blockedStatus: L16CharStatus? {
        switch phase {
        case "empty":
            return L16CharStatus(symbol: "person", title: CheinCopy(zh: "尚未建卡", en: "Not created"), actionTitle: CheinCopy(zh: "返回", en: "Back")) { bus.pop() }
        case "missing-param":
            return L16CharStatus(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "链接已失效", en: "Link expired"), actionTitle: CheinCopy(zh: "返回", en: "Back")) { bus.pop() }
        case "signed-out":
            return L16CharStatus(symbol: "person", title: CheinCopy(zh: "登录后查看角色卡", en: "Sign in to see your card"), actionTitle: CheinCopy(zh: "微信登录", en: "Sign in with WeChat")) {
                bus.push(CheinLink.to("login"), lang: lang)
            }
        case "session-changed":
            return L16CharStatus(symbol: "lock", title: CheinCopy(zh: "登录状态已变更", en: "Signed-in account changed"), actionTitle: CheinCopy(zh: "重新加载", en: "Reload"), busy: true, action: reload)
        case "no-permission":
            return L16CharStatus(symbol: "lock", title: CheinCopy(zh: "无权查看角色卡", en: "You can’t view this card"), detail: CheinCopy(zh: "只能查看自己参与的主题", en: "Only themes you played"), actionTitle: CheinCopy(zh: "重新加载", en: "Reload"), busy: true, action: reload)
        case "unavailable":
            return L16CharStatus(symbol: "lock", title: CheinCopy(zh: "主题已下架", en: "Theme unavailable"))
        case "upgrade":
            return L16CharStatus(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "请更新到最新版本", en: "Update the app"))
        case "error":
            return L16CharStatus(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "加载失败", en: "Couldn't load"), detail: L16Network.detail, actionTitle: CheinCopy(zh: "重新加载", en: "Reload"), busy: true, action: reload)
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
            if let live {
                if let name = live.topicName {
                    L16Kicker(text: name) {
                        bus.push(CheinLink.to("topic-detail"), param: topicID, lang: lang)
                    }
                }
            } else {
                L16Kicker(text: CheinCopy(zh: "外滩夜行计划", en: "Bund Night Walk").text(lang)) {
                    bus.push(CheinLink.to("topic-detail"), lang: lang)
                }
            }
            L16DotStatus(word: status.0.text(lang), tone: status.1)
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinRadius.xs / 4)
            // Three columns as drawn; every attribute has its row below.
            let shown = Array(attrs.prefix(3))
            if !shown.isEmpty {
                L16StatGrid(stats: shown.map { attr in
                    L16Stat(value: "\(attr.shown(template: template))", unit: "/\(attr.max)", label: attr.label.text(lang))
                }, action: { index in
                    opens += 1
                    sheet = .attribute(shown[index])
                })
            }
        }
    }

    // MARK: 属性 (one `.r5-list` of `.g5-meter` rows)

    private var attributes: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            L16GroupTitle(text: CheinCopy(zh: "属性", en: "Attributes").text(lang))
            L16ListCard {
                ForEach(Array(attrs.enumerated()), id: \.element.id) { index, attr in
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
        let level = attr.level?.text(lang) ?? ""
        return VStack(alignment: .leading, spacing: CheinRadius.s - CheinRadius.xs / 4) {
            L16StackRow(alignment: .firstTextBaseline) {
                Text(attr.label.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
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
            // character/index.wxml: the scope, and the word of the level the value has reached.
            L16DotStatus(word: attr.scope.text(lang), tone: attr.tone, rest: [level])
        }
        .padding(.horizontal, L16Metric.rowInset)
        .padding(.vertical, CheinSpace.side)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("\(attr.label.text(lang)) \(shown) / \(attr.max) \(level)"))
        .accessibilityAddTraits(.isButton)
    }

    // MARK: 本局 (momentum ticks) + 特质 (seal rows)

    @ViewBuilder
    private var momentum: some View {
        if let live { liveMomentum(live) } else { sampleMomentum }
    }

    /// Only what the server sent: without a momentum or a clock there is no 本局, without a trait no 特质.
    private func liveMomentum(_ card: L16LiveCharacter) -> some View {
        let meters = [card.momentum].compactMap { $0 } + card.clocks
        return VStack(alignment: .leading, spacing: CheinRadius.xs) {
            if !meters.isEmpty {
                L16GroupTitle(text: CheinCopy(zh: "本局", en: "This run").text(lang))
                L16ListCard {
                    ForEach(Array(meters.enumerated()), id: \.offset) { index, meter in
                        if index > 0 { L16Hairline() }
                        tickRow(meter.label.map(L16LiveMap.same) ?? CheinCopy(zh: "动量", en: "Momentum"), lit: meter.value, total: meter.total)
                    }
                }
            }
            if !card.traits.isEmpty {
                L16GroupTitle(text: CheinCopy(zh: "特质", en: "Traits").text(lang))
                L16ListCard {
                    ForEach(Array(card.traits.enumerated()), id: \.offset) { index, item in
                        if index > 0 { L16Hairline(leading: L16Metric.rowInset + L16Metric.tile + CheinRadius.s + CheinRadius.xs / 4) }
                        trait(glyph: L16LiveMap.mark(item.label), L16LiveMap.same(item.label), detail: Self.traitLine(item))
                    }
                }
            }
        }
    }

    static func traitLine(_ item: L16LiveCharacterTrait) -> CheinCopy {
        let kind = item.run ? CheinCopy(zh: "本局特质", en: "Run trait") : CheinCopy(zh: "侧面", en: "Trait")
        guard let about = item.about, !about.isEmpty else { return kind }
        return CheinCopy(zh: "\(kind.zh) · \(about)", en: "\(kind.en) · \(about)")
    }

    private var sampleMomentum: some View {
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
                trait(glyph: "船", CheinCopy(zh: "欠了船夫一个人情", en: "A favor from the boatman"), detail: CheinCopy(zh: "本局特质 · 码头节点免费过关一次", en: "Run trait · one free pass at the docks"))
            }
        }
    }

    private func tickRow(_ title: CheinCopy, lit: Int, total: Int) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.s - CheinRadius.xs / 4) {
            L16StackRow(alignment: .firstTextBaseline) {
                Text(title.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text("\(lit) / \(total)")
                    .font(.chein(.body))
                    .monospacedDigit()
                    .foregroundStyle(CheinColor.textSecondary)
                    .contentTransition(.numericText())
            }
            // A long scale has no room for one mark a step.
            if total <= 12 {
                L16Ticks(lit: lit, total: total)
            } else {
                L16Bar(fraction: Double(lit) / Double(total))
            }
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
        .padding(.vertical, CheinRadius.s)
        .frame(minHeight: L16Metric.rowHeight)
        .padding(.horizontal, L16Metric.rowInset)
        .accessibilityElement(children: .combine)
    }

    // MARK: sheets

    /// `charHelp`: two rows of a tile and one line.
    private var helpSheet: some View {
        L16Sheet(title: CheinCopy(zh: "角色卡", en: "Character card"), fits: true) {
            VStack(spacing: 0) {
                helpRow("bolt.fill", tint: CheinPaper.tintJade, CheinCopy(zh: "属性随你的选择变化", en: "Attributes change with your choices"))
                L16Hairline(leading: 0)
                helpRow("flag.fill", tint: CheinPaper.seal, CheinCopy(zh: "影响支线与结局", en: "They unlock branches and endings"))
            }
        }
    }

    private func helpRow(_ symbol: String, tint: Color, _ line: CheinCopy) -> some View {
        HStack(spacing: CheinSpace.bannerInset) {
            L16TintTile(symbol: symbol, tint: tint)
            Text(line.text(lang))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, CheinRadius.s)
        .frame(minHeight: L16Metric.rowHeight)
        .accessibilityElement(children: .combine)
    }

    /// `attr`: the value as a figure, then 保留范围 and 作用 in one card (no 作用 when the server sends no words for it).
    private func attrSheet(_ attr: L16CharAttr) -> some View {
        var rows: [(name: String, value: String)] = [(name: CheinCopy(zh: "保留范围", en: "Kept").text(lang), value: attr.scope.text(lang))]
        // `范围 min–max`: `/ max` above says it when the scale starts at 0.
        if attr.min != 0 {
            rows.append((name: CheinCopy(zh: "范围", en: "Range").text(lang), value: "\(attr.min)–\(attr.max)"))
        }
        if !attr.about.zh.isEmpty {
            rows.append((name: CheinCopy(zh: "作用", en: "Effect").text(lang), value: attr.about.text(lang)))
        }
        return L16Sheet(title: attr.label, fits: true) {
            L16StatGrid(stats: [L16Stat(value: "\(attr.value)", unit: "/ \(attr.max)", label: CheinCopy(zh: "当前", en: "Now").text(lang))])
                .padding(.horizontal, -CheinSpace.side)
            L16KVCard(rows: rows)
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
