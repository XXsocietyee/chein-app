import CheinDesign
import Foundation
import CheinRoute
import Testing
@testable import L10Teams

// The live team pages read against the approved HTML (clubs-b/team.js, zz-invite-1219d.js, zz-bets-clubs/pickup.js).

@Suite struct L10LiveMyTeamsTests {
    private let shanghai: TimeZone = TimeZone(identifier: "Asia/Shanghai")!
    private let newYork: TimeZone = TimeZone(identifier: "America/New_York")!

    private func row(_ group: L10TeamGroupKind, subtitle: String = "", leader: String? = nil, avatar: URL? = nil,
                     start: Date? = nil) -> L10TeamRowData {
        L10TeamRowData(id: 1, group: group, title: "t", subtitle: subtitle, joinedCount: 2, maxMembers: 4,
                       pendingApplicants: nil, applicantsUnread: false, leaderName: leader, leaderAvatar: avatar, start: start)
    }

    @Test func aServerTimeWithoutZoneIsChinaTime() {
        let date: Date? = L10ServerTime.date("2026-10-20 10:00:00")
        #expect(date == Date(timeIntervalSince1970: 1_792_461_600))
        #expect(L10ServerTime.date("2026-10-20T10:00") == date)
        #expect(L10ServerTime.date("2026-10-20T02:00:00Z") == date)
        // A day without a time of day is no time: it never becomes 00:00.
        #expect(L10ServerTime.date("2026-10-20") == nil)
        #expect(L10ServerTime.date("-") == nil)
        #expect(L10ServerTime.date(nil) == nil)
    }

    @Test func aTeamsStartReadsAsTheHTMLInThePhonesZone() {
        let start: Date? = L10ServerTime.date("2026-10-20 10:00:00")
        let line: CheinCopy = L10LiveCopy.myTeamsLine(row(.ok, start: start), zone: shanghai, clock: .twentyFour)
        #expect(line == CheinCopy(zh: "10/20 10:00 开始", en: "Starts Oct 20 10:00"))
        // A phone in New York shows the same moment in its own zone.
        #expect(L10LiveCopy.myTeamsLine(row(.lead, start: start), zone: newYork, clock: .twentyFour).zh == "10/19 22:00 开始")
        // No start: no line, never a dash.
        #expect(L10LiveCopy.myTeamsLine(row(.lead), zone: shanghai).zh.isEmpty)
    }

    @Test func applicationsShowTheSessionElseTheLeaderRefusedOnesTheHTMLLine() {
        #expect(L10LiveCopy.myTeamsLine(row(.wait, subtitle: "苏州河夜航", leader: "周一一")).zh == "苏州河夜航")
        #expect(L10LiveCopy.myTeamsLine(row(.wait, leader: "周一一")) == CheinCopy(zh: "队长 周一一", en: "Captain 周一一"))
        #expect(L10LiveCopy.myTeamsLine(row(.wait)).zh.isEmpty)
        #expect(L10LiveCopy.myTeamsLine(row(.bad, subtitle: "苏州河夜航")).zh == "不能再申请这支队伍")
    }

    @Test func anUnnamedPersonIsAChienPlayer() {
        #expect(L10LiveCopy.person("") == CheinCopy(zh: "城瘾玩家", en: "Chein player"))
        #expect(L10LiveCopy.person(" — ") == CheinCopy(zh: "城瘾玩家", en: "Chein player"))
        #expect(L10LiveCopy.person(nil).en == "Chein player")
        #expect(L10LiveCopy.person("小鹿").en == "小鹿")
    }

    @Test func nearbyDistanceIsMetresOrKilometresInBothLanguages() {
        let line: CheinCopy = L10LiveCopy.teamedNear(joined: 2, max: 4, meters: 1240)
        #expect(line == CheinCopy(zh: "已组 2/4 · 1.2 km", en: "Teamed 2/4 · 1.2 km"))
        #expect(L10LiveCopy.teamedNear(joined: 2, max: 4, meters: nil).zh == "已组 2/4")
    }

    @Test func theApplicationLeadersPictureIsKept() {
        let url: URL = URL(string: "https://img.example/a.jpg")!
        let kept: L10TeamRowData = row(.wait, leader: "周一一", avatar: url)
        #expect(kept.leaderAvatar == url)
        #expect(row(.wait, leader: "周一一", avatar: URL(string: "http://img.example/a.jpg")).leaderAvatar == nil)
        // A picture is drawn also for a leader the row does not name.
        #expect(L10FaceMark.live(count: 1, names: [], pictures: [url.absoluteString]) == [.picture(url.absoluteString, name: "")])
    }

