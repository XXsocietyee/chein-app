import XCTest
import CoreLocation
@testable import Questify

/// City Monopoly game screen: the prototype's fixed rules (city-monopoly-plan.md §2.4, mono11, mono12) as ported.
final class CityMonoRulesTests: XCTestCase {
    private func place(_ id: String, tier: CityMonopolyTier? = .t2, level: Int = 0, ownership: CityPlace.Ownership = .open,
                       holder: String? = nil, district: String = "d1", lat: Double = 31.2, lng: Double = 121.44) throws -> CityPlace {
        let coordinate = try XCTUnwrap(RoamCoordinate(latitude: lat, longitude: lng))
        return CityPlace(id: id, title: id, coordinate: coordinate, districtId: district, districtIndex: 1, tier: tier, level: level,
                         ownership: ownership, holderName: holder)
    }
    private func shop(_ place: CityPlace, type: CityMonoType) -> CityMonoShop { CityMonoShop(place: place, type: type, isChance: false) }

    func testEconomyNumbersMatchThePlan() {
        XCTAssertEqual(CityMonoRules.checkinRange, 40)
        XCTAssertEqual(CityMonoRules.price, [0, 60, 120, 240, 400])
        XCTAssertEqual(CityMonoRules.baseRent, [0, 3, 5, 8, 12])
        XCTAssertEqual(CityMonoRules.levelMultiplier, [1, 1.4, 1.8, 2.4])
        XCTAssertEqual(CityMonoRules.repTiers, [0, 10, 30, 60, 100, 160])
        XCTAssertEqual(CityMonoRules.seasonDays, 28)
        XCTAssertEqual(CityMonoRules.attackMinInterval, 300)
        XCTAssertEqual(CityMonoRules.claimPrice(.shop), 60)
        XCTAssertEqual(CityMonoRules.claimPrice(.coffee), 120)
        XCTAssertEqual(CityMonoRules.claimPrice(.park), 240)
        XCTAssertEqual(CityMonoRules.claimPrice(.landmark), 400)
    }

    func testRentLevelsSetsAndWeathering() {
        XCTAssertEqual(CityMonoRules.rent(type: .coffee, level: 0, setMultiplier: 1, weathered: false), 5)
        XCTAssertEqual(CityMonoRules.rent(type: .coffee, level: 1, setMultiplier: 1, weathered: false), 7)
        XCTAssertEqual(CityMonoRules.rent(type: .coffee, level: 0, setMultiplier: 2, weathered: false), 10)
        XCTAssertEqual(CityMonoRules.rent(type: .landmark, level: 3, setMultiplier: 1, weathered: true), 14)
    }

    func testRegularsPayHalfFromTheThirdVisit() {
        XCTAssertEqual(CityMonoRules.visitPrice(rent: 7, previousVisits: 0), 7)
        XCTAssertEqual(CityMonoRules.visitPrice(rent: 7, previousVisits: 1), 7)
        XCTAssertEqual(CityMonoRules.visitPrice(rent: 7, previousVisits: 2), 4)
    }

    func testSofterLossReclaimFeeAndOdds() {
        XCTAssertEqual(CityMonoRules.reclaimPrice(.coffee), 60)
        XCTAssertEqual(CityMonoRules.value(.coffee, level: 2), 276)
        XCTAssertEqual(CityMonoRules.challengeFee(.shop, level: 0), 30)
        XCTAssertEqual(CityMonoRules.challengeFee(.coffee, level: 2), 138)
        XCTAssertEqual(CityMonoRules.need(level: 0, weathered: false, repLevel: 0), 10)
        XCTAssertEqual(CityMonoRules.need(level: 0, weathered: false, repLevel: 3), 9)
        XCTAssertEqual(CityMonoRules.winPercent(need: 10), 55)
    }

    func testReputationLevelsAndUnlocks() {
        XCTAssertEqual(CityMonoRules.repLevel(0), 0)
        XCTAssertEqual(CityMonoRules.repLevel(9), 0)
        XCTAssertEqual(CityMonoRules.repLevel(10), 1)
        XCTAssertEqual(CityMonoRules.repLevel(160), 5)
        let next = CityMonoRules.repNext(5, chinese: true)
        XCTAssertEqual(next.left, 5)
        XCTAssertEqual(next.unlock, "留言可以带照片")
        XCTAssertEqual(CityMonoRules.repNext(200, chinese: true).unlock, "已满级")
    }

    func testDistanceAndWalkingTime() {
        XCTAssertEqual(CityMonoRules.distanceText(2), "5 m")
        XCTAssertEqual(CityMonoRules.distanceText(123), "125 m")
        XCTAssertEqual(CityMonoRules.distanceText(1_260), "1.3 km")
        XCTAssertEqual(CityMonoRules.walkMinutes(30), 1)
        XCTAssertEqual(CityMonoRules.walkMinutes(400), 5)
    }

