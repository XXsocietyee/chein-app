import CheinRoute
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

// studio2-site · 去现场看过: the rules, ported from `P.s2site` in proto/pages/studio2/zz-studio2-site.js.
// Pure values and functions only: no UI, no files, no clock of its own.

/// One weekday's opening hours in minutes after that day's midnight. `close` may pass 24:00 (1440) when the place
/// stays open past midnight; a break, when there is one, lies inside open…close.
struct Studio2SiteDay: Codable, Equatable, Sendable {
    var open: Int
    var close: Int
    var breakStart: Int?
    var breakEnd: Int?

    /// The latest closing time the page offers: 次日 6:00.
    static let latestClose = 30 * 60

    init(open: Int, close: Int, breakStart: Int? = nil, breakEnd: Int? = nil) {
        self.open = open
        self.close = close
        self.breakStart = breakStart
        self.breakEnd = breakEnd
    }

    var hasBreak: Bool { breakStart != nil && breakEnd != nil }

    /// The open stretches of this day; a broken or reversed break is ignored rather than trusted.
    var segments: [ClosedRange<Int>] {
        guard close > open else { return [] }
        if let start = breakStart, let end = breakEnd, open < start, start < end, end < close {
            return [open...(start - 1), end...(close - 1)]
        }
        return [open...(close - 1)]
    }
}

enum Studio2SiteWheelchair: String, Codable, CaseIterable, Sendable {
    case level, oneStep, steps, unknown

    func label(english: Bool) -> String {
        switch self {
        case .level: english ? "Accessible" : "可通行"
        case .oneStep: english ? "One step" : "一级台阶"
        case .steps: english ? "Not accessible" : "无法通行"
        case .unknown: english ? "Unknown" : "未知"
        }
    }
}

/// The opening hours page of one place. `days` is Monday first and always seven long; nil = closed all day.
/// Only the weekdays in `filled` were entered by the author: the others are unknown, never open or closed.
struct Studio2SiteHours: Codable, Equatable, Sendable {
    var days: [Studio2SiteDay?]
    /// Weekdays (0 = Monday) the author set.
    var filled: Set<Int> = []
    /// When the player arrives, in minutes after midnight (may pass 1440 = after midnight of that night).
    var arrive: Int
    /// 非营业时间到访 (where to go when it is closed): optional.
    var rainPlace: String
    var standAt: String
    var wheelchair: Studio2SiteWheelchair?

    /// Nothing entered yet: every weekday unknown.
    static let fresh = Studio2SiteHours(
        days: Array(repeating: nil, count: 7), filled: [],
        arrive: 15 * 60 + 20, rainPlace: "", standAt: "", wheelchair: nil)

    var closedDays: [Int] { Studio2SiteLogic.closedDays(week, at: arrive, filled: filled) }

    func title(english: Bool = false) -> String {
        Studio2SiteLogic.hoursTitle(week, at: arrive, filled: filled, english: english)
    }

    /// Seven days, whatever was stored.
    var week: [Studio2SiteDay?] {
        Array((days + Array(repeating: nil, count: 7)).prefix(7))
    }
}

/// The questions at the door, in the order they are asked.
enum Studio2SiteQuestion: String, Codable, CodingKeyRepresentable, CaseIterable, Sendable {
    case crowd
    case sign
    case wheelchair

    func text(english: Bool) -> (ask: String, yes: String, no: String, short: String) {
        switch self {
        case .crowd:
            english ? ("Room for four?", "Fits", "Doesn't fit", "Room for four")
                : ("可容纳四人？", "可容纳", "不可容纳", "容纳四人")
        case .sign:
            english ? ("Opening hours posted?", "Posted", "Not marked", "Hours posted")
                : ("有营业时间标识？", "有标识", "未标注", "营业时间标识")
        case .wheelchair:
            english ? ("Wheelchair accessible?", "Accessible", "Not accessible", "Wheelchair access")
                : ("轮椅可通行？", "可通行", "不可通行", "轮椅通行")
        }
    }
}

/// One visit to one place of one chapter, kept on this phone only.
/// Older files may hold answers this page no longer asks (an on-site question's visibility) and an `answerGone`
/// flag: both still read, and both are ignored.
struct Studio2SiteCheck: Codable, Equatable, Sendable {
    var chapterID: String
    /// The place as it was when checked (`Studio2SiteLogic.placeKey`). A different place voids the check.
    var placeKey: String
    var checkedAt: Date
    /// File name of the cleaned photo inside the draft's own folder.
    var photoFile: String?
    var answers: [Studio2SiteQuestion: Bool]

    init(chapterID: String, placeKey: String, checkedAt: Date, photoFile: String?, answers: [Studio2SiteQuestion: Bool]) {
        self.chapterID = chapterID
        self.placeKey = placeKey
        self.checkedAt = checkedAt
        self.photoFile = photoFile
        self.answers = answers
    }

