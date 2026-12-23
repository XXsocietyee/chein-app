import CheinDesign
import CheinRoute
import CoreGraphics
import Foundation

// MARK: - 小组件 (widgets-gallery) · data · u3 12-22
//
// The values the shipping widgets show (LiveActivityWidget/QuestBoardWidgets.swift, QuestNextStopWidget.swift), as plain
// values: CheinUI cannot import Core. The app reads them from the App Group sections the widgets read
// (`QuestWidgetStore`, Core/QuestWidgetBoard.swift) in App/CheinDataL01FrameLive.swift. Read only.
// No value, or signed out: each preview shows its widget's own empty text, never a made-up number.

/// One account's widget values. Every part is optional, like the stored sections: a part the app never wrote is nil.
public struct U3WidgetValues: Equatable, Sendable {
    /// `QuestNextStopSnapshot`: the play run's next stop, while it is younger than its lifetime.
    public struct NextStop: Equatable, Sendable {
        public enum Mode: String, Equatable, Sendable { case orientation, explore }
        public var title: String?
        public var stopName: String
        public var stopIndex: Int?
        public var stopCount: Int?
        public var mode: Mode?
        public init(title: String?, stopName: String, stopIndex: Int?, stopCount: Int?, mode: Mode?) {
            self.title = title; self.stopName = stopName; self.stopIndex = stopIndex; self.stopCount = stopCount
            self.mode = mode
        }
    }

    /// `QuestWidgetBoard.Event`: the next activity ticket, until three hours after its start.
    public struct Event: Equatable, Sendable {
        public var title: String
        public var startsAt: Date
        public var place: String?
        public init(title: String, startsAt: Date, place: String?) {
            self.title = title; self.startsAt = startsAt; self.place = place
        }
    }

    /// `QuestWidgetBoard.CityProgress`: lit share (0...1) and passport stamps; either may be unknown.
    public struct City: Equatable, Sendable {
        public var cityName: String?
        public var revealed: Double?
        public var stamps: Int?
        public init(cityName: String?, revealed: Double?, stamps: Int?) {
            self.cityName = cityName
            self.revealed = revealed.map { $0.isFinite ? min(1, max(0, $0)) : 0 }
            self.stamps = stamps.map { max(0, $0) }
        }
    }

    /// `QuestWidgetBoard.Community`: IM unread total and this week's posts of the last opened club.
    public struct Community: Equatable, Sendable {
        public var unread: Int?
        public var clubName: String?
        public var clubNewPosts: Int?
        public init(unread: Int?, clubName: String?, clubNewPosts: Int?) {
            self.unread = unread.map { max(0, $0) }; self.clubName = clubName
            self.clubNewPosts = clubNewPosts.map { max(0, $0) }
        }
    }

    public var nextStop: NextStop?
    public var event: Event?
    /// `QuestWidgetBoard.RoamDays.days`: local `yyyy-MM-dd` stamps of the days with a finished walk.
    public var roamDays: [String]
    public var city: City?
    public var community: Community?

    public init(nextStop: NextStop? = nil, event: Event? = nil, roamDays: [String] = [], city: City? = nil,
                community: Community? = nil) {
        self.nextStop = nextStop; self.event = event; self.roamDays = roamDays; self.city = city
        self.community = community
    }

    /// Nothing stored: every preview shows its widget's empty face.
    public static let empty = U3WidgetValues()
}

/// Live widget values. Registered by the app (`CheinData.register(U3WidgetsGalleryData.self, …)`).
@MainActor
public protocol U3WidgetsGalleryData: AnyObject {
    /// The values the widgets would show at `now`; nil when no one is signed in.
    func u3WidgetValues(now: Date) -> U3WidgetValues?
}

// MARK: - What the page lists

/// The page's sections, in order. 控制中心 only where the controls ship (iOS 18 and later).
enum U3WidgetSection: String, CaseIterable, Identifiable {
    case home, lockScreen, controlCenter