    func testStoreTypeFollowsTheTierAndIsStable() throws {
        XCTAssertEqual(CityMonoType.resolve(try place("a", tier: .t1)), .shop)
        XCTAssertEqual(CityMonoType.resolve(try place("a", tier: .t4)), .landmark)
        XCTAssertEqual(CityMonoType.resolve(try place("b", tier: .t2)).tier, 2)
        XCTAssertEqual(CityMonoType.resolve(try place("c", tier: .t3)).tier, 3)
        XCTAssertEqual(CityMonoType.resolve(try place("same", tier: .t2)), CityMonoType.resolve(try place("same", tier: .t2)))
        XCTAssertEqual(CityMonoRules.stableHash("abc"), CityMonoRules.stableHash("abc"))
    }

    func testColourSetDoublesAndHalfDistrictGivesOnePointTwo() throws {
        let a = shop(try place("a", ownership: .mine), type: .coffee)
        let b = shop(try place("b", ownership: .mine), type: .coffee)
        let c = shop(try place("c", ownership: .open), type: .bar)
        XCTAssertEqual(CityMonoBoard.setMultiplier(a, in: [a, b, c]), 2)
        let b2 = shop(try place("b", ownership: .other, holder: "小周"), type: .coffee)
        let d = shop(try place("d", ownership: .mine), type: .bar)
        XCTAssertEqual(CityMonoBoard.setMultiplier(a, in: [a, b2, c, d]), 1.2)
        XCTAssertEqual(CityMonoBoard.setMultiplier(c, in: [a, b, c]), 1)
        XCTAssertNil(CityMonoBoard.set(of: c, in: [a, b, c]))
    }

    func testAttacksAreRateLimited() {
        var state = CityMonoLocal()
        // Noon in Shanghai, so the +5 min checks never cross a day boundary.
        let now = Date(timeIntervalSince1970: 1_764_907_200)
        XCTAssertTrue(CityMonoAttackGate.allows(shopID: "a", now: now, state: state))
        CityMonoAttackGate.record(shopID: "a", now: now, state: &state)
        XCTAssertFalse(CityMonoAttackGate.allows(shopID: "b", now: now.addingTimeInterval(120), state: state))
        XCTAssertTrue(CityMonoAttackGate.allows(shopID: "b", now: now.addingTimeInterval(301), state: state))
        XCTAssertFalse(CityMonoAttackGate.allows(shopID: "a", now: now.addingTimeInterval(301), state: state))
    }

    func testFarZoomClustersSameTypeButKeepsMine() throws {
        let a = shop(try place("a", lng: 121.4400), type: .coffee)
        let b = shop(try place("b", lng: 121.4401), type: .coffee)
        let c = shop(try place("c", lng: 121.4402), type: .bar)
        let m = shop(try place("m", ownership: .mine, lng: 121.4401), type: .coffee)
        let far = CityMonoPins.items([a, b, c, m], zoom: .far, longitudeSpan: 0.05, widthPoints: 400)
        XCTAssertEqual(far.count, 3)
        XCTAssertEqual(far.first { $0.shop.id == "a" }?.count, 2)
        XCTAssertNotNil(far.first { $0.shop.id == "m" })
        XCTAssertEqual(CityMonoPins.items([a, b, c, m], zoom: .near, longitudeSpan: 0.05, widthPoints: 400).count, 4)
    }

    func testCardStandsOnItsPinAndClampsToTheScreen() {
        let size = CGSize(width: 393, height: 852), card = CGSize(width: 300, height: 360)
        let middle = CityMonoCardLayout.place(pin: CGPoint(x: 196, y: 700), card: card, in: size, topLimit: 150, bottomLimit: 40, pinHeight: 46)
        XCTAssertTrue(middle.tail)
        XCTAssertEqual(middle.top, 700 - 46 - 360 - 14)
        let edge = CityMonoCardLayout.place(pin: CGPoint(x: 10, y: 200), card: card, in: size, topLimit: 150, bottomLimit: 40, pinHeight: 46)
        XCTAssertFalse(edge.tail)
        XCTAssertEqual(edge.left, 12)
        XCTAssertEqual(edge.top, 150)
        XCTAssertEqual(edge.tailX, 28)
    }

    func testLocalStateRoundTrips() throws {
        let suite = "city-mono-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        addTeardownBlock { defaults.removePersistentDomain(forName: suite) }
        var state = CityMonoLocal()
        XCTAssertTrue(state.showStatus)
        state.rep = 12; state.visits["a"] = 2; state.showStatus = false; state.friends = ["林小雨"]
        state.save(defaults)
        XCTAssertEqual(CityMonoLocal.load(defaults), state)
    }
}
