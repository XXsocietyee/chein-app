import Foundation
import Testing
@testable import L03RoamLive

enum L03RoamLiveContract {
    static let ids = [
        "roam-start",
        "roam-session",
        "roam-map",
        "roam-nearby",
        "poi-detail",
        "official-routes",
        "official-route",
        "place-card"
    ]
}

@Test func listsEveryAssignedPageInOrder() {
    #expect(L03RoamLive.pages.map(\.id) == L03RoamLiveContract.ids)
}

@Test func everyPageDeclaresStates() {
    #expect(L03RoamLive.pages.count == L03RoamLiveContract.ids.count)
    for page in L03RoamLive.pages {
        #expect(page.states.isEmpty == false)
        #expect(page.title.isEmpty == false)
    }
}

@Test func l03Host() {
    for id in ["roam-map", "roam-start", "official-routes"] {
        #expect(L03Entry.resolve(id, hosted: true) == .session(id))
    }
    #expect(L03Entry.resolve("roam-session", hosted: true) == .session("roam-start"))
    #expect(L03Entry.resolve("poi-detail", hosted: true) == .missingPOI)
    #expect(L03Entry.resolve("official-route", hosted: true) == .missingRoute)
    for id in L03RoamLiveContract.ids {
        #expect(L03Entry.resolve(id, hosted: false) == .local)
    }
    // Signed in with live data: only the walk itself stays on the app's walk recorder.
    for id in ["roam-map", "roam-start", "official-routes", "official-route", "roam-nearby"] {
        #expect(L03Entry.resolve(id, hosted: true, live: true) == .local)
    }
    #expect(L03Entry.resolve("roam-session", hosted: true, live: true) == .session("roam-start"))
    #expect(L03Entry.resolve("poi-detail", hosted: true, live: true) == .missingPOI)
    // std-roam-1223: with the node read registered, poi-detail is the native page reading the place from its id.
    #expect(L03Entry.resolve("poi-detail", hosted: true, poi: true) == .local)
    #expect(L03Entry.resolve("poi-detail", hosted: true, live: true, poi: true) == .local)
    // Live walk registered (and the rollback switch off): the walk is native too.
    #expect(L03Entry.resolve("roam-session", hosted: true, live: true, walk: true) == .local)
    #expect(L03Entry.resolve("roam-session", hosted: false, live: true, walk: true) == .local)
}

/// poi-detail takes the node id from `id` (or the mini-program's `poiId`); a non-numeric id is not a node.
@Test func poiDetailReadsTheNodeFromItsParam() {
    #expect(L03PlaceDetailWire.param(["id": "42"]) == "42")
    #expect(L03PlaceDetailWire.param(["poiId": "7"]) == "7")
    #expect(L03PlaceDetailWire.param(["id": "", "poiId": "7"]) == "7")
    #expect(L03PlaceDetailWire.param([:]) == nil)
    #expect(L03PlaceDetailWire.poiID("42") == 42)
    #expect(L03PlaceDetailWire.poiID(" 42 ") == 42)
    #expect(L03PlaceDetailWire.poiID("p1") == nil)
    #expect(L03PlaceDetailWire.poiID("0") == nil)
    #expect(L03PlaceDetailWire.poiID(nil) == nil)
}

@MainActor @Test func poiDetailLiveAsksTheServerOnlyForANodeID() async {
    var asked: [Int] = []
    let place = L03LivePlaceDetail(
        id: 42, name: "河畔咖啡", merchantName: " ", address: "南苏州路", description: nil, tags: ["咖啡", ""],
        challengeTitle: nil, completed: false, pendingRedeem: false, favourited: true, rating: nil,
        latitude: 31.2, longitude: 121.4
    )
    let live = L03PlaceDetailLive { id in
        asked.append(id)
        return id == 42 ? .loaded(place) : .notFound
    }
    #expect(await live.place(id: "p1") == .notFound)
    #expect(asked.isEmpty)
    #expect(await live.place(id: "42") == .loaded(place))
    #expect(asked == [42])
    // Blank values are left out, never shown as empty rows.
    #expect(place.merchantName == nil)
    #expect(place.tags == ["咖啡"])
    #expect(place.located)
}

