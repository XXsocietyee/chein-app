import SwiftUI
import CheinDesign
import CheinRoute

/// Badge detail sheet (`P.pages.badges.sheets.badge`, also reused by growth): the medal pops in, then name,
/// rarity chip, description, earned date / condition rows and the actions.
struct L16BadgeDetail: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var bus: L16Bus
    let badge: L16Badge
    var onClose: () -> Void

    var body: some View {
        // A short sheet: as tall as the badge and its text (kit `cheinSheetBody`), scrolling only when it outgrows it.
        L16Sheet(title: CheinCopy(zh: "", en: ""), fits: true) {
            VStack(spacing: CheinRadius.xs) {
                L16PopIn {
                    L16BadgeSeal(badge: badge, size: CheinSpace.fieldHeight * 2 - CheinRadius.xs / 2, rotation: -3)
                }
                .frame(maxWidth: .infinity)
                Text(badge.name.text(lang))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, CheinRadius.xs / 2)
                L16Tag(text: badge.rarity.text(lang), tone: rarityTone)
                Text(badge.about.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, CheinRadius.xs)
            .accessibilityElement(children: .combine)
            L16Group {
                infoRow(CheinCopy(zh: "获得时间", en: "Earned on").text(lang), badge.locked ? CheinCopy(zh: "未点亮", en: "Not lit").text(lang) : (badge.earned?.text(lang) ?? ""))
                Rectangle()
                    .fill(CheinColor.secondaryFill)
                    .frame(height: 0.5)
                    .padding(.leading, CheinSpace.side)
                infoRow(badge.locked ? CheinCopy(zh: "如何点亮", en: "How to light it up").text(lang) : CheinCopy(zh: "获得条件", en: "How to earn").text(lang), badge.condition.text(lang))
            }
            .padding(.horizontal, -CheinSpace.side)
            VStack(spacing: CheinRadius.xs) {
                if badge.locked {
                    CheinButton(CheinCopy(zh: "去点亮", en: "Light up").text(lang)) {
                        onClose()
                        bus.push(CheinLink.to("roam"), lang: lang)
                    }
                } else {
                    L16ActionButton(title: CheinCopy(zh: "查看 3D 徽章", en: "View 3D badge").text(lang), systemName: "chevron.right", kind: .primary, trailing: true) {
                        onClose()
                        bus.push(CheinLink.to("badge-3d"), param: badge.name.zh, lang: lang)
                    }
                    L16ShareButton(title: CheinCopy(zh: "分享徽章", en: "Share badge"), kind: .secondary, subject: badge.name)
                }
            }
            .padding(.top, CheinRadius.xs)
        }
    }

    private var rarityTone: L16Tone {
        switch badge.rarity.zh {
        case "稀有": .accent
        case "史诗": .warning
        case "限定": .seal
        default: .secondary
        }
    }

    private func infoRow(_ title: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: CheinSpace.side) {
            Text(title)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: CheinSpace.side)
            Text(value)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
                .multilineTextAlignment(.trailing)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(minHeight: CheinSpace.rowHeight)
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .combine)
    }
}

/// The 收集册 tabs. 邮票 only while the city stamp may be written (`CheinCityStampGate.isOpen`).
enum L16BadgeWallTab: Equatable {
    case medals, stamps, collection

    var title: CheinCopy {
        switch self {
        case .medals: return CheinCopy(zh: "勋章", en: "Badges")
        case .stamps: return CheinCopy(zh: "邮票", en: "Stamps")
        case .collection: return CheinCopy(zh: "藏品", en: "Collection")
        }
    }

    static func tabs(stampsOpen: Bool) -> [L16BadgeWallTab] {
        stampsOpen ? [.medals, .stamps, .collection] : [.medals, .collection]
    }
}

