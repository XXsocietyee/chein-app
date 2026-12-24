import CheinDesign
import Foundation
import Testing
@testable import L09ClubOffice

// club-director live: what the approved page shows for a desk. Each stage, the controls it hides, the write lines
// (no success before APPLIED, a lost answer locks), and nothing raw (no status word, id or revision) on screen.

private func desk(_ stage: L09DirStage, controls: Set<L09DirControl> = [], incidents: [L09DirIncidentLive] = [],
                  chapters: [L09DirChapterLive] = [], recap: L09DirRecapLive? = nil, stations: [L09DirStationLive]? = nil,
                  blockers: [String] = [], leaderboard: Bool? = nil) -> L09DirDesk {
    L09DirDesk(
        stage: stage, title: "外滩夜行 · 霓虹拾光", topicID: 3021, controls: controls, readyStations: 1, requiredStations: 2,
        blockers: blockers,
        stations: stations ?? [
            L09DirStationLive(id: 701, name: "外白渡桥", state: .ready, pendingCount: nil, note: nil),
            L09DirStationLive(id: 702, name: "礼查饭店", state: .invited, pendingCount: nil, note: nil)
        ],
        teams: [
            L09DirTeamLive(id: "61", teamID: 61, name: "一队 · 梧桐", state: .running, memberCount: 4, done: 2, total: 5, issue: nil),
            L09DirTeamLive(id: "62", teamID: 62, name: nil, state: .completed, memberCount: 3, done: 5, total: 5, issue: nil)
        ],
        members: [
            L09DirMemberLive(teamID: 61, memberID: 9101, name: "林夏", teamName: "一队 · 梧桐", roleCode: "GUIDE", roleName: "向导", confirmed: true),
            L09DirMemberLive(teamID: 61, memberID: 9102, name: "Kiki Zhang", teamName: "一队 · 梧桐", roleCode: nil, roleName: nil, confirmed: false)
        ],
        roles: [L09DirRoleLive(code: "GUIDE", label: "向导", count: 1)],
        chapters: chapters, incidents: incidents, broadcasts: [], leaderboardVisible: leaderboard, recap: recap
    )
}

private let recap = L09DirRecapLive(paid: 24, arrived: 18, submitted: 16, completedTeams: 3, eligibleTeams: 4,
                                    normalCompleters: 14, fallbackCompleters: 3)

// MARK: Stages

@Test func notStartedOffersStartPreparingOnlyWhenTheServerDoes() {
    #expect(L09DirLivePlan.heroStatus(.notStarted) == CheinCopy(zh: "已确认", en: "Confirmed"))
    #expect(L09DirLivePlan.foot(desk(.notStarted, controls: [.prepare])) == .prepare)
    #expect(L09DirLivePlan.foot(desk(.notStarted)) == nil)
    #expect(L09DirLivePlan.tools(desk(.notStarted, controls: [.prepare, .broadcast])).isEmpty)
}

@Test func preparingHasNoFootAndWarnsAboutUnreadyStops() {
    let prep = desk(.preparing, controls: [.assign])
    #expect(L09DirLivePlan.foot(prep) == nil)
    #expect(L09DirLivePlan.prepWarn(prep) == CheinCopy(zh: "还有 1 个站点未准备", en: "1 stop isn't ready yet"))
    let lines = L09DirLivePlan.prepStops(prep)
    #expect(lines.map { $0.value.zh } == ["已准备", "未准备"])
    #expect(lines.map { $0.title.zh } == ["第 1 站 外白渡桥", "第 2 站 礼查饭店"])
    let ready = desk(.preparing, stations: [L09DirStationLive(id: 701, name: "外白渡桥", state: .ready, pendingCount: nil, note: nil)],
                     blockers: ["队伍角色未确认"])
    // The readiness line says what is missing; the English page keeps our own words.
    #expect(L09DirLivePlan.prepWarn(ready) == CheinCopy(zh: "队伍角色未确认", en: "Not ready to start yet"))
}

