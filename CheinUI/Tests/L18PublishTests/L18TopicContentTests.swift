import CheinDesign
import Foundation
import Testing
import CheinRoute
@testable import L18Publish

// publish-topic content: places → stops, template ids, every story block, meeting point, one country, and the
// place search never letting an older answer replace a newer one.

private typealias Chapter = TopicEditorScreen.Chapter
private typealias Stop = TopicEditorScreen.Stop
private typealias Block = TopicEditorScreen.Block
private typealias Ticket = TopicEditorScreen.Ticket

private func stop(_ id: String, _ name: String, lat: Double? = nil, lng: Double? = nil, country: String? = nil,
                  template: Int? = nil, game: String = "") -> Stop {
    Stop(id: id, name: name, addr: name + " 1", game: game, desc: "", visit: 0, radius: 300, photos: 0,
         latitude: lat, longitude: lng, countryCode: country, templateID: template)
}

private func block(_ id: String, _ type: String, text: String = "", node: String = "", url: String = "",
                   options: [String] = [], speaker: String = "") -> Block {
    Block(id: id, type: type, text: text, node: node, playing: false, img: 0, url: url,
          options: options.map { TopicEditorScreen.Fork(text: $0) }, speaker: speaker)
}

private func chapter(_ stops: [Stop], blocks: [Block], story: String = "") -> Chapter {
    // As stored (the opening and the first paragraph may differ): no setter runs.
    Chapter(id: "ch-1", title: "第一章", story: story, outro: "", reward: "", hostUnlock: false, ending: false, need: "all",
            minStops: 1, opening: false, audio: false, cover: nil, nodes: stops, blocks: blocks)
}

private func ticket(_ name: String, meeting: String) -> Ticket {
    Ticket(id: "k-" + name, name: name, price: 39, stock: 50, child: false, saleStart: "", saleEnd: "", note: "", meetingPoint: meeting)
}

// MARK: places → stops / nodes

@Test func topicPickedPlaceKeepsMapKitNumbersExactly() {
    let lat = 37.81993045012345
    let lng = -122.47825889987654
    let wire = L18TopicWire.stops(chapter([stop("n1", "Golden Gate Bridge", lat: lat, lng: lng, country: "US")], blocks: []))
    #expect(wire.count == 1)
    #expect(wire[0].id == "n1")
    #expect(wire[0].latitude == lat)
    #expect(wire[0].longitude == lng)
    #expect(wire[0].latitudeText == String(lat))
    #expect(wire[0].longitudeText == String(lng))
    #expect(Double(wire[0].latitudeText) == lat)
    #expect(Double(wire[0].longitudeText) == lng)
    #expect(wire[0].countryCode == "US")
}

@Test func topicTypedStopWithoutPickedPlaceHasNoCoordinates() {
    let wire = L18TopicWire.stops(chapter([stop("n1", "手写的地点")], blocks: []))
    #expect(wire[0].latitude == nil)
    #expect(wire[0].longitude == nil)
    #expect(wire[0].latitudeText == "")
    #expect(wire[0].longitudeText == "")
    #expect(wire[0].countryCode == nil)
    let gaps = L18TopicWire.gaps(chapters: [chapter([stop("n1", "手写的地点")], blocks: [])], tickets: [], freeExplore: false, templates: [:])
    #expect(gaps.contains(.stopLocation(chapter: 0, stop: "手写的地点")))
}

@Test func topicZeroCoordinatesCountAsNoPlace() {
    let wire = L18TopicWire.stops(chapter([stop("n1", "Null Island", lat: 0, lng: 0, country: "US")], blocks: []))
    #expect(wire[0].latitude == nil)
    #expect(wire[0].countryCode == nil)
    #expect(wire[0].latitudeText == "")
}

@Test func topicCountryCodeIsTwoCapitalLetters() {
    #expect(L18PublishPlace.normalizedCountry("US") == "US")
    #expect(L18PublishPlace.normalizedCountry("CN") == "CN")
    #expect(L18PublishPlace.normalizedCountry("us") == nil)
    #expect(L18PublishPlace.normalizedCountry("USA") == nil)
    #expect(L18PublishPlace.normalizedCountry("") == nil)
    #expect(L18PublishPlace.normalizedCountry(nil) == nil)
    #expect(L18PublishPlace(name: "A", address: "", latitude: 1, longitude: 1, countryCode: "u1").countryCode == nil)
}

