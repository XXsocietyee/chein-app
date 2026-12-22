import CheinDesign
import CheinRoute
import CoreGraphics
import Foundation
#if canImport(UIKit)
import UIKit
#endif

// sc-collection drawn again as a cabinet (handoff/ui2-1222/r5-phones.html #co; HTML
// proto/pages/scan-collectible/zzzzzz-sc-collection.js). What the page needs from the server: chengyin
// `docs/api/collectibles.md` (branch feature/collectible-items, PR 425, switch `collectibles`, off by default):
// - `GET /api/collectible/collection?city=` → `cityName`, `districts[{districtName,total,found}]`, `total`, `found`,
//   `items[Item]`. The list sends found items first (newest first), then the rest.
// - `GET /api/collectible/cities` → `cities[{cityName,liveCount,foundCount}]`.
// - The object under the lamp: `GET /api/collectible/item/{id}` through `L21ShopSource` (sc-find, PR 778). Only that
//   view carries the model; the list carries `thumbnailUrl` only.
//
// Rules the page keeps:
// - Counts are shown exactly as sent; the page never counts them itself.
// - A hidden item not found (`locked`) has only its hint: no name, no picture, no shop, no time.
// - Only what is certain has colour: not found is the dark outline, and the words say it too.

/// One object on a shelf (the player Item of the list).
struct L21CabinetEntry: Identifiable, Equatable, Sendable {
    enum Look: Equatable, Sendable {
        /// Found: its own picture and colours.
        case found
        /// Not found yet: the picture drawn as a dark outline.
        case outline
        /// Hidden and not found: the cloth and the hint, nothing else.
        case covered
    }

    let id: String
    let districtName: String
    /// Hidden and not found (`locked`).
    let locked: Bool
    let name: String?
    let hint: String?
    let shopName: String?
    /// `place.merchantId`, for 在<shop>.
    let merchantID: String?
    /// `thumbnailUrl`: drawn as a silhouette while not found.
    let thumbnailURL: URL?
    let found: L21ShopFound?
    /// The shop's time zone (`place.timeZone`), for the day shown.
    let timeZone: TimeZone
    /// Debug samples only: the flat sticker that stands in for the thumbnail.
    let sampleArt: String?

    /// A locked entry keeps only its hint, whatever else arrives.
    init(id: String, districtName: String, locked: Bool, name: String?, hint: String?, shopName: String?, merchantID: String? = nil,
         thumbnailURL: URL? = nil, found: L21ShopFound? = nil,
         timeZone: TimeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current, sampleArt: String? = nil) {
        let covered = locked && found == nil
        self.id = id
        self.districtName = districtName
        self.locked = covered
        self.name = covered ? nil : name
        self.hint = covered ? hint : nil
        self.shopName = covered ? nil : shopName
        self.merchantID = covered ? nil : merchantID
        self.thumbnailURL = covered ? nil : thumbnailURL
        self.found = found
        self.timeZone = timeZone
        self.sampleArt = covered ? nil : sampleArt
    }

    /// From the server's Item: a hidden object not found takes only `districtName` from `place` (it decides the shelf).
    /// The shop name, the address and the merchant that `place` may still carry are dropped here, so the page neither
    /// keeps nor reads them out.
    init(id: String, locked: Bool, name: String?, hint: String?, thumbnailURL: URL?, place: L21CabinetPlace,
         found: L21ShopFound?) {
        let covered = locked && found == nil
        self.init(id: id, districtName: place.districtName ?? "", locked: locked, name: name, hint: hint,
                  shopName: covered ? nil : place.merchantName, merchantID: covered ? nil : place.merchantID,
                  thumbnailURL: thumbnailURL, found: found,
                  timeZone: place.timeZone.flatMap(TimeZone.init(identifier:)) ?? TimeZone(identifier: "Asia/Shanghai") ?? .current)
    }

    var isFound: Bool { found != nil }

    var look: Look {
        if found != nil { return .found }
        return locked ? .covered : .outline
    }
}

