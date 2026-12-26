import CheinRoute
import SwiftUI
import CheinDesign

// MARK: - 项目 console with live data (a club manager's view of one theme)

/// One theme's numbers as the server counts them (the old console's manage stats). Nil is left out, never 0.
public struct L10ThemeNumbers: Equatable, Sendable {
    public let stops: Int?
    public let waitingCheckin: Int?
    public let checkedByMe: Int?

    public init(stops: Int?, waitingCheckin: Int?, checkedByMe: Int?) {
        self.stops = stops
        self.waitingCheckin = waitingCheckin
        self.checkedByMe = checkedByMe
    }
}

/// One coming session: the start as the place's wall time (`yyyy-MM-dd` and `HH:mm`), its name and place.
public struct L10ThemeSession: Equatable, Sendable, Identifiable {
    public let id: Int
    public let name: String
    public let date: String?
    public let time: String?
    public let place: String

    public init(id: Int, name: String, date: String?, time: String?, place: String) {
        self.id = id
        self.name = name
        self.date = date
        self.time = time
        self.place = place
    }
}

/// The console's theme: name, numbers and the coming sessions, in the server's order.
public struct L10ThemeConsole: Equatable, Sendable {
    public let topicID: Int
    public let name: String
    public let numbers: L10ThemeNumbers
    public let sessions: [L10ThemeSession]

    public init(topicID: Int, name: String, numbers: L10ThemeNumbers, sessions: [L10ThemeSession]) {
        self.topicID = topicID
        self.name = name
        self.numbers = numbers
        self.sessions = sessions
    }
}

public enum L10ThemeConsoleResult: Equatable, Sendable {
    case loaded(L10ThemeConsole)
    /// The viewer manages nothing of this theme (or is signed out): the public theme page instead.
    case refused
    case failed(offline: Bool)
}

/// One day of sign-ups. `date` is the server's own day (`yyyy-MM-dd`, counted in the server's time zone).
public struct L10TrendDay: Equatable, Sendable {
    public let date: String
    public let count: Int

    public init(date: String, count: Int) {
        self.date = date
        self.count = count
    }
}

public enum L10ThemeTrendResult: Equatable, Sendable {
    case loaded([L10TrendDay])
    /// The trend read is not open in this build: the section is hidden.
    case unavailable
    case refused
    case failed(offline: Bool)
}

/// The live reader of the console. Nothing registered, or `themeConsoleAvailable` false (no China host), keeps the
/// public theme page for every 项目 row.
@MainActor public protocol L10ThemeConsoleData: AnyObject {
    var themeConsoleAvailable: Bool { get }
    /// The signed-in account the reads belong to (nil when signed out): an answer for another account is dropped.
    var themeConsoleAccount: String? { get }
    func themeConsole(clubID: Int, topicID: Int) async -> L10ThemeConsoleResult
    func themeSignupTrend(clubID: Int, topicID: Int) async -> L10ThemeTrendResult
}

/// Which read an answer belongs to. A pull or a retry starts a new one.
struct L10ConsoleKey: Hashable {
    let account: String
    let clubID: Int
    let topicID: Int
    let attempt: Int
}

/// A number cell of the console.
struct L10ConsoleCell: Equatable, Identifiable {
    let id: String
    let value: Int
    let title: CheinCopy
    let spoken: CheinCopy
}

enum L10ConsoleRules {
    /// The console's live reader, when this build has one that can answer.
    @MainActor static var data: (any L10ThemeConsoleData)? {
        guard let data: any L10ThemeConsoleData = CheinData.resolve(L10ThemeConsoleData.self),
              data.themeConsoleAvailable else { return nil }
        return data
    }

    /// An answer is used only while it is still the read on screen (same account, club, theme and attempt).
    static func accepts(_ answer: L10ConsoleKey, current: L10ConsoleKey?, account: String?) -> Bool {
        answer == current && account == answer.account
    }

