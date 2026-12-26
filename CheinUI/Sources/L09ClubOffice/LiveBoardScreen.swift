import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// 队伍状态 (`proto/pages/clubs-b/club-live-board.js`, owner round 3 12-19): one vertical list of team cards on the
/// one dark palette (owner-1219g: operator pages use the 首页 / 设置 tokens; `r3.LIGHT` is empty). Head: ● 进行中 · topic; stat row 在路上 / 已完成 / 到场 n/m (meter); then a card per
/// team: name + status pill, ⌖ where + elapsed, the stop seals n/N, faces + 人数 · 更新时间.
/// Live: `L09LiveBoardData` for the `activityId` the director opened; refreshes every 15 s while the session runs.
struct LiveBoardScreen: View {
    /// The prototype's states (`team` = the board with 二队's full-screen detail open) plus the live `missing-param`.
    static let states = ["normal", "team", "ended", "loading", "empty", "error", "no-permission", "missing-param"]

    let state: String
    let activityID: Int?
    @State private var phase: String
    @State private var board: L09LiveBoard?
    @State private var refreshTick = 0
    @State private var refreshing = false
    /// O10: the 15 s poll and a manual refresh can overlap; only the newest reply is applied.
    @State private var sequencer = L09BoardSequencer()
    /// The team whose full-screen detail is open (owner: tap a card → full-screen modal, Close leading).
    @State private var openTeam: L09BoardTeam?
    @Environment(\.cheinLang) private var lang
    @Environment(\.office) private var office
    @Environment(\.cheinPushedPage) private var pushed
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    private var live: L09LiveBoardData? { CheinData.resolve(L09LiveBoardData.self) }