/// The Item's `place` as the server sends it, every field optional (backend PR 425): while an object is hidden,
/// `place` carries only `cityName`, `districtName` and `timeZone`; `merchantId`, `merchantName`, `address`, `lat` and
/// `lng` are null. Only `L21CabinetEntry` reads it, and for a hidden object not found only `districtName`.
struct L21CabinetPlace: Equatable, Sendable {
    var merchantID: String? = nil
    var merchantName: String? = nil
    var address: String? = nil
    var cityName: String? = nil
    var districtName: String? = nil
    var latitude: Double? = nil
    var longitude: Double? = nil
    var timeZone: String? = nil
}

/// One district as the server sends it.
struct L21CabinetDistrict: Equatable, Sendable {
    let name: String
    let total: Int
    let found: Int
}

/// One city of the picker (`liveCount` / `foundCount`).
struct L21CabinetCity: Identifiable, Equatable, Sendable {
    let name: String
    let total: Int
    let found: Int
    var id: String { name }
}

/// The answer of `collection`.
struct L21CabinetCollection: Equatable, Sendable {
    let cityName: String
    let districts: [L21CabinetDistrict]
    let total: Int
    let found: Int
    let items: [L21CabinetEntry]
}

/// One shelf: a district with its counts as sent and its objects in the list's order.
struct L21CabinetShelf: Identifiable, Equatable, Sendable {
    let name: String
    /// nil when the server sent objects for a district it did not count: then no numbers are shown.
    let found: Int?
    let total: Int?
    let entries: [L21CabinetEntry]
    var id: String { name.isEmpty ? "-other" : name }
    /// The objects without a district.
    var isOther: Bool { name.isEmpty }

    /// The shelf's title: its district, or 其他 / Other.
    func title(english: Bool) -> String { isOther ? (english ? "Other" : "其他") : name }

    /// Five on a row, more rows for more objects.
    var rows: [[L21CabinetEntry]] { L21Cabinet.rows(entries) }
}

/// The data the page needs. The live implementation lives in the app; nothing registered means "not open yet".
protocol L21CabinetSource: Sendable {
    /// `GET /api/collectible/collection`; nil asks for the server's default city.
    func collection(city: String?) async throws -> L21CabinetCollection
    /// `GET /api/collectible/cities`.
    func cities() async throws -> [L21CabinetCity]
}

/// The source with the switch off: every call says "not open yet".
struct L21CabinetClosedSource: L21CabinetSource {
    func collection(city: String?) async throws -> L21CabinetCollection { throw L21ShopFailure.notOpen }
    func cities() async throws -> [L21CabinetCity] { throw L21ShopFailure.notOpen }
}

/// The page's rules, kept apart from the views so they can be tested.
enum L21Cabinet {
    static let perRow = 5

    /// One shelf per district in the server's order; the objects of each in the list's order. Objects of a district the
    /// server did not list get a shelf of their own at the end, without numbers; objects without a district
    /// (`districtName` null) stand last of all on the 其他 shelf, also without numbers.
    static func shelves(_ collection: L21CabinetCollection) -> [L21CabinetShelf] {
        var shelves = collection.districts.map { district in
            L21CabinetShelf(name: district.name, found: district.found, total: district.total,
                            entries: collection.items.filter { $0.districtName == district.name })
        }
        let named = Set(collection.districts.map(\.name))
        var extra: [String] = []
        for item in collection.items where !item.districtName.isEmpty && !named.contains(item.districtName) && !extra.contains(item.districtName) {
            extra.append(item.districtName)
        }
        shelves += extra.map { name in
            L21CabinetShelf(name: name, found: nil, total: nil, entries: collection.items.filter { $0.districtName == name })
        }
        let other = collection.items.filter { $0.districtName.isEmpty }
        if !other.isEmpty {
            shelves.append(L21CabinetShelf(name: "", found: nil, total: nil, entries: other))
        }
        return shelves
    }

    static func rows(_ entries: [L21CabinetEntry]) -> [[L21CabinetEntry]] {
        stride(from: 0, to: entries.count, by: perRow).map { Array(entries[$0..<min($0 + perRow, entries.count)]) }
    }

