import CheinDesign
import Foundation
import Testing
@testable import L09ClubOffice

/// The live club office rows against the approved HTML (`proto/pages/clubs-b`).
@MainActor @Suite struct LiveOfficeViewTests {
    // MARK: club-workbench

    @Test func pickerLineKeepsTheRequestCountAndLeavesOutWhatIsUnknown() {
        let full: L09OwnedClub = L09OwnedClub(id: 1, name: "外滩夜行俱乐部", memberCount: 26, pendingRequests: 3)
        #expect(WorkbenchScreen.ownerLine(full).zh == "主理人 · 26 名成员 · 3 条入会申请")
        #expect(WorkbenchScreen.ownerLine(full).en == "Host · 26 members · 3 join requests")
        let none: L09OwnedClub = L09OwnedClub(id: 2, name: "苏州河摄影社", memberCount: 58, pendingRequests: 0)
        #expect(WorkbenchScreen.ownerLine(none).zh == "主理人 · 58 名成员")
        let unknown: L09OwnedClub = L09OwnedClub(id: 3, name: "武康路", memberCount: nil, pendingRequests: nil)
        #expect(WorkbenchScreen.ownerLine(unknown).zh == "主理人")
    }

    @Test func scriptedPictureIsNeverAnAddress() {
        #expect(L09ScriptedPicture.bundled("") == false)
        #expect(L09ScriptedPicture.bundled("https://example.invalid/a.jpg") == false)
    }

    // MARK: club-checkin

    private static let shanghai: TimeZone = TimeZone(identifier: "Asia/Shanghai")!

    private static func record(name: String = "林夏", status: String = "VERIFIED", statusText: String = "已核销",
                               statusTime: String = "2026-08-31 14:08:00", session: String = "2026-08-31 14:00",
                               order: String = "2026-08-28 20:16:00", verify: String = "2026-08-31 14:08") -> L09CheckinRecord {
        L09CheckinRecord(
            registrationID: 1, displayName: name, avatarURL: nil, phoneText: "—", phoneCallable: false,
            statusCode: status, statusText: statusText, statusTimeText: statusTime, sessionTimeText: session,
            topicName: "外滩夜行", topicID: 9, coverURL: nil, orderNo: "CY083101", ticketText: "标准单人票 ×1",
            orderTimeText: order, paidAmountText: "¥128.00", verifyTimeText: verify, storeName: "巷屿咖啡",
            operatorName: "阿沐", railStep: 2, refunded: false, memberID: 41
        )
    }

    @Test func checkinTimesUseTheApprovedForms() {
        let value: L09CheckinRecord = Self.record()
        #expect(L09CheckinText.session(value, zone: Self.shanghai) == "2026-08-31 14:00")
        #expect(L09CheckinText.orderTime(value, zone: Self.shanghai) == "08-28 20:16")
        #expect(L09CheckinText.verifyTime(value, zone: Self.shanghai) == "08-31 14:08")
        #expect(L09CheckinText.statusTime(value, zone: Self.shanghai) == "14:08")
        let other: L09CheckinRecord = Self.record(status: "CONTACTED", statusTime: "2026-08-30 18:20")
        #expect(L09CheckinText.statusTime(other, zone: Self.shanghai) == "08-30 18:20")
    }

    @Test func checkinTimesAreChinaTimeShownInThePhonesZone() {
        let tokyo: TimeZone = TimeZone(identifier: "Asia/Tokyo")!
        #expect(L09CheckinText.session(Self.record(), zone: tokyo) == "2026-08-31 15:00")
    }

    @Test func checkinLeavesOutMissingValues() {
        let value: L09CheckinRecord = Self.record(name: "—", statusTime: "—", session: "", order: "—", verify: "—")
        #expect(L09CheckinText.session(value) == "")
        #expect(L09CheckinText.statusTime(value) == "")
        #expect(L09CheckinText.orderTime(value) == "—")
        #expect(L09OfficeName.person(value.displayName).zh == "城瘾玩家")
        #expect(L09OfficeName.person(value.displayName).en == "Chein player")
    }

    @Test func checkinStatusIsOurOwnWord() {
        #expect(L09CheckinText.status(Self.record(statusText: "核销成功啦")).en == "Redeemed")
        #expect(L09CheckinText.status(Self.record(status: "CANCELLED", statusText: "已取消")).en == "Cancelled")
    }

    @Test func checkinCustomerLinkKeepsTheClub() {
        #expect(L09CheckinText.customerLink(memberID: 41, clubID: 42).hasSuffix("?memberId=41&clubId=42"))
        #expect(L09CheckinText.customerLink(memberID: 41, clubID: nil).hasSuffix("?memberId=41"))
    }

    @Test func dateWithoutTimeGetsNoTime() {
        let moment: L09OfficeTime.Moment? = L09OfficeTime.parse("2026-08-31")
        #expect(moment?.hasClock == false)
        #expect(L09OfficeTime.fullText("2026-08-31", zone: TimeZone(identifier: "America/New_York")!) == "2026-08-31")
    }

    // MARK: club-customers / club-customer-detail

    @Test func customerRowOpensTheDetailInItsClub() {
        #expect(L09CustomersLive.detailLink(memberID: 5301, clubID: 9201).hasSuffix("?memberId=5301&clubId=9201"))
    }

    @Test func customerRowKeepsTheServersPicture() {
        let row: L09LiveCustomer = L09LiveCustomer(id: 1, displayName: "林夏", hasRemark: false, pendingCount: 0, pendingTopic: nil,
                                                   verifiedCount: 3, lastVisit: "08-31", subText: nil, avatarURL: "https://example.invalid/a.jpg")
        #expect(L09CustomersLive.customer(row).avatarURL == "https://example.invalid/a.jpg")
    }

    @Test func paidHeroGroupsThousandsAsTheHTML() {
        #expect(L09CustomersLive.hero("¥1280").value == "1,280")
        #expect(L09CustomersLive.hero("¥1280").currency == "¥")
        #expect(L09CustomersLive.hero("¥1234567.50").value == "1,234,567.50")
        #expect(L09CustomersLive.hero("¥128").value == "128")
    }

    @Test func contactedRecordUsesThePagesWord() {
        #expect(L09CustomersLive.status("CONTACTED").0.zh == "已接洽")
    }
}