// MARK: one country per route

private func draft(_ stops: [L18TopicStop]) -> L18TopicDraft {
    L18TopicDraft(name: "", about: "", categoryIDs: [], coverURL: nil, freeExplore: false, start: "", end: "", recruitDeadline: "",
                  chapters: [L18TopicChapter(title: "", story: "", stops: stops)], tickets: [])
}

@Test func topicSharedCountryAndMixedCountries() {
    let sf = L18TopicStop(name: "A", address: "", about: "", minutes: 30, id: "a", latitude: 37.8, longitude: -122.4, countryCode: "US")
    let ny = L18TopicStop(name: "B", address: "", about: "", minutes: 30, id: "b", latitude: 40.7, longitude: -74.0, countryCode: "US")
    let sh = L18TopicStop(name: "C", address: "", about: "", minutes: 30, id: "c", latitude: 31.2, longitude: 121.5, countryCode: "CN")
    let typed = L18TopicStop(name: "D", address: "", about: "", minutes: 30, id: "d")
    let unknownCountry = L18TopicStop(name: "E", address: "", about: "", minutes: 30, id: "e", latitude: 40.0, longitude: -75.0)

    let one = draft([sf, ny, typed])
    #expect(one.countryCode == "US")
    #expect(one.mixedCountries == false)

    let mixed = draft([sf, sh])
    #expect(mixed.countryCode == nil)
    #expect(mixed.mixedCountries == true)
    #expect(mixed.stopCountryCodes == ["US", "CN"])

    let none = draft([typed])
    #expect(none.countryCode == nil)
    #expect(none.mixedCountries == false)

    let partly = draft([sf, unknownCountry])
    #expect(partly.countryCode == nil)
    #expect(partly.mixedCountries == false)
}

@Test func topicMixedCountriesIsAGapBeforeSending() {
    let us = stop("n1", "Ferry Building", lat: 37.79, lng: -122.39, country: "US")
    let cn = stop("n2", "外滩", lat: 31.24, lng: 121.49, country: "CN")
    let gaps = L18TopicWire.gaps(chapters: [chapter([us, cn], blocks: [])], tickets: [], freeExplore: false, templates: [:])
    #expect(gaps.contains(.mixedCountries))
    let same = L18TopicWire.gaps(chapters: [chapter([us], blocks: [])], tickets: [], freeExplore: false, templates: [:])
    #expect(!same.contains(.mixedCountries))
}

// MARK: templates

@Test func topicTemplateIDsGoOnTheStop() {
    let chosen = stop("n1", "A", lat: 1, lng: 1, country: "US", template: 812, game: "Riddle walk")
    let none = stop("n2", "B", lat: 1, lng: 1, country: "US", template: 0)
    let wire = L18TopicWire.stops(chapter([chosen, none], blocks: []))
    #expect(wire[0].templateID == 812)
    #expect(wire[1].templateID == nil)
    let chapters = [chapter([chosen, none], blocks: []), chapter([stop("n3", "C", template: 812), stop("n4", "D", template: 90)], blocks: [])]
    #expect(L18TopicTemplates.chosenIDs(chapters) == [90, 812])
}

