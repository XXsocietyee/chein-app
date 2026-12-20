import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI

/// 队伍状态 (`proto/pages/clubs-b/club-live-board.js`, owner round 3 12-19): one vertical list of team cards on the
/// light paper set (`r3.LIGHT`). Head: ● 进行中 · topic; stat row 在路上 / 已完成 / 到场 n/m (meter); then a card per
/// team: name + status pill, ⌖ where + elapsed, the stop seals n/N, faces + 人数 · 更新时间.
/// Live: `L09LiveBoardData` for the `activityId` the director opened; refreshes every 15 s while the session runs.
struct LiveBoardScreen: View {
    static let states = ["normal", "ended", "empty", "loading", "error", "no-permission", "missing-param"]

    let state: String
    let activityID: Int?
    @State private var phase: String
    @State private var board: L09LiveBoard?
    @State private var refreshTick = 0
    @State private var refreshing = false
    @Environment(\.cheinLang) private var lang
    @Environment(\.office) private var office
    @Environment(\.cheinPushedPage) private var pushed
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var live: L09LiveBoardData? { CheinData.resolve(L09LiveBoardData.self) }

    init(state: String, activityID: Int? = nil) {
        self.state = state
        self.activityID = activityID
        let isLive = CheinData.resolve(L09LiveBoardData.self) != nil
        _phase = State(initialValue: isLive ? "loading" : state)
        if isLive {
            _board = State(initialValue: nil)
        } else {
            var sample = L09LiveBoardFixture.board
            if state == "ended" {
                sample = L09LiveBoard(title: sample.title, running: false, ended: true, stopGlyphs: sample.stopGlyphs,
                                      teams: sample.teams, checkedIn: sample.checkedIn, expected: sample.expected)
            }
            _board = State(initialValue: ["normal", "ended"].contains(state) ? sample : nil)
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
        .background(CheinPaperLight.ground.ignoresSafeArea())
        .environment(\.colorScheme, .light)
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
                    Image(systemName: "arrow.clockwise")
                        .rotationEffect(.degrees(refreshing && !reduceMotion ? 360 : 0))
                        .animation(refreshing && !reduceMotion ? .linear(duration: 0.8).repeatForever(autoreverses: false) : .default, value: refreshing)
                }
                .buttonStyle(CheinPaperCircleStyle(fill: CheinPaperLight.glass, ink: CheinPaperLight.ink))
                .accessibilityLabel(Text(CheinCopy(zh: "刷新", en: "Refresh").text(lang)))
            }
        }
        .cheinHaptic(.light, trigger: refreshTick)
        .task {
            guard live != nil else { return }
            await reload(spinner: false)
            while !Task.isCancelled, board?.running == true {
                try? await Task.sleep(for: .seconds(15))
                guard !Task.isCancelled else { return }
                await reload(spinner: false)
            }
        }
    }

    // MARK: Live

    private func reload(spinner: Bool) async {
        guard let live else {
            if spinner {
                refreshing = true
                try? await Task.sleep(for: .milliseconds(700))
                refreshing = false
            }
            return
        }
        guard let activityID else {
            phase = "missing-param"
            return
        }
        if spinner { refreshing = true }
        let result: CheinLoad<L09LiveBoard> = await live.l09LiveBoard(activityID: activityID)
        refreshing = false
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

    // MARK: Content

    @ViewBuilder private var content: some View {
        switch phase {
        case "loading":
            skeleton
        case "error":
            status("exclamationmark.triangle", CheinCopy(zh: "队伍状态没能加载", en: "Couldn't load team status"),
                   action: CheinCopy(zh: "重新加载", en: "Reload")) { Task { @MainActor in await reload(spinner: true) } }
        case "no-permission":
            status("lock", CheinCopy(zh: "仅导演和主理人可查看", en: "Directors and owners only"))
        case "missing-param":
            status("exclamationmark.triangle", CheinCopy(zh: "请从活动导演台进入", en: "Open this from the director desk"))
        case "empty":
            status("person.3", CheinCopy(zh: "还没有队伍签到", en: "No team has checked in yet"))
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
                card(team, board: board)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 29)
        if board.ended {
            Label {
                Text(CheinCopy(zh: "本场已结束，位置不再显示", en: "Session ended — positions hidden").text(lang))
            } icon: {
                Image(systemName: "lock")
            }
            .font(.chein(.footnote))
            .foregroundStyle(CheinPaperLight.ink3)
            .frame(maxWidth: .infinity)
            .padding(.top, 24)
        }
    }

    /// `.tsb-head`: ● 进行中 / 已结束 and the session's topic.
    private func head(_ board: L09LiveBoard) -> some View {
        HStack(spacing: 10) {
            HStack(spacing: 6) {
                Circle()
                    .fill(board.ended ? CheinPaperLight.ink3 : CheinPaperLight.green)
                    .frame(width: 8, height: 8)
                Text((board.ended ? CheinCopy(zh: "已结束", en: "Ended") : CheinCopy(zh: "进行中", en: "Live")).text(lang))
                    .font(.chein(.subhead, weight: .medium))
                    .foregroundStyle(CheinPaperLight.ink)
            }
            if let title = board.title {
                Text(title)
                    .font(.chein(.subhead, weight: .medium))
                    .foregroundStyle(CheinPaperLight.ink2)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 6)
        .accessibilityElement(children: .combine)
    }

    /// `.c7-stats`: 34 pt bold values; 在路上 (vermilion dot), 已完成 (green dot), 到场 n/m with a meter.
    private func stats(_ board: L09LiveBoard) -> some View {
        let out = board.teams.filter { $0.state == .moving || $0.state == .answering }.count
        let done = board.teams.filter { $0.state == .finished }.count
        return HStack(alignment: .top, spacing: 12) {
            stat(value: "\(out)", unit: nil, label: CheinCopy(zh: "在路上", en: "Out now"), dot: CheinPaperLight.seal, meter: nil)
            stat(value: "\(done)", unit: nil, label: CheinCopy(zh: "已完成", en: "Finished"), dot: CheinPaperLight.green, meter: nil)
            if let checkedIn = board.checkedIn {
                let meter: Double? = board.expected.flatMap { $0 > 0 ? Double(checkedIn) / Double($0) : nil }
                stat(value: "\(checkedIn)", unit: board.expected.map { "/\($0)" }, label: CheinCopy(zh: "到场", en: "Checked in"), dot: nil, meter: meter)
            } else {
                Color.clear.frame(maxWidth: .infinity, maxHeight: 1)
            }
        }
        .padding(.horizontal, 20)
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
                        .foregroundStyle(CheinPaperLight.ink3)
                }
            }
            .foregroundStyle(CheinPaperLight.ink)
            HStack(spacing: 6) {
                if let dot { Circle().fill(dot).frame(width: 7, height: 7) }
                Text(label.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinPaperLight.ink3)
            }
            if let meter {
                Capsule()
                    .fill(CheinPaperLight.ink.opacity(0.08))
                    .frame(height: 4)
                    .overlay(alignment: .leading) {
                        Capsule().fill(CheinPaperLight.meter).scaleEffect(x: max(0, min(1, meter)), anchor: .leading)
                    }
                    .padding(.top, 2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func tone(_ state: L09BoardTeamState, ended: Bool) -> (CheinCopy, Color) {
        if ended && state != .finished { return (CheinCopy(zh: "未完成", en: "Unfinished"), CheinPaperLight.ink3) }
        switch state {
        case .notStarted: return (CheinCopy(zh: "未出发", en: "Not started"), CheinPaperLight.ink3)
        case .moving: return (CheinCopy(zh: "在路上", en: "On the way"), CheinPaperLight.seal)
        case .answering: return (CheinCopy(zh: "答题中", en: "Answering"), CheinPaperLight.orange)
        case .finished: return (CheinCopy(zh: "已完成", en: "Finished"), CheinPaperLight.green)
        case .paused: return (CheinCopy(zh: "已暂停", en: "Paused"), CheinPaperLight.orange)
        }
    }

    /// `.tsb-card`: 22 pt cream card, a vermilion hairline while the team is out.
    private func card(_ team: L09BoardTeam, board: L09LiveBoard) -> some View {
        let out = !board.ended && (team.state == .moving || team.state == .answering)
        let (word, color) = tone(team.state, ended: board.ended)
        let total = team.total ?? board.stopGlyphs.count
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 10) {
                Text(team.name)
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinPaperLight.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: 5) {
                    Circle().fill(color).frame(width: 6, height: 6)
                    Text(word.text(lang))
                        .font(.chein(.caption, weight: .semibold))
                }
                .foregroundStyle(color)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(color.opacity(0.16), in: Capsule())
            }
            HStack(spacing: 6) {
                Image(systemName: "mappin")
                    .font(.chein(.caption))
                    .foregroundStyle(CheinPaperLight.ink3)
                Text(team.issue ?? team.whereText ?? placeFallback(team.state))
                    .font(.chein(.subhead))
                    .foregroundStyle(team.issue == nil ? CheinPaperLight.ink2 : CheinPaperLight.orange)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(team.elapsedText ?? "—")
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinPaperLight.ink)
                    .monospacedDigit()
            }
            .padding(.top, 10)
            HStack(spacing: 8) {
                seals(done: team.done, total: total, glyphs: board.stopGlyphs, current: out)
                Spacer(minLength: 4)
                Text("\(team.done)/\(total)")
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinPaperLight.ink2)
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
                        .foregroundStyle(CheinPaperLight.ink3)
                }
                Spacer(minLength: 0)
            }
            .padding(.top, 12)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinPaperLight.card, in: RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous)
                .strokeBorder(out ? CheinPaperLight.seal.opacity(0.32) : CheinPaperLight.line, lineWidth: out ? 1 : 0.5)
        }
        .shadow(color: CheinPaperLight.ink.opacity(0.05), radius: 6, y: 2)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("\(team.name), \(word.text(lang)), \(team.done)/\(total)"))
    }

    private func placeFallback(_ state: L09BoardTeamState) -> String {
        switch state {
        case .finished: CheinCopy(zh: "已到终点", en: "At the finish").text(lang)
        case .notStarted: CheinCopy(zh: "集合点", en: "Meeting point").text(lang)
        default: "—"
        }
    }

    private func peopleLine(_ team: L09BoardTeam, ended: Bool) -> String? {
        guard let count = team.memberCount else { return team.updatedText }
        let people = CheinCopy(zh: "\(count) 人", en: "\(count) people").text(lang)
        if ended { return people }
        if team.state == .notStarted { return people + CheinCopy(zh: " · 未出发", en: " · not started").text(lang) }
        return [people, team.updatedText].compactMap { $0 }.joined(separator: " · ")
    }

    /// `P.r3.seals`: one 26 pt seal per stop — filled vermilion when done, outlined vermilion for the current stop,
    /// faint outline ahead.
    private func seals(done: Int, total: Int, glyphs: [String], current: Bool) -> some View {
        HStack(spacing: 11) {
            ForEach(0..<max(total, 0), id: \.self) { index in
                let glyph = index < glyphs.count ? glyphs[index] : "\(index + 1)"
                let stamped = index < done
                let cur = current && index == done
                Text(glyph)
                    .font(.cheinSerif(13, relativeTo: .footnote))
                    .dynamicTypeSize(.large)
                    .foregroundStyle(stamped ? CheinPaperLight.onSeal : (cur ? CheinPaperLight.seal : CheinPaperLight.ink3))
                    .frame(minWidth: 26, minHeight: 26)
                    .background {
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(stamped ? CheinPaperLight.seal : Color.clear)
                    }
                    .overlay {
                        if !stamped {
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .strokeBorder(cur ? CheinPaperLight.seal : CheinPaperLight.ink3.opacity(0.35), lineWidth: cur ? 1.5 : 1)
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
                    .overlay(Circle().strokeBorder(CheinPaperLight.card, lineWidth: 2))
            }
            if count > 4 {
                Text("+\(count - 4)")
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinPaperLight.card)
                    .frame(minWidth: 28, minHeight: 28)
                    .background(CheinPaperLight.ink, in: Circle())
            }
        }
        .accessibilityHidden(true)
    }

    private var skeleton: some View {
        VStack(alignment: .leading, spacing: 11) {
            RoundedRectangle(cornerRadius: 6).fill(CheinPaperLight.line).frame(width: 180, height: 18)
            HStack(spacing: 12) {
                ForEach(0..<3, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: 8).fill(CheinPaperLight.line).frame(height: 60)
                }
            }
            .padding(.top, 10)
            ForEach(0..<3, id: \.self) { _ in
                RoundedRectangle(cornerRadius: CheinRadius.card).fill(CheinPaperLight.card).frame(height: 170)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 6)
        .accessibilityElement()
        .accessibilityLabel(Text(CheinCopy(zh: "正在加载", en: "Loading").text(lang)))
    }

    private func status(_ symbol: String, _ title: CheinCopy, action: CheinCopy? = nil, run: (() -> Void)? = nil) -> some View {
        VStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.chein(.title2))
                .foregroundStyle(CheinPaperLight.ink2)
                .frame(width: 58, height: 58)
                .background(CheinPaperLight.card, in: Circle())
                .accessibilityHidden(true)
            Text(title.text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinPaperLight.ink)
                .multilineTextAlignment(.center)
            if let action, let run {
                Button(action: run) {
                    Text(action.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinPaperLight.card)
                        .padding(.horizontal, 22)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinPaperLight.ink, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 60)
        .padding(.horizontal, 20)
    }
}

#Preview("club-live-board") {
    NavigationStack { LiveBoardScreen(state: "normal") }
}

#Preview("club-live-board · ended") {
    NavigationStack { LiveBoardScreen(state: "ended") }
}
