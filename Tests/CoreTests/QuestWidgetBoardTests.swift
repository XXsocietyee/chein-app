import XCTest
@testable import QuestifyCore

/// Components r1 (C2): widget section values stay display-only and the streak counts calendar days.
final class QuestWidgetBoardTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        return calendar
    }

    private func day(_ offset: Int, from now: Date) -> Date {
        calendar.date(byAdding: .day, value: offset, to: now)!
    }

    func testStreakCountsBackFromTodayOrYesterday() {
        let now = Date(timeIntervalSince1970: 1_790_000_000)
        let stamps: [String] = [0, -1, -2, -4].map { QuestWidgetBoard.RoamDays.stamp(day($0, from: now), calendar: calendar) }
        let days = QuestWidgetBoard.RoamDays(days: stamps)
        XCTAssertEqual(days.streak(now: now, calendar: calendar), 3)
        XCTAssertEqual(days.streak(now: day(1, from: now), calendar: calendar), 3, "a streak that ended yesterday still counts")
        XCTAssertEqual(days.streak(now: day(2, from: now), calendar: calendar), 0)
        XCTAssertEqual(days.walkedCount(last: 7, now: now, calendar: calendar), 4)
    }

    func testDaysAreDedupedSortedAndCapped() {
        let stamps: [String] = (0..<100).map { String(format: "2026-%02d-%02d", 1 + $0 / 28, 1 + $0 % 28) }
        let days = QuestWidgetBoard.RoamDays(days: stamps + stamps)
        XCTAssertEqual(days.days.count, QuestWidgetBoard.RoamDays.keep)
        XCTAssertEqual(days.days, days.days.sorted())
        XCTAssertEqual(days.days.last, stamps.last)
    }

    func testCountersClampAndLinksFallBack() {
        let city = QuestWidgetBoard.CityProgress(cityName: nil, revealed: 1.7, stamps: -2)
        XCTAssertEqual(city.revealed, 1)
        XCTAssertEqual(city.stamps, 0)
        let community = QuestWidgetBoard.Community(unread: -1, clubName: nil, clubNewPosts: 3, clubID: nil)
        XCTAssertEqual(community.unread, 0)
        XCTAssertEqual(QuestWidgetBoard.ticket(nil), QuestWidgetBoard.myActivities)
        // mp-nav r3: without a ticket id the widget opens 票夹 (MP 入场码 lives there), not 官方活动.
        XCTAssertEqual(QuestWidgetBoard.myActivities, QuestWidgetLinks.wallet)
        XCTAssertEqual(QuestWidgetBoard.club(0), QuestWidgetBoard.clubs)
        XCTAssertEqual(QuestWidgetBoard.ticket(7).absoluteString, "chein://ticket/7")
        XCTAssertNotNil(CheinDeepLink(url: QuestWidgetBoard.ticket(7)))
        for url in [QuestWidgetBoard.myActivities, QuestWidgetBoard.roamHistory, QuestWidgetBoard.messages,
                    QuestWidgetBoard.clubs, QuestWidgetBoard.club(3), QuestWidgetLinks.passport,
                    QuestWidgetLinks.stories, QuestWidgetLinks.wallet, QuestPlanLinks.team(42)] {
            XCTAssertNotNil(MiniProgramPageLink(cheinURL: url), url.absoluteString)
        }
    }

    func testEventLeavesTheWidgetThreeHoursAfterTheStart() {
        let start = Date(timeIntervalSince1970: 1_790_000_000)
        let event = QuestWidgetBoard.Event(title: "City run", startsAt: start, place: nil, ticketID: 7)
        XCTAssertEqual(event.expiresAt.timeIntervalSince(start), 3 * 60 * 60)
    }

    // MARK: Values belong to one account

    private func suite() throws -> UserDefaults {
        let name = "widget-owner-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        addTeardownBlock { UserDefaults.standard.removePersistentDomain(forName: name) }
        return defaults
    }

    /// Every key the store defines is written, so a section added without its clearing fails here.
    func testClearingLeavesNoAccountValueBehind() throws {
        let defaults = try suite()
        let keys = [QuestWidgetStore.eventKey, QuestWidgetStore.roamDaysKey, QuestWidgetStore.cityProgressKey,
                    QuestWidgetStore.communityKey, QuestWidgetStore.snapshotKey]
        for key in keys { defaults.set(Data("{}".utf8), forKey: key) }
        defaults.set("subpackageB/pages/im/list/index", forKey: QuestWidgetStore.pendingRouteKey)
        defaults.set(true, forKey: "unrelated")
        XCTAssertEqual(Set(QuestWidgetStore.clearAccountValues(in: defaults)),
                       [QuestWidgetBoard.eventKind, QuestWidgetBoard.roamStreakKind, QuestWidgetBoard.cityProgressKind,
                        QuestWidgetBoard.communityKind, QuestWidgetStore.nextStopKind])
        for key in keys + [QuestWidgetStore.pendingRouteKey] { XCTAssertNil(defaults.object(forKey: key), key) }
        XCTAssertTrue(defaults.bool(forKey: "unrelated"))
        XCTAssertEqual(QuestWidgetStore.clearAccountValues(in: defaults), [], "nothing left, so no widget reload")
    }

    func testOnlyTheSameOwnerKeepsTheWidgets() throws {
        let defaults = try suite()
        func change(_ id: Int?, _ namespace: String = "cn") -> Bool {
            QuestWidgetOwner.change(to: id, namespace: namespace, defaults: defaults)
        }
        XCTAssertTrue(change(7), "values from before the owner was recorded are dropped once")
        XCTAssertFalse(change(7), "a restore of the same account keeps them")
        XCTAssertTrue(change(nil), "sign-out")
        XCTAssertFalse(change(nil), "a guest launch clears nothing")
        XCTAssertFalse(change(0), "no positive id is the guest")
        XCTAssertTrue(change(7), "signing in again starts empty")
        XCTAssertTrue(change(8), "the login expired while the app was closed, then another account signed in")
        XCTAssertTrue(change(8, "test"), "the same number on another server is another account")
    }
}
