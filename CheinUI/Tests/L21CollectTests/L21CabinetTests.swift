import CheinRoute
import CoreGraphics
import Foundation
import Testing
@testable import L21Collect

// sc-collection (the cabinet): order and grouping by district, counts exactly as sent, a hidden item never shows more
// than its hint, the first object under the lamp, the empty city, one model at a time, sample data only where allowed.

private func entry(_ id: String, _ district: String, found: Int? = nil, locked: Bool = false, name: String? = nil,
                   hint: String? = nil, shop: String? = "店") -> L21CabinetEntry {
    L21CabinetEntry(id: id, districtName: district, locked: locked, name: name ?? "物件\(id)", hint: hint, shopName: shop,
                    merchantID: "m\(id)", thumbnailURL: URL(string: "https://example.invalid/\(id).png"),
                    found: found.map { L21ShopFound(findID: "f\(id)", collectorNo: $0, foundAt: Date(timeIntervalSince1970: 1_766_043_720), locationRecorded: false) })
}

private func collection(_ items: [L21CabinetEntry], districts: [L21CabinetDistrict], city: String = "上海",
                        total: Int? = nil, found: Int? = nil) -> L21CabinetCollection {
    L21CabinetCollection(cityName: city, districts: districts, total: total ?? items.count,
                         found: found ?? items.filter(\.isFound).count, items: items)
}

private actor L21CabinetCalls {
    var items: [String] = []
    var collections: [String?] = []
    func item(_ id: String) { items.append(id) }
    func collection(_ city: String?) { collections.append(city) }
}

private struct L21CabinetFake: L21CabinetSource {
    var answer: Result<L21CabinetCollection, L21ShopFailure>
    var cityList: [L21CabinetCity] = []
    let calls = L21CabinetCalls()

    func collection(city: String?) async throws -> L21CabinetCollection {
        await calls.collection(city)
        return try answer.get()
    }

    func cities() async throws -> [L21CabinetCity] { cityList }
}

private struct L21CabinetShopFake: L21ShopSource {
    let calls = L21CabinetCalls()

    func item(id: String) async throws -> L21ShopItem {
        await calls.item(id)
        return L21ShopItem(id: id, availability: .available, locked: false, name: "物件\(id)", story: nil, hint: nil,
                           shopName: "店", address: "路", modelFile: URL(fileURLWithPath: "/tmp/\(id).usdz"))
    }

    func collect(id: String, proof: L21ShopProof, recordPlace: Bool, requestID: String) async throws -> L21ShopCollectAnswer {
        throw L21ShopFailure.notOpen
    }

    func deleteFind(findID: String) async throws { throw L21ShopFailure.notOpen }
}

// MARK: order and grouping

@Test func shelvesFollowTheServersDistrictsAndTheListsOrder() {
    let items = [entry("a", "静安", found: 3), entry("b", "黄浦", found: 2), entry("c", "静安"), entry("d", "黄浦"), entry("e", "黄浦")]
    let shelves = L21Cabinet.shelves(collection(items, districts: [
        L21CabinetDistrict(name: "黄浦", total: 3, found: 1), L21CabinetDistrict(name: "静安", total: 2, found: 1)
    ]))
    #expect(shelves.map(\.name) == ["黄浦", "静安"])
    #expect(shelves[0].entries.map(\.id) == ["b", "d", "e"])
    #expect(shelves[1].entries.map(\.id) == ["a", "c"])
}

@Test func countsAreShownExactlyAsSent() {
    // The list holds two objects of 静安, the server says 9 / 40: the page shows 9 / 40 and never counts itself.
    let shelves = L21Cabinet.shelves(collection([entry("a", "静安", found: 1), entry("b", "静安")],
                                                districts: [L21CabinetDistrict(name: "静安", total: 40, found: 9)]))
    #expect(shelves[0].found == 9)
    #expect(shelves[0].total == 40)
    #expect(L21Cabinet.count(found: shelves[0].found, total: shelves[0].total) == "9 / 40")
}