@Test func runningShowsOnlyTheToolsWithAServerBehindThem() {
    let bare = desk(.running)
    #expect(L09DirLivePlan.tools(bare) == [.liveBoard, .teams])
    #expect(L09DirLivePlan.foot(bare) == nil)
    let full = desk(.running, controls: [.finish, .unlock, .assign, .broadcast],
                    incidents: [L09DirIncidentLive(id: "pause:701", kind: .paused, place: "外白渡桥", detail: nil, nodeID: 701, submissionID: nil, modes: [.resume])],
                    chapters: [L09DirChapterLive(id: 82, title: "第二章 · 霓虹拾光", waitingTeams: 2)])
    #expect(L09DirLivePlan.tools(full) == [.liveBoard, .teams, .unlock, .roles, .incidents, .broadcast])
    #expect(L09DirLivePlan.foot(full) == .finish)
    #expect(L09DirLivePlan.footTitle(.finish) == CheinCopy(zh: "结束活动", en: "End event"))
    // 手动解锁章节 needs a chapter the server lets this desk open, not only the action.
    #expect(L09DirLivePlan.tools(desk(.running, controls: [.unlock])) == [.liveBoard, .teams])
}

@Test func pausedKeepsTheConsoleWithItsOwnStatus() {
    #expect(L09DirLivePlan.heroStatus(.paused) == CheinCopy(zh: "已暂停", en: "Paused"))
    #expect(L09DirLivePlan.tools(desk(.paused, controls: [.finish])) == [.liveBoard, .teams])
    #expect(L09DirLivePlan.foot(desk(.paused, controls: [.finish])) == .finish)
}

@Test func endedOpensTheRecapOnlyWhenTheServerHasOne() {
    #expect(L09DirLivePlan.foot(desk(.ended)) == nil)
    #expect(L09DirLivePlan.foot(desk(.ended, recap: recap)) == .recap)
    #expect(L09DirLivePlan.tools(desk(.ended, controls: [.finish, .broadcast])).isEmpty)
    #expect(L09DirLivePlan.funnel(recap).map { $0.0 } == ["24", "18", "16"])
    #expect(L09DirLivePlan.completion(recap).map { $0.value.zh } == ["3 / 4", "14 人", "3 人", "1 队"])
    #expect(L09DirLivePlan.board(true, canSwitch: true).map { $0.value.zh } == ["显示榜单", "已生效"])
    #expect(L09DirLivePlan.board(false, canSwitch: false).map { $0.value.zh } == ["不显示榜单", "未生效"])
}

@Test func noHeroShortcutHasALivePage() {
    // 商家 / 成员 / 团码 have no server; 更多 would hold only 退出与暂停规则, which the bottom bar opens.
    #expect(L09DirLivePlan.rounds(desk(.running)).isEmpty)
}

@Test func theTickReadsWhileTheEventRunsAndNoWriteIsOpen() {
    // The loop lives with the page: before the event it waits, after 开始活动 (running) it reads.
    #expect(L09DirLivePlan.readsOnTick(desk(.preparing), write: .idle) == false)
    #expect(L09DirLivePlan.readsOnTick(nil, write: .idle) == false)
    #expect(L09DirLivePlan.readsOnTick(desk(.running), write: .idle))
    #expect(L09DirLivePlan.readsOnTick(desk(.paused), write: .applied))
    #expect(L09DirLivePlan.readsOnTick(desk(.running), write: .sending) == false)
    #expect(L09DirLivePlan.readsOnTick(desk(.running), write: .unknown(resend: false)) == false)
}

@Test func aFailedRefreshKeepsTheConsoleUnlessTheRightIsGone() {
    let shown = desk(.running)
    let offline = L09DirLivePlan.keepLastDesk(shown: shown, next: L09DirLiveState(desk: nil, failure: .offline, write: .idle))
    #expect(offline.desk == shown)
    #expect(offline.failure == nil)
    let denied = L09DirLivePlan.keepLastDesk(shown: shown, next: L09DirLiveState(desk: nil, failure: .noPermission, write: .idle))
    #expect(denied.desk == nil)
    #expect(denied.failure == .noPermission)
    let out = L09DirLivePlan.keepLastDesk(shown: shown, next: L09DirLiveState(desk: nil, failure: .signedOut, write: .idle))
    #expect(out.failure == .signedOut)
    let first = L09DirLivePlan.keepLastDesk(shown: nil, next: L09DirLiveState(desk: nil, failure: .error, write: .idle))
    #expect(first.failure == .error)
}

