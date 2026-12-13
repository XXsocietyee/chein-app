import SwiftUI
import CheinDesign

struct L05RankBoard: View {
    @Environment(\.l05) private var l05
    @Environment(\.cheinLang) private var lang
    @State private var tab = 0

    private var team: Bool { tab == 1 }

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L05FillTabs(
                titles: [CheinCopy(zh: "全体", en: "Everyone"), CheinCopy(zh: "队内", en: "In team")],
                index: $tab
            )
            if L05Roster.people.isEmpty {
                L05Status(
                    symbol: "medal",
                    title: CheinCopy(zh: "榜单还没有人", en: "Nobody on the leaderboard yet"),
                    detail: CheinCopy(zh: "完成这一局就能上榜", en: "Finish this round to make the leaderboard")
                )
            } else if team {
                L05Group {
                    ForEach(Array(L05Roster.people.prefix(3).enumerated()), id: \.offset) { index, person in
                        personRow(person, place: index + 1, subtitle: CheinCopy(zh: "外滩夜行小队", en: "Bund Night Walk crew"))
                    }
                }
                .padding(.horizontal, -CheinSpace.side)
            } else {
                podium
                L05Group {
                    ForEach(Array(L05Roster.people.dropFirst(3).enumerated()), id: \.offset) { index, person in
                        personRow(person, place: index + 4, subtitle: nil)
                    }
                }
                .padding(.horizontal, -CheinSpace.side)
                meRow
            }
        }
    }

    private var podium: some View {
        HStack(alignment: .bottom, spacing: CheinRadius.xs) {
            podiumColumn(L05Roster.second, place: "2", height: CheinSpace.rowHeight + CheinRadius.xs, tone: CheinColor.textSecondary)
            podiumColumn(L05Roster.first, place: "1", height: CheinSpace.rowHeight + CheinSpace.titleToContent + CheinSpace.side, tone: CheinColor.warning)
            podiumColumn(L05Roster.third, place: "3", height: CheinSpace.fieldHeight, tone: CheinColor.destructive)
        }
    }

    private func podiumColumn(_ person: L05Person, place: String, height: CGFloat, tone: Color) -> some View {
        VStack(spacing: CheinRadius.xs) {
            avatar(person, size: place == "1" ? CheinSpace.rowHeight : CheinSpace.cta)
            L05Text(copy: person.name, style: .footnote, weight: .semibold, align: .center)
            L05Text(copy: CheinCopy(zh: "\(person.score) 分", en: "\(person.score) pts"), style: .caption, color: CheinColor.textSecondary, align: .center)
            Text(place)
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(maxWidth: .infinity)
                .frame(height: height)
                .background(tone.opacity(0.35), in: CheinRadius.continuous(CheinRadius.s))
        }
        .frame(maxWidth: .infinity)
    }

    private func personRow(_ person: L05Person, place: Int, subtitle: CheinCopy?) -> some View {
        L05HitButton { l05.open(CheinLink.to("friend-profile")) } label: {
            HStack(spacing: CheinRadius.s) {
                Text("\(place)")
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.textTertiary)
                    .frame(width: CheinSpace.titleToContent, alignment: .leading)
                avatar(person, size: CheinSpace.hit)
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    L05Text(copy: person.name, style: .body, weight: .medium)
                    if let subtitle {
                        L05Text(copy: subtitle, style: .subhead, color: CheinColor.textTertiary)
                    }
                }
                Spacer(minLength: CheinRadius.xs)
                Text("\(person.score)")
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
        }
    }

    private var meRow: some View {
        HStack(spacing: CheinRadius.s) {
            Text("3")
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinSpace.titleToContent)
            avatar(L05Roster.third, size: CheinSpace.hit)
            HStack(spacing: CheinRadius.xs) {
                L05Text(copy: L05Roster.third.name, style: .body, weight: .medium)
                Text(CheinCopy(zh: "我", en: "Me").text(lang))
                    .font(.chein(.caption, weight: .bold))
                    .foregroundStyle(CheinColor.primaryText)
                    .padding(.horizontal, CheinRadius.xs)
                    .padding(.vertical, CheinRadius.xs)
                    .background(CheinColor.warning, in: Capsule())
            }
            Spacer(minLength: CheinRadius.xs)
            Text("905")
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(CheinColor.warning)
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
        .background(CheinColor.textPrimary.opacity(0.08), in: CheinRadius.continuous(CheinRadius.s))
    }

    private func avatar(_ person: L05Person, size: CGFloat) -> some View {
        Text(String(person.name.zh.prefix(1)))
            .font(.chein(.body, weight: .bold))
            .foregroundStyle(CheinColor.primaryText)
            .frame(width: size, height: size)
            .background(CheinColor.primaryFill, in: Circle())
    }
}