@Test func topicTemplateCheckAgainstTheOwnList() {
    let rows = [Studio2GameRef(templateID: 812, title: "Riddle walk", minutes: 20), Studio2GameRef(templateID: 90, title: "Photo hunt", status: .draft)]
    #expect(L18TopicTemplates.check(812, in: .loaded(rows)) == .ready)
    #expect(L18TopicTemplates.check(7, in: .loaded(rows)) == .missing)
    #expect(L18TopicTemplates.check(7, in: .empty) == .missing)
    #expect(L18TopicTemplates.check(812, in: .failed(message: "")) == .unknown)
    #expect(L18TopicTemplates.filter(rows, query: "photo").count == 1)
    #expect(L18TopicTemplates.filter(rows, query: " ").count == 2)
    // A failed read keeps a definite answer already held, by id only.
    let kept = L18TopicTemplates.verify(ids: [812, 7], answer: .failed(message: ""), current: [812: .ready])
    #expect(kept[812] == .ready)
    #expect(kept[7] == .unknown)
    let fresh = L18TopicTemplates.verify(ids: [812, 7], answer: .loaded(rows), current: [7: .unknown])
    #expect(fresh[812] == .ready)
    #expect(fresh[7] == .missing)
    #expect(L18TopicTemplates.line(rows[0]).mins == 20)
    #expect(L18TopicTemplates.mark(rows[1]).zh == "草稿")
}

@Test func topicDeletedTemplateIsShownMissingNotKept() {
    let deleted = stop("n1", "A", lat: 1, lng: 1, country: "US", template: 7, game: "Old game")
    let unchecked = stop("n2", "B", lat: 1, lng: 1, country: "US", template: 8, game: "New game")
    let sampleTitle = stop("n3", "C", lat: 1, lng: 1, country: "US", game: "细节观察")
    let gaps = L18TopicWire.gaps(chapters: [chapter([deleted, unchecked, sampleTitle], blocks: [])], tickets: [], freeExplore: false,
                                 templates: [7: .missing])
    #expect(gaps.contains(.templateMissing(chapter: 0, stop: "A")))
    #expect(gaps.contains(.templateUnconfirmed(chapter: 0, stop: "B")))
    #expect(gaps.contains(.templateUnconfirmed(chapter: 0, stop: "C")))
    let ready = L18TopicWire.gaps(chapters: [chapter([unchecked], blocks: [])], tickets: [], freeExplore: false, templates: [8: .ready])
    #expect(ready.isEmpty)
}

// MARK: story blocks

@Test func topicEveryBlockTypeMapsInOrder() {
    let stops = [stop("n1", "Ferry Building", lat: 37.79, lng: -122.39, country: "US", template: 5, game: "Riddle")]
    let blocks = [
        block("b1", "text", text: "Fog rolls in."),
        block("b2", "game", node: "Ferry Building"),
        block("b3", "image", url: "https://img.example/1.jpg"),
        block("b4", "audio", url: "https://img.example/1.m4a"),
        block("b5", "branch", text: "Which way?", options: ["North", "South"]),
        block("b6", "dialogue", text: "Over here.", speaker: "Guide"),
        block("b7", "divider")
    ]
    let wire = L18TopicWire.story(chapter(stops, blocks: blocks), index: 0)
    #expect(wire.gaps.isEmpty)
    #expect(wire.blocks.map { $0.kind.rawValue } == ["text", "node", "image", "audio", "branch", "line", "divider"])
    #expect(wire.blocks[0].content == "Fog rolls in.")
    #expect(wire.blocks[1].stopID == "n1")
    #expect(wire.blocks[2].url == "https://img.example/1.jpg")
    #expect(wire.blocks[3].url == "https://img.example/1.m4a")
    #expect(wire.blocks[4].content == "Which way?")
    #expect(wire.blocks[4].options == [L18TopicStoryBlock.Option(text: "North"), L18TopicStoryBlock.Option(text: "South")])
    #expect(wire.blocks[5].speaker == "Guide")
    #expect(wire.blocks[5].content == "Over here.")
    let voiced = L18TopicWire.story(chapter(stops, blocks: [block("d1", "line", text: "Hi.", url: "https://img.example/hi.m4a", speaker: "Guide")]), index: 0)
    #expect(voiced.blocks[0].url == "https://img.example/hi.m4a")
    #expect(voiced.gaps.isEmpty)
    #expect(L18TopicStoryBlock.Kind.allCases.count == 9)
    var grid = block("grid", "gallery")
    grid.layout = 9
    grid.images = (1...9).map { L18StoryPhoto(url: "media-asset:\($0)") }
    var album = block("album", "dream", text: "《最后一件失物》")
    album.images = [L18StoryPhoto(url: "media-asset:1", line: "一")]
    var dialogue = block("line", "line", text: "一", speaker: "player")
    dialogue.replies = [" 一 ", "", "二"]
    let groups = L18TopicWire.story(chapter([], blocks: [grid, album, dialogue]), index: 0)
    #expect(groups.gaps.isEmpty)
    #expect(groups.blocks.map(\.kind) == [.gallery, .dream, .line])
    #expect(groups.blocks.first?.layout == 9)
    #expect(groups.blocks.first?.images == grid.images)
    #expect(groups.blocks[1].images == album.images)
    #expect(groups.blocks.last?.replies == ["一", "二"])

    let sent = L18TopicWire.chapter(chapter(stops, blocks: blocks), index: 0, freeExplore: false)
    #expect(sent.blocks == wire.blocks)
    #expect(sent.story == "Fog rolls in.")
    #expect(sent.stops[0].templateID == 5)
}