/// badges · /subpackageP3/pages/badge-wall/index/index — 收集册 with 勋章 / 邮票 / 藏品 tabs.
struct BadgesPage: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @EnvironmentObject private var bus: L16Bus
    let state: String
    @State private var phase: String
    @State private var tab = 0
    @State private var selected: L16Badge?
    @State private var retrying = false
    @State private var medalTaps = 0
    @State private var cardTaps = 0
    @State private var reloaded = 0
    /// Live badge wall (L16GrowthData); nil keeps the prototype sample.
    @State private var liveGroups: [L16BadgeGroup]?
    @State private var liveTick = 0

    init(state: String) {
        self.state = state
        _phase = State(initialValue: state)
    }

    private var title: CheinCopy { CheinCopy(zh: "收集册", en: "Collection") }
    private var groups: [L16BadgeGroup] { liveGroups ?? (L16Live.data != nil ? [] : L16Library.badges) }
    private var all: [L16Badge] { groups.flatMap(\.items) }

    /// `refreshing`: pull to refresh, which keeps the shown content while reading and after a failed read.
    private func loadLive(refreshing: Bool = false) async {
        guard state == "normal", let data = L16Live.data else { return }
        guard data.isSignedIn else { phase = "signed-out"; return }
        if !refreshing { phase = "loading" }
        let result = await data.badgeWall()
        guard !Task.isCancelled else { return }
        retrying = false
        switch result {
        case .loaded(let wall):
            liveGroups = L16LiveMap.badgeGroups(wall.badges)
            if wall.partial { phase = "partial" } else { phase = wall.badges.isEmpty ? "empty" : "normal" }
            reloaded += 1
        case .empty:
            liveGroups = []
            phase = "empty"
        case .failed(let message):
            if refreshing, L16Network.keepsPage(message) {
                bus.say(L16Network.refreshFailed, lang: lang)
                return
            }
            phase = message == "signed-out" ? "signed-out" : "error"
        case .loading:
            break
        }
    }
    private var lit: Int { all.filter { !$0.locked }.count }

    /// 勋章 · 邮票 · 藏品, without 邮票 while the stamp write is closed (a tab without content is a dead end).
    private var tabs: [L16BadgeWallTab] { L16BadgeWallTab.tabs(stampsOpen: CheinCityStampGate.isOpen) }
    /// The pane follows the tab's meaning, not its position.
    private var currentTab: L16BadgeWallTab { tabs.indices.contains(tab) ? tabs[tab] : .medals }

    var body: some View {
        L16Page(title: title, trail: {
            // The wall shares how many badges are lit; nothing to share while signed out, empty, failed or loading.
            L16ShareIconButton(subject: ["signed-out", "empty", "error", "loading"].contains(phase) ? nil : L16ShareNow.lit(lit))
        }) {
            L16BadgeWallTabs(titles: tabs.map(\.title), index: $tab)
            if phase == "signed-out" {
                L16BadgeWallStateBox(
                    symbol: "person",
                    title: CheinCopy(zh: "登录后查看勋章", en: "Sign in to see your badges"),
                    actionTitle: CheinCopy(zh: "登录", en: "Sign in")
                ) { bus.push(CheinLink.to("login"), lang: lang) }
            } else if currentTab == .medals {
                medals
            } else if currentTab == .stamps {
                // Live mode has no stamp count read here: the sample counts stay out, the album page shows the real ones.
                paneCard(
                    L16Live.data != nil ? CheinCopy(zh: "城市邮票", en: "City stamps") : CheinCopy(zh: "城市邮票 · 6 枚", en: "City stamps · 6"),
                    L16Live.data != nil ? CheinCopy(zh: "", en: "") : CheinCopy(zh: "上海 4 · 杭州 1 · 苏州 1", en: "Shanghai 4 · Hangzhou 1 · Suzhou 1"),
                    CheinCopy(zh: "打开邮票册", en: "Open stamp album"),
                    to: "city-stamp"
                )
            } else {
                paneCard(
                    L16Live.data != nil ? CheinCopy(zh: "藏品", en: "Collection") : CheinCopy(zh: "藏品 · 3 件", en: "Collection · 3 items"),
                    L16Live.data != nil ? CheinCopy(zh: "", en: "") : CheinCopy(zh: "旧码头铜钥匙 · 胶片盒 · 夜行灯", en: "Old Dock brass key · Film canister · Night-walk lantern"),
                    CheinCopy(zh: "查看藏品", en: "View collectible"),
                    to: "roam-passport"
                )
            }
        }
        // The list comes from the server: pull to read it again (what is shown stays while reading).
        .refreshable { await loadLive(refreshing: true) }
        .animation(reduceMotion ? nil : CheinMotion.pop, value: phase)
        .cheinHaptic(.selection, trigger: medalTaps)
        .cheinHaptic(.selection, trigger: cardTaps)
        .cheinHaptic(.success, trigger: reloaded)
        .l16Sheet(item: $selected) { badge in
            L16BadgeDetail(badge: badge) { selected = nil }
        }
        .task(id: liveTick) { await loadLive() }
    }

    @ViewBuilder
    private var medals: some View {
        switch phase {
        case "loading":
            L16BadgeGridBones()
        case "error":
            L16BadgeWallStateBox(
                symbol: "exclamationmark.triangle",
                title: CheinCopy(zh: "勋章加载失败", en: "Couldn't load badges"),
                detail: L16Network.detail,
                actionTitle: CheinCopy(zh: "重试", en: "Retry"),
                busy: retrying
            ) { reload() }
        case "partial":
            L16BadgeWallStateBox(
                symbol: "exclamationmark.triangle",
                title: CheinCopy(zh: "部分勋章加载失败", en: "Couldn't load some badges"),
                detail: L16Network.detail,
                actionTitle: CheinCopy(zh: "重试", en: "Retry"),
                busy: retrying
            ) { reload() }
            if liveGroups?.isEmpty == false { wall }
        case "empty":
            L16SealEmpty(
                glyph: "场",
                title: CheinCopy(zh: "还没有勋章", en: "No badges yet").text(lang),
                detail: CheinCopy(zh: "第一次打卡点亮「开始在场」", en: "Your first check-in earns one").text(lang),
                action: CheinCopy(zh: "去探索", en: "Explore").text(lang)
            ) { bus.push(CheinLink.to("roam"), lang: lang) }
        case "normal":
            wall
        default:
            EmptyView()
        }
    }

    @ViewBuilder
    private var wall: some View {
            L16BadgeWallRing(lit: lit, total: all.count)
            // `.member-gtitle { margin: 22px 16px 12px }` and `.member-bgrid { gap: 16px 10px }`.
            ForEach(Array(groups.enumerated()), id: \.element.id) { groupIndex, group in
                // `.r5-sec h3` 22 pt bold, then `.g5-grid` (3 columns, 22 / 8 pt gaps) of seals.
                VStack(alignment: .leading, spacing: CheinRadius.s) {
                    Text(group.title.text(lang))
                        .font(.chein(.title2, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, CheinSpace.side)
                        .accessibilityAddTraits(.isHeader)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CheinRadius.xs), count: 3), spacing: CheinSpace.titleToContent - CheinRadius.xs / 4) {
                        ForEach(Array(group.items.enumerated()), id: \.element.id) { index, badge in
                            L16Arrive(index: start(of: groupIndex) + index) {
                                medalButton(badge, index: start(of: groupIndex) + index)
                            }
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                }
                .padding(.top, CheinSpace.side + CheinRadius.xs / 2)
            }
            Color.clear.frame(height: CheinSpace.titleToContent)
    }

    /// Stagger runs across the whole wall (`animation-delay: idx * 40ms`), not per group.
    private func start(of groupIndex: Int) -> Int {
        groups.prefix(groupIndex).reduce(0) { $0 + $1.items.count }
    }

    private func reload() {
        guard !retrying else { return }
        retrying = true
        if L16Live.data != nil, state == "normal" {
            liveTick += 1
            return
        }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            retrying = false
            reloaded += 1
            phase = "normal"
        }
    }

    /// `.g5-medal`: a 72 pt seal (gold for rare and up, dashed outline while locked), name, date or condition.
    private func medalButton(_ badge: L16Badge, index: Int) -> some View {
        Button {
            medalTaps += 1
            selected = badge
        } label: {
            VStack(spacing: CheinRadius.xs) {
                L16BadgeMedalTile(badge: badge, index: index)
                Text(badge.name.text(lang))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(badge.locked ? CheinColor.textSecondary : CheinColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Text(badge.locked ? badge.condition.text(lang) : (badge.earned?.text(lang) ?? ""))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: CheinSpace.rowHeight + CheinSpace.sectionTop + CheinRadius.xs)
            }
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .top)
            .contentShape(Rectangle())
        }
        .buttonStyle(L16BadgeMedalPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(medalLabel(badge)))
        .accessibilityHint(Text(CheinCopy(zh: "打开徽章详情", en: "Opens badge details").text(lang)))
        .accessibilityAddTraits(.isButton)
    }

    private func medalLabel(_ badge: L16Badge) -> String {
        let name = badge.name.text(lang)
        if badge.locked {
            return lang == .en ? "\(name), not lit, \(badge.condition.en)" : "\(name)，未点亮，\(badge.condition.zh)"
        }
        let date = badge.earned?.text(lang) ?? ""
        return lang == .en ? "\(name), earned \(date)" : "\(name)，\(date) 获得"
    }

    /// `.member-card` with `data-push`: the whole card is the tap target; the small pill is part of it.
    private func paneCard(_ title: CheinCopy, _ detail: CheinCopy, _ action: CheinCopy, to page: String) -> some View {
        Button {
            cardTaps += 1
            bus.push(CheinLink.to(page), lang: lang)
        } label: {
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                Text(title.text(lang))
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                if !detail.zh.isEmpty {
                    Text(detail.text(lang))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                HStack(spacing: CheinRadius.xs / 2) {
                    Text(action.text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                    Image(systemName: "chevron.right")
                        .font(.chein(.caption, weight: .semibold))
                }
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinSpace.hit - CheinRadius.xs)
                .background(CheinColor.secondaryFill, in: Capsule())
                .padding(.top, CheinRadius.xs / 2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .contentShape(CheinRadius.continuous(CheinRadius.card))
        }
        .buttonStyle(L16BadgeWallPress(scale: 0.98))
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.xs)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(detail.zh.isEmpty ? title.text(lang) : title.text(lang) + (lang == .en ? ", " : "，") + detail.text(lang)))
        .accessibilityHint(Text(action.text(lang)))
        .accessibilityAddTraits(.isButton)
    }
}

