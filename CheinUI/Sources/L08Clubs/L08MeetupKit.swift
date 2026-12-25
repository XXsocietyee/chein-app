import CheinDesign
import CheinRoute
import SwiftUI
#if canImport(EventKitUI) && os(iOS)
import EventKit
import EventKitUI
#endif
#if canImport(VisionKit) && os(iOS)
import VisionKit
#endif

// MARK: - Shared pieces of the N2 meetup pages (club-event · club-calendar · meetup-checkin)
//
// Prototype: proto/pages/zz-bets-clubs/event.js. Data: `L08ClubsData.clubDetail` + `clubEvents` when the app registers
// it; the review host (no session page, no provider) shows the prototype fixtures; the app without a provider shows
// the honest unavailable state. Kit pieces built here privately (kit requests, see the PR): faces stack, date tile,
// medal tile, system event editor wrapper, system scanner wrapper.

/// Where a meetup page reads from.
enum L08MeetSource {
    /// Review host and #Preview: the prototype fixtures, every state by name.
    case sample
    /// The app registered `L08ClubsData`.
    case live(L08ClubsData)
    /// The app is hosting this page but registered no provider: never sample content.
    case unavailable

    @MainActor static func current(hosted: Bool) -> L08MeetSource {
        if let data = CheinData.resolve(L08ClubsData.self) { return .live(data) }
        // Release never falls back to the fixtures, hosted or not.
        return hosted || !CheinData.samplesAllowed ? .unavailable : .sample
    }
}

struct L08MeetClub: Equatable {
    var id: String
    var name: CheinCopy
    var logo: String
    var host: CheinCopy
    var members: Int
    var cadence: CheinCopy?
}

struct L08MeetEvent: Identifiable, Equatable {
    enum Reply: Equatable { case going, interested }

    /// The row's own id (a calendar session's activity id, a club-events row's topic id). Never read as either kind:
    /// use `activityID` / `topicID`.
    var id: String
    /// The session (cms_activity) id, when known: check-in, the album and the activity page read it.
    var activityID: String? = nil
    /// The topic id, when known: `topic-detail` reads it.
    var topicID: String? = nil
    var title: CheinCopy
    var cover: String
    var month: String
    var day: String
    var dateLine: CheinCopy
    var timeLine: CheinCopy
    var rowLine: CheinCopy
    var place: CheinCopy
    var address: CheinCopy
    var going: Int?
    var cap: Int?
    var ended: Bool
    var reply: Reply?
    var start: Date?
    var end: Date?
    /// The prototype's topic-detail state for the row (`club-session` / `club-ended`).
    var topicState: String
    /// The zone the event is shown in: the server's zone for the event when it sends one. Nil: the phone's zone.
    var zone: TimeZone? = nil
    /// A day without a time (the server sent no time): no time is shown and it cannot go to the system calendar.
    var dateOnly: Bool = false
}

// MARK: Fixtures (review host and #Preview only)

enum L08MeetFixture {
    static let club = L08MeetClub(
        id: "c1",
        name: CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club"),
        logo: "club_apply_hero.jpg",
        host: CheinCopy(zh: "阿柚", en: "Ayou"),
        members: 26,
        cadence: CheinCopy(zh: "每月 3–4 场", en: "3–4 events a month")
    )

    static let invite = L08MeetEvent(
        id: "e1", activityID: "e1", topicID: "t1",
        title: CheinCopy(zh: "外滩夜行 · 周五夜游", en: "Bund Night Walk · Friday"),
        cover: "fe-night.jpg",
        month: "12", day: "20",
        dateLine: CheinCopy(zh: "12月20日 周五", en: "Fri, Dec 20"),
        timeLine: CheinCopy(zh: "19:30 – 21:30", en: "19:30 – 21:30"),
        rowLine: CheinCopy(zh: "周五 19:30 · 外白渡桥北堍", en: "Fri 19:30 · North end of Garden Bridge"),
        place: CheinCopy(zh: "外白渡桥北堍", en: "North end of Garden Bridge"),
        address: CheinCopy(zh: "黄浦区中山东一路 · 集合点", en: "East Zhongshan Rd No.1, Huangpu · Meeting point"),
        going: 12, cap: 20, ended: false, reply: .going, start: nil, end: nil, topicState: "club-session"
    )

