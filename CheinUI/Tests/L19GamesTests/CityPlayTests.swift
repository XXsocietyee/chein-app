import Foundation
import XCTest
@testable import L19Games

/// BRIEF-5 lane city-channel: decoding of every answer (missing and unknown values), ask once, polling only while on
/// screen and active, the same requestId after a timeout, code normalising, invite states, 404 hides everything.
@MainActor
final class CityPlayTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private var laterMs: Int { Int(now.addingTimeInterval(3_600).timeIntervalSince1970 * 1000) }
    private var pastMs: Int { Int(now.addingTimeInterval(-60).timeIntervalSince1970 * 1000) }

    private func json(_ object: Any) -> Data { try! JSONSerialization.data(withJSONObject: object) }

    private func settle() async {
        for _ in 0..<40 { await Task.yield() }
    }

    // MARK: - Decoding

    func testTeamDecodesAndRejectsMissingOrWrongValues() {
        let leader: [String: Any] = ["teamId": 7, "conversationId": 70, "leader": true, "count": 2, "code": "7K2M9QX4HB", "expiresAt": laterMs]
        let team = L19CityPlayDecode.team(json(leader), now: now)
        XCTAssertEqual(team?.teamID, 7)
        XCTAssertEqual(team?.conversationID, 70)
        XCTAssertEqual(team?.isLeader, true)
        XCTAssertEqual(team?.code, "7K2M9QX4HB")
        XCTAssertEqual(team?.expiresAt, Date(timeIntervalSince1970: TimeInterval(laterMs) / 1000))
        // The app envelope is unwrapped.
        XCTAssertNotNil(L19CityPlayDecode.team(json(["code": 200, "data": leader]), now: now))
        // Unknown fields are ignored.
        var extra = leader; extra["colour"] = "red"
        XCTAssertNotNil(L19CityPlayDecode.team(json(extra), now: now))
        for key in ["teamId", "conversationId", "leader", "count", "expiresAt"] {
            var missing = leader; missing[key] = nil
            XCTAssertNil(L19CityPlayDecode.team(json(missing), now: now), key)
        }
        var five = leader; five["count"] = 5
        XCTAssertNil(L19CityPlayDecode.team(json(five), now: now))
        var ended = leader; ended["expiresAt"] = pastMs
        XCTAssertNil(L19CityPlayDecode.team(json(ended), now: now))
        var noCode = leader; noCode["code"] = nil
        XCTAssertNil(L19CityPlayDecode.team(json(noCode), now: now), "the leader always has a code")
        var member = leader; member["leader"] = false
        XCTAssertNil(L19CityPlayDecode.team(json(member), now: now), "only the leader gets the code")
        member["code"] = nil
        XCTAssertNil(L19CityPlayDecode.team(json(member), now: now)?.code)
        XCTAssertNotNil(L19CityPlayDecode.team(json(member), now: now))
        XCTAssertEqual(L19CityPlayDecode.left(json(["left": true])), true)
        XCTAssertNil(L19CityPlayDecode.left(json(["left": "yes"])))
    }

    func testPresenceDecodesWithMissingAndUnknownValues() {
        let answer: [String: Any] = [
            "asked": false, "visible": true, "nextInSeconds": 2, "count": 3,
            "people": [
                ["personRef": "a", "nickname": "阿树", "avatar": "https://x.test/a.png", "relation": "FRIEND", "invite": "CAN_INVITE"],
                ["personRef": "b", "nickname": "木木", "relation": "COUSIN", "invite": "MAYBE"],
                ["personRef": "a", "nickname": "again", "relation": "FRIEND", "invite": "SENT"],
                ["nickname": "no ref"],
                ["personRef": "c", "nickname": "Kiki", "avatar": "http://x.test/c.png", "relation": "club", "invite": "in_your_team"]
            ],
            "invites": [
                ["inviteId": 41, "from": ["nickname": "木木"], "scope": ["kind": "CITY_GAME", "id": "orienteering", "city": "310100"],
                 "title": "城市定向", "expiresAt": laterMs],
                ["inviteId": 44, "from": ["nickname": "event"], "scope": ["kind": "EVENT", "id": "12"], "expiresAt": laterMs],
                ["inviteId": 45, "from": ["nickname": "no scope"], "expiresAt": laterMs],
                ["inviteId": 46, "from": ["nickname": "mist"], "scope": ["kind": "CITY_GAME", "id": "mist"], "expiresAt": laterMs],
                ["inviteId": 42, "from": ["nickname": "old"], "expiresAt": pastMs],
                ["inviteId": 43, "expiresAt": laterMs]
            ]
        ]
        let presence = L19CityPlayDecode.presence(json(answer), now: now)
        XCTAssertEqual(presence?.asked, false)
        XCTAssertEqual(presence?.visible, true)
        XCTAssertEqual(presence?.nextInSeconds, L19CityPlayRules.minimumPoll, "never polls faster than the minimum")
        XCTAssertEqual(presence?.count, 3)
        XCTAssertEqual(presence?.people.map(\.personRef), ["a", "b", "c"], "the same person once, a person without ref left out")
        XCTAssertEqual(presence?.people[1].relation, .unrelated, "an unknown relation is NONE")
        XCTAssertEqual(presence?.people[1].invite, .unavailable, "an unknown invite word is UNAVAILABLE")
        XCTAssertNil(presence?.people[2].avatar, "only https pictures")
        XCTAssertEqual(presence?.people[2].relation, .club)
        XCTAssertEqual(presence?.people[2].invite, .inYourTeam)
        XCTAssertEqual(presence?.invites.map(\.inviteID), ["41", "46"],
                       "expired, fromless, scopeless and EVENT invites are left out; another game is kept for the channel to filter")
        XCTAssertEqual(presence?.invites.first?.gameID, "orienteering")
        XCTAssertNil(L19CityPlayDecode.presence(json(["visible": true]), now: now), "asked is required")
        let bare = L19CityPlayDecode.presence(json(["asked": true, "visible": false]), now: now)
        XCTAssertEqual(bare?.nextInSeconds, L19CityPlayRules.fallbackPoll)
        XCTAssertNil(bare?.count, "a count the server did not send is not 0")
        XCTAssertEqual(bare?.people, [])
        let many = (0..<30).map { ["personRef": "p\($0)", "nickname": "n\($0)"] }
        XCTAssertEqual(L19CityPlayDecode.presence(json(["asked": true, "visible": true, "people": many]), now: now)?.people.count, 20)
    }

    func testInviteAnswersAndStates() {
        let sent = L19CityPlayDecode.sentInvite(json(["inviteId": "s1", "state": "PENDING", "expiresAt": laterMs]), now: now)
        XCTAssertEqual(sent?.state, .waiting)
        XCTAssertEqual(L19CityPlayDecode.sentInvite(json(["inviteId": "s1", "state": "DECLINED", "expiresAt": laterMs]), now: now)?.state,
                       .expired, "declined looks like expired to the sender")
        XCTAssertEqual(L19CityPlayDecode.sentInvite(json(["inviteId": "s1", "state": "PENDING", "expiresAt": pastMs]), now: now)?.state, .expired)
        XCTAssertEqual(L19CityPlayDecode.sentInvite(json(["inviteId": "s1", "state": "WHO_KNOWS", "expiresAt": laterMs]), now: now)?.state, .expired)
        XCTAssertEqual(L19CityPlayDecode.sentInvite(json(["inviteId": "s1", "state": "ACCEPTED", "expiresAt": laterMs]), now: now)?.state, .accepted)
        XCTAssertNil(L19CityPlayDecode.sentInvite(json(["state": "PENDING", "expiresAt": laterMs]), now: now))
        let lists = L19CityPlayDecode.inviteLists(json([
            "received": [["inviteId": 1, "from": ["nickname": "A"], "scope": ["kind": "CITY_GAME", "id": "orienteering"], "expiresAt": laterMs],
                         ["inviteId": 5, "from": ["nickname": "E"], "scope": ["kind": "EVENT", "id": "9"], "expiresAt": laterMs]],
            "sent": [["inviteId": 2, "state": "SENT", "expiresAt": laterMs, "to": ["nickname": "阿树", "avatar": "https://x.test/a.png"]],
                     ["inviteId": 3, "state": "SENT"]]
        ]), now: now)
        XCTAssertEqual(lists?.received.count, 1)
        XCTAssertEqual(lists?.sent.map(\.toNickname), ["阿树"], "sent rows carry `to`, no personRef")
        XCTAssertEqual(lists?.sent.first?.toAvatar?.absoluteString, "https://x.test/a.png")
        XCTAssertEqual(L19CityPlayDecode.sentInvite(json(["inviteId": 7, "state": "RECEIVED", "expiresAt": laterMs]), now: now)?.state,
                       .received, "RECEIVED is not 已过期")
        XCTAssertEqual(L19CityPlayDecode.inviteEnd(json(["state": "CANCELLED"])), .cancelled)
        XCTAssertEqual(L19CityPlayDecode.inviteEnd(json(["state": "EXPIRED"])), .expired)
        XCTAssertEqual(L19CityPlayDecode.inviteEnd(json(["state": "ACCEPTED"])), .accepted)
        XCTAssertEqual(L19CityPlayDecode.inviteEnd(json(["code": 200, "data": ["state": "DECLINED"]])), .declined)
        XCTAssertEqual(L19CityPlayDecode.inviteEnd(json([:])), .unknown)
        XCTAssertEqual(L19CityPlayDecode.inviteLists(json([:]), now: now)?.sent, [])

        let person = L19CityPerson(personRef: "r", nickname: "R", avatar: nil, relation: .friend, invite: .canInvite)
        XCTAssertEqual(L19CityPlayRules.button(for: person, sent: nil, now: now), .invite)
        let waiting = L19CitySentInvite(inviteID: "2", state: .waiting, expiresAt: now.addingTimeInterval(9 * 60 + 1))
        XCTAssertEqual(L19CityPlayRules.button(for: person, sent: waiting, now: now), .sent(minutes: 10))
        let over = L19CitySentInvite(inviteID: "2", state: .waiting, expiresAt: now.addingTimeInterval(-1))
        XCTAssertEqual(L19CityPlayRules.button(for: person, sent: over, now: now), .expired)
        let unavailable = L19CityPerson(personRef: "u", nickname: "U", avatar: nil, relation: .unrelated, invite: .unavailable)
        XCTAssertEqual(L19CityPlayRules.button(for: unavailable, sent: nil, now: now), .none, "UNAVAILABLE: no button, only the name")
    }

    func testFailureCodes() {
        XCTAssertEqual(L19CityPlayFailure.from(status: 404, errorCode: "CREW_GONE"), .gone)
        XCTAssertEqual(L19CityPlayFailure.from(status: 404, errorCode: "CREW_OFF"), .off)
        XCTAssertEqual(L19CityPlayFailure.from(status: 404, errorCode: nil), .off, "a route that is not there hides everything")
        XCTAssertEqual(L19CityPlayFailure.from(status: 409, errorCode: "CREW_FULL"), .full)
        XCTAssertEqual(L19CityPlayFailure.from(status: 409, errorCode: "TEAM_FULL"), .full)
        XCTAssertEqual(L19CityPlayFailure.from(status: 409, errorCode: "ALREADY_IN_CREW"), .alreadyInTeam)
        XCTAssertEqual(L19CityPlayFailure.from(status: 409, errorCode: "CREW_CHANGED"), .changed)
        XCTAssertEqual(L19CityPlayFailure.from(status: 409, errorCode: nil), .changed)
        XCTAssertEqual(L19CityPlayFailure.from(status: 400, errorCode: "CREW_BAD_REQUEST"), .badRequest)
        XCTAssertEqual(L19CityPlayFailure.from(status: 429, errorCode: "INVITE_LIMIT"), .limit)
        XCTAssertEqual(L19CityPlayFailure.from(status: 404, errorCode: "INVITE_GONE"), .gone)
        XCTAssertEqual(L19CityPlayFailure.from(status: 404, errorCode: "PERSON_UNAVAILABLE"), .personUnavailable)
        XCTAssertEqual(L19CityPlayFailure.from(status: 401, errorCode: nil), .signedOut)
        XCTAssertEqual(L19CityPlayFailure.from(status: 503, errorCode: nil), .failed)
        XCTAssertEqual(L19CityPlayFailure.from(status: 404, errorCode: "PLAY_TOGETHER_OFF"), .off)
        XCTAssertEqual(L19CityPlayFailure.from(status: 409, errorCode: "PLAY_TOGETHER_OFF"), .off, "by name, whatever the status")
        XCTAssertEqual(L19CityPlayFailure.from(status: 400, errorCode: "INVITE_BAD_REQUEST"), .badRequest)
        XCTAssertEqual(L19CityPlayFailure.from(status: 409, errorCode: "INVITE_BAD_REQUEST"), .badRequest)
    }

    // MARK: - Code

    func testCodeNormalising() {
        XCTAssertEqual(L19CityPlayDecode.normalizedCode("7K2M9QX4HB"), "7K2M9QX4HB")
        XCTAssertEqual(L19CityPlayDecode.normalizedCode(" 7k2m-9qx4 hb\n"), "7K2M9QX4HB", "paste works")
        XCTAssertNil(L19CityPlayDecode.normalizedCode("7K2M9QX4H"), "too short")
        XCTAssertNil(L19CityPlayDecode.normalizedCode("7K2M9QX4HBB"), "too long")
        XCTAssertNil(L19CityPlayDecode.normalizedCode("7K2M9QX4H0"), "0 is not in the alphabet")
        XCTAssertNil(L19CityPlayDecode.normalizedCode("7K2M9QX4HI"), "I is not in the alphabet")
        XCTAssertNil(L19CityPlayDecode.normalizedCode("7K2M9QX4HO"), "O is not in the alphabet")
        XCTAssertNil(L19CityPlayDecode.normalizedCode("7K2M9QX4H1"))
        XCTAssertNil(L19CityPlayDecode.normalizedCode("７K2M9QX4HB"), "full-width digits are not the code")
    }

    // MARK: - Rules

    func testSlotsStayPutAndFriendsComeFirst() {
        func p(_ ref: String, _ relation: L19CityRelation) -> L19CityPerson {
            L19CityPerson(personRef: ref, nickname: ref, avatar: nil, relation: relation, invite: .canInvite)
        }
        let first = L19CityPlayRules.slots(previous: [:], people: [p("x", .unrelated), p("f", .friend), p("c", .club)])
        XCTAssertEqual(first, ["f": 0, "c": 1, "x": 2])
        let second = L19CityPlayRules.slots(previous: first, people: [p("n", .friend), p("x", .unrelated), p("c", .club)])
        XCTAssertEqual(second["x"], 2, "nobody jumps")
        XCTAssertEqual(second["c"], 1)
        XCTAssertEqual(second["n"], 0, "a newcomer takes the lowest free slot")
        XCTAssertEqual(L19CityPlayRules.ordered([p("x", .unrelated), p("t", .team), p("f", .friend)]).map(\.personRef), ["f", "x"])
    }

    func testSeatsAndBadge() {
        XCTAssertEqual(L19CityPlayRules.seats(team: nil, people: []), [.me, .open, .open, .open])
        let team = L19CityTeam(teamID: 1, conversationID: 2, isLeader: true, count: 3, code: "7K2M9QX4HB", expiresAt: now)
        let mate = L19CityPerson(personRef: "m", nickname: "M", avatar: nil, relation: .team, invite: .inYourTeam)
        XCTAssertEqual(L19CityPlayRules.seats(team: team, people: [mate]), [.me, .mate(mate), .taken, .open])
        XCTAssertNil(L19CityPlayRules.badge(invites: 2, people: 3, available: false))
        XCTAssertEqual(L19CityPlayRules.badge(invites: 2, people: 3, available: true), 2)
        XCTAssertEqual(L19CityPlayRules.badge(invites: 0, people: 3, available: true), 3)
        XCTAssertNil(L19CityPlayRules.badge(invites: 0, people: 0, available: true))
        XCTAssertEqual(team.minutesLeft(now: now.addingTimeInterval(-61)), 2)
        XCTAssertTrue(team.ended(now: now))
    }

    // MARK: - The engine

    func testAskOnceAndTheAnswerIsSentOnce() async {
        let data = L19CityFakeData()
        data.presence = .success(L19CityPresence(asked: false, visible: false, nextInSeconds: 30, count: 0, people: [], invites: []))
        let play = L19CityPlay()
        play.connect(data)
        play.gameOpened(pageID: "orienteering")
        await settle()
        XCTAssertTrue(play.available)
        XCTAssertTrue(play.needsAsk, "never asked: C1 shows")
        XCTAssertEqual(data.visibleSent, [nil])
        data.presence = .success(L19CityPresence(asked: true, visible: false, nextInSeconds: 30, count: 0, people: [], invites: []))
        play.setVisible(false)
        XCTAssertFalse(play.needsAsk, "先不用 is an answer too")
        await settle()
        XCTAssertEqual(data.visibleSent, [nil, false], "visible only in the call right after the answer")
        await play.read()
        XCTAssertEqual(data.visibleSent, [nil, false, nil])
        XCTAssertFalse(play.needsAsk)
    }

    func testSwitchGoesBackWhenTheCallFails() async {
        let data = L19CityFakeData()
        let play = L19CityPlay()
        play.connect(data)
        play.gameOpened(pageID: "orienteering")
        await settle()
        XCTAssertTrue(play.visible)
        data.presence = .failure(.failed)
        play.setVisible(false)
        XCTAssertFalse(play.visible, "off takes effect at once on screen")
        await settle()
        XCTAssertTrue(play.visible, "the switch goes back")
        XCTAssertEqual(play.notice, .visibilityFailed)
    }

    func testPollingStopsInBackgroundAndOnClose() async {
        let data = L19CityFakeData()
        let play = L19CityPlay()
        play.connect(data)
        play.gameOpened(pageID: "orienteering")
        await settle()
        XCTAssertTrue(play.polling)
        play.setAppActive(false)
        XCTAssertFalse(play.polling, "no polling in the background")
        play.setAppActive(true)
        await settle()
        XCTAssertTrue(play.polling)
        play.gameClosed()
        XCTAssertFalse(play.polling, "no polling once the game closed")
        await settle()
        XCTAssertEqual(data.leaves, 1, "presence/leave when the game closes")
        XCTAssertFalse(L19CityPlayRules.polls(onScreen: true, appActive: false, available: true))
        XCTAssertFalse(L19CityPlayRules.polls(onScreen: false, appActive: true, available: true))
        XCTAssertFalse(L19CityPlayRules.polls(onScreen: true, appActive: true, available: false))
    }

    func testSameRequestIdAfterATimeout() async {
        let data = L19CityFakeData()
        data.create = .failure(.timeout)
        data.status = .success(nil)
        let play = L19CityPlay()
        play.connect(data)
        play.gameOpened(pageID: "orienteering")
        await settle()
        play.createTeam()
        await settle()
        XCTAssertTrue(play.createPending)
        XCTAssertGreaterThanOrEqual(data.statusReads, 2, "the state is read first after a timeout")
        XCTAssertEqual(play.notice, .unsure)
        data.create = .success(L19CityTeam(teamID: 7, conversationID: 70, isLeader: true, count: 1, code: "7K2M9QX4HB",
                                          expiresAt: Date().addingTimeInterval(3_600)))
        play.createTeam()
        await settle()
        XCTAssertEqual(data.createRequests.count, 2)
        XCTAssertEqual(data.createRequests[0], data.createRequests[1], "the retry sends the same requestId")
        XCTAssertEqual(play.team?.teamID, 7)
        XCTAssertEqual(play.joined, 1)
        play.leaveTeam()
        await settle()
        XCTAssertNil(play.team)
        play.createTeam()
        await settle()
        XCTAssertNotEqual(data.createRequests[2], data.createRequests[0], "a new team is a new request")
    }

    func testInviteTimeoutSendsTheSameRequestOnceMore() async {
        let data = L19CityFakeData()
        let person = L19CityPerson(personRef: "r1", nickname: "阿树", avatar: nil, relation: .friend, invite: .canInvite)
        data.presence = .success(L19CityPresence(asked: true, visible: true, nextInSeconds: 30, count: 1, people: [person], invites: []))
        // No answer, then the same invite on the immediate resend.
        data.inviteSendQueue = [.failure(.timeout),
                                .success(L19CitySentInvite(inviteID: "9", state: .waiting, expiresAt: Date().addingTimeInterval(600)))]
        let play = L19CityPlay()
        play.connect(data)
        play.gameOpened(pageID: "orienteering")
        await settle()
        play.invite(person)
        await settle()
        XCTAssertEqual(data.inviteRequests.count, 2, "sent once more after the timeout")
        XCTAssertEqual(data.inviteRequests[0], data.inviteRequests[1], "with the same requestId")
        XCTAssertEqual(play.sent["r1"]?.inviteID, "9")
        XCTAssertNil(play.notice)
        XCTAssertEqual(data.listReads, 0, "the sent list is not used to find the invite: it has no personRef")
        play.cancelInvite(to: person)
        await settle()
        XCTAssertNil(play.sent["r1"])
    }

    func testTwoTimeoutsSayNotConfirmedAndKeepTheRequestForRetry() async {
        let data = L19CityFakeData()
        let person = L19CityPerson(personRef: "r1", nickname: "阿树", avatar: nil, relation: .friend, invite: .canInvite)
        data.presence = .success(L19CityPresence(asked: true, visible: true, nextInSeconds: 30, count: 1, people: [person], invites: []))
        data.inviteSend = .failure(.timeout)
        let play = L19CityPlay()
        play.connect(data)
        play.gameOpened(pageID: "orienteering")
        await settle()
        play.invite(person)
        await settle()
        XCTAssertEqual(data.inviteRequests.count, 2, "only one automatic resend")
        XCTAssertEqual(play.notice, .unsure)
        data.inviteSend = .success(L19CitySentInvite(inviteID: "9", state: .waiting, expiresAt: Date().addingTimeInterval(600)))
        play.invite(person)
        await settle()
        XCTAssertEqual(Set(data.inviteRequests).count, 1, "the player's own retry keeps the same requestId")
        XCTAssertEqual(play.sent["r1"]?.inviteID, "9")
    }

    func testReceivedOnSendOffersAcceptAndNeverAcceptsByItself() async {
        let data = L19CityFakeData()
        let person = L19CityPerson(personRef: "r1", nickname: "木木", avatar: nil, relation: .friend, invite: .canInvite)
        let theirs = L19CityInvite(inviteID: "77", fromNickname: "木木", fromAvatar: nil, title: nil, expiresAt: Date().addingTimeInterval(600))
        data.presence = .success(L19CityPresence(asked: true, visible: true, nextInSeconds: 30, count: 1, people: [person], invites: []))
        data.inviteSend = .success(L19CitySentInvite(inviteID: "77", state: .received, expiresAt: Date().addingTimeInterval(600)))
        data.lists = .success(L19CityInviteLists(received: [theirs], sent: []))
        let play = L19CityPlay()
        play.connect(data)
        play.gameOpened(pageID: "orienteering")
        await settle()
        play.invite(person)
        await settle()
        XCTAssertNil(play.sent["r1"], "RECEIVED is not stored as a sent invite")
        XCTAssertEqual(play.received(from: person), theirs)
        XCTAssertTrue(play.invites.contains(theirs))
        XCTAssertEqual(L19CityPlayRules.button(for: person, sent: play.sent["r1"], received: play.received(from: person)), .accept(theirs))
        XCTAssertEqual(data.accepts, 0, "never accepted by itself")
        XCTAssertNil(play.team)
    }

    func testAServerSentInviteWithoutAnIdShowsWaitingWithoutWithdraw() {
        let person = L19CityPerson(personRef: "r1", nickname: "阿树", avatar: nil, relation: .friend, invite: .sent)
        XCTAssertEqual(L19CityPlayRules.button(for: person, sent: nil), .sent(minutes: 0), "waiting, time unknown")
        let play = L19CityPlay()
        XCTAssertNil(play.sent["r1"], "no id here, so the view offers no 撤回; nothing is guessed from a nickname")
    }

    func testOnlyThisGamesInvitesAreKept() async {
        let data = L19CityFakeData()
        let ours = L19CityInvite(inviteID: "1", fromNickname: "A", fromAvatar: nil, title: nil, expiresAt: Date().addingTimeInterval(600))
        let otherGame = L19CityInvite(inviteID: "2", fromNickname: "B", fromAvatar: nil, title: nil,
                                      expiresAt: Date().addingTimeInterval(600), gameID: "mist")
        data.presence = .success(L19CityPresence(asked: true, visible: true, nextInSeconds: 30, count: 0, people: [], invites: [ours, otherGame]))
        let play = L19CityPlay()
        play.connect(data)
        play.gameOpened(pageID: "orienteering")
        await settle()
        XCTAssertEqual(play.invites, [ours], "another game's invite is left out")
        XCTAssertEqual(play.arriving, ours)
    }

    func testCancelAnsweredAcceptedReadsTheTeamAndTheListAgain() async {
        let data = L19CityFakeData()
        let person = L19CityPerson(personRef: "r1", nickname: "阿树", avatar: nil, relation: .friend, invite: .canInvite)
        data.presence = .success(L19CityPresence(asked: true, visible: true, nextInSeconds: 30, count: 1, people: [person], invites: []))
        data.inviteSend = .success(L19CitySentInvite(inviteID: "9", state: .waiting, expiresAt: Date().addingTimeInterval(600)))
        let play = L19CityPlay()
        play.connect(data)
        play.gameOpened(pageID: "orienteering")
        await settle()
        play.invite(person)
        await settle()
        let teamReads = data.statusReads, presenceReads = data.visibleSent.count
        data.cancel = .success(.accepted)
        data.status = .success(teamOf(2))
        play.cancelInvite(to: person)
        await settle()
        XCTAssertNil(play.sent["r1"])
        XCTAssertGreaterThan(data.statusReads, teamReads, "they were faster: the team is read")
        XCTAssertGreaterThan(data.visibleSent.count, presenceReads, "and the list")
        XCTAssertEqual(play.team?.count, 2)

        data.cancel = .success(.expired)
        play.invite(person)
        await settle()
        play.cancelInvite(to: person)
        await settle()
        XCTAssertNil(play.sent["r1"], "EXPIRED removes the row")
    }

    func testAlreadyInTeamOnAcceptAsksToLeaveFirstWhenTheTeamDidNotChange() async {
        let data = L19CityFakeData()
        let invite = L19CityInvite(inviteID: "41", fromNickname: "木木", fromAvatar: nil, title: nil, expiresAt: Date().addingTimeInterval(600))
        data.status = .success(teamOf(2))
        data.accept = .failure(.alreadyInTeam)
        let play = L19CityPlay()
        play.connect(data)
        play.gameOpened(pageID: "orienteering")
        await settle()
        play.accept(invite)
        await settle()
        XCTAssertEqual(play.leaveFirst, invite, "the existing 'leave first' question instead of nothing")
        play.leaveFirstShown()
        XCTAssertNil(play.leaveFirst)
    }

    func testBlockAndReportSendTheScopeTheListWasReadWith() async {
        let data = L19CityFakeData()
        let person = L19CityPerson(personRef: "r1", nickname: "阿树", avatar: nil, relation: .friend, invite: .canInvite)
        data.presence = .success(L19CityPresence(asked: true, visible: true, nextInSeconds: 30, count: 1, people: [person], invites: []))
        let play = L19CityPlay()
        play.connect(data)
        play.gameOpened(pageID: "orienteering", city: "310100")
        await settle()
        // The switch goes off: block and report still work with the scope the list was read with.
        data.presence = .failure(.off)
        await play.read()
        XCTAssertFalse(play.available)
        play.block(person)
        play.report(person, reason: "SPAM", note: "  ")
        await settle()
        XCTAssertEqual(data.blockScopes, [L19CityScope(city: "310100")])
        XCTAssertEqual(data.reportScopes, [L19CityScope(city: "310100")])

        let scope = L19CityScope(city: "310100")
        let block = L19CityPlayRequest.block(scope: scope)
        XCTAssertEqual(block["scope"] as? [String: String], ["kind": "CITY_GAME", "id": "orienteering", "city": "310100"])
        XCTAssertEqual(block.count, 1)
        let report = L19CityPlayRequest.report(scope: L19CityScope(city: nil), reason: "SPAM", note: " too loud ")
        XCTAssertEqual(report["scope"] as? [String: String], ["kind": "CITY_GAME", "id": "orienteering"], "city left out when there is none")
        XCTAssertEqual(report["reason"] as? String, "SPAM")
        XCTAssertEqual(report["note"] as? String, "too loud")
        XCTAssertNil(L19CityPlayRequest.report(scope: scope, reason: "OTHER", note: "   ")["note"], "an empty note is left out")
    }

    func testInviteGoneSaysExpired() async {
        let data = L19CityFakeData()
        let invite = L19CityInvite(inviteID: "41", fromNickname: "木木", fromAvatar: nil, title: nil, expiresAt: Date().addingTimeInterval(600))
        data.presence = .success(L19CityPresence(asked: true, visible: true, nextInSeconds: 30, count: 0, people: [], invites: [invite]))
        data.accept = .failure(.gone)
        let play = L19CityPlay()
        play.connect(data)
        play.gameOpened(pageID: "orienteering")
        await settle()
        XCTAssertEqual(play.arriving, invite, "the pill shows the new invite")
        XCTAssertEqual(play.invites, [invite])
        play.accept(invite)
        await settle()
        XCTAssertEqual(play.notice, .inviteGone)
        XCTAssertEqual(L19CityChannelCopy.notice(.inviteGone).zh, "邀请已过期")
        XCTAssertEqual(play.invites, [])
        XCTAssertNil(play.arriving)
    }

    func testANotFoundRouteHidesEverything() async {
        let data = L19CityFakeData()
        let person = L19CityPerson(personRef: "r1", nickname: "阿树", avatar: nil, relation: .friend, invite: .canInvite)
        data.presence = .success(L19CityPresence(asked: true, visible: true, nextInSeconds: 30, count: 1, people: [person], invites: []))
        let play = L19CityPlay()
        play.connect(data)
        play.gameOpened(pageID: "orienteering")
        await settle()
        XCTAssertEqual(play.people.count, 1)
        data.presence = .failure(.off)
        await play.read()
        XCTAssertFalse(play.available)
        XCTAssertEqual(play.people, [])
        XCTAssertNil(play.team)
        XCTAssertEqual(play.invites, [])
        XCTAssertFalse(play.polling)

        let off = L19CityFakeData()
        off.flag = false
        let hidden = L19CityPlay()
        hidden.connect(off)
        hidden.gameOpened(pageID: "orienteering")
        await settle()
        XCTAssertFalse(hidden.available, "the switch is off: nothing is shown")
        XCTAssertEqual(off.visibleSent, [], "and nothing is asked")
    }

    func testBlockHidesThePersonAndA404HidesBlockAndReport() async {
        let data = L19CityFakeData()
        let person = L19CityPerson(personRef: "r1", nickname: "阿树", avatar: nil, relation: .friend, invite: .canInvite)
        data.presence = .success(L19CityPresence(asked: true, visible: true, nextInSeconds: 30, count: 1, people: [person], invites: []))
        let play = L19CityPlay()
        play.connect(data)
        play.gameOpened(pageID: "orienteering")
        await settle()
        play.block(person)
        await settle()
        XCTAssertEqual(play.people, [])
        await play.read()
        XCTAssertEqual(play.people, [], "a blocked person stays hidden")
        data.report = .failure(.off)
        play.report(person, reason: "SPAM")
        await settle()
        XCTAssertFalse(play.safetyAvailable)
        XCTAssertEqual(play.notice, .safetyFailed, "the tap that found no route says once that it was not done")
        XCTAssertTrue(play.available, "only block and report are hidden")
    }

    func testA404OnBlockSaysNotDoneAndKeepsThePerson() async {
        let data = L19CityFakeData()
        let person = L19CityPerson(personRef: "r1", nickname: "阿树", avatar: nil, relation: .friend, invite: .canInvite)
        data.presence = .success(L19CityPresence(asked: true, visible: true, nextInSeconds: 30, count: 1, people: [person], invites: []))
        data.block = .failure(.off)
        let play = L19CityPlay()
        play.connect(data)
        play.gameOpened(pageID: "orienteering")
        await settle()
        play.block(person)
        await settle()
        XCTAssertEqual(data.blockScopes.count, 1, "the block reached the server")
        XCTAssertFalse(play.safetyAvailable)
        XCTAssertEqual(play.notice, .safetyFailed)
        XCTAssertEqual(play.people, [person], "nothing claims a block that did not happen")
    }

    // MARK: - The joined pill waits for the server

    func testJoinWaitShowsOnlyAfterAConfirmedJoin() {
        let wait = L19CityJoinWait(name: "木木", mark: 3)
        XCTAssertEqual(wait.settle(joined: 3, busy: true), .wait, "never at the tap")
        XCTAssertEqual(wait.settle(joined: 3, busy: false), .drop, "a refused or unsure answer drops the name")
        XCTAssertEqual(wait.settle(joined: 4, busy: true), .show("木木"))
        XCTAssertEqual(wait.settle(joined: 4, busy: false), .show("木木"))
    }

    func testJoinedMovesOnlyOnAConfirmedAccept() async {
        let data = L19CityFakeData()
        let invite = L19CityInvite(inviteID: "41", fromNickname: "木木", fromAvatar: nil, title: nil, expiresAt: Date().addingTimeInterval(600))
        data.presence = .success(L19CityPresence(asked: true, visible: true, nextInSeconds: 30, count: 0, people: [], invites: [invite]))
        data.accept = .failure(.gone)
        let play = L19CityPlay()
        play.connect(data)
        play.gameOpened(pageID: "orienteering")
        await settle()
        let refused = L19CityJoinWait(name: invite.fromNickname, mark: play.joined)
        play.accept(invite)
        XCTAssertEqual(refused.settle(joined: play.joined, busy: play.busy), .wait)
        await settle()
        XCTAssertEqual(refused.settle(joined: play.joined, busy: play.busy), .drop, "a refused accept shows no pill")

        data.accept = .success(teamOf(2, leader: false))
        let confirmed = L19CityJoinWait(name: invite.fromNickname, mark: play.joined)
        play.accept(invite)
        await settle()
        XCTAssertNotNil(play.team)
        XCTAssertEqual(confirmed.settle(joined: play.joined, busy: play.busy), .show("木木"))
    }

    // MARK: - Review #758: the team in the presence rhythm, and a lost read keeps what is shown

    private func teamOf(_ count: Int, leader: Bool = true) -> L19CityTeam {
        L19CityTeam(teamID: 7, conversationID: 70, isLeader: leader, count: count, code: leader ? "7K2M9QX4HB" : nil,
                    expiresAt: Date().addingTimeInterval(3_600))
    }

    func testASecondMemberAppearsAfterTheNextRead() async {
        let data = L19CityFakeData()
        data.status = .success(teamOf(1))
        let play = L19CityPlay()
        play.connect(data)
        play.gameOpened(pageID: "orienteering")
        await settle()
        XCTAssertEqual(play.team?.count, 1)
        let reads = data.statusReads
        data.status = .success(teamOf(2))
        await play.read()
        XCTAssertEqual(data.statusReads, reads + 1, "the team is read with every presence read while in a team")
        XCTAssertEqual(play.team?.count, 2, "a seat fills without reopening the game")
        XCTAssertEqual(play.team?.code, "7K2M9QX4HB")
    }

    func testTeamEndedByTheLeaderGoesBackWithOneLine() async {
        let data = L19CityFakeData()
        data.status = .success(teamOf(2, leader: false))
        let play = L19CityPlay()
        play.connect(data)
        play.gameOpened(pageID: "orienteering")
        await settle()
        XCTAssertNotNil(play.team)
        data.status = .success(nil)
        await play.read()
        XCTAssertNil(play.team, "back to who is here")
        XCTAssertEqual(play.notice, .teamGone)
        XCTAssertEqual(play.phase, .ready)

        data.status = .success(teamOf(2, leader: false))
        await play.readTeam()
        data.status = .failure(.gone)
        await play.read()
        XCTAssertNil(play.team)
        XCTAssertEqual(play.notice, .teamGone, "CREW_GONE reads the same")
    }

    func testLeavingOnYourOwnShowsNoLine() async {
        let data = L19CityFakeData()
        data.status = .success(teamOf(2, leader: false))
        let play = L19CityPlay()
        play.connect(data)
        play.gameOpened(pageID: "orienteering")
        await settle()
        play.leaveTeam()
        await settle()
        XCTAssertNil(play.team)
        XCTAssertNil(play.notice, "the player left: no line")
    }

    func testAFailedReadAfterReadyKeepsPeopleSeatsAndCode() async {
        let data = L19CityFakeData()
        let person = L19CityPerson(personRef: "r1", nickname: "阿树", avatar: nil, relation: .friend, invite: .canInvite)
        let shown = L19CityPresence(asked: true, visible: true, nextInSeconds: 30, count: 1, people: [person], invites: [])
        data.presence = .success(shown)
        data.status = .success(teamOf(1))
        let play = L19CityPlay()
        play.connect(data)
        play.gameOpened(pageID: "orienteering")
        await settle()
        XCTAssertEqual(play.phase, .ready)
        for failure in [L19CityPlayFailure.offline, .timeout] {
            data.presence = .failure(failure)
            await play.read()
            XCTAssertEqual(play.phase, .ready, "a dead spot does not swap the screen for an error page")
            XCTAssertEqual(play.people, [person])
            XCTAssertEqual(play.team?.code, "7K2M9QX4HB")
            XCTAssertEqual(L19CityPlayRules.seats(team: play.team, people: play.people).count, 4)
            XCTAssertEqual(play.notice, .offline)
            data.presence = .success(shown)
            await play.read()
            XCTAssertNil(play.notice, "the next good read clears the line")
        }
    }

    func testAFailedFirstReadShowsTheOfflinePage() async {
        let data = L19CityFakeData()
        data.presence = .failure(.offline)
        let play = L19CityPlay()
        play.connect(data)
        play.gameOpened(pageID: "orienteering")
        await settle()
        XCTAssertEqual(play.phase, .offline)
        XCTAssertEqual(play.people, [])
    }

    // MARK: - Review #758 (4ab1677f4): before the switch is turned on

    func testQuickSwitchChangesGoOneAtATimeAndTheLastChoiceWins() async {
        let data = L19CityFakeData()
        data.echoVisible = true
        let play = L19CityPlay()
        play.connect(data)
        play.gameOpened(pageID: "orienteering")
        await settle()
        XCTAssertTrue(play.visible)
        data.gated = true
        play.setVisible(false)
        await settle()
        play.setVisible(true)
        play.setVisible(false)
        await settle()
        XCTAssertEqual(data.inFlight, 1, "one presence call at a time")
        data.release()
        await settle()
        XCTAssertFalse(play.visible, "an older answer does not put the switch back")
        data.gated = false
        data.release()
        await settle()
        XCTAssertEqual(data.maxInFlight, 1)
        XCTAssertEqual(Array(data.visibleSent.suffix(2)), [false, false], "the follow-up carries the newest choice")
        XCTAssertFalse(data.serverVisible, "the server ends with the last choice")
        XCTAssertFalse(play.visible)
    }

    func testAnOldAnswerAfterAResetLeavesTheNewCallAlone() async {
        let old = L19CityFakeData()
        let play = L19CityPlay()
        play.connect(old)
        play.gameOpened(pageID: "orienteering")
        await settle()
        old.gated = true
        play.setVisible(false)
        await settle()
        XCTAssertEqual(old.inFlight, 1, "a call of the first account is out")
        let fresh = L19CityFakeData()
        fresh.gated = true
        play.connect(fresh)
        await settle()
        XCTAssertEqual(fresh.inFlight, 1, "the new account's first call is out")
        old.gated = false
        old.release()
        await settle()
        Task { await play.read() }
        await settle()
        XCTAssertEqual(fresh.inFlight, 1, "the old answer did not clear the new call's flag: no second call overlaps")
        XCTAssertEqual(fresh.maxInFlight, 1)
        fresh.gated = false
        fresh.release()
        await settle()
        XCTAssertEqual(fresh.inFlight, 0)
        XCTAssertEqual(fresh.visibleSent.count, 2, "the read asked for meanwhile goes out after, not beside, the first")
        XCTAssertEqual(old.visibleSent.count, 2, "nothing more goes to the old account")
    }

    func testAcceptWhileInATeamChecksTheInviteBeforeLeaving() async {
        let data = L19CityFakeData()
        let invite = L19CityInvite(inviteID: "41", fromNickname: "木木", fromAvatar: nil, title: nil, expiresAt: Date().addingTimeInterval(600))
        data.presence = .success(L19CityPresence(asked: true, visible: true, nextInSeconds: 30, count: 0, people: [], invites: [invite]))
        data.status = .success(teamOf(2))
        data.lists = .success(L19CityInviteLists(received: [], sent: []))
        let play = L19CityPlay()
        play.connect(data)
        play.gameOpened(pageID: "orienteering")
        await settle()
        XCTAssertNotNil(play.team)
        play.accept(invite, leavingCurrent: true)
        await settle()
        XCTAssertEqual(data.crewLeaves, 0, "a withdrawn invite never makes the player leave")
        XCTAssertNotNil(play.team, "the old team is kept")
        XCTAssertEqual(play.notice, .inviteGone)

        let expired = L19CityInvite(inviteID: "42", fromNickname: "阿树", fromAvatar: nil, title: nil, expiresAt: Date().addingTimeInterval(-1))
        play.accept(expired, leavingCurrent: true)
        await settle()
        XCTAssertEqual(data.crewLeaves, 0, "an invite that ran out never makes the player leave")

        data.lists = .success(L19CityInviteLists(received: [invite], sent: []))
        data.accept = .success(L19CityTeam(teamID: 9, conversationID: 90, isLeader: false, count: 3, code: nil,
                                           expiresAt: Date().addingTimeInterval(3_600)))
        play.accept(invite, leavingCurrent: true)
        await settle()
        XCTAssertEqual(data.crewLeaves, 1)
        XCTAssertEqual(play.team?.teamID, 9)
        XCTAssertNil(play.notice, "leaving for an accepted invite shows no 'team ended' line")
    }

    func testNoAnswerInTimeSaysNotConfirmed() async {
        let data = L19CityFakeData()
        let invite = L19CityInvite(inviteID: "41", fromNickname: "木木", fromAvatar: nil, title: nil, expiresAt: Date().addingTimeInterval(600))
        data.accept = .failure(.timeout)
        data.join = .failure(.timeout)
        let play = L19CityPlay()
        play.connect(data)
        play.gameOpened(pageID: "orienteering")
        await settle()
        play.accept(invite)
        await settle()
        XCTAssertNil(play.team)
        XCTAssertEqual(play.notice, .unsure, "accept: 还没确认 instead of nothing")
        XCTAssertTrue(play.join(code: "7K2M9QX4HB"))
        await settle()
        XCTAssertEqual(play.notice, .unsure, "join: 还没确认 instead of nothing")
        data.status = .success(teamOf(2, leader: false))
        play.accept(invite)
        await settle()
        XCTAssertEqual(play.team?.count, 2, "when the read finds the team, it is shown")
    }

    func testSignOutForgetsEverything() async {
        let data = L19CityFakeData()
        data.status = .success(L19CityTeam(teamID: 7, conversationID: 70, isLeader: false, count: 2, code: nil,
                                           expiresAt: Date().addingTimeInterval(3_600)))
        let play = L19CityPlay()
        play.connect(data)
        play.gameOpened(pageID: "orienteering")
        await settle()
        XCTAssertNotNil(play.team)
        play.connect(nil)
        XCTAssertFalse(play.available)
        XCTAssertNil(play.team)
        XCTAssertEqual(play.people, [])
    }
}

