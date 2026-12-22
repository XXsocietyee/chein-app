import CheinAssets
import CheinDesign
import SwiftUI

// MARK: - 小组件 (widgets-gallery) · device drawings
//
// The three screens are pictures of an iPhone: they are drawn at the hand-off drawing's 320-pt scale and enlarged
// once by `U3WidgetsGalleryMetric.scale` (402 / 320), so every proportion matches the drawing. Like real widgets, the
// art keeps one text size (`dynamicTypeSize(.large)`); the page around it follows Dynamic Type.
// Black, white and grey only. The widgets drawn here are the ones the extension ships (QuestBoardWidgets.swift,
// QuestNextStopWidget.swift); no widget has a large family.

enum U3WidgetsGalleryMetric {
    static let scale: CGFloat = 402.0 / 320.0
    /// `.u3-ip` 252 × 430, 5 pt rim, 44 pt top corners, 44 / 14 padding.
    static let phone = CGSize(width: 252, height: 430)
    static let rim: CGFloat = 5
    static let phoneCorner: CGFloat = 44
    static let phoneTop: CGFloat = 44
    static let phoneSide: CGFloat = 14
    /// Width inside the rim and padding: one medium tile, or two small tiles and the gap.
    static var inner: CGFloat { phone.width - 2 * (phoneSide + rim) }
    /// `.u3-ip:before` island 70 × 20, 10 pt from the top.
    static let island = CGSize(width: 70, height: 20)
    /// `.u3-wg`: 20 pt corners, 12 pt padding, 105 pt tall, 12 pt gap.
    static let tileCorner: CGFloat = 20
    static let tilePad: CGFloat = 12
    static let tileHeight: CGFloat = 105
    static let gap: CGFloat = 12
    /// The ring: 70 pt, 26 pt from the tile top; the drawing's r 25 / stroke 7 in a 60 box.
    static let ring: CGFloat = 70
    static let ringTop: CGFloat = 26
    static var ringStroke: CGFloat { 7 * ring / 60 }
    /// `.u3-sby` 292 × 150, 26 pt corners, 96 pt below the switch; StandBy tile 112 pt.
    static let standby = CGSize(width: 292, height: 150)
    static let standbyCorner: CGFloat = 26
    static let standbyTop: CGFloat = 96
    static let standbyTile: CGFloat = 112
    /// `.u3-lw .o` 52 pt circles, `.rr` 14 pt corners.
    static let accessory: CGFloat = 52
    static let accessoryCorner: CGFloat = 14
    /// Text larger than `.largeTitle` (lock clock 70, StandBy clock 52) is the largeTitle scaled up — see PR "Needs".
    static let lockClock: CGFloat = 70.0 / 34.0
    static let standbyClock: CGFloat = 52.0 / 34.0
}

/// Greys of the drawing, as white on black (no hex outside the token files).
enum U3WidgetsGalleryInk {
    static let tile = Color.black
    static let label = Color.white.opacity(0.68)   // #aeaeb2 on black
    static let track = Color.white.opacity(0.17)   // #2c2c2e
    static let off = Color.white.opacity(0.23)     // #3a3a3c
    static let rim = Color.white.opacity(0.23)     // #3a3a3c
    static let glass = Color.white.opacity(0.16)   // lock-screen accessories
    static let standbyTile = Color.white.opacity(0.11) // #1c1c1e
    static let icon = Color.white.opacity(0.12)
}

enum U3WidgetsGalleryScreen: Int, CaseIterable, Identifiable {
    case home, lock, standby
    var id: Int { rawValue }
    var title: CheinCopy {
        switch self {
        case .home: CheinCopy(zh: "主屏幕", en: "Home Screen")
        case .lock: CheinCopy(zh: "锁定屏幕", en: "Lock Screen")
        case .standby: CheinCopy(zh: "待机", en: "StandBy")
        }
    }
}