/// `.member-medal:active .m { transform: scale(.94) }` — only the tile shrinks (0.25 s spring); the name and date
/// under it stay put. The style hands the pressed flag down to the tile through the environment.
fileprivate struct L16BadgeMedalPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .environment(\.l16BadgeMedalPressed, configuration.isPressed)
    }
}

fileprivate struct L16BadgeMedalPressedKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    fileprivate var l16BadgeMedalPressed: Bool {
        get { self[L16BadgeMedalPressedKey.self] }
        set { self[L16BadgeMedalPressedKey.self] = newValue }
    }
}

fileprivate struct L16BadgeMedalTile: View {
    @Environment(\.l16BadgeMedalPressed) private var pressed
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let badge: L16Badge
    var index = 0

    var body: some View {
        L16BadgeSeal(badge: badge, rotation: [-5, 3, -2, 6][index % 4])
            .scaleEffect(pressed ? 0.94 : 1)
            .animation(reduceMotion ? nil : CheinMotion.pop, value: pressed)
    }
}

/// badge-3d · /subpackageP3/pages/badge-3d/index — a gold coin that spins on its own every 6 s, follows a
/// horizontal drag (0.8° per point) once touched, and flips 180° with the spring.
struct Badge3DPage: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @EnvironmentObject private var bus: L16Bus
    let state: String
    let name: String?
    @State private var phase: String
    @State private var angle: Double = 0
    @State private var dragStart: Double = 0
    @State private var dragging = false
    @State private var held = false
    @State private var showingBack = false
    @State private var faceTicks = 0
    /// Live badge (L16GrowthData.badgeWall, matched by the name or code the wall pushed); nil keeps the sample.
    @State private var liveBadge: L16Badge?

    init(state: String, name: String?) {
        self.state = state
        self.name = name
        _phase = State(initialValue: L16Live.data != nil && state == "normal" ? "loading" : state)
    }

    /// Live: only the server's badge; while it loads (or when the wall could not be read) the tapped name alone,
    /// never the sample's rarity or date.
    private var badge: L16Badge {
        if let liveBadge { return liveBadge }
        if L16Live.data != nil {
            let key = name ?? ""
            return L16Badge(name: L16LiveMap.same(key), glyph: L16LiveMap.mark(key), tone: .accent, earned: nil,
                            rarity: L16LiveMap.same(""), about: L16LiveMap.same(""), condition: L16LiveMap.same(""))
        }
        return L16Library.badge(named: name)
    }

    /// Live without the server's record of this badge: no rarity and no earned or 未点亮 line.
    private var liveUnknown: Bool { L16Live.data != nil && (liveBadge == nil || phase == "fallback") }

    private func loadLive() async {
        guard state == "normal", let data = L16Live.data else { return }
        guard let key = name?.trimmingCharacters(in: .whitespacesAndNewlines), !key.isEmpty else {
            phase = "missing-param"
            return
        }
        phase = "loading"
        let result = await data.badgeWall()
        guard !Task.isCancelled else { return }
        switch result {
        case .loaded(let wall):
            if let index = wall.badges.firstIndex(where: { $0.name == key || $0.code == key }) {
                liveBadge = L16LiveMap.badge(wall.badges[index], index: index)
                phase = "normal"
            } else {
                phase = "missing-param"
            }
        case .empty:
            phase = "missing-param"
        case .failed, .loading:
            // The wall could not be read: show the tapped badge by name only, as a still preview (no earned claim).
            liveBadge = L16Badge(name: L16LiveMap.same(key), glyph: L16LiveMap.mark(key), tone: .accent,
                                 earned: nil, rarity: L16LiveMap.same(""),
                                 about: L16LiveMap.same(""), condition: L16LiveMap.same(""))
            phase = "fallback"
        }
    }
    private var title: CheinCopy { CheinCopy(zh: "徽章", en: "Badges") }

    /// The badge's name, the thing this page shares; nil (no 分享) while it loads, for a link without a badge, and for
    /// a badge without a name.
    private var shareSubject: CheinCopy? {
        guard phase != "loading", phase != "missing-param" else { return nil }
        return badge.name
    }

    var body: some View {
        L16Page(title: title, trail: {
            L16ShareIconButton(subject: shareSubject)
        }) {
            if phase == "missing-param" {
                L16BadgeWallStateBox(
                    symbol: "exclamationmark.triangle",
                    title: CheinCopy(zh: "链接已失效", en: "Link expired"),
                    actionTitle: CheinCopy(zh: "返回", en: "Back")
                ) { bus.pop() }
            } else {
                stage
                info
                HStack(spacing: CheinRadius.s) {
                    CheinButton(CheinCopy(zh: "翻面", en: "Flip").text(lang), kind: .secondary) { flip() }
                    L16ShareButton(title: CheinCopy(zh: "分享", en: "Share"), subject: shareSubject)
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.titleToContent + CheinRadius.xs)
            }
        }
        .cheinHaptic(.selection, trigger: faceTicks)
        .task { await loadLive() }
    }

    /// `.r5-moment` serif name, rarity as a dot + date, the quiet drag hint.
    private var info: some View {
        VStack(spacing: CheinRadius.xs) {
            Text(badge.name.text(lang))
                .font(.cheinSerif(32, relativeTo: .largeTitle))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if !liveUnknown {
                L16DotStatus(
                    word: badge.rarity.text(lang),
                    tone: rarityDot,
                    rest: [badge.locked ? CheinCopy(zh: "未点亮", en: "Locked").text(lang) : (badge.earned?.text(lang) ?? "")]
                )
            }
            Text(status.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, CheinRadius.s)
                .contentTransition(.opacity)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, CheinSpace.side)
    }

    private var rarityDot: Color {
        switch badge.rarity.zh {
        case "稀有": CheinColor.exploreNote
        case "史诗": CheinColor.warning
        case "限定": CheinColor.accent
        default: CheinColor.textTertiary
        }
    }

    private var status: CheinCopy {
        if phase == "loading" { return CheinCopy(zh: "正在准备", en: "Preparing…") }
        if phase == "fallback" { return CheinCopy(zh: "静态预览", en: "Still preview") }
        return CheinCopy(zh: "拖动转动", en: "Drag to turn")
    }

    /// Auto-spin runs until the first touch (`.member-3d.drag .coin { animation: none }`); fallback and Reduce Motion
    /// stay still.
    private var spins: Bool {
        phase == "normal" && !dragging && !held && !reduceMotion
    }

    private static func spin(at date: Date) -> Double {
        date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 6) / 6 * 360
    }

    @ViewBuilder
    private var stage: some View {
        ZStack {
            if phase == "loading" {
                L16Spin()
            } else {
                TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: !spins)) { context in
                    L16Badge3DCoin(badge: badge, lang: lang, angle: angle + (spins ? Self.spin(at: context.date) : 0))
                }
            }
        }
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 6 - CheinRadius.s)
        .contentShape(Rectangle())
        .gesture(rotate, including: phase == "loading" ? GestureMask.subviews : GestureMask.all)
        // The turn starts away from the screen edges, so the edge swipe back stays the system's.
        .padding(.horizontal, CheinSpace.sectionTop)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(lang == .en ? "\(badge.name.en), 3D badge" : "\(badge.name.zh)，3D 徽章"))
        .accessibilityValue(Text(showingBack ? CheinCopy(zh: "背面", en: "Back").text(lang) : CheinCopy(zh: "正面", en: "Front").text(lang)))
        .accessibilityHint(Text(status.text(lang)))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: turn(by: 45)
            case .decrement: turn(by: -45)
            default: break
            }
        }
        .accessibilityAction(named: Text(CheinCopy(zh: "翻面", en: "Flip").text(lang))) { flip() }
    }

    private var rotate: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                if !dragging {
                    hold()
                    dragStart = angle
                    dragging = true
                }
                angle = dragStart + value.translation.width * 0.8
            }
            .onEnded { value in
                let raw = dragStart + value.predictedEndTranslation.width * 0.8
                let settled = (raw / 180).rounded() * 180
                let velocity = value.velocity.width * 0.8
                let motion: Animation? = reduceMotion ? nil : (velocity == 0 ? CheinMotion.pop : L16Feel.spring(response: 0.36, dampingFraction: 0.78, velocity: velocity))
                withAnimation(motion) { angle = settled }
                dragStart = settled
                dragging = false
                syncFace()
            }
    }

    /// Freezes the coin where the auto-spin left it, so the first touch never jumps.
    private func hold() {
        guard !held else { return }
        if spins { angle += Self.spin(at: Date()) }
        held = true
    }

    private func syncFace() {
        let back = L16Badge3DCoin.isBack(angle)
        if back != showingBack {
            showingBack = back
            faceTicks += 1
        }
    }

    private func turn(by degrees: Double) {
        guard phase != "loading" else { return }
        hold()
        withAnimation(reduceMotion ? nil : CheinMotion.pop) {
            angle += degrees
        }
        dragStart = angle
        syncFace()
    }

    private func flip() {
        guard phase != "loading" else {
            bus.say(CheinCopy(zh: "正在准备", en: "Preparing…"), lang: lang)
            return
        }
        turn(by: 180)
    }
}

