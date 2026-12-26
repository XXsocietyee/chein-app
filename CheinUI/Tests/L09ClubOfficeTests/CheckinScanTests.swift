import Foundation
import Testing
@testable import L09ClubOffice

// 扫码签到 on 核销详情 (CheckinScan.swift): one request per code, our own words for every refusal, nothing late from an
// earlier account, club or record, and the session tools open the existing club-roles / club-notify pages.

@Test func scanGateSendsOneRequestUntilTheAnswer() {
    var gate = L09ScanGate()
    let scope: String = L09ScanGate.scope(account: "7", clubID: 3, registrationID: 9)
    let first: Int? = gate.start(scope: scope)
    #expect(first != nil)
    // The same code (or any other) seen again while the answer is pending sends nothing.
    let again: Int? = gate.start(scope: scope)
    #expect(again == nil)
    #expect(gate.busy)
    let applies: Bool = gate.finish(first ?? 0, scope: scope)
    #expect(applies)
    #expect(!gate.busy)
    let after: Int? = gate.start(scope: scope)
    #expect(after != nil)
}

@Test func scanGateDropsAnAnswerForAnEarlierAccountClubOrRecord() {
    var gate = L09ScanGate()
    let before: String = L09ScanGate.scope(account: "7", clubID: 3, registrationID: 9)
    let ticket: Int? = gate.start(scope: before)
    let otherAccount: Bool = gate.finish(ticket ?? 0, scope: L09ScanGate.scope(account: "8", clubID: 3, registrationID: 9))
    #expect(otherAccount == false)
    let next: Int? = gate.start(scope: before)
    let otherClub: Bool = gate.finish(next ?? 0, scope: L09ScanGate.scope(account: "7", clubID: 4, registrationID: 9))
    #expect(otherClub == false)
    let third: Int? = gate.start(scope: before)
    let otherRecord: Bool = gate.finish(third ?? 0, scope: L09ScanGate.scope(account: "7", clubID: 3, registrationID: 10))
    #expect(otherRecord == false)
}

@Test func scanGateResetDropsThePendingAnswer() {
    var gate = L09ScanGate()
    let scope: String = L09ScanGate.scope(account: "7", clubID: 3, registrationID: 9)
    let ticket: Int? = gate.start(scope: scope)
    gate.reset()
    #expect(!gate.busy)
    let fresh: Int? = gate.start(scope: scope)
    let late: Bool = gate.finish(ticket ?? 0, scope: scope)
    #expect(late == false)
    let current: Bool = gate.finish(fresh ?? 0, scope: scope)
    #expect(current == true)
}

@Test func refusalsBecomeOurOwnAnswers() {
    #expect(L09ScanRules.refusal(code: 500, message: "该票已核销") == .alreadyUsed)
    #expect(L09ScanRules.refusal(code: 500, message: "二维码已过期") == .expired)
    #expect(L09ScanRules.refusal(code: 500, message: "非本场次门票") == .otherSession)
    #expect(L09ScanRules.refusal(code: 400, message: "核销码无效") == .unknownCode)
    #expect(L09ScanRules.refusal(code: 403, message: nil) == .refused)
    #expect(L09ScanRules.refusal(code: 401, message: "该票已核销") == .signedOut)
}

@Test func anUnreadableServerFailureIsUnconfirmedNotFailed() {
    // A 500 that matches no known reason may follow a committed check-in.
    #expect(L09ScanRules.refusal(code: 500, message: "系统繁忙") == .unconfirmed)
    #expect(L09ScanRules.refusal(code: 500, message: nil) == .unconfirmed)
    #expect(!L09ScanRules.isError(.unconfirmed))
    #expect(L09ScanRules.detail(.unconfirmed) != nil)
}

@Test func successNeedsTheRecordToAgree() {
    #expect(L09ScanRules.settled(.checkedIn, statusCode: "VERIFIED") == .checkedIn)
    #expect(L09ScanRules.settled(.checkedIn, statusCode: "PENDING") == .otherPlayer)
    #expect(L09ScanRules.settled(.checkedIn, statusCode: nil) == .checkedIn)
    #expect(L09ScanRules.settled(.alreadyUsed, statusCode: "VERIFIED") == .alreadyUsed)
}

@Test func aCodeIsNeverShownWhole() {
    let code: String = "v1.abcdefghijkl.activity.WXYZ"
    let tail: String = L09ScanRules.tail(code)
    #expect(tail == "WXYZ")
    #expect(!code.hasPrefix(tail) && tail.count == 4)
    #expect(L09ScanRules.tail("short") == "")
    for answer in [L09ScanAnswer.checkedIn, .alreadyUsed, .expired, .otherSession, .unknownCode, .unconfirmed] {
        #expect(!L09ScanRules.title(answer).zh.contains(code) && !L09ScanRules.title(answer).en.contains(code))
    }
}

@Test func onlyPrintableCodesAreSent() {
    #expect(L09ScanRules.accept("  v1.a.activity.b \n") == "v1.a.activity.b")
    #expect(L09ScanRules.accept("   ") == nil)
    #expect(L09ScanRules.accept("v1.\u{0007}") == nil)
    #expect(L09ScanRules.accept(String(repeating: "a", count: 8193)) == nil)
}

@Test func sessionToolsOpenTheExistingPagesForOneSession() {
    #expect(L09CheckinSessionLinks.roles(clubID: 3, activityID: 12) == "club-roles?clubId=3&activityId=12")
    #expect(L09CheckinSessionLinks.notify(clubID: 3, activityID: 12) == "club-notify?clubId=3&activityId=12")
    #expect(OfficeRoutes.parse(L09CheckinSessionLinks.roles(clubID: 3, activityID: 12)).id == "club-roles")
    #expect(OfficeRoutes.params(L09CheckinSessionLinks.notify(clubID: 3, activityID: 12))["activityId"] == "12")
}

@Test func everyAnswerHasShortTextInBothLanguages() {
    let answers: [L09ScanAnswer] = [.checkedIn, .alreadyUsed, .expired, .otherSession, .unknownCode, .refused, .signedOut,
                                     .offline, .unconfirmed]
    for answer in answers {
        let title = L09ScanRules.title(answer)
        #expect(!title.zh.isEmpty && !title.en.isEmpty)
        #expect(title.zh.count <= 12 && title.en.count <= 40)
    }
}

@Test func aFailedReadAgainKeepsTheServersYes() {
    let status: String? = L09ScanRules.reread(answered: false, statusCode: "PENDING")
    #expect(status == nil)
    #expect(L09ScanRules.settled(.checkedIn, statusCode: status) == .checkedIn)
    #expect(L09ScanRules.reread(answered: true, statusCode: "PENDING") == "PENDING")
}

@Test func aCheckedInOrRefundedRecordOffersNoScan() {
    #expect(L09ScanRules.offersScan(refunded: false, statusCode: "PENDING"))
    #expect(!L09ScanRules.offersScan(refunded: false, statusCode: "VERIFIED"))
    #expect(!L09ScanRules.offersScan(refunded: false, statusCode: "REVIEWED"))
    #expect(!L09ScanRules.offersScan(refunded: true, statusCode: "PENDING"))
}