@Test func aDistrictTheServerDidNotCountGetsAShelfWithoutNumbers() {
    let shelves = L21Cabinet.shelves(collection([entry("a", "静安"), entry("b", "长宁")],
                                                districts: [L21CabinetDistrict(name: "静安", total: 1, found: 0)]))
    #expect(shelves.map(\.name) == ["静安", "长宁"])
    #expect(shelves[1].found == nil && shelves[1].total == nil)
    #expect(L21Cabinet.count(found: shelves[1].found, total: shelves[1].total) == nil)
}

@Test(arguments: zip([0, 1, 6, 60], [0, 1, 2, 12]))
func fiveObjectsToARow(count: Int, rows: Int) {
    let items = (0..<count).map { entry("\($0)", "黄浦") }
    let shelf = L21Cabinet.shelves(collection(items, districts: [L21CabinetDistrict(name: "黄浦", total: count, found: 0)])).first
    #expect((shelf?.rows.count ?? 0) == rows)
    #expect(shelf?.rows.allSatisfy { $0.count <= L21Cabinet.perRow } ?? true)
    #expect(shelf?.rows.flatMap { $0 }.map(\.id) == items.map(\.id))
}

// MARK: hidden

@Test func aHiddenItemNeverShowsMoreThanItsHint() {
    let covered = L21CabinetEntry(id: "h", districtName: "徐汇", locked: true, name: "夜场唱片", hint: "周五晚上", shopName: "唱片行",
                                  merchantID: "m9", thumbnailURL: URL(string: "https://example.invalid/h.png"), sampleArt: "vinyl")
    #expect(covered.look == .covered)
    #expect(covered.name == nil && covered.shopName == nil && covered.merchantID == nil && covered.thumbnailURL == nil && covered.sampleArt == nil)
    #expect(covered.hint == "周五晚上")
    #expect(L21Cabinet.foundLine(covered, english: false) == nil)
    let label = L21Cabinet.label(covered, english: false)
    #expect(label == "盖着的一件，周五晚上")
    #expect(!label.contains("唱片行") && !label.contains("夜场唱片"))
}

@Test func aHiddenItemTakesOnlyTheDistrictFromThePlace() {
    let place = L21CabinetPlace(merchantID: "5", merchantName: "河畔咖啡", address: "静安区南苏州路 1247 号", cityName: "上海",
                                districtName: "静安", latitude: 31.2421, longitude: 121.4605, timeZone: "Asia/Shanghai")
    let covered = L21CabinetEntry(id: "9", locked: true, name: nil, hint: "晚上 8 点以后", thumbnailURL: nil, place: place, found: nil)
    #expect(covered.districtName == "静安")
    #expect(covered.shopName == nil && covered.merchantID == nil)
    let label = L21Cabinet.label(covered, english: false)
    #expect(!label.contains("河畔咖啡") && !label.contains("南苏州路"))
    // Its shelf is still the district's.
    let shelves = L21Cabinet.shelves(collection([covered], districts: [L21CabinetDistrict(name: "静安", total: 1, found: 0)]))
    #expect(shelves.first?.entries.map(\.id) == ["9"])
    // An open one keeps its shop.
    let open = L21CabinetEntry(id: "1", locked: false, name: "河畔铜壶", hint: nil, thumbnailURL: nil, place: place, found: nil)
    #expect(open.shopName == "河畔咖啡" && open.merchantID == "5")
}

@Test func aHiddenPlaceAsTheServerSendsItWithOnlyCityDistrictAndTimeZone() {
    let place = L21CabinetPlace(cityName: "上海", districtName: "徐汇", timeZone: "Asia/Shanghai")
    let covered = L21CabinetEntry(id: "12", locked: true, name: nil, hint: "周五晚上", thumbnailURL: nil, place: place, found: nil)
    #expect(covered.look == .covered)
    #expect(covered.districtName == "徐汇")
    #expect(covered.shopName == nil && covered.merchantID == nil && covered.thumbnailURL == nil)
    #expect(L21Cabinet.label(covered, english: false) == "盖着的一件，周五晚上")
}

