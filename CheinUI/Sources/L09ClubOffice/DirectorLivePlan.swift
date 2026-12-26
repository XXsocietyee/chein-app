import CheinDesign
import CheinRoute
import Foundation

// MARK: - club-director live: what the page shows for a desk (no SwiftUI, unit-tested)
//
// The approved page's parts with the server's data. A control of the design shows only when the desk lists it
// (`L09DirDesk.controls`: `availableActions` plus `PlayDirectorProjection.allows`); a part with no server behind it
// (商家 / 邀请商家, 成员 with phones, 团码, 核销 numbers, 主题 card, 接下来, 场次系列, the 更多 switches, 结束主题)
// has no entry in the live page.

public enum L09DirLivePlan {
    /// What the foot's primary does.
    enum Foot: Equatable {
        case prepare
        case finish
        case recap
    }

    /// One 现场 tool row and what it opens.
    enum Tool: Equatable {
        case liveBoard, teams, unlock, roles, incidents, broadcast
    }

    static func heroStatus(_ stage: L09DirStage) -> CheinCopy {
        switch stage {
        case .notStarted: CheinCopy(zh: "已确认", en: "Confirmed")
        case .preparing: CheinCopy(zh: "准备中", en: "Preparing")
        case .running: CheinCopy(zh: "进行中", en: "Live")
        case .paused: CheinCopy(zh: "已暂停", en: "Paused")
        case .ended: CheinCopy(zh: "已结束", en: "Ended")
        }
    }

    /// The foot's primary for the stage (H3 开始准备, H4 结束活动, H5 查看结算报告); nil when the server offers none.
    static func foot(_ desk: L09DirDesk) -> Foot? {
        switch desk.stage {
        case .notStarted: return desk.controls.contains(.prepare) ? .prepare : nil
        case .preparing: return nil
        case .running, .paused: return desk.controls.contains(.finish) ? .finish : nil
        case .ended: return desk.recap != nil ? .recap : nil
        }
    }

    static func footTitle(_ foot: Foot) -> CheinCopy {
        switch foot {
        case .prepare: CheinCopy(zh: "开始准备", en: "Start preparing")
        case .finish: CheinCopy(zh: "结束活动", en: "End event")
        case .recap: CheinCopy(zh: "查看结算报告", en: "View settlement report")
        }
    }

    /// The hero shortcuts with something behind them: none. 商家, 成员 and 团码 have no server; 更多 would hold only
    /// 退出与暂停规则, which the bottom bar already opens (编辑主题内容 needs an edit right the read doesn't carry).
    static func rounds(_ desk: L09DirDesk) -> [L09DirRound] { [] }

    /// 现场 (running and paused): the tools the desk can back, in the design's order.
    static func tools(_ desk: L09DirDesk) -> [Tool] {
        guard desk.stage == .running || desk.stage == .paused else { return [] }
        var tools: [Tool] = []
        if !desk.teams.isEmpty { tools.append(.liveBoard); tools.append(.teams) }
        if desk.controls.contains(.unlock), !desk.chapters.isEmpty { tools.append(.unlock) }
        if !desk.members.isEmpty, desk.controls.contains(.assign) || desk.controls.contains(.takeover) { tools.append(.roles) }
        if !desk.incidents.isEmpty { tools.append(.incidents) }
        if desk.controls.contains(.broadcast) { tools.append(.broadcast) }
        return tools
    }

    static func toolTitle(_ tool: Tool) -> CheinCopy {
        switch tool {
        case .liveBoard: CheinCopy(zh: "队伍状态", en: "Team status")
        case .teams: CheinCopy(zh: "队伍进度", en: "Team progress")
        case .unlock: CheinCopy(zh: "手动解锁章节", en: "Unlock a chapter")
        case .roles: CheinCopy(zh: "角色分配", en: "Role assignment")
        case .incidents: CheinCopy(zh: "现场事件", en: "On-site events")
        case .broadcast: CheinCopy(zh: "定向广播", en: "Targeted broadcast")
        }
    }

    static func toolSymbol(_ tool: Tool) -> String {
        switch tool {
        case .liveBoard: "person.3"
        case .teams: "clock"
        case .unlock: "square"
        case .roles: "pencil"
        case .incidents: "info.circle"
        case .broadcast: "megaphone"
        }
    }

