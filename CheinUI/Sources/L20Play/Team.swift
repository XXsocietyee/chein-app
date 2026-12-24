import CheinAssets
import CheinDesign
import SwiftUI
import CheinRoute

struct PlayLeadPage: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L20Session
    @State private var arrivedTick = 0

    /// The squad map (and 核销门票's list) starts right under the bar; only 集体结算 keeps the gap above its title.
    static func underBar(_ state: String) -> Bool { state != "settle" && state != "settled" }

    private var inlineLeadActions: Bool {
        session.state == "verify" || session.state == "settled"
    }

    @ViewBuilder var body: some View {
        PlayScreen(navTitle: session.state == "member" ? "我的队伍" : "领队台", trailing: .chat) {
            switch session.state {
            case "not-started":
                notStarted
            case "member":
                member
            case "verify":
                verify
            case "settle", "settled":
                settle
            case "broadcast":
                leader
            case "leader":
                leader
            default:
                leader
            }
            if inlineLeadActions {
                bar
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinSpace.titleToContent)
            }
        } bottom: {
            if !inlineLeadActions { bar }
        }
        .l20UnderBar(Self.underBar(session.state))
        .onAppear { _ = CheinLink.to("channel-chat") }
        .onChange(of: session.state) { _, next in
            if next == "settled" { arrivedTick += 1 }
        }
        .cheinHaptic(.success, trigger: arrivedTick)
        .overlay {
            LaneLayer(owned: [.broadcast, .releaseStops])
        }
    }

    @ViewBuilder private var bar: some View {
        switch session.state {
        case "not-started":
            FidCBusyPill(zh: "开局", haptic: .medium) {
                session.roundStarted = true
                session.report("已开局 · 第一章对全队放出")
                session.setState("leader")
            }
        case "verify":
            PButton("扫码核销") { session.open(CheinLink.to("play-scan")) }
        case "settled":
            PButton("看本局回顾") { session.open(CheinLink.to("play-recap"), state: "orient") }
        case "settle":
            DangerButton(zh: "结束并结算") { session.dialog = .endSession }
        default:
            EmptyView()
        }
    }

    private var notStarted: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            SquadMap()
            PlayCard {
                Txt("还没开局", style: .title3, weight: .bold)
                Txt("4 人里 3 人已到集合点。开局后计时开始，第一章对全队放出。", role: .secondary)
            }
            .padding(.horizontal, CheinSpace.side)
            roster
        }
    }

    private var member: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            SquadMap()
            PlayCard {
                FidBTag(zh: "第三章 · 老码头的灯", tone: .success)
                Txt("领队 老周 · 4 人同行。领队放出的站会出现在你的故事里。", role: .secondary)
            }
            .padding(.horizontal, CheinSpace.side)
            PlayCard {
                Txt("最新广播", weight: .bold)
                Txt(session.broadcastText.isEmpty ? "19:50 在老码头 3 号门集合，等齐了一起开第四章。" : session.broadcastText, role: .secondary)
                Txt("老周 · 2 分钟前", style: .caption, role: .tertiary)
            }
            .padding(.horizontal, CheinSpace.side)
            roster
        }
    }

    private var leader: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            SquadMap()
            PlayCard {
                // `.op-card`: 15 px `.op-p` 6 pt under the title, the button 10 pt below it.
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .firstTextBaseline) {
                        Txt("外滩夜行小队 · 4 人", weight: .bold)
                        Spacer(minLength: CheinSpace.side)
                        FidBTag(zh: "第三章进行中", tone: .success)
                    }
                    Txt("实线是全队的足迹，虚线是你的。林野离站 240 m。", style: .subhead, role: .secondary)
                        .lineSpacing(4)
                        .padding(.top, 6)
                    PButton("开始导航", kind: .secondary) { navigate() }
                        .padding(.top, 10)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            // .tl-grid: three equal columns, 10 pt gap.
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                tile("play.fill", session.roundStarted ? "已开局" : "开局", on: session.roundStarted) {
                    session.roundStarted = true
                    session.report("已开局")
                }
                tile("point.topleft.down.to.point.bottomright.curvepath", "解锁第四章", on: session.chapterUnlocked) {
                    session.dialog = .unlockChapter
                }
                tile("flag", "放出站点", on: false) { session.sheet = .releaseStops }
                tile("ticket", "核销门票", on: false) { session.setState("verify") }
                tile("megaphone", "广播", on: false) { session.sheet = .broadcast }
                tile("checkmark", "集体结算", on: false) { session.setState("settle") }
            }
            .padding(.horizontal, CheinSpace.side)
            PlayCard {
                ForEach(Array(Squad.people.enumerated()), id: \.element.name) { row, mate in
                    HStack(spacing: CheinSpace.cardGap) {
                        avatar(mate.name)
                        VStack(alignment: .leading, spacing: CheinSpace.cardGap / 4) {
                            Txt(mate.role.isEmpty ? mate.name : "\(mate.name) · \(mate.role)", en: mate.role.isEmpty ? L20Copy.s(mate.name).en : "\(L20Copy.s(mate.name).en) · \(L20Copy.s(mate.role).en)", weight: .semibold)
                            Txt("\(mate.status) · 门票\(mate.ticket)", en: "\(L20Copy.s(mate.status).en) · ticket \(L20Copy.s(mate.ticket).en)", style: .footnote, role: .secondary)
                        }
                        Spacer(minLength: 0)
                        Tap(action: { session.report(L20Copy.both("已提醒 \(mate.name)", "Reminded \(L20Copy.s(mate.name).en)")) }, haptic: .light) {
                            Image(systemName: "bell")
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                .background(.ultraThinMaterial, in: Circle())
                        }
                        .accessibilityLabel(Text(L20Copy.both("提醒 \(mate.name)", "Remind \(L20Copy.s(mate.name).en)").text(lang)))
                    }
                    .modifier(L20PlayLeadRule(first: row == 0))
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private var verify: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            Txt("核销门票", style: .title3, weight: .bold).padding(.horizontal, CheinSpace.side)
            Txt("扫队员的入场码，或在下面直接确认。", style: .subhead, role: .secondary).lineSpacing(4).padding(.horizontal, CheinSpace.side)
            PlayCard {
                VStack(spacing: 0) {
                    ForEach(Array(Squad.people.enumerated()), id: \.element.name) { row, mate in
                        HStack(spacing: CheinRadius.s) {
                            avatar(mate.name)
                            VStack(alignment: .leading, spacing: CheinSpace.cardGap / 4) {
                                Txt(mate.name, style: .subhead, weight: .semibold)
                                Txt("标准票 · ¥39", style: .caption, role: .secondary)
                            }
                            Spacer(minLength: 0)
                            if session.verified.contains(mate.name) {
                                Txt("已核销", style: .caption, weight: .semibold, role: .success)
                                    .padding(.horizontal, CheinSpace.cardGap / 2)
                                    .frame(minHeight: CheinSpace.side + CheinRadius.xs)
                                    .background(CheinColor.success.opacity(0.16), in: Capsule())
                                    .transition(.scale(scale: 0.8).combined(with: .opacity))
                            } else {
                                FidCBusyPill(zh: "核销", compact: true, busy: false, haptic: .light) {
                                    withAnimation(CheinMotion.pop) { _ = session.verified.insert(mate.name) }
                                    session.report(L20Copy.both("已核销 \(mate.name)", "\(L20Copy.s(mate.name).en) is redeemed"), haptic: .success)
                                }
                                .transition(.scale(scale: 0.8).combined(with: .opacity))
                            }
                        }
                        .frame(minHeight: CheinHit.minimum)
                        .modifier(L20PlayLeadRule(first: row == 0))
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private var settle: some View {
        let done = session.state == "settled"
        return VStack(alignment: .leading, spacing: done ? CheinRadius.s : CheinSpace.cardGap) {
            Txt(done ? "已集体结算" : "集体结算", style: .title3, weight: .bold).padding(.horizontal, CheinSpace.side)
                .id(done)
                .transition(.opacity)
            Txt(done ? "奖励已发到每个人的漫游护照。" : "结束这一局，按全队进度给每人发奖励。没走完的人会按完成的站数结算。", style: done ? .subhead : .body, role: .secondary)
                .lineSpacing(done ? 4 : 0)
                .padding(.horizontal, CheinSpace.side)
            PlayCard {
                VStack(spacing: done ? 0 : CheinSpace.cardGap) {
                    summaryRow(done: done, key: "全队用时", value: "1:42:05")
                    summaryRow(done: done, key: "完成站数", value: "11 / 12")
                    summaryRow(done: done, key: "每人奖励", value: "5 枚城瘾 · 120 城币")
                    summaryRow(done: done, key: "未完成", value: "林野 · 差 1 站")
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
        .padding(.top, done ? -CheinSpace.cardGap : 0)
    }

    @ViewBuilder private func summaryRow(done: Bool, key: String, value: String) -> some View {
        if done {
            HStack(alignment: .firstTextBaseline, spacing: CheinRadius.s) {
                Txt(key, style: .subhead, role: .secondary)
                Txt(value, style: .subhead, weight: .semibold, align: .trailing)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .padding(.vertical, CheinRadius.xs)
            .frame(minHeight: 38)
        } else {
            KV(key: key, value: value)
        }
    }

    private var roster: some View {
        PlayCard {
            ForEach(Array(Squad.people.enumerated()), id: \.element.name) { row, mate in
                HStack(spacing: CheinSpace.cardGap) {
                    avatar(mate.name)
                    VStack(alignment: .leading, spacing: CheinSpace.cardGap / 4) {
                        Txt(mate.role.isEmpty ? mate.name : "\(mate.name) · \(mate.role)", en: mate.role.isEmpty ? L20Copy.s(mate.name).en : "\(L20Copy.s(mate.name).en) · \(L20Copy.s(mate.role).en)", weight: .semibold)
                        Txt(mate.status, style: .footnote, role: .secondary)
                    }
                    Spacer(minLength: 0)
                    if session.state == "not-started" {
                        FidBTag(zh: mate.here ? "已到" : "路上", tone: mate.here ? .success : .warning)
                    }
                }
                .modifier(L20PlayLeadRule(first: row == 0))
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func avatar(_ name: String) -> some View {
        CheinPicture(L20PlayFace.path(name))
            .frame(width: 36, height: 36)
            .clipShape(Circle())
            .accessibilityHidden(true)
    }

    /// Prototype `tn-open` with tn=team: play-nav belongs to L19; a build that cannot open it reports instead.
    private func navigate() {
        if CheinRoute.canOpen("play-nav") {
            session.open("play-nav", state: "navigating", params: ["tn": "team"])
        } else {
            session.report("已在地图打开步行导航")
        }
    }

    private func tile(_ system: String, _ title: String, on: Bool, action: @escaping () -> Void) -> some View {
        FidCTile(action: action) {
            VStack(spacing: CheinSpace.cardGap / 2) {
                Image(systemName: system)
                    .font(.chein(.title3, weight: .semibold))
                Txt(title, style: .footnote, weight: .semibold, role: on ? .success : .primary, align: .center)
            }
            .foregroundStyle(on ? CheinColor.success : CheinColor.textPrimary)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
            .padding(.vertical, CheinRadius.s)
            .padding(.horizontal, CheinRadius.xs)
            .background(on ? CheinColor.success.opacity(0.16) : CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            .overlay {
                CheinRadius.continuous(CheinRadius.m)
                    .stroke(CheinColor.textPrimary.opacity(0.08), lineWidth: 0.5)
            }
            .animation(CheinMotion.pop, value: on)
        }
        .accessibilityLabel(Text(L20Copy.s(title).text(lang)))
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// `.tl-list .r + .r`: 10pt row padding with a hairline between rows.
fileprivate struct L20PlayLeadRule: ViewModifier {
    let first: Bool

    func body(content: Content) -> some View {
        content
            .padding(.vertical, CheinRadius.xs + 2)
            .overlay(alignment: .top) {
                if !first {
                    Rectangle()
                        .fill(CheinColor.textPrimary.opacity(0.08))
                        .frame(height: 0.5)
                }
            }
    }
}

/// `.tl-grid button:active { transform: scale(.95) }` with the prototype spring.
fileprivate struct FidCTile<Label: View>: View {
    let action: () -> Void
    @ViewBuilder var label: () -> Label
    @State private var taps = 0

    @ViewBuilder var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            label()
        }
        .buttonStyle(FidCPressStyle(scale: 0.95))
        .cheinHaptic(.medium, trigger: taps)
    }
}

private struct SquadMap: View {
    @Environment(\.cheinLang) private var lang
    private let spots: [(String, CGFloat, CGFloat)] = [
        ("老周", 0.58, 0.44),
        ("阿柚", 0.46, 0.58),
        ("林野", 0.36, 0.70),
        ("探索者", 0.52, 0.52)
    ]

    @ViewBuilder var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            ZStack {
                CheinColor.surface
                CheinPicture("gameplay/map-9914601-dark.jpg")
                    .frame(width: w, height: h)
                trail(w, h)
                VStack(spacing: 0) {
                    LinearGradient(colors: [CheinColor.ground.opacity(0.45), .clear], startPoint: .top, endPoint: .bottom)
                        .frame(height: h * 0.3)
                    Spacer(minLength: 0)
                    LinearGradient(colors: [.clear, CheinColor.ground], startPoint: .top, endPoint: .bottom)
                        .frame(height: h * 0.3)
                }
                .allowsHitTesting(false)
                ForEach(spots, id: \.0) { name, x, y in
                    VStack(spacing: 2) {
                        CheinPicture(L20PlayFace.path(name))
                            .frame(width: CheinSpace.sectionTop, height: CheinSpace.sectionTop)
                            .clipShape(Circle())
                            .overlay { Circle().stroke(Self.ink(name), lineWidth: 2) }
                        Text(L20Copy.s(name).text(lang))
                            .font(.chein(.caption, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, 6)
                            .background(CheinColor.ground.opacity(0.6), in: Capsule())
                    }
                    .position(x: x * w, y: y * h)
                }
            }
        }
        .frame(height: 280)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(label))
    }

    private var label: String {
        let people = Squad.people.map { mate in
            lang == .en ? "\(L20Copy.s(mate.name).en) \(L20Copy.s(mate.status).en)" : "\(mate.name) \(mate.status)"
        }.joined(separator: lang == .en ? ", " : "，")
        let title = L20Copy.s("队伍足迹地图").text(lang)
        let mark = lang == .en ? ": " : "："
        return "\(title)\(mark)\(people)"
    }

    private func trail(_ w: CGFloat, _ h: CGFloat) -> some View {
        ZStack {
            Path { path in
                path.move(to: pt(18, 88, w, h))
                path.addCurve(to: pt(36, 70, w, h), control1: pt(28, 76, w, h), control2: pt(30, 70, w, h))
                path.addCurve(to: pt(46, 58, w, h), control1: pt(42, 70, w, h), control2: pt(44, 60, w, h))
                path.addCurve(to: pt(58, 44, w, h), control1: pt(48, 56, w, h), control2: pt(54, 48, w, h))
            }
            // Team trail: solid. Both lines are white in the neutral palette, so the dash tells them apart.
            .stroke(CheinColor.warning, style: StrokeStyle(lineWidth: 2, lineCap: .round))
            Path { path in
                path.move(to: pt(20, 90, w, h))
                path.addCurve(to: pt(52, 52, w, h), control1: pt(30, 80, w, h), control2: pt(40, 66, w, h))
            }
            // Own trail: dashed.
            .stroke(CheinColor.success, style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [6, 4]))
        }
        .allowsHitTesting(false)
    }

    private func pt(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGPoint {
        CGPoint(x: x / 100 * w, y: y / 100 * h)
    }

    static func ink(_ name: String) -> Color {
        switch name {
        case "老周": CheinColor.warning
        case "林野": CheinColor.textSecondary
        default: CheinColor.textPrimary
        }
    }
}

struct BroadcastSheet: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.laneNav) private var laneNav
    @EnvironmentObject private var session: L20Session
    private let presets = ["集合了，快到老码头", "下一章开了", "注意安全，靠右走", "十分钟后结束"]

    @ViewBuilder var body: some View {
        LaneSheetCard(title: "广播给全队", complete: !session.broadcastText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, missing: "先写下要广播的内容", onConfirm: {
            laneClose(session, laneNav)
            session.report("已广播 · 4 人收到", haptic: .success)
        }) {
            Flow {
                ForEach(presets, id: \.self) { line in
                    CheinChip(L20Copy.s(line).text(lang), isOn: session.broadcastText == line) {
                        session.broadcastText = line
                    }
                }
            }
            Txt("内容", style: .footnote, weight: .semibold, role: .secondary)
            NoteField(prompt: "例如：19:50 在老码头 3 号门集合", text: $session.broadcastText, minHeight: CheinSpace.fieldHeight * 2)
            PButton("发送广播", enabled: !session.broadcastText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, reason: "先写下要广播的内容", haptic: .light) {
                laneClose(session, laneNav)
                session.report("已广播 · 4 人收到", haptic: .success)
            }
        }
        .accessibilityAction(named: Text(L20Copy.both("发送广播", "Send the broadcast").text(lang))) {
            let text = session.broadcastText.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else { session.report("先写下要广播的内容"); return }
            laneClose(session, laneNav)
            session.report("已广播 · 4 人收到", haptic: .success)
        }
    }
}

struct ReleaseSheet: View {
    @EnvironmentObject private var session: L20Session

    @ViewBuilder var body: some View {
        LaneSheetCard(title: "放出站点") {
            ForEach(Array(Squad.stops.enumerated()), id: \.offset) { index, name in
                let open = session.released.contains(index)
                FidCReleaseRow(index: index, name: name, open: open) { next in
                    if next {
                        session.released.insert(index)
                        session.report(L20Copy.both("已放出 \(name)", "\(L20Copy.s(name).en) is released"))
                    } else {
                        session.released.remove(index)
                        session.report(L20Copy.both("已收回 \(name)", "\(L20Copy.s(name).en) is held back"))
                    }
                }
            }
        }
    }
}

/// `ui.cell({ toggle })` — a native switch row, the whole row toggles.
fileprivate struct FidCReleaseRow: View {
    @Environment(\.cheinLang) private var lang
    let index: Int
    let name: String
    let open: Bool
    let change: (Bool) -> Void

    @ViewBuilder var body: some View {
        Toggle(isOn: Binding(get: { open }, set: { change($0) })) {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap / 4) {
                Txt("第 \(index + 1) 站 · \(name)", en: "Stop \(index + 1) · \(L20Copy.s(name).en)", weight: .semibold)
                Txt(open ? "已放出" : "未放出 · 队员看不到", style: .footnote, role: .secondary)
                    .contentTransition(.opacity)
            }
        }
        .toggleStyle(CheinToggleStyle())
        .frame(minHeight: CheinSpace.rowHeight)
        .animation(CheinMotion.glass, value: open)
        .cheinHaptic(.selection, trigger: open)
    }
}

private struct SensorSealKey: EnvironmentKey {
    static let defaultValue: ((String) -> Void)? = nil
}

private extension EnvironmentValues {
    var sensorSeal: ((String) -> Void)? {
        get { self[SensorSealKey.self] }
        set { self[SensorSealKey.self] = newValue }
    }
}

private func finishKit(_ session: L20Session, seal: ((String) -> Void)?, title: String, id: String) {
    session.sensorDone.insert(id)
    if let seal {
        seal(title)
    } else {
        session.setState("done")
    }
}

struct PlaySensorPage: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @EnvironmentObject private var session: L20Session
    @Environment(\.cheinSessionPage) private var sessionPage
    private var hosted: Bool { sessionPage != nil }
    private var state: String {
        L20Play.sensorState(session.state, hosted: hosted, completed: !session.sensorDone.isEmpty)
    }
    @State private var sealTitle: String?
    @State private var kitWin = 0
    @State private var thump: CGFloat = 0
    @State private var chip: Int?

    @ViewBuilder var body: some View {
        ZStack(alignment: .topLeading) {
            sensor
                .offset(y: thump)
            if let sealTitle {
                FidCSealCeremony(glyph: "感", title: sealTitle, sub: "体感小游戏 · 完成", onImpact: {
                    withAnimation(CheinMotion.press) { thump = 3 }
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 80_000_000)
                        withAnimation(CheinMotion.pop) { thump = 0 }
                    }
                }, done: {
                    self.sealTitle = nil
                    withAnimation(CheinMotion.pop) { chip = FidCPassport.count }
                    if session.pageID == "play-sensor" { session.setState("done") }
                })
                .transition(.opacity)
                .zIndex(2)
            }
            if let chip {
                FidCPassportChip(count: chip)
                    .padding(.leading, CheinSpace.side)
                    .padding(.top, CheinSpace.rowHeight + CheinSpace.sectionTop)
                    .transition(.offset(y: 6).combined(with: .scale(scale: 0.9)).combined(with: .opacity))
                    .zIndex(3)
                    .task(id: chip) {
                        try? await Task.sleep(nanoseconds: 1_500_000_000)
                        if Task.isCancelled { return }
                        withAnimation(CheinMotion.glass) { self.chip = nil }
                    }
            }
        }
        .environment(\.sensorSeal) { title in
            kitWin += 1
            if hosted {
                session.setState("done")
            } else {
                withAnimation(CheinMotion.glass) { sealTitle = title }
            }
        }
        .cheinHaptic(.success, trigger: kitWin)
    }

    private var sensor: some View {
        PlayScreen(navTitle: nav) {
            if hosted && state != "list" && state != "done" {
                Txt("本地练习 · 手动操作", en: "Local practice · Manual controls", style: .footnote, role: .secondary)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.bottom, CheinSpace.cardGap)
            }
            Group {
                switch state {
                case "list": list
                case "done": done
                case "denied":
                    // State-gap lane (play): Motion & Fitness access is off — one forward action to the manual controls.
                    StateBox(system: "lock", title: "动作与健身权限未开启", detail: "可去设置开启，或改用手动操作", action: "改用手动操作") {
                        session.setState("list")
                    }
                case "compass": CompassTask()
                case "shake": ShakeTask()
                case "quiet": QuietTask()
                case "steps": StepsTask()
                case "facedown": FacedownTask()
                case "tilt": TiltTask()
                default: list
                }
            }
            .padding(.top, state == "done" || state == "quiet" ? 0 : -CheinSpace.cardGap)
        }
    }

    private var nav: String {
        if state == "list" || state == "denied" { return "体感小游戏" }
        return Sensors.kits.first { $0.id == state }?.title ?? "完成"
    }

    private var list: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            if hosted {
                Txt("练习模式，无需传感器权限，成绩不保存。", en: "Practice mode. No sensor access needed. Results aren't saved.", role: .secondary)
                    .padding(.horizontal, CheinSpace.side)
            } else {
                Txt("用手机解题：方向、晃动、声音、步数", role: .secondary)
                    .padding(.horizontal, CheinSpace.side)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CheinRadius.s), count: typeSize.isAccessibilitySize ? 1 : 2), spacing: CheinRadius.s) {
                ForEach(Sensors.kits, id: \.id) { kit in
                    Tap(action: { session.setState(kit.id) }, haptic: .selection) {
                        VStack(alignment: .leading, spacing: CheinRadius.s / 2) {
                            Spacer(minLength: 0)
                            // `.sk-kits button`: 600 15 px title, 400 12 px detail.
                            Txt(kit.title, style: .subhead, weight: .semibold)
                            Txt(kit.detail, style: .caption, role: .secondary)
                            if session.sensorDone.contains(kit.id) {
                                Txt("✓ 已完成", en: "✓ Completed", style: .caption, weight: .semibold, role: .success)
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: 96 - 28, alignment: .bottomLeading)
                        .padding(14)
                        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                        .overlay {
                            CheinRadius.continuous(CheinRadius.m)
                                .stroke(CheinColor.textPrimary.opacity(0.08), lineWidth: 0.5)
                        }
                        .animation(CheinMotion.pop, value: session.sensorDone.contains(kit.id))
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private var done: some View {
        VStack(spacing: CheinRadius.s) {
            FidCDoneMark()
            Txt("这一关过了", en: "This level is cleared", style: .title3, weight: .bold, align: .center)
            if hosted {
                Txt("本次练习已完成，不计入漫游护照。", en: "Practice complete. No passport stamp was issued.", style: .subhead, role: .secondary, align: .center)
            } else {
                Txt("线索已放进本局线索。", en: "The clue was added to this round's clues.", style: .subhead, role: .secondary, align: .center)
            }
            VStack(spacing: 10) {
                PButton("再玩一个") { session.setState("list") }
                if hosted {
                    PButton("我的参与", en: "My activities", kind: .secondary) { session.open("participation-list") }
                } else {
                    PButton("回到故事", kind: .secondary) { session.open(CheinLink.to("play-session"), state: "story", outcome: "已打开故事") }
                }
            }
            .padding(.top, 44)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, typeSize.isAccessibilitySize ? 0 : 44)
    }
}

/// The done screen's ✓ lands with the prototype's spring instead of appearing.
fileprivate struct FidCDoneMark: View {
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var shown = false

    @ViewBuilder var body: some View {
        Text("✓")
            .font(.chein(.largeTitle, weight: .bold))
            .scaleEffect(shown ? 1.8 : (reduce ? 1.8 : 0.6))
            .opacity(shown ? 1 : 0)
            .foregroundStyle(CheinColor.textPrimary)
            .frame(minWidth: CheinSpace.rowHeight, minHeight: CheinSpace.rowHeight + CheinSpace.side)
            .accessibilityHidden(true)
            .onAppear { withAnimation(CheinMotion.pop) { shown = true } }
    }
}

struct CompassTask: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.sensorSeal) private var sensorSeal
    @EnvironmentObject private var session: L20Session
    @State private var heading = 130
    @State private var dragBase: Int?
    @State private var aligned = 0

    private var head: Int { ((360 - heading) % 360 + 360) % 360 }
    private var off: Int { abs(((head + 540) % 360) - 180) }

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            brief("指南针", "转到正北，找到钟楼的方向")
            ZStack {
                dial
                    .rotationEffect(.degrees(Double(heading)))
                    .animation(dragBase == nil ? CheinMotion.pop : nil, value: heading)
                VStack(spacing: 0) {
                    Rectangle().fill(CheinColor.textPrimary)
                    Rectangle().fill(CheinColor.textTertiary)
                }
                .frame(width: 6, height: CheinSpace.rowHeight * 3 + CheinSpace.side)
                .clipShape(Capsule())
                .allowsHitTesting(false)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 330)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 4)
                    .onChanged { value in
                        let base = dragBase ?? heading
                        if dragBase == nil { dragBase = heading }
                        heading = base + Int(value.translation.width / 2)
                    }
                    .onEnded { _ in dragBase = nil }
            )
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(L20Copy.both("当前朝向", "Current heading").text(lang)))
            .accessibilityValue(Text("\(head)°"))
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: heading -= 30
                case .decrement: heading += 30
                @unknown default: break
                }
            }
            .cheinHaptic(.medium, trigger: aligned)
            Txt(
                off < 10 ? "朝向正北 · 对准钟楼了" : "朝向 \(head)° · 离目标还差 \(off)°",
                en: off < 10 ? nil : "Heading \(head)° · \(off)° off target"
            )
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .accessibilityAddTraits(.updatesFrequently)
            HStack(spacing: CheinRadius.s) {
                PButton("向左转", kind: .secondary, haptic: .selection) { heading -= 30 }
                PButton("向右转", kind: .secondary, haptic: .selection) { heading += 30 }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .task(id: "\(heading)-\(dragBase == nil)") {
            guard off < 10, dragBase == nil else { return }
            aligned += 1
            try? await Task.sleep(nanoseconds: 500_000_000)
            if Task.isCancelled { return }
            finishKit(session, seal: sensorSeal, title: "找到钟楼的方向", id: "compass")
        }
    }

    private var dial: some View {
        let rose = [("北", "N"), ("东", "E"), ("南", "S"), ("西", "W")]
        let radius = CheinSpace.rowHeight * 2
        return ZStack {
            Circle()
                .fill(RadialGradient(colors: [CheinColor.surface, CheinColor.ground], center: .center, startRadius: radius * 0.55, endRadius: radius))
                .shadow(color: Color.black.opacity(0.5), radius: 25, y: 20)
            Circle().strokeBorder(CheinColor.textPrimary.opacity(0.12), lineWidth: 2)
            ForEach(Array(rose.enumerated()), id: \.offset) { index, pair in
                Text(L20Copy.both(pair.0, pair.1).text(lang))
                    .font(.chein(.footnote, weight: .bold))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize()
                    .rotationEffect(.degrees(-Double(index) * 90))
                    .offset(y: -radius + CheinSpace.sectionTop)
                    .rotationEffect(.degrees(Double(index) * 90))
            }
            Txt("钟楼", style: .caption, weight: .bold, role: .success)
                .offset(y: radius - CheinSpace.sectionTop)
        }
        .frame(width: radius * 2, height: radius * 2)
    }
}

