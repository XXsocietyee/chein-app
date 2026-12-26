import CoreLocation
import MapKit
import Testing
import CheinDesign
@testable import L02Discover

/// search-map with live data: conversion, layers, region, selection, pin spacing, paging, destinations and the query.
@MainActor struct L02SearchMapLiveTests {
    private static func point(_ id: String, merchant: Bool = false, place: Bool = false, lat: Double = 31.2304, lng: Double = 121.4737,
                              address: String = "", start: String = "", end: String = "", cover: String? = nil) -> L02LiveMapPoint {
        L02LiveMapPoint(id: id, merchant: merchant, name: "地点 \(id)", tags: [" 夜游 ", ""], address: address, start: start, end: end,
                        latitude: lat, longitude: lng, place: place, cover: cover)
    }

    private static func places(_ points: [L02LiveMapPoint]) -> [L02SMPlace] {
        L02SMLogic.places(L02LiveMap(points: points))
    }

    // MARK: conversion

    @Test func coordinatesReachTheMapUnchanged() {
        let result = Self.places([Self.point("7", lat: 31.2397, lng: 121.4905)])
        #expect(result.count == 1)
        #expect(result[0].latitude == 31.2397)
        #expect(result[0].longitude == 121.4905)
        #expect(result[0].coordinate.latitude == 31.2397)
        #expect(result[0].coordinate.longitude == 121.4905)
    }

    @Test func kindsGetTheirOwnIDs() {
        let result = Self.places([Self.point("1"), Self.point("1", merchant: true), Self.point("1", place: true)])
        #expect(result.map { $0.id } == ["a-1", "m-1", "p-1"])
        #expect(result.map { $0.kind } == [.event, .shop, .place])
        #expect(result.allSatisfy { $0.serverID == "1" })
    }

    @Test func unusableAndRepeatedPointsAreDropped() {
        let result = Self.places([
            Self.point("1"), Self.point("1"), Self.point("2", lat: 0, lng: 0), Self.point("3", lat: .nan), Self.point("4", lat: 91)
        ])
        #expect(result.map { $0.id } == ["a-1"])
    }

    @Test func emptyTagsAreDroppedAndTextIsTrimmed() {
        let result = Self.places([Self.point("1", address: " 黄浦区 ")])
        #expect(result[0].tags == ["夜游"])
        #expect(result[0].address == "黄浦区")
    }

    // MARK: layers and selection

    @Test func layersShowEventsOrShops() {
        let all = Self.places([Self.point("1"), Self.point("2", merchant: true), Self.point("3", place: true)])
        #expect(L02SMLogic.visible(all, layer: 0).count == 3)
        #expect(L02SMLogic.visible(all, layer: 1).map { $0.id } == ["a-1"])
        #expect(L02SMLogic.visible(all, layer: 2).map { $0.id } == ["m-2"])
    }

    @Test func selectionStaysOnlyWhileItsPlaceIsThere() {
        let all = Self.places([Self.point("1"), Self.point("2")])
        #expect(L02SMLogic.selection("a-2", in: all) == "a-2")
        #expect(L02SMLogic.selection("a-9", in: all) == nil)
        #expect(L02SMLogic.selection(nil, in: all) == nil)
    }

    @Test func cardsStepWithinTheEnds() {
        let all = Self.places([Self.point("1"), Self.point("2"), Self.point("3")])
        #expect(L02SMLogic.step("a-1", by: 1, in: all) == "a-2")
        #expect(L02SMLogic.step("a-3", by: 1, in: all) == "a-3")
        #expect(L02SMLogic.step("a-1", by: -1, in: all) == "a-1")
        #expect(L02SMLogic.step(nil, by: 1, in: all) == "a-2")
        #expect(L02SMLogic.step("a-1", by: 1, in: []) == nil)
    }

