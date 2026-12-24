#if DEBUG
import Testing
import Foundation
import CheinDesign
import CheinRoute
@testable import L08Clubs

/// The clubs fixture world (`handoff/fixtures/fixture-clubs-1224.json`) read through the real providers, per role.
@Suite @MainActor struct L08ClubsFixtureDataTests {
    static func json() throws -> Data {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // L08ClubsTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // CheinUI
            .deletingLastPathComponent() // repo root
        return try Data(contentsOf: root.appendingPathComponent("handoff/fixtures/fixture-clubs-1224.json"))
    }

    static func provider(_ role: CheinFixtureRole) throws -> L08ClubsFixtureData {
        L08ClubsFixtureData(try CheinFixtureWorld.document(json: json(), role: role))
    }

    static func admin(_ role: CheinFixtureRole) throws -> L08ClubAdminFixtureData {
        L08ClubAdminFixtureData(sharing: try provider(role))
    }

    static func isForbidden<T: Sendable>(_ load: CheinLoad<T>) -> Bool {
        if case .failed(let message) = load { return message == L08LiveFail.forbidden }
        return false
    }

    @Test func sharedClubDataLoadsForEveryRole() async throws {
        for role in CheinFixtureRole.allCases {
            let p = try Self.provider(role)
            #expect(p.isSignedIn)
            #expect(p.viewerMemberID != nil)
            guard case .loaded(let club) = await p.clubDetail(clubID: "9001") else {
                Issue.record("club 9001 detail not loaded for \(role)"); continue
            }
            #expect(club.name == "示例城市探索俱乐部")
            guard case .loaded(let posts) = await p.clubPosts(clubID: "9001") else {
                Issue.record("posts not loaded"); continue
            }
            #expect(posts.count == 4)
            #expect(posts.contains { $0.notice && $0.pinned })
            guard case .loaded(let events) = await p.clubEvents(clubID: "9001") else {
                Issue.record("events not loaded"); continue
            }
            #expect(Set(events.map(\.status)) == ["recruiting", "live", "ended"])
            #expect(events.contains { $0.signups == nil })
            if case .empty = await p.clubEvents(clubID: "9002") {} else { Issue.record("9002 events should be empty") }
            if case .failed(let message) = await p.clubDetail(clubID: "nope") {
                #expect(message == L08LiveFail.gone)
            } else { Issue.record("unknown club should fail") }
            guard case .loaded(let rows) = await p.clubBoard(clubID: "9001", sort: 0) else {
                Issue.record("board not loaded"); continue
            }
            #expect(rows.count == 7)
            #expect(rows.contains { $0.hidden == 2 })
        }
    }

    @Test func memberIsPlainMemberWithoutTools() async throws {
        let p = try Self.provider(.member)
        guard case .loaded(let home) = await p.clubHome() else { Issue.record("home"); return }
        #expect(home.owned.isEmpty)
        #expect(home.joined.map(\.id) == ["9001", "9003"])
        #expect(home.joined.allSatisfy { $0.joined && !$0.owner && !$0.admin && $0.pendingRequests == nil })
        #expect(home.nearby.first { $0.id == "9005" }?.joinStatus == 0)

        guard case .loaded(let members) = await p.clubMembers(clubID: "9001") else { Issue.record("members"); return }
        #expect(members.members.count == 8)
        #expect(Self.isForbidden(await p.clubMembers(clubID: "9004")))

        guard case .loaded(let join) = await p.joinRequests(clubID: nil) else { Issue.record("join"); return }
        #expect(join.canReview == false)
        #expect(join.requests.isEmpty)
        guard case .loaded(let enroll) = await p.enrollBoard(clubID: nil) else { Issue.record("enroll"); return }
        #expect(enroll.permitted == false)
        #expect(Self.isForbidden(await p.clubRoles(clubID: nil, activityID: nil)))
        #expect(Self.isForbidden(await p.notifyBoard(clubID: nil, activityID: nil)))
        guard case .loaded(let badges) = await p.clubBadges(clubID: "9001") else { Issue.record("badges"); return }
        #expect(badges.owner == false && badges.canManage == false)
        #expect(await p.hostStatus().loadedValue?.role == .player)
        #expect(await p.createEligibility().loadedValue == .notHost)

        let a = try Self.admin(.member)
        #expect(Self.isForbidden(await a.editProfile(clubID: nil)))
        #expect(await a.aiPlan(clubID: nil, idea: "x", people: nil) == .unavailable)
        #expect(await a.issueGroupCode(clubID: nil, topicID: "t", activityID: "e-9001-1") == .noPermission)
        #expect(await a.issueGroupCode(clubID: nil, topicID: nil, activityID: "e-9001-1") == .noPermission)

        guard case .loaded(let board) = await p.clubBoard(clubID: "9001", sort: 0) else { Issue.record("board"); return }
        #expect(board.first { $0.me }?.memberID == 102)

        #expect(await p.clubAction(clubID: "9005", kind: .apply, message: "") == .done)
        #expect(await p.clubDetail(clubID: "9005").loadedValue?.joinStatus == 0)
        #expect(await p.clubAction(clubID: "9002", kind: .join, message: "") == .done)
        #expect(await p.clubDetail(clubID: "9002").loadedValue?.joined == true)
    }

