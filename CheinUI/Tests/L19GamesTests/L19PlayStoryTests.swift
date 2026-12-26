import Foundation
import Testing
@testable import L19Games

/// ui-1 play-story: the narration bar exists only for an https chapter recording, and the station finds its chapter.
@Suite struct L19PlayStoryTests {
    @Test func narrationKeepsOnlyHTTPS() {
        #expect(L19ChapterNarration(id: 1, title: "", rawURL: "https://example.com/a.m4a") != nil)
        #expect(L19ChapterNarration(id: 1, title: "", rawURL: "http://example.com/a.m4a") == nil)
        #expect(L19ChapterNarration(id: 1, title: "", rawURL: "  ") == nil)
        #expect(L19ChapterNarration(id: 1, title: "", rawURL: nil) == nil)
    }

    /// The length, when known before playing, lets the bar show 2:40 and the position line at once (phone A2 `.nar`).
    @Test @MainActor func narrationKeepsAUsableLength() throws {
        #expect(L19ChapterNarration(id: 1, title: "", rawURL: "https://example.com/a.m4a")?.seconds == nil)
        #expect(L19ChapterNarration(id: 1, title: "", rawURL: "https://example.com/a.m4a", seconds: 160)?.seconds == 160)
        #expect(L19ChapterNarration(id: 1, title: "", rawURL: "https://example.com/a.m4a", seconds: 0)?.seconds == nil)
        #expect(L19ChapterNarration(id: 1, title: "", rawURL: "https://example.com/a.m4a", seconds: .nan)?.seconds == nil)
        let narration = try #require(L19ChapterNarration(id: 1, title: "", rawURL: "https://example.com/a.m4a", seconds: 160))
        #expect(L19NarrationPlayer(narration: narration).duration == 160)
    }

    // Second round, point 7: a length the file told stays after the player is dropped (a failed start, stop), instead
    // of falling back to the server's nil; an unusable length is ignored.
    @Test @MainActor func narrationKeepsTheFoundLengthAfterTheDroppedPlayer() throws {
        let narration = try #require(L19ChapterNarration(id: 1, title: "", rawURL: "https://example.invalid/a.m4a"))
        let player = L19NarrationPlayer(narration: narration)
        #expect(player.duration == nil)
        player.recordLength(.nan)
        player.recordLength(0)
        #expect(player.duration == nil)
        player.recordLength(95)
        #expect(player.duration == 95)
        player.stop()
        #expect(player.duration == 95)
        #expect(player.position == 0)
    }

    @Test func stationFindsItsChapterNarration() throws {
        let narration = try #require(L19ChapterNarration(id: 7, title: "第二章", rawURL: "https://example.com/7.m4a"))
        let inChapter = L19PlayStation(id: 1, name: "", address: "", story: "", passed: "", done: false, locked: false, lockReason: nil, chapterID: 7)
        let elsewhere = L19PlayStation(id: 2, name: "", address: "", story: "", passed: "", done: false, locked: false, lockReason: nil, chapterID: 8)
        let noChapter = L19PlayStation(id: 3, name: "", address: "", story: "", passed: "", done: false, locked: false, lockReason: nil)
        let read = L19PlayRead(scope: .topic(1), title: "", summary: "", mode: .story, availability: .active,
                               stations: [inChapter, elsewhere, noChapter], doneCount: 0, activityID: nil, narrations: [narration])
        #expect(read.narration(for: inChapter) == narration)
        #expect(read.narration(for: elsewhere) == nil)
        #expect(read.narration(for: noChapter) == nil)
    }

    @Test func speedsAndClock() {
        #expect(L19NarrationPlayer.rates == [1, 1.25, 1.5])
        #expect(L19NarrationBar.rateText(1) == "1×")
        #expect(L19NarrationBar.rateText(1.25) == "1.25×")
        #expect(L19NarrationBar.clock(160) == "2:40")
        #expect(L19NarrationBar.clock(5) == "0:05")
    }

    // Review of a0cf510aa, must-fix 1: an ended branch hands over to the station page (base task still open).
    @Test func endedBranchOpensStationPage() {
        let ended = L19StoryForkRead(stationID: 1, title: "", body: "", options: [], ended: true)
        #expect(L19StoryForkPresentation.of(ended) == .stationPage)
        let station = L19PlayStation(id: 1, name: "", address: "", story: "", passed: "", done: false, locked: false, lockReason: nil, kit: true, fork: true, chapterID: 4)
        let closed = station.withoutFork()
        #expect(closed.fork == false && closed.kit && closed.chapterID == 4 && closed.id == 1)
    }

    // Must-fix 2: an unsettled choice locks the options; only the exact retry is offered.
    @Test func unsettledLocksOptions() {
        let options = [L19StoryForkOption(id: "a", text: "A"), L19StoryForkOption(id: "b", text: "B")]
        #expect(L19StoryForkPresentation.of(L19StoryForkRead(stationID: 1, title: "", body: "", options: options, unsettled: true)) == .card(locked: true))
        #expect(L19StoryForkPresentation.of(L19StoryForkRead(stationID: 1, title: "", body: "", options: options)) == .card(locked: false))
    }

