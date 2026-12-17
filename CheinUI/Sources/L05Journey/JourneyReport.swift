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

private extension DynamicTypeSize {
    func reportColumns<Content: View>(
        alignment: VerticalAlignment = .center,
        spacing: CGFloat? = 0,
        @ViewBuilder content: () -> Content
    ) -> some View {
        let layout = isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: CheinSpace.cardGap))
            : AnyLayout(HStackLayout(alignment: alignment, spacing: spacing))
        return layout { content() }
    }
}

struct JourneyReportPage: View {
    @Environment(\.dynamicTypeSize) private var typeSize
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
    private var legacy: Bool { state == "legacy" }
    private var opensMemory: Bool {
        switch state {
        case "memory-loading", "memory-empty", "memory-fail":
            return true
        default:
            return false
        }
    }
    private var showsReplay: Bool { state == "normal" || state == "legacy" || opensMemory }
    private var blocked: Bool {
        ["loading", "missing-param", "signed-out", "gone", "no-permission", "error"].contains(state)
    }

    var body: some View {
        L05Screen(title: pageTitle, showsLargeTitle: !typeSize.isAccessibilitySize, overImage: typeSize.isAccessibilitySize) {
            ScrollView {
                VStack(spacing: 0) {
                    if typeSize.isAccessibilitySize {
                        L05Text(copy: pageTitle, style: .largeTitle, weight: .bold)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, CheinSpace.side)
                            .padding(.bottom, CheinSpace.cardGap)
                            .accessibilityAddTraits(.isHeader)
                    }
                    if showsReplay {
                        L05ReplayCard(
                            share: { present("share", full: false, title: CheinCopy(zh: "分享", en: "Share")) },
                            saved: { toast = CheinCopy(zh: "已保存到相册", en: "Saved to Photos") },
                            note: { toast = $0 }
                        )
                    }
                    L05Text(copy: headline, style: .title2, weight: .bold, align: .center)
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.top, CheinRadius.xs / 2)
                        .padding(.bottom, CheinRadius.s + 2)
                    if blocked {
                        blockedBody
                    } else {
                        reportBody
                    }
                }
                .padding(.top, CheinRadius.s - 2)
                .padding(.bottom, CheinSpace.side)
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
        .onAppear { openMemorySheet() }
        .onChange(of: state) { _, _ in openMemorySheet() }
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
            Image(systemName: symbol)
                .font(.chein(.title3, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(minWidth: CheinRadius.l * 2, minHeight: CheinRadius.l * 2)
                .background(CheinColor.secondaryFill, in: Circle())
                .padding(.vertical, CheinSpace.sectionTop * 2)
                .accessibilityHidden(true)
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

    private var reportBody: some View {
        VStack(spacing: 0) {
            VStack(spacing: CheinRadius.xs) {
                L05Text(copy: L05ReportData.event, style: .footnote, color: CheinColor.textSecondary, align: .center)
                L05Pill(
                    copy: inProgress ? CheinCopy(zh: "进行中", en: "In progress") : CheinCopy(zh: "已通关", en: "Cleared"),
                    emphasis: !inProgress
                )
            }
            .frame(maxWidth: .infinity)
            .padding(.bottom, CheinRadius.s - 2)
            stats
                .padding(.bottom, CheinRadius.xs)
            Color.clear.frame(height: CheinRadius.s - 2)
            L05Group {
                L05Cell(
                    title: CheinCopy(zh: "名次", en: "Rank"),
                    subtitle: inProgress ? nil : CheinCopy(zh: "共 128 人", en: "128 people total"),
                    value: inProgress ? CheinCopy(zh: "—", en: "—") : CheinCopy(zh: "第 3 名", en: "3rd place"),
                    strong: !inProgress,
                    chevron: true
                ) { present("rank", full: true, title: CheinCopy(zh: "榜单", en: "Leaderboard")) }
                L05Cell(title: CheinCopy(zh: "提示扣减", en: "Hint deduction"), value: L05ReportData.hintCost)
                if !legacy {
                    L05Cell(title: CheinCopy(zh: "主题背包", en: "Theme backpack"), value: L05ReportData.backpack)
                    L05Cell(title: CheinCopy(zh: "本局回忆", en: "This round's memories"), chevron: true) {
                        present("memory", full: true, title: CheinCopy(zh: "本局回忆", en: "This round's memories"))
                    }
                }
                L05Cell(title: CheinCopy(zh: "同行席位", en: "Companion seat"), chevron: true) {
                    l05.open(CheinLink.to("journey-seats"))
                }
            }
            .l05RptStagger(0)
            L05GroupLabel(title: CheinCopy(zh: "节点", en: "Stop"))
            L05Group {
                ForEach(Array(visibleNodes.enumerated()), id: \.offset) { index, node in
                    nodeRow(node, opensPhoto: index < 2)
                }
            }
            .l05RptStagger(1)
        }
    }

    private var visibleNodes: [L05Node] {
        inProgress ? Array(L05ReportData.nodes.prefix(3)) : L05ReportData.nodes
    }

    private var stats: some View {
        typeSize.reportColumns() {
            stat(inProgress ? "3/6" : "6/6", CheinCopy(zh: "完成节点", en: "Completed nodes"), dim: false)
            if !typeSize.isAccessibilitySize { divider }
            stat(inProgress ? "—" : "1:42", CheinCopy(zh: "用时", en: "Time taken"), dim: inProgress)
            if !typeSize.isAccessibilitySize { divider }
            stat(inProgress ? "420" : "905", CheinCopy(zh: "解谜分", en: "Puzzle score"), dim: false)
        }
        .padding(.vertical, CheinSpace.side + 2)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .combine)
    }

    private var divider: some View {
        Rectangle()
            .fill(CheinColor.textPrimary.opacity(0.1))
            .frame(width: 0.5, height: CheinSpace.cta + 2)
    }

    private func stat(_ value: String, _ label: CheinCopy, dim: Bool) -> some View {
        VStack(spacing: CheinRadius.xs / 2) {
            Text(value)
                .font(.chein(.title2, weight: .heavy))
                .monospacedDigit()
                .foregroundStyle(dim ? CheinColor.textPrimary.opacity(0.68) : CheinColor.textPrimary)
            L05Text(copy: label, style: .caption, color: CheinColor.textPrimary.opacity(0.68), align: .center)
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private func nodeRow(_ node: L05Node, opensPhoto: Bool) -> some View {
        let row = HStack(spacing: CheinSpace.side) {
            if opensPhoto {
                CheinPicture(node.picture ?? L05Pic.cover(0))
                    .frame(width: CheinSpace.hit, height: CheinSpace.hit)
                    .clipShape(RoundedRectangle(cornerRadius: CheinRadius.xs, style: .continuous))
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                L05Text(copy: node.name, style: .body, weight: .medium)
                L05Text(copy: node.kind, style: .subhead, color: CheinColor.textTertiary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text("+\(node.score)")
                .font(.chein(.subhead))
                .monospacedDigit()
                .foregroundStyle(CheinColor.textTertiary)
        }
        .padding(.horizontal, CheinSpace.side + 2)
        .padding(.vertical, CheinRadius.s)
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
        .contentShape(Rectangle())

        if opensPhoto {
            L05RptRow(action: { present("nodephoto", full: false, title: nil) }) { row }
                .accessibilityHint(Text(CheinCopy(zh: "节点照片", en: "Stop photo").text(lang)))
        } else {
            row.accessibilityElement(children: .combine)
        }
    }

    private var cta: some View {
        L05RptCTA(vertical: typeSize.isAccessibilitySize) {
            if inProgress {
                L05BusyButton(title: CheinCopy(zh: "刷新结果", en: "Refresh results"), kind: .secondary) {
                    toast = CheinCopy(zh: "已是最新结果", en: "Results are up to date")
                }
            } else {
                CheinButton(CheinCopy(zh: "结算", en: "Checkout").text(lang), kind: .secondary) {
                    l05.open(CheinLink.to("journey-settle"))
                }
                CheinButton(CheinCopy(zh: "分享", en: "Share").text(lang)) {
                    present("share", full: false, title: CheinCopy(zh: "分享", en: "Share"))
                }
            }
        }
        .background(typeSize.isAccessibilitySize ? CheinColor.ground : Color.clear)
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
                    .fill(CheinColor.warning)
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

/// P.replay (gameplay/zz-replay.js): the walked route draws itself over the city while the map plane tilts and zooms,
/// stops pop in as seals, stats count up (0.9 s), then the share card settles with a small pop.
struct L05ReplayCard: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    var share: () -> Void
    var saved: () -> Void
    var note: (CheinCopy) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.cheinLang) private var lang
    @State private var progress: CGFloat = 0
    @State private var plane: Double = 0
    @State private var counted: Double = 1
    @State private var hideEnds = true
    @State private var runID = 0
    @State private var toggleTaps = 0
    @State private var settled = true
    @State private var finished = false

    private var clip: CGFloat { hideEnds ? CGFloat(L05ReplayData.clip) : 0 }
    private var planeWave: Double { reduceMotion ? 0 : sin(min(1, plane * 1.15) * Double.pi) }
    private var planeTilt: Double { planeWave * 38 }
    private var planeZoom: CGFloat { CGFloat(1 + planeWave * 0.18) }
    private var routePoints: [(CGFloat, CGFloat)] {
        L05ReplayData.points.map { (CGFloat($0.0), CGFloat($0.1)) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            stage
            if typeSize.isAccessibilitySize { replayControls }
            stats
            hideRow
            card
            typeSize.reportColumns(spacing: CheinRadius.s - 2) {
                CheinButton(CheinCopy(zh: "保存图片", en: "Save image").text(lang), kind: .secondary, action: saved)
                CheinButton(CheinCopy(zh: "分享", en: "Share").text(lang), action: share)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.s + 2)
            .padding(.bottom, CheinRadius.xs / 2)
        }
        .padding(.bottom, CheinSpace.side + 2)
        .task(id: runID) { await play() }
    }

    private var stageShape: UnevenRoundedRectangle {
        UnevenRoundedRectangle(
            cornerRadii: RectangleCornerRadii(topLeading: 0, bottomLeading: CheinRadius.l, bottomTrailing: CheinRadius.l, topTrailing: 0),
            style: .continuous
        )
    }

    private var stage: some View {
        ZStack(alignment: .bottom) {
            CheinColor.ground
            ZStack {
                CheinPicture("gameplay/map-9914601-dark.jpg")
                    .overlay {
                        RadialGradient(
                            colors: [CheinColor.ground.opacity(0), CheinColor.ground.opacity(0.7)],
                            center: UnitPoint(x: 0.5, y: 0.45),
                            startRadius: 0,
                            endRadius: CheinSpace.rowHeight * 4
                        )
                    }
                    .padding(-CheinSpace.titleToContent)
                routeLayer(drawn: progress, stops: true, head: progress < 1, ends: hideEnds)
                    .padding(CheinRadius.xs)
            }
            .rotation3DEffect(
                .degrees(planeTilt),
                axis: (x: 1, y: 0, z: 0),
                anchor: UnitPoint(x: 0.5, y: 0.6),
                perspective: 0.6
            )
            .scaleEffect(planeZoom, anchor: UnitPoint(x: 0.5, y: 0.6))
            .offset(y: CGFloat(-planeTilt * 0.6))
            LinearGradient(colors: [CheinColor.ground.opacity(0), CheinColor.ground], startPoint: .top, endPoint: .bottom)
                .frame(height: CheinSpace.rowHeight + CheinSpace.titleToContent + CheinRadius.xs / 2)
                .allowsHitTesting(false)
            if !typeSize.isAccessibilitySize { replayControls }
        }
        .frame(height: CheinSpace.rowHeight * 5 + CheinSpace.side + CheinRadius.xs / 2)
        .clipShape(stageShape)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(L05ReplayData.stage.text(lang)))
    }

    private var replayControls: some View {
        typeSize.reportColumns(alignment: .bottom, spacing: nil) {
            VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                L05Text(copy: L05ReplayData.when, style: .caption, color: CheinColor.textPrimary.opacity(0.8))
                L05Text(copy: L05ReplayData.title, style: .title3, weight: .heavy)
            }
            .accessibilityElement(children: .combine)
            if !typeSize.isAccessibilitySize { Spacer(minLength: CheinRadius.xs) }
            L05HitButton(haptic: .light) { runID += 1 } label: {
                HStack(spacing: CheinRadius.xs / 2 + 1) {
                    Image(systemName: "play.fill")
                        .font(.chein(.caption, weight: .bold))
                    L05Text(copy: L05ReplayData.again, style: .footnote, weight: .semibold)
                }
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.horizontal, CheinRadius.s)
                .frame(minHeight: CheinSpace.titleToContent + CheinRadius.s - 2)
                .background(.ultraThinMaterial, in: Capsule())
                .background(CheinColor.textPrimary.opacity(0.16), in: Capsule())
                .frame(minWidth: CheinSpace.hit, minHeight: CheinSpace.hit)
                .contentShape(Rectangle())
            }
            .accessibilityLabel(Text(CheinCopy(zh: "重新回放", en: "Replay again").text(lang)))
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinRadius.s + 2 - (CheinSpace.hit - CheinSpace.titleToContent - CheinRadius.s + 2) / 2)
    }

    /// One route drawing (`svgRoute`): dashed ghost, glowing walk up to `drawn`, seal stops, moving head, dashed end caps.
    private func routeLayer(drawn: CGFloat, stops: Bool, head: Bool, ends: Bool) -> some View {
        GeometryReader { proxy in
            let scale = L05RouteMath.scale(in: proxy.size)
            let walked = clip + (1 - clip * 2) * drawn
            let walk = L05RouteMath.subpath(routePoints, from: clip, to: walked, in: proxy.size)
            let ghost = L05RouteMath.subpath(routePoints, from: clip, to: 1, in: proxy.size)
            let tip = L05RouteMath.point(routePoints, at: walked, in: proxy.size)
            ZStack {
                ghost.stroke(CheinColor.textPrimary.opacity(0.18), style: StrokeStyle(lineWidth: 3 * scale, lineCap: .round, dash: [2 * scale, 6 * scale]))
                walk.stroke(CheinColor.replayRoute, style: StrokeStyle(lineWidth: 5 * scale, lineCap: .round, lineJoin: .round))
                    .shadow(color: CheinColor.replayRoute.opacity(0.8), radius: CheinRadius.xs * 0.75 * scale)
                ForEach(Array(L05ReplayData.stops.enumerated()), id: \.offset) { index, raw in
                    seal(index: index, fraction: CGFloat(raw), walked: walked, enabled: stops, in: proxy.size)
                }
                if ends {
                    endCap(at: clip, in: proxy.size)
                    endCap(at: 1 - clip, in: proxy.size)
                }
                if head {
                    ZStack {
                        Circle().fill(CheinColor.replayRoute.opacity(0.3)).frame(width: 22, height: 22)
                        Circle()
                            .fill(CheinColor.primaryFill)
                            .frame(width: CheinRadius.s, height: CheinRadius.s)
                            .overlay { Circle().stroke(CheinColor.replayRoute, lineWidth: 3) }
                    }
                    .position(tip)
                }
            }
        }
        .accessibilityHidden(true)
    }

    private func seal(index: Int, fraction: CGFloat, walked: CGFloat, enabled: Bool, in size: CGSize) -> some View {
        let visible = enabled && fraction >= clip && fraction <= 1 - clip && fraction <= walked
        let point = L05RouteMath.point(routePoints, at: fraction, in: size)
        let mark = index < L05ReplayData.marks.count ? L05ReplayData.marks[index] : L05ReplayData.glyph
        return Text(mark)
            .minimumScaleFactor(typeSize.isAccessibilitySize ? 0.25 : 1)
            .font(.chein(.caption, weight: .black))
            .fontDesign(.serif)
            .foregroundStyle(CheinColor.replayPaper)
            .frame(width: 22, height: 22)
            .background(CheinColor.collectionInk, in: RoundedRectangle(cornerRadius: CheinRadius.xs - 3, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: CheinRadius.xs - 3, style: .continuous)
                    .stroke(CheinColor.replayPaper, lineWidth: 2)
            }
            .rotationEffect(.degrees(-6))
            .scaleEffect(visible ? 1 : 1.8)
            .opacity(visible ? 1 : 0)
            .animation(reduceMotion ? nil : CheinMotion.pop, value: visible)
            .position(point)
    }

    private func endCap(at fraction: CGFloat, in size: CGSize) -> some View {
        Circle()
            .stroke(CheinColor.textPrimary.opacity(0.6), style: StrokeStyle(lineWidth: 1.5, dash: [2, 2]))
            .frame(width: 10, height: 10)
            .position(L05RouteMath.point(routePoints, at: fraction, in: size))
    }

    private var stats: some View {
        typeSize.reportColumns() {
            replayStat(String(format: "%.1f", L05ReplayData.kilometers * counted), L05ReplayData.kmLabel)
            if !typeSize.isAccessibilitySize { replayDivider }
            replayStat("\(Int((Double(L05ReplayData.minutes) * counted).rounded()))", L05ReplayData.minuteLabel)
            if !typeSize.isAccessibilitySize { replayDivider }
            replayStat("\(Int((Double(L05ReplayData.stamps) * counted).rounded()))", L05ReplayData.stampLabel)
            if !typeSize.isAccessibilitySize { replayDivider }
            replayStat(String(format: "%.1f", L05ReplayData.percent * counted), L05ReplayData.cityPercent)
        }
        .background(CheinColor.surface.opacity(0.6), in: CheinRadius.continuous(CheinRadius.m))
        .overlay {
            CheinRadius.continuous(CheinRadius.m)
                .stroke(CheinColor.textPrimary.opacity(0.08), lineWidth: 0.5)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.s + 2)
        .accessibilityElement(children: .combine)
    }

    private var replayDivider: some View {
        Rectangle()
            .fill(CheinColor.textPrimary.opacity(0.08))
            .frame(width: 0.5)
            .frame(minHeight: CheinSpace.rowHeight + CheinRadius.xs)
    }

    private func replayStat(_ value: String, _ label: CheinCopy) -> some View {
        VStack(spacing: CheinRadius.xs / 4) {
            Text(value)
                .font(.chein(.title3, weight: .heavy))
                .fontWidth(.condensed)
                .monospacedDigit()
                .foregroundStyle(CheinColor.textPrimary)
            L05Text(copy: label, style: .caption, color: CheinColor.textPrimary.opacity(0.68), align: .center)
        }
        .padding(.vertical, CheinRadius.s)
        .frame(maxWidth: .infinity)
    }

    private var hideRow: some View {
        HStack(alignment: .center, spacing: CheinRadius.s - 2) {
            L05Text(copy: L05ReplayData.hideEnds, style: .footnote, color: CheinColor.textPrimary.opacity(0.8))
                .frame(maxWidth: .infinity, alignment: .leading)
            Toggle(isOn: Binding(
                get: { hideEnds },
                set: { value in
                    hideEnds = value
                    toggleTaps += 1
                    note(value ? L05ReplayData.hiddenNote : L05ReplayData.fullRoute)
                }
            )) {
                Text(L05ReplayData.hideEndsLabel.text(lang))
            }
            .labelsHidden()
            .toggleStyle(.switch)
            .tint(CheinColor.success)
            .frame(minWidth: CheinSpace.hit, minHeight: CheinSpace.hit)
            .accessibilityLabel(Text(L05ReplayData.hideEndsLabel.text(lang)))
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.s / 2)
        .cheinHaptic(.selection, trigger: toggleTaps)
    }

    /// `.gp-rp-card`: always laid out; its thumb shows the whole route and gets its seals once the replay lands.
    private var card: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                    Text(L05ReplayData.brand.text(lang))
                        .font(.chein(.caption, weight: .bold))
                        .tracking(lang == .en ? CheinRadius.xs / 10 : CheinRadius.xs / 4)
                        .foregroundStyle(CheinColor.primaryText.opacity(0.55))
                    Text(L05ReplayData.title.text(lang))
                        .font(.chein(.title3, weight: .heavy))
                        .fontDesign(.serif)
                        .foregroundStyle(CheinColor.primaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: CheinRadius.xs)
                Text(L05ReplayData.glyph)
                    .minimumScaleFactor(typeSize.isAccessibilitySize ? 0.25 : 1)
                    .font(.chein(.title3, weight: .black))
                    .fontDesign(.serif)
                    .foregroundStyle(CheinColor.replayPaper)
                    .frame(width: CheinSpace.fieldHeight - CheinRadius.s, height: CheinSpace.fieldHeight - CheinRadius.s)
                    .background(CheinColor.collectionInk, in: RoundedRectangle(cornerRadius: CheinRadius.xs + 2, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: CheinRadius.xs + 2, style: .continuous)
                            .strokeBorder(CheinColor.replayPaper, lineWidth: 3)
                    }
                    .rotationEffect(.degrees(-6))
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, CheinSpace.side + 2)
            .padding(.top, CheinSpace.side + 2)
            .padding(.bottom, CheinRadius.xs)
            ZStack {
                CheinPicture("gameplay/map-9914601-light.jpg")
                routeLayer(drawn: 1, stops: finished, head: false, ends: finished && hideEnds)
                    .padding(CheinRadius.s - 3)
            }
            .frame(height: CheinSpace.rowHeight * 2 + CheinSpace.titleToContent + 2)
            .clipShape(CheinRadius.continuous(CheinRadius.m))
            .padding(.horizontal, CheinSpace.side + 2)
            .padding(.vertical, CheinRadius.xs / 2)
            typeSize.reportColumns() {
                cardStat(String(format: "%.1f", L05ReplayData.kilometers), L05ReplayData.kmLabel)
                cardStat("\(L05ReplayData.minutes)", L05ReplayData.minuteLabel)
                cardStat("\(L05ReplayData.stamps)", L05ReplayData.stampShort)
                cardStat(String(format: "%.1f%%", L05ReplayData.percent), L05ReplayData.cityShort)
            }
            .padding(.horizontal, CheinSpace.side + 2)
            .padding(.top, CheinRadius.s)
            .padding(.bottom, CheinRadius.xs - 2)
            typeSize.reportColumns(spacing: nil) {
                L05Text(copy: L05ReplayData.footer, style: .caption, color: CheinColor.primaryText.opacity(0.55))
                if !typeSize.isAccessibilitySize { Spacer(minLength: CheinRadius.xs) }
                Text(L05ReplayData.site)
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.primaryText.opacity(0.55))
            }
            .padding(.horizontal, CheinSpace.side + 2)
            .padding(.top, CheinRadius.xs)
            .padding(.bottom, CheinSpace.side)
        }
        .background(CheinColor.replayPaper)
        .clipShape(CheinRadius.continuous(CheinRadius.l))
        .shadow(color: CheinColor.settingsGround.opacity(0.45), radius: CheinRadius.card, y: CheinSpace.side + CheinRadius.xs / 2)
        .scaleEffect(settled ? 1 : 0.97)
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.s - 2)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(CheinCopy(zh: "分享卡片", en: "Share card").text(lang)))
    }

    private func cardStat(_ value: String, _ label: CheinCopy) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
            Text(value)
                .font(.chein(.body, weight: .heavy))
                .monospacedDigit()
                .foregroundStyle(CheinColor.primaryText)
            L05Text(copy: label, style: .caption, color: CheinColor.primaryText.opacity(0.6), align: .leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// `run()`: 4.2 s ease-in-out draw, sin-shaped tilt (38°) + zoom (×1.18), stats ease-out over 0.9 s,
    /// then the thumb seals land and the card pops 150 ms later. The first run waits 350 ms.
    private func play() async {
        finished = false
        if reduceMotion {
            progress = 1
            plane = 1
            counted = 1
            finished = true
            return
        }
        if runID == 0 {
            try? await Task.sleep(nanoseconds: 350_000_000)
        }
        if Task.isCancelled { return }
        progress = 0
        plane = 0
        counted = 0
        let start = Date()
        while !Task.isCancelled {
            let elapsed = Date().timeIntervalSince(start)
            let k = min(1, elapsed / 4.2)
            progress = CGFloat(L05RptTween.easeInOutQuad(k))
            plane = k
            counted = L05RptTween.easeOutCubic(min(1, elapsed / 0.9))
            if k >= 1 { break }
            try? await Task.sleep(nanoseconds: 16_000_000)
        }
        if Task.isCancelled { return }
        plane = 1
        counted = 1
        finished = true
        try? await Task.sleep(nanoseconds: 150_000_000)
        if Task.isCancelled { return }
        var quiet = Transaction()
        quiet.disablesAnimations = true
        withTransaction(quiet) { settled = false }
        try? await Task.sleep(nanoseconds: 16_000_000)
        withAnimation(CheinMotion.pop) { settled = true }
    }
}

enum L05RouteMath {
    /// The route lives in a 400 × 300 viewBox, fitted (meet) and centred in `size` like the prototype SVG.
    static func point(_ points: [(CGFloat, CGFloat)], at fraction: CGFloat, in size: CGSize) -> CGPoint {
        let mapped = points.map { map($0, in: size) }
        guard mapped.count > 1 else { return mapped.first ?? .zero }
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
        guard upper > lower else { return path }
        let samples = 64
        for step in 0...samples {
            let fraction = lower + (upper - lower) * CGFloat(step) / CGFloat(samples)
            let point = point(points, at: fraction, in: size)
            if step == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        return path
    }

    static func scale(in size: CGSize) -> CGFloat { min(size.width / 400, size.height / 300) }

    private static func map(_ point: (CGFloat, CGFloat), in size: CGSize) -> CGPoint {
        let scale = Self.scale(in: size)
        let dx = (size.width - 400 * scale) / 2
        let dy = (size.height - 300 * scale) / 2
        return CGPoint(x: dx + point.0 * scale, y: dy + point.1 * scale)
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