struct JourneyReportPage: View {
    @Binding var state: String
    @Environment(\.l05) private var l05
    @Environment(\.cheinLang) private var lang
    @State private var covers: [L05Cover] = []
    @State private var toast: CheinCopy?

    private func present(_ kind: String, full: Bool, title: CheinCopy?) {
        covers.append(L05Cover(kind: kind, full: full, title: title))
    }

    private var pageTitle: CheinCopy { CheinCopy(zh: "本局战报", en: "This round's report") }
    private var headline: CheinCopy {
        state == "legacy" ? CheinCopy(zh: "主题记录", en: "Theme records") : pageTitle
    }
    private var inProgress: Bool { state == "in-progress" }
    private var showsReplay: Bool { state == "normal" || state == "legacy" }
    private var blocked: Bool {
        ["loading", "missing-param", "signed-out", "gone", "no-permission", "error"].contains(state)
    }

    var body: some View {
        L05Screen(title: pageTitle) {
            ScrollView {
                VStack(spacing: 0) {
                    if showsReplay {
                        L05ReplayCard(
                            share: { present("share", full: false, title: CheinCopy(zh: "分享", en: "Share")) },
                            saved: { toast = CheinCopy(zh: "已保存到相册", en: "Saved to Photos") },
                            note: { toast = $0 }
                        )
                    }
                    L05CenteredTitle(copy: headline)
                    if blocked {
                        blockedBody
                    } else {
                        reportBody
                    }
                }
                .padding(.bottom, CheinSpace.sectionTop)
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if !blocked { cta }
            }
        }
        .overlay {
            L05SheetStack(covers: $covers) { cover in
                switch cover.kind {
                case "share":
                    L05ShareSheet { toast = $0 }
                case "rank", "memory", "nodephoto":
                    sheetBody(cover.kind)
                default:
                    EmptyView()
                }
            }
        }
        .l05Toast($toast)
    }