    static func toolValue(_ tool: Tool, _ desk: L09DirDesk) -> CheinCopy? {
        switch tool {
        case .liveBoard:
            return CheinCopy(zh: "\(desk.teams.count) 队", en: "\(cheinCount(desk.teams.count, "team", "teams"))")
        case .teams:
            let done = desk.teams.filter { $0.state == .completed }.count
            return CheinCopy(zh: "\(done) / \(desk.teams.count) 完成", en: "\(done) / \(desk.teams.count) done")
        case .unlock:
            guard let title = desk.chapters.first?.title else { return nil }
            return CheinCopy(zh: title, en: title)
        case .roles:
            let open = unassigned(desk)
            return open > 0 ? CheinCopy(zh: "\(open) 人待分配", en: "\(open) unassigned") : nil
        case .incidents:
            return CheinCopy(zh: "\(desk.incidents.count)", en: "\(desk.incidents.count)")
        case .broadcast:
            return nil
        }
    }

    static func unassigned(_ desk: L09DirDesk) -> Int { desk.members.filter { $0.roleCode == nil }.count }

    /// A team's place when the server sent no name (never its id).
    static func teamName(_ team: L09DirTeamLive, index: Int) -> CheinCopy {
        if let name = team.name { return CheinCopy(zh: name, en: name) }
        return CheinCopy(zh: "第 \(index + 1) 队", en: "Team \(index + 1)")
    }

    static func stationName(_ station: L09DirStationLive, index: Int) -> CheinCopy {
        let name = station.name ?? ""
        return name.isEmpty
            ? CheinCopy(zh: "第 \(index + 1) 站", en: "Stop \(index + 1)")
            : CheinCopy(zh: "第 \(index + 1) 站 \(name)", en: "Stop \(index + 1) \(name)")
    }

    // MARK: D1 准备总览

    static func stationReady(_ station: L09DirStationLive) -> Bool { station.state == .ready || station.state == .active }

    static func prepStops(_ desk: L09DirDesk) -> [L09DirLine] {
        desk.stations.enumerated().map { (pair: (offset: Int, element: L09DirStationLive)) -> L09DirLine in
            let station = pair.element
            let value: CheinCopy
            let tone: L09DirTone
            switch station.state {
            case .ready, .active: value = CheinCopy(zh: "已准备", en: "Ready"); tone = .ok
            case .paused: value = CheinCopy(zh: "已暂停", en: "Paused"); tone = .warn
            case .closed: value = CheinCopy(zh: "已关闭", en: "Closed"); tone = .plain
            case .invited, .accepted, .unknown: value = CheinCopy(zh: "未准备", en: "Not ready"); tone = .warn
            }
            return L09DirLine(id: pair.offset, title: stationName(station, index: pair.offset), value: value, tone: tone)
        }
    }

    /// 队伍与角色: 已组队 → 队伍进度, 角色已分配 / 待分配 → 角色分配 (ids 0–3 as the HTML's rows).
    static func prepTeams(_ desk: L09DirDesk) -> [L09DirLine] {
        let people = desk.teams.compactMap(\.memberCount).reduce(0, +)
        let assigned = desk.members.filter { $0.roleCode != nil }.count
        let open = unassigned(desk)
        let unsynced = desk.members.filter { $0.roleCode != nil && !$0.confirmed }.count
        var lines: [L09DirLine] = [
            L09DirLine(id: 0, title: CheinCopy(zh: "已组队", en: "Teams formed"),
                       value: CheinCopy(zh: "\(desk.teams.count) 队 / \(people) 人", en: "\(cheinCount(desk.teams.count, "team", "teams")) / \(people)"))
        ]
        if !desk.members.isEmpty {
            lines.append(L09DirLine(id: 1, title: CheinCopy(zh: "角色已分配", en: "Roles assigned"), value: CheinCopy(zh: "\(assigned) 人", en: "\(assigned)")))
            lines.append(L09DirLine(id: 2, title: CheinCopy(zh: "待分配", en: "To assign"), value: CheinCopy(zh: "\(open) 人", en: "\(open)"),
                                    tone: open > 0 ? .warn : .plain))
            lines.append(L09DirLine(id: 3, title: CheinCopy(zh: "成员待同步", en: "Members to sync"), value: CheinCopy(zh: "\(unsynced) 人", en: "\(unsynced)")))
        }
        return lines
    }