struct ShakeTask: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.sensorSeal) private var sensorSeal
    @EnvironmentObject private var session: L20Session
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var power = 0
    @State private var shakes = 0

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            brief("摇一摇", "用力摇，把信从瓶里摇出来")
            Circle()
                .fill(RadialGradient(colors: [.white, CheinColor.textTertiary, CheinPaper.seal], center: UnitPoint(x: 0.35, y: 0.3), startRadius: 0, endRadius: 112))
                .frame(width: CheinSpace.rowHeight * 2 - 4, height: CheinSpace.rowHeight * 2 - 4)
                .shadow(color: CheinColor.textPrimary.opacity(0.12), radius: CheinSpace.side + 4, y: CheinSpace.side + 4)
                .phaseAnimator(reduce ? [FidCShake.rest] : FidCShake.allCases, trigger: shakes) { ball, phase in
                    ball
                        .offset(x: phase.x, y: phase.y)
                        .rotationEffect(.degrees(phase.turn))
                } animation: { _ in
                    CheinMotion.press
                }
                .frame(maxWidth: .infinity, minHeight: 330)
                .accessibilityHidden(true)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(CheinColor.secondaryFill)
                    Capsule()
                        .fill(LinearGradient(colors: [CheinColor.success, CheinColor.warning, CheinColor.textTertiary], startPoint: .leading, endPoint: .trailing))
                        .frame(width: geo.size.width * CGFloat(power) / 100)
                        .animation(CheinMotion.glass, value: power)
                }
            }
            .frame(height: 14)
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(L20Copy.s("摇晃进度").text(lang)))
            .accessibilityValue(Text("\(power)"))
            PButton("摇（连点）", haptic: .light) {
                power = min(100, power + 14)
                shakes += 1
                if power >= 100 {
                    finishKit(session, seal: sensorSeal, title: "信摇出来了", id: "shake")
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }
}

