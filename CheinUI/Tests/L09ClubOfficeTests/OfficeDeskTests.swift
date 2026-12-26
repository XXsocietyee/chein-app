import CheinDesign
import Foundation
import Testing
@testable import L09ClubOffice

/// Office desk (club-workbench, club-checkin, club-customers, club-customer-detail, club-governance, club-live-board):
/// the rules a mistake would break without a visible sign.
@MainActor @Suite struct OfficeDeskTests {
    private static func row(id: Int, hasRemark: Bool, sub: String?) -> ClubCustomer {
        let live: L09LiveCustomer = L09LiveCustomer(id: id, displayName: "林夏", hasRemark: hasRemark, pendingCount: 0,
                                                    pendingTopic: nil, verifiedCount: 2, lastVisit: "08-31", subText: sub)
        return L09CustomersLive.customer(live)
    }

    // MARK: club-customers

    @Test func aNoteSavedOnTheDetailShowsOnTheListRowRightAway() {
        let before: ClubCustomer = Self.row(id: 5301, hasRemark: false, sub: "138****5621")
        #expect(L09CustomersLive.remark(before, saved: nil).zh.isEmpty)
        let saved: CheinCopy = CheinCopy(zh: "对坚果过敏", en: "对坚果过敏")
        #expect(L09CustomersLive.remark(before, saved: saved).zh == "对坚果过敏")
    }

    @Test func aNoteClearedOnTheDetailLeavesTheListRowWithoutOne() {
        let before: ClubCustomer = Self.row(id: 5301, hasRemark: true, sub: "喜欢夜场")
        #expect(L09CustomersLive.remark(before, saved: nil).zh == "喜欢夜场")
        #expect(L09CustomersLive.remark(before, saved: CheinCopy(zh: "", en: "")).zh.isEmpty)
    }

    @Test func aRowWithANoteNeverShowsThePhoneAsTheNote() {
        let noted: ClubCustomer = Self.row(id: 1, hasRemark: true, sub: "喜欢夜场")
        #expect(noted.phone.zh.isEmpty)
        let plain: ClubCustomer = Self.row(id: 2, hasRemark: false, sub: "138****5621")
        #expect(plain.remark.zh.isEmpty)
        #expect(plain.phone.zh == "138****5621")
    }

    // MARK: club-checkin

    @Test func checkinStatesFollowTheAnswer() {
        #expect(L09CheckinLiveMap.state(for: L09CheckinMessage.missing) == "expired")
        #expect(L09CheckinLiveMap.state(for: L09LoadMessage.missingParam) == "expired")
        #expect(L09CheckinLiveMap.state(for: L09LoadMessage.noPermission) == "no-permission")
        // A lost connection is the retry box, never 链接已失效.
        #expect(L09CheckinLiveMap.state(for: L09LoadMessage.offline) == "error")
        #expect(L09CheckinLiveMap.state(for: "") == "error")
    }

    @Test func aGoneRecordReplacesTheShownOneButALostConnectionKeepsIt() {
        #expect(L09RefreshKeep.keepsPage(L09CheckinMessage.missing, shown: true) == false)
        #expect(L09RefreshKeep.keepsPage(L09LoadMessage.noPermission, shown: true) == false)
        #expect(L09RefreshKeep.keepsPage(L09LoadMessage.offline, shown: true) == true)
        #expect(L09RefreshKeep.keepsPage(L09LoadMessage.offline, shown: false) == false)
    }

    @Test func checkinKeepsAVerifyTextThatIsNoTime() {
        let value: L09CheckinRecord = L09CheckinRecord(
            registrationID: 1, displayName: "林夏", avatarURL: nil, phoneText: "—", phoneCallable: false,
            statusCode: "PENDING", statusText: "待核销", statusTimeText: "—", sessionTimeText: "2026-08-31 14:00",
            topicName: "外滩夜行", topicID: nil, coverURL: nil, orderNo: "—", ticketText: "标准单人票 ×1",
            orderTimeText: "—", paidAmountText: "¥128.00", verifyTimeText: "未核销", storeName: "巷屿咖啡",
            operatorName: "—", railStep: 0, refunded: false, memberID: nil
        )
        #expect(L09CheckinText.verifyTime(value) == "未核销")
        #expect(L09CheckinText.statusTime(value) == "")
    }

    // MARK: club-customer-detail

    @Test func customerDetailHasNoOfflineBox() {
        #expect(L09CustomerDetailLive.state(for: L09LoadMessage.offline) == "error")
        #expect(L09CustomerDetailLive.state(for: L09LoadMessage.missingParam) == "refused")
        #expect(L09CustomerDetailLive.state(for: L09LoadMessage.noPermission) == "no-permission")
    }

    // MARK: every office page

    @Test func demoIdsNeverSelectARealRecord() {
        #expect(L09Params.int(["memberId": "c1"], "memberId") == nil)
        #expect(L09Params.int(["memberId": "0"], "memberId") == nil)
        #expect(L09Params.int(["memberId": "-4"], "memberId") == nil)
        #expect(L09Params.int(["memberId": "5301"], "memberId") == 5301)
    }

    @Test func aFailedClubReadNamesItsState() {
        #expect(L09ClubResolve.state(for: L09LoadMessage.offline) == "offline")
        #expect(L09ClubResolve.state(for: L09LoadMessage.noPermission) == "no-permission")
        #expect(L09ClubResolve.state(for: L09LoadMessage.missingParam) == "missing-param")
        #expect(L09ClubResolve.state(for: "") == "error")
    }
}