    var id: String { rawValue }

    var title: CheinCopy {
        switch self {
        case .home: CheinCopy(zh: "主屏幕", en: "Home Screen")
        case .lockScreen: CheinCopy(zh: "锁定屏幕", en: "Lock Screen")
        case .controlCenter: CheinCopy(zh: "控制中心", en: "Control Center")
        }
    }

    static func listed(controlsShip: Bool) -> [U3WidgetSection] {
        controlsShip ? [.home, .lockScreen, .controlCenter] : [.home, .lockScreen]
    }
}

/// The widget (or control) a preview shows, with the name iOS gives it in its own gallery
/// (`configurationDisplayName` / `displayName`, LiveActivityWidget/Localizable.xcstrings).
enum U3ShippingWidget: String, CaseIterable {
    case cityProgress, roamStreak, nextEvent, nextStop, community
    case startRoam, tickets

    var name: CheinCopy {
        switch self {
        case .cityProgress: CheinCopy(zh: "城市进度", en: "City Progress")
        case .roamStreak: CheinCopy(zh: "漫游打卡", en: "Roam Streak")
        case .nextEvent: CheinCopy(zh: "下一场活动", en: "Next Activity")
        case .nextStop: CheinCopy(zh: "下一站", en: "Next Stop")
        case .community: CheinCopy(zh: "消息与俱乐部", en: "Messages & Club")
        case .startRoam: CheinCopy(zh: "开始漫游", en: "Start Roaming")
        case .tickets: CheinCopy(zh: "我的票", en: "My Tickets")
        }
    }
}

/// One preview on the page: a widget in one of the sizes it ships in.
enum U3WidgetPreview: String, CaseIterable, Identifiable {
    // 主屏幕: two small, the medium, two small.
    case citySmall, streakSmall, eventMedium, nextStopSmall, communitySmall
    // 锁定屏幕: the inline line, two circles and one rectangle (the four slots of one row).
    case eventInline, cityCircle, streakCircle, nextStopRectangle
    // 控制中心 (iOS 18 and later).
    case startRoamControl, ticketsControl

    var id: String { rawValue }

    var widget: U3ShippingWidget {
        switch self {
        case .citySmall, .cityCircle: .cityProgress
        case .streakSmall, .streakCircle: .roamStreak
        case .eventMedium, .eventInline: .nextEvent
        case .nextStopSmall, .nextStopRectangle: .nextStop
        case .communitySmall: .community
        case .startRoamControl: .startRoam
        case .ticketsControl: .tickets
        }
    }

    var section: U3WidgetSection {
        switch self {
        case .citySmall, .streakSmall, .eventMedium, .nextStopSmall, .communitySmall: .home
        case .eventInline, .cityCircle, .streakCircle, .nextStopRectangle: .lockScreen
        case .startRoamControl, .ticketsControl: .controlCenter
        }
    }

    /// Size at the 402 pt phone the geometry comes from (proto widgets-gallery.js); the page scales it down.
    var size: CGSize {
        switch self {
        case .citySmall, .streakSmall, .nextStopSmall, .communitySmall: CGSize(width: 170, height: 170)
        case .eventMedium: CGSize(width: 364, height: 170)
        case .cityCircle, .streakCircle: CGSize(width: 72, height: 72)
        case .nextStopRectangle: CGSize(width: 160, height: 72)
        case .eventInline: CGSize(width: 240, height: 22)
        case .startRoamControl, .ticketsControl: CGSize(width: 72, height: 72)
        }
    }

    static func listed(controlsShip: Bool) -> [U3WidgetPreview] {
        let sections = U3WidgetSection.listed(controlsShip: controlsShip)
        return allCases.filter { sections.contains($0.section) }
    }

    static func listed(in section: U3WidgetSection) -> [U3WidgetPreview] {
        allCases.filter { $0.section == section }
    }
}