    static let upcoming: [L08MeetEvent] = [
        invite,
        L08MeetEvent(
            id: "e2", title: CheinCopy(zh: "苏州河胶片散步", en: "Suzhou Creek film walk"), cover: "city-camera.jpg",
            month: "12", day: "27",
            dateLine: CheinCopy(zh: "12月27日 周日", en: "Sun, Dec 27"), timeLine: CheinCopy(zh: "14:00", en: "14:00"),
            rowLine: CheinCopy(zh: "周日 14:00 · 四行仓库", en: "Sun 14:00 · Sihang Warehouse"),
            place: CheinCopy(zh: "四行仓库", en: "Sihang Warehouse"), address: CheinCopy(zh: "静安区光复路", en: "Guangfu Rd, Jing'an"),
            going: nil, cap: nil, ended: false, reply: .interested, start: nil, end: nil, topicState: "normal"
        ),
        L08MeetEvent(
            id: "e3", title: CheinCopy(zh: "新年第一局 · 豫园寻宝", en: "New Year hunt · Yuyuan"), cover: "treasure-hunter.jpg",
            month: "01", day: "03",
            dateLine: CheinCopy(zh: "1月3日 周日", en: "Sun, Jan 3"), timeLine: CheinCopy(zh: "10:00", en: "10:00"),
            rowLine: CheinCopy(zh: "周日 10:00 · 豫园九曲桥", en: "Sun 10:00 · Zigzag Bridge, Yuyuan"),
            place: CheinCopy(zh: "豫园九曲桥", en: "Zigzag Bridge, Yuyuan"), address: CheinCopy(zh: "黄浦区", en: "Huangpu"),
            going: nil, cap: nil, ended: false, reply: nil, start: nil, end: nil, topicState: "normal"
        )
    ]

    static let past: [L08MeetEvent] = [
        L08MeetEvent(
            id: "p1", title: CheinCopy(zh: "外滩夜行档案 · 霓虹拾光", en: "Bund night files · Neon"), cover: "fe-night.jpg",
            month: "12", day: "13",
            dateLine: CheinCopy(zh: "12月13日 周日", en: "Sun, Dec 13"), timeLine: CheinCopy(zh: "19:30", en: "19:30"),
            rowLine: CheinCopy(zh: "周日 19:30 · 照片墙 28 张", en: "Sun 19:30 · 28 photos"),
            place: CheinCopy(zh: "外白渡桥", en: "Garden Bridge"), address: CheinCopy(zh: "黄浦区", en: "Huangpu"),
            going: nil, cap: nil, ended: true, reply: nil, start: nil, end: nil, topicState: "club-ended"
        ),
        L08MeetEvent(
            id: "p2", title: CheinCopy(zh: "北外滩老建筑漫步", en: "North Bund architecture walk"), cover: "shanghai-slice.jpg",
            month: "12", day: "06",
            dateLine: CheinCopy(zh: "12月6日 周日", en: "Sun, Dec 6"), timeLine: CheinCopy(zh: "15:00", en: "15:00"),
            rowLine: CheinCopy(zh: "周日 15:00 · 照片墙 41 张", en: "Sun 15:00 · 41 photos"),
            place: CheinCopy(zh: "北外滩", en: "North Bund"), address: CheinCopy(zh: "虹口区", en: "Hongkou"),
            going: nil, cap: nil, ended: true, reply: nil, start: nil, end: nil, topicState: "club-ended"
        )
    ]

    /// `X.AV` / `X.PEOPLE` in 00-shared.js.
    static let faces: [String] = [
        "clubs-b/memoji-1.webp", "clubs-b/memoji-2.webp", "clubs-b/memoji-3.webp", "avatar.jpg",
        "clubs-b/d_profile.webp", "city-camera.jpg", "flavor-tour.jpg", "treasure-hunter.jpg"
    ]
    static let people: [String] = ["阿柚", "老周", "小满", "Kiki", "夜猫子", "林夏", "Momo", "周一一", "小鹿", "阿哲", "Leo", "豆豆"]
}

