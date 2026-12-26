import XCTest
import SwiftUI
@testable import Questify

@MainActor final class PlayRewardBadgeViewTests: XCTestCase {
    func testReceiptRowsConstructWithoutReadingACollectionOrGrantingAReward() {
        let reader = RewardBadgeAppReader()
        let view = PlayRewardBadgeRows(targets: [PlayRewardBadgeTarget(code: "SYNTHETIC_BADGE", name: "Synthetic reward")!], destination: { target in
            AnyView(PlayRewardBadgeCollectionView(target: target, reader: reader))
        })
        _ = UIHostingController(rootView: NavigationStack { List { view } })
        XCTAssertEqual(reader.calls, 0, "Constructing a receipt must not read or award")
    }
    func testNoRewardRowsHaveNoIntrinsicContent() {
        let size = UIHostingController(rootView: PlayRewardBadgeRows(targets: []))
            .sizeThatFits(in: CGSize(width: 300, height: 20_000))
        XCTAssertEqual(size.height, 0, accuracy: 0.1)
    }
    func testReceiptCopyGrowsAtAccessibilitySizeWithoutHorizontalOverflow() {
        let target = PlayRewardBadgeTarget(code: "SYNTHETIC_BADGE", name: String(repeating: "Synthetic badge / 测试徽章。", count: 8))!
        func measure(_ dynamicType: DynamicTypeSize) -> CGSize {
            UIHostingController(rootView: PlayRewardBadgeRows(targets: [target])
                .dynamicTypeSize(dynamicType)).sizeThatFits(in: CGSize(width: 300, height: 20_000))
        }
        let regular = measure(.large), maximum = measure(.accessibility5)
        XCTAssertGreaterThan(maximum.height, regular.height)
        XCTAssertLessThanOrEqual(maximum.width, 301)
    }
    func testIncompleteMissingAndLockedPresentationsRemainDistinct() throws {
        let locked = try JSONDecoder().decode(ProfileIdentityBadge.self, from: Data(#"{"badgeCode":"SYNTHETIC_BADGE","unlocked":false}"#.utf8))
        let cases: [PlayRewardBadgeFocus] = [.identity(locked), .missingFromWall, .incompleteWall, .ambiguous]
        for focus in cases {
            for language in ["en", "zh-Hans"] {
                let view = PlayRewardBadgeFocusContent(focus: focus)
                    .environment(\.locale, Locale(identifier: language)).dynamicTypeSize(.accessibility5)
                _ = UIHostingController(rootView: List { view })
            }
            XCTAssertNotEqual(focus.statusKey, "playBadge.confirmed")
        }
    }
}

@MainActor private final class RewardBadgeAppReader: ProfileReading {
    var isConfigured = true
    var identity: ProfileReadIdentity? = .init(accountID: 77, epoch: 1)
    var calls = 0
    func profileBadges() async throws -> ProfileBadgeWall { calls += 1; return .init(identities: [], medals: []) }
    func profileOrders() async throws -> [ProfileOrder] { throw APIError.invalidRequest }
    func profileOrder(id: Int) async throws -> ProfileOrder { throw APIError.invalidRequest }
    func profileParticipants() async throws -> [ProfileParticipant] { throw APIError.invalidRequest }
    func profileParticipant(id: Int) async throws -> ProfileParticipant { throw APIError.invalidRequest }
}

/// parity g8: station-card numbers and lede (MP pages/play/index.js:6566-6578; utils/play-stage-pops.js:59-88).
final class CityOrientationPlaceFactsTests: XCTestCase {
    /// Chinese keeps the server's reason; English has its own line and never shows Chinese or a code.
    func testServerReasonIsShownInChineseOnly() {
        let zh = Locale(identifier: "zh-Hans"), en = Locale(identifier: "en")
        let far = PlayArrivalRejection(server: .tooFar, message: "离起点太远了", distanceMeters: nil)
        XCTAssertEqual(CityOrientationServerLine.rejection(far, locale: zh), "离起点太远了")
        XCTAssertNil(CityOrientationServerLine.rejection(far, locale: en))
        let technical = PlayArrivalRejection(server: .tooFar, message: "No value present", distanceMeters: nil)
        XCTAssertNil(CityOrientationServerLine.rejection(technical, locale: zh))
        let other = PlayArrivalRejection(server: .server("SOMETHING_NEW"), message: "请稍后再试", distanceMeters: nil)
        XCTAssertEqual(CityOrientationServerLine.rejection(other, locale: en),
                       BackendErrorCatalog.sentence(code: "SOMETHING_NEW", language: .en))
    }
    /// A lock reason follows the same rule: a code, a technical text or a long one leaves the line to the page.
    func testLockReasonIsASentenceForPeopleOrNothing() throws {
        let zh = Locale(identifier: "zh-Hans"), en = Locale(identifier: "en")
        func shown(_ reason: String, _ locale: Locale) throws -> String? {
            let result = try JSONDecoder().decode(PlayNodesResult.self, from: Data(#"{"mode":1,"nodes":[{"nodeId":9,"locked":true,"lockReason":"\#(reason)"}]}"#.utf8))
            return CityOrientationServerLine.lockReason(result.nodes[0], in: try PlaySnapshot(scope: .topic(71), result: result), locale: locale)
        }
        XCTAssertEqual(try shown("先完成城门", zh), "先完成城门")
        XCTAssertNil(try shown("先完成城门", en))
        XCTAssertNil(try shown("ROUTE_LOCKED", zh))
        XCTAssertNil(try shown(String(repeating: "长", count: 81), zh))
        XCTAssertNotNil(try shown(String(repeating: "长", count: 80), zh))
    }
    /// "Location off" only when it is; with permission and no reading yet the page waits.
    @MainActor func testWaitingLineSaysOffOnlyWhenLocationIsOff() {
        func key(_ access: CityOrientationLocationObserver.Access, held: Bool = false, revoked: Bool = false, lost: Bool = false, scans: Bool = false) -> String {
            CityOrientationPunchSheet.waitingKey(access: access, held: held, revoked: revoked, signalLost: lost, scans: scans)
        }
        XCTAssertEqual(key(.granted), "nativeR2.city.lock.noFix")
        XCTAssertEqual(key(.granted, held: true), "nativeR2.city.lock.noFix")
        XCTAssertEqual(key(.granted, held: true, lost: true), "nativeR2.city.lock.noSignal")
        XCTAssertEqual(key(.granted, revoked: true), "nativeR2.city.lock.locationOffNoCode")
        XCTAssertEqual(key(.notDetermined), "nativeR2.city.lock.locationOffNoCode")
        XCTAssertEqual(key(.notDetermined, scans: true), "nativeR2.city.lock.locationOff")
        XCTAssertEqual(key(.denied, held: true, scans: true), "nativeR2.city.lock.locationOff")
    }
    /// A refused read of the player's own team is an answer; a lost connection is not.
    @MainActor func testARefusedTeamReadIsNotAFailedOne() {
        XCTAssertTrue(CityOrientationMyTeamList.wasRefused(failure: .data, refused: true))
        XCTAssertTrue(CityOrientationMyTeamList.wasRefused(failure: .forbidden, refused: false))
        XCTAssertFalse(CityOrientationMyTeamList.wasRefused(failure: .network, refused: false))
        XCTAssertFalse(CityOrientationMyTeamList.wasRefused(failure: .data, refused: false))
    }
    /// The stop sheet offers 扫码到达 only where a scan is taken and there is a code to scan.
    @MainActor func testScanIsOfferedOnlyWhereTheStopTakesACode() throws {
        func offers(_ task: PlayNodeTask, _ json: String = #"{"nodeId":9}"#, codes: Bool) throws -> Bool {
            let node = try JSONDecoder().decode(PlayNode.self, from: Data(json.utf8))
            return CityOrientationPunchSheet.takesStationCode(task: task, node: node, hasStationCodes: codes)
        }
        XCTAssertTrue(try offers(.scan, codes: false)); XCTAssertTrue(try offers(.merchantScan, codes: false))
        XCTAssertFalse(try offers(.arrive, codes: false)); XCTAssertTrue(try offers(.arrive, codes: true))
        XCTAssertFalse(try offers(.photo, codes: true)); XCTAssertFalse(try offers(.answer, codes: true))
        XCTAssertTrue(try offers(.answer, #"{"nodeId":9,"needScan":true}"#, codes: false))
        XCTAssertFalse(try offers(.answer, #"{"nodeId":9,"needGPS":true}"#, codes: false))
        XCTAssertTrue(try offers(.answer, #"{"nodeId":9,"needGPS":true}"#, codes: true))
        XCTAssertFalse(try offers(.answer, #"{"nodeId":9,"needScan":true,"arrived":true}"#, codes: true))
    }
    func testHoursCompactAndAllDayDropped() {
        XCTAssertEqual(CityOrientationPlaceFacts.compactHours("9:00-18:00"), "9–18")
        XCTAssertEqual(CityOrientationPlaceFacts.compactHours("09:30 至 21:00"), "09:30–21")
        XCTAssertNil(CityOrientationPlaceFacts.compactHours("00:00–23:59"))
        XCTAssertNil(CityOrientationPlaceFacts.compactHours("公共区域观察；以现场为准"))
        XCTAssertTrue(CityOrientationPlaceFacts.isAllDay(" 00:00 ~ 23:59 "))
    }

    func testWalkMinutesAt80MetresUpToAnHour() {
        XCTAssertEqual(CityOrientationPlaceFacts.walkMinutes(10), 1)
        XCTAssertEqual(CityOrientationPlaceFacts.walkMinutes(161), 3)
        XCTAssertEqual(CityOrientationPlaceFacts.walkMinutes(4800), 60)
        XCTAssertNil(CityOrientationPlaceFacts.walkMinutes(4801))
        XCTAssertNil(CityOrientationPlaceFacts.walkMinutes(nil))
    }

    func testLedeIsFirstSentenceCutOnlyWhenLong() {
        XCTAssertEqual(CityOrientationPlaceFacts.lede("城门在此。后面还有。"), "城门在此。")
        let long = String(repeating: "长", count: 45)
        XCTAssertEqual(CityOrientationPlaceFacts.lede(long), String(repeating: "长", count: 38) + "…")
        XCTAssertNil(CityOrientationPlaceFacts.lede(""))
    }
}