    @Test func leaderRunsTheClubWithoutOwning() async throws {
        let p = try Self.provider(.leader)
        guard case .loaded(let club) = await p.clubDetail(clubID: "9001") else { Issue.record("detail"); return }
        #expect(club.admin && !club.owner)
        #expect(club.pendingRequests == 3)

        guard case .loaded(let join) = await p.joinRequests(clubID: nil) else { Issue.record("join"); return }
        #expect(join.clubID == "9001")
        #expect(join.canReview)
        #expect(join.requests.count == 3)
        #expect(await p.reviewJoin(clubID: "9001", memberID: "110", approve: true, reason: nil) == .done)
        #expect(await p.clubMembers(clubID: "9001").loadedValue?.members.count == 9)

        guard case .loaded(let enroll) = await p.enrollBoard(clubID: nil) else { Issue.record("enroll"); return }
        #expect(enroll.permitted)
        #expect(enroll.teams.count == 3)
        guard case .loaded(let roster) = await p.enrollRoster(clubID: "9001", teamID: "t-9001-1") else {
            Issue.record("roster"); return
        }
        #expect(roster.tickets.count == 2)

        guard case .loaded(let roles) = await p.clubRoles(clubID: nil, activityID: nil) else { Issue.record("roles"); return }
        #expect(roles.assignments.count == 4)
        #expect(Set(roles.assignments.map(\.roleCode)) == ["CLUB_CO_OWNER", "CLUB_OPERATOR", "EVENT_LEAD", "EVENT_CHECKIN"])
        #expect(roles.assignments.first { $0.memberID == "101" }?.roleCode == "EVENT_LEAD")
        #expect(roles.members.allSatisfy { $0.id != "100" })
        guard case .loaded(let scoped) = await p.clubRoles(clubID: "9001", activityID: "e-9001-1") else {
            Issue.record("scoped roles"); return
        }
        #expect(scoped.assignments.allSatisfy { $0.roleCode.hasPrefix("EVENT_") })

        guard case .loaded(let notify) = await p.notifyBoard(clubID: nil, activityID: nil) else { Issue.record("notify"); return }
        #expect(notify.audiences.count == 6)
        #expect(await p.notifyPreview(clubID: "9001", activityID: nil, audience: "ALL_MEMBERS", title: "t", content: "c")
            == .ready(recipients: 8))
        guard case .sent(let campaign) = await p.notifySend(clubID: "9001", activityID: nil, audience: "ALL_MEMBERS",
                                                            title: "t", content: "c") else { Issue.record("send"); return }
        #expect(campaign.total == 8 && campaign.failed == 1)
        #expect(await p.notifySend(clubID: "9001", activityID: nil, audience: "ALL_MEMBERS", title: "t", content: "c")
            == .notSent(message: nil))

        guard case .loaded(let badges) = await p.clubBadges(clubID: "9001") else { Issue.record("badges"); return }
        #expect(badges.canManage == false)
        let a = try Self.admin(.leader)
        #expect(Self.isForbidden(await a.editProfile(clubID: nil)))
        #expect(Self.isForbidden(await a.dissolveBlockers(clubID: "9001")))
        #expect(await a.codeSessions(clubID: "9001", topicID: "t").loadedValue?.count == 2)
    }

    @Test func directorOwnsWithFullAdmin() async throws {
        let p = try Self.provider(.director)
        #expect(await p.hostStatus().loadedValue == L08HostStatus(role: .host, allowance: 3))
        #expect(await p.createEligibility().loadedValue == .allowed(ownedCount: 2))
        guard case .loaded(let home) = await p.clubHome() else { Issue.record("home"); return }
        #expect(home.owned.map(\.id) == ["9001", "9002"])
        #expect(home.owned.allSatisfy { $0.owner })

        guard case .loaded(let badges) = await p.clubBadges(clubID: "9001") else { Issue.record("badges"); return }
        #expect(badges.owner && badges.canManage)
        #expect(badges.badges.count == 3)
        if case .done = await p.createBadge(clubID: "9001", name: "测试徽章", about: "") {} else { Issue.record("create badge") }
        #expect(await p.badgeMembers(clubID: "9001", badgeID: "B-FIRST").loadedValue?.count == 8)
        if case .failed(let message) = await p.clubBadges(clubID: "9003") {
            #expect(message == L08LiveFail.unavailable)
        } else { Issue.record("9003 badges should be closed") }

        let a = L08ClubAdminFixtureData(sharing: p)
        guard case .loaded(let profile) = await a.editProfile(clubID: nil) else { Issue.record("profile"); return }
        #expect(profile.clubID == "9001")
        #expect(profile.owner && profile.canDissolve && profile.canUpload)
        #expect(await a.dissolveBlockers(clubID: "9001").loadedValue?.count == 2)
        if case .empty = await a.dissolveBlockers(clubID: "9002") {} else { Issue.record("9002 has no blockers") }
        if case .rejected = await a.dissolveClub(clubID: "9001") {} else { Issue.record("blocked dissolve") }
        #expect(await a.dissolveClub(clubID: "9002") == .done)
        #expect(await p.clubHome().loadedValue?.owned.map(\.id) == ["9001"])

        let form = L08EditForm(name: "示例城市探索俱乐部·改", city: "上海", keywords: "", style: "", intro: "", clubType: "城市探索",
                               prefs: [], memberFirst: true, quota: 30, needsReview: true)
        #expect(await a.saveProfile(clubID: "9001", form: form) == .done)
        #expect(await p.clubDetail(clubID: "9001").loadedValue?.name == "示例城市探索俱乐部·改")
        if case .plans(let plans) = await a.aiPlan(clubID: nil, idea: "外滩", people: 10) {
            #expect(plans.count == 2)
        } else { Issue.record("plans") }
    }

    @Test func merchantSeesPartnerClubConsole() async throws {
        let p = try Self.provider(.merchant)
        #expect(await p.hostStatus().loadedValue?.role == .merchant)
        #expect(await p.createEligibility().loadedValue == .closed)
        if case .rejected = await p.applyHost(L08HostApplication(leaderName: "", phone: "", identity: "", coFounders: "",
                                                                 experience: "", maxEventSize: "", avgEventSize: "",
                                                                 capabilities: [], hasGuideCert: false)) {} else {
            Issue.record("merchant cannot become host")
        }
        guard case .loaded(let home) = await p.clubHome() else { Issue.record("home"); return }
        #expect(home.owned.map(\.id) == ["9004"])
        #expect(home.joined.isEmpty)

        guard case .loaded(let enroll) = await p.enrollBoard(clubID: nil) else { Issue.record("enroll"); return }
        #expect(enroll.clubID == "9004" && enroll.permitted && enroll.teams.count == 1)
        guard case .loaded(let join) = await p.joinRequests(clubID: nil) else { Issue.record("join"); return }
        #expect(join.canReview && join.requests.count == 1)
        #expect(Self.isForbidden(await p.clubRoles(clubID: nil, activityID: nil)))
        #expect(await p.notifyBoard(clubID: nil, activityID: nil).loadedValue?.audiences.count == 6)
        guard case .loaded(let badges) = await p.clubBadges(clubID: "9004") else { Issue.record("badges"); return }
        #expect(badges.owner && !badges.canManage)

        let a = try Self.admin(.merchant)
        guard case .loaded(let profile) = await a.editProfile(clubID: nil) else { Issue.record("profile"); return }
        #expect(profile.clubID == "9004" && !profile.canDissolve && !profile.canUpload)
        #expect(await a.aiPlan(clubID: nil, idea: "x", people: nil) == .quota)
        #expect(await a.issueGroupCode(clubID: nil, topicID: "t", activityID: "e-9004-1") == .noPermission)
    }

    @Test func rolesSeeDifferentClubHomes() async throws {
        var owned: [CheinFixtureRole: [String]] = [:]
        for role in CheinFixtureRole.allCases {
            owned[role] = try await Self.provider(role).clubHome().loadedValue?.owned.map(\.id)
        }
        #expect(owned[.member] == [])
        #expect(owned[.leader] == [])
        #expect(owned[.director] == ["9001", "9002"])
        #expect(owned[.merchant] == ["9004"])
        let leaderMe = try Self.provider(.leader).viewerMemberID
        let directorMe = try Self.provider(.director).viewerMemberID
        #expect(leaderMe != directorMe)
    }
}