/// The Home Screen widgets and the sizes the extension ships for each (`supportedFamilies`).
enum U3WidgetsGalleryKind: String, CaseIterable, Identifiable {
    case city, streak, event
    var id: String { rawValue }
    var title: CheinCopy {
        switch self {
        case .city: CheinCopy(zh: "城市进度", en: "City progress")
        case .streak: CheinCopy(zh: "连续探索", en: "Streak")
        case .event: CheinCopy(zh: "下一场活动", en: "Next activity")
        }
    }
    /// QuestCityProgressWidget / QuestRoamStreakWidget / QuestEventCountdownWidget: `.systemSmall`, `.systemMedium`.
    var sizes: [U3WidgetsGallerySize] { [.small, .medium] }
}

enum U3WidgetsGallerySize: String, CaseIterable, Identifiable {
    case small, medium
    var id: String { rawValue }
    var title: CheinCopy {
        switch self {
        case .small: CheinCopy(zh: "小", en: "Small")
        case .medium: CheinCopy(zh: "中", en: "Medium")
        }
    }
}

// MARK: - Shared pieces

/// The drawing's ring; draws once when it appears (Reduce Motion: shown at once).
struct U3WidgetsGalleryRing: View {
    let value: Double?
    var track: Color = U3WidgetsGalleryInk.track
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var drawn = false