// MARK: Live mapping

enum L08MeetLive {
    struct Board {
        var club: L08MeetClub
        var upcoming: [L08MeetEvent]
        var past: [L08MeetEvent]
    }

    enum Outcome {
        case ready(Board)
        case signedOut
        case gone
        /// The club is there but shows its dates to members only (`L08LiveFail.forbidden`).
        case membersOnly
        case failed
    }

    @MainActor static func load(_ data: L08ClubsData, clubID: String?) async -> Outcome {
        guard data.isSignedIn else { return .signedOut }
        guard let clubID, !clubID.isEmpty else { return .gone }
        let detail: CheinLoad<L08LiveClub> = await data.clubDetail(clubID: clubID)
        let live: L08LiveClub
        switch detail {
        case .loaded(let value): live = value
        case .failed(let message):
            if message == L08LiveFail.signedOut { return .signedOut }
            if message == L08LiveFail.forbidden { return .membersOnly }
            if message == L08LiveFail.gone { return .gone }
            return .failed
        case .empty: return .gone
        case .loading: return .failed
        }
        let rows: [L08LiveEvent]
        switch await data.clubEvents(clubID: clubID) {
        case .loaded(let value): rows = value
        case .empty: rows = []
        case .failed, .loading: return .failed
        }
        let club = L08MeetClub(
            id: live.id,
            name: L08LiveMap.copy(live.name),
            logo: live.logoURL.isEmpty ? live.coverURL : live.logoURL,
            host: L08LiveMap.copy(live.leader),
            members: live.members,
            cadence: nil
        )
        let events = rows.map { event($0) }
        return .ready(Board(club: club, upcoming: events.filter { !$0.ended }, past: events.filter { $0.ended }))
    }

    /// `phone`: the phone's zone (tests pass one).
    static func event(_ row: L08LiveEvent, phone: TimeZone = CheinZone.player) -> L08MeetEvent {
        // The UTC moment when sent, else the text read as China time; shown in the event's zone, else the phone's.
        let utc: Date? = ClubDatesSessions.moment(utc: row.startAt, china: nil)
        let start = utc ?? L08MeetDate.parse(row.start)
        // A day without a time is the day the server wrote (China time), never shifted into another zone, and gets no
        // invented 00:00.
        let dateOnly: Bool = utc == nil && start != nil && L08LiveEvent.isDay(row)
        let zone = dateOnly ? CheinZone.beijing : L08MeetDate.shownZone(named: row.timeZone, phone: phone)
        let place = L08LiveMap.copy(row.address)
        let month: String
        let day: String
        if let start {
            month = L08MeetDate.string(start, "MM", .zh, zone: zone)
            day = L08MeetDate.string(start, "dd", .zh, zone: zone)
        } else {
            month = ""
            day = ""
        }
        let dateLine = start.map { L08MeetDate.copy($0, zh: "M月d日 EEE", en: "EEE, MMM d", zone: zone) } ?? CheinCopy(zh: "", en: "")
        let timeLine = dateOnly ? CheinCopy(zh: "", en: "")
            : (start.map { L08MeetDate.copy($0, zh: "HH:mm", en: "HH:mm", zone: zone) } ?? CheinCopy(zh: "", en: ""))
        let when = start.map { L08MeetDate.copy($0, zh: dateOnly ? "EEE" : "EEE HH:mm", en: dateOnly ? "EEE" : "EEE HH:mm", zone: zone) }
        let rowLine: CheinCopy
        if let when, !row.address.isEmpty {
            rowLine = CheinCopy(zh: "\(when.zh) · \(row.address)", en: "\(when.en) · \(row.address)")
        } else {
            rowLine = when ?? place
        }
        // The club-events feed lists topics: its id is a topic id, never an activity id.
        return L08MeetEvent(
            id: row.id,
            topicID: row.id,
            title: L08LiveMap.copy(row.name),
            cover: row.coverURL,
            month: month,
            day: day,
            dateLine: dateLine,
            timeLine: timeLine,
            rowLine: rowLine,
            place: place,
            address: CheinCopy(zh: "", en: ""),
            going: row.signups,
            cap: nil,
            ended: row.status == "ended",
            reply: nil,
            start: start,
            end: start.map { $0.addingTimeInterval(2 * 3600) },
            topicState: row.status == "ended" ? "club-ended" : "club-session",
            zone: zone,
            dateOnly: dateOnly
        )
    }
}