    /// The warn line under 开始活动: unready stops first, else the server's first readiness line.
    static func prepWarn(_ desk: L09DirDesk) -> CheinCopy? {
        let open = desk.stations.filter { !stationReady($0) }.count
        if open > 0 { return CheinCopy(zh: "还有 \(open) 个站点未准备", en: open == 1 ? "1 stop isn't ready yet" : "\(open) stops aren't ready yet") }
        // The readiness line says what is missing; it is Chinese, so the English page keeps our own.
        if let line = desk.blockers.first { return L09Reason.words(line, else: CheinCopy(zh: "开始条件未满足", en: "Not ready to start yet")) }
        return nil
    }

    // MARK: D5 队伍进度

    static func teamRows(_ desk: L09DirDesk) -> [L09DirSheetRow] {
        desk.teams.enumerated().map { (pair: (offset: Int, element: L09DirTeamLive)) -> L09DirSheetRow in
            let team = pair.element
            let people: String = team.memberCount.map { "\($0) 人" } ?? ""
            let peopleEn: String = team.memberCount.map { "\($0)" } ?? ""
            let state = teamState(team)
            let sub = CheinCopy(zh: [people, state.zh].filter { !$0.isEmpty }.joined(separator: " · "),
                                en: [peopleEn, state.en].filter { !$0.isEmpty }.joined(separator: " · "))
            let value: CheinCopy
            if let done = team.done, let total = team.total {
                value = CheinCopy(zh: "\(done) / \(total) 站", en: "\(done) / \(total) stops")
            } else {
                // Unknown progress: no value, never a dash.
                value = CheinCopy(zh: "", en: "")
            }
            let tone: L09DirTone
            switch team.state {
            case .completed: tone = .ok
            case .blocked, .paused, .error: tone = .warn
            default: tone = .plain
            }
            return L09DirSheetRow(id: team.id, title: teamName(team, index: pair.offset), subtitle: sub, value: value, tone: tone)
        }
    }

    /// What holds the team up, when the read says so (on the Chinese page), else our word for its state.
    static func teamState(_ team: L09DirTeamLive) -> CheinCopy {
        L09Reason.words(team.issue, else: stateWord(team))
    }

    private static func stateWord(_ team: L09DirTeamLive) -> CheinCopy {
        switch team.state {
        case .preparing: return CheinCopy(zh: "准备中", en: "Preparing")
        case .running: return CheinCopy(zh: "进行中", en: "In progress")
        case .completed: return CheinCopy(zh: "已完成", en: "Finished")
        case .blocked: return CheinCopy(zh: "受阻", en: "Blocked")
        case .paused: return CheinCopy(zh: "已暂停", en: "Paused")
        case .error: return CheinCopy(zh: "异常", en: "Needs attention")
        case .unknown: return CheinCopy(zh: "待确认", en: "To confirm")
        }
    }

    /// 队伍协作: 同队待分配成员 and 回执待同步.
    static func collaboration(_ desk: L09DirDesk) -> [L09DirSheetRow] {
        let open = unassigned(desk)
        let waiting = desk.broadcasts.filter { $0.delivery == .sending || $0.delivery == .unknown }.count
        return [
            L09DirSheetRow(id: "unassigned", title: CheinCopy(zh: "同队待分配成员", en: "Teammates without a role"),
                           value: CheinCopy(zh: "\(open) 人", en: "\(open)")),
            L09DirSheetRow(id: "receipts", title: CheinCopy(zh: "回执待同步", en: "Receipts to sync"),
                           value: CheinCopy(zh: "\(waiting) 条", en: "\(waiting)"), tone: waiting > 0 ? .warn : .plain)
        ]
    }

    // MARK: D6 角色分配

    /// A member without a name is 城瘾玩家 / Chein player.
    static func memberName(_ name: String?) -> CheinCopy {
        let shown: (zh: String, en: String) = L09OfficeName.person(name)
        return CheinCopy(zh: shown.zh, en: shown.en)
    }