@Test func topicBlocksThatCannotBeSentAreGapsNotDrops() {
    let stops = [stop("n1", "A", lat: 1, lng: 1, country: "US")]
    let blocks = [
        block("b1", "text", text: "Start."),
        block("b2", "image"),
        block("b3", "audio", text: "钟声采样.m4a"),
        block("b4", "branch", text: "往哪边走？"),
        block("b5", "dialogue", text: "Hi."),
        block("b6", "game", node: "Gone"),
        block("b7", "game", node: "A"),
        block("b8", "game", node: "A"),
        block("b9", "poll")
    ]
    let wire = L18TopicWire.story(chapter(stops, blocks: blocks), index: 2)
    #expect(wire.gaps.contains(.imageNotUploaded(chapter: 2)))
    #expect(wire.gaps.contains(.audioNotUploaded(chapter: 2)))
    #expect(wire.gaps.contains(.branchOptions(chapter: 2)))
    #expect(wire.gaps.contains(.dialogueSpeaker(chapter: 2)))
    #expect(wire.gaps.contains(.staleStop(chapter: 2)))
    #expect(wire.gaps.contains(.repeatedStop(chapter: 2)))
    #expect(wire.gaps.contains(.unsupportedBlock(chapter: 2)))
    // The image, audio, branch and dialogue stay in the flow (the page refuses to send, nothing is cut out).
    #expect(wire.blocks.map { $0.kind.rawValue } == ["text", "image", "audio", "branch", "line", "node"])
}

@Test func topicForkSendsQuestionOptionsAndWhereEachLeads() {
    var first = Chapter.fresh(id: "ch-a", title: "第一章")
    let second = Chapter.fresh(id: "ch-b", title: "第二章")
    var fork = block("f1", "branch", text: " Which way? ")
    fork.options = [TopicEditorScreen.Fork(text: "Stay"), TopicEditorScreen.Fork(text: "Leave", target: "end"),
                    TopicEditorScreen.Fork(text: "Jump", target: "ch-b")]
    first.blocks = [block("b1", "text", text: "Start."), fork]
    let ids = [first.id, second.id]
    let wire = L18TopicWire.story(first, index: 0, chapterIDs: ids)
    #expect(wire.gaps.isEmpty)
    #expect(wire.blocks[1].content == "Which way?")
    #expect(wire.blocks[1].options.map { $0.to } == ["continue", "end", "chapter:2"])
    #expect(wire.blocks[1].options.map { $0.text } == ["Stay", "Leave", "Jump"])

    // The chapter it leads to is gone: listed, not silently turned into 继续本章.
    let gone = L18TopicWire.story(first, index: 0, chapterIDs: [first.id])
    #expect(gone.gaps.contains(.forkTarget(chapter: 0)))
    // Its own chapter is not a destination.
    #expect(L18TopicWire.forkDestination("ch-a", chapterIDs: ids, current: 0) == nil)
    #expect(L18TopicWire.forkDestination("ch-a", chapterIDs: ids, current: 1) == "chapter:1")
}