enum L08MeetDate {
    /// The server's date text is China time (GMT+8): it is only read in this zone. It is shown in the event's own zone
    /// when the server sends one, else in the phone's (club-calendar rule 4: one event, one time on every page).
    private static let zone = TimeZone(identifier: "Asia/Shanghai") ?? .current

    /// The event's zone from a valid IANA name, else by market (`CheinZone.place`, rule 2).
    static func shownZone(named name: String?, phone: TimeZone = CheinZone.player) -> TimeZone {
        CheinZone.place(name, phone: phone)
    }

    static func parse(_ raw: String) -> Date? {
        let text = raw.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return nil }
        let iso = ISO8601DateFormatter()
        if let date = iso.date(from: text) { return date }
        for format in ["yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd HH:mm", "yyyy-MM-dd'T'HH:mm:ss", "yyyy/MM/dd HH:mm", "yyyy-MM-dd"] {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.timeZone = zone
            formatter.dateFormat = format
            if let date = formatter.date(from: text) { return date }
        }
        return nil
    }

    static func string(_ date: Date, _ format: String, _ lang: CheinLang, zone shown: TimeZone? = nil) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: lang == .en ? "en_US" : "zh_CN")
        formatter.timeZone = shown ?? .current
        formatter.dateFormat = format
        return formatter.string(from: date)
    }

    static func copy(_ date: Date, zh: String, en: String, zone shown: TimeZone? = nil) -> CheinCopy {
        CheinCopy(zh: string(date, zh, .zh, zone: shown), en: string(date, en, .en, zone: shown))
    }

    /// One .ics file for the events that have a readable start (RFC 5545, floating times pinned to UTC).
    static func ics(name: String, events: [L08MeetEvent], lang: CheinLang) -> String {
        let stamp = DateFormatter()
        stamp.locale = Locale(identifier: "en_US_POSIX")
        stamp.timeZone = TimeZone(secondsFromGMT: 0)
        stamp.dateFormat = "yyyyMMdd'T'HHmmss'Z'"
        func clean(_ text: String) -> String {
            text.replacingOccurrences(of: "\\", with: "\\\\")
                .replacingOccurrences(of: ",", with: "\\,")
                .replacingOccurrences(of: ";", with: "\\;")
                .replacingOccurrences(of: "\n", with: "\\n")
        }
        var lines = ["BEGIN:VCALENDAR", "VERSION:2.0", "PRODID:-//Chein//Club calendar//ZH", "X-WR-CALNAME:\(clean(name))"]
        let now = stamp.string(from: Date())
        for event in events {
            guard let start = event.start, !event.dateOnly else { continue }
            let end = event.end ?? start.addingTimeInterval(3600)
            lines += [
                "BEGIN:VEVENT",
                "UID:club-event-\(event.id)@chein",
                "DTSTAMP:\(now)",
                "DTSTART:\(stamp.string(from: start))",
                "DTEND:\(stamp.string(from: end))",
                "SUMMARY:\(clean(event.title.text(lang)))",
                "LOCATION:\(clean(event.place.text(lang)))",
                "END:VEVENT"
            ]
        }
        lines.append("END:VCALENDAR")
        return lines.joined(separator: "\r\n")
    }
}

// MARK: Small private kit

/// `.bc-faces`: overlapping round avatars with a 2 pt ground ring and a `+n` bubble.
struct L08MeetFaces: View {
    let paths: [String]
    var more: Int = 0
    var side: CGFloat = 32

    var body: some View {
        HStack(spacing: -side * 0.28) {
            ForEach(Array(paths.prefix(6).enumerated()), id: \.offset) { _, path in
                L08Face(path: path, side: side)
                    .overlay(Circle().strokeBorder(CheinPaper.ground, lineWidth: 2))
            }
            if more > 0 {
                Text(verbatim: "+\(more)")
                    .font(.chein(.caption, weight: .semibold))
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .foregroundStyle(CheinPaper.ink2)
                    .frame(width: side, height: side)
                    .background(CheinPaper.raised, in: Circle())
                    .overlay(Circle().strokeBorder(CheinPaper.ground, lineWidth: 2))
            }
        }
        .accessibilityHidden(true)
    }
}