    @Test func moreResultsAppendWithoutRepeats() {
        let first = Self.places([Self.point("1"), Self.point("2")])
        let more = Self.places([Self.point("2"), Self.point("3")])
        #expect(L02SMLogic.appending(more, to: first).map { $0.id } == ["a-1", "a-2", "a-3"])
    }

    // MARK: region

    @Test func regionHoldsEveryResult() throws {
        let all = Self.places([Self.point("1", lat: 31.20, lng: 121.40), Self.point("2", lat: 31.26, lng: 121.50)])
        let region = try #require(L02SMLogic.region(all, centre: nil))
        #expect(abs(region.center.latitude - 31.23) < 0.000_1)
        #expect(abs(region.center.longitude - 121.45) < 0.000_1)
        #expect(region.span.latitudeDelta >= 0.06)
        #expect(region.span.longitudeDelta >= 0.10)
    }

    @Test func oneResultIsNotZoomedToAPoint() throws {
        let region = try #require(L02SMLogic.region(Self.places([Self.point("1")]), centre: nil))
        #expect(region.span.latitudeDelta >= L02SMLogic.minimumDelta)
        #expect(region.span.longitudeDelta >= L02SMLogic.minimumDelta)
    }

    @Test func withoutResultsTheSearchedCentreOpens() throws {
        let region = try #require(L02SMLogic.region([], centre: L02LiveArea(latitude: 39.9042, longitude: 116.4074)))
        #expect(region.center.latitude == 39.9042)
        #expect(region.center.longitude == 116.4074)
        #expect(L02SMLogic.region([], centre: nil) == nil)
        #expect(L02SMLogic.region([], centre: L02LiveArea(latitude: 0, longitude: 0)) == nil)
    }

    @Test func aroundAPointKeepsTheZoom() {
        let point = CLLocationCoordinate2D(latitude: 31.2, longitude: 121.4)
        let span = MKCoordinateSpan(latitudeDelta: 0.05, longitudeDelta: 0.04)
        let kept = L02SMLogic.region(around: point, span: span)
        #expect(kept.span.latitudeDelta == 0.05)
        #expect(kept.center.latitude == 31.2)
        let fresh = L02SMLogic.region(around: point, span: nil)
        #expect(fresh.span.latitudeDelta > 0)
    }