    @ViewBuilder
    private var blockedBody: some View {
        switch state {
        case "loading":
            VStack(spacing: CheinSpace.cardGap) {
                ProgressView()
                    .tint(CheinColor.textPrimary)
                L05Text(copy: CheinCopy(zh: "加载中", en: "Loading"), style: .body, color: CheinColor.textSecondary)
            }
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 6)
        case "missing-param":
            L05Status(symbol: "point.topleft.down.to.point.bottomright.curvepath", title: CheinCopy(zh: "链接已失效", en: "Link has expired"), actionTitle: CheinCopy(zh: "返回", en: "Back")) { l05.back() }
        case "signed-out":
            L05Status(symbol: "person", title: CheinCopy(zh: "登录后查看战报", en: "Log in to view battle reports"), actionTitle: CheinCopy(zh: "登录", en: "Log in")) { l05.open(CheinLink.to("login")) }
        case "gone":
            L05Status(symbol: "point.topleft.down.to.point.bottomright.curvepath", title: CheinCopy(zh: "这一局不存在或无权查看", en: "This game doesn't exist or you can't view it"))
        case "no-permission":
            L05Status(symbol: "lock", title: CheinCopy(zh: "暂时不能查看", en: "Can't view right now"))
        case "error":
            L05Status(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "战报暂未加载", en: "Battle report hasn't loaded"), actionTitle: CheinCopy(zh: "重新加载", en: "Reload"), busy: true) { state = "normal" }
        default:
            EmptyView()
        }
    }

    private var reportBody: some View {
        VStack(spacing: 0) {
            VStack(spacing: CheinRadius.xs) {
                L05Text(copy: L05ReportData.event, style: .subhead, color: CheinColor.textSecondary, align: .center)
                L05Pill(
                    copy: inProgress ? CheinCopy(zh: "进行中", en: "In progress") : CheinCopy(zh: "已通关", en: "Cleared"),
                    emphasis: !inProgress
                )
            }
            .frame(maxWidth: .infinity)
            .padding(.bottom, CheinSpace.cardGap)
            stats
            L05Group {
                L05Cell(
                    title: CheinCopy(zh: "名次", en: "Rank"),
                    subtitle: inProgress ? nil : CheinCopy(zh: "共 128 人", en: "128 people total"),
                    value: inProgress ? CheinCopy(zh: "—", en: "—") : CheinCopy(zh: "第 3 名", en: "3rd place"),
                    strong: !inProgress,
                    chevron: true
                ) { present("rank", full: true, title: CheinCopy(zh: "榜单", en: "Leaderboard")) }
                L05Cell(title: CheinCopy(zh: "提示扣减", en: "Hint deduction"), value: L05ReportData.hintCost)
                if state != "legacy" {
                    L05Cell(title: CheinCopy(zh: "主题背包", en: "Theme backpack"), value: L05ReportData.backpack)
                    L05Cell(title: CheinCopy(zh: "本局回忆", en: "This round's memories"), chevron: true) { present("memory", full: true, title: CheinCopy(zh: "本局回忆", en: "This round's memories")) }
                }
                L05Cell(title: CheinCopy(zh: "同行席位", en: "Companion seat"), chevron: true) {
                    l05.open(CheinLink.to("journey-seats"))
                }
            }
            .padding(.top, CheinSpace.cardGap)
            L05GroupLabel(title: CheinCopy(zh: "节点", en: "Stop"))
            L05Group {
                ForEach(Array(visibleNodes.enumerated()), id: \.offset) { _, node in
                    nodeRow(node)
                }
            }
        }
    }

    private var visibleNodes: [L05Node] {
        inProgress ? Array(L05ReportData.nodes.prefix(3)) : L05ReportData.nodes
    }

    private var stats: some View {
        HStack(spacing: 0) {
            stat(inProgress ? "3/6" : "6/6", CheinCopy(zh: "完成节点", en: "Completed nodes"), dim: false)
            divider
            stat(inProgress ? "—" : "1:42", CheinCopy(zh: "用时", en: "Time taken"), dim: inProgress)
            divider
            stat(inProgress ? "420" : "905", CheinCopy(zh: "解谜分", en: "Puzzle score"), dim: false)
        }
        .padding(.vertical, CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
    }

    private var divider: some View {
        Rectangle()
            .fill(CheinColor.textTertiary.opacity(0.45))
            .frame(width: 0.5, height: CheinSpace.rowHeight)
    }

    private func stat(_ value: String, _ label: CheinCopy, dim: Bool) -> some View {
        VStack(spacing: CheinRadius.xs) {
            Text(value)
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(dim ? CheinColor.textTertiary : CheinColor.textPrimary)
            L05Text(copy: label, style: .caption, color: CheinColor.textTertiary, align: .center)
        }
        .frame(maxWidth: .infinity)
    }

    private func nodeRow(_ node: L05Node) -> some View {
        L05HitButton {
            if node.photo { present("nodephoto", full: false, title: nil) }
        } label: {
            HStack(spacing: CheinRadius.s) {
                if node.photo {
                    RoundedRectangle(cornerRadius: CheinRadius.xs, style: .continuous)
                        .fill(L05Tone.color(node.tone))
                        .frame(width: CheinSpace.hit, height: CheinSpace.hit)
                        .overlay {
                            Image(systemName: "photo")
                                .font(.chein(.body))
                                .foregroundStyle(CheinColor.textPrimary)
                        }
                }
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    L05Text(copy: node.name, style: .body, weight: .medium)
                    L05Text(copy: node.kind, style: .subhead, color: CheinColor.textTertiary)
                }
                Spacer(minLength: CheinRadius.xs)
                Text("+\(node.score)")
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
        }
        .allowsHitTesting(node.photo)
    }

    @ViewBuilder
    private var cta: some View {
        L05CTA {
            if inProgress {
                L05BusyButton(title: CheinCopy(zh: "刷新结果", en: "Refresh results"), kind: .secondary) {
                    toast = CheinCopy(zh: "已是最新结果", en: "Results are up to date")
                }
            } else {
                HStack(spacing: CheinSpace.cardGap) {
                    CheinButton(CheinCopy(zh: "结算", en: "Checkout").text(lang), kind: .secondary) {
                        l05.open(CheinLink.to("journey-settle"))
                    }
                    CheinButton(CheinCopy(zh: "分享", en: "Share").text(lang)) { present("share", full: false, title: CheinCopy(zh: "分享", en: "Share")) }
                }
            }
        }
    }

    @ViewBuilder
    private func sheetBody(_ kind: String) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                switch kind {
                case "rank":
                    L05RankBoard()
                case "memory":
                    L05Text(copy: CheinCopy(zh: "探索者 · 阿柚 · 小北", en: "Explorer · A-You · Xiao Bei"), style: .subhead, color: CheinColor.textSecondary)
                    ForEach(Array(L05Memories.beats.enumerated()), id: \.offset) { _, beat in
                        memoryRow(beat)
                    }
                default:
                    RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous)
                        .fill(L05Tone.color(0))
                        .frame(height: CheinSpace.rowHeight * 3)
                        .overlay {
                            Image(systemName: "photo")
                                .font(.chein(.largeTitle))
                                .foregroundStyle(CheinColor.textPrimary)
                        }
                        .accessibilityLabel(Text(CheinCopy(zh: "节点照片", en: "Stop photo").text(lang)))
                    L05SheetClose(title: CheinCopy(zh: "关闭", en: "Close"))
                }
            }
            .padding(CheinSpace.side)
        }
        .background(CheinColor.ground.opacity(0.01))
    }

    private func memoryRow(_ beat: L05Memory) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            if let day = beat.day {
                L05Text(copy: day, style: .caption, color: CheinColor.textTertiary)
            }
            HStack(alignment: .top, spacing: CheinRadius.s) {
                Circle()
                    .fill(CheinColor.warning)
                    .frame(width: CheinRadius.s, height: CheinRadius.s)
                    .padding(.top, CheinRadius.xs)
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    HStack {
                        L05Text(copy: beat.place, style: .body, weight: .semibold)
                        Spacer(minLength: CheinRadius.xs)
                        Text(beat.time)
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.textTertiary)
                    }
                    if let note = beat.note {
                        L05Text(copy: note, style: .subhead, color: CheinColor.textSecondary)
                    }
                    if beat.photo {
                        RoundedRectangle(cornerRadius: CheinRadius.s, style: .continuous)
                            .fill(L05Tone.color(beat.tone))
                            .frame(height: CheinSpace.rowHeight * 2)
                    }
                }
            }
        }
    }
}