    var body: some View {
        let stroke = U3WidgetsGalleryMetric.ringStroke
        ZStack {
            Circle().stroke(track, lineWidth: stroke)
            if let value, value > 0 {
                Circle()
                    .trim(from: 0, to: drawn ? value : 0)
                    .stroke(Color.white, style: StrokeStyle(lineWidth: stroke, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text(verbatim: value.formatted(.percent.precision(.fractionLength(0))))
                    .font(.headline)
                    .monospacedDigit()
                    .foregroundStyle(Color.white)
            }
        }
        .padding(5 * U3WidgetsGalleryMetric.ring / 60)
        .frame(width: U3WidgetsGalleryMetric.ring, height: U3WidgetsGalleryMetric.ring)
        .onAppear {
            guard !drawn else { return }
            if reduce { drawn = true } else { withAnimation(.smooth(duration: 0.9).delay(0.15)) { drawn = true } }
        }
        .accessibilityHidden(true)
    }
}

/// `QuestEventWhen`: the countdown inside 24 h (`Text(timerInterval:)`), the date further out, 进行中 once started.
struct U3WidgetsGalleryCountdown: View {
    let startsAt: Date
    let now: Date
    let font: Font
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var shown = false

    var body: some View {
        Group {
            if startsAt <= now {
                L01Text(CheinCopy(zh: "进行中", en: "Started"))
            } else if startsAt.timeIntervalSince(now) <= 24 * 60 * 60 {
                Text(timerInterval: now...startsAt, countsDown: true)
            } else {
                Text(startsAt, format: .dateTime.month().day().hour().minute())
            }
        }
        .font(font)
        .monospacedDigit()
        .foregroundStyle(Color.white)
        .opacity(shown ? 1 : 0)
        .offset(y: shown || reduce ? 0 : 8)
        .onAppear {
            guard !shown else { return }
            if reduce { shown = true } else { withAnimation(.smooth(duration: 0.5).delay(0.1)) { shown = true } }
        }
    }
}

enum U3WidgetsGalleryText {
    /// 今晚 19:30 / 今天 / 明天 / 12月20日 19:30.
    static func when(_ date: Date, now: Date, calendar: Calendar = .current) -> CheinCopy {
        let time = String(format: "%02d:%02d", calendar.component(.hour, from: date), calendar.component(.minute, from: date))
        if calendar.isDate(date, inSameDayAs: now) {
            return calendar.component(.hour, from: date) >= 18
                ? CheinCopy(zh: "今晚 \(time)", en: "Tonight \(time)")
                : CheinCopy(zh: "今天 \(time)", en: "Today \(time)")
        }
        if let tomorrow = calendar.date(byAdding: .day, value: 1, to: now), calendar.isDate(date, inSameDayAs: tomorrow) {
            return CheinCopy(zh: "明天 \(time)", en: "Tomorrow \(time)")
        }
        let m = calendar.component(.month, from: date), d = calendar.component(.day, from: date)
        return CheinCopy(zh: "\(m)月\(d)日 \(time)", en: "\(date.formatted(.dateTime.month(.abbreviated).day())) \(time)")
    }

    static func percent(_ value: Double) -> String { value.formatted(.percent.precision(.fractionLength(0))) }

    /// 12月19日 周六 / Saturday, December 19.
    static func lockDate(_ date: Date, calendar: Calendar = .current) -> CheinCopy {
        let m = calendar.component(.month, from: date), d = calendar.component(.day, from: date)
        let zhDays = ["周日", "周一", "周二", "周三", "周四", "周五", "周六"]
        let weekday = zhDays[(calendar.component(.weekday, from: date) - 1) % 7]
        return CheinCopy(zh: "\(m)月\(d)日 \(weekday)", en: date.formatted(.dateTime.weekday(.wide).month(.wide).day()))
    }
}

// MARK: - Home Screen tiles

struct U3WidgetsGalleryTile: View {
    let kind: U3WidgetsGalleryKind
    let size: U3WidgetsGallerySize
    let board: U3WidgetsGalleryBoard
    let now: Date
    var ground: Color = U3WidgetsGalleryInk.tile
    var height: CGFloat = U3WidgetsGalleryMetric.tileHeight

    var body: some View {
        ZStack(alignment: .topLeading) {
            content
        }
        .padding(U3WidgetsGalleryMetric.tilePad)
        .frame(maxWidth: .infinity, minHeight: height, maxHeight: height, alignment: .topLeading)
        .background { background }
        .clipShape(RoundedRectangle(cornerRadius: U3WidgetsGalleryMetric.tileCorner, style: .continuous))
        .shadow(color: Color.black.opacity(0.35), radius: 10, y: 8)
        .foregroundStyle(Color.white)
    }

    @ViewBuilder private var background: some View {
        if kind == .event, size == .medium, let picture = shownEvent?.picture {
            ZStack(alignment: .trailing) {
                ground
                HStack(spacing: 0) {
                    Spacer(minLength: 0)
                    CheinPicture(picture).frame(width: U3WidgetsGalleryMetric.inner * 0.62)
                }
                LinearGradient(stops: [.init(color: .black, location: 0.34), .init(color: .black.opacity(0.1), location: 1)],
                               startPoint: .leading, endPoint: .trailing)
            }
        } else {
            ground
        }
    }

    private var shownEvent: U3WidgetsGalleryBoard.Event? {
        board.event.flatMap { $0.isShown(now: now) ? $0 : nil }
    }

    @ViewBuilder private var content: some View {
        switch kind {
        case .city: city
        case .streak: streak
        case .event: event
        }
    }

    private func label(_ copy: CheinCopy) -> some View {
        L01Text(copy).font(.caption2).foregroundStyle(U3WidgetsGalleryInk.label).lineLimit(1)
    }

    private var notStarted: CheinCopy { CheinCopy(zh: "还没有开始", en: "Not started") }

    // 城市进度: ring and percent (small); stamps and ring (medium). Without data: 还没有开始 and an empty ring.
    @ViewBuilder private var city: some View {
        let progress = board.city
        let name = progress?.cityName.map { CheinCopy(zh: $0, en: $0) } ?? CheinCopy(zh: "城市进度", en: "City progress")
        let hasData = progress?.revealed != nil || progress?.stamps != nil
        if size == .medium {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 0) {
                    label(hasData ? name : CheinCopy(zh: "城市进度", en: "City progress"))
                    if hasData, let stamps = progress?.stamps {
                        Text(verbatim: "\(stamps)").font(.chein(.title1, weight: .bold)).monospacedDigit()
                        label(CheinCopy(zh: "枚印章", en: "stamps"))
                    } else if !hasData {
                        L01Text(notStarted).font(.chein(.subhead, weight: .bold)).padding(.top, 6)
                    }
                }
                Spacer(minLength: 0)
                U3WidgetsGalleryRing(value: progress?.revealed).padding(.top, 5).padding(.trailing, 6)
            }
        } else {
            VStack(spacing: 0) {
                label(hasData ? name : notStarted).frame(maxWidth: .infinity, alignment: .leading)
                U3WidgetsGalleryRing(value: progress?.revealed)
                    .padding(.top, U3WidgetsGalleryMetric.ringTop - U3WidgetsGalleryMetric.tilePad - 15)
            }
        }
    }