@Test func topicForkNeedsAQuestionAndTwoOrThreeFilledOptions() {
    var fork = block("f1", "branch", text: "Which way?", options: ["North", "South"])
    #expect(L18TopicWire.forkComplete(fork))
    fork.options = [TopicEditorScreen.Fork(text: "North")]
    #expect(!L18TopicWire.forkComplete(fork))
    fork.options = [TopicEditorScreen.Fork(text: "North"), TopicEditorScreen.Fork(text: " ")]
    #expect(!L18TopicWire.forkComplete(fork))
    fork.options = Array(repeating: TopicEditorScreen.Fork(text: "A"), count: 4)
    #expect(!L18TopicWire.forkComplete(fork))
    fork.options = [TopicEditorScreen.Fork(text: "A"), TopicEditorScreen.Fork(text: "B")]
    fork.text = ""
    #expect(!L18TopicWire.forkComplete(fork))
}

@Test func topicOpeningLineIsSentOnce() {
    let stops = [stop("n1", "A", lat: 1, lng: 1, country: "US")]
    let repeated = L18TopicWire.story(chapter(stops, blocks: [block("b1", "text", text: "Same."), block("b2", "game", node: "A")], story: "Same."), index: 0)
    #expect(repeated.blocks.map { $0.kind.rawValue } == ["text", "node"])
    let separate = L18TopicWire.story(chapter(stops, blocks: [block("b1", "text", text: "Body."), block("b2", "game", node: "A")], story: "Opening."), index: 0)
    #expect(separate.blocks.map { $0.content } == ["Opening.", "Body.", ""])
    let empty = L18TopicWire.story(chapter(stops, blocks: [block("b1", "text", text: "  "), block("b2", "divider")]), index: 0)
    #expect(empty.blocks.map { $0.kind.rawValue } == ["divider"])
}

@Test func topicFreeExploreSendsTextOnlyAndFlagsTheRest() {
    let stops = [stop("n1", "A", lat: 1, lng: 1, country: "US")]
    let plain = L18TopicWire.freeExploreStory(chapter(stops, blocks: [block("b1", "text", text: "One."), block("b2", "game", node: "A"), block("b3", "text", text: "Two.")], story: "Opening."), index: 0)
    #expect(plain.story == "Opening.\nOne.\nTwo.")
    #expect(plain.gaps.isEmpty)
    let rich = L18TopicWire.freeExploreStory(chapter(stops, blocks: [block("b1", "text", text: "One."), block("b2", "divider")]), index: 1)
    #expect(rich.gaps == [.freeExploreBlock(chapter: 1)])
    let sent = L18TopicWire.chapter(chapter(stops, blocks: [block("b1", "text", text: "One.")]), index: 0, freeExplore: true)
    #expect(sent.blocks.isEmpty)
}

@Test func topicStoryAudioIsMP3M4AOrAACUpTo10MB() {
    #expect(L18TopicAudio.fileType("bell.M4A") == "m4a")
    #expect(L18TopicAudio.fileType("bell.mp3") == "mp3")
    #expect(L18TopicAudio.fileType("bell.wav") == nil)
    #expect(L18TopicAudio.mime("m4a") == "audio/mp4")
    #expect(L18TopicAudio.refusal(fileName: "bell.aac", byteCount: 1_024) == nil)
    #expect(L18TopicAudio.refusal(fileName: "bell.aac", byteCount: L18TopicAudio.maximumBytes + 1) == .size)
    #expect(L18TopicAudio.refusal(fileName: "bell.ogg", byteCount: 1_024) == .kind)
    #expect(L18TopicAudio.refusal(fileName: "bell.mp3", byteCount: 0) == .size)
}

// MARK: minutes, 序章, 结局

@Test func topicMinutesComeFromTheTemplateNotTheVisitMethod() {
    var scan = stop("n1", "A", lat: 1, lng: 1, country: "US", template: 5)
    scan.visit = 2
    #expect(L18TopicWire.stops(chapter([scan], blocks: []))[0].minutes == 30)
    scan.templateMinutes = 45
    #expect(L18TopicWire.stops(chapter([scan], blocks: []))[0].minutes == 45)
}