    @Test func searchThisAreaNeedsARealMove() {
        let searched = MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: 31.2, longitude: 121.4),
                                          span: MKCoordinateSpan(latitudeDelta: 0.08, longitudeDelta: 0.08))
        let nudged = MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: 31.21, longitude: 121.41), span: searched.span)
        let moved = MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: 31.25, longitude: 121.4), span: searched.span)
        let zoomedOut = MKCoordinateRegion(center: searched.center, span: MKCoordinateSpan(latitudeDelta: 0.2, longitudeDelta: 0.2))
        #expect(!L02SMLogic.movedAway(from: searched, to: nudged))
        #expect(L02SMLogic.movedAway(from: searched, to: moved))
        #expect(L02SMLogic.movedAway(from: searched, to: zoomedOut))
        #expect(!L02SMLogic.movedAway(from: nil, to: moved))
    }

    private static let centre = CLLocationCoordinate2D(latitude: 31.2304, longitude: 121.4737)
    /// Asked for 16 × 16 km; the phone shows 16 km wide and about 35 km high.
    private static let asked = MKCoordinateRegion(center: centre, latitudinalMeters: 16_000, longitudinalMeters: 16_000)
    private static let shown = MKCoordinateRegion(center: centre, latitudinalMeters: 35_000, longitudinalMeters: 16_000)
    private static let panned = MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: 31.33, longitude: 121.4737), span: shown.span)

    @Test func aTallPhoneMapShowsNoButtonUntilThePlayerMoves() {
        // The app's move settled on the tall region: that is what was searched, no button.
        let settled = L02SMLogic.settle(byUser: false, settling: true, searched: Self.asked, now: Self.shown)
        #expect(!settled.showsArea)
        #expect(!settled.settling)
        #expect(settled.searched?.span.latitudeDelta == Self.shown.span.latitudeDelta)
        // Not moved: no button.
        #expect(!L02SMLogic.settle(byUser: true, settling: false, searched: Self.shown, now: Self.shown).showsArea)
        // The asked square alone would have misfired against the tall view.
        #expect(L02SMLogic.movedAway(from: Self.asked, to: Self.shown))
    }

    @Test func anAppMoveNeverShowsTheButton() {
        // A selected pin near the edge moves the centre; the search base stays.
        let pin = L02SMLogic.settle(byUser: false, settling: false, searched: Self.shown, now: Self.panned)
        #expect(!pin.showsArea)
        #expect(pin.searched?.center.latitude == Self.shown.center.latitude)
    }

    @Test func noCameraChangeThenAPanStillCounts() {
        // The search asked for the region already shown: no camera change, settling stays, searched is the shown one.
        let pan = L02SMLogic.settle(byUser: true, settling: true, searched: Self.shown, now: Self.panned)
        #expect(pan.showsArea)
        #expect(!pan.settling)
    }

    @Test func aPanDuringTheAppsMoveIsComparedWithWhatWasShown() {
        let pan = L02SMLogic.settle(byUser: true, settling: true, searched: Self.shown, now: Self.panned)
        #expect(pan.showsArea)
        #expect(!pan.settling)
        #expect(pan.searched?.center.latitude == Self.shown.center.latitude)
    }

    @Test func anInterruptedFirstLoadMakesTheNextPanCount() {
        // Nothing stored yet: the player's region becomes the base, no button yet.
        let first = L02SMLogic.settle(byUser: true, settling: true, searched: nil, now: Self.shown)
        #expect(!first.showsArea)
        #expect(!first.settling)
        #expect(first.searched != nil)
        // The next pan counts.
        let next = L02SMLogic.settle(byUser: true, settling: first.settling, searched: first.searched, now: Self.panned)
        #expect(next.showsArea)
    }

    // MARK: pin spacing (44 pt)

    @Test func closePinsAreFannedApartByAtLeastATarget() {
        let all = Self.places([
            Self.point("1", lat: 31.23040, lng: 121.47370),
            Self.point("2", lat: 31.23041, lng: 121.47371),
            Self.point("3", lat: 31.23042, lng: 121.47369)
        ])
        let span = MKCoordinateSpan(latitudeDelta: 0.1, longitudeDelta: 0.1)
        let size = CGSize(width: 400, height: 800)
        let offsets = L02SMLogic.offsets(all, span: span, size: size)
        #expect(offsets.count == 3)
        let perLat = size.height / span.latitudeDelta
        let perLng = size.width / span.longitudeDelta
        let shown = all.map { place -> CGPoint in
            let offset = offsets[place.id] ?? .zero
            return CGPoint(x: place.longitude * perLng + offset.width, y: -place.latitude * perLat + offset.height)
        }
        for i in 0..<shown.count {
            for j in (i + 1)..<shown.count {
                #expect(hypot(shown[i].x - shown[j].x, shown[i].y - shown[j].y) >= CheinHitMinimum.value - 0.5)
            }
        }
    }

    @Test func pinsFarApartStayWhereTheyAre() {
        let all = Self.places([Self.point("1", lat: 31.20, lng: 121.40), Self.point("2", lat: 31.26, lng: 121.50)])
        let offsets = L02SMLogic.offsets(all, span: MKCoordinateSpan(latitudeDelta: 0.1, longitudeDelta: 0.1), size: CGSize(width: 400, height: 800))
        #expect(offsets.isEmpty)
        #expect(L02SMLogic.offsets(all, span: nil, size: CGSize(width: 400, height: 800)).isEmpty)
    }

    // MARK: destinations and card values

    @Test func eventsOpenTheirDetail() {
        let event = Self.places([Self.point("42")])[0]
        #expect(L02SMLogic.destination(event) == .event("42"))
    }

    @Test func shopsAndPlacesOpenThePlaceCardByDefault() {
        #expect(L02SMLogic.placeCardTakesParams)
        let shop = Self.places([Self.point("77", merchant: true)])[0]
        let place = Self.places([Self.point("78", place: true)])[0]
        #expect(L02SMLogic.destination(shop) != nil)
        #expect(L02SMLogic.destination(place) != nil)
        #expect(L02SMLogic.destination(shop, placeCard: false) == nil)
    }

    /// Only the keys `L03RootParams.placeCardKeys` lets through (`PlaceCardPlace.Key`), never a page without a place.
    @Test func thePlaceCardGetsOnlyKeysItReads() {
        let shop = Self.places([Self.point("77", merchant: true, address: " 南苏州路 ", cover: "https://img.example.invalid/a.jpg")])[0]
        guard case .placeCard(let params) = L02SMLogic.destination(shop) else { Issue.record("no place card"); return }
        #expect(Set(params.keys).isSubset(of: ["name", "sub", "lat", "lng", "addr", "phone", "open", "photo", "meet", "tz", "poi", "fav", "roam"]))
        #expect(params["addr"] == "南苏州路")
    }

    @Test func aPlaceTheCardCannotShowGetsNoLink() {
        // The card refuses a coordinate with one part 0 and a blank name; such a pin stays on the map without a link.
        let halfZero = Self.places([Self.point("5", place: true, lat: 0, lng: 121.47)])
        #expect(halfZero.allSatisfy { L02SMLogic.destination($0) == nil })
        let blank = L02SMPlace(id: "p-6", serverID: "6", kind: .place, name: "  ", tags: [], address: "", start: "", end: "",
                               latitude: 31.2, longitude: 121.4, topicID: "", cover: nil)
        #expect(L02SMLogic.destination(blank) == nil)
        let noNode = L02SMPlace(id: "m-x", serverID: "x", kind: .shop, name: "店", tags: [], address: "", start: "", end: "",
                                latitude: 31.2, longitude: 121.4, topicID: "", cover: nil)
        #expect(L02SMLogic.destination(noNode) == nil)
        let zeroNode = L02SMPlace(id: "m-0", serverID: "0", kind: .shop, name: "店", tags: [], address: "", start: "", end: "",
                                  latitude: 31.2, longitude: 121.4, topicID: "", cover: nil)
        #expect(L02SMLogic.destination(zeroNode) == nil)
    }

    // ui-3 (12-24, batch 28): a shop that knows its shop id but has no place opens poi-detail with only merchantId.

    @Test func aShopWithoutAPlaceOpensByItsShopID() {
        let noNode = L02SMPlace(id: "m-x", serverID: "x", kind: .shop, name: "店", tags: [], address: "", start: "", end: "",
                                latitude: 31.2, longitude: 121.4, topicID: "", cover: nil, shopID: "915")
        #expect(L02SMLogic.destination(noNode) == .shop(["merchantId": "915"]))
        // A place (no shop) without a node still gets no link; a shop with an unusable shop id neither.
        let place = L02SMPlace(id: "p-x", serverID: "x", kind: .place, name: "地", tags: [], address: "", start: "", end: "",
                               latitude: 31.2, longitude: 121.4, topicID: "", cover: nil, shopID: "915")
        #expect(L02SMLogic.destination(place) == nil)
        let zero = L02SMPlace(id: "m-y", serverID: "y", kind: .shop, name: "店", tags: [], address: "", start: "", end: "",
                              latitude: 31.2, longitude: 121.4, topicID: "", cover: nil, shopID: "0")
        #expect(L02SMLogic.destination(zero) == nil)
    }

    @Test func aShopWithAPlaceKeepsThePlaceCard() {
        var point = Self.point("77", merchant: true)
        point.merchantID = "915"
        let shop = Self.places([point])[0]
        #expect(shop.shopID == "915")
        guard case .placeCard(let params) = L02SMLogic.destination(shop) else { Issue.record("no place card"); return }
        #expect(params["poi"] == "77")
        #expect(params["merchantId"] == nil)
    }

    @Test func theShopWaySendsOnlyMerchantID() {
        #expect(L02ShopWay.params("915") == ["merchantId": "915"])
        #expect(L02ShopWay.params(" 42 ") == ["merchantId": "42"])
        #expect(L02ShopWay.params("915")?["id"] == nil)
        #expect(L02ShopWay.params("915")?["poiId"] == nil)
        let unusable: [String?] = [nil, "", "0", "-3", "x", "9.5"]
        for bad in unusable {
            #expect(L02ShopWay.params(bad) == nil)
        }
    }

    @Test func shopsAndPlacesOpenThePlaceCardWithTheirNode() {
        let shop = Self.places([Self.point("77", merchant: true, address: "南苏州路 1247 号", cover: "https://img.example.invalid/a.jpg")])[0]
        guard case .placeCard(let params) = L02SMLogic.destination(shop, placeCard: true) else { Issue.record("no place card"); return }
        #expect(params["name"] == "地点 77")
        #expect(params["lat"] == "31.2304")
        #expect(params["lng"] == "121.4737")
        #expect(params["addr"] == "南苏州路 1247 号")
        #expect(params["poi"] == "77")
        #expect(params["photo"] == "https://img.example.invalid/a.jpg")
        let place = Self.places([Self.point("78", place: true, cover: "http://img.example.invalid/b.jpg")])[0]
        guard case .placeCard(let other) = L02SMLogic.destination(place, placeCard: true) else { Issue.record("no place card"); return }
        #expect(other["addr"] == nil)
        #expect(other["photo"] == nil)
    }

    @Test func timeShowsOnlyWhatWasSent() {
        #expect(L02SMLogic.time(Self.places([Self.point("1", start: "12月27日 19:30", end: "22:00")])[0]) == "12月27日 19:30 - 22:00")
        #expect(L02SMLogic.time(Self.places([Self.point("1", start: "12月27日")])[0]) == "12月27日")
        #expect(L02SMLogic.time(Self.places([Self.point("1", start: "12月27日", end: "12月27日")])[0]) == "12月27日")
        #expect(L02SMLogic.time(Self.places([Self.point("1")])[0]) == nil)
    }

    // MARK: query

    @Test func theShopFilterAndTheCityAreSent() {
        var filter = L02Filter()
        filter.category = " 咖啡 "
        filter.tag = "夜游"
        filter.role = "店主"
        let query = L02SMLogic.query(keyword: " 外滩 ", filter: filter, city: "杭州", area: nil, nearMe: false)
        #expect(query.keyword == "外滩")
        #expect(query.merchantCategory == "咖啡")
        #expect(query.tag == "夜游")
        #expect(query.cityRole == "店主")
        #expect(query.city == "杭州")
        #expect(query.area == nil)
        #expect(!query.nearMe)
    }

    @Test func aMovedMapWinsOverTheFix() {
        let area = L02LiveArea(latitude: 31.25, longitude: 121.45)
        let moved = L02SMLogic.query(keyword: "", filter: L02Filter(), city: "", area: area, nearMe: true)
        #expect(moved.area == area)
        #expect(!moved.nearMe)
        let mine = L02SMLogic.query(keyword: "", filter: L02Filter(), city: "", area: nil, nearMe: true)
        #expect(mine.nearMe)
    }

    @Test func theFieldFillsTheRowBetweenTheTwoButtons() {
        #expect(L02SMLogic.fieldWidth(page: 402) == 258)
        #expect(L02SMLogic.fieldWidth(page: 375) == 231)
        #expect(L02SMLogic.fieldWidth(page: 0) == nil)
    }

    @Test func onlyAMissingConnectionIsOffline() {
        #expect(L02SMLogic.offline("offline"))
        #expect(!L02SMLogic.offline("unavailable"))
    }
}