struct L05ReplayCard: View {
    var share: () -> Void
    var saved: () -> Void
    var note: (CheinCopy) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.cheinLang) private var lang
    @State private var progress: CGFloat = 0
    @State private var plane: Double = 0
    @State private var counted: Double = 1
    @State private var hideEnds = true
    @State private var routeLocked = false
    @State private var runID = 0
    @State private var stamped = 0
    @State private var toggleTaps = 0
    @State private var settled = true
    @State private var glass = false

    private var clip: CGFloat { hideEnds ? CGFloat(L05ReplayData.clip) : 0 }
    private var planeWave: Double { sin(min(1, plane * 1.15) * Double.pi) }
    private var planeTilt: Double { planeWave * 38 }
    private var planeZoom: CGFloat { CGFloat(1 + planeWave * 0.18) }
    private var routePoints: [(CGFloat, CGFloat)] {
        L05ReplayData.points.map { (CGFloat($0.0), CGFloat($0.1)) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            stage
            stats
            hideRow
            ticket
            HStack(spacing: CheinSpace.cardGap) {
                CheinButton(CheinCopy(zh: "保存图片", en: "Save image").text(lang), kind: .secondary, action: saved)
                CheinButton(CheinCopy(zh: "分享", en: "Share").text(lang), action: share)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.cardGap)
        }
        .padding(.bottom, CheinSpace.cardGap)
        .cheinHaptic(.heavy, trigger: stamped)
        .task(id: runID) { await play() }
    }

    private var stage: some View {
        ZStack(alignment: .bottom) {
            CheinColor.ground
            routeLayer
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.sectionTop)
                .padding(.bottom, CheinSpace.rowHeight)
                .rotation3DEffect(.degrees(planeTilt), axis: (x: 1, y: 0, z: 0), perspective: 0.6)
                .scaleEffect(planeZoom)
                .offset(y: CGFloat(-planeTilt * 0.6))
            LinearGradient(colors: [CheinColor.ground.opacity(0), CheinColor.ground], startPoint: .center, endPoint: .bottom)
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    L05Text(copy: L05ReplayData.when, style: .caption, color: CheinColor.textSecondary)
                    L05Text(copy: L05ReplayData.title, style: .title3, weight: .bold)
                }
                Spacer(minLength: CheinRadius.xs)
                L05HitButton { runID += 1 } label: {
                    HStack(spacing: CheinRadius.xs) {
                        Image(systemName: "play.fill")
                            .font(.chein(.caption, weight: .bold))
                        L05Text(copy: L05ReplayData.again, style: .footnote, weight: .semibold)
                    }
                    .padding(.horizontal, CheinRadius.s)
                    .frame(minWidth: CheinSpace.hit, minHeight: CheinSpace.hit)
                    .background(.ultraThinMaterial, in: Capsule())
                    .opacity(glass ? 1 : 0)
                }
                .onAppear { withAnimation(CheinMotion.glass) { glass = true } }
                .accessibilityLabel(Text(CheinCopy(zh: "重新回放", en: "Replay again").text(lang)))
            }
            .padding(CheinSpace.side)
        }
        .frame(minHeight: CheinSpace.rowHeight * 5 + CheinSpace.side)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(L05ReplayData.stage.text(lang)))
    }

    private var routeLayer: some View {
        GeometryReader { proxy in
            let walked = clip + (1 - clip * 2) * progress
            let walk = L05RouteMath.subpath(routePoints, from: clip, to: walked, in: proxy.size)
            let ghost = L05RouteMath.subpath(routePoints, from: clip, to: 1 - clip, in: proxy.size)
            let head = L05RouteMath.point(routePoints, at: walked, in: proxy.size)
            ZStack {
                ghost.stroke(CheinColor.textTertiary, style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: [2, 6]))
                walk.stroke(CheinColor.success, style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
                ForEach(Array(L05ReplayData.stops.enumerated()), id: \.offset) { index, raw in
                    seal(index: index, fraction: CGFloat(raw), in: proxy.size)
                }
                if hideEnds {
                    endCap(at: clip, in: proxy.size)
                    endCap(at: 1 - clip, in: proxy.size)
                }
                if progress < 1 {
                    ZStack {
                        Circle().fill(CheinColor.success.opacity(0.3)).frame(width: 22, height: 22)
                        Circle()
                            .fill(CheinColor.primaryFill)
                            .frame(width: 12, height: 12)
                            .overlay { Circle().stroke(CheinColor.success, lineWidth: 3) }
                    }
                    .position(head)
                }
            }
        }
    }

    private func seal(index: Int, fraction: CGFloat, in size: CGSize) -> some View {
        let visible = fraction >= clip && fraction <= 1 - clip && fraction <= clip + (1 - clip * 2) * progress
        let point = L05RouteMath.point(routePoints, at: fraction, in: size)
        return Text(L05ReplayData.marks[index])
            .font(.chein(.caption, weight: .black))
            .foregroundStyle(CheinColor.primaryFill)
            .frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
            .background(CheinColor.sealInk, in: CheinRadius.continuous(CheinRadius.xs))
            .rotationEffect(.degrees(-6))
            .scaleEffect(visible ? 1 : 1.6)
            .position(point)
            .opacity(visible ? 1 : 0)
            .animation(CheinMotion.pop, value: visible)
    }

    private func endCap(at fraction: CGFloat, in size: CGSize) -> some View {
        Circle()
            .stroke(CheinColor.textPrimary.opacity(0.6), style: StrokeStyle(lineWidth: 1.5, dash: [2, 2]))
            .frame(width: 10, height: 10)
            .position(L05RouteMath.point(routePoints, at: fraction, in: size))
    }

    private var stats: some View {
        HStack(spacing: 0) {
            replayStat(String(format: "%.1f", L05ReplayData.kilometers * counted), L05ReplayData.kmLabel)
            replayDivider
            replayStat("\(Int((Double(L05ReplayData.minutes) * counted).rounded()))", L05ReplayData.minuteLabel)
            replayDivider
            replayStat("\(Int((Double(L05ReplayData.stamps) * counted).rounded()))", L05ReplayData.stampLabel)
            replayDivider
            replayStat(String(format: "%.1f", L05ReplayData.percent * counted), L05ReplayData.cityPercent)
        }
        .padding(.vertical, CheinRadius.s)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.cardGap)
    }

    private var replayDivider: some View {
        Rectangle()
            .fill(CheinColor.textPrimary.opacity(0.08))
            .frame(width: 0.5, height: CheinSpace.rowHeight)
    }

    private func replayStat(_ value: String, _ label: CheinCopy) -> some View {
        VStack(spacing: CheinRadius.xs) {
            Text(value)
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
            L05Text(copy: label, style: .caption, color: CheinColor.textTertiary, align: .center)
        }
        .frame(maxWidth: .infinity)
    }

    private var hideRow: some View {
        HStack(alignment: .center, spacing: CheinSpace.cardGap) {
            L05Text(copy: L05ReplayData.hideEnds, style: .subhead, color: CheinColor.textSecondary)
            Spacer(minLength: CheinRadius.xs)
            Button {
                hideEnds.toggle()
                routeLocked = true
                progress = 1
                plane = 1
                revealStamps()
                toggleTaps += 1
                note(hideEnds ? L05ReplayData.hiddenNote : L05ReplayData.fullRoute)
            } label: {
                Capsule()
                    .fill(hideEnds ? CheinColor.success : CheinColor.secondaryFill)
                    .frame(width: CheinSpace.cta, height: CheinSpace.side + CheinRadius.m)
                    .overlay(alignment: hideEnds ? .trailing : .leading) {
                        Circle()
                            .fill(CheinColor.primaryFill)
                            .padding(2)
                    }
                    .frame(minWidth: CheinSpace.hit, minHeight: CheinSpace.hit)
                    .animation(CheinMotion.push, value: hideEnds)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(L05ReplayData.hideEndsLabel.text(lang)))
            .accessibilityAddTraits(.isToggle)
            .accessibilityValue(Text(hideEnds ? L05ReplayData.hiddenNote.text(lang) : L05ReplayData.fullRoute.text(lang)))
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.s)
        .cheinHaptic(.selection, trigger: toggleTaps)
    }

    private var ticket: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    L05Text(copy: L05ReplayData.brand, style: .caption, weight: .bold, color: CheinColor.warning)
                    L05Text(copy: L05ReplayData.title, style: .title3, weight: .bold, color: CheinColor.primaryText)
                }
                Spacer(minLength: CheinRadius.xs)
                Text(L05ReplayData.glyph)
                    .font(.chein(.title3, weight: .black))
                    .foregroundStyle(CheinColor.primaryFill)
                    .frame(width: CheinSpace.cta - CheinRadius.xs, height: CheinSpace.cta - CheinRadius.xs)
                    .background(CheinColor.sealInk, in: CheinRadius.continuous(CheinRadius.xs))
                    .rotationEffect(.degrees(-6))
                    .accessibilityHidden(true)
            }
            routeLayer
                .frame(height: CheinSpace.rowHeight * 2 + CheinSpace.side)
                .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.m))
            HStack(spacing: 0) {
                ticketStat(String(format: "%.1f", L05ReplayData.kilometers), L05ReplayData.kmLabel)
                ticketStat("\(L05ReplayData.minutes)", L05ReplayData.minuteLabel)
                ticketStat("\(L05ReplayData.stamps)", L05ReplayData.stampShort)
                ticketStat(String(format: "%.1f%%", L05ReplayData.percent), L05ReplayData.cityShort)
            }
            HStack {
                L05Text(copy: L05ReplayData.footer, style: .caption, color: CheinColor.warning)
                Spacer(minLength: CheinRadius.xs)
                Text(L05ReplayData.site)
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.warning)
            }
        }
        .padding(CheinSpace.side)
        .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.l))
        .scaleEffect(settled ? 1 : 0.97)
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.cardGap)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(CheinCopy(zh: "分享卡片", en: "Share card").text(lang)))
    }

    private func ticketStat(_ value: String, _ label: CheinCopy) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            Text(value)
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(CheinColor.primaryText)
            L05Text(copy: label, style: .caption, color: CheinColor.primaryText, align: .leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func revealStamps() {
        let shown = L05ReplayData.stops.filter { fraction in
            let value = CGFloat(fraction)
            return value >= clip && value <= 1 - clip && value <= clip + (1 - clip * 2) * progress
        }.count
        if shown > stamped { stamped = shown }
    }

    private func play() async {
        routeLocked = false
        if reduceMotion {
            progress = 1
            plane = 1
            counted = 1
            stamped = L05ReplayData.stops.count
            settleCard()
            return
        }
        try? await Task.sleep(nanoseconds: 350_000_000)
        if Task.isCancelled { return }
        if routeLocked {
            progress = 1
            plane = 1
            counted = 1
            revealStamps()
            settleCard()
            return
        }
        progress = 0
        plane = 0
        counted = 0
        stamped = 0
        let steps = 42
        for step in 1...steps {
            try? await Task.sleep(nanoseconds: 100_000_000)
            if Task.isCancelled { return }
            let k = Double(step) / Double(steps)
            let eased = k < 0.5 ? 2 * k * k : 1 - pow(-2 * k + 2, 2) / 2
            plane = routeLocked ? 1 : k
            if !routeLocked { progress = CGFloat(eased) }
            let elapsed = min(1, (Double(step) * 0.1) / 0.9)
            counted = 1 - pow(1 - elapsed, 3)
            revealStamps()
        }
        settleCard()
    }

    private func settleCard() {
        settled = false
        Task { @MainActor in
            withAnimation(CheinMotion.push) { settled = true }
        }
    }
}