@Test func topicOpeningChapterSendsStoryGamesWithoutPlaces() {
    var prologue = Chapter.fresh(id: "ch-0", title: "序章", opening: true)
    prologue.nodes = [stop("n1", "Letter", template: 9, game: "Cipher"), stop("n2", "Map", template: 10, game: "Puzzle")]
    prologue.blocks = [block("b1", "text", text: "It begins."), block("b2", "game", node: "Letter")]
    let wire = L18TopicWire.chapter(prologue, index: 0, freeExplore: false, chapterIDs: [prologue.id])
    #expect(wire.opening)
    #expect(!wire.ending)
    #expect(wire.blocks.map { $0.kind.rawValue } == ["text", "node", "node"])
    #expect(wire.blocks.map { $0.locationRequired } == [nil, false, false])
    #expect(wire.blocks.map { $0.stopID } == ["", "n1", "n2"])
    #expect(wire.stops.map { $0.latitudeText } == ["", ""])
    let gaps = L18TopicWire.gaps(chapters: [prologue], tickets: [], freeExplore: false, templates: [9: .ready, 10: .ready])
    #expect(gaps.isEmpty)

    var placed = prologue
    placed.nodes = [stop("n1", "Letter", lat: 1, lng: 1, country: "US"), stop("n2", "Map", template: 10)]
    let wrong = L18TopicWire.gaps(chapters: [Chapter.fresh(id: "ch-1", title: "第一章"), placed], tickets: [], freeExplore: false, templates: [10: .ready])
    #expect(wrong.contains(.openingFirst(chapter: 1)))
    #expect(wrong.contains(.openingPlace(chapter: 1, stop: "Letter")))
    #expect(wrong.contains(.openingTemplate(chapter: 1, stop: "Letter")))
    #expect(!wrong.contains(.stopLocation(chapter: 1, stop: "Map")))
}

@Test func topicEndingChapterIsTheOneFallbackWithoutStops() {
    var ending = Chapter.fresh(id: "ch-9", title: "结局")
    ending.ending = true
    let wire = L18TopicWire.chapter(ending, index: 1, freeExplore: false)
    #expect(wire.ending)
    #expect(!wire.opening)
    #expect(L18TopicWire.gaps(chapters: [ending], tickets: [], freeExplore: false, templates: [:]).isEmpty)

    var crowded = ending
    crowded.nodes = [stop("n1", "A", lat: 1, lng: 1, country: "US")]
    var second = ending
    second.id = "ch-10"
    let gaps = L18TopicWire.gaps(chapters: [crowded, second], tickets: [], freeExplore: false, templates: [:])
    #expect(gaps.contains(.endingStops(chapter: 0)))
    #expect(gaps.contains(.oneEnding))
    let free = L18TopicWire.gaps(chapters: [ending], tickets: [], freeExplore: true, templates: [:])
    #expect(free.contains(.freeExploreBookend(chapter: 0)))
}

// MARK: 通行证 route

@Test func topicPassRouteFollowsThePlacesElseTheMarket() {
    #expect(L18TopicPass.country(placeCodes: [], storefront: "US") == "US")
    #expect(L18TopicPass.country(placeCodes: ["CN"], storefront: "US") == "CN")
    #expect(L18TopicPass.country(placeCodes: ["US"], storefront: "CN") == "US")
    #expect(L18TopicPass.country(placeCodes: [], storefront: nil) == nil)
    #expect(L18TopicPass.isPassRoute(country: "US"))
    #expect(L18TopicPass.isPassRoute(country: "JP"))
    #expect(!L18TopicPass.isPassRoute(country: "CN"))
    #expect(!L18TopicPass.isPassRoute(country: nil))
    let chapters = [chapter([stop("n1", "Pier", lat: 37.8, lng: -122.4, country: "US"), stop("n2", "Typed")], blocks: [])]
    #expect(L18TopicWire.placeCountries(chapters) == ["US"])
}

