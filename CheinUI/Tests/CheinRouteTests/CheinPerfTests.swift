import Foundation
import Testing
@testable import CheinRoute

@Test func percentileIsNearestRank() {
    let values = (1...20).map(Double.init)
    #expect(CheinPerf.percentile(values, 0.95) == 19)
    #expect(CheinPerf.percentile(values, 0.5) == 10)
    #expect(CheinPerf.percentile([0.4], 0.95) == 0.4)
    #expect(CheinPerf.percentile([], 0.95) == 0)
}

@Test func budgetsMatchTheO6Brief() {
    #expect(CheinPerfAction.coldLaunch.budget == 2.0)
    for action in CheinPerfAction.allCases where action != .coldLaunch {
        #expect(action.budget == 1.5)
    }
}

@Test func signpostNamesEqualRawValues() {
    for action in CheinPerfAction.allCases {
        #expect(action.signpostName.description == action.rawValue)
    }
}

@MainActor
@Test func anIntervalEndsOnce() {
    let interval = CheinPerf.begin(.openPage)
    #expect(interval.isOpen)
    interval.end()
    #expect(!interval.isOpen)
    interval.end()
    #expect(!interval.isOpen)
}

@Test func postTimeParsesEveryServerShapeWithTheSharedFormatters() throws {
    let beijing = try #require(TimeZone(identifier: "Asia/Shanghai"))
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = beijing
    let expected = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 19, hour: 10, minute: 48)))
    for raw in ["2026-12-19T10:48:00.000", "2026-12-19T10:48:00", "2026-12-19T10:48", "2026-12-19 10:48:00",
                "2026-12-19 10:48", "2026/12/19 10:48:00", "2026-12-19T02:48:00Z", "2026-12-19T02:48:00.000Z"] {
        #expect(CheinPostTime.date(raw) == expected, "\(raw)")
    }
}