    /// The page opens with the newest found object: the first found one in the list (the server sends them newest
    /// first). Nothing found: nil, the empty stand.
    static func firstPick(_ items: [L21CabinetEntry]) -> String? {
        items.first(where: \.isFound)?.id
    }

    /// The city has no collectibles at all.
    static func hasNoShops(_ collection: L21CabinetCollection) -> Bool {
        collection.total == 0 && collection.items.isEmpty
    }

    /// 1 … 0 lamp: full for a found object and the empty stand, down for the rest.
    static func lampUp(_ entry: L21CabinetEntry?) -> Bool {
        entry?.isFound ?? true
    }

    static func day(_ date: Date, timeZone: TimeZone, english: Bool) -> String {
        let format = DateFormatter()
        format.timeZone = timeZone
        format.locale = Locale(identifier: english ? "en_US" : "zh_CN")
        format.setLocalizedDateFormatFromTemplate(english ? "MMMd" : "Md")
        return format.string(from: date)
    }

    /// The line under the name: shop · 编号 N · day. Only for a found object, only from its find.
    static func foundLine(_ entry: L21CabinetEntry, english: Bool) -> String? {
        guard let found = entry.found else { return nil }
        let day = day(found.foundAt, timeZone: entry.timeZone, english: english)
        let number = english ? "No. \(found.collectorNo)" : "编号 \(found.collectorNo)"
        return [entry.shopName, number, day].compactMap { $0 }.joined(separator: " · ")
    }

    /// The full sentence VoiceOver reads for an object on a shelf.
    static func label(_ entry: L21CabinetEntry, english: Bool) -> String {
        switch entry.look {
        case .found:
            return [entry.name, foundLine(entry, english: english)].compactMap { $0 }.joined(separator: english ? ", " : "，")
        case .outline:
            guard let shop = entry.shopName else { return english ? "Not collected" : "未收藏" }
            return english ? "Not collected, \(shop)" : "未收藏，\(shop)"
        case .covered:
            let head = english ? "Hidden collectible" : "隐藏收藏品"
            guard let hint = entry.hint, !hint.isEmpty else { return head }
            return head + (english ? ", " : "，") + hint
        }
    }

    /// found / total as sent.
    static func count(found: Int?, total: Int?) -> String? {
        guard let found, let total else { return nil }
        return "\(found) / \(total)"
    }
}

/// A small picture of the list, read from `thumbnailUrl`.
enum L21CabinetAlpha {
    /// Whether a picture has a clear ground: without an alpha channel a template is a filled square.
    static func hasAlpha(_ info: CGImageAlphaInfo?) -> Bool {
        switch info {
        case nil, .none?, .noneSkipFirst?, .noneSkipLast?: return false
        default: return true
        }
    }
}

#if canImport(UIKit)
struct L21CabinetThumbnail: @unchecked Sendable {
    let image: UIImage
    let hasAlpha: Bool

    static func load(_ url: URL) async -> L21CabinetThumbnail? {
        guard let answer = try? await URLSession.shared.data(from: url) else { return nil }
        let (data, response) = answer
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) { return nil }
        guard let image = UIImage(data: data) else { return nil }
        return L21CabinetThumbnail(image: image, hasAlpha: L21CabinetAlpha.hasAlpha(image.cgImage?.alphaInfo))
    }
}
#endif

/// What the page shows while it loads, after an answer, or when it cannot.
enum L21CabinetPhase: Equatable, Sendable {
    case loading
    case loaded(L21CabinetCollection)
    case notOpen
    case signedOut
    /// The request did not leave the phone: only then does the page say to check the network.
    case offline
    case failed

    static func phase(for error: Error) -> L21CabinetPhase {
        switch error as? L21ShopFailure {
        case .notOpen?: .notOpen
        case .signedOut?: .signedOut
        case .offline?: .offline
        default: .failed
        }
    }
}

enum L21CabinetSources {
    /// The source and whether it is the Debug sample one (then the route's state opens directly).
    @MainActor static func resolve() -> (source: any L21CabinetSource, isSample: Bool) {
        switch CheinData.source((any L21CabinetSource).self, page: "sc-collection") {
        case let .live(source): return (source, false)
        case .sample:
            #if DEBUG
            return (L21CabinetSampleSource(), true)
            #else
            return (L21CabinetClosedSource(), false)
            #endif
        case .unavailable: return (L21CabinetClosedSource(), false)
        }
    }
}

