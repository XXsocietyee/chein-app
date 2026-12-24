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
        #expect(L09CheckinText.status(Self.record(status: "CANCELLED", statusText: "已取消")).en == "Canceled")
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

    // MARK: club-event-ops

    @Test func correctionWindowIsWrittenAsTheHTML() {
        let window: L09EventOpsCorrection? = L09EventOpsLink.correction(
            start: "2026-12-13 19:30:00", end: "2026-12-15T22:30:00+08:00", zone: Self.shanghai
        )
        #expect(window?.until.zh == "12月15日 22:30")
        #expect(window?.until.en == "Dec 15 22:30")
        #expect(window?.window.zh == "12月13日 19:30 – 12月15日 22:30")
        #expect(L09EventOpsLink.correction(start: "—", end: "2026-12-15 22:30", zone: Self.shanghai) == nil)
    }

    @Test func eventOpsLinksKeepTheClub() {
        #expect(L09EventOpsLink.customer(memberID: 5304, clubID: 9201) == "club-customer-detail?memberId=5304&clubId=9201")
        #expect(L09EventOpsLink.customers(clubID: 9201) == "club-customers?clubId=9201")
        #expect(L09EventOpsLink.customers(clubID: nil) == "club-customers")
    }

    @Test func eventOpsReadsTheLinkedTheme() {
        #expect(L09EventOpsLink.topicIndex(5102, in: [5101, 5102]) == 1)
        #expect(L09EventOpsLink.topicIndex(9999, in: [5101, 5102]) == nil)
        #expect(L09EventOpsLink.topicIndex(nil, in: [5101]) == nil)
    }

    @Test func rosterPersonWithoutNameIsAChienPlayer() {
        #expect(L09EventOpsLink.person(nil).zh == "城瘾玩家")
        #expect(L09EventOpsLink.person(nil).en == "Chein player")
        #expect(L09EventOpsLink.person("林夏").zh == "林夏")
    }

    // MARK: club-governance

    @Test func governanceDaysUseTheHTMLForm() {
        #expect(L09GovernanceLiveMap.day("2026-11-20 08:15")?.zh == "11月20日")
        #expect(L09GovernanceLiveMap.day("2026-10-02 08:15")?.zh == "10月02日")
        #expect(L09GovernanceLiveMap.day("2026-10-02 08:15")?.en == "Oct 2")
        #expect(L09GovernanceLiveMap.day("—") == nil)
        #expect(L09GovernanceLiveMap.expiry(until: "2026-12-20 08:15", platformPermanent: false).zh == "至 12月20日")
    }

    @Test func governanceLeavesOutWhatIsUnknown() {
        #expect(L09GovernanceLiveMap.expiry(until: nil, platformPermanent: false).zh == "")
        let line: CheinCopy = L09GovernanceLiveMap.joined([
            CheinCopy(zh: "俱乐部治理", en: "Club governance"), CheinCopy(zh: "", en: ""), CheinCopy(zh: "至 12月20日", en: "until Dec 20")
        ])
        #expect(line.zh == "俱乐部治理 · 至 12月20日")
        #expect(L09GovernanceLiveMap.nickname("").zh == "城瘾玩家")
    }

    @Test func appealRowIsTheHTMLsLine() {
        let ban: L09GovActiveBan = L09GovActiveBan(platform: false, bannedAt: "2026-11-20 10:00", until: "2026-12-20 10:00",
                                                   platformPermanent: false, reason: "活动中多次无故缺席")
        #expect(L09GovernanceLiveMap.appealLine(ban).zh == "俱乐部治理 · 11月20日 至 12月20日")
    }

    // MARK: club-live-board

    @Test func boardUpdateLineStaysOutOfTheEnglishPageWhenChinese() {
        #expect(L09BoardText.updated("1 分钟前", lang: .zh) == "1 分钟前")
        #expect(L09BoardText.updated("1 分钟前", lang: .en) == nil)
        #expect(L09BoardText.updated("1 min ago", lang: .en) == "1 min ago")
        #expect(L09BoardText.updated("—", lang: .zh) == nil)
    }

    // MARK: club-director

    @Test func aRefusalSaysWhyAndNeverShowsACode() {
        let general: CheinCopy = CheinCopy(zh: "没有完成，请稍后重试", en: "That didn't go through. Try again later")
        #expect(L09Reason.words("该成员已被移出俱乐部", else: general).zh == "该成员已被移出俱乐部")
        #expect(L09Reason.words("该成员已被移出俱乐部", else: general).en == general.en)
        for raw in ["", " ", "refused", "Internal Server Error", "HTTPError(code: 500)"] {
            #expect(L09Reason.words(raw, else: general) == general)
        }
    }

    @Test func directorTeamStateSaysWhatHoldsTheTeamUp() {
        let team: L09DirTeamLive = L09DirTeamLive(id: "61", teamID: 61, name: nil, state: .blocked, memberCount: 4, done: nil,
                                                  total: nil, issue: "第 3 站待提交")
        #expect(L09DirLivePlan.teamState(team).zh == "第 3 站待提交")
        #expect(L09DirLivePlan.teamState(team).en == "Blocked")
        #expect(L09DirLivePlan.memberName(nil).zh == "城瘾玩家")
        #expect(L09DirLivePlan.memberName("林夏").en == "林夏")
    }
}