enum U3WidgetGeometry {
    /// Home Screen widget corner (proto: 22).
    static let corner: CGFloat = 22
    /// Widest preview row: two small widgets and their gap, or the medium one.
    static let rowWidth: CGFloat = 364
    static let gap: CGFloat = 24
    /// Lock Screen accessories in one row.
    static let accessoryGap: CGFloat = 10
    static let lockScreen = CGSize(width: 364, height: 236)
    static let lockCorner: CGFloat = 40

    /// Scale for an available width: the phone geometry above, smaller on narrow phones, never larger.
    static func scale(available width: CGFloat) -> CGFloat {
        guard width.isFinite, width > 0 else { return 1 }
        return min(1, width / rowWidth)
    }
}

/// Small widget sizes (ui-3 12-23). A small widget is 170, 158, 155 or 148 pt square depending on the iPhone; with the
/// 16 pt margins 138, 126, 123 or 116 pt remain. Line heights are Apple's Dynamic Type table at Large (the default)
/// and xLarge: Caption 1 16 / 19, Caption 2 13 / 18, Headline and Body 22 / 24, Title 3 25 / 28, Title 2 28 / 30,
/// Large Title 41 / 43.
///
/// 漫游打卡: heading + 6 + number + 6 + grid; the grid takes what is left: 5 rows of square cells (10 pt at most) and
/// 4 gaps of 3. Cell = min(10, (box − heading − 6 − number − 6 − 12) / 5):
///
/// | box | Large: left for the grid → cell | xLarge: left for the grid → cell |
/// |---|---|---|
/// | 138 | 138 − 69 = 69 → 10 | 138 − 74 = 64 → 10 |
/// | 126 | 126 − 69 = 57 → 9 | 126 − 74 = 52 → 8 |
/// | 123 | 123 − 69 = 54 → 8.4 | 123 − 74 = 49 → 7.4 |
/// | 116 | 116 − 69 = 47 → 7 | 116 − 74 = 42 → 6 |
enum U3StreakSmallMetrics {
    enum TextSize: CaseIterable { case large, xLarge }

    /// What a small widget's content gets, largest iPhone first.
    static let boxes: [CGFloat] = [170, 158, 155, 148].map { $0 - 2 * 16 }
    static let box: CGFloat = 170 - 2 * 16
    static let weeks = 5
    /// Largest cell; the grid shrinks below it on the smaller iPhones.
    static let cell: CGFloat = 10
    static let gap: CGFloat = 3
    static let spacing: CGFloat = 6
    /// Days the VoiceOver text counts (5 weeks).
    static let span = 35

    static func captionLine(_ size: TextSize) -> CGFloat { size == .large ? 16 : 19 }
    static func largeTitleLine(_ size: TextSize) -> CGFloat { size == .large ? 41 : 43 }

    /// Heading, number and the two spacings above the grid.
    static func fixed(_ size: TextSize) -> CGFloat {
        captionLine(size) + spacing + largeTitleLine(size) + spacing
    }

    /// The square cell for an offered width and height (nil: no limit), as `U3StreakGridLayout` draws it.
    static func side(width: CGFloat?, height: CGFloat?, rows: Int, columns: Int, gap: CGFloat, maxCell: CGFloat) -> CGFloat {
        let byWidth = width.map { ($0 - CGFloat(max(0, columns - 1)) * gap) / CGFloat(max(1, columns)) } ?? maxCell
        let byHeight = height.map { ($0 - CGFloat(max(0, rows - 1)) * gap) / CGFloat(max(1, rows)) } ?? maxCell
        return max(0, min(maxCell, byWidth, byHeight))
    }

    /// The cell the small widget draws in `box` at `size`.
    static func cell(box: CGFloat, size: TextSize) -> CGFloat {
        side(width: box, height: box - fixed(size), rows: weeks, columns: 7, gap: gap, maxCell: cell)
    }

    static func height(box: CGFloat, size: TextSize) -> CGFloat {
        fixed(size) + CGFloat(weeks) * cell(box: box, size: size) + CGFloat(weeks - 1) * gap
    }
}

