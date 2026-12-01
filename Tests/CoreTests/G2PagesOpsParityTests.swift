#if canImport(QuestifyCore)
import XCTest
@testable import QuestifyCore

/// G2 pages-ops: MP-verbatim validation for operator pages (docs/parity-g2/pages-ops.md).
final class G2PagesOpsParityTests: XCTestCase {
    /// MP pages/club/utils/club-badge.js:59-61.
    func testClubBadgeCreateValidationUsesMiniProgramCopy() {
        var draft = ClubBadgeCreateDraft()
        XCTAssertEqual(draft.validation, "请填写勋章名")
        draft.name = String(repeating: "勋", count: 121)
        XCTAssertEqual(draft.validation, "勋章名最多 120 个字")
        draft.name = "城市探索者"
        draft.description = String(repeating: "说", count: 256)
        XCTAssertEqual(draft.validation, "说明最多 255 个字")
        draft.description = "完成全部章节"
        XCTAssertNil(draft.validation)
    }

    /// MP pages/club/apply/index.js:43,240: experience starts unchosen; step 2 needs a choice.
    func testHostApplyExperienceMustBeChosen() {
        let form = ClubGovernanceFormDraft(operation: .hostApply, scope: ClubGovernanceScope())
        XCTAssertEqual(form.text["experience"], "")
        XCTAssertFalse(ClubHostApplyPort.canAdvance(step: 2, text: form.text))
        XCTAssertTrue(ClubHostApplyPort.canAdvance(step: 2, text: ["experience": "1-5场"]))
    }

    /// MP pages/merchant/verify-records/view-model.js:69-112 (todayView / shapeTodayRow).
    func testTodayArrivalsGroupByTopicThenSession() throws {
        let json = #"""
        {"code":200,"data":{"date":"2026-11-30","redeemed":[
          {"redemptionId":1,"topicId":7,"topicName":"夜游老城","activityId":70,"activityName":"周六场","chapterName":"钟楼","redeemedAt":"2026-11-30 09:05:00"},
          {"redemptionId":2,"topicId":7,"topicName":"夜游老城","activityId":70,"activityName":"周六场","chapterName":null,"redeemedAt":"2026-11-30T01:30:00Z"},
          {"redemptionId":3,"topicId":null,"topicName":null,"activityId":null,"chapterName":"店内","redeemedAt":null},
          {"redemptionId":null,"topicId":9}
        ],"redeemedCount":4}}
        """#
        let envelope = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
        let today = try XCTUnwrap(MerchantDeskTodayArrivals.parse(envelope: envelope))
        XCTAssertEqual(today.total, 3)
        XCTAssertEqual(today.topics.map(\.id), ["7", "unknown"])
        XCTAssertEqual(today.topics[0].title, "夜游老城")
        XCTAssertEqual(today.topics[0].count, 2)
        XCTAssertEqual(today.topics[0].sessions.map(\.title), ["周六场"])
        XCTAssertEqual(today.topics[0].sessions[0].items.map(\.time), ["09:05", "09:30"])
        XCTAssertNil(today.topics[0].sessions[0].items[1].name)
        XCTAssertNil(today.topics[1].title)
        XCTAssertNil(today.topics[1].sessions[0].title)
        XCTAssertNil(MerchantDeskTodayArrivals.parse(envelope: ["code": 200, "data": ["redeemed": "x"]]))
        XCTAssertNil(MerchantDeskTodayArrivals.parse(envelope: ["code": 500, "data": ["redeemed": []]]))
    }

    /// MP utils/merchant-identity-policy.js normalizeOwnedClubs.
    func testOwnedClubHandoverNormalisesLikeMiniProgram() {
        let rows: [Any] = [
            ["id": 5, "name": "城市夜跑", "status": 1, "delFlag": 0],
            ["id": "6", "name": "", "status": 0],
            ["id": 7, "name": "已删", "status": 1, "delFlag": 1],
            ["id": 8, "name": "被拒", "status": 2, "delFlag": NSNull()],
        ]
        let clubs = MerchantOwnedClubHandover.normalize(rows)
        XCTAssertEqual(clubs?.map(\.id), [5, 6, 8])
        XCTAssertEqual(clubs?.map(\.canTransfer), [true, false, false])
        XCTAssertEqual(clubs?.map(\.statusText), ["merchantApply.club.status.active", "merchantApply.club.status.pending", "merchantApply.club.status.rejected"])
        XCTAssertNil(MerchantOwnedClubHandover.normalize([["id": 9, "status": 5]]))
        XCTAssertNil(MerchantOwnedClubHandover.normalize([["name": "no id", "status": 1]]))
        XCTAssertNil(MerchantOwnedClubHandover.normalize(nil))
        XCTAssertEqual(MerchantOwnedClubHandover.parse(envelope: ["code": 200, "data": ["role": "club", "ownedClubs": []]])?.count, 0)
    }

    /// MP pages/merchant/customer/index.js:725 — 标签已添加 only after a batch tag.
    func testBatchTagReceiptFlagsTagsAdded() throws {
        let batch = try MerchantBusinessReceipt(mutation: .batchTag(customers: [try MerchantCustomerID(5)], name: "常客", color: "#2E6D5A"),
                                                message: nil, data: .object([:]))
        XCTAssertTrue(batch.tagsAdded)
        let single = try MerchantBusinessReceipt(mutation: .removeTag(customer: try MerchantCustomerID(5), tagID: 3),
                                                 message: nil, data: .object([:]))
        XCTAssertFalse(single.tagsAdded)
    }

    /// MP decor geoLocate → decor/save {locationLat, locationLng, address}; no pin keeps `address` out of the body.
    func testDecorLocationPinAddsAddressOnlyWithCoordinates() throws {
        var decor = try JSONDecoder().decode(MerchantStoreDecor.self, from: Data(#"{"slogan":"Hi"}"#.utf8))
        XCTAssertNil(try decor.fields()["address"])
        decor.pinLocation(latitude: 31.23, longitude: 121.47, address: " 南京东路 1 号 ")
        let fields = try decor.fields()
        XCTAssertEqual(fields["address"] as? String, "南京东路 1 号")
        XCTAssertEqual(fields["locationLat"] as? Double, 31.23)
        decor.locationLng = nil
        XCTAssertThrowsError(try decor.fields())
    }

    /// MP decor chooseQrcode → /api/merchant/update {wechatQrcode}; unchanged QR stays out of the body.
    func testProfileSendsWechatQrcodeOnlyWhenChanged() throws {
        var profile = try JSONDecoder().decode(MerchantStoreProfile.self, from: Data(#"{"id":31,"name":"Shop","wechatQrcode":"https://example.invalid/old.png"}"#.utf8))
        XCTAssertNil(profile.fields["wechatQrcode"])
        profile.wechatQrcode = "https://example.invalid/new.png"
        XCTAssertEqual(profile.fields["wechatQrcode"] as? String, "https://example.invalid/new.png")
        XCTAssertEqual(MerchantImageField(rawValue: "wechatQrcode"), .wechatQrcode)
        XCTAssertNil(MerchantImageCropAspect.forDestination(.merchant(merchantRowID: 31, field: .wechatQrcode)))
    }
}
#endif