enum L05RouteMath {
    static func point(_ points: [(CGFloat, CGFloat)], at fraction: CGFloat, in size: CGSize) -> CGPoint {
        let mapped = points.map { map($0, in: size) }
        let lengths = segments(mapped)
        let total = lengths.last ?? 1
        let target = total * min(1, max(0, fraction))
        for index in 1..<mapped.count {
            let start = lengths[index - 1]
            let end = lengths[index]
            if target <= end || index == mapped.count - 1 {
                let span = max(end - start, 0.001)
                let local = min(1, max(0, (target - start) / span))
                let a = mapped[index - 1]
                let b = mapped[index]
                return CGPoint(x: a.x + (b.x - a.x) * local, y: a.y + (b.y - a.y) * local)
            }
        }
        return mapped.last ?? .zero
    }

    static func subpath(_ points: [(CGFloat, CGFloat)], from: CGFloat, to: CGFloat, in size: CGSize) -> Path {
        var path = Path()
        let lower = min(from, to)
        let upper = max(from, to)
        let samples = 48
        for step in 0...samples {
            let fraction = lower + (upper - lower) * CGFloat(step) / CGFloat(samples)
            let point = point(points, at: fraction, in: size)
            if step == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        return path
    }

    private static func map(_ point: (CGFloat, CGFloat), in size: CGSize) -> CGPoint {
        let x = (point.0 - 40) / 322 * size.width
        let y = (point.1 - 60) / 190 * size.height
        return CGPoint(x: x, y: y)
    }

    private static func segments(_ points: [CGPoint]) -> [CGFloat] {
        var lengths = [CGFloat](repeating: 0, count: points.count)
        for index in 1..<points.count {
            let delta = hypot(points[index].x - points[index - 1].x, points[index].y - points[index - 1].y)
            lengths[index] = lengths[index - 1] + delta
        }
        return lengths
    }
}
