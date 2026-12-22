import SwiftUI
import CheinDesign
import CheinAssets
#if canImport(UIKit)
import UIKit
#endif

/// RJ.rankBoard — 全体 / 队内 fill tabs; podium (2 · 1 · 3) + rows 4…7 + my pinned row; team pane lists the crew.
struct L05RankBoard: View {
    var empty: Bool = false
    @Environment(\.l05) private var l05
    @Environment(\.cheinLang) private var lang
    @State private var tab = 0

    private let crew = CheinCopy(zh: "外滩夜行小队", en: "Bund Night Walk crew")

    var body: some View {
        if empty || L05Roster.people.count < 3 {
            L05Status(
                symbol: "medal",
                title: CheinCopy(zh: "榜单还没有人", en: "Nobody on the leaderboard yet"),
                detail: CheinCopy(zh: "完成这一局就能上榜", en: "Finish this round to make the leaderboard")
            )
        } else {
            VStack(alignment: .leading, spacing: 0) {
                L05RptTabs(
                    titles: [CheinCopy(zh: "全体", en: "Everyone"), CheinCopy(zh: "队内", en: "In team")],
                    index: $tab
                )
                if tab == 1 {
                    teamPane
                } else {
                    everyonePane
                }
            }
        }
    }

    private var everyonePane: some View {
        VStack(spacing: 0) {
            podium
                .padding(.top, CheinRadius.s - 2)
                .padding(.bottom, CheinRadius.s + 2)
            rowsGroup {
                ForEach(Array(L05Roster.people.dropFirst(3).enumerated()), id: \.offset) { index, person in
                    personRow(person, place: index + 4, subtitle: nil, dimPlace: true)
                }
            }
            meRow
                .padding(.top, CheinRadius.s - 2)
        }
    }