/// The other small widgets, in every box at Large and xLarge, from the same line heights (Large / xLarge):
/// Caption 1 16 / 19, Caption 2 13 / 18, Headline 22 / 24, Title 3 25 / 28, Title 2 28 / 30, Large Title 41 / 43;
/// the progress bar is 4 pt plus 4 pt above its value.
///
/// | Widget | Large | xLarge | Where it does not fit |
/// |---|---|---|---|
/// | 下一站, two-line name | 113 | 128 | 126, 123, 116 at xLarge → one-line name: 104 |
/// | 城市进度 ring (76 at most) | 44 + ring | 50 + ring | ring 72 (Large) / 66 (xLarge) at 116 |
/// | 城市进度 without values | 102 | 112 | fits |
/// | 城市进度 stamps only | 85 | 93 | fits |
/// | 城市护照 entry (下一站 empty) | 74 | 81 | fits |
/// | 消息与俱乐部 with heading | 112 | 123 | 116 at xLarge → counters alone: 96 |
enum U3SmallWidgetMetrics {
    typealias TextSize = U3StreakSmallMetrics.TextSize

    static let smallest: CGFloat = 148 - 2 * 16

    private static func caption(_ size: TextSize) -> CGFloat { size == .large ? 16 : 19 }
    private static func caption2(_ size: TextSize) -> CGFloat { size == .large ? 13 : 18 }
    private static func headline(_ size: TextSize) -> CGFloat { size == .large ? 22 : 24 }
    private static func title3(_ size: TextSize) -> CGFloat { size == .large ? 25 : 28 }
    private static func title2(_ size: TextSize) -> CGFloat { size == .large ? 28 : 30 }
    private static func largeTitle(_ size: TextSize) -> CGFloat { size == .large ? 41 : 43 }

    /// 城市进度 with a lit share: heading + 6 + ring + 6 + 已点亮; the ring takes what is left, 76 at most.
    static func cityRing(box: CGFloat, size: TextSize = .large) -> CGFloat {
        min(76, box - (caption(size) + 6 + 6 + caption(size)))
    }
    /// The passport entry: glyph (title 2) + 4 + 城市护照 + 4 + 打开集邮册 (one line each).
    static func passport(_ size: TextSize) -> CGFloat { title2(size) + 4 + headline(size) + 4 + caption(size) }
    /// 城市进度 without values: heading + 6 + 6 + the passport entry.
    static func cityPassport(_ size: TextSize) -> CGFloat { caption(size) + 6 + 6 + passport(size) }
    /// 城市进度 with stamps only: heading + 6 + 6 + number + 枚印章.
    static func cityStamps(_ size: TextSize) -> CGFloat { caption(size) + 6 + 6 + largeTitle(size) + caption(size) }
    /// 下一站 with a stop: title + 4 + 下一站 + 4 + name × lines + 4 + 4 + progress (bar 4 + 4 + value).
    static func nextStop(_ size: TextSize, nameLines: Int) -> CGFloat {
        caption(size) + 4 + caption2(size) + 4 + CGFloat(nameLines) * headline(size) + 4 + 4
            + (4 + 4 + caption(size))
    }
    /// The name lines `ViewThatFits` keeps in `box`: two where they fit, else one.
    static func nextStopLines(box: CGFloat, size: TextSize) -> Int {
        nextStop(size, nameLines: 2) <= box ? 2 : 1
    }
    /// One counter tile: glyph (title 3) + 2 + 2 + number + 2 + caption.
    static func communityTile(_ size: TextSize) -> CGFloat { title3(size) + 2 + 2 + largeTitle(size) + 2 + caption(size) }
    /// 消息与俱乐部: heading + 8 + tiles, or the tiles alone.
    static func community(_ size: TextSize, heading: Bool) -> CGFloat {
        (heading ? caption(size) + 8 : 0) + communityTile(size)
    }
    static func communityShowsHeading(box: CGFloat, size: TextSize) -> Bool {
        community(size, heading: true) <= box
    }
}