    private enum CodingKeys: String, CodingKey {
        case chapterID, placeKey, checkedAt, photoFile, answers
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        chapterID = try container.decode(String.self, forKey: .chapterID)
        placeKey = try container.decode(String.self, forKey: .placeKey)
        checkedAt = try container.decode(Date.self, forKey: .checkedAt)
        photoFile = try container.decodeIfPresent(String.self, forKey: .photoFile)
        // Unknown answer keys (an older question) are skipped instead of failing the whole file.
        let raw = try container.decodeIfPresent([String: Bool].self, forKey: .answers) ?? [:]
        answers = Dictionary(uniqueKeysWithValues: raw.compactMap { key, value in
            Studio2SiteQuestion(rawValue: key).map { ($0, value) }
        })
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(chapterID, forKey: .chapterID)
        try container.encode(placeKey, forKey: .placeKey)
        try container.encode(checkedAt, forKey: .checkedAt)
        try container.encodeIfPresent(photoFile, forKey: .photoFile)
        try container.encode(Dictionary(uniqueKeysWithValues: answers.map { ($0.key.rawValue, $0.value) }), forKey: .answers)
    }
}

/// A chapter that has a place, with its 1-based number in the story.
struct Studio2SiteDoor: Identifiable, Equatable {
    let number: Int
    let chapter: Studio2Chapter
    var id: String { chapter.id }
}

/// What one door shows.
enum Studio2SiteStatus: Equatable, Sendable {
    /// Colour photo: checked, valid until the date.
    case checked(until: Date)
    /// Black and white: the photo is older than 30 days.
    case expired
    /// Empty frame: never visited, or the place changed since.
    case never

    var counts: Bool {
        if case .checked = self { return true }
        return false
    }
}

enum Studio2SiteLogic {
    static let validDays = 30

    /// A place as a key: name and coordinates (to about a metre). Radius and address do not move the door.
    static func placeKey(_ place: Studio2Place) -> String {
        [place.name, String(format: "%.5f", place.latitude), String(format: "%.5f", place.longitude)].joined(separator: "|")
    }

    /// 30 calendar days later at the same wall-clock time: a daylight-saving change in between moves nothing.
    static func expiry(of checkedAt: Date, calendar: Calendar = .current) -> Date {
        calendar.date(byAdding: .day, value: validDays, to: checkedAt) ?? checkedAt.addingTimeInterval(Double(validDays) * 86_400)
    }

    static func status(of chapter: Studio2Chapter, check: Studio2SiteCheck?, now: Date, calendar: Calendar = .current) -> Studio2SiteStatus {
        guard let place = chapter.place, let check, check.chapterID == chapter.id, check.placeKey == placeKey(place) else {
            return .never
        }
        let until = expiry(of: check.checkedAt, calendar: calendar)
        return now < until ? .checked(until: until) : .expired
    }

    /// The same three questions at every door.
    static func questions(for chapter: Studio2Chapter) -> [Studio2SiteQuestion] {
        Studio2SiteQuestion.allCases
    }

    /// The chapters that have a place, with their 1-based numbers in the story.
    static func doors(_ draft: Studio2Draft) -> [Studio2SiteDoor] {
        draft.chapters.enumerated().compactMap { index, chapter in
            chapter.place == nil ? nil : Studio2SiteDoor(number: index + 1, chapter: chapter)
        }
    }