@Test func anUnknownCountIsNotZero() {
    let unknown = L09DirDesk(stage: .running, title: nil, topicID: nil, controls: [.broadcast], readyStations: nil, requiredStations: nil,
                             blockers: [], stations: [],
                             teams: [L09DirTeamLive(id: "61", teamID: 61, name: "一队 · 梧桐", state: .running, memberCount: nil, done: nil, total: nil, issue: nil),
                                     L09DirTeamLive(id: "62", teamID: 62, name: "二队 · 霓虹", state: .running, memberCount: 0, done: nil, total: nil, issue: nil)],
                             members: [], roles: [L09DirRoleLive(code: "GUIDE", label: "向导", count: nil)], chapters: [], incidents: [],
                             broadcasts: [], leaderboardVisible: nil, recap: nil)
    #expect(L09DirLivePlan.canSend(unknown, audience: .all))
    #expect(L09DirLivePlan.previewLine(unknown, audience: .all) == CheinCopy(zh: "全部在场成员", en: "Everyone on site"))
    #expect(L09DirLivePlan.canSend(unknown, audience: .team(61)))
    #expect(L09DirLivePlan.previewLine(unknown, audience: .team(61)) == CheinCopy(zh: "一队 · 梧桐", en: "一队 · 梧桐"))
    // Known and 0: off.
    #expect(L09DirLivePlan.canSend(unknown, audience: .team(62)) == false)
    #expect(L09DirLivePlan.canSend(unknown, audience: .role("GUIDE")))
    #expect(L09DirLivePlan.canSend(unknown, audience: nil) == false)
    #expect(L09DirLivePlan.canSend(unknown, audience: .team(99)) == false)
}

@Test func thePageReadsAgainOnlyWhileTheEventRuns() {
    #expect(L09DirLivePlan.polls(desk(.running)))
    #expect(L09DirLivePlan.polls(desk(.paused)))
    #expect(L09DirLivePlan.polls(desk(.preparing)) == false)
    #expect(L09DirLivePlan.polls(desk(.ended)) == false)
    #expect(L09DirLivePlan.polls(nil) == false)
}

// MARK: Writes

@Test func noSuccessLineBeforeApplied() {
    let current = desk(.running, chapters: [L09DirChapterLive(id: 82, title: "第二章 · 霓虹拾光", waitingTeams: 2)])
    let unlock = L09DirIntent.unlock(chapterID: 82, reason: "")
    #expect(L09DirLivePlan.report(.sending, intent: unlock, desk: current) == nil)
    #expect(L09DirLivePlan.report(.unknown(resend: false), intent: unlock, desk: current) == nil)
    #expect(L09DirLivePlan.report(.idle, intent: unlock, desk: current) == nil)
    let applied = L09DirLivePlan.report(.applied, intent: unlock, desk: current)
    #expect(applied?.0 == CheinCopy(zh: "已解锁「第二章 · 霓虹拾光」", en: "Unlocked \"第二章 · 霓虹拾光\""))
    #expect(applied?.1 == .success)
    // Finishing and the leaderboard switch say nothing; the page shows the read that followed.
    #expect(L09DirLivePlan.report(.applied, intent: .finish, desk: current) == nil)
    #expect(L09DirLivePlan.report(.applied, intent: .leaderboard(visible: true), desk: current) == nil)
}

@Test func aConflictSaysTheEventWasUpdated() {
    let line = L09DirLivePlan.report(.conflict, intent: .start, desk: desk(.preparing))
    #expect(line?.0 == CheinCopy(zh: "活动已更新，请重试", en: "The event was updated. Try again"))
    #expect(line?.1 == .warning)
}

@Test func aLostAnswerLocksEveryWriteUntilItIsSettled() {
    #expect(L09DirLivePlan.locked(.unknown(resend: false)))
    #expect(L09DirLivePlan.locked(.unknown(resend: true)))
    #expect(L09DirLivePlan.locked(.sending))
    #expect(L09DirLivePlan.locked(.applied) == false)
    #expect(L09DirLivePlan.locked(.conflict) == false)
    #expect(L09DirLivePlan.settleTitle(resend: false) == CheinCopy(zh: "查看结果", en: "Check result"))
    #expect(L09DirLivePlan.settleTitle(resend: true) == CheinCopy(zh: "重新发送", en: "Send again"))
}