@Test func aFoundHiddenItemIsShownLikeAnyFoundOne() {
    let found = L21CabinetEntry(id: "h", districtName: "徐汇", locked: true, name: "夜场唱片", hint: "周五晚上", shopName: "唱片行",
                                found: L21ShopFound(findID: "f", collectorNo: 4, foundAt: Date(timeIntervalSince1970: 1_766_043_720), locationRecorded: false))
    #expect(found.look == .found)
    #expect(found.name == "夜场唱片")
    #expect(found.hint == nil)
}

@Test func notFoundSaysItInWords() {
    let outline = entry("u", "黄浦", shop: "田子坊伞铺")
    #expect(outline.look == .outline)
    #expect(L21Cabinet.label(outline, english: false) == "还没找到，在田子坊伞铺")
    #expect(L21Cabinet.foundLine(outline, english: false) == nil)
    #expect(!L21Cabinet.lampUp(outline))
}

@Test func theFoundLineComesFromTheFindInTheShopsTimeZone() {
    let found = entry("a", "静安", found: 23, shop: "河畔咖啡")
    // 07:42 UTC on 12-18 is 15:42 in Shanghai: still 12月18日.
    #expect(L21Cabinet.foundLine(found, english: false) == "河畔咖啡 · 第 23 个 · 12月18日")
    #expect(L21Cabinet.label(found, english: false).hasPrefix("物件a，河畔咖啡 · 第 23 个"))
}

// MARK: the first object and the empty city

@Test func thePageOpensWithTheNewestFoundObject() {
    // The server sends found items first, newest first.
    let items = [entry("n", "黄浦", found: 2), entry("o", "静安", found: 9), entry("x", "静安")]
    #expect(L21Cabinet.firstPick(items) == "n")
    #expect(L21Cabinet.firstPick([entry("x", "静安"), entry("y", "黄浦")]) == nil)
    #expect(L21Cabinet.firstPick([]) == nil)
}

@Test func aCityWithoutCollectiblesHasNoShops() {
    #expect(L21Cabinet.hasNoShops(collection([], districts: [], city: "杭州", total: 0, found: 0)))
    #expect(!L21Cabinet.hasNoShops(collection([entry("x", "静安")], districts: [L21CabinetDistrict(name: "静安", total: 1, found: 0)])))
    #expect(L21Cabinet.lampUp(nil))
}

// MARK: the flow

@MainActor @Test func loadingPutsTheNewestFoundObjectUnderTheLampAndLoadsOnlyItsModel() async throws {
    let shop = L21CabinetShopFake()
    let items = [entry("n", "黄浦", found: 2), entry("x", "静安"), entry("h", "静安", locked: true, hint: "晚上")]
    let source = L21CabinetFake(answer: .success(collection(items, districts: [
        L21CabinetDistrict(name: "黄浦", total: 1, found: 1), L21CabinetDistrict(name: "静安", total: 2, found: 0)
    ])))
    let flow = L21CabinetFlow(source: source, shopSource: shop)
    await flow.load()
    #expect(flow.selectedID == "n")
    try await Task.sleep(nanoseconds: 50_000_000)
    #expect(flow.lampItem?.id == "n")
    // Not found and covered: no item view, no model, and the old model is let go.
    flow.select("x")
    #expect(flow.lampItem == nil)
    flow.select("h")
    try await Task.sleep(nanoseconds: 50_000_000)
    #expect(flow.lampItem == nil)
    #expect(await shop.calls.items == ["n"])
}

@MainActor @Test func nothingFoundLeavesTheStandEmpty() async {
    let source = L21CabinetFake(answer: .success(collection([entry("x", "静安"), entry("y", "黄浦")], districts: [
        L21CabinetDistrict(name: "静安", total: 1, found: 0), L21CabinetDistrict(name: "黄浦", total: 1, found: 0)
    ])))
    let flow = L21CabinetFlow(source: source, shopSource: L21CabinetShopFake())
    await flow.load()
    #expect(flow.selectedID == nil)
    #expect(flow.selected == nil)
    #expect(flow.collection?.found == 0)
}