    // 连续探索: days and seven dots (small); days and the 12-week grid (medium).
    @ViewBuilder private var streak: some View {
        let days = U3WidgetsGalleryDays.streak(board.roamDays, now: now)
        let started = !board.roamDays.isEmpty
        let head = VStack(alignment: .leading, spacing: 0) {
            label(CheinCopy(zh: "连续探索", en: "Streak"))
            if started {
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(verbatim: "\(days)").font(.chein(.title1, weight: .bold)).monospacedDigit()
                    L01Text(CheinCopy(zh: "天", en: days == 1 ? "day" : "days")).font(.chein(.footnote))
                }
            } else {
                L01Text(notStarted).font(.chein(.subhead, weight: .bold)).padding(.top, 6)
            }
        }
        if size == .medium {
            HStack(alignment: .top) {
                head
                Spacer(minLength: 0)
                U3WidgetsGalleryStreakGrid(walked: started ? U3WidgetsGalleryDays.walked(board.roamDays, last: 84, now: now) : Array(repeating: false, count: 84))
            }
        } else {
            VStack(alignment: .leading, spacing: 0) {
                head
                HStack(spacing: 4) {
                    ForEach(Array(U3WidgetsGalleryDays.week(board.roamDays, now: now).enumerated()), id: \.offset) { _, on in
                        Circle().fill(on ? Color.white : U3WidgetsGalleryInk.off).frame(width: 8, height: 8)
                    }
                }
                .padding(.top, 10)
                .accessibilityHidden(true)
            }
        }
    }

    // 下一场活动: time, name, countdown, photo on the right (medium). Empty: the extension's 暂无即将开始的活动.
    @ViewBuilder private var event: some View {
        if let event = shownEvent {
            VStack(alignment: .leading, spacing: 0) {
                label(U3WidgetsGalleryText.when(event.startsAt, now: now))
                Text(verbatim: event.title)
                    .font(.headline)
                    .lineLimit(1)
                    .padding(.top, 3)
                Spacer(minLength: 0)
                U3WidgetsGalleryCountdown(startsAt: event.startsAt, now: now,
                                          font: size == .medium ? .chein(.title2, weight: .bold) : .headline)
            }
            .frame(maxWidth: size == .medium ? .infinity : nil, alignment: .leading)
        } else {
            VStack(alignment: .leading, spacing: 6) {
                label(CheinCopy(zh: "下一场活动", en: "Next activity"))
                L01Text(CheinCopy(zh: "暂无即将开始的活动", en: "No upcoming activity"))
                    .font(.chein(.footnote, weight: .semibold))
            }
        }
    }
}

/// Twelve week columns of seven days, oldest left (`QuestStreakGrid`).
struct U3WidgetsGalleryStreakGrid: View {
    let walked: [Bool]
    var body: some View {
        HStack(spacing: 3) {
            ForEach(0..<12, id: \.self) { column in
                VStack(spacing: 3) {
                    ForEach(0..<7, id: \.self) { row in
                        let index = column * 7 + row
                        Circle()
                            .fill(index < walked.count && walked[index] ? Color.white : U3WidgetsGalleryInk.off)
                            .frame(width: 8, height: 8)
                    }
                }
            }
        }
        .padding(.trailing, 2)
        .accessibilityHidden(true)
    }
}

// MARK: - Screens