    static func memberSubtitle(_ member: L09DirMemberLive) -> CheinCopy {
        let team = member.teamName ?? ""
        let state = member.confirmed ? CheinCopy(zh: "已确认", en: "Confirmed") : CheinCopy(zh: "未接受", en: "Not accepted")
        return CheinCopy(zh: [team, state.zh].filter { !$0.isEmpty }.joined(separator: " · "),
                         en: [team, state.en].filter { !$0.isEmpty }.joined(separator: " · "))
    }

    /// 角色接管 rows: a confirmed role that has a same-team member without a role to take it over.
    static func takeoverSources(_ desk: L09DirDesk) -> [L09DirMemberLive] {
        guard desk.controls.contains(.takeover) else { return [] }
        return desk.members.filter { (source: L09DirMemberLive) -> Bool in
            source.confirmed && source.roleCode != nil && !takeoverTargets(desk, source: source).isEmpty
        }
    }

    static func takeoverTargets(_ desk: L09DirDesk, source: L09DirMemberLive) -> [L09DirMemberLive] {
        desk.members.filter { $0.teamID == source.teamID && $0.memberID != source.memberID && $0.roleCode == nil }
    }

    // MARK: D8 现场事件

    static func incidentTitle(_ kind: L09DirIncidentLive.Kind) -> CheinCopy {
        switch kind {
        case .paused: CheinCopy(zh: "商家暂停", en: "Merchant paused")
        case .backlog: CheinCopy(zh: "待核验积压", en: "Checks piling up")
        case .pendingSubmit: CheinCopy(zh: "待核验提交", en: "Submission to check")
        case .rejected: CheinCopy(zh: "任务驳回", en: "Task rejected")
        }
    }

    static func incidentSubtitle(_ incident: L09DirIncidentLive) -> CheinCopy? {
        let parts = [incident.place, incident.detail].compactMap { $0 }
        guard !parts.isEmpty else { return nil }
        let line = parts.joined(separator: " · ")
        return CheinCopy(zh: line, en: line)
    }

    static func modeTitle(_ mode: L09DirIncidentLive.Mode) -> CheinCopy {
        switch mode {
        case .resume: CheinCopy(zh: "恢复本站", en: "Resume stop")
        case .pause: CheinCopy(zh: "暂停本站", en: "Pause stop")
        case .fallback: CheinCopy(zh: "兜底完成", en: "Complete by fallback")
        case .reject: CheinCopy(zh: "驳回重交", en: "Reject and resubmit")
        }
    }

    /// Pause and reject need the on-site reason (2–200 characters, the server's rule).
    static func modeNeedsReason(_ mode: L09DirIncidentLive.Mode) -> Bool { mode != .resume }

    static func reasonValid(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.count >= 2 && trimmed.count <= 200
    }

    // MARK: D7 定向广播

    /// The broadcast limit of the mini-program's sheet (director.js), within the command's 200.
    static let broadcastLimit = 50

    /// People and teams the audience reaches (nil while nothing is chosen or a count is missing).
    static func receivers(_ desk: L09DirDesk, audience: L09DirAudience?) -> (people: Int, teams: Int?)? {
        switch audience {
        case .none:
            return nil
        case .all?:
            let counts = desk.teams.map(\.memberCount)
            guard !counts.isEmpty, counts.allSatisfy({ $0 != nil }) else { return nil }
            return (counts.compactMap { $0 }.reduce(0, +), desk.teams.count)
        case .team(let id)?:
            guard let count = desk.teams.first(where: { $0.teamID == id })?.memberCount else { return nil }
            return (count, 1)
        case .role(let code)?:
            guard let count = desk.roles.first(where: { $0.code == code })?.count else { return nil }
            return (count, nil)
        }
    }

    /// 确认发送 is off only while nothing is chosen or the server's count is known and 0 (unknown is not zero).
    static func canSend(_ desk: L09DirDesk, audience: L09DirAudience?) -> Bool {
        switch audience {
        case .none: return false
        case .all?: return !desk.teams.isEmpty && receivers(desk, audience: .all)?.people != 0
        case .team(let id)?: return desk.teams.contains { $0.teamID == id } && receivers(desk, audience: audience)?.people != 0
        case .role(let code)?: return desk.roles.contains { $0.code == code } && receivers(desk, audience: audience)?.people != 0
        }
    }