@Test func topicPassDefaultsAndEndOfSale() {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = L18TopicPass.chinaTime
    let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 22, hour: 16))!
    let dates = L18TopicPass.defaultDates(now: now, calendar: calendar)
    #expect(dates.start == "2026-12-22 00:00")
    #expect(dates.end == "2027-12-22 23:59")
    #expect(L18TopicPass.saleEndIsAhead(end: dates.end, now: now))
    #expect(L18TopicPass.saleEndIsAhead(end: "2026-12-22", now: now))
    #expect(!L18TopicPass.saleEndIsAhead(end: "2026-12-21 23:59", now: now))
    #expect(!L18TopicPass.saleEndIsAhead(end: "", now: now))
    // A phone in Los Angeles late on 22 Dec: it is already 23 Dec in China, and the dates are China days.
    var losAngeles = Calendar(identifier: .gregorian)
    losAngeles.timeZone = TimeZone(identifier: "America/Los_Angeles")!
    let late = losAngeles.date(from: DateComponents(year: 2026, month: 12, day: 22, hour: 23, minute: 30))!
    let fromLA = L18TopicPass.defaultDates(now: late, calendar: losAngeles)
    #expect(fromLA.start == "2026-12-23 00:00")
    #expect(fromLA.end == "2027-12-23 23:59")
}

@Test func topicPassRouteSkipsTicketsAndRefusesFreeExplore() {
    let pier = stop("n1", "Pier", lat: 37.8, lng: -122.4, country: "US")
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    let typed = [ticket("早鸟票", meeting: "")]
    let city = L18TopicWire.gaps(chapters: [chapter([pier], blocks: [])], tickets: typed, freeExplore: false, templates: [:],
                                 pass: true, end: "2099-01-01 00:00", now: now)
    #expect(city.isEmpty)
    let free = L18TopicWire.gaps(chapters: [chapter([pier], blocks: [])], tickets: [], freeExplore: true, templates: [:],
                                 pass: true, end: "2000-01-01 00:00", now: now)
    #expect(free.contains(.passCityOnly))
    #expect(free.contains(.passSaleEnd))
    #expect(L18TopicGap.passSaleEnd.key == "dates")
}

// MARK: meeting point

@Test func topicMeetingPointGoesOnCityTickets() {
    let city = L18TopicWire.ticket(ticket("标准票", meeting: "  Ferry Building  "), freeExplore: false)
    #expect(city.meetingPoint == "Ferry Building")
    let free = L18TopicWire.ticket(ticket("标准票", meeting: "Ferry Building"), freeExplore: true)
    #expect(free.meetingPoint == "")
    let gaps = L18TopicWire.gaps(chapters: [], tickets: [ticket("早鸟票", meeting: ""), ticket("标准票", meeting: "Pier 1")], freeExplore: false, templates: [:])
    #expect(gaps == [.meetingPoint(ticket: "早鸟票")])
    #expect(gaps[0].key == "tickets")
    let freeGaps = L18TopicWire.gaps(chapters: [], tickets: [ticket("早鸟票", meeting: "")], freeExplore: true, templates: [:])
    #expect(freeGaps.isEmpty)
}

@Test func topicGapLabelsAreBilingual() {
    let title: (Int) -> CheinCopy = { CheinCopy(zh: "第\($0 + 1)章", en: "Chapter \($0 + 1)") }
    let label = L18TopicGap.imageNotUploaded(chapter: 0).label(chapterTitle: title)
    #expect(label.zh == "第1章 的图片未上传")
    #expect(label.en == "Chapter 1: image not uploaded")
    #expect(L18TopicGap.mixedCountries.label(chapterTitle: title).zh == "地点须在同一国家或地区")
}

// MARK: place search

@MainActor
private final class SlowPlaces {
    var waiting: [String: CheckedContinuation<CheinLoad<[L18PublishPlace]>, Never>] = [:]
    var asked: [String] = []

    func search(_ query: String) async -> CheinLoad<[L18PublishPlace]> {
        asked.append(query)
        return await withCheckedContinuation { continuation in
            MainActor.assumeIsolated { self.waiting[query] = continuation }
        }
    }

    func answer(_ query: String, _ result: CheinLoad<[L18PublishPlace]>) {
        waiting.removeValue(forKey: query)?.resume(returning: result)
    }
}

@MainActor
private func settle(_ done: () -> Bool) async {
    for _ in 0..<2_000 {
        if done() { return }
        await Task.yield()
    }
}