@MainActor @Test(arguments: zip([L21ShopFailure.notOpen, .signedOut, .offline, .server], [L21CabinetPhase.notOpen, .signedOut, .offline, .failed]))
func failuresBecomeOneHonestState(failure: L21ShopFailure, phase: L21CabinetPhase) async {
    let flow = L21CabinetFlow(source: L21CabinetFake(answer: .failure(failure)), shopSource: L21CabinetShopFake())
    await flow.load()
    #expect(flow.phase == phase)
    #expect(flow.shelves.isEmpty)
    #expect(flow.selected == nil)
}

@MainActor @Test func theClosedSourceSaysNotOpen() async {
    let flow = L21CabinetFlow(source: L21CabinetClosedSource(), shopSource: L21ShopClosedSource())
    await flow.load()
    #expect(flow.phase == .notOpen)
}

@MainActor @Test func choosingACityAsksForThatCity() async {
    let source = L21CabinetFake(answer: .success(collection([], districts: [], city: "杭州", total: 0, found: 0)),
                                cityList: [L21CabinetCity(name: "上海", total: 10, found: 6), L21CabinetCity(name: "杭州", total: 0, found: 0)])
    let flow = L21CabinetFlow(source: source, shopSource: L21CabinetShopFake())
    await flow.choose(city: "杭州")
    #expect(await source.calls.collections == ["杭州"])
    #expect(flow.cities.count == 2)
    #expect(flow.currentCity == L21CabinetCity(name: "杭州", total: 0, found: 0))
}

// MARK: samples

@Test func samplesExistOnlyInDebug() {
    #if DEBUG
    let sample = L21CabinetSampleSource.collection(nothingFound: false)
    #expect(sample.items.count == 13)
    #expect(L21Cabinet.shelves(sample).first { $0.name == "黄浦" }?.rows.map(\.count) == [5, 3])
    #expect(L21Cabinet.firstPick(sample.items) == "c1")
    #expect(sample.items.filter { $0.look == .covered }.allSatisfy { $0.name == nil && $0.shopName == nil })
    #expect(L21CabinetSampleSource.collection(nothingFound: true).items.allSatisfy { !$0.isFound })
    #else
    #expect(L21Sample.items.isEmpty)
    #endif
}

// MARK: review 12-22: coming back, two cities, the title, another account, no district

/// Answers that can change between reads, and a delay per city.
private actor L21CabinetScript {
    var answers: [String: Result<L21CabinetCollection, L21ShopFailure>] = [:]
    var delays: [String: UInt64] = [:]
    var reads = 0
    func set(_ city: String, _ answer: Result<L21CabinetCollection, L21ShopFailure>, delay: UInt64 = 0) {
        answers[city] = answer
        delays[city] = delay
    }
    func read(_ city: String) -> (Result<L21CabinetCollection, L21ShopFailure>, UInt64) {
        reads += 1
        return (answers[city] ?? .failure(.server), delays[city] ?? 0)
    }
}

private struct L21CabinetScripted: L21CabinetSource {
    let script = L21CabinetScript()
    var cityList: [L21CabinetCity] = []

    func collection(city: String?) async throws -> L21CabinetCollection {
        let (answer, delay) = await script.read(city ?? "上海")
        if delay > 0 { try? await Task.sleep(nanoseconds: delay) }
        return try answer.get()
    }

    func cities() async throws -> [L21CabinetCity] { cityList }
}

private let shanghai = collection([entry("n", "黄浦", found: 2), entry("o", "静安", found: 9), entry("x", "静安")], districts: [
    L21CabinetDistrict(name: "黄浦", total: 1, found: 1), L21CabinetDistrict(name: "静安", total: 2, found: 1)
])