    /// 发送前预览: n 人 · m 队 when the server sent the counts, else who it goes to without a number.
    static func previewLine(_ desk: L09DirDesk, audience: L09DirAudience?) -> CheinCopy {
        if let known = receivers(desk, audience: audience) { return preview(known) }
        switch audience {
        case .none: return CheinCopy(zh: "未选择", en: "None")
        case .all?: return CheinCopy(zh: "全部在场成员", en: "Everyone on site")
        case .team(let id)?:
            guard let index = desk.teams.firstIndex(where: { $0.teamID == id }) else { return CheinCopy(zh: "未选择", en: "None") }
            return teamName(desk.teams[index], index: index)
        case .role(let code)?:
            guard let label = desk.roles.first(where: { $0.code == code })?.label else { return CheinCopy(zh: "未选择", en: "None") }
            return CheinCopy(zh: label, en: label)
        }
    }

    static func preview(_ receivers: (people: Int, teams: Int?)?) -> CheinCopy {
        guard let receivers else { return CheinCopy(zh: "未选择", en: "None") }
        guard let teams = receivers.teams else { return CheinCopy(zh: "\(receivers.people) 人", en: "\(cheinCount(receivers.people, "person", "people"))") }
        return CheinCopy(zh: "\(receivers.people) 人 · \(teams) 队", en: "\(cheinCount(receivers.people, "person", "people")) · \(cheinCount(teams, "team", "teams"))")
    }

    // MARK: D9 活动复盘

    static func funnel(_ recap: L09DirRecapLive) -> [(String, CheinCopy)] {
        [
            (String(recap.paid), CheinCopy(zh: "付费", en: "Paid")),
            (String(recap.arrived), CheinCopy(zh: "到场", en: "Arrived")),
            (String(recap.submitted), CheinCopy(zh: "提交", en: "Submitted"))
        ]
    }

    static func completion(_ recap: L09DirRecapLive) -> [L09DirLine] {
        let open = max(recap.eligibleTeams - recap.completedTeams, 0)
        return [
            L09DirLine(id: 0, title: CheinCopy(zh: "完成队伍 / 可统计队伍", en: "Teams finished / counted"),
                       value: CheinCopy(zh: "\(recap.completedTeams) / \(recap.eligibleTeams)", en: "\(recap.completedTeams) / \(recap.eligibleTeams)")),
            L09DirLine(id: 1, title: CheinCopy(zh: "正常完成", en: "Finished normally"),
                       value: CheinCopy(zh: "\(recap.normalCompleters) 人", en: "\(recap.normalCompleters)"), tone: .ok),
            L09DirLine(id: 2, title: CheinCopy(zh: "兜底完成", en: "Finished by fallback"),
                       value: CheinCopy(zh: "\(recap.fallbackCompleters) 人", en: "\(recap.fallbackCompleters)"), tone: .warn),
            L09DirLine(id: 3, title: CheinCopy(zh: "未完成", en: "Not finished"), value: CheinCopy(zh: "\(open) 队", en: "\(cheinCount(open, "team", "teams"))"))
        ]
    }

    static func board(_ visible: Bool, canSwitch: Bool) -> [L09DirLine] {
        [
            L09DirLine(id: 0, title: CheinCopy(zh: "对玩家显示榜单", en: "Show leaderboard to players"),
                       value: visible ? CheinCopy(zh: "显示榜单", en: "Shown") : CheinCopy(zh: "不显示榜单", en: "Hidden"),
                       tone: visible ? .ok : (canSwitch ? .hi : .plain)),
            L09DirLine(id: 1, title: CheinCopy(zh: "榜单状态", en: "Leaderboard status"),
                       value: visible ? CheinCopy(zh: "已生效", en: "Live") : CheinCopy(zh: "未生效", en: "Not live"))
        ]
    }

    // MARK: Writes