/// std-poi-detail-1223: the parts keep only what the server sent; a blank feature, an http photo, a zero radius and a
/// choice without options are left out or fall back, never shown as invented values.
@Test func poiDetailPartsLeaveOutWhatTheServerDidNotSend() throws {
    let photo = try #require(URL(string: "https://img.example/a.jpg"))
    let plain = try #require(URL(string: "http://img.example/b.jpg"))
    let merchant = L03LiveMerchant(
        id: 9, name: " ", business: .unknown, hours: "", cityRole: nil, tags: ["", "咖啡"], categories: [" "],
        charge: .unknown, address: nil, photos: [plain, photo], storyTitle: nil, story: "  ", featuredName: " ",
        featured: .activity(5)
    )
    #expect(merchant.name == nil)
    #expect(merchant.hours == nil)
    #expect(merchant.tags == ["咖啡"])
    #expect(merchant.categories.isEmpty)
    #expect(merchant.photos == [photo])
    #expect(merchant.story == nil)
    #expect(merchant.featuredName == nil)
    #expect(merchant.featured == .nothing)

    let choice = L03CheckInRule(method: .choice, photoFirst: false, question: " ", options: [], photoNote: nil, radiusMeters: 0)
    #expect(choice.method == .plain)
    #expect(choice.question == nil)
    #expect(choice.radiusMeters == nil)
    #expect(choice.challengeParts.isEmpty)
    let quiz = L03CheckInRule(method: .choice, photoFirst: true, question: "几盏灯？", options: [L03CheckInOption(id: "A", text: "3")], photoNote: nil, radiusMeters: 50)
    #expect(quiz.challengeParts == [L03PartsCopy.photoPart, L03PartsCopy.quizPart])
    #expect(quiz.radiusMeters == 50)

    let place = L03LivePlaceDetail(
        id: 42, name: "河畔咖啡", merchantName: nil, address: nil, description: nil, tags: [], challengeTitle: nil,
        completed: false, pendingRedeem: false, favourited: false, rating: nil, latitude: nil, longitude: nil, merchantID: 0
    )
    #expect(place.merchantID == nil)
    #expect(place.published)
    #expect(place.checkIn == .plain)
    #expect(place.photos.isEmpty)
    let pictured = L03LivePlaceDetail(
        id: 42, name: "外白渡桥", merchantName: nil, address: nil, description: nil, tags: [], challengeTitle: nil,
        completed: false, pendingRedeem: false, favourited: false, rating: nil, latitude: nil, longitude: nil,
        photos: [plain, photo]
    )
    #expect(pictured.photos == [photo])
}

/// The 核销码 entries open citynode-code only with the app's live code source and a real node id.
@Test func codeEntryNeedsTheLiveSourceAndANode() {
    #expect(L03PlaceDetailPartsWire.codeEntry("42", open: true))
    #expect(!L03PlaceDetailPartsWire.codeEntry("42", open: false))
    #expect(!L03PlaceDetailPartsWire.codeEntry("p1", open: true))
    #expect(!L03PlaceDetailPartsWire.codeEntry("0", open: true))
}

/// The check-in base does nothing by itself: without the app's model the page offers no check-in.
@MainActor @Test func checkInBaseOffersNothing() {
    let progress = L03PlaceProgress()
    progress.checkIn(L03CheckInEvidence(answer: "A"))
    #expect(progress.snapshot == L03ProgressSnapshot())
    #expect(!progress.photoAvailable)
    #expect(!progress.scannerAvailable)
    #expect(progress.photoEngine() == nil)
    #expect(progress.scanEngine() == nil)
}

/// K4: a pin's name that would lie under the roam-map button column goes to the other side of its pin; the live walk
/// map gets the free area as safe-area padding.
@Test func mapNamesStayClearOfTheButtonColumn() {
    let free = L03MapFreeArea.roamMap
    #expect(free.nameUnderRail(CGPoint(x: 360, y: 300), half: 44, width: 402))
    #expect(free.nameUnderRail(CGPoint(x: 200, y: 300), half: 44, width: 402) == false)
    #expect(free.nameUnderRail(CGPoint(x: 360, y: 700), half: 44, width: 402) == false)
    // The walk has its side column too (12-26): the map keeps clear of it.
    #expect(L03MapFreeArea.walk.nameUnderRail(CGPoint(x: 400, y: 300), half: 44, width: 402))
    #expect(L03MapFreeArea.walk.insets.trailing == 64)
    #expect(L03MapFreeArea.card.insets.trailing == 0)
    #expect(L03WalkMapScene(track: [], fix: nil, places: []).free == .walk)
    #expect(L03MapFreeArea.walk.insets.top == 164)
}

