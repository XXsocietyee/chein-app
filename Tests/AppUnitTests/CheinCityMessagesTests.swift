import Combine
import XCTest
import CheinDesign
import CheinRoute
import L06Messages
import L19Games
#if canImport(QuestifyApp)
@testable import QuestifyApp
#else
@testable import Questify
#endif

/// Lane city-messages (BRIEF-5): which state the 消息 screen shows, fill without and with the channel, the draft kept,
/// and the quick phrases.
@MainActor
final class CheinCityMessagesTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func team(minutes: Double = 102, conversation: Int = 77) -> L19CityTeam {
        L19CityTeam(teamID: 5, conversationID: conversation, isLeader: true, count: 3, code: nil,
                    expiresAt: now.addingTimeInterval(minutes * 60))
    }

    // MARK: State

    func testSignedOutWinsOverEverything() {
        XCTAssertEqual(CheinCityMessagesRules.state(signedIn: false, available: true, team: team(), teamGone: false, now: now), .signedOut)
        XCTAssertEqual(CheinCityMessagesRules.state(signedIn: false, available: false, team: nil, teamGone: false, now: now), .signedOut)
    }

    func testSwitchOffShowsOnlyRecentConversations() {
        XCTAssertEqual(CheinCityMessagesRules.state(signedIn: true, available: false, team: nil, teamGone: false, now: now), .recent)
        // The team chat stays behind `available`, even when a team is still known.
        XCTAssertEqual(CheinCityMessagesRules.state(signedIn: true, available: false, team: team(), teamGone: false, now: now), .recent)
    }

    func testNoTeam() {
        XCTAssertEqual(CheinCityMessagesRules.state(signedIn: true, available: true, team: nil, teamGone: false, now: now), .noTeam)
    }

    func testTeam() {
        let t = team()
        XCTAssertEqual(CheinCityMessagesRules.state(signedIn: true, available: true, team: t, teamGone: false, now: now), .team(t))
    }

    func testTeamEnded() {
        XCTAssertEqual(CheinCityMessagesRules.state(signedIn: true, available: true, team: team(minutes: 0), teamGone: false, now: now), .teamEnded)
        XCTAssertEqual(CheinCityMessagesRules.state(signedIn: true, available: true, team: nil, teamGone: true, now: now), .teamEnded)
    }

    // MARK: Draft kept

    func testChatIdentityStaysForTheSameConversation() {
        let a = CheinCityMessagesRules.state(signedIn: true, available: true, team: team(minutes: 100), teamGone: false, now: now)
        // Thirty seconds later (Story and back, a second fill): the same chat, so its draft is still there.
        let b = CheinCityMessagesRules.state(signedIn: true, available: true, team: team(minutes: 99.5), teamGone: false, now: now)
        XCTAssertEqual(CheinCityMessagesRules.chatIdentity(a), 77)
        XCTAssertEqual(CheinCityMessagesRules.chatIdentity(a), CheinCityMessagesRules.chatIdentity(b))
        XCTAssertNil(CheinCityMessagesRules.chatIdentity(.noTeam))
    }

    func testSecondFillStillHasBothSideScreens() {
        // The view itself keeps its state through the pager's hosting controller (one per screen per visit); here only
        // that a second fill still supplies both side screens.
        let shell = CheinCityShell.shared
        CheinCityScreens.fill(available: false, shell: shell)
        CheinCityScreens.fill(available: true, shell: shell)
        XCTAssertNotNil(shell.slots?.messages)
        XCTAssertNotNil(shell.slots?.pet)
        CheinCityScreens.fill(available: false, shell: shell)
    }

    // MARK: Fill

    func testFillWithoutChannel() {
        XCTAssertEqual(CheinCityScreensRules.parts(available: false), .init(channel: false, notice: false))
        CheinCityScreens.fill(available: false)
        XCTAssertNil(CheinCityShell.shared.slots?.channel)
        XCTAssertNil(CheinCityShell.shared.slots?.notice)
    }

    func testFillWithChannel() {
        XCTAssertEqual(CheinCityScreensRules.parts(available: true), .init(channel: true, notice: true))
        CheinCityScreens.fill(available: true)
        XCTAssertNotNil(CheinCityShell.shared.slots?.channel)
        XCTAssertNotNil(CheinCityShell.shared.slots?.notice)
        CheinCityScreens.fill(available: false)
    }

    // MARK: Strip

    func testTimeLeft() {
        XCTAssertEqual(CheinCityMessagesRules.timeLeft(minutes: 102).zh, "还剩 1 小时 42 分")
        XCTAssertEqual(CheinCityMessagesRules.timeLeft(minutes: 120).zh, "还剩 2 小时")
        XCTAssertEqual(CheinCityMessagesRules.timeLeft(minutes: 9).en, "9 min left")
        XCTAssertEqual(CheinCityMessagesRules.timeLeft(minutes: -3).zh, "还剩 0 分")
    }

    func testFacesAreOnlyRealPeople() {
        let mate = L19CityPerson(personRef: "r1", nickname: "阿树", avatar: nil, relation: .team, invite: .inYourTeam)
        let other = L19CityPerson(personRef: "r2", nickname: "路人", avatar: nil, relation: .unrelated, invite: .canInvite)
        XCTAssertEqual(CheinCityMessagesRules.faces(team: team(), people: [mate, other], me: "我"), ["阿", "我"])
        XCTAssertEqual(CheinCityMessagesRules.faces(team: team(), people: [], me: nil), [])
    }

    func testRecentLeavesOutRequestsAndSortsNewestFirst() {
        let old = CheinCityMessagesConversation(id: 1, title: .init(zh: "a", en: "a"), lastAt: now, unread: 0, isRequest: false, peerID: 9)
        let new = CheinCityMessagesConversation(id: 2, title: .init(zh: "b", en: "b"), lastAt: now.addingTimeInterval(60), unread: 1, isRequest: false, peerID: nil)
        let request = CheinCityMessagesConversation(id: 3, title: .init(zh: "c", en: "c"), lastAt: now.addingTimeInterval(120), unread: 1, isRequest: true, peerID: nil)
        XCTAssertEqual(CheinCityMessagesRules.recent([old, request, new]).map(\.id), [2, 1])
        XCTAssertEqual(old.params, ["conversation": "1", "peer": "u9"])
    }

    // MARK: On screen and pages over the game (review, after #767)

    func testChatVisibleOnlyOnMessagesWithNothingOverIt() {
        for screen: CheinCityShell.Screen? in [.story, .pet, nil] {
            XCTAssertFalse(CheinCityMessagesRules.chatVisible(showing: screen, channelOpen: false, pageOpen: false))
        }
        XCTAssertTrue(CheinCityMessagesRules.chatVisible(showing: .messages, channelOpen: false, pageOpen: false))
        XCTAssertFalse(CheinCityMessagesRules.chatVisible(showing: .messages, channelOpen: true, pageOpen: false))
        XCTAssertFalse(CheinCityMessagesRules.chatVisible(showing: .messages, channelOpen: false, pageOpen: true))
    }

    func testShellShowingGoesBackToNilAfterAVisit() {
        let shell = CheinCityShell.shared
        var seen: [CheinCityShell.Screen?] = []
        let watch = shell.$showing.dropFirst().sink { seen.append($0) }
        shell.setShowing(.story)
        shell.setShowing(.messages)
        shell.setShowing(.messages) // no change, nothing published
        shell.setShowing(nil)       // the visit closed
        XCTAssertNil(shell.showing)
        XCTAssertEqual(seen, [.story, .messages, nil])
        watch.cancel()
    }

    func testImChatStaysTheLanePageAndMemberProfileGoesToTheApp() {
        XCTAssertNil(CheinSessionPage.path(for: "im-chat"))
        XCTAssertNil(CheinSessionPage.pathUnlessNative(for: "im-chat"))
        XCTAssertNil(CheinSessionPage.memberProfilePath(id: "im-chat", params: ["conversation": "12"]))
        XCTAssertEqual(CheinSessionPage.memberProfilePath(id: "member-profile", params: ["id": "42"]), "member-profile/42")
    }

    // MARK: Account change (review 9db56b752)

    private func row(_ id: Int) -> L06LiveConversation {
        L06LiveConversation(id: id, kind: .direct, title: "p\(id)", peerID: nil, lastAt: now, unread: 0, muted: false)
    }

    func testAnotherAccountNeverSeesTheLastRows() async {
        let box = Box()
        box.answer = .answer(.loaded([row(1)]))
        var phases: [CheinCityMessagesRecent.Phase] = []
        let recent = CheinCityMessagesRecent(read: { box.answer }, account: { box.account })
        await recent.load(force: true)
        XCTAssertEqual(recent.phase.ids, [1])
        // A changes straight to B, and B's first read fails: A's rows must not stay.
        box.account = "B"
        box.answer = .answer(.failed(message: ""))
        let watch = recent.$phase.sink { phases.append($0) }
        await recent.load(force: true)
        XCTAssertEqual(phases.dropFirst().first, .loading)
        XCTAssertEqual(recent.phase, .failed)
        XCTAssertEqual(recent.readFor, "B")
        watch.cancel()
    }

    func testAnswerForTheLastAccountIsDropped() async {
        let account: String? = "A"
        // The read for A is slow: the account changes to B before it answers.
        let box = Box()
        box.account = account
        let first = row(1)
        let recent = CheinCityMessagesRecent(read: {
            box.account = "B"
            return .answer(.loaded([first]))
        }, account: { box.account })
        await recent.load(force: true)
        XCTAssertEqual(recent.phase, .loading)
        XCTAssertNil(recent.phase.ids)
    }

    func testSameAccountSecondReadKeepsRowsWithoutSpinner() async {
        let box = Box()
        box.answer = .answer(.loaded([row(1)]))
        var phases: [CheinCityMessagesRecent.Phase] = []
        let recent = CheinCityMessagesRecent(read: { box.answer }, account: { box.account })
        await recent.load(force: true)
        box.answer = .answer(.failed(message: ""))
        let watch = recent.$phase.sink { phases.append($0) }
        await recent.load(force: true)
        XCTAssertFalse(phases.contains(.loading))
        XCTAssertEqual(recent.phase.ids, [1])
        watch.cancel()
    }

    // MARK: Later points of the review

    #if DEBUG
    func testReplyAfterTheTeamChangedIsDropped() async {
        let sample = CheinCityPhrasesSample()
        let model = CheinCityMessagesPhrases(data: sample)
        await model.load(teamID: 6)
        sample.answer = .failed(.gone)
        // A reply for team 5 arrives while team 6's catalogue is on screen.
        await model.send(model.phrases[0], team: team())
        XCTAssertEqual(model.phrases.count, 4)
        XCTAssertEqual(model.loadedFor, 6)
        XCTAssertNil(model.failed)
    }
    #endif

    func testSignOutFillsWithoutTheChannel() {
        let shell = CheinCityShell.shared
        let available = PassthroughSubject<Bool, Never>()
        let watch = CheinCityScreens.observe(available.eraseToAnyPublisher(), shell: shell)
        available.send(true)
        XCTAssertNotNil(shell.slots?.channel)
        XCTAssertNotNil(shell.slots?.notice)
        // Sign-out: #758's connect(nil) turns `available` false, so the last fill has no channel and no notice.
        L19CityPlay.shared.connect(nil)
        XCTAssertFalse(L19CityPlay.shared.available)
        available.send(L19CityPlay.shared.available)
        XCTAssertNil(shell.slots?.channel)
        XCTAssertNil(shell.slots?.notice)
        XCTAssertNotNil(shell.slots?.messages)
        watch.cancel()
    }

    // MARK: Recent list

    func testSecondReadThatFailsKeepsTheRows() {
        let rows: CheinCityMessagesRecent.Phase = .loaded([
            CheinCityMessagesConversation(id: 1, title: .init(zh: "a", en: "a"), lastAt: now, unread: 1, isRequest: false, peerID: nil),
        ])
        XCTAssertEqual(CheinCityMessagesRecent.next(rows, after: .failed(message: "")), rows)
        XCTAssertEqual(CheinCityMessagesRecent.next(.loading, after: .failed(message: "")), .failed)
        let read = L06LiveConversation(id: 1, kind: .direct, title: "a", peerID: nil, lastAt: now, unread: 0, muted: false)
        if case .loaded(let after) = CheinCityMessagesRecent.next(rows, after: .loaded([read])) {
            XCTAssertEqual(after.first?.unread, 0)
        } else {
            XCTFail("expected rows")
        }
    }

    func testJustNow() {
        XCTAssertEqual(CheinCityMessagesTime.relative(now.addingTimeInterval(-30), lang: .zh, now: now), "刚刚")
        XCTAssertEqual(CheinCityMessagesTime.relative(now.addingTimeInterval(-59), lang: .en, now: now), "Just now")
        // A server time slightly ahead of the phone.
        XCTAssertEqual(CheinCityMessagesTime.relative(now.addingTimeInterval(20), lang: .zh, now: now), "刚刚")
        XCTAssertNotEqual(CheinCityMessagesTime.relative(now.addingTimeInterval(-7200), lang: .zh, now: now), "刚刚")
    }

    // MARK: Phrases

    func testPhraseCatalogueDecoding() {
        let data = Data(#"{"code":0,"data":{"phrases":[{"phraseId":1,"text":"准备好了","textEn":"Ready"},{"phraseId":"wait","text":"等我一下"},{"phraseId":1,"text":"dup"},{"text":"no id"},{"phraseId":"x"}]}}"#.utf8)
        let phrases = CheinCityPhrasesDecode.phrases(data)
        XCTAssertEqual(phrases?.map(\.id), ["1", "wait"])
        XCTAssertEqual(phrases?.first?.number, 1)
        XCTAssertEqual(phrases?.first?.text(english: true), "Ready")
        XCTAssertEqual(phrases?.last?.text(english: true), "等我一下")
        XCTAssertEqual(CheinCityPhrasesDecode.phrases(Data("[]".utf8)), [])
        XCTAssertNil(CheinCityPhrasesDecode.phrases(Data("nope".utf8)))
    }

    #if DEBUG
    func testEmptyCatalogueLeavesTheRowOut() async {
        let sample = CheinCityPhrasesSample()
        sample.catalogue = .success([])
        let model = CheinCityMessagesPhrases(data: sample)
        await model.load(teamID: 5)
        XCTAssertTrue(model.phrases.isEmpty)
    }

    func testSameRequestIDAfterATimeout() async {
        let sample = CheinCityPhrasesSample()
        let model = CheinCityMessagesPhrases(data: sample)
        await model.load(teamID: 5)
        let phrase = model.phrases[0]
        sample.answer = .timeout
        await model.send(phrase, team: team())
        XCTAssertEqual(model.failed, phrase.id)
        sample.answer = .sent
        await model.send(phrase, team: team())
        XCTAssertEqual(sample.sent.count, 2)
        XCTAssertEqual(sample.sent[0].requestID, sample.sent[1].requestID)
        XCTAssertNil(model.failed)
        // Sent: the next tap is a new request.
        XCTAssertNotEqual(model.requestID(for: phrase), sample.sent[1].requestID)
        XCTAssertEqual(model.sentTick, 2)
    }

    func testNewTeamReadsTheCatalogueAgainAfterGone() async {
        let sample = CheinCityPhrasesSample()
        let model = CheinCityMessagesPhrases(data: sample)
        await model.load(teamID: 5)
        sample.answer = .failed(.gone)
        await model.send(model.phrases[0], team: team())
        XCTAssertTrue(model.phrases.isEmpty)
        // Team A ended; team B starts in the same visit.
        await model.load(teamID: 6)
        XCTAssertEqual(sample.reads, 2)
        XCTAssertEqual(model.phrases.count, 4)
    }

    func testAnotherTeamReadsTheCatalogueAgain() async {
        let sample = CheinCityPhrasesSample()
        let model = CheinCityMessagesPhrases(data: sample)
        await model.load(teamID: 5)
        await model.load(teamID: 5)
        XCTAssertEqual(sample.reads, 1)
        await model.load(teamID: 6)
        XCTAssertEqual(sample.reads, 2)
        XCTAssertEqual(model.loadedFor, 6)
    }

    func testFailedReadIsTriedAgain() async {
        let sample = CheinCityPhrasesSample()
        let model = CheinCityMessagesPhrases(data: sample)
        let list = try! sample.catalogue.get()
        sample.catalogue = .failure(.offline)
        await model.load(teamID: 5)
        XCTAssertTrue(model.phrases.isEmpty)
        XCTAssertNil(model.loadedFor)
        sample.catalogue = .success(list)
        // The screen opens again (or the team changes): the catalogue is read again.
        await model.load(teamID: 5)
        XCTAssertEqual(sample.reads, 2)
        XCTAssertEqual(model.phrases.count, 4)
    }

    func testTeamGoneRemovesTheRow() async {
        let sample = CheinCityPhrasesSample()
        let model = CheinCityMessagesPhrases(data: sample)
        await model.load(teamID: 5)
        sample.answer = .failed(.gone)
        await model.send(model.phrases[0], team: team())
        XCTAssertTrue(model.phrases.isEmpty)
    }
    #endif
}

private extension CheinCityMessagesRecent.Phase {
    var ids: [Int]? {
        if case .loaded(let rows) = self { return rows.map(\.id) }
        return nil
    }
}

/// Mutable test state the reading closures share (a class, so the closures need no captured `var`).
@MainActor
private final class Box {
    var account: String? = "A"
    var answer: CheinCityMessagesRecent.Reading = .answer(.empty)
}