    // Must-fix 3: a refusal shows the server's words even while the command stays pending for an exact retry.
    @Test func refusalWinsOverUnsettled() {
        #expect(L19StoryForkOutcome.settle(sent: false, refusal: "这条路还没开", stale: false, unavailable: false, unsettled: true) == .refused("这条路还没开"))
        #expect(L19StoryForkOutcome.settle(sent: false, refusal: nil, stale: false, unavailable: false, unsettled: true) == .unknown)
        #expect(L19StoryForkOutcome.settle(sent: false, refusal: nil, stale: true, unavailable: false, unsettled: false) == .conflict)
        #expect(L19StoryForkOutcome.settle(sent: true, refusal: nil, stale: false, unavailable: false, unsettled: false) == .moved)
        #expect(L19StoryForkOutcome.settle(sent: false, refusal: nil, stale: false, unavailable: true, unsettled: false) == .unavailable)
    }

    // One option is already selected; two or more wait for the player's pick.
    @Test func singleOptionIsPreselected() {
        let one = L19StoryForkRead(stationID: 1, title: "", body: "", options: [L19StoryForkOption(id: "a", text: "A")])
        let two = L19StoryForkRead(stationID: 1, title: "", body: "", options: [L19StoryForkOption(id: "a", text: "A"), L19StoryForkOption(id: "b", text: "B")])
        #expect(L19StoryForkCard.preselected(one) == "a")
        #expect(L19StoryForkCard.preselected(two) == nil)
    }

    // Review 1222, point 1: an ended branch is no longer a fork (station page, base task open, no entry card); a branch
    // read open and not chosen shows the entry card; a branch not read yet shows none.
    @Test func forkMemoryDrivesEntryCardAndStationPage() {
        func station(_ id: Int, fork: Bool = true, done: Bool = false, locked: Bool = false) -> L19PlayStation {
            L19PlayStation(id: id, name: "", address: "", story: "", passed: "", done: done, locked: locked, lockReason: nil, kit: true, fork: fork)
        }
        let read = L19PlayRead(scope: .topic(1), title: "", summary: "", mode: .story, availability: .active,
                               stations: [station(1), station(2), station(3), station(4, fork: false), station(5, done: true)],
                               doneCount: 1, activityID: nil)
        #expect(read.stations.allSatisfy { !$0.showsForkEntry })
        let marked = read.markingForks(ended: [1], open: [2, 4, 5])
        let byID = Dictionary(uniqueKeysWithValues: marked.stations.map { ($0.id, $0) })
        #expect(byID[1]?.fork == false && byID[1]?.kit == true && byID[1]?.showsForkEntry == false)
        #expect(byID[2]?.fork == true && byID[2]?.showsForkEntry == true)
        #expect(byID[3]?.showsForkEntry == false)
        #expect(byID[4]?.showsForkEntry == false)
        #expect(byID[5]?.showsForkEntry == false)
        #expect(read.markingForks(ended: [], open: []) == read)
    }

    // Point 1: an ended read wins over a locked one, and the card keeps a way to the other kits of the station.
    @Test func endedWinsAndOtherKitsStayReachable() {
        let ended = L19StoryForkRead(stationID: 1, title: "", body: "", options: [], ended: true, unsettled: true)
        #expect(L19StoryForkPresentation.of(ended) == .stationPage)
        let open = L19StoryForkRead(stationID: 1, title: "", body: "", options: [L19StoryForkOption(id: "a", text: "A")], otherKits: true)
        #expect(open.otherKits && L19StoryForkPresentation.of(open) == .card(locked: false))
    }

    // Point 3: an empty refusal still is a refusal (the card shows its own words), never "unknown".
    @Test func emptyRefusalIsStillRefused() {
        #expect(L19StoryForkOutcome.settle(sent: false, refusal: "", stale: false, unavailable: false, unsettled: true) == .refused(""))
    }

    // games-w4: the server's sentence on a Chinese page only; a kept command asks for a retry, not for another choice.
    @Test @MainActor func refusalIsInThePageLanguage() {
        #expect(L19StoryForkCard.refusal("这条路还没开", locked: true, lang: .zh) == "这条路还没开")
        #expect(L19StoryForkCard.refusal("这条路还没开", locked: false, lang: .en) == L19StoryForkCopy.refused.en)
        #expect(L19StoryForkCard.refusal("这条路还没开", locked: true, lang: .en) == L19StoryForkCopy.refusedLocked.en)
        #expect(L19StoryForkCard.refusal("", locked: true, lang: .zh) == L19StoryForkCopy.refusedLocked.zh)
        #expect(L19StoryForkCard.refusal("", locked: false, lang: .zh) == L19StoryForkCopy.refused.zh)
    }