// MARK: - The widgets' own rules, as plain functions (mirrors of LiveActivityWidget code; tested)

enum U3WidgetRules {
    /// `QuestEventProvider.countdownWindow`.
    static let countdownWindow: TimeInterval = 24 * 60 * 60
    /// `QuestWidgetBoard.Event.afterStart`.
    static let afterStart: TimeInterval = 3 * 60 * 60

    /// `QuestBoardCount.text`: `99+` cap.
    static func count(_ value: Int) -> String { value > 99 ? "99+" : String(value) }

    /// `QuestCityText.percent`: whole percent.
    static func percent(_ value: Double) -> String {
        value.formatted(.percent.precision(.fractionLength(0)))
    }

    /// `QuestLiveActivityText.fraction`: `2/5`, or an em dash when either side is unknown.
    static func fraction(_ done: Int?, _ total: Int?) -> String {
        guard let done, let total, total > 0 else { return "—" }
        return "\(min(done, total))/\(total)"
    }

    /// `QuestLiveActivityText.progress`: 0...1, nil unless both sides are known.
    static func progress(_ done: Int?, _ total: Int?) -> Double? {
        guard let done, let total, total > 0 else { return nil }
        return Double(min(max(done, 0), total)) / Double(total)
    }

    /// The event the widget still shows at `now` (`QuestEventProvider.current`).
    static func event(_ event: U3WidgetValues.Event?, now: Date) -> U3WidgetValues.Event? {
        guard let event, event.startsAt.addingTimeInterval(afterStart) > now else { return nil }
        return event
    }

    enum EventWhen: Equatable { case started, countdown, date }

    /// `QuestEventWhen`: 进行中 once started, a countdown inside the window, the start date further out.
    static func when(_ event: U3WidgetValues.Event, now: Date) -> EventWhen {
        if event.startsAt <= now { return .started }
        return event.startsAt.timeIntervalSince(now) <= countdownWindow ? .countdown : .date
    }

    /// The countdown as the system timer draws it (`h:mm:ss`, `m:ss` under an hour), for a still picture.
    static func countdown(from now: Date, to start: Date) -> String {
        let seconds = max(0, Int(start.timeIntervalSince(now).rounded(.down)))
        let h = seconds / 3600, m = (seconds % 3600) / 60, s = seconds % 60
        func two(_ value: Int) -> String { value < 10 ? "0\(value)" : "\(value)" }
        return h > 0 ? "\(h):\(two(m)):\(two(s))" : "\(m):\(two(s))"
    }

    /// `QuestWidgetBoard.RoamDays.stamp`.
    static func stamp(_ date: Date, calendar: Calendar) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// `RoamDays.streak`: consecutive days up to today; a streak that ended yesterday counts until today ends.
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

    /// The small streak grid (`QuestStreakSmall`, ui-3 12-23): one row per week, oldest first; one column per day,
    /// Monday first. Today is in the last row; cells after today stay empty.
    static func streakRows(now: Date, weeks: Int, calendar base: Calendar = .current) -> [[Date]] {
        var calendar = base
        calendar.firstWeekday = 2
        let today = calendar.startOfDay(for: now)
        let weekday = (calendar.component(.weekday, from: today) - calendar.firstWeekday + 7) % 7
        let thisWeek = calendar.date(byAdding: .day, value: -weekday, to: today) ?? today
        let first = calendar.date(byAdding: .day, value: -7 * (max(1, weeks) - 1), to: thisWeek) ?? thisWeek
        return (0..<max(0, weeks)).map { week in
            (0..<7).map { day in calendar.date(byAdding: .day, value: week * 7 + day, to: first) ?? first }
        }
    }