@MainActor
@Test func topicPlaceSearchIgnoresALateOlderAnswer() async {
    let fake = SlowPlaces()
    let search = L18TopicPlaceSearch(pause: 0)
    let run: L18TopicPlaceSearch.Search = { await fake.search($0) }
    let bridge = L18PublishPlace(name: "Golden Gate Bridge", address: "San Francisco, CA", latitude: 37.8199, longitude: -122.4783, countryCode: "US")
    let park = L18PublishPlace(name: "Golden Gate Park", address: "San Francisco, CA", latitude: 37.7694, longitude: -122.4862, countryCode: "US")

    search.update("Golden", search: run)
    #expect(search.phase == .searching)
    await settle { fake.waiting["Golden"] != nil }
    search.update("Golden Gate Bridge", search: run)
    await settle { fake.waiting["Golden Gate Bridge"] != nil }

    fake.answer("Golden Gate Bridge", .loaded([bridge]))
    await settle { search.finished >= 1 }
    #expect(search.phase == .loaded([bridge]))

    // The older search answers last: it must not replace the newer list.
    fake.answer("Golden", .loaded([park]))
    await settle { search.finished >= 2 }
    #expect(search.phase == .loaded([bridge]))
    #expect(search.query == "Golden Gate Bridge")
}

@MainActor
@Test func topicPlaceSearchWaitsForTypingToPause() async {
    let fake = SlowPlaces()
    let search = L18TopicPlaceSearch(pause: 50_000_000)
    let run: L18TopicPlaceSearch.Search = { await fake.search($0) }
    search.update("Pier", search: run)
    search.update("Pier 39", search: run)
    await settle { fake.waiting["Pier 39"] != nil }
    try? await Task.sleep(nanoseconds: 120_000_000)
    #expect(fake.asked == ["Pier 39"])
    fake.answer("Pier 39", .empty)
    await settle { search.finished >= 2 }
    #expect(search.phase == .empty)
}

@MainActor
@Test func topicPlaceSearchDropsResultsWithoutCoordinates() async {
    let fake = SlowPlaces()
    let search = L18TopicPlaceSearch(pause: 0)
    let run: L18TopicPlaceSearch.Search = { await fake.search($0) }
    search.update("Somewhere", search: run)
    await settle { fake.waiting["Somewhere"] != nil }
    fake.answer("Somewhere", .loaded([L18PublishPlace(name: "Somewhere", address: "")]))
    await settle { search.finished >= 1 }
    #expect(search.phase == .empty)

    search.update("Offline", search: run)
    await settle { fake.waiting["Offline"] != nil }
    fake.answer("Offline", .failed(message: L18PublishPlace.networkFailure))
    await settle { search.finished >= 2 }
    #expect(search.phase == .failed(network: true))

    search.cancel()
    #expect(search.phase == .idle)
}

// MARK: the opening

/// The 开场白 and the story flow's first paragraph are one text: typed, changed or removed, it is sent once.
@MainActor @Test func theOpeningIsSentOnceHoweverItIsEdited() {
    var typed = Chapter.fresh(id: "c1", title: "第一章")
    for text in ["老", "老城", "老城厢的门牌藏着年份。"] { typed.blocks[0].text = text }
    #expect(typed.story == "老城厢的门牌藏着年份。")
    #expect(L18TopicWire.story(typed, index: 0).blocks.map(\.content) == ["老城厢的门牌藏着年份。"])
    typed.blocks.append(block("b2", "text", text: "第二段。"))
    typed.blocks.remove(at: 0)
    #expect(L18TopicWire.story(typed, index: 0).blocks.map(\.content) == ["第二段。"])

    var changed = Chapter.fresh(id: "c2", title: "第二章")
    changed.story = "旧的开场白。"
    changed.story = "新的开场白。"
    #expect(L18TopicWire.story(changed, index: 0).blocks.map(\.content) == ["新的开场白。"])

    // A draft of an older build that kept only the first letters.
    let stored = chapter([], blocks: [block("b1", "text", text: "老城厢的门牌藏着年份。")], story: "老")
    #expect(L18TopicWire.story(stored, index: 0).blocks.map(\.content) == ["老城厢的门牌藏着年份。"])
}