#if DEBUG
/// Previews, CheinHost and unit tests only: the drawing's ten objects of Shanghai, and Hangzhou with no shops yet.
struct L21CabinetSampleSource: L21CabinetSource {
    var nothingFound = false
    var delay: UInt64 = 400_000_000

    /// The list order as the server sends it: found (newest first), then the rest.
    static let order = ["c1", "c2", "c3", "c5", "c6", "c7", "c9", "c8", "x1", "x2", "x3", "c12", "c10"]

    /// Three more not-found objects of 黄浦 (this page's samples only), so a shelf with more than five can be seen.
    static let extra: [L21CabinetEntry] = [("x1", "紫砂小壶", "老城隍庙茶庄", "teapot"), ("x2", "蟹粉小笼", "南翔馒头店", "steamer"),
                                           ("x3", "荷花灯", "城隍庙灯笼铺", "lantern")].map { id, name, shop, art in
        L21CabinetEntry(id: id, districtName: "黄浦", locked: false, name: name, hint: nil, shopName: shop, merchantID: "m-" + id, sampleArt: art)
    }
    static let shanghai = "上海"
    static let hangzhou = "杭州"

    static func entry(_ sample: L21Item, found: Bool) -> L21CabinetEntry {
        let hidden = sample.rarity == .hidden
        return L21CabinetEntry(
            id: sample.id,
            districtName: sample.district.zh,
            locked: hidden && !found,
            name: sample.name.zh,
            hint: sample.hint?.zh,
            shopName: sample.shop.zh,
            merchantID: "m-" + sample.id,
            found: found ? L21ShopFound(findID: "f-" + sample.id, collectorNo: sample.number ?? 4,
                                        foundAt: foundAt[sample.id] ?? Date(timeIntervalSince1970: 1_766_043_720), locationRecorded: false) : nil,
            sampleArt: sample.art
        )
    }

    /// The drawing's days (12月18日, 12月10日, …) as instants in Shanghai.
    private static let foundAt: [String: Date] = [
        "c1": Date(timeIntervalSince1970: 1_766_043_720), "c2": Date(timeIntervalSince1970: 1_765_364_700),
        "c3": Date(timeIntervalSince1970: 1_765_358_400), "c5": Date(timeIntervalSince1970: 1_764_397_800),
        "c6": Date(timeIntervalSince1970: 1_763_594_100), "c7": Date(timeIntervalSince1970: 1_759_480_800)
    ]

    static func collection(nothingFound: Bool) -> L21CabinetCollection {
        let items = order.compactMap { id -> L21CabinetEntry? in
            if let sample = L21Sample.items.first(where: { $0.id == id }) { return entry(sample, found: !nothingFound && sample.isFound) }
            return extra.first { $0.id == id }
        }
        // The sample sends its districts the way the server would; the page shows them as they come.
        var names: [String] = []
        for item in items where !names.contains(item.districtName) { names.append(item.districtName) }
        let districts = names.map { name in
            L21CabinetDistrict(name: name, total: items.filter { $0.districtName == name }.count,
                               found: items.filter { $0.districtName == name && $0.isFound }.count)
        }
        return L21CabinetCollection(cityName: shanghai, districts: districts, total: items.count,
                                    found: items.filter(\.isFound).count, items: items)
    }

    static let noShops = L21CabinetCollection(cityName: hangzhou, districts: [], total: 0, found: 0, items: [])

    func collection(city: String?) async throws -> L21CabinetCollection {
        try await Task.sleep(nanoseconds: delay)
        return city == Self.hangzhou ? Self.noShops : Self.collection(nothingFound: nothingFound)
    }

    func cities() async throws -> [L21CabinetCity] {
        let shanghai = Self.collection(nothingFound: nothingFound)
        return [L21CabinetCity(name: Self.shanghai, total: shanghai.total, found: shanghai.found),
                L21CabinetCity(name: Self.hangzhou, total: 0, found: 0)]
    }
}
#endif