/// The coin itself. `Animatable` so a flip interpolates the angle frame by frame and the visible face switches
/// exactly at 90° / 270°, like `backface-visibility: hidden`.
private struct L16Badge3DCoin: View, Animatable {
    let badge: L16Badge
    let lang: CheinLang
    var angle: Double

    var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }

    static func isBack(_ degrees: Double) -> Bool {
        let turn = (degrees.truncatingRemainder(dividingBy: 360) + 360).truncatingRemainder(dividingBy: 360)
        return turn > 90 && turn < 270
    }

    private var side: CGFloat { CheinSpace.rowHeight * 3 + CheinSpace.titleToContent }

    var body: some View {
        let back = Self.isBack(angle)
        let sheen = CGFloat(sin(angle * .pi / 180))
        return ZStack {
            face {
                Text(badge.glyph)
                    .font(.chein(.largeTitle, weight: .heavy))
                    .scaleEffect(2.2)
            }
            .opacity(back ? 0 : 1)
            face {
                VStack(spacing: CheinRadius.xs / 2) {
                    Text(badge.name.text(lang))
                        .font(.chein(.title3, weight: .heavy))
                    if let earned = badge.earned {
                        Text(earned.text(lang))
                            .font(.chein(.title3, weight: .heavy))
                            .monospacedDigit()
                    }
                }
                .multilineTextAlignment(.center)
                .padding(CheinSpace.titleToContent)
            }
            .rotation3DEffect(.degrees(180), axis: (x: 0, y: 1, z: 0))
            .opacity(back ? 1 : 0)
            Circle()
                .fill(LinearGradient(
                    colors: [Color.clear, CheinColor.textPrimary.opacity(0.28), Color.clear],
                    startPoint: UnitPoint(x: 0.2 + 0.5 * sheen, y: 0),
                    endPoint: UnitPoint(x: 0.8 + 0.5 * sheen, y: 1)
                ))
                .blendMode(.plusLighter)
                .allowsHitTesting(false)
        }
        .frame(width: side, height: side)
        .rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0), perspective: 0.25)
    }

    /// `.face`: `radial-gradient(circle at 35% 30%, #fff3b0, #e6b84a 45%, #a77a1c)`, inset 10px white .25 rim,
    /// inset bottom shade, `#3a2a00` ink. The highlight and shadow stops are not in CheinDesign (frozen), so lane-local.
    private func face<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        let gold = Gradient(stops: [
            .init(color: CheinColor.collectionPaper, location: 0),
            .init(color: CheinColor.d20Light, location: 0.45),
            .init(color: CheinColor.d20Gold, location: 1),
        ])
        return ZStack {
            Circle().fill(RadialGradient(
                gradient: gold,
                center: UnitPoint(x: 0.35, y: 0.3),
                startRadius: 0,
                endRadius: side * 0.81
            ))
            Circle().fill(LinearGradient(
                colors: [Color.clear, Color.clear, Color.black.opacity(0.25)],
                startPoint: .top,
                endPoint: .bottom
            ))
            Circle().strokeBorder(Color.white.opacity(0.25), lineWidth: CheinRadius.s - CheinRadius.xs / 4)
            content()
                .foregroundStyle(CheinColor.d20Ink)
        }
        .frame(width: side, height: side)
    }
}