/// Scripted answers; records what was sent. Never talks to a server.
@MainActor
final class L19CityFakeData: L19CityPlayData {
    var flag = true
    var presence: L19CityResult<L19CityPresence> = .success(
        L19CityPresence(asked: true, visible: true, nextInSeconds: 30, count: 0, people: [], invites: []))
    var status: L19CityResult<L19CityTeam?> = .success(nil)
    var create: L19CityResult<L19CityTeam> = .failure(.failed)
    var inviteSend: L19CityResult<L19CitySentInvite> = .failure(.failed)
    /// Answers used first, one per send, before `inviteSend`.
    var inviteSendQueue: [L19CityResult<L19CitySentInvite>] = []
    var cancel: L19CityResult<L19CityInviteEnd> = .success(.cancelled)
    private(set) var listReads = 0
    private(set) var accepts = 0
    private(set) var blockScopes: [L19CityScope] = []
    private(set) var reportScopes: [L19CityScope] = []
    var lists: L19CityResult<L19CityInviteLists> = .success(L19CityInviteLists(received: [], sent: []))
    var accept: L19CityResult<L19CityTeam> = .failure(.failed)
    var report: L19CityResult<Bool> = .success(true)
    var block: L19CityResult<Bool> = .success(true)
    var join: L19CityResult<L19CityTeam> = .failure(.gone)
    /// Holds presence calls open until `release()`, to see what happens while one is out.
    var gated = false
    /// The server's own record of the switch: the answer says what the last call that carried `visible` set.
    var echoVisible = false
    private(set) var serverVisible = true
    private(set) var inFlight = 0
    private(set) var maxInFlight = 0
    private(set) var crewLeaves = 0
    private var waiting: [CheckedContinuation<Void, Never>] = []