    @Test func aReasonTheAppDoesNotKnowIsKeptOnTheChinesePage() {
        #expect(L10LiveCopy.writeFailure(.rejected(message: "服务器繁忙")) == CheinCopy(zh: "服务器繁忙", en: L10Refusal.general.en))
        #expect(L10LiveCopy.writeFailure(.rejected(message: "邀请码不存在")) == CheinCopy(zh: "邀请码不存在", en: L10Refusal.general.en))
        #expect(L10LiveCopy.writeFailure(.rejected(message: "活动审核中")) == CheinCopy(zh: "活动审核中", en: L10Refusal.general.en))
        #expect(L10LiveCopy.writeFailure(.rejected(message: "java.lang.NullPointerException: 队员")) == L10Refusal.general)
    }

    @Test func aRefusalWithoutAReasonSaysTheGeneralLine() {
        #expect(L10LiveCopy.writeFailure(.rejected(message: nil, code: "SOMETHING_NEW")) == L10Refusal.general)
        #expect(L10LiveCopy.writeFailure(.rejected(message: nil)) == L10Refusal.general)
    }

    @Test func aLostAnswerIsUnconfirmedAndNotSentIsNoRefusal() {
        #expect(L10LiveCopy.writeFailure(.unknown) == CheinCopy(zh: "结果未确认，请稍后刷新", en: "Result not confirmed. Refresh later"))
        #expect(L10LiveCopy.writeFailure(.notSent) != L10Refusal.general)
        #expect(L10LiveCopy.writeFailure(.notSent) != L10Refusal.unconfirmed)
    }
}

@Suite struct L10LiveTeamDetailTests {
    private let shanghai: TimeZone = TimeZone(identifier: "Asia/Shanghai")!
    private let now: Date = Date(timeIntervalSince1970: 1_792_461_600)

    @Test func theInviteCaptionCountsDownAsTheHTML() {
        let in3Days: Date = now.addingTimeInterval(3 * 86_400 + 600)
        #expect(L10TeamTimes.inviteCaption(expires: in3Days, expired: false, now: now)
            == CheinCopy(zh: "邀请 3 天后失效", en: "Invite expires in 3 days"))
        #expect(L10TeamTimes.inviteCaption(expires: now.addingTimeInterval(5 * 3600), expired: false, now: now)?.zh == "邀请 5 小时后失效")
        #expect(L10TeamTimes.inviteCaption(expires: now.addingTimeInterval(-60), expired: false, now: now)?.zh == "邀请已失效")
        #expect(L10TeamTimes.inviteCaption(expires: nil, expired: true, now: now)?.zh == "邀请已失效")
        // No expiry in the read: no caption.
        #expect(L10TeamTimes.inviteCaption(expires: nil, expired: false, now: now) == nil)
    }

    @Test func anApplicantsTimeIsShownNotDropped() {
        #expect(L10TeamTimes.applied(now.addingTimeInterval(-12 * 60), now: now, zone: shanghai)
            == CheinCopy(zh: "12 分钟前申请", en: "Applied 12 min ago"))
        #expect(L10TeamTimes.applied(now.addingTimeInterval(-2 * 3600), now: now, zone: shanghai)?.zh == "2 小时前申请")
        #expect(L10TeamTimes.applied(now.addingTimeInterval(-3 * 86_400), now: now, zone: shanghai)
            == CheinCopy(zh: "10月17日申请", en: "Applied Oct 17"))
        #expect(L10TeamTimes.applied(nil, now: now) == nil)
    }

    @MainActor @Test func anUnknownCapacityIsNeverZeroSeatsLeft() {
        let unknown = L10TeamDetailData(id: 1, title: "队", joinedCount: 2, maxMembers: nil, inviteCode: nil, members: [],
                                        leader: false, canLeave: true)
        let stats: [L10TeamStat] = TeamDetailLiveView.stats(unknown, joined: 2, capacity: 2, open: 0)
        let ids: [String] = stats.map { (stat: L10TeamStat) -> String in stat.id }
        #expect(ids.contains("open") == false)
        let known = L10TeamDetailData(id: 1, title: "队", joinedCount: 2, maxMembers: 4, inviteCode: nil, members: [],
                                      leader: false, canLeave: true)
        #expect(TeamDetailLiveView.stats(known, joined: 2, capacity: 4, open: 2).last?.value == "2")
    }

    @Test func membersKeepTheirPicturesAndAProfileGetsTheMembersID() {
        let url: URL = URL(string: "https://img.example/m.jpg")!
        #expect(L10TeamMemberData(id: 7, name: "林夏", captain: false, avatar: url).avatar == url)
        #expect(L10TeamMemberData(id: 7, name: "林夏", captain: false, avatar: URL(string: "http://img.example/m.jpg")).avatar == nil)
        #expect(L10TeamChat.forwarded(pageID: "user-profile", params: ["id": "7", "name": "林夏"]) == ["id": "7"])
        #expect(L10TeamChat.forwarded(pageID: "user-profile", params: ["name": "林夏"]).isEmpty)
    }
}