    /// 1月21日 / Jan 21.
    static func dateText(_ date: Date, english: Bool, calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.month, .day], from: date)
        let month = parts.month ?? 1, day = parts.day ?? 1
        guard english else { return "\(month)月\(day)日" }
        let names = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        return "\(names[max(0, min(11, month - 1))]) \(day)"
    }

    /// 1月21日前 / Jan 21.
    static func untilText(_ date: Date, english: Bool, calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.month, .day], from: date)
        let month = parts.month ?? 1, day = parts.day ?? 1
        guard english else { return "\(month)月\(day)日前" }
        let names = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        return "\(names[max(0, min(11, month - 1))]) \(day)"
    }

    static func missing(_ draft: Studio2Draft, checks: [String: Studio2SiteCheck], now: Date, calendar: Calendar = .current) -> Int {
        doors(draft).filter { !status(of: $0.chapter, check: checks[$0.chapter.id], now: now, calendar: calendar).counts }.count
    }

    // MARK: opening hours

    /// Open at `minute` on weekday `index` (0 = Monday)? The night before counts when it ran past midnight.
    static func isOpen(_ days: [Studio2SiteDay?], weekday index: Int, at minute: Int) -> Bool {
        let week = Array((days + Array(repeating: nil, count: 7)).prefix(7))
        if let day = week[index], day.segments.contains(where: { $0.contains(minute) }) { return true }
        if let night = week[(index + 6) % 7], night.segments.contains(where: { $0.contains(minute + 1440) }) { return true }
        return false
    }

    static let everyDay: Set<Int> = Set(0..<7)

    /// The entered weekdays (0 = Monday) that are closed when the player arrives. Unknown days are never listed.
    static func closedDays(_ days: [Studio2SiteDay?], at minute: Int, filled: Set<Int> = everyDay) -> [Int] {
        (0..<7).filter { filled.contains($0) && !isOpen(days, weekday: $0, at: minute) }
    }

    /// The entered weekdays that are open when the player arrives.
    static func openDays(_ days: [Studio2SiteDay?], at minute: Int, filled: Set<Int> = everyDay) -> [Int] {
        (0..<7).filter { filled.contains($0) && isOpen(days, weekday: $0, at: minute) }
    }

    static let weekdayZH = ["一", "二", "三", "四", "五", "六", "日"]
    static let weekdayEN = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]

    /// 周一未营业 / 仅周六营业 / 全周未营业 / 每天营业 / 未填写营业时间.
    /// Unknown weekdays are never called open or closed: "every day" and "only" need all seven entered.
    static func hoursTitle(_ days: [Studio2SiteDay?], at minute: Int, filled: Set<Int> = everyDay, english: Bool = false) -> String {
        let known = filled.intersection(everyDay)
        if known.isEmpty { return english ? "Hours not set" : "未填写营业时间" }
        let closed = closedDays(days, at: minute, filled: known)
        let open = openDays(days, at: minute, filled: known)
        let complete = known.count == 7
        func list(_ days: [Int]) -> String {
            english ? days.map { weekdayEN[$0] }.joined(separator: ", ") : days.map { weekdayZH[$0] }.joined(separator: "、")
        }
        if open.isEmpty && complete { return english ? "Closed all week" : "全周未营业" }
        if closed.isEmpty && complete { return english ? "Open daily" : "每天营业" }
        if closed.isEmpty { return english ? "Open " + list(open) : "周" + list(open) + "营业" }
        if closed.count > 3 && complete && !open.isEmpty {
            return english ? "Open " + list(open) + " only" : "仅周" + list(open) + "营业"
        }
        return english ? "Closed " + list(closed) : "周" + list(closed) + "未营业"
    }

    /// 15:20, or 次日 1:00 past midnight.
    static func clock(_ minute: Int, english: Bool = false) -> String {
        let m = ((minute % 1440) + 1440) % 1440
        let text = "\(m / 60):" + String(format: "%02d", m % 60)
        guard minute >= 1440 else { return text }
        return english ? text + " (next day)" : "次日 " + text
    }

    /// The range the arrival line may move in: 8:00 to the latest closing time shown (at least 23:00).
    static func axis(_ days: [Studio2SiteDay?]) -> ClosedRange<Int> {
        let latest = days.compactMap { $0?.close }.max() ?? 0
        return (8 * 60)...min(max(23 * 60, latest), Studio2SiteDay.latestClose)
    }

    /// The arrival time on a 10-minute step, kept 20 minutes inside the axis like the HTML line.
    static func snappedArrival(_ minute: Int, axis: ClosedRange<Int>) -> Int {
        let step = Int((Double(minute) / 10).rounded()) * 10
        return min(max(step, axis.lowerBound + 20), axis.upperBound - 20)
    }

    /// Short and plain for VoiceOver and the weekday buttons: 10:00 到 22:00，14:00 到 17:00 休息 / 不开门.
    static func dayText(_ day: Studio2SiteDay?, english: Bool = false) -> String {
        guard let day else { return english ? "Closed" : "不营业" }
        var text = english ? "\(clock(day.open, english: true)) to \(clock(day.close, english: true))"
            : "\(clock(day.open)) 至 \(clock(day.close))"
        if day.hasBreak, let start = day.breakStart, let end = day.breakEnd {
            text += english ? ", break \(clock(start, english: true)) to \(clock(end, english: true))"
                : "，\(clock(start)) 至 \(clock(end)) 休息"
        }
        return text
    }
}

/// The photo at the door: drawn again into a fresh bitmap, so no EXIF, GPS, maker or device data survives,
/// then written as a plain JPEG. Same approach as `OnbStampRender` (L01Frame), which this module cannot import.
enum Studio2SitePhoto {
    /// Longest edge kept on the phone.
    static let maxEdge = 1600

    /// Decodes any image the camera or Photos hands over (EXIF orientation applied), then cleans it.
    static func clean(data: Data, maxEdge: Int = Studio2SitePhoto.maxEdge) -> Data? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxEdge,
            kCGImageSourceShouldCacheImmediately: true,
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return clean(image, maxEdge: maxEdge)
    }

    /// Redraws `image` (already upright) at most `maxEdge` pixels long and encodes it without a metadata dictionary.
    static func clean(_ image: CGImage, maxEdge: Int = Studio2SitePhoto.maxEdge) -> Data? {
        let longest = max(image.width, image.height)
        guard longest > 0 else { return nil }
        let scale = min(1, Double(maxEdge) / Double(longest))
        let width = max(1, Int((Double(image.width) * scale).rounded()))
        let height = max(1, Int((Double(image.height) * scale).rounded()))
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        guard let fresh = context.makeImage() else { return nil }
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data as CFMutableData, UTType.jpeg.identifier as CFString, 1, nil) else {
            return nil
        }
        let options: [CFString: Any] = [kCGImageDestinationLossyCompressionQuality: 0.86]
        CGImageDestinationAddImage(destination, fresh, options as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return data as Data
    }
}