/// `.bc-cr .dt`: 46 × 50 raised tile, accent month (11 bold) over the day (20 bold, tabular).
struct L08MeetDateTile: View {
    @Environment(\.cheinLang) private var lang
    let month: String
    let day: String

    var body: some View {
        VStack(spacing: 2) {
            if !month.isEmpty {
                Text(lang == .en ? monthName : "\(Int(month) ?? 0) 月")
                    .font(.chein(.caption, weight: .bold))
                    .foregroundStyle(CheinPaper.accent)
            }
            Text(day.isEmpty ? " " : day)
                .font(.cheinNumber(20, relativeTo: .title3))
                .monospacedDigit()
                .foregroundStyle(CheinPaper.ink)
        }
        .frame(width: 46, height: 50)
        .background(CheinPaper.raised, in: CheinRadius.continuous(CheinRadius.s))
        .accessibilityHidden(true)
    }

    private var monthName: String {
        let names = ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"]
        guard let index = Int(month), (1...12).contains(index) else { return month }
        return names[index - 1]
    }
}

/// `.bc-hd`: 22 pt bold section title with a trailing 15 pt count, on the 16 pt margin.
struct L08MeetHeader: View {
    @Environment(\.cheinLang) private var lang
    let title: CheinCopy
    var trailing: CheinCopy?

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title.text(lang))
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinPaper.ink)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: CheinSpace.side)
            if let trailing {
                Text(trailing.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinPaper.ink2)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.sectionTop)
        .padding(.bottom, CheinRadius.s)
    }
}

/// `X.note`: a 13 pt ink3 line with a leading symbol.
struct L08MeetNote: View {
    @Environment(\.cheinLang) private var lang
    let symbol: String
    let copy: CheinCopy

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.chein(.footnote))
                .accessibilityHidden(true)
            Text(copy.text(lang))
                .font(.chein(.footnote))
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(CheinPaper.ink3)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, CheinSpace.side)
    }
}

/// `.bc-medals > div`: one medal level in an equal column.
struct L08MeetMedal: View {
    @Environment(\.cheinLang) private var lang
    enum Tier: Int { case bronze, silver, gold, platinum }
    let tier: Tier
    let title: CheinCopy
    let need: CheinCopy
    let earned: Bool

    private var tint: Color {
        switch tier {
        case .bronze: CheinPaper.roamOrange
        case .silver: CheinPaper.ink2
        case .gold: CheinPaper.gold
        case .platinum: CheinPaper.roamBlue
        }
    }

    var body: some View {
        VStack(spacing: 5) {
            Image(systemName: "medal.fill")
                .font(.chein(.title3))
                .foregroundStyle(CheinPaper.ground)
                .frame(width: 42, height: 42)
                .background(LinearGradient(colors: [tint, tint.opacity(0.62)], startPoint: .topLeading, endPoint: .bottomTrailing), in: Circle())
                .saturation(earned ? 1 : 0)
                .brightness(earned ? 0 : -0.25)
            Text(title.text(lang))
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(earned ? CheinPaper.ink : CheinPaper.ink3)
            Text(need.text(lang))
                .font(.chein(.caption))
                .foregroundStyle(CheinPaper.ink3)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 14)
        .padding(.bottom, CheinRadius.s)
        .background(CheinPaper.card, in: CheinRadius.continuous(18))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(title.text(lang)) \(need.text(lang)) \(earned ? CheinCopy(zh: "已获得", en: "earned").text(lang) : "")"))
    }
}

/// The system Close for a modal card or sheet: leading, in `.cancellationAction` (owner 12-19).
struct L08MeetClose: ToolbarContent {
    let lang: CheinLang
    let action: () -> Void

    var body: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button(CheinCopy(zh: "关闭", en: "Close").text(lang), action: action)
                .foregroundStyle(CheinPaper.ink)
        }
    }
}

// MARK: System surfaces

