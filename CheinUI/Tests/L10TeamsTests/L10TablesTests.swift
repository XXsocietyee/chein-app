import CheinDesign
import CheinRoute
import Testing
@testable import L10Teams

// pickup-teams round tables (ui2-1222 r5 #tm): seat positions, server answers, no colour before the yes,
// one request at a time, no request to a full table, and the words for one, two and three missing people.

private func team(_ id: Int = 1, taken: Int = 2, size: Int = 4, applied: Bool = false, canApply: Bool = true) -> L10TablesTeam {
    L10TablesTeam(id: id, title: "慢慢走拍照队", leader: "小鹿", taken: taken, size: size, distance: "320 m",
                  applied: applied, canApply: canApply)
}

private func row(_ id: Int, _ group: L10TeamGroupKind) -> L10TeamRowData {
    L10TeamRowData(id: id, group: group, title: "t", subtitle: "", joinedCount: nil, maxMembers: nil,
                   pendingApplicants: nil, applicantsUnread: false)
}

// MARK: positions

@Test func fourSeatsSitAtTheCorners() {
    let seats = L10TablesLayout.seats(size: 4)
    #expect(seats.count == 4)
    for seat in seats {
        #expect(abs(abs(seat.x) - 0.707) < 0.001)
        #expect(abs(abs(seat.y) - 0.707) < 0.001)
    }
    // top-left, top-right, bottom-right, bottom-left
    #expect(seats[0].x < 0 && seats[0].y < 0)
    #expect(seats[1].x > 0 && seats[1].y < 0)
    #expect(seats[2].x > 0 && seats[2].y > 0)
    #expect(seats[3].x < 0 && seats[3].y > 0)
}

@Test func threeSeatsMakeATriangleWithOneOnTop() {
    let seats = L10TablesLayout.seats(size: 3)
    #expect(seats.count == 3)
    #expect(seats[0] == L10TablesPoint(x: 0, y: -1))
    #expect(abs(seats[1].x - 0.866) < 0.001 && abs(seats[1].y - 0.5) < 0.001)
    #expect(abs(seats[2].x + 0.866) < 0.001 && abs(seats[2].y - 0.5) < 0.001)
}

@Test func twoSeatsSitOpposite() {
    let seats = L10TablesLayout.seats(size: 2)
    #expect(seats == [L10TablesPoint(x: 0, y: -1), L10TablesPoint(x: 0, y: 1)])
}

@Test func sizesAreClampedToTwoThroughFour() {
    #expect(L10TablesLayout.seats(size: 1).count == 2)
    #expect(L10TablesLayout.seats(size: 9).count == 4)
    #expect(team(taken: 7, size: 9).size == 4)
    #expect(team(taken: 7, size: 9).taken == 4)
    #expect(team(taken: -1).taken == 0)
}

// MARK: seats and colour

@Test func anOpenTableShowsTheLeaderTakenAndTheNextFreeSeat() {
    #expect(team().seats(mine: .none) == [.leader(initial: "小"), .taken, .next, .free])
}

@Test func noColourBeforeTheYes() {
    let members = [L10TablesMember(name: "小鹿", picture: "a"), L10TablesMember(name: "林夏", picture: "b")]
    let asking = team().seats(mine: .asking, members: members)
    #expect(asking == [.leader(initial: "小"), .taken, .me(waiting: true), .free])
    let showsAFace = asking.contains { if case .member = $0 { return true } else { return false } }
    #expect(showsAFace == false)
    let refused = team().seats(mine: .refused, members: members)
    #expect(refused == [.leader(initial: "小"), .taken, .next, .free])
    // once in, /api/team/info lists me among the members (bae985a63, review #798)
    let joinedMembers = members + [L10TablesMember(name: "我", picture: "c", isMe: true)]
    let joined = team().seats(mine: .joined, members: joinedMembers)
    #expect(joined == [.member(name: "小鹿", picture: "a"), .member(name: "林夏", picture: "b"), .me(waiting: false), .free])
}

@Test func joinedWithoutFacesFromTheServerStaysGrey() {
    #expect(team().seats(mine: .joined) == [.leader(initial: "小"), .taken, .me(waiting: false), .free])
}

// MARK: server answers

@Test func everyApplyAnswerHasItsState() {
    #expect(L10TablesAnswer.afterApply(.done) == .asking)
    #expect(L10TablesAnswer.afterApply(.signedOut) == .signedOut)
    // A known server sentence keeps its reason, in our own words (never the sentence itself).
    #expect(L10TablesAnswer.afterApply(.rejected(message: "要实名")) == .failed(L10Refusal.verify))
    #expect(L10TablesAnswer.afterApply(.rejected(message: nil, code: "TEAM_FULL")) == .failed(L10Refusal.full))
    #expect(L10TablesAnswer.afterApply(.notSent) == .failed(L10LiveCopy.writeFailure(.notSent)))
    // sent, outcome not known: /api/team/my decides, never a second tap (bae985a63, review #798)
    #expect(L10TablesAnswer.afterApply(.unknown) == .unconfirmed)
}

