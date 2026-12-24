import CheinDesign
import CheinRoute
import Foundation
import XCTest
@testable import L19Games

/// City Orienteering on the channel page: order of the rows, seats, who sees the code, the button per person, when the
/// guest is set and removed, the re-read of the switch, and the answers of a phrase.
@MainActor
final class CityLobbyTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func person(_ ref: String, _ relation: L19CityRelation, _ invite: L19CityInviteState = .canInvite) -> L19CityPerson {
        L19CityPerson(personRef: ref, nickname: ref, avatar: nil, relation: relation, invite: invite)
    }

    private func team(leader: Bool, count: Int = 2, id: Int = 7) -> L19CityTeam {
        L19CityTeam(teamID: id, conversationID: 70, isLeader: leader, count: count, code: leader ? "7K2M9QX4HB" : nil,
                    expiresAt: now.addingTimeInterval(3_600))
    }

    private func settle() async {
        for _ in 0..<60 { await Task.yield() }
    }

    override func tearDown() async throws {
        CheinChannelGuests.shared.remove(L19CityLobbyCopy.guestID)
    }

    // MARK: - Groups and rows

    func testGroupsInThePageOrder() {
        XCTAssertEqual(L19CityLobbyRules.groups(phase: .ready, hasInvite: true, others: 3), [.invite, .team, .playing])
        XCTAssertEqual(L19CityLobbyRules.groups(phase: .ready, hasInvite: false, others: 0), [.team, .nobody])
        XCTAssertEqual(L19CityLobbyRules.groups(phase: .loading, hasInvite: true, others: 3), [.loading])
        XCTAssertEqual(L19CityLobbyRules.groups(phase: .signedOut, hasInvite: false, others: 0), [.signedOut])
        XCTAssertEqual(L19CityLobbyRules.groups(phase: .offline, hasInvite: false, others: 0), [.offline])
        XCTAssertEqual(L19CityLobbyRules.groups(phase: .failed, hasInvite: false, others: 0), [.failed])
    }

    func testPlayingShowsTeamMatesThenFriendsThenClubThenOthers() {
        let people = [person("a", .unrelated), person("b", .club), person("t", .team, .inYourTeam), person("c", .friend),
                      person("d", .unrelated), person("e", .friend), person("f", .unrelated), person("m", .friend, .inYourTeam)]
        let shown = L19CityLobbyRules.playingRows(people)
        XCTAssertEqual(shown.rows.map(\.personRef), ["t", "m", "c", "e", "b"])
        XCTAssertTrue(shown.more)
        XCTAssertEqual(L19CityLobbyRules.lobbyOrder(people).map(\.personRef), ["t", "m", "c", "e", "b", "a", "d", "f"])
        XCTAssertFalse(L19CityLobbyRules.playingRows(Array(people.prefix(3))).more)
        // The older channel's order is unchanged: no team mates.
        XCTAssertFalse(L19CityPlayRules.ordered(people).contains { $0.personRef == "t" })
        XCTAssertEqual(L19CityLobbyRules.rowButton(for: people[2], sent: nil, received: nil, now: now), .mate)
    }

    func testOnlyTeamMatesInTheGameIsNotNobody() {
        let mates = [person("t", .team, .inYourTeam)]
        XCTAssertEqual(L19CityLobbyRules.groups(phase: .ready, hasInvite: false, others: mates.count), [.team, .playing])
        XCTAssertEqual(L19CityLobbyRules.playingRows(mates).rows.map(\.personRef), ["t"])
        XCTAssertEqual(L19CityLobbyRules.invitable(mates, sent: [:], now: now), [], "the invite sheet leaves team mates out")
    }

    func testTheNewestInviteIsInThePill() async {
        let older = L19CityInvite(inviteID: "1", fromNickname: "old", fromAvatar: nil, title: "城市定向", expiresAt: Date().addingTimeInterval(600))
        let newest = L19CityInvite(inviteID: "2", fromNickname: "new", fromAvatar: nil, title: "城市定向", expiresAt: Date().addingTimeInterval(600))
        XCTAssertEqual(L19CityLobbyRules.pillInvite([newest, older]), newest)
        let data = L19CityLobbyFakeData()
        data.presence = .success(L19CityPresence(asked: true, visible: true, nextInSeconds: 300, count: 0, people: [],
                                                 invites: [newest, older]))
        let play = L19CityPlay()
        play.connect(data)
        play.gameOpened(pageID: "orienteering")
        await settle()
        XCTAssertEqual(L19CityLobbyRules.pillInvite(play.invites), newest)
        XCTAssertEqual(play.arriving, newest, "the server sends the newest first")
        play.gameClosed()
    }

    func testPlayingCountsThePlayer() {
        XCTAssertEqual(L19CityLobbyRules.playing(count: 22), 23)
        XCTAssertEqual(L19CityLobbyRules.playing(count: 0), 1)
        XCTAssertNil(L19CityLobbyRules.playing(count: nil))
        XCTAssertEqual(L19CityLobbyCopy.playing(23).text(.zh), "23 在玩")
        XCTAssertEqual(L19CityLobbyCopy.playing(23).text(.en), "23 playing")
    }

    func testSeatsAndTheUnknownMate() {
        let mate = person("m", .team, .inYourTeam)
        let seats = L19CityPlayRules.seats(team: team(leader: true, count: 3), people: [mate, person("x", .friend)])
        XCTAssertEqual(seats, [.me, .mate(mate), .taken, .open])
        XCTAssertEqual(L19CityTeamRow.member(.taken, lang: .zh)?.name, "队友")
        XCTAssertEqual(L19CityTeamRow.member(.me, lang: .zh)?.name, "我")
        XCTAssertNil(L19CityTeamRow.member(.open, lang: .zh))
    }

    func testOnlyTheLeaderSeesTheCodeAndHearsTheTeamEnds() {
        XCTAssertTrue(L19CityLobbyRules.showsCode(team(leader: true)))
        XCTAssertFalse(L19CityLobbyRules.showsCode(team(leader: false)))
        XCTAssertFalse(L19CityLobbyRules.showsCode(nil))
        XCTAssertEqual(L19CityLobbyRules.leaveDetail(team(leader: true))?.text(.zh), "队伍将解散")
        XCTAssertNil(L19CityLobbyRules.leaveDetail(team(leader: false)))
    }

    func testButtonPerPerson() {
        let open = person("a", .friend)
        XCTAssertEqual(L19CityLobbyRules.rowButton(for: open, sent: nil, received: nil, now: now), .invite)
        let waiting = L19CitySentInvite(inviteID: "1", state: .waiting, expiresAt: now.addingTimeInterval(600))
        XCTAssertEqual(L19CityLobbyRules.rowButton(for: open, sent: waiting, received: nil, now: now), .invited(withdraw: true))
        let expired = L19CitySentInvite(inviteID: "1", state: .expired, expiresAt: now)
        XCTAssertEqual(L19CityLobbyRules.rowButton(for: open, sent: expired, received: nil, now: now), .invite)
        // The server knows of an invite this phone did not send: 已邀请 without 撤回邀请.
        XCTAssertEqual(L19CityLobbyRules.rowButton(for: person("b", .club, .sent), sent: nil, received: nil, now: now),
                       .invited(withdraw: false))
        let theirs = L19CityInvite(inviteID: "9", fromNickname: "a", fromAvatar: nil, title: nil, expiresAt: now.addingTimeInterval(600))
        XCTAssertEqual(L19CityLobbyRules.rowButton(for: open, sent: nil, received: theirs, now: now), .accept(theirs))
        XCTAssertEqual(L19CityLobbyRules.rowButton(for: person("c", .team, .inYourTeam), sent: nil, received: nil, now: now), .mate)
        XCTAssertEqual(L19CityLobbyRules.rowButton(for: person("d", .unrelated, .unavailable), sent: nil, received: nil, now: now), .none)
        XCTAssertEqual(L19CityLobbyRules.invitable([open, person("d", .unrelated, .unavailable)], sent: [:], now: now).map(\.personRef), ["a"])
    }

    // MARK: - Guest

    func testGuestRule() {
        let key = L19CityLobbyRules.GuestKey(playing: 23, visible: true)
        XCTAssertEqual(L19CityLobbyRules.guestAction(open: false, available: true, key: key, shown: nil), .keep)
        XCTAssertEqual(L19CityLobbyRules.guestAction(open: false, available: true, key: key, shown: key), .remove)
        XCTAssertEqual(L19CityLobbyRules.guestAction(open: true, available: false, key: key, shown: key), .remove)
        XCTAssertEqual(L19CityLobbyRules.guestAction(open: true, available: true, key: key, shown: nil), .set(key))
        XCTAssertEqual(L19CityLobbyRules.guestAction(open: true, available: true, key: key, shown: key), .keep)
        let more = L19CityLobbyRules.GuestKey(playing: 24, visible: true)
        XCTAssertEqual(L19CityLobbyRules.guestAction(open: true, available: true, key: more, shown: key), .set(more))
        let hidden = L19CityLobbyRules.GuestKey(playing: 23, visible: false)
        XCTAssertEqual(L19CityLobbyRules.guestAction(open: true, available: true, key: hidden, shown: key), .set(hidden))
    }

    func testGuestIsSetWhileTheGameIsOpenAndRemovedOnCloseAndSignOut() async {
        let data = L19CityLobbyFakeData()
        let play = L19CityPlay()
        play.connect(data)
        await settle()
        XCTAssertTrue(play.available)
        XCTAssertNil(CheinChannelGuests.shared.guest(L19CityLobbyCopy.guestID), "never while the game is closed")

        play.gameOpened(pageID: "orienteering")
        await settle()
        let guest = CheinChannelGuests.shared.guest(L19CityLobbyCopy.guestID)
        XCTAssertEqual(guest?.subtitle.text(.zh), "3 在玩")
        XCTAssertEqual(guest?.menu.map(\.title.zh), ["邀请好友", "隐身"])

        play.gameClosed()
        XCTAssertNil(CheinChannelGuests.shared.guest(L19CityLobbyCopy.guestID))

        play.gameOpened(pageID: "orienteering")
        await settle()
        XCTAssertNotNil(CheinChannelGuests.shared.guest(L19CityLobbyCopy.guestID))
        play.connect(nil)
        XCTAssertNil(CheinChannelGuests.shared.guest(L19CityLobbyCopy.guestID), "sign-out removes it")
    }

    func testGuestWaitsForTheSwitchAndGoesWhenItTurnsOff() async {
        let data = L19CityLobbyFakeData()
        data.answer = .unknown
        let play = L19CityPlay()
        play.connect(data)
        await settle()
        play.gameOpened(pageID: "orienteering")
        await settle()
        XCTAssertNil(CheinChannelGuests.shared.guest(L19CityLobbyCopy.guestID))
        data.answer = .on
        play.retry()
        await settle()
        XCTAssertNotNil(CheinChannelGuests.shared.guest(L19CityLobbyCopy.guestID), "set when available turns true while open")
        data.presence = .failure(.off)
        play.retry()
        await settle()
        XCTAssertFalse(play.available)
        XCTAssertNil(CheinChannelGuests.shared.guest(L19CityLobbyCopy.guestID))
    }

    // MARK: - Switch

    func testSwitchThatCouldNotBeReadIsReadAgainWhenTheGameOpens() async {
        let data = L19CityLobbyFakeData()
        data.answer = .unknown
        let play = L19CityPlay()
        play.connect(data)
        await settle()
        XCTAssertEqual(play.playSwitch, .unknown)
        XCTAssertFalse(play.available)
        XCTAssertEqual(data.switchReads, 1)

        data.answer = .on
        play.gameOpened(pageID: "orienteering")
        await settle()
        XCTAssertEqual(data.switchReads, 2)
        XCTAssertTrue(play.available)
        play.gameClosed()
    }

    func testRealOffIsNotReadAgain() async {
        let data = L19CityLobbyFakeData()
        data.answer = .off
        let play = L19CityPlay()
        play.connect(data)
        await settle()
        XCTAssertEqual(play.playSwitch, .off)
        play.gameOpened(pageID: "orienteering")
        await settle()
        play.gameClosed()
        play.gameOpened(pageID: "orienteering")
        await settle()
        XCTAssertEqual(data.switchReads, 1)
        XCTAssertFalse(play.available)
        play.gameClosed()
    }

    func testSwitchRule() {
        XCTAssertTrue(L19CityLobbyRules.rereadsSwitch(.unknown, reading: false))
        XCTAssertFalse(L19CityLobbyRules.rereadsSwitch(.unknown, reading: true))
        XCTAssertFalse(L19CityLobbyRules.rereadsSwitch(.off, reading: false))
        XCTAssertFalse(L19CityLobbyRules.rereadsSwitch(.on, reading: false))
        // The retry is planned also while a read is out: that read may fail.
        XCTAssertTrue(L19CityLobbyRules.plansSwitchRetry(.unknown))
        XCTAssertFalse(L19CityLobbyRules.plansSwitchRetry(.off))
        XCTAssertFalse(L19CityLobbyRules.plansSwitchRetry(.on))
        XCTAssertEqual(L19CityLobbyRules.switchRetrySeconds, 30)
    }

    // MARK: - Phrases

    func testPhraseAnswers() {
        XCTAssertEqual(L19CityPhraseAnswer.from(status: 200, envelope: nil, errorCode: nil), .sent)
        XCTAssertEqual(L19CityPhraseAnswer.from(status: 200, envelope: 0, errorCode: nil), .sent)
        XCTAssertEqual(L19CityPhraseAnswer.from(status: 429, envelope: nil, errorCode: "PHRASE_TOO_FAST"), .tooFast)
        XCTAssertEqual(L19CityPhraseAnswer.from(status: 200, envelope: 429, errorCode: "PHRASE_TOO_FAST"), .tooFast)
        XCTAssertEqual(L19CityPhraseAnswer.from(status: 404, envelope: nil, errorCode: "CREW_OFF"), .off)
        XCTAssertEqual(L19CityPhraseAnswer.from(status: 404, envelope: nil, errorCode: nil), .off, "the route is not there")
        XCTAssertEqual(L19CityPhraseAnswer.from(status: 404, envelope: nil, errorCode: "CREW_GONE"), .gone)
        XCTAssertEqual(L19CityPhraseAnswer.from(status: 404, envelope: nil, errorCode: "SOMETHING_ELSE"), .failed)
        XCTAssertEqual(L19CityPhraseAnswer.from(status: 401, envelope: nil, errorCode: nil), .signedOut)
        XCTAssertEqual(L19CityPhraseAnswer.from(status: 500, envelope: nil, errorCode: nil), .failed)

        XCTAssertEqual(L19CityLobbyRules.outcome(.sent), .sent)
        XCTAssertEqual(L19CityLobbyRules.outcome(.tooFast), .line(CheinCopy(zh: "请稍后再发", en: "Try again shortly"), keepsRequest: false))
        XCTAssertEqual(L19CityLobbyRules.outcome(.timeout), .line(L19CityLobbyCopy.timedOut, keepsRequest: true))
        XCTAssertEqual(L19CityLobbyRules.outcome(.failed), .line(L19CityLobbyCopy.sendFailed, keepsRequest: true))
        XCTAssertEqual(L19CityLobbyRules.outcome(.signedOut), .line(L19CityLobbyCopy.signedOut, keepsRequest: false))
        XCTAssertEqual(L19CityLobbyRules.outcome(.off), .hideRow)
        XCTAssertEqual(L19CityLobbyRules.outcome(.gone), .teamGone)
        XCTAssertEqual(L19CityPhrase.allCases.map { $0.title.en }, ["I’m ready", "Wait for me", "I’m here", "I need help"])
        XCTAssertEqual(L19CityPhrase.allCases.map(\.rawValue), ["READY", "WAIT", "ARRIVED", "HELP"])
        XCTAssertEqual(L19CityPhrase.allCases.map { $0.title.zh }, ["准备好了", "等我一下", "我到了", "需要帮忙"])
    }

    func testPhraseKeepsItsRequestAfterATimeoutAndHidesOnCrewOff() async {
        let sample = L19CityPhrasesSample()
        let model = L19CityLobbyModel()
        model.phrasesData = sample
        model.cooldown = 0
        let play = L19CityPlay()
        let taps = play.tapped

        sample.answer = .timeout
        model.send(.ready, team: team(leader: false), play: play)
        await settle()
        XCTAssertEqual(play.tapped, taps + 1, "a light tap through the counter")
        XCTAssertEqual(model.phraseLine, L19CityLobbyCopy.timedOut)
        sample.answer = .sent
        model.send(.ready, team: team(leader: false), play: play)
        await settle()
        XCTAssertEqual(sample.sent.count, 2)
        XCTAssertEqual(sample.sent[0].requestID, sample.sent[1].requestID, "the same request after a timeout")
        model.send(.ready, team: team(leader: false), play: play)
        await settle()
        XCTAssertNotEqual(sample.sent[1].requestID, sample.sent[2].requestID, "a new request once sent")

        sample.answer = .tooFast
        model.send(.wait, team: team(leader: false), play: play)
        await settle()
        XCTAssertEqual(model.phraseLine?.zh, "请稍后再发")
        XCTAssertTrue(model.showsPhrases)

        sample.answer = .off
        model.send(.help, team: team(leader: false), play: play)
        await settle()
        XCTAssertFalse(model.showsPhrases)
    }

    func testCrewGoneReadsTheTeamAndSaysItEnded() async {
        let sample = L19CityPhrasesSample()
        sample.answer = .gone
        let model = L19CityLobbyModel()
        model.phrasesData = sample
        model.cooldown = 0
        model.send(.ready, team: team(leader: false), play: L19CityPlay())
        await settle()
        XCTAssertEqual(model.phraseLine?.zh, "队伍已解散")
        XCTAssertTrue(model.showsPhrases, "CREW_GONE is not the switch: the row is not hidden for the visit")
    }

    func testAnotherTeamStartsClean() async {
        let sample = L19CityPhrasesSample()
        let model = L19CityLobbyModel()
        model.phrasesData = sample
        model.cooldown = 0
        let play = L19CityPlay()

        sample.answer = .timeout
        model.send(.ready, team: team(leader: false, id: 7), play: play)
        await settle()
        XCTAssertNotNil(model.phraseLine)
        // Straight from one team to another: nothing of team 7 is sent for team 8.
        model.send(.ready, team: team(leader: false, id: 8), play: play)
        await settle()
        XCTAssertEqual(sample.sent.count, 2)
        XCTAssertNotEqual(sample.sent[0].requestID, sample.sent[1].requestID)

        // An answer that arrives after the change is ignored.
        sample.answer = .off
        model.send(.help, team: team(leader: false, id: 8), play: play)
        model.follow(teamID: 9)
        await settle()
        XCTAssertTrue(model.showsPhrases)
        XCTAssertNil(model.phraseLine)
        XCTAssertTrue(model.cooling.isEmpty)
    }

    func testSentPhraseIsDisabledShortly() {
        let model = L19CityLobbyModel()
        model.phrasesData = L19CityPhrasesSample()
        model.send(.arrived, team: team(leader: true), play: L19CityPlay())
        XCTAssertTrue(model.cooling.contains(.arrived))
    }
}