    /// The number cells with a value; a missing number is left out. 场次 is the count of the coming sessions.
    static func cells(_ console: L10ThemeConsole) -> [L10ConsoleCell] {
        var cells: [L10ConsoleCell] = []
        let sessions: Int = console.sessions.count
        cells.append(L10ConsoleCell(id: "sessions", value: sessions, title: CheinCopy(zh: "场次", en: "Sessions"),
                                    spoken: CheinCopy(zh: "场次 \(sessions)", en: cheinCount(sessions, "session", "sessions"))))
        if let stops = console.numbers.stops, stops >= 0 {
            cells.append(L10ConsoleCell(id: "stops", value: stops, title: CheinCopy(zh: "站点", en: "Stops"),
                                        spoken: CheinCopy(zh: "站点 \(stops)", en: cheinCount(stops, "stop", "stops"))))
        }
        if let waiting = console.numbers.waitingCheckin, waiting >= 0 {
            cells.append(L10ConsoleCell(id: "waiting", value: waiting, title: CheinCopy(zh: "待核销", en: "To check in"),
                                        spoken: CheinCopy(zh: "待核销 \(waiting)", en: cheinCount(waiting, "person to check in", "people to check in"))))
        }
        if let mine = console.numbers.checkedByMe, mine >= 0 {
            cells.append(L10ConsoleCell(id: "mine", value: mine, title: CheinCopy(zh: "我已核销", en: "Checked in by me"),
                                        spoken: CheinCopy(zh: "我已核销 \(mine)", en: "Checked in by me: " + cheinCount(mine, "person", "people"))))
        }
        return cells
    }

    /// The server's day as month and day, read from its own text: no time zone of the phone moves it.
    static func day(_ text: String) -> (month: Int, day: Int)? {
        let parts: [Substring] = text.prefix(10).split(separator: "-")
        guard parts.count == 3, parts[0].count == 4,
              let month = Int(parts[1]), let day = Int(parts[2]),
              (1...12).contains(month), (1...31).contains(day) else { return nil }
        return (month, day)
    }

    static func dayText(_ text: String) -> CheinCopy {
        guard let parsed = day(text) else { return CheinCopy(zh: text, en: text) }
        let months: [String] = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        return CheinCopy(zh: "\(parsed.month)月\(parsed.day)日", en: "\(months[parsed.month - 1]) \(parsed.day)")
    }

    /// `12月20日 19:30` / `Dec 20, 19:30`; nil when neither part reads.
    static func whenText(date: String?, time: String?) -> CheinCopy? {
        let dayCopy: CheinCopy? = date.flatMap { (text: String) -> CheinCopy? in day(text) == nil ? nil : dayText(text) }
        let clock: String? = time.flatMap { (text: String) -> String? in
            let parts: [Substring] = text.prefix(5).split(separator: ":")
            guard parts.count == 2, let hour = Int(parts[0]), let minute = Int(parts[1]),
                  (0...23).contains(hour), (0...59).contains(minute) else { return nil }
            return String(format: "%02d:%02d", hour, minute)
        }
        switch (dayCopy, clock) {
        case let (found?, hhmm?): return CheinCopy(zh: "\(found.zh) \(hhmm)", en: "\(found.en), \(hhmm)")
        case let (found?, nil): return found
        case let (nil, hhmm?): return CheinCopy(zh: hhmm, en: hhmm)
        default: return nil
        }
    }

    /// The trend as one VoiceOver sentence: each day with its count.
    static func trendSpoken(_ days: [L10TrendDay]) -> CheinCopy {
        let zh: [String] = days.map { (row: L10TrendDay) -> String in "\(dayText(row.date).zh) \(row.count) 人" }
        let en: [String] = days.map { (row: L10TrendDay) -> String in "\(dayText(row.date).en): " + cheinCount(row.count, "sign-up", "sign-ups") }
        return CheinCopy(zh: "报名趋势，" + zh.joined(separator: "，"), en: "Sign-up trend. " + en.joined(separator: ". "))
    }
}

