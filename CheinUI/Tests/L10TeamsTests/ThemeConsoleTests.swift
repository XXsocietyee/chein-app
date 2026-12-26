import Testing
@testable import L10Teams

/// A manager's 项目 row opens the console only with the club and theme and where its reader is live; otherwise (no
/// reader, no club, a US build) the public theme page as before.
@Test func themeConsoleOpensOnlyWhereItIsLive() {
    let console: L10Entry = L10Entry.resolve("club-topic-detail", hosted: true, live: true, topicID: 57, clubID: 12,
                                             console: true, registered: { _ in true })
    #expect(console == .liveConsole(clubID: 12, topicID: 57))
    #expect(L10Entry.resolve("club-topic-detail", hosted: true, live: true, topicID: 57, clubID: 12,
                             console: false, registered: { _ in true }) == .liveTopic(57))
    #expect(L10Entry.resolve("club-topic-detail", hosted: true, live: true, topicID: 57,
                             console: true, registered: { _ in true }) == .liveTopic(57))
    #expect(L10Entry.resolve("club-topic-story", hosted: true, live: true, topicID: 57, clubID: 12,
                             console: true, registered: { _ in true }) == .liveTopic(57))
    #expect(L10Entry.resolve("club-topic-detail", hosted: false, live: true, topicID: 57, clubID: 12,
                             console: true, registered: { _ in true }) == .preview)
}

/// Only the console keeps the club id; the story page and every other page still drop it.
@Test func onlyTheConsoleKeepsItsClub() {
    let pushed: [String: String] = ["topicId": "8", "clubId": "3", "teamId": "4"]
    #expect(L10Teams.rootParams("club-topic-detail", pushed) == ["topicId": "8", "clubId": "3"])
    #expect(L10Teams.rootParams("club-topic-story", pushed) == ["topicId": "8"])
    #expect(L10Teams.rootParams("team-detail", pushed) == ["teamId": "4"])
}

/// 创建队伍 opened from another page starts with the size and visibility it was given.
@Test func teamCreateKeepsItsStart() {
    let pushed: [String: String] = ["size": "4", "inviteOnly": "1", "teamId": "4"]
    #expect(L10Teams.rootParams("team-create", pushed) == ["size": "4", "inviteOnly": "1"])
}

/// A sign-up day is the server's own day: read from its text, so no phone time zone moves it.
@Test func trendDaysStayTheServersDays() {
    #expect(L10ConsoleRules.day("2026-12-20")?.month == 12)
    #expect(L10ConsoleRules.day("2026-12-20")?.day == 20)
    #expect(L10ConsoleRules.day("2026-01-01 00:00:00")?.day == 1)
    #expect(L10ConsoleRules.day("2026-13-01") == nil)
    #expect(L10ConsoleRules.dayText("2026-12-20").zh == "12月20日")
    #expect(L10ConsoleRules.dayText("2026-12-20").en == "Dec 20")
    #expect(L10ConsoleRules.dayText("soon").en == "soon")
}

/// A session's start reads `12月20日 19:30` / `Dec 20, 19:30`; a part that does not read is left out.
@Test func sessionStartsReadInBothLanguages() {
    #expect(L10ConsoleRules.whenText(date: "2026-12-20", time: "19:30:00")?.zh == "12月20日 19:30")
    #expect(L10ConsoleRules.whenText(date: "2026-12-20", time: "19:30")?.en == "Dec 20, 19:30")
    #expect(L10ConsoleRules.whenText(date: "2026-12-20", time: nil)?.en == "Dec 20")
    #expect(L10ConsoleRules.whenText(date: nil, time: "7:05")?.zh == "07:05")
    #expect(L10ConsoleRules.whenText(date: "later", time: "late") == nil)
}

/// The trend has one VoiceOver sentence; English counts go through cheinCount.
@Test func trendHasOneSpokenSentence() {
    let days: [L10TrendDay] = [L10TrendDay(date: "2026-12-20", count: 1), L10TrendDay(date: "2026-12-21", count: 3)]
    #expect(L10ConsoleRules.trendSpoken(days).en == "Sign-up trend. Dec 20: 1 sign-up. Dec 21: 3 sign-ups")
    #expect(L10ConsoleRules.trendSpoken(days).zh == "报名趋势，12月20日 1 人，12月21日 3 人")
}

/// Missing theme numbers are left out (场次 is always the count of the listed sessions), and an answer for an earlier
/// account, club, theme or attempt is dropped.
@Test func consoleNumbersAndLateAnswers() {
    let console: L10ThemeConsole = L10ThemeConsole(
        topicID: 57, name: "Theme",
        numbers: L10ThemeNumbers(stops: 6, waitingCheckin: nil, checkedByMe: 0),
        sessions: [L10ThemeSession(id: 1, name: "", date: nil, time: nil, place: "")])
    let cells: [L10ConsoleCell] = L10ConsoleRules.cells(console)
    #expect(cells.map(\.id) == ["sessions", "stops", "mine"])
    #expect(cells.map(\.value) == [1, 6, 0])
    #expect(cells.first?.spoken.en == "1 session")
    let shown: L10ConsoleKey = L10ConsoleKey(account: "7|1", clubID: 12, topicID: 57, attempt: 0)
    #expect(L10ConsoleRules.accepts(shown, current: shown, account: "7|1"))
    #expect(!L10ConsoleRules.accepts(L10ConsoleKey(account: "7|1", clubID: 12, topicID: 58, attempt: 0), current: shown, account: "7|1"))
    #expect(!L10ConsoleRules.accepts(L10ConsoleKey(account: "7|1", clubID: 11, topicID: 57, attempt: 0), current: shown, account: "7|1"))
    #expect(!L10ConsoleRules.accepts(shown, current: shown, account: nil))
}

@MainActor private final class ConsoleReader: L10ThemeConsoleData {
    var answers: [L10ThemeConsoleResult]
    init(_ answers: [L10ThemeConsoleResult]) { self.answers = answers }
    var themeConsoleAvailable: Bool { true }
    var themeConsoleAccount: String? { "7|1" }
    func themeConsole(clubID: Int, topicID: Int) async -> L10ThemeConsoleResult { answers.removeFirst() }
    func themeSignupTrend(clubID: Int, topicID: Int) async -> L10ThemeTrendResult { .loaded([]) }
}

/// A failed pull keeps the page that is shown and says so; a first read that fails shows the error page.
@MainActor @Test func aFailedPullKeepsTheConsole() async {
    let console: L10ThemeConsole = L10ThemeConsole(
        topicID: 57, name: "Theme", numbers: L10ThemeNumbers(stops: 6, waitingCheckin: 1, checkedByMe: 0), sessions: [])
    let key: L10ConsoleKey = L10ConsoleKey(account: "7|1", clubID: 12, topicID: 57, attempt: 0)
    let model: L10ConsoleModel = L10ConsoleModel()
    let reader: ConsoleReader = ConsoleReader([.loaded(console), .failed(offline: true), .loaded(console)])
    await model.load(key, data: reader)
    await model.load(key, data: reader)
    #expect(model.phase == .loaded(console))
    #expect(model.trend == .loaded([]))
    #expect(model.refreshFailed)
    await model.load(key, data: reader)
    #expect(!model.refreshFailed)
    let fresh: L10ConsoleModel = L10ConsoleModel()
    await fresh.load(key, data: ConsoleReader([.failed(offline: true)]))
    #expect(fresh.phase == .failed(offline: true))
}