/// The channel's routes with a switch that can also be unreadable.
@MainActor
final class L19CityLobbyFakeData: L19CityPlayData {
    var answer: L19CitySwitch = .on
    var presence: L19CityResult<L19CityPresence> = .success(L19CityPresence(
        asked: true, visible: true, nextInSeconds: 300, count: 2,
        people: [L19CityPerson(personRef: "a", nickname: "a", avatar: nil, relation: .friend, invite: .canInvite)], invites: []))
    private(set) var switchReads = 0

    func l19PlayTogetherOn() async -> Bool { answer == .on }
    func l19PlayTogether() async -> L19CitySwitch {
        switchReads += 1
        return answer
    }
    func l19CityCode() -> String? { nil }
    func l19CrewCreate(requestID: UUID) async -> L19CityResult<L19CityTeam> { .failure(.failed) }
    func l19CrewJoin(code: String) async -> L19CityResult<L19CityTeam> { .failure(.gone) }
    func l19CrewStatus(teamID: Int) async -> L19CityResult<L19CityTeam?> { .success(nil) }
    func l19CrewLeave(teamID: Int) async -> L19CityResult<Bool> { .success(true) }
    func l19Presence(scope: L19CityScope, visible: Bool?) async -> L19CityResult<L19CityPresence> { presence }
    func l19PresenceLeave(scope: L19CityScope) async {}
    func l19InviteSend(requestID: UUID, scope: L19CityScope, personRef: String) async -> L19CityResult<L19CitySentInvite> {
        .failure(.failed)
    }
    func l19Invites() async -> L19CityResult<L19CityInviteLists> { .success(L19CityInviteLists(received: [], sent: [])) }
    func l19InviteAccept(inviteID: String) async -> L19CityResult<L19CityTeam> { .failure(.gone) }
    func l19InviteDecline(inviteID: String) async -> L19CityResult<L19CityInviteEnd> { .success(.declined) }
    func l19InviteCancel(inviteID: String) async -> L19CityResult<L19CityInviteEnd> { .success(.cancelled) }
    func l19PersonBlock(personRef: String, scope: L19CityScope) async -> L19CityResult<Bool> { .success(true) }
    func l19PersonReport(personRef: String, scope: L19CityScope, reason: String, note: String?) async -> L19CityResult<Bool> {
        .success(true)
    }
}