@Test func everyWithdrawAnswerHasItsState() {
    #expect(L10TablesAnswer.afterWithdraw(.done) == .cleared)
    #expect(L10TablesAnswer.afterWithdraw(.signedOut) == .signedOut)
    #expect(L10TablesAnswer.afterWithdraw(.rejected(message: nil)) == .failed(L10LiveCopy.writeFailure(.rejected(message: nil))))
}

@Test func myTeamsDecideWhereIAm() {
    let rows = [row(1, .ok), row(2, .wait), row(3, .bad), row(4, .lead)]
    #expect(L10TablesAnswer.mine(teamID: 1, rows: rows, applied: false) == .joined)
    #expect(L10TablesAnswer.mine(teamID: 2, rows: rows, applied: false) == .asking)
    #expect(L10TablesAnswer.mine(teamID: 3, rows: rows, applied: true) == .refused)
    #expect(L10TablesAnswer.mine(teamID: 4, rows: rows, applied: false) == .joined)
    // a waiting request is still shown when the page opens again
    #expect(L10TablesAnswer.mine(teamID: 9, rows: rows, applied: true) == .asking)
    #expect(L10TablesAnswer.mine(teamID: 9, rows: rows, applied: false) == .none)
    #expect(L10TablesAnswer.leading(rows)?.id == 4)
    #expect(L10TablesAnswer.leading([row(1, .ok)]) == nil)
}

// MARK: one request at a time (no changing call inside #expect)

@Test func onlyOneRequestRunsAtATime() {
    var gate = L10TablesGate()
    let first = gate.begin(team(1), mine: [:])
    let second = gate.begin(team(2), mine: [:])
    let again = gate.begin(team(1), mine: [:])
    #expect(first == true)
    #expect(second == false)
    #expect(again == false)
    gate.end()
    let afterEnd = gate.begin(team(2), mine: [:])
    #expect(afterEnd == true)
}

@Test func aFullTableCannotBeAsked() {
    var gate = L10TablesGate()
    #expect(team(taken: 4, size: 4).askable == false)
    let full = gate.begin(team(taken: 4, size: 4), mine: [:])
    let closed = gate.begin(team(canApply: false), mine: [:])
    #expect(full == false)
    #expect(closed == false)
    #expect(gate.sending == nil)
}

@Test func noSecondRequestWhileWaitingOrSeatedElsewhere() {
    var gate = L10TablesGate()
    let waiting = gate.begin(team(2), mine: [1: .asking])
    let seated = gate.begin(team(2), mine: [1: .joined])
    let same = gate.begin(team(1), mine: [1: .asking])
    #expect(waiting == false)
    #expect(seated == false)
    #expect(same == false)
    let afterRefusal = gate.begin(team(2), mine: [1: .refused])
    #expect(afterRefusal == true)
}

@Test func withdrawOnlyAWaitingRequest() {
    var gate = L10TablesGate()
    let none = gate.beginWithdraw(1, mine: [:])
    let joined = gate.beginWithdraw(1, mine: [1: .joined])
    let asking = gate.beginWithdraw(1, mine: [1: .asking])
    let twice = gate.beginWithdraw(1, mine: [1: .asking])
    #expect(none == false)
    #expect(joined == false)
    #expect(asking == true)
    #expect(twice == false)
}

// MARK: review #798 — 1: a withdrawn request does not come back

@Test func myOwnWithdrawalWinsOverAnOldApplied() {
    // the nearby row still says applied; my withdrawal said no request
    #expect(L10TablesAnswer.mine(teamID: 1, rows: [], local: L10TablesMine.none, applied: true) == .none)
    // no answer of my own: applied still means a waiting request on reopen
    #expect(L10TablesAnswer.mine(teamID: 1, rows: [], local: nil, applied: true) == .asking)
    // /my wins over both
    #expect(L10TablesAnswer.mine(teamID: 1, rows: [row(1, .ok)], local: L10TablesMine.none, applied: false) == .joined)
    #expect(L10TablesAnswer.mine(teamID: 1, rows: [row(1, .wait)], local: L10TablesMine.none, applied: false) == .asking)
}

// MARK: 2: I am counted once when I am in