    /// `RoamDays.walkedCount`: walked days inside the last `span` days, today included.
    static func walked(_ days: [String], last span: Int, now: Date, calendar: Calendar = .current) -> Int {
        let set = Set(days)
        let today = calendar.startOfDay(for: now)
        return (0..<max(0, span)).reduce(0) { total, offset in
            guard let day = calendar.date(byAdding: .day, value: -offset, to: today) else { return total }
            return total + (set.contains(stamp(day, calendar: calendar)) ? 1 : 0)
        }
    }
}

// MARK: - Texts the widgets show (LiveActivityWidget/Localizable.xcstrings, same words)

enum U3WidgetCopy {
    static let pageTitle = CheinCopy(zh: "小组件", en: "Widgets")
    static let add = CheinCopy(zh: "添加小组件", en: "Add a widget")

    static let passportTitle = CheinCopy(zh: "城市护照", en: "City Passport")
    static let passportSubtitle = CheinCopy(zh: "打开集邮册", en: "Open your stamp album")
    static let cityHeading = CheinCopy(zh: "我的城市", en: "My city")
    static let cityRevealed = CheinCopy(zh: "已点亮", en: "Revealed")
    static let cityStamps = CheinCopy(zh: "枚印章", en: "Stamps")
    static func cityStampsLine(_ count: Int) -> CheinCopy {
        CheinCopy(zh: "\(count) 枚护照印章", en: "\(count) passport stamps")
    }

    static let streakHeading = CheinCopy(zh: "连续漫游", en: "Roam streak")
    static let streakDays = CheinCopy(zh: "天连续", en: "days in a row")
    /// `widget.streak.a11y`: what VoiceOver reads, the walked days included.
    static func streakA11y(_ streak: Int, _ walked: Int, _ span: Int) -> CheinCopy {
        CheinCopy(zh: "连续漫游 \(streak) 天，近 \(span) 天漫游 \(walked) 天",
                  en: "Roam streak \(streak) days. Walked \(walked) of the last \(span) days.")
    }

    static let eventHeading = CheinCopy(zh: "下一场活动", en: "Next activity")
    static let eventStartsIn = CheinCopy(zh: "距开始", en: "Starts in")
    static let eventStarted = CheinCopy(zh: "进行中", en: "Started")
    static let eventJoin = CheinCopy(zh: "加入", en: "Join")
    static let eventEmpty = CheinCopy(zh: "暂无即将开始的活动", en: "No upcoming activity")
    static let eventBrowse = CheinCopy(zh: "查看我的活动", en: "Open my activities")

    static let nextStopLabel = CheinCopy(zh: "下一站", en: "Next stop")
    static func playTitle(_ mode: U3WidgetValues.NextStop.Mode?) -> CheinCopy {
        switch mode {
        case .orientation: CheinCopy(zh: "城市定向", en: "City orienteering")
        case .explore: CheinCopy(zh: "自由探索", en: "Free exploration")
        case nil: CheinCopy(zh: "游戏中", en: "Play")
        }
    }

    static let communityHeading = CheinCopy(zh: "社区", en: "Community")
    static let communityUnread = CheinCopy(zh: "未读消息", en: "Unread")
    static let communityPosts = CheinCopy(zh: "本周动态", en: "This week")
}

