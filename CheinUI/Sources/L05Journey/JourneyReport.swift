import SwiftUI
import CheinDesign

struct L05RankBoard: View {
    @Environment(\.l05) private var l05
    @Environment(\.cheinLang) private var lang
    @State private var team = false

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            HStack(spacing: CheinRadius.xs) {
                CheinChip(CheinCopy(zh: "全体", en: "Everyone").text(lang), isOn: !team) { team = false }
                CheinChip(CheinCopy(zh: "队内", en: "In team").text(lang), isOn: team) { team = true }
            }
            if team {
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
                    L05Text(copy: person.name, style: .body, weight: .semibold)
                    if let subtitle {
                        L05Text(copy: subtitle, style: .footnote, color: CheinColor.textSecondary)
                    }
                }
                Spacer(minLength: CheinRadius.xs)
                Text("\(person.score)")
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textSecondary)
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
                L05Text(copy: L05Roster.third.name, style: .body, weight: .semibold)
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
        .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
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
    @State private var sheet: ReportSheet?
    @State private var share = false
    @State private var toast: CheinCopy?

    private enum ReportSheet: String, Identifiable {
        case rank, memory, photo
        var id: String { rawValue }
    }

    private var pageTitle: CheinCopy { CheinCopy(zh: "本局战报", en: "This round's report") }
    private var headline: CheinCopy {
        state == "legacy" ? CheinCopy(zh: "主题记录", en: "Theme records") : pageTitle
    }
    private var inProgress: Bool { state == "in-progress" }
    private var blocked: Bool {
        ["loading", "missing-param", "signed-out", "gone", "no-permission", "error"].contains(state)
    }

    var body: some View {
        L05Screen(title: pageTitle) {
            ScrollView {
                VStack(spacing: 0) {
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
        .sheet(isPresented: $share) {
            L05ShareSheet { outcome in
                share = false
                toast = outcome
            }
            .l05Detent(full: false)
        }
        .sheet(item: $sheet) { item in
            sheetBody(item)
                .l05Detent(full: item != .photo)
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
        default:
            L05Status(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "战报暂未加载", en: "Battle report hasn't loaded"), actionTitle: CheinCopy(zh: "重新加载", en: "Reload")) { state = "normal" }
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
                ) { sheet = .rank }
                L05Cell(title: CheinCopy(zh: "提示扣减", en: "Hint deduction"), value: CheinCopy(zh: "−30 分", en: "−30 pts"))
                if state != "legacy" {
                    L05Cell(title: CheinCopy(zh: "主题背包", en: "Theme backpack"), value: CheinCopy(zh: "2 件道具 · 1 张券", en: "2 items · 1 coupon"))
                    L05Cell(title: CheinCopy(zh: "本局回忆", en: "This round's memories"), chevron: true) { sheet = .memory }
                }
                L05Cell(title: CheinCopy(zh: "同行席位", en: "Companion seat"), chevron: true) {
                    l05.open(CheinLink.to("journey-seats"))
                }
            }
            .padding(.top, CheinSpace.cardGap)
            L05Section(title: CheinCopy(zh: "节点", en: "Stop"))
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
            stat(inProgress ? "—" : "1:42", CheinCopy(zh: "用时", en: "Time taken"), dim: inProgress)
            stat(inProgress ? "420" : "905", CheinCopy(zh: "解谜分", en: "Puzzle score"), dim: false)
        }
        .padding(.vertical, CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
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
            if node.photo { sheet = .photo }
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
                    L05Text(copy: node.name, style: .body, weight: .semibold)
                    L05Text(copy: node.kind, style: .footnote, color: CheinColor.textSecondary)
                }
                Spacer(minLength: CheinRadius.xs)
                Text("+\(node.score)")
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textSecondary)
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
                CheinButton(CheinCopy(zh: "刷新结果", en: "Refresh results").text(lang), kind: .secondary) {
                    toast = CheinCopy(zh: "已是最新结果", en: "Results are up to date")
                }
            } else {
                HStack(spacing: CheinSpace.cardGap) {
                    CheinButton(CheinCopy(zh: "结算", en: "Checkout").text(lang), kind: .secondary) {
                        l05.open(CheinLink.to("journey-settle"))
                    }
                    CheinButton(CheinCopy(zh: "分享", en: "Share").text(lang)) { share = true }
                }
            }
        }
    }

    @ViewBuilder
    private func sheetBody(_ item: ReportSheet) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                switch item {
                case .rank:
                    L05Text(copy: CheinCopy(zh: "榜单", en: "Leaderboard"), style: .title3, weight: .bold, align: .center)
                        .frame(maxWidth: .infinity)
                    L05RankBoard()
                case .memory:
                    L05Text(copy: CheinCopy(zh: "本局回忆", en: "This round's memories"), style: .title3, weight: .bold, align: .center)
                        .frame(maxWidth: .infinity)
                    L05Text(copy: CheinCopy(zh: "探索者 · 阿柚 · 小北", en: "Explorer · A-You · Xiao Bei"), style: .subhead, color: CheinColor.textSecondary)
                    ForEach(Array(L05Memories.beats.enumerated()), id: \.offset) { _, beat in
                        memoryRow(beat)
                    }
                case .photo:
                    RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous)
                        .fill(L05Tone.color(0))
                        .frame(height: CheinSpace.rowHeight * 3)
                        .overlay {
                            Image(systemName: "photo")
                                .font(.chein(.largeTitle))
                                .foregroundStyle(CheinColor.textPrimary)
                        }
                        .accessibilityLabel(Text(CheinCopy(zh: "节点照片", en: "Stop photo").text(lang)))
                    CheinButton(CheinCopy(zh: "关闭", en: "Close").text(lang), kind: .secondary) { sheet = nil }
                }
            }
            .padding(CheinSpace.side)
        }
        .background(CheinColor.ground)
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