    private var teamPane: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: CheinRadius.s - 2)
            rowsGroup {
                ForEach(Array(L05Roster.people.prefix(3).enumerated()), id: \.offset) { index, person in
                    personRow(person, place: index + 1, subtitle: crew, dimPlace: false)
                }
            }
        }
    }

    private func rowsGroup<Rows: View>(@ViewBuilder _ rows: () -> Rows) -> some View {
        VStack(spacing: 0) { rows() }
            .padding(.vertical, CheinRadius.xs - 2)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .clipShape(CheinRadius.continuous(CheinRadius.card))
    }

    private var podium: some View {
        HStack(alignment: .bottom, spacing: CheinRadius.xs) {
            podiumColumn(L05Roster.second, place: 2, block: CheinSpace.rowHeight + CheinRadius.xs, ring: CheinColor.textSecondary)
            podiumColumn(L05Roster.first, place: 1, block: CheinSpace.rowHeight + CheinSpace.titleToContent + CheinRadius.s + 2, ring: CheinColor.warning)
            podiumColumn(L05Roster.third, place: 3, block: CheinSpace.fieldHeight - CheinRadius.xs / 2, ring: CheinColor.destructive.opacity(0.8))
        }
    }

    private func podiumColumn(_ person: L05Person, place: Int, block: CGFloat, ring: Color) -> some View {
        Group {
            VStack(spacing: CheinRadius.xs - 2) {
                L05RptAvatar(
                    person: person,
                    size: place == 1 ? CheinSpace.rowHeight + CheinRadius.s - 2 : CheinSpace.fieldHeight,
                    ring: ring
                )
                L05Text(copy: person.name, style: .footnote, weight: .bold, align: .center)
                    .lineLimit(1)
                L05Text(copy: CheinCopy(zh: "\(person.score) 分", en: "\(person.score) pts"), style: .caption, color: CheinColor.textSecondary, align: .center)
                Text("\(place)")
                    .font(.chein(.title1, weight: .black))
                    .italic()
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(maxWidth: .infinity)
                    .frame(height: block)
                    .background {
                        UnevenRoundedRectangle(
                            cornerRadii: RectangleCornerRadii(topLeading: CheinRadius.s, bottomLeading: 0, bottomTrailing: 0, topTrailing: CheinRadius.s),
                            style: .continuous
                        )
                        .fill(LinearGradient(colors: [ring.opacity(0.4), ring.opacity(0)], startPoint: .top, endPoint: .bottom))
                    }
            }
            .frame(maxWidth: .infinity)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(lang == .en ? "No. \(place), \(person.name.en), \(person.score) pts" : "第 \(place) 名，\(person.name.zh)，\(person.score) 分"))
    }

    private func personRow(_ person: L05Person, place: Int, subtitle: CheinCopy?, dimPlace: Bool) -> some View {
        L05RptRow(action: { l05.open(CheinLink.to("friend-profile")) }) {
            HStack(spacing: CheinSpace.side) {
                Text("\(place)")
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(dimPlace ? CheinColor.textTertiary : CheinColor.textPrimary)
                    .monospacedDigit()
                    .frame(width: CheinSpace.titleToContent - 2, alignment: .leading)
                L05RptAvatar(person: person, size: CheinSpace.fieldHeight - CheinSpace.titleToContent)
                VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                    L05Text(copy: person.name, style: .body, weight: .medium)
                    if let subtitle {
                        L05Text(copy: subtitle, style: .subhead, color: CheinColor.textTertiary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Text("\(person.score)")
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textTertiary)
                    .monospacedDigit()
            }
            .padding(.horizontal, CheinSpace.side + 2)
            .padding(.vertical, CheinRadius.s)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
            .contentShape(Rectangle())
        }
    }

    private var meRow: some View {
        let me = L05Roster.people.first(where: { $0.isMe }) ?? L05Roster.third
        return HStack(spacing: CheinSpace.side) {
            Text("3")
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinSpace.titleToContent - 2, alignment: .leading)
            L05RptAvatar(person: me, size: CheinSpace.fieldHeight - CheinSpace.titleToContent)
            HStack(spacing: CheinRadius.xs / 2) {
                L05Text(copy: me.name, style: .body, weight: .medium)
                Text(CheinCopy(zh: "我", en: "Me").text(lang))
                    .font(.chein(.caption, weight: .medium))
                    .foregroundStyle(CheinColor.primaryText)
                    .padding(.horizontal, CheinRadius.xs + 1)
                    .padding(.vertical, CheinRadius.xs / 2 - 1)
                    .background(CheinColor.warning, in: Capsule())
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text("\(me.score)")
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.warning)
                .monospacedDigit()
        }
        .padding(.horizontal, CheinSpace.side + 2)
        .padding(.vertical, CheinRadius.s)
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
        .background(CheinColor.textPrimary.opacity(0.08), in: CheinRadius.continuous(CheinRadius.s))
        .accessibilityElement(children: .combine)
    }
}