/// The system event editor (no calendar permission needed on iOS 17: it runs out of process; nothing is saved
/// unless the player taps Add in Apple's sheet).
struct L08CalendarDraft: Identifiable, Equatable {
    let id = UUID()
    let title: String
    let start: Date
    let end: Date
    let location: String
}

#if canImport(EventKitUI) && os(iOS)
struct L08EventEditor: UIViewControllerRepresentable {
    let draft: L08CalendarDraft
    let onDone: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onDone: onDone) }

    func makeUIViewController(context: Context) -> EKEventEditViewController {
        let store = EKEventStore()
        let event = EKEvent(eventStore: store)
        event.title = draft.title
        event.startDate = draft.start
        event.endDate = draft.end
        event.location = draft.location
        let controller = EKEventEditViewController()
        controller.eventStore = store
        controller.event = event
        controller.editViewDelegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: EKEventEditViewController, context: Context) {}

    final class Coordinator: NSObject, EKEventEditViewDelegate {
        let onDone: () -> Void
        init(onDone: @escaping () -> Void) { self.onDone = onDone }

        func eventEditViewController(_ controller: EKEventEditViewController, didCompleteWith action: EKEventEditViewAction) {
            onDone()
        }
    }
}
#endif

extension View {
    /// Presents the system event editor for `draft`.
    @ViewBuilder
    func l08CalendarEditor(_ draft: Binding<L08CalendarDraft?>) -> some View {
        #if canImport(EventKitUI) && os(iOS)
        sheet(item: draft) { value in
            L08EventEditor(draft: value) { draft.wrappedValue = nil }
                .ignoresSafeArea()
        }
        #else
        self
        #endif
    }
}

/// The system code scanner (VisionKit). `isReady` is false on devices without it (simulator, older iPhones).
enum L08Scanner {
    @MainActor static var isReady: Bool {
        #if canImport(VisionKit) && os(iOS)
        return DataScannerViewController.isSupported && DataScannerViewController.isAvailable
        #else
        return false
        #endif
    }
}

#if canImport(VisionKit) && os(iOS)
struct L08ScannerView: UIViewControllerRepresentable {
    let onCode: (String) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onCode: onCode) }

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let controller = DataScannerViewController(
            recognizedDataTypes: [.barcode(symbologies: [.qr])],
            qualityLevel: .balanced,
            recognizesMultipleItems: false,
            isHighFrameRateTrackingEnabled: false,
            isHighlightingEnabled: true
        )
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: DataScannerViewController, context: Context) {
        guard !context.coordinator.started else { return }
        context.coordinator.started = true
        try? controller.startScanning()
    }

    static func dismantleUIViewController(_ controller: DataScannerViewController, coordinator: Coordinator) {
        controller.stopScanning()
    }

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        let onCode: (String) -> Void
        var started = false
        private var delivered = false
        init(onCode: @escaping (String) -> Void) { self.onCode = onCode }

        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            guard !delivered else { return }
            for item in addedItems {
                if case .barcode(let code) = item, let value = code.payloadStringValue, !value.isEmpty {
                    delivered = true
                    onCode(value)
                    return
                }
            }
        }
    }
}
#endif

/// Full-screen system scanner with Close leading (owner: check-in uses the system camera / scanner surfaces).
struct L08ScanCover: View {
    @Environment(\.cheinLang) private var lang
    let title: CheinCopy
    let onCode: (String) -> Void
    let onClose: () -> Void

    var body: some View {
        NavigationStack {
            Group {
                #if canImport(VisionKit) && os(iOS)
                L08ScannerView(onCode: onCode).ignoresSafeArea()
                #else
                CheinPaper.ground
                #endif
            }
            .navigationTitle(title.text(lang))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar { L08MeetClose(lang: lang, action: onClose) }
        }
    }
}

extension L08LiveEvent {
    /// The server sent a day without a time: its flag, or a `start` that is a date alone ("2026-12-13").
    static func isDay(_ row: L08LiveEvent) -> Bool {
        if row.dateOnly { return true }
        let text: String = row.start.trimmingCharacters(in: .whitespaces)
        return text.count == 10 && text.split(separator: "-").count == 3
    }
}