@Suite struct L10LiveTeamCreateTests {
    private let shanghai: TimeZone = TimeZone(identifier: "Asia/Shanghai")!

    @Test func aSessionStartsAsTheSampleInThePhonesZone() {
        let start: Date? = L10ServerTime.date("2026-12-13 19:30:00")
        let row = L10TeamRegistrationData(id: 1, activityID: 2, title: "夜行", subtitle: "", started: false,
                                          start: "12/13 19:30", startsAt: start)
        #expect(L10LiveCopy.registrationStart(row, lang: .zh, zone: shanghai, clock: .twentyFour) == "12月13日 19:30")
        #expect(L10LiveCopy.registrationStart(row, lang: .en, zone: shanghai, clock: .twentyFour) == "Dec 13 19:30")
        let newYork: TimeZone = TimeZone(identifier: "America/New_York")!
        #expect(L10LiveCopy.registrationStart(row, lang: .zh, zone: newYork, clock: .twentyFour) == "12月13日 06:30")
        // Nothing read: no start, never a dash.
        let none = L10TeamRegistrationData(id: 1, activityID: 2, title: "夜行", subtitle: "", started: false)
        #expect(L10LiveCopy.registrationStart(none, lang: .zh) == nil)
    }
}

@Suite struct L10LiveTeamJoinTests {
    private func preview(expires: Date?, members: [L10InviteMemberData], joined: Int? = 2) -> L10InvitePreviewData {
        L10InvitePreviewData(teamID: 3130, code: "K7Q2MX", title: "三队", joinedCount: joined, maxMembers: 4,
                             publicRecruitment: false, inviteExpiresText: nil, status: .open, ticketRequired: false,
                             expired: false, activityID: 1207, inviteExpires: expires, members: members)
    }

    @Test func theExpiryCountsDownAsTheHTMLNeverTheServersText() {
        let now = Date(timeIntervalSince1970: 1_792_461_600)
        let invite: L10ReceivedInvite = L10ReceivedInvite.live(preview(expires: now.addingTimeInterval(23 * 3600 + 120), members: []))
        #expect(invite.expiry(.zh, now: now) == "23 小时后过期")
        #expect(invite.expiry(.en, now: now) == "Expires in 23 h")
        #expect(invite.expiry(.zh, now: now.addingTimeInterval(24 * 3600)) == nil)
        #expect(L10ReceivedInvite.live(preview(expires: nil, members: [])).expiry(.zh, now: now) == nil)
    }

    @Test func theMembersAreDrawnWithTheirPictures() {
        let url: URL = URL(string: "https://img.example/a.jpg")!
        let found = preview(expires: nil, members: [L10InviteMemberData(name: "林夏", avatar: url),
                                                    L10InviteMemberData(name: "", avatar: nil)], joined: 3)
        #expect(L10ReceivedInvite.marks(found) == [.picture(url.absoluteString, name: "林夏"), .person, .person])
        #expect(L10ReceivedInvite.live(found).memberMarks.count == 3)
    }
}

@Suite struct L10LivePickupTests {
    private let shanghai: TimeZone = TimeZone(identifier: "Asia/Shanghai")!

    @Test func theGameLineIsWrittenAsTheHTML() {
        let now: Date = L10ServerTime.date("2026-12-24 12:00:00")!
        let soon: Date = L10ServerTime.date("2026-12-25 19:30:00")!
        let later: Date = L10ServerTime.date("2027-01-03 19:30:00")!
        #expect(L10LiveCopy.sessionLine(name: "外滩夜行", start: soon, lang: .zh, now: now, zone: shanghai, clock: .twentyFour) == "外滩夜行 · 周五 19:30")
        #expect(L10LiveCopy.sessionLine(name: "外滩夜行", start: soon, lang: .en, now: now, zone: shanghai, clock: .twentyFour) == "外滩夜行 · Fri 19:30")
        #expect(L10LiveCopy.sessionLine(name: "外滩夜行", start: later, lang: .zh, now: now, zone: shanghai, clock: .twentyFour) == "外滩夜行 · 1月3日 19:30")
        #expect(L10LiveCopy.sessionLine(name: "外滩夜行", start: later, lang: .en, now: now, zone: shanghai, clock: .twentyFour) == "外滩夜行 · Jan 3 19:30")
    }

    @Test func anUnknownCountSaysNoSeatsLeft() {
        let team = L10TablesTeam(id: 1, title: "苏河夜跑", leader: "林夏", taken: 1, size: 4, countKnown: false)
        #expect(team.countKnown == false)
        #expect(team.taken == 1)
        let known = L10TablesTeam(id: 1, title: "苏河夜跑", leader: "林夏", taken: 2, size: 4)
        #expect(L10TablesWords.missing(known.missing).zh == "剩余 2 位")
    }
}

