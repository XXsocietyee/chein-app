import CheinDesign
import CheinRoute
import Foundation

// MARK: - 小组件 (widgets-gallery) · data
//
// The previews on this page draw the same values the real WidgetKit extension reads. The extension reads display-only
// sections from the App Group (`Core/QuestWidgetBoard.swift`, `QuestNextStopSnapshot` in
// `Core/QuestLiveActivityContent.swift`); CheinUI cannot import Core, so these types mirror those fields one to one and
// the app fills them from the same store (`U3WidgetsGalleryData`, registered in App/CheinDataL01FrameLive.swift).
// Nothing here is an account, token or coordinate: titles, counts, a start time and day stamps.

/// One read of the App Group sections, as the widgets would render them now.
public struct U3WidgetsGalleryBoard: Sendable, Equatable {
    /// `QuestWidgetBoard.Event`: the next activity ticket in the wallet.
    public struct Event: Sendable, Equatable {
        public var title: String
        public var startsAt: Date
        public var place: String?
        /// A bundled picture path for the photo on the medium size. The real section has no image yet, so the live
        /// provider passes nil and the preview shows no photo (see the PR's follow-up list).
        public var picture: String?
        public init(title: String, startsAt: Date, place: String?, picture: String? = nil) {
            self.title = title; self.startsAt = startsAt; self.place = place; self.picture = picture
        }
        /// `QuestWidgetBoard.Event.afterStart`: the widget keeps the event three hours after it starts.
        public static let afterStart: TimeInterval = 3 * 60 * 60
        public func isShown(now: Date) -> Bool { startsAt.addingTimeInterval(Self.afterStart) > now }
    }

    /// `QuestWidgetBoard.CityProgress`: lit share (0…1) of the city board and passport stamps.
    public struct City: Sendable, Equatable {
        public var cityName: String?
        public var revealed: Double?
        public var stamps: Int?
        public init(cityName: String?, revealed: Double?, stamps: Int?) {
            self.cityName = cityName
            self.revealed = revealed.map { $0.isFinite ? min(1, max(0, $0)) : 0 }
            self.stamps = stamps.map { max(0, $0) }
        }
    }

    /// `QuestNextStopSnapshot`: the next stop of a run in progress.
    public struct NextStop: Sendable, Equatable {
        public var stopName: String
        public var stopIndex: Int?
        public var stopCount: Int?
        public init(stopName: String, stopIndex: Int?, stopCount: Int?) {
            self.stopName = stopName; self.stopIndex = stopIndex; self.stopCount = stopCount
        }
    }

    public var event: Event?
    /// `QuestWidgetBoard.RoamDays.days`: local `yyyy-MM-dd` stamps of days with a finished roam walk.
    public var roamDays: [String]
    public var city: City?
    public var nextStop: NextStop?

    public init(event: Event?, roamDays: [String], city: City?, nextStop: NextStop?) {
        self.event = event; self.roamDays = roamDays; self.city = city; self.nextStop = nextStop
    }

    public static let empty = U3WidgetsGalleryBoard(event: nil, roamDays: [], city: nil, nextStop: nil)

    /// True when no widget has anything of the player's own to show (还没有开始).
    public var isEmpty: Bool {
        event == nil && roamDays.isEmpty && city?.revealed == nil && city?.stamps == nil && nextStop == nil
    }
}

/// Live source for the page; the app registers one with `CheinData.register(U3WidgetsGalleryData.self, …)`.
@MainActor
public protocol U3WidgetsGalleryData: AnyObject {
    /// False for a guest: the page shows the signed-out state.
    var u3WidgetsGalleryIsSignedIn: Bool { get }
    /// The App Group sections the widgets read (no network).
    func u3WidgetsGalleryBoard() -> U3WidgetsGalleryBoard
}

// MARK: - Same arithmetic as the widget extension

enum U3WidgetsGalleryDays {
    static func stamp(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// `QuestWidgetBoard.RoamDays.streak(now:)`: consecutive days up to today; a streak that ended yesterday still counts.
    static func streak(_ days: [String], now: Date, calendar: Calendar = .current) -> Int {
        let set = Set(days)
        var day = calendar.startOfDay(for: now)
        if !set.contains(stamp(day, calendar: calendar)) {
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: day) else { return 0 }
            day = yesterday
        }
        var count = 0
        while set.contains(stamp(day, calendar: calendar)) {
            count += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return count
    }

    /// The current week, Monday first, as walked flags (the seven dots of the small size). Days after today are false.
    static func week(_ days: [String], now: Date, calendar: Calendar = .current) -> [Bool] {
        var monday = calendar
        monday.firstWeekday = 2
        guard let start = monday.dateInterval(of: .weekOfYear, for: now)?.start else { return Array(repeating: false, count: 7) }
        let set = Set(days)
        return (0..<7).map { offset in
            guard let day = calendar.date(byAdding: .day, value: offset, to: start) else { return false }
            return set.contains(stamp(day, calendar: calendar))
        }
    }

    /// Walked flags for the `count` days ending today, oldest first (the 12-week grid of the medium size).
    static func walked(_ days: [String], last count: Int, now: Date, calendar: Calendar = .current) -> [Bool] {
        let set = Set(days)
        let today = calendar.startOfDay(for: now)
        return (0..<max(0, count)).reversed().map { offset in
            guard let day = calendar.date(byAdding: .day, value: -offset, to: today) else { return false }
            return set.contains(stamp(day, calendar: calendar))
        }
    }
}

// MARK: - Samples (#Preview, CheinHost and Debug builds without a live session only)

enum U3WidgetsGalleryFixture {
    /// 9:41 on 12月19日 周六, the drawing's lock-screen date.
    static var now: Date {
        var c = DateComponents()
        c.year = 2026; c.month = 12; c.day = 19; c.hour = 9; c.minute = 41
        return Calendar.current.date(from: c) ?? Date()
    }

    static func board(now: Date) -> U3WidgetsGalleryBoard {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        // 连续探索 5 天: Monday to Friday walked, today (Saturday) not yet — the drawing's ●●●●●○○ — plus a few older
        // walks for the medium grid.
        let recent = (1...5).compactMap { calendar.date(byAdding: .day, value: -$0, to: today) }
        let older = [9, 12, 16, 17, 23, 30, 31, 38, 44, 45, 52, 60, 66, 73, 80].compactMap { calendar.date(byAdding: .day, value: -$0, to: today) }
        return U3WidgetsGalleryBoard(
            event: .init(title: "外滩夜行", startsAt: now.addingTimeInterval((9 * 60 + 49) * 60 + 12), place: "老码头",
                         picture: "club_apply_hero.jpg"),
            roamDays: (recent + older).map { U3WidgetsGalleryDays.stamp($0, calendar: calendar) },
            city: .init(cityName: "上海", revealed: 0.174, stamps: 18),
            nextStop: .init(stopName: "老码头", stopIndex: 3, stopCount: 6)
        )
    }
}