    init(state: String, activityID: Int? = nil) {
        self.state = state
        self.activityID = activityID
        let isLive = CheinData.resolve(L09LiveBoardData.self) != nil
        _phase = State(initialValue: isLive ? "loading" : state)
        if isLive {
            _board = State(initialValue: nil)
        } else {
            let sample = state == "ended" ? L09LiveBoardFixture.endedBoard : L09LiveBoardFixture.board
            _board = State(initialValue: ["normal", "team", "ended"].contains(state) ? sample : nil)
            // `team`: the prototype opens 二队 (`S.team = 't2'`) over the board.
            _openTeam = State(initialValue: state == "team" ? sample.teams.first : nil)
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                content
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, 40)
        }
        .scrollContentBackground(.hidden)
        .modifier(OfficeRefresh(action: refreshAction))
        .background(CheinColor.ground.ignoresSafeArea())
        .navigationTitle(CheinCopy(zh: "队伍状态", en: "Team status").text(lang))
        .officeTitleMode(large: true)
        .toolbar {
            if !pushed {
                ToolbarItem(placement: .officeLead) {
                    CheinBackButton { office.back() }
                }
            }
            ToolbarItem(placement: .officeTrail) {
                Button {
                    refreshTick += 1
                    Task { @MainActor in await reload(spinner: true) }
                } label: {
                    // The bar gives the glass; a disc of its own would lie inside it, cut off.
                    Image(systemName: "arrow.clockwise")
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink)
                        .rotationEffect(.degrees(refreshing && !reduceMotion ? 360 : 0))
                        .animation(refreshing && !reduceMotion ? .linear(duration: 0.8).repeatForever(autoreverses: false) : .default, value: refreshing)
                }
                .accessibilityLabel(Text(CheinCopy(zh: "刷新", en: "Refresh").text(lang)))
            }
        }
        .cheinHaptic(.light, trigger: refreshTick)
        .cheinHaptic(.selection, trigger: openTeam?.id)
        .l09TeamCover(item: $openTeam) { team in
            L09LiveBoardTeamDetail(team: team, board: board, ended: board?.ended ?? false, sample: live == nil && CheinData.samplesAllowed)
        }
        .task {
            guard live != nil else { return }
            await reload(spinner: false)
        }
        // The poll follows the board: a running board that arrives later (a retry or a pull after a failed or empty
        // first read) starts it too.
        .task(id: board?.running == true) {
            guard live != nil, board?.running == true else { return }
            while !Task.isCancelled, board?.running == true {
                try? await Task.sleep(for: .seconds(15))
                guard !Task.isCancelled else { return }
                await reload(spinner: false)
            }
        }
    }

    // MARK: Live

    /// Pull to refresh for the whole life of a live page (never switched by a mode, which would rebuild the page).
    @MainActor private var refreshAction: (@MainActor () async -> Void)? {
        guard live != nil else { return nil }
        return { await reload(spinner: false, asked: true) }
    }

    /// `asked`: the host pulled or tapped 刷新 (the 15 s poll is quiet); a failed asked read says so over the board.
    private func reload(spinner: Bool, asked: Bool = false) async {
        guard let live else {
            if spinner {
                refreshing = true
                try? await Task.sleep(for: .milliseconds(700))
                refreshing = false
                reportUpdated()
            }
            return
        }
        guard let activityID else {
            phase = "missing-param"
            return
        }
        if spinner { refreshing = true }
        let ticket = sequencer.next()
        let result: CheinLoad<L09LiveBoard> = await live.l09LiveBoard(activityID: activityID)
        // A slower, older reply must never overwrite a newer board.
        guard sequencer.accept(ticket) else { return }
        refreshing = false
        // Cancelled by leaving the page: no failure to tell.
        if Task.isCancelled, case .failed = result { return }
        if case .loaded(let value) = result,
           let line = L09BoardDiff.announcement(L09BoardDiff.changes(from: board, to: value)) {
            L09LiveAnnounce.post(line.text(lang))
        }
        if spinner, case .loaded = result { reportUpdated() }
        withAnimation(CheinMotion.push) {
            switch result {
            case .loaded(let value):
                board = value
                phase = value.teams.isEmpty ? "empty" : (value.ended ? "ended" : "normal")
            case .empty:
                board = nil
                phase = "empty"
            case .loading:
                break
            case .failed(let message):
                // Keep the last confirmed board on a failed refresh; only a first read shows the error state.
                if board != nil, spinner || asked {
                    office.report(L09RefreshKeep.failed, .error)
                }
                if board == nil {
                    switch message {
                    case L09LoadMessage.noPermission: phase = "no-permission"
                    case L09LoadMessage.missingParam: phase = "missing-param"
                    default: phase = "error"
                    }
                }
            }
        }
    }

    /// The prototype's refresh toast: 已更新 · 14:32.
    private func reportUpdated() {
        let time: String = Date().formatted(date: .omitted, time: .shortened)
        office.report(CheinCopy(zh: "已更新 · \(time)", en: "Updated · \(time)"), .success)
    }

    // MARK: Content

    @ViewBuilder private var content: some View {
        switch phase {
        case "loading":
            // `ui.skeleton('list')` — no caption on this page.
            OfficeLoading(label: CheinCopy(zh: "正在加载", en: "Loading"), showsLabel: false)
        case "error":
            OfficeStatus(
                symbol: "exclamationmark.triangle",
                title: CheinCopy(zh: "没能加载队伍", en: "Couldn’t load teams"),
                detail: CheinCopy(zh: "检查网络后重试", en: "Check your connection"),
                actionTitle: CheinCopy(zh: "重试", en: "Retry"),
                action: {
                    if live == nil {
                        // Fixture (CheinHost only): the prototype's retry lands on the board.
                        board = L09LiveBoardFixture.board
                        withAnimation(CheinMotion.push) { phase = "normal" }
                    } else {
                        Task { @MainActor in await reload(spinner: true) }
                    }
                }
            )
        case "no-permission":
            OfficeStatus(
                symbol: "lock",
                title: CheinCopy(zh: "仅导演和队长可见", en: "Directors and captains only"),
                detail: CheinCopy(zh: "你不是本场的负责人", en: "You’re not running this session")
            )
        case "missing-param":
            OfficeStatus(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "请从活动导演台进入", en: "Open this from the director desk"))
        case "empty":
            OfficeStatus(
                symbol: "person.2",
                title: CheinCopy(zh: "还没有队伍出发", en: "No teams yet"),
                detail: CheinCopy(zh: "组队后显示在这里", en: "Teams show up here once formed")
            )
        default:
            if let board { loaded(board) }
        }
    }

    @ViewBuilder private func loaded(_ board: L09LiveBoard) -> some View {
        head(board)
        stats(board)
            .padding(.top, 20)
        LazyVStack(spacing: 11) {
            ForEach(board.teams) { team in
                Button { openTeam = team } label: {
                    card(team, board: board)
                }
                .buttonStyle(OfficePressStyle())
                .accessibilityHint(Text(CheinCopy(zh: "打开队伍详情", en: "Opens the team detail").text(lang)))
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, 29)
    }

    private func statusText(_ board: L09LiveBoard) -> String {
        guard board.ended else { return CheinCopy(zh: "进行中", en: "Live").text(lang) }
        if let at = board.endedAt { return CheinCopy(zh: "已结束 · \(at)", en: "Ended · \(at)").text(lang) }
        return CheinCopy(zh: "已结束", en: "Ended").text(lang)
    }

    /// `.tsb-head`: ● 进行中 / 已结束 · time and the session's topic.
    private func head(_ board: L09LiveBoard) -> some View {
        HStack(spacing: 10) {
            HStack(spacing: 6) {
                Circle()
                    .fill(board.ended ? CheinColor.textTertiary : CheinColor.success)
                    .frame(width: 8, height: 8)
                Text(statusText(board))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
            }
            if let title = board.title, live != nil, board.topicID == nil {
                // Live without the theme's id: the title is not a link.
                Text(title)
                    .font(.chein(.subhead, weight: .medium))
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                    .foregroundStyle(CheinColor.textSecondary)
            } else if let title = board.title {
                // `.tsb-topic` → the topic page, with the theme's real id when live.
                Button {
                    office.open(board.topicID.map { (id: Int) -> String in CheinLink.to("club-topic-detail") + "?topicId=\(id)" } ?? "club-topic-detail")
                } label: {
                    HStack(spacing: 3) {
                        Text(title)
                            .font(.chein(.subhead, weight: .medium))
                            .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                        Image(systemName: "chevron.right")
                            .font(.chein(.caption, weight: .semibold))
                    }
                    .foregroundStyle(CheinColor.textSecondary)
                }
                .buttonStyle(OfficePressStyle())
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, 6)
        .accessibilityElement(children: .contain)
    }

    /// `.c7-stats`: 34 pt bold values; 在路上 (light-ink dot), 已完成 (green dot), 到场 n/m with a meter.
    private func stats(_ board: L09LiveBoard) -> some View {
        let out = board.teams.filter { $0.state == .moving || $0.state == .answering }.count
        let done = board.teams.filter { $0.state == .finished }.count
        // At accessibility sizes the three figures stack instead of squeezing.
        let layout: AnyLayout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
        return layout {
            stat(value: "\(out)", unit: nil, label: CheinCopy(zh: "在路上", en: "Out now"), dot: CheinColor.textPrimary, meter: nil)
            stat(value: "\(done)", unit: nil, label: CheinCopy(zh: "已完成", en: "Finished"), dot: CheinColor.success, meter: nil)
            if let checkedIn = board.checkedIn {
                let meter: Double? = board.expected.flatMap { $0 > 0 ? Double(checkedIn) / Double($0) : nil }
                stat(value: "\(checkedIn)", unit: board.expected.map { "/\($0)" }, label: CheinCopy(zh: "到场", en: "Checked in"), dot: nil, meter: meter)
            } else {
                Color.clear.frame(maxWidth: .infinity, maxHeight: 1)
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func stat(value: String, unit: String?, label: CheinCopy, dot: Color?, meter: Double?) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 1) {
                Text(value)
                    .font(.chein(.largeTitle, weight: .bold))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                if let unit {
                    Text(unit)
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinColor.textTertiary)
                }
            }
            .foregroundStyle(CheinColor.textPrimary)
            HStack(spacing: 6) {
                if let dot { Circle().fill(dot).frame(width: 7, height: 7) }
                Text(label.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            if let meter {
                Capsule()
                    .fill(CheinColor.textPrimary.opacity(0.08))
                    .frame(height: 4)
                    .overlay(alignment: .leading) {
                        Capsule().fill(CheinColor.success).scaleEffect(x: max(0, min(1, meter)), anchor: .leading)
                    }
                    .padding(.top, 2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func tone(_ state: L09BoardTeamState, ended: Bool) -> (CheinCopy, Color) {
        if ended && state != .finished { return (CheinCopy(zh: "未完成", en: "Unfinished"), CheinColor.textTertiary) }
        switch state {
        case .notStarted: return (CheinCopy(zh: "未出发", en: "Not started"), CheinColor.textTertiary)
        case .moving: return (CheinCopy(zh: "在路上", en: "On the way"), CheinColor.textPrimary)
        case .answering: return (CheinCopy(zh: "答题中", en: "Answering"), CheinColor.warning)
        case .finished: return (CheinCopy(zh: "已完成", en: "Finished"), CheinColor.success)
        case .paused: return (CheinCopy(zh: "已暂停", en: "Paused"), CheinColor.warning)
        }
    }

    /// `.tsb-card`: 20 pt surface card, a light-ink hairline while the team is out.
    private func card(_ team: L09BoardTeam, board: L09LiveBoard) -> some View {
        let out = !board.ended && (team.state == .moving || team.state == .answering)
        let (word, color) = tone(team.state, ended: board.ended)
        let total = team.total ?? board.stopGlyphs.count
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 10) {
                Text(team.name)
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: 5) {
                    // Finished carries a check, not only a hue; the running state keeps the dot.
                    if team.state == .finished {
                        Image(systemName: "checkmark")
                            .font(.chein(.caption, weight: .bold))
                    } else {
                        Circle().fill(color).frame(width: 6, height: 6)
                    }
                    Text(word.text(lang))
                        .font(.chein(.caption, weight: .semibold))
                }
                .foregroundStyle(color)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(color.opacity(0.16), in: Capsule())
            }
            HStack(spacing: 6) {
                CheinPin(style: .caption)
                    .foregroundStyle(CheinColor.textTertiary)
                Text(team.issue ?? team.whereText ?? placeFallback(team.state))
                    .font(.chein(.subhead))
                    .foregroundStyle(team.issue == nil ? CheinColor.textSecondary : CheinColor.warning)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let elapsed = team.elapsedText {
                    Text(elapsed)
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .monospacedDigit()
                }
            }
            .padding(.top, 10)
            HStack(spacing: 8) {
                seals(done: team.done, total: total, glyphs: board.stopGlyphs, current: out)
                Spacer(minLength: 4)
                Text("\(team.done)/\(total)")
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textSecondary)
                    .monospacedDigit()
            }
            .padding(.top, 13)
            HStack(spacing: 10) {
                if CheinData.resolve(L09LiveBoardData.self) == nil, let count = team.memberCount {
                    faces(count: count, seed: team.id)
                }
                if let line = peopleLine(team, ended: board.ended) {
                    Text(line)
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textTertiary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
                    .accessibilityHidden(true)
            }
            .padding(.top, 12)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous)
                .strokeBorder(out ? CheinColor.textPrimary.opacity(0.32) : CheinPaper.line, lineWidth: out ? 1 : 0.5)
        }
        .shadow(color: Color.black.opacity(0.12), radius: 6, y: 2)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("\(team.name), \(word.text(lang)), \(team.done)/\(total)"))
    }

    private func placeFallback(_ state: L09BoardTeamState) -> String {
        switch state {
        case .finished: CheinCopy(zh: "已到终点", en: "At the finish").text(lang)
        case .notStarted: CheinCopy(zh: "集合点", en: "Meeting point").text(lang)
        default: CheinCopy(zh: "位置未更新", en: "No position yet").text(lang)
        }
    }

    private func peopleLine(_ team: L09BoardTeam, ended: Bool) -> String? {
        let updated: String? = L09BoardText.updated(team.updatedText, lang: lang)
        guard let count = team.memberCount else { return updated }
        let people = CheinCopy(zh: "\(count) 人", en: "\(cheinCount(count, "person", "people"))").text(lang)
        if ended { return people }
        if team.state == .notStarted { return people + CheinCopy(zh: " · 未出发", en: " · not started").text(lang) }
        return [people, updated].compactMap { $0 }.joined(separator: " · ")
    }

    /// `P.r3.seals`: one 26 pt seal per stop, in the kit's `CheinMarkTone` roles: a done stop is lit (white tile, black
    /// glyph), the current stop the next one (white outline 1.5 pt, white glyph), a stop ahead unlit (dark tile, grey
    /// outline, grey glyph).
    /// Every stop as a seal when they fit the card; a long route (or a large text size) shows done / total instead.
    private func seals(done: Int, total: Int, glyphs: [String], current: Bool) -> some View {
        ViewThatFits(in: .horizontal) {
            sealRow(done: done, total: total, glyphs: glyphs, current: current)
            Text("\(min(done, total)) / \(total)")
                .font(.chein(.footnote, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(CheinColor.textSecondary)
                .accessibilityHidden(true)
        }
    }

    private func sealRow(done: Int, total: Int, glyphs: [String], current: Bool) -> some View {
        HStack(spacing: 11) {
            ForEach(0..<max(total, 0), id: \.self) { index in
                let glyph = index < glyphs.count ? glyphs[index] : "\(index + 1)"
                let stamped = index < done
                let cur = current && index == done
                Text(glyph)
                    .font(.cheinSerif(13, relativeTo: .footnote))
                    .dynamicTypeSize(.large)
                    .foregroundStyle(CheinMarkTone.glyph(stamped ? .lit : (cur ? .next : .unlit)))
                    .frame(minWidth: 26, minHeight: 26)
                    .background {
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(CheinMarkTone.tile(stamped ? .lit : (cur ? .next : .unlit)))
                    }
                    .overlay {
                        if !stamped {
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .strokeBorder(CheinMarkTone.line(cur ? .next : .unlit), lineWidth: cur ? 1.5 : 1)
                        }
                    }
            }
        }
        .accessibilityHidden(true)
    }

    /// Preview faces (`P.c7.avatars`, max 4, 28 pt, +N).
    private func faces(count: Int, seed: String) -> some View {
        let start = abs(seed.hashValue) % L09LiveBoardFixture.faces.count
        let shown = min(count, 4)
        return HStack(spacing: -8) {
            ForEach(0..<shown, id: \.self) { index in
                CheinPicture(L09LiveBoardFixture.faces[(start + index) % L09LiveBoardFixture.faces.count])
                    .frame(width: 28, height: 28)
                    .clipShape(Circle())
                    .overlay(Circle().strokeBorder(CheinColor.surface, lineWidth: 2))
            }
            if count > 4 {
                Text("+\(count - 4)")
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinColor.surface)
                    .frame(minWidth: 28, minHeight: 28)
                    .background(CheinColor.textPrimary, in: Circle())
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Team detail (E full-screen cover)

private extension View {
    /// The team detail as a full-screen cover on iOS (a sheet on macOS, which has no covers).
    @ViewBuilder
    func l09TeamCover<V: View>(item: Binding<L09BoardTeam?>, @ViewBuilder content: @escaping (L09BoardTeam) -> V) -> some View {
        #if os(iOS)
        fullScreenCover(item: item) { team in content(team) }
        #else
        sheet(item: item) { team in content(team) }
        #endif
    }
}

/// `teamCover` in `club-live-board.js`: the team's name, status · where, the stop ring with 用时, and the stop seals.
/// The member list, positions map and per-stop answers need fields the board projection doesn't carry yet, so only
/// what the board knows is shown. Close sits at `.cancellationAction` (leading).
struct L09LiveBoardTeamDetail: View {
    let team: L09BoardTeam
    let board: L09LiveBoard?
    let ended: Bool
    /// CheinHost / previews only: the prototype's map hero, 答对 and member rows (the live projection has none yet).
    var sample: Bool = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.cheinLang) private var lang
    @Environment(\.office) private var office

    private var total: Int { team.total ?? board?.stopGlyphs.count ?? 0 }
    private var detail: L09LiveBoardFixture.TeamDetail? { sample ? L09LiveBoardFixture.detail[team.id] : nil }
    private var showsMap: Bool { detail != nil && !ended }

    /// The detail's 用时 is hours:minutes (`hm` in the prototype); the card keeps the seconds.
    private func shortElapsed(_ text: String) -> String {
        let parts = text.split(separator: ":")
        return parts.count == 3 ? parts.prefix(2).joined(separator: ":") : text
    }

    private var tone: (CheinCopy, Color) {
        if ended && team.state != .finished { return (CheinCopy(zh: "未完成", en: "Unfinished"), CheinColor.textTertiary) }
        switch team.state {
        case .notStarted: return (CheinCopy(zh: "未出发", en: "Not started"), CheinColor.textTertiary)
        case .moving: return (CheinCopy(zh: "在路上", en: "On the way"), CheinColor.textPrimary)
        case .answering: return (CheinCopy(zh: "答题中", en: "Answering"), CheinColor.warning)
        case .finished: return (CheinCopy(zh: "已完成", en: "Finished"), CheinColor.success)
        case .paused: return (CheinCopy(zh: "已暂停", en: "Paused"), CheinColor.warning)
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if ended {
                        Label {
                            Text(CheinCopy(zh: "本场已结束，位置不再显示", en: "Session ended — positions hidden").text(lang))
                        } icon: {
                            Image(systemName: "lock")
                        }
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textSecondary)
                        .frame(maxWidth: .infinity, minHeight: 120)
                        .background(CheinColor.surface, in: RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous))
                        .padding(.bottom, CheinSpace.titleToContent)
                    } else if showsMap {
                        mapHero
                            .padding(.horizontal, -CheinSpace.side)
                            .padding(.top, -CheinRadius.s)
                            .padding(.bottom, CheinSpace.titleToContent)
                    }
                    Text(team.name)
                        .font(.chein(.title1, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    HStack(spacing: 6) {
                        Circle().fill(tone.1).frame(width: 7, height: 7)
                        Text(tone.0.text(lang))
                            .font(.chein(.subhead, weight: .medium))
                            .foregroundStyle(CheinColor.textPrimary)
                        if let place = team.issue ?? team.whereText {
                            Text("·").foregroundStyle(CheinColor.textTertiary)
                            Text(place)
                                .font(.chein(.subhead))
                                .foregroundStyle(team.issue == nil ? CheinColor.textSecondary : CheinColor.warning)
                                .lineLimit(2)
                        }
                    }
                    .padding(.top, 6)
                    .accessibilityElement(children: .combine)
                    HStack(alignment: .center, spacing: 28) {
                        ring
                        if let elapsed = team.elapsedText {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(shortElapsed(elapsed))
                                    .font(.chein(.largeTitle, weight: .bold))
                                    .monospacedDigit()
                                    .foregroundStyle(CheinColor.textPrimary)
                                Text(CheinCopy(zh: "用时", en: "Time").text(lang))
                                    .font(.chein(.footnote))
                                    .foregroundStyle(CheinColor.textTertiary)
                            }
                            .accessibilityElement(children: .combine)
                        }
                        if let correct = detail?.correct {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("\(correct)")
                                    .font(.chein(.largeTitle, weight: .bold))
                                    .monospacedDigit()
                                    .foregroundStyle(CheinColor.textPrimary)
                                Text(CheinCopy(zh: "答对", en: "Correct").text(lang))
                                    .font(.chein(.footnote))
                                    .foregroundStyle(CheinColor.textTertiary)
                            }
                            .accessibilityElement(children: .combine)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.top, CheinSpace.titleToContent)
                    if let detail {
                        memberList(detail)
                    } else if let count = team.memberCount {
                        Text(CheinCopy(zh: "成员", en: "Members").text(lang))
                            .font(.chein(.title3, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .padding(.top, CheinSpace.sectionTop)
                        HStack {
                            Text(CheinCopy(zh: "\(count) 人", en: "\(cheinCount(count, "person", "people"))").text(lang))
                                .font(.chein(.body))
                                .foregroundStyle(CheinColor.textPrimary)
                            Spacer(minLength: CheinSpace.side)
                            if let updated = L09BoardText.updated(team.updatedText, lang: lang) {
                                Text(updated)
                                    .font(.chein(.subhead))
                                    .foregroundStyle(CheinColor.textTertiary)
                            }
                        }
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinSpace.rowHeight)
                        .background(CheinColor.surface, in: RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous))
                        .padding(.top, CheinRadius.s)
                        .accessibilityElement(children: .combine)
                    }
                    // No stop names in the read (every name empty): no timeline (owner, 12-24).
                    if let names = board?.stopNames, names.contains(where: { !$0.isEmpty }) {
                        stopList(names)
                    }
                    Label {
                        Text(CheinCopy(zh: "仅导演和队长可见", en: "Directors and captains only").text(lang))
                    } icon: {
                        Image(systemName: "lock")
                    }
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 28)
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinRadius.s)
                .padding(.bottom, 40)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            // The map hero runs under the transparent bar, as the prototype's full-screen cover.
            .ignoresSafeArea(.container, edges: showsMap ? .top : [])
            .background(CheinColor.ground.ignoresSafeArea())
            .officeTitleMode(large: false)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: {
                        Image(systemName: "xmark")
                            .foregroundStyle(CheinColor.textPrimary)
                    }
                    .accessibilityLabel(Text(CheinCopy(zh: "关闭", en: "Close").text(lang)))
                }
                if showsMap {
                    // `.tsb-live`: 实时 · 14:32 on the bar, level with Close.
                    ToolbarItem(placement: .officeTrail) {
                        HStack(spacing: 6) {
                            Circle().fill(CheinColor.success).frame(width: 7, height: 7)
                            Text(CheinCopy(zh: "实时 · 14:32", en: "Live · 14:32").text(lang))
                                .font(.chein(.footnote, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                        }
                        .padding(.horizontal, 12)
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
    }

    /// `.tsb-lab` 站点 and the stop timeline: done, the current stop (答题 / 在路上) and the stops not reached.
    /// 路线 (club-topic-story) has no live page, so it shows in the review host only.
    private func stopList(_ names: [String]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text(CheinCopy(zh: "站点", en: "Stops").text(lang))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: CheinSpace.side)
                if sample {
                    Button {
                        dismiss()
                        office.open("club-topic-story")
                    } label: {
                        Text(CheinCopy(zh: "路线", en: "Route").text(lang))
                            .font(.chein(.subhead, weight: .semibold))
                            .foregroundStyle(CheinColor.textSecondary)
                            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum, alignment: .trailing)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(OfficePressStyle())
                }
            }
            .padding(.top, CheinSpace.sectionTop)
            VStack(spacing: 0) {
                ForEach(Array(names.enumerated()), id: \.offset) { item in
                    stopRow(index: item.offset, name: item.element)
                    if item.offset < names.count - 1 {
                        Divider().padding(.leading, CheinSpace.side + 28 + CheinRadius.s)
                    }
                }
            }
            .background(CheinColor.surface, in: RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous))
            .padding(.top, CheinRadius.s)
        }
    }

    private enum StopState { case done, current, todo }

    private func stopState(_ index: Int) -> StopState {
        if index < team.done || team.state == .finished { return .done }
        if index == team.done, team.state == .moving || team.state == .answering, !ended { return .current }
        return .todo
    }

    private func stopRow(index: Int, name: String) -> some View {
        let state: StopState = stopState(index)
        let title: String = name.isEmpty ? CheinCopy(zh: "第 \(index + 1) 站", en: "Stop \(index + 1)").text(lang) : name
        let sub: CheinCopy
        switch state {
        case .done: sub = CheinCopy(zh: "已完成", en: "Done")
        case .current: sub = team.state == .answering ? CheinCopy(zh: "正在答题", en: "Answering now") : CheinCopy(zh: "在路上", en: "On the way")
        case .todo: sub = CheinCopy(zh: "未到", en: "Not reached")
        }
        return HStack(alignment: .center, spacing: CheinRadius.s) {
            ZStack {
                Circle()
                    .fill(state == .done ? CheinColor.textPrimary : Color.clear)
                Circle()
                    .strokeBorder(state == .todo ? CheinColor.separator : CheinColor.textPrimary, lineWidth: state == .current ? 2 : 1)
                Text("\(index + 1)")
                    .font(.chein(.caption, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(state == .done ? CheinColor.ground : (state == .todo ? CheinColor.textTertiary : CheinColor.textPrimary))
            }
            .frame(width: 28, height: 28)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.chein(.body, weight: state == .current ? .semibold : .regular))
                    .foregroundStyle(state == .todo ? CheinColor.textSecondary : CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(sub.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(state == .current && team.state == .answering ? CheinColor.warning : CheinColor.textTertiary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinRadius.s)
        .frame(minHeight: CheinSpace.rowHeight)
        .accessibilityElement(children: .combine)
    }

    /// `.tsb-hero`: the system map with the team's route and faces (fixture only; the live projection carries no positions).
    private var mapHero: some View {
        L09LiveBoardMapHero(done: team.done, faces: detail?.members.map(\.face) ?? [])
    }

    /// `.tsb-group`: one row per member — face, name (+ 队长), minutes since the last position · near the stop.
    private func memberList(_ detail: L09LiveBoardFixture.TeamDetail) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(CheinCopy(zh: "成员", en: "Members").text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.top, CheinSpace.sectionTop)
                .padding(.bottom, CheinRadius.s)
            VStack(spacing: 0) {
                ForEach(Array(detail.members.enumerated()), id: \.offset) { index, member in
                    memberRow(member, place: detail.place, first: index == 0)
                }
            }
            .background(CheinColor.surface, in: RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous))
        }
    }

    private func memberRow(_ member: L09LiveBoardFixture.Member, place: CheinCopy, first: Bool) -> some View {
        HStack(spacing: 12) {
            OfficeMark(name: member.name.zh, diameter: 44, avatar: member.face)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(member.name.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                    if member.leader {
                        Text(CheinCopy(zh: "队长", en: "Captain").text(lang))
                            .font(.chein(.caption, weight: .semibold))
                            .foregroundStyle(CheinPaper.onPrimary)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(CheinColor.textPrimary, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                    }
                }
                Text(memberLine(member, place: place).text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(member.ago < 0 && !ended ? CheinColor.warning : CheinColor.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "chevron.right")
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textTertiary)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: 68)
        .overlay(alignment: .top) {
            if !first {
                Rectangle().fill(CheinColor.textPrimary.opacity(0.10)).frame(height: 0.5).padding(.leading, 72)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func memberLine(_ member: L09LiveBoardFixture.Member, place: CheinCopy) -> CheinCopy {
        if ended { return CheinCopy(zh: "本场已结束", en: "Session ended") }
        if member.ago < 0 { return CheinCopy(zh: "未共享位置", en: "Location off") }
        return CheinCopy(zh: "\(member.ago) 分钟前 · \(place.zh)", en: "\(member.ago) min ago · \(place.en)")
    }

    /// `P.c7.ring`: done / total on a 30 pt-radius arc, green when finished, light ink otherwise.
    private var ring: some View {
        let progress = total > 0 ? Double(team.done) / Double(total) : 0
        return ZStack {
            Circle().stroke(CheinColor.textPrimary.opacity(0.10), lineWidth: 8)
            Circle()
                .trim(from: 0, to: max(0, min(1, progress)))
                .stroke(team.state == .finished ? CheinColor.success : CheinColor.textPrimary, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                .rotationEffect(.degrees(-90))
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text("\(team.done)")
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                Text("/\(total)")
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            .monospacedDigit()
        }
        .frame(width: 68, height: 68)
        .accessibilityElement()
        .accessibilityLabel(Text(CheinCopy(zh: "完成 \(team.done) / \(total) 站", en: "\(team.done) of \(cheinCount(total, "stop", "stops"))").text(lang)))
    }
}

#Preview("club-live-board") {
    NavigationStack { LiveBoardScreen(state: "normal") }
}

#Preview("club-live-board · team") {
    NavigationStack { LiveBoardScreen(state: "team") }
}

#Preview("club-live-board · ended") {
    NavigationStack { LiveBoardScreen(state: "ended") }
}


/// VoiceOver line for what changed on a live refresh (status lives on the cards; this only speaks the change).
enum L09LiveAnnounce {
    @MainActor static func post(_ text: String) {
        #if canImport(UIKit)
        UIAccessibility.post(notification: .announcement, argument: text)
        #endif
    }
}

/// Server texts on 队伍状态.
enum L09BoardText {
    /// The server's 更新时间 line (`1 分钟前`): not in the English page when it is Chinese.
    static func updated(_ text: String?, lang: CheinLang) -> String? {
        guard let shown = L09OfficeTime.present(text) else { return nil }
        if lang == .en && L09EventOpsText.hasChinese(shown) { return nil }
        return shown
    }
}