private enum CheinHitMinimum {
    static let value: CGFloat = 44
}

/// u3-allin-1226: the custom date range is sent in order, and a server refusal keeps only a short Chinese sentence.
@MainActor struct U3AllinDiscover1226Tests {
    @Test func customDatesAfterEachOtherAreSentInOrder() {
        var filter = L02Filter()
        filter.date = "3"
        filter.start = "2026-12-30"
        filter.end = "2026-12-28"
        let query: L02LiveSearchQuery = L02Live.query(keyword: "夜游", categoryID: nil, filter: filter)
        #expect(query.startDay == "2026-12-28")
        #expect(query.endDay == "2026-12-30")
    }

    @Test func customDatesInOrderStayAsTheyAre() {
        var filter = L02Filter()
        filter.date = "3"
        filter.start = "2026-12-01"
        filter.end = "2026-12-02"
        let query: L02LiveSearchQuery = L02Live.query(keyword: "夜游", categoryID: nil, filter: filter)
        #expect(query.startDay == "2026-12-01")
        #expect(query.endDay == "2026-12-02")
    }

    @Test func aShortChineseReasonIsKeptOnTheChinesePageOnly() {
        let general = CheinCopy(zh: "操作失败，请稍后重试", en: "Something went wrong. Try again later.")
        let copy: CheinCopy = L02Reason.copy("该内容已被删除", else: general)
        #expect(copy.zh == "该内容已被删除")
        #expect(copy.en == general.en)
    }