/// Reads the console and the trend, keeping only answers of the read on screen.
@MainActor final class L10ConsoleModel: ObservableObject {
    enum Phase: Equatable {
        case loading
        case loaded(L10ThemeConsole)
        case refused
        case failed(offline: Bool)
    }

    enum Trend: Equatable {
        case loading
        case loaded([L10TrendDay])
        case hidden
        case failed(offline: Bool)
    }

    @Published private(set) var phase: Phase = .loading
    @Published private(set) var trend: Trend = .loading
    /// A pull failed over a page that is already shown: the page stays and says so.
    @Published private(set) var refreshFailed = false
    private var current: L10ConsoleKey?
    /// Each read's ticket: a pull of the same key overtakes an older read of it.
    private var ticket = 0

    func load(_ key: L10ConsoleKey, data: any L10ThemeConsoleData) async {
        let sameTheme: Bool = current?.account == key.account && current?.clubID == key.clubID && current?.topicID == key.topicID
        current = key
        ticket &+= 1
        let mine: Int = ticket
        // A pull of the same theme keeps what is shown until the answer; another theme or account starts empty.
        if !sameTheme {
            phase = .loading
            trend = .loading
            refreshFailed = false
        }
        let result: L10ThemeConsoleResult = await data.themeConsole(clubID: key.clubID, topicID: key.topicID)
        guard !Task.isCancelled, mine == ticket,
              L10ConsoleRules.accepts(key, current: current, account: data.themeConsoleAccount) else { return }
        switch result {
        case .loaded(let console):
            phase = .loaded(console)
            refreshFailed = false
        case .refused:
            phase = .refused
            trend = .hidden
            return
        case .failed(let offline):
            if case .loaded = phase {
                refreshFailed = true
                if trend == .loading { trend = .hidden }
            } else {
                phase = .failed(offline: offline)
                trend = .hidden
            }
            return
        }
        let answer: L10ThemeTrendResult = await data.themeSignupTrend(clubID: key.clubID, topicID: key.topicID)
        guard !Task.isCancelled, mine == ticket,
              L10ConsoleRules.accepts(key, current: current, account: data.themeConsoleAccount) else { return }
        switch answer {
        case .loaded(let days): trend = .loaded(days)
        case .unavailable, .refused: trend = .hidden
        case .failed(let offline):
            if case .loaded = trend { refreshFailed = true } else { trend = .failed(offline: offline) }
        }
    }

    func leave() {
        current = nil
        ticket &+= 1
    }
}

/// The live 项目 console: the theme's numbers, its sign-up trend by day and the coming sessions. Prices, settlement,
/// payout, pin and settings stay out (closed in 1.0).
struct ClubThemeConsoleView: View {
    let clubID: Int
    let topicID: Int
    let data: any L10ThemeConsoleData
    @StateObject private var model = L10ConsoleModel()
    @State private var attempt = 0
    @State private var showsTheme = false
    @State private var taps = 0
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize

    private var key: L10ConsoleKey? {
        data.themeConsoleAccount.map { (account: String) -> L10ConsoleKey in
            L10ConsoleKey(account: account, clubID: clubID, topicID: topicID, attempt: attempt)
        }
    }