/// 官方路线: the 圣诞寻树 stamp only while the server lists a hunt topic; the hunt's topics fold into it.
@Test func christmasStampOnlyWhileTheServerHasTheHunt() {
    func row(_ id: String, topic: Bool, hunt: Bool = false) -> L03LiveRoute {
        L03LiveRoute(id: id, name: id, city: "上海", cover: "", km: 1, mins: 10, isTopic: topic, isChristmasHunt: hunt)
    }
    let withHunt = L03OfficialHunt.plan([row("1", topic: false), row("992001", topic: true, hunt: true), row("7", topic: true)])
    #expect(withHunt.showsHunt)
    #expect(withHunt.rows.map(\.id) == ["1", "7"])
    #expect(withHunt.isEmpty == false)

    let without = L03OfficialHunt.plan([row("1", topic: false), row("7", topic: true)])
    #expect(without.showsHunt == false)
    #expect(without.rows.count == 2)

    let onlyHunt = L03OfficialHunt.plan([row("992001", topic: true, hunt: true)])
    #expect(onlyHunt.showsHunt)
    #expect(onlyHunt.rows.isEmpty)
    #expect(onlyHunt.isEmpty == false)

    #expect(L03OfficialHunt.plan([]).isEmpty)
}

@Test func walkProjectionStaysOnTheMap() {
    let points: [L03WalkPoint] = [
        L03WalkPoint(latitude: 31.2304, longitude: 121.4737),
        L03WalkPoint(latitude: 31.2350, longitude: 121.4800)
    ]
    let projection = L03WalkProjection(points: points)
    for point in points {
        let unit = projection.unit(point)
        #expect(unit.0 >= 0.15 && unit.0 <= 0.85)
        #expect(unit.1 >= 0.3 && unit.1 <= 0.7)
    }
    // North is up: the northern point sits higher (smaller y).
    #expect(projection.unit(points[1]).1 < projection.unit(points[0]).1)
}

@Test func walkSwitchDefaultsToNative() {
    #expect(L03WalkSwitch.useAppRecorder == false)
}

/// V54: a too-far 打卡 names the distance left, as the MP `.zc-far` line and aria-label do.
@Test func walkTooFarHintNamesTheDistanceLeft() {
    #expect(L03WalkText.farHint(42, .zh) == "还差 42 米才能打卡")
    #expect(L03WalkText.farLabel(42, .zh) == "还差 42 米才能打卡，走近后再试")
    #expect(L03WalkText.farHint(1_250, .zh) == "还差 1.2 公里才能打卡" || L03WalkText.farHint(1_250, .zh) == "还差 1.3 公里才能打卡")
    #expect(L03WalkText.farHint(42, .en) == "42 m to go before you can check in")
}

/// CheinZone rule 1 (replaces QA-260): 开始漫游's 今天 line is the phone's day. 2026-12-20 20:00 UTC is the evening of
/// Dec 20 in California and Dec 21 in China.
@Test func roamStartTodayIsThePhonesDay() {
    let instant = Date(timeIntervalSince1970: 1_797_796_800)
    let shanghai = TimeZone(identifier: "Asia/Shanghai")!
    let california = TimeZone(identifier: "America/Los_Angeles")!
    #expect(L03StartLive.today(.zh, now: instant, zone: shanghai).contains("21"))
    #expect(L03StartLive.today(.en, now: instant, zone: shanghai).contains("21"))
    #expect(L03StartLive.today(.zh, now: instant, zone: california).contains("20"))
    #expect(L03StartLive.today(.en, now: instant, zone: california).contains("20"))
    // 19:40 on Dec 20 in New York is 08:40 on Dec 21 in Shanghai.
    let evening = Date(timeIntervalSince1970: 1_797_813_600)
    #expect(L03StartLive.today(.zh, now: evening, zone: TimeZone(identifier: "America/New_York")!) == "今天 12月20日")
    #expect(L03StartLive.today(.zh, now: evening, zone: shanghai) == "今天 12月21日")
}