    /// The line after a write. Success only once the receipt said APPLIED (`L09DirWrite.applied`).
    static func report(_ write: L09DirWrite, intent: L09DirIntent, desk: L09DirDesk?) -> (CheinCopy, CheinHaptic)? {
        switch write {
        case .idle, .sending, .unknown: return nil
        case .conflict: return (CheinCopy(zh: "活动已更新，请重试", en: "The event was updated. Try again"), .warning)
        case .rejected: return (CheinCopy(zh: "操作未生效", en: "Not applied"), .warning)
        case .applied: return applied(intent, desk: desk).map { (copy: CheinCopy) -> (CheinCopy, CheinHaptic) in (copy, CheinHaptic.success) }
        }
    }

    static func applied(_ intent: L09DirIntent, desk: L09DirDesk?) -> CheinCopy? {
        switch intent {
        case .prepare: return CheinCopy(zh: "已开始准备", en: "Preparation started")
        case .start: return CheinCopy(zh: "活动已开始", en: "Event started")
        case .finish, .leaderboard: return nil
        case .unlock(let id, _):
            let name = desk?.chapters.first { $0.id == id }?.title
            guard let name else { return CheinCopy(zh: "已解锁章节", en: "Chapter unlocked") }
            return CheinCopy(zh: "已解锁「\(name)」", en: "Unlocked \"\(name)\"")
        case .assign(let team, let member, let code):
            let person = desk?.members.first { $0.teamID == team && $0.memberID == member }?.name
            let role = desk?.roles.first { $0.code == code }?.label
            guard let person, let role else { return CheinCopy(zh: "已分配", en: "Assigned") }
            return CheinCopy(zh: "已分配：\(person) · \(role)", en: "Assigned: \(person) · \(role)")
        case .takeover: return CheinCopy(zh: "已接管", en: "Taken over")
        case .broadcast(let audience, _):
            guard let desk, let count = receivers(desk, audience: audience)?.people else { return CheinCopy(zh: "已发送", en: "Sent") }
            return CheinCopy(zh: "已发送给 \(count) 人", en: "Sent to \(cheinCount(count, "person", "people"))")
        case .pauseStation(_, _, let plan):
            return plan ? CheinCopy(zh: "已按「兜底完成」处理", en: "Handled: Complete by fallback")
                : CheinCopy(zh: "已按「暂停本站」处理", en: "Handled: Pause stop")
        case .resumeStation: return CheinCopy(zh: "已按「恢复本站」处理", en: "Handled: Resume stop")
        case .reject: return CheinCopy(zh: "已按「驳回重交」处理", en: "Handled: Reject and resubmit")
        }
    }

    /// The lost-answer line (one line with 查看结果; 重新发送 once the server had no result for it).
    static let unknownLine = CheinCopy(zh: "结果待确认", en: "Result not confirmed yet")
    static func settleTitle(resend: Bool) -> CheinCopy {
        resend ? CheinCopy(zh: "重新发送", en: "Send again") : CheinCopy(zh: "查看结果", en: "Check result")
    }

    /// Every write control is off while one runs or its answer is unknown.
    static func locked(_ write: L09DirWrite) -> Bool {
        switch write {
        case .sending, .unknown: return true
        default: return false
        }
    }

    /// The page reads again on its own while the event runs.
    static func polls(_ desk: L09DirDesk?) -> Bool {
        desk?.stage == .running || desk?.stage == .paused
    }

    /// One 15 s tick: read while the event runs and no write is open (a write or an unknown answer keeps its state).
    static func readsOnTick(_ desk: L09DirDesk?, write: L09DirWrite) -> Bool {
        polls(desk) && !locked(write)
    }

    /// A pull reads only when no write is on its way: while one is, the coordinator skips the read and answers at once,
    /// and that answer would take the newer ticket and drop the write's own (the console would stay locked on 发送中).
    /// The write's answer already carries the read that follows it.
    static func pullReads(_ write: L09DirWrite) -> Bool {
        write != .sending
    }

    /// A failed refresh keeps the last confirmed console, except when the right or the session is gone: then the
    /// page shows that state (no permission, signed out).
    public static func keepLastDesk(shown: L09DirDesk?, next: L09DirLiveState) -> L09DirLiveState {
        guard next.desk == nil, let failure = next.failure, ![.signedOut, .noPermission, .notPrepared].contains(failure),
              let shown else { return next }
        return L09DirLiveState(desk: shown, failure: nil, write: next.write)
    }
}