@Suite struct L10RefusalTests {
    private func line(_ code: String?, _ message: String? = nil) -> CheinCopy? { L10Refusal.line(code: code, message: message) }

    @Test func eachCodeKeepsItsReason() {
        #expect(line("TEAM_FULL") == CheinCopy(zh: "队伍已满", en: "Team is full"))
        #expect(line("TICKET_REQUIRED") == CheinCopy(zh: "需要先买这一场的票", en: "Buy a ticket for this session first"))
        #expect(line("ALREADY_JOINED") == L10Refusal.alreadyOnTeam)
        #expect(line("ALREADY_IN_GAME_TEAM") == L10Refusal.otherTeam)
        #expect(line("SYNTHETIC_ALREADY_IN_TEAM") == L10Refusal.otherTeam)
        #expect(line("ACTIVITY_STARTED") == CheinCopy(zh: "场次已开始", en: "The session has started"))
        #expect(line("TEAM_UNDER_REVIEW") == L10Refusal.underReview)
        #expect(line("TEAM_NOT_PUBLIC") == L10Refusal.notPublic)
        #expect(line("APPLY_PENDING") == L10Refusal.pending)
        #expect(line("APPLY_REJECTED") == L10Refusal.declined)
        #expect(line("APPLY_BLOCKED") == L10Refusal.blocked)
        #expect(line("APPLY_NOT_PENDING") == L10Refusal.handled)
        #expect(line("APPLY_STATE_CHANGED") == L10Refusal.handled)
        #expect(line("INVITE_UNAVAILABLE") == CheinCopy(zh: "邀请已失效", en: "Invitation expired"))
        #expect(line("INVITE_EXPIRED") == L10Refusal.inviteExpired)
        #expect(line("INVITE_REVOKED") == L10Refusal.inviteExpired)
        #expect(line("TEAM_STATE_CHANGED") == L10Refusal.changed)
        #expect(line("LEADER_HANDOVER_FAILED") == L10Refusal.handover)
        #expect(line("TEAM_NOT_MEMBER") == L10Refusal.notMember)
        #expect(line("NOT_LEADER") == L10Refusal.notCaptain)
        #expect(line("RECRUIT_CLOSED") == L10Refusal.closed)
        #expect(line("TEAM_CLOSED") == L10Refusal.closed)
        #expect(line("VERIFICATION_REQUIRED") == L10Refusal.verify)
        #expect(line("TEAM_NOT_FOUND") == L10Refusal.gone)
        #expect(line("NOT_SIGNED_IN") == L10Refusal.signIn)
        #expect(line(" team_full ") == L10Refusal.full)
    }

    @Test func aKnownSentenceKeepsItsReasonWhenNoCodeSays() {
        #expect(line(nil, "队伍已满，无法加入") == L10Refusal.full)
        #expect(line(nil, "你已不是队长") == L10Refusal.notCaptain)
        #expect(line(nil, "你已在本场的另一支队伍中") == L10Refusal.otherTeam)
        #expect(line(nil, "活动已开始") == L10Refusal.started)
        #expect(line(nil, "请先购买本场票") == L10Refusal.ticket)
        #expect(line(nil, "邀请已失效") == L10Refusal.inviteExpired)
        #expect(line(nil, "队伍审核中") == L10Refusal.underReview)
        #expect(line(nil, "请先完成实名认证") == L10Refusal.verify)
        #expect(line(nil, "队伍不存在") == L10Refusal.gone)
        #expect(line(nil, "申请审核中") == L10Refusal.pending)
        // Something else that is missing or under review is not the team.
        #expect(line(nil, "邀请码不存在") == nil)
        #expect(line(nil, "活动审核中") == nil)
        // A code wins over the sentence; an unknown sentence is no reason.
        #expect(line("TEAM_FULL", "邀请已失效") == L10Refusal.full)
        #expect(line(nil, "系统繁忙") == nil)
        #expect(line(nil, nil) == nil)
    }

    @Test func everyPageSaysTheReason() {
        // my-teams 撤回 / 申请 and the team-detail writes go through writeFailure.
        #expect(L10LiveCopy.writeFailure(.rejected(message: nil, code: "APPLY_NOT_PENDING")) == L10Refusal.handled)
        #expect(L10LiveCopy.writeFailure(.rejected(message: "你已不是队长", code: nil)) == L10Refusal.notCaptain)
        // The tables (pickup-teams) too.
        #expect(L10TablesAnswer.afterWithdraw(.rejected(message: nil, code: "APPLY_NOT_PENDING")) == .failed(L10Refusal.handled))
    }
}
