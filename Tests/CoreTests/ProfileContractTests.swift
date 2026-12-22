import XCTest
@testable import QuestifyCore

final class ProfileContractTests: XCTestCase {
    private func decode<Value: Decodable>(_ type: Value.Type, _ json: String) throws -> Value {
        try JSONDecoder().decode(type, from: Data(json.utf8))
    }

    func testOrderKeepsMissingAmountAndUnknownStatusesUnknown() throws {
        let order = try decode(ProfileOrder.self, #"{"id":12,"registrationStatus":99,"paymentStatus":7}"#)
        XCTAssertNil(order.payableAmount)
        XCTAssertEqual(order.registrationState, .unknown)
        XCTAssertEqual(order.paymentStatus, 7)
        XCTAssertNil(order.verificationStatus)
        XCTAssertNil(order.refundPayoutStatus)
    }
    func testExplicitZeroIsDifferentFromMissingAmount() throws {
        let zero = try decode(ProfileOrder.self, #"{"id":12,"payableAmount":0}"#)
        XCTAssertEqual(zero.payableAmount, .zero)
        XCTAssertNil(try decode(ProfileOrder.self, #"{"id":12,"payableAmount":null}"#).payableAmount)
    }
    func testOrderRejectsMoneyCoercionAndNegativeAmount() {
        for value in [#""12.50""#, "-0.01", "true"] {
            XCTAssertThrowsError(try decode(ProfileOrder.self, "{\"id\":12,\"payableAmount\":\(value)}"))
        }
    }
    func testOrderPreservesDecimalWithoutUnitOrCurrencyConversion() throws {
        let order = try decode(ProfileOrder.self, #"{"id":12,"payableAmount":123.45}"#)
        XCTAssertEqual(order.payableAmount, Decimal(string: "123.45"))
    }
    func testBothOwnerTypesAndMissingProductTypeRemainVisible() throws {
        let topic = try decode(ProfileOrder.self, #"{"id":1,"ownerType":1,"cmsTopic":{"name":"Topic","productType":null}}"#)
        let activity = try decode(ProfileOrder.self, #"{"id":2,"ownerType":2,"cmsActivity":{"name":"Activity","productType":1}}"#)
        XCTAssertEqual(topic.title, "Topic")
        XCTAssertNil(topic.productType)
        XCTAssertEqual(activity.productType, 1)
        XCTAssertEqual(activity.title, "Activity")
    }
    func testAssociatedActivityWinsOverTopicAsInSource() throws {
        let order = try decode(ProfileOrder.self, #"{"id":12,"cmsActivity":{"name":"Activity","productType":"2","startDate":"2026-10-03 10:00:00"},"cmsTopic":{"name":"Topic"}}"#)
        XCTAssertEqual(order.title, "Activity")
        XCTAssertEqual(order.productType, 2)
        XCTAssertEqual(order.startDate, "2026-10-03 10:00:00")
    }
    func testRefundZeroIsNotMissingAndStatusDoesNotDeclareSettlement() throws {
        let order = try decode(ProfileOrder.self, #"{"id":12,"registrationStatus":3,"verificationStatus":1,"refundApplication":{"payoutStatus":0},"statusText":"Server-owned status","orderHint":"Server-owned hint"}"#)
        XCTAssertEqual(order.refundPayoutStatus, 0)
        XCTAssertEqual(order.registrationState, .cancelled)
        XCTAssertEqual(order.verificationStatus, 1)
        XCTAssertNil(order.paymentStatus)
        XCTAssertEqual(order.statusText, "Server-owned status")
        XCTAssertEqual(order.orderHint, "Server-owned hint")
    }
    func testRegistrationKnownStatesAndUnknownDoNotCollapseToPendingPayment() {
        XCTAssertEqual(ProfileRegistrationState(code: 1), .awaitingPayment)
        XCTAssertEqual(ProfileRegistrationState(code: 2), .registered)
        XCTAssertEqual(ProfileRegistrationState(code: 3), .cancelled)
        XCTAssertEqual(ProfileRegistrationState(code: 4), .expired)
        XCTAssertEqual(ProfileRegistrationState(code: nil), .unknown)
        XCTAssertEqual(ProfileRegistrationState(code: -1), .unknown)
    }
    func testParticipantPreservesWholeRegionAndDoesNotInventCityFields() throws {
        let value = try decode(ProfileParticipant.self, #"{"id":1,"fullName":"Fixture Person","mobilePhone":"00000000000","province":"Province City District","detailAddress":"Fixture street","isDefault":"1"}"#)
        XCTAssertEqual(value.province, "Province City District")
        XCTAssertEqual(value.oneLineAddress, "Province City District Fixture street")
        XCTAssertTrue(value.isDefault)
    }
    func testParticipantOnlyRowDoesNotGainAnAddress() throws {
        let value = try decode(ProfileParticipant.self, #"{"id":1,"fullName":"Fixture Person","mobilePhone":"00000000000"}"#)
        XCTAssertTrue(value.oneLineAddress.isEmpty)
        XCTAssertFalse(value.isDefault)
        XCTAssertEqual(try decode(ProfileParticipant.self, #"{"id":2,"province":"  ","detailAddress":"Only detail"}"#).oneLineAddress, "Only detail")
    }
    func testParticipantDefaultTruthFollowsAddressSource() throws {
        for value in ["true", "1", #""1""#] {
            XCTAssertTrue(try decode(ProfileParticipant.self, "{\"id\":1,\"isDefault\":\(value)}").isDefault)
        }
        XCTAssertFalse(try decode(ProfileParticipant.self, #"{"id":1,"isDefault":"true"}"#).isDefault)
    }
    func testInvalidIDsCannotBecomeNavigableRows() {
        XCTAssertThrowsError(try decode(ProfileOrder.self, #"{"id":0}"#))
        XCTAssertThrowsError(try decode(ProfileOrder.self, #"{}"#))
        XCTAssertThrowsError(try decode(ProfileParticipant.self, #"{"id":-1}"#))
    }
    func testBadgeWireTruthAndUnknownCategoryRemainSourceValues() throws {
        for value in ["true", "1", #""1""#, #""true""#] {
            let badge = try decode(ProfileIdentityBadge.self, "{\"badgeCode\":\"fixture\",\"unlocked\":\(value),\"category\":\"FUTURE_KIND\"}")
            XCTAssertTrue(badge.unlocked)
            XCTAssertEqual(badge.category, "FUTURE_KIND")
        }
        XCTAssertFalse(try decode(ProfileIdentityBadge.self, #"{"unlocked":0}"#).unlocked)
    }
    func testAchievementDoesNotBorrowCityCondition() throws {
        let medal = try decode(ProfileMedal.self, #"{"templateId":"7","kind":"achievement","condition":"City condition must not be shown","getTime":"2026-10-01 10:30:00"}"#)
        XCTAssertEqual(medal.templateID, 7)
        XCTAssertTrue(medal.isAchievement)
        XCTAssertTrue(medal.displayCondition.isEmpty)
        XCTAssertEqual(medal.getTime, "2026-10-01 10:30:00")
        let city = try decode(ProfileMedal.self, #"{"kind":"city","condition":"Server condition"}"#)
        XCTAssertEqual(city.displayCondition, "Server condition")
    }
    /// r17 #8: route-granted badges (storyGrants → player_badge) arrive as achievements with `source: "story"`.
    func testStoryBadgeIsAnAchievementWithStorySource() throws {
        let story = try decode(ProfileMedal.self, #"{"badgeCode":"STORY_night_owl","kind":"achievement","source":"story","topicId":9,"medalName":"Night walk · night_owl","medalImg":null}"#)
        XCTAssertTrue(story.isAchievement); XCTAssertTrue(story.isStory)
        XCTAssertEqual(story.topicID, 9); XCTAssertEqual(story.medalName, "Night walk · night_owl")
        XCTAssertTrue(story.displayCondition.isEmpty)
        let plain = try decode(ProfileMedal.self, #"{"badgeCode":"FIRST_STEP","kind":"achievement"}"#)
        XCTAssertTrue(plain.isAchievement); XCTAssertFalse(plain.isStory)
        XCTAssertFalse(try decode(ProfileMedal.self, #"{"kind":"city","source":"story"}"#).isStory)
    }
    func testPartialWallIsNotAnEmptySuccess() {
        let wall = ProfileBadgeWall(identities: [], medals: nil)
        XCTAssertTrue(wall.isPartial)
        XCTAssertFalse(wall.isEmpty)
        XCTAssertTrue(ProfileBadgeWall(identities: [], medals: []).isEmpty)
    }

    func testOrderTeamStartedFollowsTheMiniProgramStartTime() throws {
        let json = """
        {"id":21,"ownerType":2,"registrationStatus":2,"paymentStatus":2,"orderNum":1,
         "cmsActivity":{"name":"Session","teamMode":2,"startDate":"2099-11-28 19:00:00"}}
        """
        let order = try decode(ProfileOrder.self, json)
        let start = try XCTUnwrap(MoneyParityTime.timestamp("2099-11-28 19:00:00"))
        XCTAssertTrue(order.teamOpen)
        XCTAssertFalse(order.teamStarted(nowMilliseconds: start - 60_000))
        XCTAssertTrue(order.teamStarted(nowMilliseconds: start))
        XCTAssertTrue(order.teamStarted(nowMilliseconds: start + 60_000))
        let noStart = try decode(ProfileOrder.self, #"{"id":22,"ownerType":2,"registrationStatus":2,"cmsActivity":{"teamMode":1}}"#)
        XCTAssertTrue(noStart.teamStarted(nowMilliseconds: start))
        let closed = try decode(ProfileOrder.self, #"{"id":23,"ownerType":2,"registrationStatus":1,"cmsActivity":{"teamMode":1,"startDate":"2020-01-01 10:00:00"}}"#)
        XCTAssertFalse(closed.teamStarted(nowMilliseconds: start))
    }

    func testOrderDetailFactsFollowTheMiniProgramCard() throws {
        let json = """
        {"id":12,"ownerType":2,"registrationStatus":2,"paymentStatus":2,"orderNum":2,
         "usableState":"EXPIRED","party":{"adultCount":2,"childCount":1,"childAge":"6"},
         "cmsTopic":{"memberId":9,"imgArr":["https://cdn.example/t.jpg"]},
         "cmsActivity":{"name":"Session","teamMode":1,"imgUrl":"https://cdn.example/a.jpg",
           "clubId":4,"clubName":"Club","clubLeaderMemberId":8,"memberId":3},
         "settlementSummary":{"refundStage":"UNDER_REVIEW","amountsComplete":false,
           "refundPendingAmount":null,"refundCompletedAmount":0}}
        """
        let order = try decode(ProfileOrder.self, json)
        XCTAssertEqual(order.coverURL, "https://cdn.example/a.jpg")
        XCTAssertEqual(order.teamMode, 1)
        XCTAssertTrue(order.teamOpen)
        XCTAssertTrue(order.seatsOpen)
        XCTAssertEqual(order.club?.id, 4)
        XCTAssertEqual(order.club?.name, "Club")
        XCTAssertEqual(order.club?.leaderMemberID, 8)
        XCTAssertEqual(order.merchantOwnerMemberID, 9)
        XCTAssertEqual(order.party?.text, "2 大 1 小（儿童 6 岁）")
        XCTAssertTrue(order.walletExpired)
        XCTAssertTrue(order.settlementView.show)
        XCTAssertEqual(order.settlementView.stage, "退款审核中")
        XCTAssertEqual(order.settlementView.rows.map(\.value), ["金额待确认"])
        let topic = try decode(ProfileOrder.self, #"{"id":3,"ownerType":1,"cmsTopic":{"imgArr":["https://cdn.example/t.jpg"],"imgUrl":"https://cdn.example/u.jpg"}}"#)
        XCTAssertEqual(topic.coverURL, "https://cdn.example/t.jpg")
        XCTAssertFalse(topic.walletExpired)
        XCTAssertFalse(topic.settlementView.show)
    }
}
