import CheinDesign
import CheinRoute
import Foundation
import Testing
@testable import L17Topics

private func ticket(_ id: Int, _ block: L17PickBlock? = nil, price: Int? = 0) -> L17LiveSessionTicket {
    L17LiveSessionTicket(id: id, name: "T\(id)", price: price, time: "", remaining: nil, block: block)
}

private func session(_ id: Int, _ block: L17PickBlock? = nil) -> L17LiveSession {
    L17LiveSession(id: id, name: "S\(id)", time: "", place: "", block: block)
}

private func team(_ id: Int, joined: Int, size: Int) -> L17LiveTeam {
    L17LiveTeam(id: id, title: "", line: "", joined: joined, size: size)
}

@Test func anEndedSessionSaysEndedBeforeAnythingElse() {
    #expect(L17TopicActionRules.block(ended: true, soldOut: true, notOnSale: true, paidClosed: true) == .ended)
    #expect(L17TopicActionRules.block(ended: false, soldOut: true, notOnSale: true, paidClosed: true) == .soldOut)
    #expect(L17TopicActionRules.block(ended: false, soldOut: false, notOnSale: false, paidClosed: false) == nil)
}

@Test func aSessionWithoutTicketsIsNotOnSaleAndAllSoldOutIsSoldOut() {
    #expect(L17TopicActionRules.sessionBlock(session(1), tickets: nil) == nil)
    #expect(L17TopicActionRules.sessionBlock(session(1), tickets: []) == .notOnSale)
    #expect(L17TopicActionRules.sessionBlock(session(1), tickets: [ticket(1, .soldOut), ticket(2, .soldOut)]) == .soldOut)
    #expect(L17TopicActionRules.sessionBlock(session(1), tickets: [ticket(1, .soldOut), ticket(2)]) == nil)
    #expect(L17TopicActionRules.sessionBlock(session(1, .ended), tickets: [ticket(1)]) == .ended)
}

@Test func theFirstPickableTicketIsChosenAndAKeptOneStays() {
    let rows: [L17LiveSessionTicket] = [ticket(1, .soldOut), ticket(2, .paidClosed, price: 39), ticket(3), ticket(4)]
    #expect(L17TopicActionRules.pick(rows, keeping: nil) == 3)
    #expect(L17TopicActionRules.pick(rows, keeping: 4) == 4)
    #expect(L17TopicActionRules.pick(rows, keeping: 1) == 3)
    #expect(L17TopicActionRules.pick([ticket(1, .ended)], keeping: nil) == nil)
}

@Test func everyBlockHasItsOwnShortReason() {
    let all: [L17PickBlock] = [.ended, .soldOut, .notOnSale, .paidClosed]
    let texts: Set<String> = Set(all.map { L17TopicActionRules.reason($0).en })
    #expect(texts.count == all.count)
    #expect(L17TopicActionRules.reason(.soldOut) == CheinCopy(zh: "已售罄", en: "Sold out"))
}

@Test func aLateAnswerForAnotherTopicOrAccountIsDropped() {
    #expect(L17TopicActionRules.current(asked: (12, "7"), now: (12, "7")))
    #expect(!L17TopicActionRules.current(asked: (12, "7"), now: (13, "7")))
    #expect(!L17TopicActionRules.current(asked: (12, "7"), now: (12, "8")))
    #expect(!L17TopicActionRules.current(asked: (12, "7"), now: (12, nil)))
}

@Test func onlyTeamsWithAFreePlaceShowAtMostFive() {
    let rows: [L17LiveTeam] = [team(1, joined: 4, size: 4)] + (2...8).map { team($0, joined: 1, size: 4) } + [team(9, joined: 3, size: 0)]
    let open: [L17LiveTeam] = L17TopicActionRules.openTeams(rows)
    #expect(open.map(\.id) == [2, 3, 4, 5, 6])
    #expect(L17TopicActionRules.missing(team(1, joined: 1, size: 4)) == 3)
    #expect(L17TopicActionRules.missing(team(1, joined: 5, size: 4)) == 0)
}

@Test func englishCountsAreNeverOneTeams() {
    #expect(L17TopicActionRules.teamCount(1).en == "1 team")
    #expect(L17TopicActionRules.teamCount(3).en == "3 teams")
    #expect(L17TopicActionRules.placesLeft(1).en == "1 place left")
    #expect(L17TopicActionRules.placesLeft(2).en == "2 places left")
}

@Test func aFavouriteShowsOnlyWhatTheServerAnswered() {
    #expect(L17TopicActionRules.after(.saved(true)).shown == true)
    #expect(L17TopicActionRules.after(.saved(false)).shown == false)
    #expect(L17TopicActionRules.after(.refused).shown == nil)
    #expect(L17TopicActionRules.after(.unconfirmed(nil)).shown == nil)
    #expect(L17TopicActionRules.after(.unconfirmed(true)).shown == true)
    #expect(L17TopicActionRules.after(.refused).notice.en == "Not saved. Try again")
}

@Test func freeTicketsSayFreeAndAnUnknownPriceSaysNothing() {
    #expect(L17TopicActionRules.price(0) == CheinCopy(zh: "免费", en: "Free"))
    #expect(L17TopicActionRules.price(39) == CheinCopy(zh: "¥39", en: "¥39"))
    #expect(L17TopicActionRules.price(nil) == nil)
}

@Test func aTeamRowOpensTheViewersTeamOrFindTeammates() {
    let own: L17LiveTeam = L17LiveTeam(id: 7, title: "", line: "", joined: 4, size: 4, mine: true)
    #expect(L17TopicActionRules.teamLink(own, opens: false) == .team(7))
    #expect(L17TeamLink.team(7).page == "team-detail")
    #expect(L17TeamLink.team(7).params == ["teamId": "7"])
    #expect(L17TopicActionRules.teamLink(team(2, joined: 1, size: 4), opens: true) == .pickup)
    #expect(L17TopicActionRules.teamLink(team(2, joined: 1, size: 4), opens: false) == nil)
    #expect(L17TopicActionRules.openTeams([own]).map(\.id) == [7])
}