struct QuietTask: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.cheinLang) private var lang
    @Environment(\.sensorSeal) private var sensorSeal
    @EnvironmentObject private var session: L20Session
    @State private var left = 10
    @State private var holding = false
    @State private var noisy = false

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            PlayCard {
                VStack(alignment: .leading, spacing: 6) {
                    Txt("静默", weight: .bold)
                    Txt("保持安静 10 秒，听见老码头的钟", style: .subhead, role: .secondary)
                        .lineSpacing(4)
                }
            }
            TimelineView(.periodic(from: .now, by: 0.16)) { context in
                let tick = Int(context.date.timeIntervalSinceReferenceDate / 0.16)
                HStack(alignment: .bottom, spacing: 5) {
                    ForEach(0..<16, id: \.self) { index in
                        Capsule()
                            .fill(CheinColor.textSecondary)
                            .frame(width: 10, height: wave(tick, index))
                    }
                }
                .frame(height: 140, alignment: .bottom)
                .frame(maxWidth: .infinity)
                .frame(height: typeSize.isAccessibilitySize ? 140 : 330)
            }
            .accessibilityHidden(true)
            Txt(noteZh, en: noteEn)
                .padding(CheinSpace.side)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            Text(L20Copy.s("按住保持安静").text(lang))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.primaryText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                .background(CheinColor.primaryFill, in: Capsule())
                .scaleEffect(holding ? 0.98 : 1)
                .animation(CheinMotion.press, value: holding)
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { _ in
                            if !holding {
                                holding = true
                                noisy = false
                                left = 10
                            }
                        }
                        .onEnded { _ in
                            if left > 0 {
                                holding = false
                                left = 10
                                noisy = true
                            }
                        }
                )
                .accessibilityLabel(Text(L20Copy.s("按住保持安静").text(lang)))
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, -CheinSpace.cardGap)
        .task(id: holding) {
            guard holding else { return }
            var n = 10
            while n > 0 {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                if Task.isCancelled || !holding { return }
                n -= 1
                left = n
            }
            finishKit(session, seal: sensorSeal, title: "听见了钟声", id: "quiet")
        }
    }

    private var noteZh: String { noisy ? "有声音，重新开始 · 10" : "保持安静 · \(left)" }
    private var noteEn: String { noisy ? L20Copy.s("有声音，重新开始 · 10").en : "Stay quiet · \(left)" }

    private func wave(_ tick: Int, _ index: Int) -> CGFloat {
        var x = UInt64(bitPattern: Int64(tick &* 16 &+ index &+ 1))
        x = x &* 6364136223846793005 &+ 1
        let unit = CGFloat(x % 1000) / 1000
        let loud = CheinSpace.rowHeight + CheinSpace.sectionTop + CheinSpace.side
        return holding ? 6 + unit * 10 : 20 + unit * loud
    }
}