@MainActor @Test func comingBackKeepsTheSelectedObjectAndThePage() async throws {
    let source = L21CabinetScripted()
    await source.script.set("上海", .success(shanghai))
    let flow = L21CabinetFlow(source: source, shopSource: L21CabinetShopFake())
    await flow.load()
    flow.select("o")
    try await Task.sleep(nanoseconds: 50_000_000)
    #expect(flow.lampItem?.id == "o")
    await flow.refresh()
    #expect(flow.selectedID == "o")
    #expect(flow.lampItem?.id == "o")
    // A failed quiet read keeps what is there.
    await source.script.set("上海", .failure(.offline))
    await flow.refresh()
    #expect(flow.collection == shanghai)
    #expect(flow.selectedID == "o")
}

@MainActor @Test func anObjectJustFoundTurnsToColourWhenComingBack() async throws {
    let source = L21CabinetScripted()
    await source.script.set("上海", .success(shanghai))
    let flow = L21CabinetFlow(source: source, shopSource: L21CabinetShopFake())
    await flow.load()
    flow.select("x")
    #expect(flow.lampItem == nil)
    let after = collection([entry("x", "静安", found: 1), entry("n", "黄浦", found: 2), entry("o", "静安", found: 9)], districts: [
        L21CabinetDistrict(name: "黄浦", total: 1, found: 1), L21CabinetDistrict(name: "静安", total: 2, found: 2)
    ])
    await source.script.set("上海", .success(after))
    await flow.refresh()
    #expect(flow.selectedID == "x")
    #expect(flow.selected?.isFound == true)
    try await Task.sleep(nanoseconds: 50_000_000)
    #expect(flow.lampItem?.id == "x")
}

@MainActor @Test func anOlderCityAnswerIsDropped() async throws {
    let source = L21CabinetScripted()
    let hangzhou = collection([entry("h1", "西湖")], districts: [L21CabinetDistrict(name: "西湖", total: 1, found: 0)], city: "杭州")
    let beijing = collection([entry("b1", "东城")], districts: [L21CabinetDistrict(name: "东城", total: 1, found: 0)], city: "北京")
    await source.script.set("杭州", .success(hangzhou), delay: 200_000_000)
    await source.script.set("北京", .success(beijing))
    let flow = L21CabinetFlow(source: source, shopSource: L21CabinetShopFake())
    let first = Task { await flow.choose(city: "杭州") }
    try await Task.sleep(nanoseconds: 20_000_000)
    await flow.choose(city: "北京")
    await first.value
    #expect(flow.collection?.cityName == "北京")
    #expect(flow.city == "北京")
}

@MainActor @Test func theTitleUsesTheCollectionsOwnNumbers() async {
    var source = L21CabinetScripted()
    // The city list is older than the collection: it still says 0 found.
    source.cityList = [L21CabinetCity(name: "上海", total: 3, found: 0), L21CabinetCity(name: "杭州", total: 5, found: 1)]
    await source.script.set("上海", .success(shanghai))
    let flow = L21CabinetFlow(source: source, shopSource: L21CabinetShopFake())
    await flow.load()
    #expect(flow.currentCity == L21CabinetCity(name: "上海", total: shanghai.total, found: shanghai.found))
    #expect(flow.menuCities.first { $0.name == "上海" }?.found == shanghai.found)
    #expect(flow.menuCities.first { $0.name == "杭州" } == L21CabinetCity(name: "杭州", total: 5, found: 1))
}

@MainActor @Test func aCityThatDoesNotLoadKeepsTheTitleAndTheMenu() async {
    var source = L21CabinetScripted()
    source.cityList = [L21CabinetCity(name: "上海", total: 3, found: 2), L21CabinetCity(name: "杭州", total: 5, found: 1)]
    await source.script.set("上海", .success(shanghai))
    await source.script.set("杭州", .failure(.server))
    let flow = L21CabinetFlow(source: source, shopSource: L21CabinetShopFake())
    await flow.load()
    await flow.choose(city: "杭州")
    #expect(flow.phase == .failed)
    #expect(flow.currentCity?.name == "杭州")
    #expect(flow.cities.count == 2)
}