    // games-w5: a stop without a name leaves no loose dot in the entry card.
    @Test @MainActor func forkEntryWithoutAName() {
        #expect(L19StoryForkEntry.title("弄堂口", lang: .zh) == "岔路 · 弄堂口")
        #expect(L19StoryForkEntry.title("", lang: .zh) == "岔路")
        #expect(L19StoryForkEntry.title("", lang: .en) == "Fork")
    }

    // Second round, point 6: an unsettled earlier choice opens with the option that command sent selected, when the
    // read knows it and it is still offered; otherwise nothing is selected (not even a single option).
    @Test func unsettledChoiceShowsTheSentOption() {
        let options = [L19StoryForkOption(id: "a", text: "A"), L19StoryForkOption(id: "b", text: "B")]
        let known = L19StoryForkRead(stationID: 1, title: "", body: "", options: options, unsettled: true, sentOptionID: "b")
        #expect(L19StoryForkPresentation.of(known) == .card(locked: true))
        #expect(L19StoryForkCard.preselected(known) == "b")
        let unknown = L19StoryForkRead(stationID: 1, title: "", body: "", options: options, unsettled: true)
        #expect(L19StoryForkCard.preselected(unknown) == nil)
        let gone = L19StoryForkRead(stationID: 1, title: "", body: "", options: options, unsettled: true, sentOptionID: "c")
        #expect(L19StoryForkCard.preselected(gone) == nil)
        let single = L19StoryForkRead(stationID: 1, title: "", body: "", options: Array(options.prefix(1)), unsettled: true)
        #expect(L19StoryForkCard.preselected(single) == nil)
    }

    // games-1224: a fork that is not done goes to the centred card; every other station (a done fork, a plain
    // station, a stop with no read) to its sheet. Never both at once.
    @Test func openForkGoesToTheCardEveryOtherStationToTheSheet() {
        func station(fork: Bool, done: Bool) -> L19PlayStation {
            L19PlayStation(id: 1, name: "", address: "", story: "", passed: "", done: done, locked: false, lockReason: nil, fork: fork)
        }
        #expect(L19LiveStopFlow.route(for: station(fork: true, done: false)) == .card)
        #expect(L19LiveStopFlow.route(for: station(fork: true, done: true)) == .sheet)
        #expect(L19LiveStopFlow.route(for: station(fork: false, done: false)) == .sheet)
        #expect(L19LiveStopFlow.route(for: nil) == .sheet)
        let stop = L19LiveStopRef(id: 1)
        var card = L19LiveStopFlow()
        card.opened(stop, station: station(fork: true, done: false))
        #expect(card.card(stop) == stop)
        #expect(card.sheet(stop) == nil)
        var sheet = L19LiveStopFlow()
        sheet.opened(stop, station: station(fork: false, done: false))
        #expect(sheet.card(stop) == nil)
        #expect(sheet.sheet(stop) == stop)
        #expect(!sheet.showsStationPage(stop))
        // Closing the card without a choice is the real end, once; nothing follows.
        card.cardLeaves(.closed)
        #expect(card.card(stop) == nil && card.sheet(stop) == nil)
        #expect(card.dismissed(stop) == 1)
        #expect(card.shown == nil)
        #expect(card.dismissed(nil) == nil)
    }

    // games-1224: the station's own page (branch ended, 这一站的其他内容) opens as a sheet only after the card's
    // cover has gone, for the same stop; the stop ends once, when that sheet closes.
    @Test func stationPageFollowsAfterTheCardClosed() {
        let stop = L19LiveStopRef(id: 4)
        let fork = L19PlayStation(id: 4, name: "", address: "", story: "", passed: "", done: false, locked: false, lockReason: nil, fork: true)
        var flow = L19LiveStopFlow()
        flow.opened(stop, station: fork)
        #expect(flow.card(stop) == stop)
        flow.cardLeaves(.stationPage)
        // While the card's cover goes away nothing else is presented.
        #expect(flow.card(stop) == nil)
        #expect(flow.sheet(stop) == nil)
        // The cover has gone: not the end; the station page follows.
        #expect(flow.dismissed(stop) == nil)
        #expect(flow.card(stop) == nil)
        #expect(flow.sheet(stop) == stop)
        #expect(flow.showsStationPage(stop))
        // A read that changes meanwhile does not swap the open presentation.
        flow.opened(stop, station: fork)
        #expect(flow.sheet(stop) == stop)
        // The station page closes (liveStop nil): the real end, once.
        #expect(flow.sheet(nil) == nil)
        #expect(flow.dismissed(nil) == 4)
        #expect(flow.dismissed(nil) == nil)
        // Closed while the card was leaving for the page: the page does not open for a closed stop.
        var closed = L19LiveStopFlow()
        closed.opened(stop, station: fork)
        closed.cardLeaves(.stationPage)
        #expect(closed.dismissed(nil) == 4)
        #expect(closed.sheet(stop) == nil)
    }
}