struct StepsTask: View {
    @Environment(\.sensorSeal) private var sensorSeal
    @EnvironmentObject private var session: L20Session
    @State private var count = 0
    @State private var shown: Double = 0

    @ViewBuilder var body: some View {
        let reading = Int(shown.rounded())
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            brief("数步数", "沿河走 120 步")
            VStack(spacing: CheinRadius.s / 2) {
                FidCCount(value: shown)
                    .accessibilityLabel(Text("\(reading)"))
                    .accessibilityAddTraits(.updatesFrequently)
                Txt("/ 120 步", role: .secondary, align: .center)
            }
            .frame(maxWidth: .infinity, minHeight: 330)
            PButton("走几步（模拟）", haptic: .light) {
                let next = min(120, count + 24)
                count = next
                withAnimation(CheinMotion.push) { shown = Double(next) }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .task(id: count) {
            guard count >= 120 else { return }
            try? await Task.sleep(nanoseconds: 600_000_000)
            if Task.isCancelled { return }
            finishKit(session, seal: sensorSeal, title: "沿河走完 120 步", id: "steps")
        }
    }
}

struct FacedownTask: View {
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.sensorSeal) private var sensorSeal
    @EnvironmentObject private var session: L20Session
    @State private var down = false
    @State private var left = 15
    @State private var arrived = false

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            brief("扣下手机", "把手机扣在桌上 15 秒，像在等一封信")
            RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous)
                .strokeBorder(CheinColor.textPrimary.opacity(0.7), lineWidth: 3)
                .background(CheinColor.textPrimary.opacity(down ? 0.06 : 0), in: CheinRadius.continuous(CheinRadius.card))
                .frame(width: 120, height: 220)
                .overlay {
                    Image(systemName: "iphone")
                        .font(.chein(.largeTitle))
                        .foregroundStyle(CheinColor.textPrimary)
                }
                .frame(maxWidth: .infinity, minHeight: 330)
                .rotation3DEffect(.degrees(down ? 180 : 0), axis: (x: 1, y: 0, z: 0))
                .animation(CheinMotion.push, value: down)
            Txt(arrived ? "信到了" : (down ? "等信中 · \(left)" : "把手机扣下 · 15 秒"), en: arrived ? nil : (down ? "Waiting on the letter · \(left)" : nil))
                .padding(CheinSpace.side)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            PButton("扣下手机（模拟）", enabled: !down, haptic: .medium) { down = true }
        }
        .padding(.horizontal, CheinSpace.side)
        .task(id: down) {
            guard down else { return }
            var n = 15
            let step: UInt64 = reduce ? 200_000_000 : 600_000_000
            while n > 10 {
                try? await Task.sleep(nanoseconds: step)
                if Task.isCancelled { return }
                n -= 1
                left = n
                if n <= 10 {
                    arrived = true
                    finishKit(session, seal: sensorSeal, title: "等到一封信", id: "facedown")
                    return
                }
            }
        }
    }
}