/// `.u3-ip`: the iPhone outline, open at the bottom (the page fades its lower edge).
struct U3WidgetsGalleryPhone<Content: View>: View {
    var wallpaper: String? = nil
    @ViewBuilder let content: () -> Content

    var body: some View {
        let shape = UnevenRoundedRectangle(topLeadingRadius: U3WidgetsGalleryMetric.phoneCorner,
                                           topTrailingRadius: U3WidgetsGalleryMetric.phoneCorner, style: .continuous)
        VStack(spacing: 0) { content() }
            .padding(.top, U3WidgetsGalleryMetric.phoneTop + U3WidgetsGalleryMetric.rim)
            .padding(.horizontal, U3WidgetsGalleryMetric.phoneSide + U3WidgetsGalleryMetric.rim)
            .frame(width: U3WidgetsGalleryMetric.phone.width, height: U3WidgetsGalleryMetric.phone.height, alignment: .top)
            .background {
                if let wallpaper {
                    ZStack {
                        CheinPicture(wallpaper)
                        LinearGradient(colors: [.black.opacity(0.35), .black.opacity(0.1)], startPoint: .top, endPoint: .bottom)
                    }
                } else {
                    LinearGradient(stops: [.init(color: .white.opacity(0.29), location: 0), .init(color: .white.opacity(0.1), location: 0.6)],
                                   startPoint: UnitPoint(x: 0.33, y: 0), endPoint: UnitPoint(x: 0.67, y: 1))
                        .background(Color.black)
                }
            }
            .overlay(alignment: .top) {
                Capsule().fill(Color.black)
                    .frame(width: U3WidgetsGalleryMetric.island.width, height: U3WidgetsGalleryMetric.island.height)
                    .padding(.top, 10 + U3WidgetsGalleryMetric.rim)
            }
            .overlay { shape.stroke(U3WidgetsGalleryInk.rim, lineWidth: U3WidgetsGalleryMetric.rim * 2) }
            .clipShape(shape)
    }
}

/// The blank icon grid under the widgets (the drawing's `.u3-ap`).
struct U3WidgetsGalleryIconGrid: View {
    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 4), spacing: 14) {
            ForEach(0..<8, id: \.self) { _ in
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(U3WidgetsGalleryInk.icon)
                    .aspectRatio(1, contentMode: .fit)
            }
        }
        .padding(.top, 16)
        .accessibilityHidden(true)
    }
}

/// Lock Screen: date, clock, 城市进度 and 连续探索 circles, 下一站 rectangle (QuestNextStopWidget) or its passport entry.
struct U3WidgetsGalleryLockScreen: View {
    let board: U3WidgetsGalleryBoard
    let now: Date
    let wallpaper: String
    @Environment(\.cheinLang) private var lang

    var body: some View {
        U3WidgetsGalleryPhone(wallpaper: wallpaper) {
            VStack(spacing: 0) {
                L01Text(U3WidgetsGalleryText.lockDate(now)).font(.chein(.footnote)).opacity(0.85)
                Color.clear
                    .frame(height: 70)
                    .overlay {
                        Text(verbatim: "9:41")
                            .font(.chein(.largeTitle, weight: .semibold))
                            .monospacedDigit()
                            .scaleEffect(U3WidgetsGalleryMetric.lockClock)
                    }
                    .accessibilityHidden(true)
                HStack(spacing: 8) {
                    cityCircle
                    streakCircle
                    nextStop
                }
                .padding(.top, 14)
            }
            .foregroundStyle(Color.white)
        }
    }

    private func circle<Inner: View>(@ViewBuilder _ inner: () -> Inner) -> some View {
        ZStack { Circle().fill(U3WidgetsGalleryInk.glass); inner() }
            .frame(width: U3WidgetsGalleryMetric.accessory, height: U3WidgetsGalleryMetric.accessory)
    }