@MainActor @Test func anotherAccountStartsFromNothing() async throws {
    let source = L21CabinetScripted()
    await source.script.set("上海", .success(shanghai), delay: 100_000_000)
    let flow = L21CabinetFlow(source: source, shopSource: L21CabinetShopFake())
    flow.remember(account: "a")
    let late = Task { await flow.refresh() }
    await flow.load()
    #expect(flow.collection != nil)
    // A quiet read for account a is on the way when b signs in.
    let quiet = Task { await flow.refresh() }
    try await Task.sleep(nanoseconds: 10_000_000)
    flow.restart(for: "b")
    #expect(flow.account == "b")
    #expect(flow.collection == nil && flow.selectedID == nil && flow.lampItem == nil && flow.cities.isEmpty)
    await quiet.value
    await late.value
    // The old answer did not come back on screen.
    #expect(flow.collection == nil)
    #expect(flow.phase == .loading)
}

@Test func objectsWithoutADistrictStandLastOnOther() {
    let noPlace = L21CabinetEntry(id: "z", locked: false, name: "物件z", hint: nil, thumbnailURL: nil,
                                  place: L21CabinetPlace(cityName: "上海"), found: nil)
    #expect(noPlace.districtName.isEmpty)
    let shelves = L21Cabinet.shelves(collection([noPlace, entry("a", "静安"), entry("b", "长宁")],
                                                districts: [L21CabinetDistrict(name: "静安", total: 1, found: 0)]))
    #expect(shelves.map { $0.title(english: false) } == ["静安", "长宁", "其他"])
    #expect(shelves.last?.title(english: true) == "Other")
    #expect(shelves.last?.found == nil && shelves.last?.total == nil)
    #expect(shelves.last?.entries.map(\.id) == ["z"])
    #expect(Set(shelves.map(\.id)).count == shelves.count)
}

@Test func anOutlineNeedsAPictureWithAClearGround() {
    #expect(L21CabinetAlpha.hasAlpha(.premultipliedLast))
    #expect(L21CabinetAlpha.hasAlpha(.last))
    #expect(!L21CabinetAlpha.hasAlpha(.noneSkipLast))
    #expect(!L21CabinetAlpha.hasAlpha(CGImageAlphaInfo.none))
    #expect(!L21CabinetAlpha.hasAlpha(nil))
}

@Test func onlyAMostlyHorizontalDragTurnsTheStand() {
    #expect(L21ShopStand.turns(width: 40, height: 5))
    #expect(!L21ShopStand.turns(width: 5, height: 40))
    #expect(!L21ShopStand.turns(width: 20, height: 20))
}

/// An item view that answers only after a delay.
private struct L21CabinetSlowShop: L21ShopSource {
    var delay: UInt64 = 150_000_000
    let calls = L21CabinetCalls()

    func item(id: String) async throws -> L21ShopItem {
        await calls.item(id)
        try? await Task.sleep(nanoseconds: delay)
        return L21ShopItem(id: id, availability: .available, locked: false, name: "物件\(id)", story: nil, hint: nil,
                           shopName: "店", address: "路", modelFile: URL(fileURLWithPath: "/tmp/\(id).usdz"))
    }

    func collect(id: String, proof: L21ShopProof, recordPlace: Bool, requestID: String) async throws -> L21ShopCollectAnswer {
        throw L21ShopFailure.notOpen
    }

    func deleteFind(findID: String) async throws { throw L21ShopFailure.notOpen }
}

@MainActor @Test func theModelArrivesAfterAQuietRead() async throws {
    let source = L21CabinetScripted()
    await source.script.set("上海", .success(shanghai))
    let shop = L21CabinetSlowShop()
    let flow = L21CabinetFlow(source: source, shopSource: shop)
    await flow.load()
    #expect(flow.selectedID == "n")
    #expect(flow.lampItem == nil)
    // Coming back while the first model is still on its way.
    await flow.refresh()
    try await Task.sleep(nanoseconds: 300_000_000)
    #expect(flow.lampItem?.id == "n")
    // The model was asked for once: the quiet read did not start a second request.
    #expect(await shop.calls.items == ["n"])
}