@Test func broadcastCountsComeFromTheServerOrNothingIsSent() {
    let current = desk(.running, controls: [.broadcast])
    #expect(L09DirLivePlan.receivers(current, audience: nil) == nil)
    #expect(L09DirLivePlan.receivers(current, audience: .all)?.people == 7)
    #expect(L09DirLivePlan.receivers(current, audience: .team(61))?.people == 4)
    #expect(L09DirLivePlan.receivers(current, audience: .role("GUIDE"))?.people == 1)
    #expect(L09DirLivePlan.receivers(current, audience: .role("NOTE")) == nil)
    #expect(L09DirLivePlan.preview(nil) == CheinCopy(zh: "未选择", en: "None"))
    #expect(L09DirLivePlan.preview((people: 7, teams: 2)) == CheinCopy(zh: "7 人 · 2 队", en: "7 people · 2 teams"))
}

@Test func incidentReasonsFollowTheServerRule() {
    #expect(L09DirLivePlan.modeNeedsReason(.pause))
    #expect(L09DirLivePlan.modeNeedsReason(.reject))
    #expect(L09DirLivePlan.modeNeedsReason(.resume) == false)
    #expect(L09DirLivePlan.reasonValid("排") == false)
    #expect(L09DirLivePlan.reasonValid(" 排队 "))
    #expect(L09DirLivePlan.reasonValid(String(repeating: "长", count: 201)) == false)
}

@Test func takeoverOffersOnlyConfirmedRolesWithAFreeTeammate() {
    let open = desk(.running, controls: [.takeover])
    #expect(L09DirLivePlan.takeoverSources(open).map { $0.memberID } == [9101])
    #expect(L09DirLivePlan.takeoverSources(desk(.running, controls: [.assign])).isEmpty)
}

// MARK: Nothing raw

@Test func noServerWordOrIdIsDrawn() {
    let incident = L09DirIncidentLive(id: "sub:5512", kind: .pendingSubmit, place: "礼查饭店", detail: "三队 · 苏河", nodeID: nil, submissionID: 5512, modes: [.reject])
    let current = desk(.running, controls: [.finish, .broadcast, .reject], incidents: [incident], recap: recap)
    var shown: [CheinCopy] = []
    shown += L09DirLivePlan.tools(current).compactMap { L09DirLivePlan.toolValue($0, current) }
    shown += L09DirLivePlan.tools(current).map { L09DirLivePlan.toolTitle($0) }
    shown += L09DirLivePlan.teamRows(current).flatMap { (row: L09DirSheetRow) -> [CheinCopy] in [row.title, row.subtitle, row.value].compactMap { $0 } }
    shown += L09DirLivePlan.collaboration(current).flatMap { (row: L09DirSheetRow) -> [CheinCopy] in [row.title, row.value].compactMap { $0 } }
    shown += L09DirLivePlan.prepStops(current).flatMap { (line: L09DirLine) -> [CheinCopy] in [line.title, line.value] }
    shown += L09DirLivePlan.prepTeams(current).flatMap { (line: L09DirLine) -> [CheinCopy] in [line.title, line.value] }
    shown += [L09DirLivePlan.incidentTitle(incident.kind)] + [L09DirLivePlan.incidentSubtitle(incident)].compactMap { $0 }
    shown += current.members.map { L09DirLivePlan.memberSubtitle($0) }
    shown += [L09DirStage.notStarted, .preparing, .running, .paused, .ended].map { L09DirLivePlan.heroStatus($0) }
    let words = shown.flatMap { [$0.zh, $0.en] }
    let raw = ["RUNNING", "PAUSED", "FINISHED", "NOT_PREPARED", "READY", "PENDING", "APPLIED", "CONFIRMED", "GUIDE", "5512", "701", "61", "9101", "3021", "revision"]
    for word in words {
        for code in raw {
            #expect(word.contains(code) == false, "\(word) shows \(code)")
        }
    }
    // A team without a name is its place, never its id.
    #expect(L09DirLivePlan.teamName(current.teams[1], index: 1) == CheinCopy(zh: "第 2 队", en: "Team 2"))
}