    private var cityCircle: some View {
        circle {
            if let revealed = board.city?.revealed {
                Text(verbatim: U3WidgetsGalleryText.percent(revealed)).font(.chein(.subhead, weight: .bold)).monospacedDigit()
            } else {
                Circle().stroke(Color.white.opacity(0.22), lineWidth: 4).padding(8)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(CheinCopy(zh: "城市进度", en: "City progress").text(lang)))
        .accessibilityValue(Text(board.city?.revealed.map(U3WidgetsGalleryText.percent) ?? CheinCopy(zh: "还没有开始", en: "Not started").text(lang)))
    }

    private var streakCircle: some View {
        let days = U3WidgetsGalleryDays.streak(board.roamDays, now: now)
        return circle {
            L01Text(CheinCopy(zh: "\(days) 天", en: "\(days) d")).font(.chein(.subhead, weight: .bold)).monospacedDigit()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(CheinCopy(zh: "连续探索 \(days) 天", en: "Streak \(days) days").text(lang)))
    }

    private var nextStop: some View {
        let title: CheinCopy
        let detail: CheinCopy
        if let stop = board.nextStop {
            title = CheinCopy(zh: "下一站 \(stop.stopName)", en: "Next stop \(stop.stopName)")
            if let index = stop.stopIndex, let count = stop.stopCount, count > 0 {
                detail = CheinCopy(zh: "第 \(index)/\(count) 站", en: "Stop \(index) of \(count)")
            } else {
                detail = CheinCopy(zh: "路线进行中", en: "Route in progress")
            }
        } else {
            title = CheinCopy(zh: "城市护照", en: "City Passport")
            detail = CheinCopy(zh: "打开集邮册", en: "Open album")
        }
        return VStack(alignment: .leading, spacing: 0) {
            L01Text(title).font(.chein(.caption, weight: .semibold)).lineLimit(1)
            L01Text(detail).font(.caption2).opacity(0.8).lineLimit(1)
        }
        .padding(.horizontal, 10)
        .frame(maxWidth: 140, minHeight: U3WidgetsGalleryMetric.accessory, maxHeight: U3WidgetsGalleryMetric.accessory, alignment: .leading)
        .background(U3WidgetsGalleryInk.glass, in: RoundedRectangle(cornerRadius: U3WidgetsGalleryMetric.accessoryCorner, style: .continuous))
        .fixedSize(horizontal: true, vertical: false)
        .accessibilityElement(children: .combine)
    }
}

/// StandBy: the clock beside the small 城市进度 widget.
struct U3WidgetsGalleryStandby: View {
    let board: U3WidgetsGalleryBoard
    let now: Date
    @Environment(\.cheinLang) private var lang

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: U3WidgetsGalleryMetric.standbyCorner, style: .continuous)
        HStack(spacing: 12) {
            Text(verbatim: "9:41")
                .font(.chein(.largeTitle, weight: .semibold))
                .monospacedDigit()
                .scaleEffect(U3WidgetsGalleryMetric.standbyClock)
                .foregroundStyle(Color.white)
                .frame(maxWidth: .infinity)
                .accessibilityHidden(true)
            U3WidgetsGalleryTile(kind: .city, size: .small, board: board, now: now,
                                 ground: U3WidgetsGalleryInk.standbyTile, height: U3WidgetsGalleryMetric.standbyTile)
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(U3WidgetsGalleryKind.city.title.text(lang)))
                .accessibilityValue(Text(board.city?.revealed.map(U3WidgetsGalleryText.percent)
                    ?? CheinCopy(zh: "还没有开始", en: "Not started").text(lang)))
        }
        .padding(14)
        .frame(width: U3WidgetsGalleryMetric.standby.width, height: U3WidgetsGalleryMetric.standby.height)
        .background(Color.black, in: shape)
        .overlay { shape.strokeBorder(U3WidgetsGalleryInk.rim, lineWidth: U3WidgetsGalleryMetric.rim) }
        .padding(.top, U3WidgetsGalleryMetric.standbyTop)
        .frame(width: U3WidgetsGalleryMetric.phone.width + 60, height: U3WidgetsGalleryMetric.phone.height, alignment: .top)
    }
}