@Test func joinedSeatsComeFromInfoWithMeAmongTheMembers() {
    let members = [L10TablesMember(name: "小鹿"), L10TablesMember(name: "林夏"), L10TablesMember(name: "我", isMe: true)]
    let seats = team(taken: 3, size: 4).seats(mine: .joined, members: members)
    #expect(seats == [.member(name: "小鹿", picture: nil), .member(name: "林夏", picture: nil), .me(waiting: false), .free])
    #expect(team(taken: 3, size: 4).spotsLeft(mine: .joined, members: members) == 1)
}

@Test func withoutIsMeNobodyIsAddedTwice() {
    let members = [L10TablesMember(name: "小鹿"), L10TablesMember(name: "林夏"), L10TablesMember(name: "阿哲")]
    let seats = team(taken: 3, size: 4).seats(mine: .joined, members: members)
    #expect(seats.count == 4)
    #expect(seats[3] == .free)
    #expect(team(taken: 3, size: 4).spotsLeft(mine: .joined, members: members) == 1)
    // before /info answered: my seat after the taken ones
    #expect(team(taken: 2, size: 4).spotsLeft(mine: .asking) == 1)
    #expect(team(taken: 2, size: 4).spotsLeft(mine: .none) == 2)
}

// MARK: 3: an unknown outcome is not a failure

@Test func unknownIsUnconfirmedNotFailed() {
    #expect(L10TablesAnswer.afterApply(.unknown) == .unconfirmed)
    #expect(L10TablesAnswer.afterWithdraw(.unknown) == .unconfirmed)
    #expect(L10TablesAnswer.afterApply(.notSent) != .unconfirmed)
}

// MARK: 4: an old answer never replaces a newer one

@Test func aReadThatStartedBeforeAWriteIsDropped() {
    var fresh = L10TablesFreshness()
    let before = fresh.stamp
    #expect(fresh.isCurrent(before))
    fresh.wrote()
    #expect(fresh.isCurrent(before) == false)
    let after = fresh.stamp
    #expect(fresh.isCurrent(after))
}

// MARK: 5: a team outside the nearby list

@Test func aTeamOutsideTheNearbyListStillCounts() {
    #expect(L10TablesAnswer.mine(teamID: 9, rows: [row(9, .ok)], applied: false) == .joined)
    #expect(L10TablesAnswer.leading([row(9, .lead)])?.id == 9)
    var gate = L10TablesGate()
    let elsewhere = gate.begin(team(2), mine: [9: .joined])
    #expect(elsewhere == false)
}

// MARK: scanned codes

@Test func onlySixCharactersOrOurOwnLinkAreTaken() {
    #expect(L10TablesCode.fromScan("7K3Q9M") == "7K3Q9M")
    #expect(L10TablesCode.fromScan("7k3-q9m") == "7K3Q9M")
    #expect(L10TablesCode.fromScan("/pages/team/join/index?code=7K3Q9M") == "7K3Q9M")
    #expect(L10TablesCode.fromScan("https://www.chengyinhub.com/team/join?code=7K3Q9M") == "7K3Q9M")
    #expect(L10TablesCode.fromScan("https://example.com/abc123") == nil)
    #expect(L10TablesCode.fromScan("https://example.com/team/join?code=7K3Q9M") == nil)
    #expect(L10TablesCode.fromScan("7K3Q9MX") == nil)
    #expect(L10TablesCode.fromScan("/pages/team/join/index?code=7K3") == nil)
}

// MARK: words

@Test func spotsLeftInBothLanguages() {
    #expect(L10TablesWords.missing(1).zh == "剩余 1 位")
    #expect(L10TablesWords.missing(2).zh == "剩余 2 位")
    #expect(L10TablesWords.missing(3).zh == "剩余 3 位")
    #expect(L10TablesWords.missing(1).en == "1 spot left")
    #expect(L10TablesWords.missing(2).en == "2 spots left")
    #expect(L10TablesWords.missing(3).en == "3 spots left")
    #expect(L10TablesWords.missing(0).zh == "已满")
    #expect(L10TablesWords.missing(0).en == "Full")
}

@Test func voiceOverReadsTheWholeTable() {
    let open = L10TablesWords.sentence(team(), mine: .none)
    #expect(open.zh == "慢慢走拍照队，队长 小鹿，2 人，一共 4 个位子，离你 320 m")
    #expect(L10TablesWords.sentence(team(taken: 4), mine: .none).zh.hasSuffix("，已满"))
    #expect(L10TablesWords.sentence(team(), mine: .asking).zh.hasSuffix("，待确认"))
    #expect(L10TablesWords.sentence(team(), mine: .joined).en.hasSuffix(", joined"))
}

@Test func joinCodeIsCleaned() {
    #expect(L10TablesCode.clean(" 7k3-q9 m ") == "7K3Q9M")
    #expect(L10TablesCode.clean("ab cd ef gh") == "ABCDEF")
    #expect(L10TablesCode.clean("城瘾12") == "12")
}

