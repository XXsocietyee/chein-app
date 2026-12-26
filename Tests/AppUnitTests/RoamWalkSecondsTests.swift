import Foundation
import XCTest
@testable import Questify

@MainActor final class RoamWalkSecondsTests: XCTestCase {
    private final class Phone {
        var saved: Data?
        var uptime: TimeInterval = 100
    }

    private func clock(_ phone: Phone) -> RoamWalkSeconds {
        RoamWalkSeconds(read: { phone.saved }, write: { phone.saved = $0 }, uptime: { phone.uptime })
    }

    func testARestartKeepsTheMeasuredSecondsAndCountsOnlyWalkingAfterIt() {
        let phone = Phone()
        clock(phone).save(walk: "a", measured: 90, walking: true)
        // Another process: the time between is not walked time.
        phone.uptime = 5_000
        let after = clock(phone)
        XCTAssertEqual(after.seconds(walk: "a", measured: nil, walking: false), 90)
        phone.uptime = 5_100
        XCTAssertEqual(after.seconds(walk: "a", measured: nil, walking: false), 90)
        XCTAssertEqual(after.seconds(walk: "a", measured: nil, walking: true), 90)
        phone.uptime = 5_130
        XCTAssertEqual(after.seconds(walk: "a", measured: nil, walking: true), 120)
        after.save(walk: "a", measured: nil, walking: false)
        phone.uptime = 9_000
        XCTAssertEqual(clock(phone).seconds(walk: "a", measured: nil, walking: false), 120)
    }

    func testReadingEverySecondLosesNoFraction() {
        let phone = Phone()
        clock(phone).save(walk: "a", measured: 10, walking: false)
        let after = clock(phone)
        _ = after.seconds(walk: "a", measured: nil, walking: true)
        for _ in 0..<40 {
            phone.uptime += 0.5
            _ = after.seconds(walk: "a", measured: nil, walking: true)
        }
        XCTAssertEqual(after.seconds(walk: "a", measured: nil, walking: true), 30)
    }

    func testNothingSavedAnotherWalkOrADamagedRecordStaysUnknown() {
        let phone = Phone()
        XCTAssertNil(clock(phone).seconds(walk: "a", measured: nil, walking: true))
        clock(phone).save(walk: "a", measured: nil, walking: true)
        XCTAssertNil(phone.saved)
        clock(phone).save(walk: "a", measured: 40, walking: true)
        XCTAssertNil(clock(phone).seconds(walk: "b", measured: nil, walking: false))
        phone.saved = Data("x".utf8)
        XCTAssertNil(clock(phone).seconds(walk: "a", measured: nil, walking: false))
        phone.saved = try? JSONEncoder().encode(RoamWalkSeconds.Saved(walk: "a", seconds: -1))
        XCTAssertNil(clock(phone).seconds(walk: "a", measured: nil, walking: false))
    }

    func testTheRecorderLeadsAndAClockThatRanBackMeasuresNothing() {
        let phone = Phone()
        let walk = clock(phone)
        XCTAssertEqual(walk.seconds(walk: "a", measured: 12, walking: true), 12)
        phone.uptime = 90
        XCTAssertEqual(walk.seconds(walk: "a", measured: 15, walking: true), 15)
        phone.uptime = 80
        XCTAssertNil(walk.seconds(walk: "a", measured: nil, walking: true))
        phone.uptime = 200
        XCTAssertNil(walk.seconds(walk: "a", measured: nil, walking: true))
    }

    func testASettledWalkLeavesNothingOnThePhone() {
        let phone = Phone()
        let walk = clock(phone)
        walk.save(walk: "a", measured: 12, walking: true)
        XCTAssertNotNil(phone.saved)
        walk.forget()
        XCTAssertNil(phone.saved)
        XCTAssertNil(walk.seconds(walk: "a", measured: nil, walking: true))
    }
}
