let title = "最后一件失物"
let on = L19FinishedPassport.usesReader
precondition(on(true, false, true, false) && on(true, false, false, true))
precondition(!on(false, false, true, false) && !on(true, true, true, true))
precondition(Live.plainStory(.off, mode: .story) && !Live.plainStory(nil, mode: .story))
precondition(!Live.plainStory(.off, mode: .free))
func station(_ id: Int, _ kit: String?) -> L19PlayStation {
    .init(id: id, name: title, address: "", story: "", passed: "", done: false, locked: false,
          lockReason: nil, kit: true, chapterID: 1, questionKit: kit)
}
precondition(!StoryTrail.active(topic: 9_920_001, carol: false))
precondition(!StoryTrail.active(topic: 1, carol: true))
let a = station(11, "qa"), b = station(12, "match")
for kit in ["qa", "sort", "branch", "match", "classify", "hangman"] {
    precondition(L19QuestionRoute.of(station(1, kit), canSubmit: true) == .question(.kit))
    precondition(L19QuestionRoute.of(station(1, kit), canSubmit: false) == .old)
}
precondition(L19QuestionRoute.ready.count == 7)
precondition(L19QuestionRoute.of(station(1, nil), canSubmit: true) == .old)
precondition(Live.numbers([a, b], run: nil) == [11: 1, 12: 2])
let entries = [L19ChapterEntry(key: "a", pieces: [.text(title, speaker: nil)]),
               .init(key: "stop", station: 11), .init(key: "b", pieces: [.text(title, speaker: nil)])]
for open in [true, false] {
    let chapter = L19PlayChapter(id: 1, number: 1, title: title, text: title, pictureURL: nil,
                                 narration: nil, open: open, entries: entries)
    let rows = Live.text(chapter) { [StoryBlock(id: String($0), kind: .stop(.init(id: 1, name: title, state: .open)))] }
    precondition(rows.map(\.id) == (open ? ["1/a", "11", "1/b"] : []))
    let visible = StoryTrail.visible(.init(id: "1", number: 1, name: title, blocks: rows))
    precondition(visible.blocks.count == (open ? 2 : 0))
}
var tools = StoryToolsRead(scope: "user", topic: title, stops: (1...3).map {
    StoryToolsStop(id: $0, name: title, done: true)
})
tools.sessionID = "7"
let map = [11: 2, 12: 4, 13: 8]
func bound() -> StoryToolsRead? {
    L19FinishedPassport.bind(tools, stations: [11, 12, 13], numbers: map, session: "7", run: nil)
}
precondition(L19FinishedPassport.bind(tools, stations: [11], numbers: map, session: "7", run: nil) == nil)
precondition(L19FinishedPassport.bind(tools, stations: [11,12,13], numbers: map, session: "8", run: nil) == nil)
var otherRun = Samples.run("圆满")
otherRun.sessionId = "dice"
precondition(L19FinishedPassport.bind(tools, stations: [11,12,13], numbers: map, session: "7", run: otherRun) == nil)
var diceTools = tools
diceTools.sessionID = "dice"
precondition(L19FinishedPassport.bind(diceTools, stations: [11,12,13], numbers: map, session: "7", run: otherRun)?.journalScope == diceTools.journalScope)
var plainHost = StoryHost()
plainHost.landed(.off, chapters: [.init(id: "1", number: 1, name: title, blocks: [])], finished: true, hasOpened: true)
precondition(plainHost.stage == .ending)
plainHost.openCard()
precondition(plainHost.stage == .card)
for hints: [String]? in [nil, [], ["1"]] {
    tools.tripNodes = [1: .init(usedHints: hints, doneAt: 2000),
                       2: .init(usedHints: [], completionMode: "SKIPPED"),
                       3: .init(usedHints: [], doneAt: 1000)]
    let data = bound()!
    precondition(data.journalScope == tools.journalScope)
    let trip = StoryTrip(data, finished: true, run: nil, completedStops: [2,4,8]) { _ in nil }!
    precondition(trip.stamps.map(\.id) == [8,2])
    precondition(trip.read.stops.last?.hints == hints)
    // panel-run requires an explicit swaps === 0. A plain trip has no swaps field.
    precondition(!trip.recap.chips.contains(.noHint))
    var dice = Samples.run("圆满")
    dice.swaps = 0
    dice.side?.hints = []
    let rolled = StoryTrip(data, finished: true, run: dice) { _ in nil }!
    precondition(rolled.recap.chips.contains(.noHint) == (hints == []))
    var passport = StoryPassportFlow(book: trip.book, hasMap: !trip.positions.isEmpty, sealed: false)
    precondition(passport.stage == .card)
    passport.advance()
    precondition(passport.stage == .book && !passport.finish())
    precondition(passport.stamp(at: 0) && !passport.stamp(at: 0))
    passport.close(at: 1)
    precondition(passport.finish() && !passport.finish())
}
print("PASS live host chapter projection, question routing, session isolation, hint records, passport and wallet")