struct JourneyReportPage: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @Binding var state: String
    /// The run's stops, coordinates, saved track and memory times. Live data fills it; previews use the DEBUG sample.
    /// Nil (or no coordinates) → no map: the page starts with the title and the three numbers.
    var route: JourneyReportRoute? = JourneyReportRoute.fixture
    /// C1 你走过的路 + C2 附近还有一条 (JourneyReportExtras.swift); nil or empty hides them.
    var extras: JourneyReportExtras? = JourneyReportExtras.fixture
    @Environment(\.l05) private var l05
    @Environment(\.cheinLang) private var lang
    @State private var covers: [L05Cover] = []
    @State private var toast: CheinCopy?
    @State private var walkingLegs: [[JourneyReportPoint]]?
    /// Held, not observed: only `JourneyReportHero` re-renders while the ruler moves, so a drag never rebuilds the page.
    @State private var ruler = JourneyReportRulerModel()
    /// Built only when the route, the shown stops or the walking legs change (never per ruler frame).
    @State private var builtPath: JourneyReportPath?

    private func present(_ kind: String, full: Bool, title: CheinCopy?) {
        covers.append(L05Cover(kind: kind, full: full, title: title))
    }

    private func presentShare() {
        present("share", full: false, title: CheinCopy(zh: "分享", en: "Share"))
    }

    private func presentRank() {
        present("rank", full: true, title: CheinCopy(zh: "榜单", en: "Leaderboard"))
    }

    private var pageTitle: CheinCopy { CheinCopy(zh: "本局战报", en: "This round's report") }
    private var inProgress: Bool { state == "in-progress" }
    private var legacy: Bool { state == "legacy" }
    private var opensMemory: Bool {
        switch state {
        case "memory-loading", "memory-empty", "memory-fail":
            return true
        default:
            return false
        }
    }
    private var blocked: Bool {
        ["loading", "missing-param", "signed-out", "gone", "no-permission", "error"].contains(state)
    }

    /// The stops reached so far (in progress: the first three), with their route facts.
    private var stops: [JourneyReportStop] {
        Array((route?.stops ?? []).prefix(doneCount))
    }

    /// What the path depends on; the path is rebuilt only when this changes.
    private struct PathInput: Equatable {
        var route: JourneyReportRoute?
        var legs: [[JourneyReportPoint]]?
    }

    private var pathInput: PathInput {
        guard !blocked, var shown = route else { return PathInput(route: nil, legs: nil) }
        shown.stops = stops
        return PathInput(route: shown, legs: walkingLegs)
    }

    /// Saved track → walking route between the stops → stops only; nil when no stop has a coordinate.
    private func rebuildPath() {
        let input = pathInput
        builtPath = input.route.flatMap { JourneyReportPath.build($0, walkingLegs: input.legs) }
    }

    /// Located stops that need walking directions (no saved track).
    private var walkingKey: [JourneyReportPoint] {
        guard let route, route.track.count < 2 else { return [] }
        return stops.compactMap(\.point)
    }

    var body: some View {
        let hero = builtPath
        L05Screen(
            title: pageTitle,
            showsLargeTitle: blocked,
            overImage: hero != nil,
            trailing: blocked ? nil : L05BarAction(symbol: "square.and.arrow.up", label: CheinCopy(zh: "分享", en: "Share"), action: presentShare)
        ) {
            ScrollView {
                VStack(spacing: 0) {
                    if blocked {
                        // Reference journey-report@loading / @error / @signed-out: the 本局战报 head stays over the state.
                        L05Text(copy: CheinCopy(zh: "本局战报", en: "Battle report"), style: .title3, weight: .bold, align: .center)
                            .frame(maxWidth: .infinity)
                            .padding(.top, CheinRadius.xs)
                            .accessibilityAddTraits(.isHeader)
                        blockedBody
                    } else {
                        reportBody(hero)
                    }
                }
                .padding(.bottom, CheinSpace.side)
            }
            .ignoresSafeArea(.container, edges: hero != nil ? .top : [])
            .background {
                if !blocked { JourneyReportPalette.ground.ignoresSafeArea() }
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
        .onAppear {
            rebuildPath()
            ruler.configure(count: stops.count)
            openMemorySheet()
        }
        .onChange(of: pathInput) { _, _ in rebuildPath() }
        .onChange(of: state) { _, _ in
            ruler.configure(count: stops.count)
            openMemorySheet()
        }
        .task(id: walkingKey) { await loadWalking() }
    }

    private func loadWalking() async {
        walkingLegs = nil
        #if canImport(MapKit)
        let points = walkingKey
        guard points.count >= 2 else { return }
        walkingLegs = await JourneyReportWalking.legs(between: points)
        #endif
    }

    private func openMemorySheet() {
        guard opensMemory else { return }
        guard !covers.contains(where: { $0.kind == "memory" }) else { return }
        present("memory", full: true, title: CheinCopy(zh: "本局回忆", en: "This round's memories"))
    }

    @ViewBuilder
    private var blockedBody: some View {
        switch state {
        case "loading":
            VStack(spacing: CheinRadius.s) {
                ProgressView()
                    .controlSize(.regular)
                    .tint(CheinColor.textPrimary)
                L05Text(copy: CheinCopy(zh: "加载中", en: "Loading"), style: .body, color: CheinColor.textSecondary)
            }
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 8 - CheinSpace.side)
            .accessibilityElement(children: .combine)
        case "missing-param":
            reportStatus(symbol: "point.topleft.down.to.point.bottomright.curvepath", title: CheinCopy(zh: "链接已失效", en: "Link has expired"), actionTitle: CheinCopy(zh: "返回", en: "Back")) { l05.back() }
        case "signed-out":
            reportStatus(symbol: "person.fill", title: CheinCopy(zh: "登录后查看战报", en: "Log in to view battle reports"), actionTitle: CheinCopy(zh: "登录", en: "Log in")) { l05.open(CheinLink.to("login")) }
        case "gone":
            reportStatus(symbol: "point.topleft.down.to.point.bottomright.curvepath", title: CheinCopy(zh: "这一局不存在或无权查看", en: "This game doesn't exist or you can't view it"))
        case "no-permission":
            reportStatus(symbol: "lock", title: CheinCopy(zh: "暂时不能查看", en: "Can't view right now"))
        case "error":
            reportStatus(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "战报暂未加载", en: "Battle report hasn't loaded"), actionTitle: CheinCopy(zh: "重新加载", en: "Reload"), busy: true) { state = "normal" }
        default:
            EmptyView()
        }
    }

    private func reportStatus(
        symbol: String, title: CheinCopy, actionTitle: CheinCopy? = nil,
        busy: Bool = false, action: (() -> Void)? = nil
    ) -> some View {
        VStack(spacing: CheinRadius.s + 2) {
            L05HaloTile(symbol: symbol)
                .padding(.vertical, CheinSpace.sectionTop * 2)
            L05Text(copy: title, style: .title3, weight: .bold, align: .center)
            if let actionTitle, let action {
                if busy {
                    L05BusyButton(title: actionTitle, compact: true, action: action)
                } else {
                    L05HitButton(haptic: .medium, action: action) {
                        L05Text(copy: actionTitle, weight: .semibold, color: CheinColor.primaryText, align: .center)
                            .padding(.horizontal, CheinSpace.cta / 2)
                            .frame(minHeight: CheinSpace.hit)
                            .background(CheinColor.primaryFill, in: Capsule())
                    }
                }
            }
        }
        .padding(.horizontal, CheinSpace.titleToContent)
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 8 + CheinSpace.titleToContent)
    }

    /// ui-1 run-report (design/ui1-1222 C1 → C2): map + ruler (or the title alone when there is no coordinate),
    /// the three numbers, 名次 / 提示扣减 / 主题背包 / 本局回忆 / 同行席位, then 节点 with photos.
    private func reportBody(_ hero: JourneyReportPath?) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if let hero {
                JourneyReportHero(path: hero, stops: stops, pill: pill, title: L05ReportData.theme, subtitle: subtitle(hero), ruler: ruler)
            } else {
                JourneyReportTitleBlock(pill: pill, title: L05ReportData.theme, subtitle: subtitle(nil), onMap: false)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinRadius.xs)
            }
            JourneyReportNumbers(items: numbers)
                .padding(.top, hero == nil ? CheinRadius.m : CheinRadius.l - 2)
            JourneyReportGroup {
                if !inProgress {
                    JourneyReportRow(title: CheinCopy(zh: "名次", en: "Rank"), value: CheinCopy(zh: "第 3 名", en: "3rd place"), strong: true, divider: false, action: presentRank)
                }
                JourneyReportRow(title: CheinCopy(zh: "提示扣减", en: "Hint deduction"), value: L05ReportData.hintCost, divider: !inProgress)
                if !legacy {
                    JourneyReportRow(title: CheinCopy(zh: "主题背包", en: "Theme backpack"), value: L05ReportData.backpack)
                    JourneyReportRow(title: CheinCopy(zh: "本局回忆", en: "This round's memories")) {
                        present("memory", full: true, title: CheinCopy(zh: "本局回忆", en: "This round's memories"))
                    }
                }
                JourneyReportRow(title: CheinCopy(zh: "同行席位", en: "Companion seats"), value: CheinCopy(zh: "3 人", en: "3 people")) {
                    l05.open(CheinLink.to("journey-seats"))
                }
            }
            .padding(.top, CheinRadius.s)
            Text(CheinCopy(zh: "节点", en: "Stops").text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(JourneyReportPalette.ink)
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.side + 6)
                .accessibilityAddTraits(.isHeader)
            JourneyReportGroup {
                ForEach(Array(visibleNodes.enumerated()), id: \.offset) { index, node in
                    JourneyReportNodeRow(
                        number: index + 1,
                        name: node.name,
                        kind: node.kind,
                        score: node.score,
                        photo: node.picture,
                        divider: index > 0,
                        action: node.picture == nil ? nil : { present("nodephoto", full: false, title: nil) }
                    )
                }
            }
            .padding(.top, CheinRadius.s)
            JourneyReportExtrasView(extras: extras, finished: !inProgress)
        }
    }

    private var pill: CheinCopy {
        if inProgress { return CheinCopy(zh: "进行中", en: "In progress") }
        if legacy { return CheinCopy(zh: "主题记录", en: "Theme record") }
        return CheinCopy(zh: "通关", en: "Cleared")
    }

    /// Date · place, plus the walked distance only when the run saved a track and the server sent its length.
    private func subtitle(_ hero: JourneyReportPath?) -> CheinCopy {
        guard hero?.source == .track, !inProgress, let meters = route?.walkedMeters else { return L05ReportData.event }
        let km = String(format: "%.2f", meters / 1000)
        return CheinCopy(zh: "\(L05ReportData.event.zh) · \(km) 公里", en: "\(L05ReportData.event.en) · \(km) km")
    }

    private var doneCount: Int { inProgress ? 3 : L05ReportData.nodes.count }

    private var visibleNodes: [L05Node] {
        Array(L05ReportData.nodes.prefix(doneCount))
    }

    /// 完成节点 · 用时 · 解谜分 (C1/C2 order). A value the run has not produced yet is left out, never "—".
    private var numbers: [JourneyReportNumber] {
        let total = L05ReportData.nodes.count
        var items = [JourneyReportNumber(value: "\(doneCount) / \(total)", label: CheinCopy(zh: "完成节点", en: "Stops done"))]
        if !inProgress { items.append(JourneyReportNumber(value: "1:42", label: CheinCopy(zh: "用时", en: "Time"))) }
        items.append(JourneyReportNumber(value: inProgress ? "420" : "905", label: CheinCopy(zh: "解谜分", en: "Puzzle points")))
        return items
    }

    private var cta: some View {
        L05RptCTA(vertical: typeSize.isAccessibilitySize || inProgress) {
            if inProgress {
                L05BusyButton(title: CheinCopy(zh: "刷新结果", en: "Refresh results"), kind: .secondary) {
                    toast = CheinCopy(zh: "已是最新结果", en: "Results are up to date")
                }
            } else {
                Button(CheinCopy(zh: "结算", en: "Settle").text(lang)) {
                    l05.open(CheinLink.to("journey-settle"))
                }
                .buttonStyle(JourneyReportCapsuleStyle(prominent: false))
                Button(CheinCopy(zh: "分享", en: "Share").text(lang), action: presentShare)
                    .buttonStyle(JourneyReportCapsuleStyle(prominent: true))
            }
        }
    }

    @ViewBuilder
    private func sheetBody(_ kind: String) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                switch kind {
                case "rank":
                    L05RankBoard()
                case "memory":
                    memorySheet
                default:
                    CheinPicture(L05Pic.cover(0), mode: .fit)
                        .aspectRatio(L05RptPhotoRatio.value(L05Pic.cover(0)), contentMode: .fit)
                        .clipShape(RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous))
                        .accessibilityElement()
                        .accessibilityLabel(Text(CheinCopy(zh: "节点照片", en: "Stop photo").text(lang)))
                    L05SheetClose(title: CheinCopy(zh: "关闭", en: "Close"))
                        .padding(.top, CheinRadius.s)
                }
            }
            .padding(.horizontal, CheinSpace.side + 2)
            .padding(.bottom, CheinSpace.titleToContent - 2)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    @ViewBuilder
    private var memorySheet: some View {
        switch state {
        case "memory-loading":
            L05Skeleton()
        case "memory-empty":
            L05Text(
                copy: CheinCopy(zh: "这一局还没有回忆", en: "This run has no memories yet"),
                style: .body,
                weight: .bold,
                align: .center
            )
            .frame(maxWidth: .infinity)
            .padding(.vertical, CheinSpace.sectionTop)
        case "memory-fail":
            VStack(spacing: CheinSpace.side) {
                L05Text(
                    copy: CheinCopy(zh: "回忆暂未加载", en: "Memories haven't loaded"),
                    style: .body,
                    weight: .bold,
                    align: .center
                )
                .frame(maxWidth: .infinity)
                L05BusyButton(title: CheinCopy(zh: "重试", en: "Retry")) { state = "normal" }
            }
            .padding(.vertical, CheinSpace.sectionTop)
        default:
            L05Text(copy: CheinCopy(zh: "探索者 · 阿柚 · 小北", en: "Explorer · A-You · Xiao Bei"), style: .footnote, color: CheinColor.textSecondary)
                .padding(.bottom, CheinRadius.s)
            ForEach(Array(L05Memories.beats.enumerated()), id: \.offset) { index, beat in
                memoryRow(beat)
                    .l05RptStagger(index)
            }
        }
    }

    private func memoryRow(_ beat: L05Memory) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if let day = beat.day {
                L05Text(copy: day, style: .caption, color: CheinColor.textTertiary)
                    .padding(.vertical, CheinRadius.xs - 2)
            }
            HStack(alignment: .top, spacing: CheinRadius.s) {
                Circle()
                    .fill(JourneyReportPalette.ink)
                    .frame(width: CheinRadius.s - 2, height: CheinRadius.s - 2)
                    .padding(.top, CheinRadius.xs - 2)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                    HStack(alignment: .firstTextBaseline) {
                        L05Text(copy: beat.place, style: .body, weight: .bold)
                        Spacer(minLength: CheinRadius.xs)
                        Text(beat.time)
                            .font(.chein(.caption))
                            .monospacedDigit()
                            .foregroundStyle(CheinColor.textTertiary)
                    }
                    if let note = beat.note {
                        L05Text(copy: note, style: .footnote, color: CheinColor.textSecondary)
                    }
                    if let picture = beat.picture {
                        CheinPicture(picture)
                            .frame(maxWidth: .infinity)
                            .frame(height: CheinSpace.rowHeight * 2 + CheinSpace.side / 2 - 2)
                            .clipShape(RoundedRectangle(cornerRadius: CheinRadius.s, style: .continuous))
                            .padding(.top, CheinRadius.xs / 2)
                            .accessibilityHidden(true)
                    }
                }
            }
            .padding(.bottom, CheinRadius.s + 2)
        }
        .accessibilityElement(children: .combine)
    }
}

/// `nodephoto` shows the whole picture at its own aspect (`width:100%`, natural height).
enum L05RptPhotoRatio {
    static func value(_ path: String) -> CGFloat {
        #if canImport(UIKit)
        if let image = CheinAssets.uiImage(path), image.size.height > 0 {
            return image.size.width / image.size.height
        }
        #endif
        return 4.0 / 3.0
    }
}