/// What VoiceOver reads for each preview, and the face the preview shows: the widget's value, or its own empty text.
enum U3WidgetFace {
    /// The widget's main text for `values` at `now`: its value when it has one, else its empty text.
    static func text(_ preview: U3WidgetPreview, values: U3WidgetValues, now: Date, lang: CheinLang) -> String {
        switch preview {
        case .citySmall, .cityCircle:
            if let revealed = values.city?.revealed {
                return "\(U3WidgetCopy.cityRevealed.text(lang)) \(U3WidgetRules.percent(revealed))"
            }
            if preview == .citySmall, let stamps = values.city?.stamps {
                return U3WidgetCopy.cityStampsLine(stamps).text(lang)
            }
            return U3WidgetCopy.passportTitle.text(lang)
        case .streakSmall, .streakCircle:
            let streak = U3WidgetRules.streak(values.roamDays, now: now)
            let span = preview == .streakSmall ? U3StreakSmallMetrics.span : 7
            let walked = U3WidgetRules.walked(values.roamDays, last: span, now: now)
            return U3WidgetCopy.streakA11y(streak, walked, span).text(lang)
        case .eventMedium, .eventInline:
            guard let event = U3WidgetRules.event(values.event, now: now) else {
                return U3WidgetCopy.eventEmpty.text(lang)
            }
            return event.title
        case .nextStopSmall, .nextStopRectangle:
            guard let stop = values.nextStop else { return U3WidgetCopy.passportTitle.text(lang) }
            return "\(U3WidgetCopy.nextStopLabel.text(lang)) \(stop.stopName)"
        case .communitySmall:
            let unread = values.community?.unread ?? 0
            let posts = values.community?.clubNewPosts ?? 0
            return "\(U3WidgetCopy.communityUnread.text(lang)) \(U3WidgetRules.count(unread)), "
                + "\(U3WidgetCopy.communityPosts.text(lang)) \(U3WidgetRules.count(posts))"
        case .startRoamControl, .ticketsControl:
            return preview.widget.name.text(lang)
        }
    }

    /// True when the preview shows a stored value, false when it shows the widget's empty face.
    static func hasValue(_ preview: U3WidgetPreview, values: U3WidgetValues, now: Date) -> Bool {
        switch preview {
        case .citySmall: values.city?.revealed != nil || values.city?.stamps != nil
        case .cityCircle: values.city?.revealed != nil
        case .streakSmall, .streakCircle: U3WidgetRules.walked(values.roamDays, last: 84, now: now) > 0
        case .eventMedium, .eventInline: U3WidgetRules.event(values.event, now: now) != nil
        case .nextStopSmall, .nextStopRectangle: values.nextStop != nil
        case .communitySmall: values.community?.unread != nil || values.community?.clubNewPosts != nil
        case .startRoamControl, .ticketsControl: false
        }
    }
}

// MARK: - Where the values come from

@MainActor
enum U3WidgetsGallerySource {
    /// The page's values: the live provider's, else (Debug previews only) the picture state's samples, else none.
    static func values(state: String, now: Date) -> U3WidgetValues {
        values(live: CheinData.resolve(U3WidgetsGalleryData.self), samplesAllowed: CheinData.samplesAllowed,
               state: state, now: now)
    }

    /// The same choice without the registry (tests).
    static func values(live: U3WidgetsGalleryData?, samplesAllowed: Bool, state: String, now: Date) -> U3WidgetValues {
        if let live {
            return live.u3WidgetValues(now: now) ?? .empty
        }
        #if DEBUG
        if samplesAllowed, state != "empty" { return U3WidgetsGallerySample.values(now: now) }
        #endif
        return .empty
    }
}

#if DEBUG
/// Picture-state values (`widgets-gallery@normal`). Debug builds only; Release shows live values or the empty faces.
enum U3WidgetsGallerySample {
    static func values(now: Date, calendar: Calendar = .current) -> U3WidgetValues {
        let today = calendar.startOfDay(for: now)
        let walked = [0, 1, 2, 3, 4, 7, 8, 10, 13, 14, 15, 21, 22, 28].compactMap { offset in
            calendar.date(byAdding: .day, value: -offset, to: today).map { U3WidgetRules.stamp($0, calendar: calendar) }
        }
        return U3WidgetValues(
            nextStop: .init(title: nil, stopName: "老码头", stopIndex: 3, stopCount: 6, mode: .orientation),
            event: .init(title: "周五夜行", startsAt: now.addingTimeInterval((3 * 60 + 51) * 60), place: "外滩"),
            roamDays: walked,
            city: .init(cityName: "上海", revealed: 0.17, stamps: 18),
            community: .init(unread: 3, clubName: "外滩夜行俱乐部", clubNewPosts: 5)
        )
    }
}
#endif