    @Test func englishLongOrErrorReasonsGetOurOwnLine() {
        let general = CheinCopy(zh: "操作失败，请稍后重试", en: "Something went wrong. Try again later.")
        #expect(L02Reason.copy("Forbidden", else: general) == general)
        #expect(L02Reason.copy("服务器error：内部", else: general) == general)
        #expect(L02Reason.copy("NullPointerException 空", else: general) == general)
        #expect(L02Reason.copy(String(repeating: "长", count: 81), else: general) == general)
        #expect(L02Reason.copy("  ", else: general) == general)
    }
}

/// u3-allin2-square-1226: 季节限定 ends after its last printed day (12月26日) on the phone's calendar.
@MainActor struct U3Allin2Square1226Tests {
    private func shanghai() -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        return calendar
    }

    private func day(_ month: Int, _ day: Int, hour: Int, minute: Int = 0, year: Int = 2026) -> Date {
        let parts = DateComponents(year: year, month: month, day: day, hour: hour, minute: minute)
        return shanghai().date(from: parts) ?? Date.distantPast
    }

    @Test func seasonIsShownOnItsLastPrintedDay() {
        #expect(L02HFSeason.showing(day(12, 20, hour: 9), calendar: shanghai()))
        #expect(L02HFSeason.showing(day(12, 26, hour: 23, minute: 59), calendar: shanghai()))
    }

    /// A live square post is handed to post-detail in the same frame: no extra push, so back leaves as before.
    @Test func replaceFrameKeepsTheTokenAndTheDepth() {
        let session = L02Session(pageID: "square", state: "loading")
        let token = session.stack[0].token
        session.replaceFrame("post-detail", params: ["id": "42", "generation": "legacy"])
        #expect(session.stack.count == 1)
        #expect(session.stack[0].token == token)
        #expect(session.stack[0].id != "square")
        #expect(session.stack[0].state == "normal")
        #expect(session.stack[0].params == ["id": "42", "generation": "legacy"])
    }

    @Test func seasonIsGoneTheDayAfter() {
        #expect(!L02HFSeason.showing(day(12, 27, hour: 0), calendar: shanghai()))
        #expect(!L02HFSeason.showing(day(1, 3, hour: 12, year: 2027), calendar: shanghai()))
    }
}
