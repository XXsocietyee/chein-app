import CheinDesign
import CheinRoute
import Foundation
import Testing
@testable import L17Topics

private let ours: CheinCopy = CheinCopy(zh: "没能移交给俱乐部", en: "Couldn't hand the theme over")

@Test func aRefusalShowsTheServersChineseSentenceOnlyOnTheChinesePage() {
    let copy: CheinCopy = L17TopicLineupRules.refusal("该主题已移交", ours: ours)
    #expect(copy.zh == "该主题已移交")
    #expect(copy.en == ours.en)
}

@Test func aRefusalWithoutASentenceUsesOurOwnLineNeverACode() {
    #expect(L17TopicLineupRules.refusal(nil, ours: ours) == ours)
    #expect(L17TopicLineupRules.refusal("   ", ours: ours) == ours)
    #expect(L17TopicLineupRules.refusal("E40031", ours: ours) == ours)
    #expect(L17TopicLineupRules.refusal(String(repeating: "长", count: 41), ours: ours) == ours)
}

@Test func hostClubsDropBlankNamesAndStopAtSix() {
    let rows: [L17LiveHostClub] = (1...8).map { L17LiveHostClub(id: $0, name: "Club \($0)") } + [L17LiveHostClub(id: 9, name: " "), L17LiveHostClub(id: 0, name: "Zero")]
    let shown: [L17LiveHostClub] = L17TopicLineupRules.hostClubs(rows)
    #expect(shown.count == 6)
    #expect(shown.map(\.id) == [1, 2, 3, 4, 5, 6])
    #expect(L17TopicLineupRules.hostClubs([L17LiveHostClub(id: 3, name: "")]).isEmpty)
}

@Test func profileAndClubLinksNeedARealID() {
    #expect(L17TopicLineupRules.memberParams(nil) == nil)
    #expect(L17TopicLineupRules.memberParams(0) == nil)
    #expect(L17TopicLineupRules.memberParams(42) == ["id": "42"])
    #expect(L17TopicLineupRules.clubParams(0) == nil)
    #expect(L17TopicLineupRules.clubParams(7) == ["id": "7", "clubId": "7"])
}

@Test func theDraftAHandOverMadeOpensOnlyWithItsID() {
    #expect(L17TopicLineupRules.draftParams(nil) == nil)
    #expect(L17TopicLineupRules.draftParams(-1) == nil)
    #expect(L17TopicLineupRules.draftParams(12) == ["id": "live-topic-12", "topicId": "12"])
}

@Test func theHandOverConfirmationNamesTheClubAndWhatChanges() {
    let message: CheinCopy = L17TopicLineupRules.transferMessage(club: "外滩夜行")
    #expect(message.zh.contains("外滩夜行"))
    #expect(message.zh.contains("下架"))
    #expect(message.en.contains("外滩夜行"))
    #expect(message.en.contains("off sale"))
    #expect(!message.en.contains("，"))
    #expect(L17TopicLineupRules.transferTitle(club: "Bund").en == "Hand over to Bund?")
}

@Test func partnerRolesAreTranslated() {
    let club: L17LivePartner = L17LivePartner(kind: .club, serverID: 1, name: "A", opens: true)
    let shop: L17LivePartner = L17LivePartner(kind: .shop, serverID: 1, name: "A", opens: false)
    #expect(L17TopicLineupRules.role(club).en == "Club")
    #expect(L17TopicLineupRules.role(shop).en == "Partner shop")
    #expect(club.id != shop.id)
}
