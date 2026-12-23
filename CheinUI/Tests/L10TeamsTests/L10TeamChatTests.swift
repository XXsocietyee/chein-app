import CheinDesign
import CheinRoute
import Testing
@testable import L10Teams

// 群聊 of a joined team opens the team's real conversation: the group whose key is exactly `team_<id>`,
// asked for once per tap, and never offered where the chat cannot be live.

@MainActor
private final class ChatFake: L10TeamsData {
    var opensTeamChat: Bool
    var answer: CheinLoad<Int>
    private(set) var asks = 0

    init(opens: Bool = true, answer: CheinLoad<Int> = .loaded(41)) {
        opensTeamChat = opens
        self.answer = answer
    }

    var isSignedIn: Bool { true }
    func myTeams() async -> CheinLoad<[L10TeamRowData]> { .empty }
    func nearbyTeams() async -> CheinLoad<[L10NearbyTeamData]> { .empty }
    func applyToNearbyTeam(id: Int) async -> L10TeamWriteResult { .notSent }
    func withdrawApplication(teamID: Int) async -> L10TeamWriteResult { .notSent }
    func lookUpInvite(code: String) async -> L10InviteLookupResult { .wrongCode(message: nil) }
    func joinTeam(teamID: Int, code: String) async -> L10TeamJoinResult { .notSent }
    func teamRegistrations() async -> CheinLoad<[L10TeamRegistrationData]> { .empty }
    func teamCreation(_ registration: L10TeamRegistrationData) async -> L10TeamCreationLoad { .ineligible }
    func createTeam(_ registration: L10TeamRegistrationData, size: Int, inviteOnly: Bool) async -> L10TeamCreateResult { .notSent }
    func team(id: Int) async -> CheinLoad<L10TeamDetailData> { .empty }
    func leaveTeam(id: Int) async -> L10TeamWriteResult { .notSent }

    func teamConversationID(teamID: Int) async -> CheinLoad<Int> {
        asks += 1
        try? await Task.sleep(nanoseconds: 50_000_000)
        return answer
    }
}

private func row(_ id: Int, group: Bool = true, _ key: String?) -> L10TeamChat.Row {
    L10TeamChat.Row(id: id, isGroup: group, key: key)
}

// MARK: finding the conversation

@Test func theTeamsGroupIsFoundAmongOtherChats() {
    let rows = [row(10, "club_3"), row(11, "team_8"), row(12, group: false, nil), row(13, "team_7")]
    #expect(L10TeamChat.conversationID(teamID: 7, rows: rows) == 13)
    #expect(L10TeamChat.conversationID(teamID: 8, rows: rows) == 11)
}

@Test func teamOneNeverMatchesTeamTwelve() {
    let rows = [row(20, "team_12"), row(21, "team_1x"), row(22, "xteam_1")]
    #expect(L10TeamChat.conversationID(teamID: 1, rows: rows) == nil)
    #expect(L10TeamChat.conversationID(teamID: 12, rows: rows + [row(23, "team_1")]) == 20)
    #expect(L10TeamChat.conversationID(teamID: 1, rows: rows + [row(23, "team_1")]) == 23)
}

@Test func aDirectChatWithTheTeamKeyIsNotTheTeamsChat() {
    #expect(L10TeamChat.conversationID(teamID: 5, rows: [row(30, group: false, "team_5")]) == nil)
}

@Test func noRowOrTwoRowsGiveNoConversation() {
    #expect(L10TeamChat.conversationID(teamID: 5, rows: []) == nil)
    #expect(L10TeamChat.conversationID(teamID: 5, rows: [row(40, "club_5")]) == nil)
    #expect(L10TeamChat.conversationID(teamID: 5, rows: [row(41, "team_5"), row(42, "team_5")]) == nil)
    #expect(L10TeamChat.conversationID(teamID: 0, rows: [row(43, "team_0")]) == nil)
}

// MARK: what the button does with the answer

@Test func theRouteCarriesConversationTeamAndName() {
    let answer = L10TeamChatOpener.answer(.loaded(41), teamID: 7, name: "慢慢走拍照队")
    #expect(answer == .open(["conversation": "41", "team": "7", "name": "慢慢走拍照队"]))
}

@Test func aLivePagePassesOnOnlyTheTeamChatRoute() {
    let route = L10TeamChat.params(conversationID: 41, teamID: 7, name: "t")
    #expect(L10TeamChat.forwarded(pageID: "channel-chat", params: route) == route)
    #expect(L10TeamChat.forwarded(pageID: "channel-chat", params: route.merging(["id": "c1"]) { first, _ in first }) == route)
    #expect(L10TeamChat.forwarded(pageID: "channel-chat", params: ["teamId": "7", "name": "t"]).isEmpty)
    #expect(L10TeamChat.forwarded(pageID: "channel-chat", params: ["conversation": "0", "team": "7"]).isEmpty)
    #expect(L10TeamChat.forwarded(pageID: "report", params: route).isEmpty)
}

@Test func aFailedReadNeverOpensAChat() {
    #expect(L10TeamChatOpener.answer(.failed(message: ""), teamID: 7, name: "t") == .failed(L10TablesWords.chatFailed))
    #expect(L10TeamChatOpener.answer(.empty, teamID: 7, name: "t") == .failed(L10TablesWords.chatFailed))
    #expect(L10TeamChatOpener.answer(.loaded(0), teamID: 7, name: "t") == .failed(L10TablesWords.chatFailed))
    #expect(L10TeamChatOpener.answer(.failed(message: L10TeamsDataMessage.offline), teamID: 7, name: "t") == .failed(L10TablesWords.offline))
    #expect(L10TeamChatOpener.answer(.failed(message: L10TeamsDataMessage.signedOut), teamID: 7, name: "t") == .failed(L10TablesWords.signIn))
    #expect(L10TeamChatOpener.answer(.failed(message: L10TeamsDataMessage.notMember), teamID: 7, name: "t") == .notMember)
}

@MainActor
@Test func aDoubleTapAsksOnce() async {
    let live = ChatFake()
    let opener = L10TeamChatOpener()
    async let first = opener.open(live: live, teamID: 7, name: "t")
    async let second = opener.open(live: live, teamID: 7, name: "t")
    let answers = await [first, second]
    #expect(live.asks == 1)
    #expect(answers.compactMap { $0 }.count == 1)
    #expect(opener.asking == nil)
}

@MainActor
@Test func whileAskingTheButtonIsBusy() async {
    let live = ChatFake()
    let opener = L10TeamChatOpener()
    let task = Task { await opener.open(live: live, teamID: 7, name: "t") }
    for _ in 0..<200 where opener.asking == nil { await Task.yield() }
    #expect(opener.asking == 7)
    let answer = await task.value
    #expect(answer == .open(["conversation": "41", "team": "7", "name": "t"]))
    #expect(opener.asking == nil)
}

@MainActor
@Test func withoutAMessagesSourceThereIsNoGroupChat() {
    #expect(L10TeamChatOpener.offered(sample: false, live: ChatFake(opens: false)) == false)
    #expect(L10TeamChatOpener.offered(sample: false, live: nil) == false)
    #expect(L10TeamChatOpener.offered(sample: false, live: ChatFake()) == true)
    // The sample pages keep their 群聊.
    #expect(L10TeamChatOpener.offered(sample: true, live: nil) == true)
}