    func release() {
        let held = waiting
        waiting = []
        held.forEach { $0.resume() }
    }

    private(set) var visibleSent: [Bool?] = []
    private(set) var createRequests: [UUID] = []
    private(set) var inviteRequests: [UUID] = []
    private(set) var statusReads = 0
    private(set) var leaves = 0

    func l19PlayTogetherOn() async -> Bool { flag }
    func l19CityCode() -> String? { nil }
    func l19CrewCreate(requestID: UUID) async -> L19CityResult<L19CityTeam> {
        createRequests.append(requestID)
        if case .success(let team) = create { status = .success(team) }
        return create
    }
    func l19CrewJoin(code: String) async -> L19CityResult<L19CityTeam> { join }
    func l19CrewStatus(teamID: Int) async -> L19CityResult<L19CityTeam?> {
        statusReads += 1
        return status
    }
    func l19CrewLeave(teamID: Int) async -> L19CityResult<Bool> {
        crewLeaves += 1
        status = .success(nil)
        return .success(true)
    }
    func l19Presence(scope: L19CityScope, visible: Bool?) async -> L19CityResult<L19CityPresence> {
        visibleSent.append(visible)
        inFlight += 1
        maxInFlight = max(maxInFlight, inFlight)
        if gated { await withCheckedContinuation { waiting.append($0) } }
        inFlight -= 1
        if let visible { serverVisible = visible }
        guard echoVisible, case .success(let answer) = presence else { return presence }
        return .success(L19CityPresence(asked: true, visible: serverVisible, nextInSeconds: answer.nextInSeconds, count: answer.count,
                                        people: answer.people, invites: answer.invites))
    }
    func l19PresenceLeave(scope: L19CityScope) async { leaves += 1 }
    func l19InviteSend(requestID: UUID, scope: L19CityScope, personRef: String) async -> L19CityResult<L19CitySentInvite> {
        inviteRequests.append(requestID)
        return inviteSendQueue.isEmpty ? inviteSend : inviteSendQueue.removeFirst()
    }
    func l19Invites() async -> L19CityResult<L19CityInviteLists> {
        listReads += 1
        return lists
    }
    func l19InviteAccept(inviteID: String) async -> L19CityResult<L19CityTeam> {
        accepts += 1
        return accept
    }
    func l19InviteDecline(inviteID: String) async -> L19CityResult<L19CityInviteEnd> { .success(.declined) }
    func l19InviteCancel(inviteID: String) async -> L19CityResult<L19CityInviteEnd> { cancel }
    func l19PersonBlock(personRef: String, scope: L19CityScope) async -> L19CityResult<Bool> {
        blockScopes.append(scope)
        return block
    }
    func l19PersonReport(personRef: String, scope: L19CityScope, reason: String, note: String?) async -> L19CityResult<Bool> {
        reportScopes.append(scope)
        return report
    }
}