// MARK: review #793: just full, the name limit

private func nearby(_ id: Int, joined: Int?, max: Int?) -> L10NearbyTeamData {
    L10NearbyTeamData(id: id, title: "t", leaderName: "l", joinedCount: joined, maxMembers: max, distanceMeters: nil,
                      applied: false, canApply: false)
}

@Test func aRefusedApplyIsJustFullOnlyWhenTheListSaysSo() {
    #expect(L10TablesAnswer.nowFull(teamID: 1, rows: [nearby(1, joined: 4, max: 4)]))
    #expect(L10TablesAnswer.nowFull(teamID: 1, rows: [nearby(1, joined: 4, max: nil)]))
    #expect(!L10TablesAnswer.nowFull(teamID: 1, rows: [nearby(1, joined: 3, max: 4)]))
    #expect(!L10TablesAnswer.nowFull(teamID: 1, rows: [nearby(1, joined: nil, max: 4)]))
    #expect(!L10TablesAnswer.nowFull(teamID: 1, rows: [nearby(2, joined: 4, max: 4)]))
}

@Test func theNameCountsCharactersAndIsNeverCut() {
    #expect(L10TablesName.count("慢慢走拍照队") == 6)
    #expect(L10TablesName.count("😀😀") == 2)
    #expect(L10TablesName.fits("慢慢走拍照队慢慢走拍照队"))
    #expect(!L10TablesName.fits("慢慢走拍照队慢慢走拍照队又"))
    #expect(!L10TablesName.fits("  \n "))
    #expect(L10TablesName.clean(" 夜跑\n队 ") == "夜跑队")
    #expect(L10TablesWords.failed.zh == "未成功，请重试")
}

// MARK: review #798 follow-up: the gate stays closed until the answer is settled

@Test func aSecondTapIsRefusedWhileTheFirstAnswerIsSettled() {
    var gate = L10TablesGate()
    let first = gate.begin(team(1), mine: [:])
    // the write answered; settle is still reading /nearby and /my: the gate is not opened yet
    let secondJoin = gate.begin(team(1), mine: [:])
    let otherTable = gate.begin(team(2), mine: [:])
    let withdraw = gate.beginWithdraw(1, mine: [1: .asking])
    #expect(first == true)
    #expect(secondJoin == false)
    #expect(otherTable == false)
    #expect(withdraw == false)
    // only the request that closed the gate opens it
    gate.end(2)
    #expect(gate.sending == 1)
    gate.end(1)
    #expect(gate.sending == nil)
}

// MARK: review #798 (c03086335): leave once, our hosts exactly

@Test func leavingGoesThroughTheGateOnce() {
    var gate = L10TablesGate()
    let notIn = gate.beginLeave(1, mine: [1: .asking])
    let first = gate.beginLeave(1, mine: [1: .joined])
    let second = gate.beginLeave(1, mine: [1: .joined])
    #expect(notIn == false)
    #expect(first == true)
    #expect(second == false)
    gate.end(1)
    #expect(gate.sending == nil)
}

@Test func joinLinksOnlyFromOurHosts() {
    #expect(L10TablesCode.fromScan("https://chengyinhub.com/team/join?code=7K3Q9M") == "7K3Q9M")
    #expect(L10TablesCode.fromScan("https://www.chengyinhub.com/team/join?code=7K3Q9M") == "7K3Q9M")
    #expect(L10TablesCode.fromScan("https://www.chengyinhub.com/pages/team/join/index?code=7K3Q9M") == "7K3Q9M")
    #expect(L10TablesCode.fromScan("https://evilchengyinhub.com/team/join?code=7K3Q9M") == nil)
    #expect(L10TablesCode.fromScan("https://chengyinhub.com.evil.com/team/join?code=7K3Q9M") == nil)
    #expect(L10TablesCode.fromScan("https://evil.com/pages/team/join/index?code=7K3Q9M") == nil)
}

// The six-cell code page keeps letters and digits only, upper case, six at most; a pasted message gives its one code.
@Test func typedCodeKeepsSixCleanCharacters() {
    #expect(L10TablesCode.typed("abc-123 ") == "ABC123")
    #expect(L10TablesCode.typed("k7q") == "K7Q")
    #expect(L10TablesCode.typed("加入码是 K7Q2MX，快来") == "K7Q2MX")
    #expect(L10TablesCode.typed("join with code r4n8tb today") == "R4N8TB")
    #expect(L10TablesCode.typed("AB12CD and EF34GH") == "AB12CD")
    #expect(L10TablesCode.typed("abcdefghij") == "ABCDEF")
}