fileprivate extension CheinLoad {
    /// The loaded value, nil for every other state (tests only).
    var loadedValue: Value? {
        if case .loaded(let v) = self { return v }
        return nil
    }
}

/// Server sentences: Chinese as sent; English only when the text has no Chinese characters.
@Test func l08ServerSentencesInEnglishOnlyWithoutChinese() {
    #expect(L08LiveMap.server("目标账号不是本俱乐部正常成员", english: "Not submitted").en == "Not submitted")
    #expect(L08LiveMap.server("目标账号不是本俱乐部正常成员", english: "Not submitted").zh == "目标账号不是本俱乐部正常成员")
    #expect(L08LiveMap.server("Capacity must be 1-10000", english: "Not submitted").en == "Capacity must be 1-10000")
    #expect(!L08LiveMap.hasChinese(""))
}

/// 查看结果 on the broadcast page: an earlier notice is named and its card left out; no answer says so.
@Test func l08NotifyCheckLinesAndCard() {
    #expect(L08NotifyCheckCopy.line(.earlierSent) == CheinCopy(zh: "上一条通知已发出", en: "Your earlier notice was sent"))
    #expect(L08NotifyCheckCopy.line(.noResult) == CheinCopy(zh: "暂未收到结果，请稍后再查看", en: "No result yet. Check again later."))
    #expect(L08NotifyCheckCopy.line(.sent(.sentUnread)) == nil)
    #expect(L08NotifyCheckCopy.showsDeliveryCard(.sent(.sentUnread)))
    #expect(!L08NotifyCheckCopy.showsDeliveryCard(.earlierSent))
    #expect(!L08NotifyCheckCopy.showsDeliveryCard(.noResult))
}
#endif