struct TiltTask: View {
    @Environment(\.sensorSeal) private var sensorSeal
    @EnvironmentObject private var session: L20Session
    @State private var flipped = false

    @ViewBuilder var body: some View {
        let width: CGFloat = 200
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            brief("翻转卡片", "把手机翻过来，看卡的背面")
            ZStack {
                CheinPicture("fe-night.jpg")
                    .opacity(flipped ? 0 : 1)
                Text("印")
                    .font(.chein(.largeTitle, weight: .bold))
                    .foregroundStyle(CheinColor.primaryFill)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(CheinPaper.seal)
                    .rotation3DEffect(.degrees(180), axis: (x: 0, y: 1, z: 0))
                    .opacity(flipped ? 1 : 0)
            }
            .frame(width: width, height: width * 1.4)
            .clipShape(CheinRadius.continuous(CheinRadius.card))
            .rotation3DEffect(.degrees(flipped ? 180 : 0), axis: (x: 0, y: 1, z: 0))
            .animation(CheinMotion.push, value: flipped)
            .frame(maxWidth: .infinity, minHeight: 330)
            PButton("翻转手机（模拟）", enabled: !flipped, haptic: .medium) { flipped = true }
        }
        .padding(.horizontal, CheinSpace.side)
        .task(id: flipped) {
            guard flipped else { return }
            try? await Task.sleep(nanoseconds: 900_000_000)
            if Task.isCancelled { return }
            finishKit(session, seal: sensorSeal, title: "看见卡的背面", id: "tilt")
        }
    }
}

/// `@keyframes skShake` — 0 → (-14, 4, -8°) → (14, -4, 8°) → rest.
fileprivate enum FidCShake: CaseIterable {
    case rest, left, right

    var x: CGFloat {
        switch self {
        case .rest: return 0
        case .left: return -14
        case .right: return 14
        }
    }

    var y: CGFloat {
        switch self {
        case .rest: return 0
        case .left: return 4
        case .right: return -4
        }
    }

    var turn: Double {
        switch self {
        case .rest: return 0
        case .left: return -8
        case .right: return 8
        }
    }
}

private func brief(_ title: String, _ detail: String) -> some View {
    PlayCard {
        VStack(alignment: .leading, spacing: 6) {
            Txt(title, weight: .bold)
            Txt(detail, style: .subhead, role: .secondary)
                .lineSpacing(4)
        }
    }
}

/// Team member faces from the prototype fixture (`opt-play-team.js` TEAM[].a).
enum L20PlayFace {
    static func path(_ name: String) -> String {
        switch name {
        case "老周": return "member/memoji-3.webp"
        case "阿柚": return "member/memoji-2.webp"
        case "林野": return "member/memoji-1.webp"
        default: return "avatar.jpg"
        }
    }
}