    var body: some View {
        L10Scaffold(title: CheinCopy(zh: "项目", en: "Project")) {
            VStack(alignment: .leading, spacing: 0) {
                content
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .refreshable { await pull() }
        .task(id: key) {
            guard let key else { return }
            await model.load(key, data: data)
        }
        .onDisappear { model.leave() }
        .cheinHaptic(.light, trigger: taps)
        .navigationDestination(isPresented: $showsTheme) {
            CheinRoutedPage(id: "topic-detail", params: ["id": String(topicID), "via": "session"])
                .environment(\.cheinPushedPage, true)
        }
    }

    @ViewBuilder private var content: some View {
        if key == nil {
            L10Status(title: CheinCopy(zh: "请先登录", en: "Sign in first"),
                      detail: CheinCopy(zh: "登录后查看项目数据", en: "Sign in to see this project"),
                      systemImage: "person.crop.circle")
        } else {
            switch model.phase {
            case .loading:
                L10Skeleton(rows: 4)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(CheinCopy(zh: "正在加载", en: "Loading").text(lang)))
            case .refused:
                L10Status(title: CheinCopy(zh: "无权查看项目数据", en: "You can’t view this project"),
                          detail: CheinCopy(zh: "可以查看公开的主题页", en: "You can open the public theme page"),
                          systemImage: "lock.fill",
                          primary: CheinCopy(zh: "查看主题页", en: "Open theme page"),
                          primaryKind: .secondary,
                          onPrimary: { openTheme() })
            case .failed(let offline):
                L10Status(title: offline ? CheinCopy(zh: "网络未连接", en: "No connection") : CheinCopy(zh: "加载失败", en: "Couldn’t load"),
                          detail: CheinCopy(zh: "请稍后重试", en: "Try again later"),
                          systemImage: "exclamationmark.triangle.fill",
                          primary: CheinCopy(zh: "重试", en: "Retry"),
                          onPrimary: { retry() })
            case .loaded(let console):
                loaded(console)
            }
        }
    }

    @ViewBuilder private func loaded(_ console: L10ThemeConsole) -> some View {
        L10Text(copy: CheinCopy(zh: console.name, en: console.name), style: .largeTitle, weight: .bold)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CheinSpace.side)
            .accessibilityAddTraits(.isHeader)
        if model.refreshFailed {
            L10InlineError(title: CheinCopy(zh: "刷新失败，请重试", en: "Couldn’t refresh"),
                           action: CheinCopy(zh: "重试", en: "Retry"), onAction: { retry() })
        }
        numbers(console)
        trendSection
        sessions(console)
        Button { openTheme() } label: {
            HStack {
                L10Text(copy: CheinCopy(zh: "查看主题页", en: "Open theme page"), style: .body, weight: .semibold)
                Spacer(minLength: CheinRadius.xs)
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink3)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
            .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.card))
            .contentShape(Rectangle())
        }
        .buttonStyle(L10Press())
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.sectionTop)
    }

    private func numbers(_ console: L10ThemeConsole) -> some View {
        let cells: [L10ConsoleCell] = L10ConsoleRules.cells(console)
        let columns: Int = typeSize.isAccessibilitySize ? 1 : 2
        let grid: [GridItem] = Array(repeating: GridItem(.flexible(), spacing: CheinRadius.xs, alignment: .leading), count: columns)
        return VStack(alignment: .leading, spacing: 0) {
            L10SectionTitle(title: CheinCopy(zh: "数据", en: "Numbers"), compact: true)
            LazyVGrid(columns: grid, alignment: .leading, spacing: CheinRadius.xs) {
                ForEach(cells) { (cell: L10ConsoleCell) in
                    VStack(alignment: .leading, spacing: CheinRadius.xs) {
                        Text(String(cell.value))
                            .font(.chein(.title2, weight: .bold))
                            .foregroundStyle(CheinPaper.ink)
                            .monospacedDigit()
                        L10Text(copy: cell.title, style: .footnote, color: CheinPaper.ink2)
                    }
                    .padding(CheinSpace.side)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                    .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.card))
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(cell.spoken.text(lang)))
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    @ViewBuilder private var trendSection: some View {
        switch model.trend {
        case .hidden:
            EmptyView()
        case .loading:
            L10SectionTitle(title: CheinCopy(zh: "报名趋势", en: "Sign-up trend"), compact: true)
            L10Skeleton(rows: 1)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(CheinCopy(zh: "报名趋势正在加载", en: "Sign-up trend loading").text(lang)))
        case .failed(let offline):
            L10SectionTitle(title: CheinCopy(zh: "报名趋势", en: "Sign-up trend"), compact: true)
            L10InlineError(title: offline ? CheinCopy(zh: "网络未连接", en: "No connection") : CheinCopy(zh: "报名趋势加载失败", en: "Couldn’t load the sign-up trend"),
                           action: CheinCopy(zh: "重试", en: "Retry"),
                           onAction: { attempt &+= 1 })
        case .loaded(let days):
            L10SectionTitle(title: CheinCopy(zh: "报名趋势", en: "Sign-up trend"), compact: true)
            if days.isEmpty {
                L10Foot(copy: CheinCopy(zh: "暂无报名", en: "No sign-ups yet"))
            } else {
                L10TrendBars(days: days)
                    .padding(.horizontal, CheinSpace.side)
            }
        }
    }

    @ViewBuilder private func sessions(_ console: L10ThemeConsole) -> some View {
        L10SectionTitle(title: CheinCopy(zh: "接下来", en: "Coming up"), compact: true)
        if console.sessions.isEmpty {
            L10Foot(copy: CheinCopy(zh: "暂无场次", en: "No sessions yet"))
        } else {
            L10Card {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(console.sessions) { (row: L10ThemeSession) in
                        sessionRow(row)
                        if row.id != console.sessions.last?.id {
                            Divider().overlay(CheinPaper.ink3.opacity(0.3)).padding(.leading, CheinSpace.side)
                        }
                    }
                }
            }
        }
    }

    private func sessionRow(_ row: L10ThemeSession) -> some View {
        let when: CheinCopy? = L10ConsoleRules.whenText(date: row.date, time: row.time)
        let name: String = row.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let title: CheinCopy = when ?? (name.isEmpty ? CheinCopy(zh: "场次 \(row.id)", en: "Session \(row.id)") : CheinCopy(zh: name, en: name))
        return VStack(alignment: .leading, spacing: CheinRadius.xs) {
            L10Text(copy: title, style: .body, weight: .semibold)
            if when != nil, !name.isEmpty {
                L10Text(copy: CheinCopy(zh: name, en: name), style: .footnote, color: CheinPaper.ink2)
            }
            if !row.place.isEmpty {
                L10Text(copy: CheinCopy(zh: row.place, en: row.place), style: .footnote, color: CheinPaper.ink3)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinRadius.s)
        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func openTheme() {
        taps &+= 1
        showsTheme = true
    }

    private func retry() {
        taps &+= 1
        attempt &+= 1
    }

    /// The pull waits for its own read of the same key (its ticket overtakes any older read).
    private func pull() async {
        guard let current: L10ConsoleKey = key else { return }
        await model.load(current, data: data)
    }
}

/// Sign-ups by day as grey bars (black, white and grey only), one VoiceOver sentence for the whole trend.
struct L10TrendBars: View {
    let days: [L10TrendDay]
    @Environment(\.cheinLang) private var lang

    var body: some View {
        let top: Int = max(days.map(\.count).max() ?? 0, 1)
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            ForEach(days.indices, id: \.self) { (index: Int) in
                let row: L10TrendDay = days[index]
                HStack(spacing: CheinRadius.s) {
                    Text(L10ConsoleRules.dayText(row.date).text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinPaper.ink2)
                        .frame(minWidth: 64, alignment: .leading)
                        .fixedSize(horizontal: true, vertical: false)
                    GeometryReader { (proxy: GeometryProxy) in
                        Capsule()
                            .fill(CheinPaper.ink2)
                            .frame(width: max(4, proxy.size.width * CGFloat(row.count) / CGFloat(top)))
                    }
                    .frame(height: 8)
                    Text(String(row.count))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink)
                        .monospacedDigit()
                }
            }
        }
        .padding(CheinSpace.side)
        .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.card))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(L10ConsoleRules.trendSpoken(days).text(lang)))
    }
}
