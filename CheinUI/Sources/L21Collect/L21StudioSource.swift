import CheinRoute
import Foundation

// MARK: - sc-make (L21Studio): data seam
//
// Contract: chengyin `docs/api/collectibles.md` (branch `feature/collectible-items`, PR 425), merchant endpoints
// `/api/merchant/collectible/{list, create, update, submit, pause, resume, retire, shop-code/regenerate}` and the
// existing upload `POST /api/common/uploadOSS`. Field names follow the older data layer of draft PR 495
// (`L18MerchantCollectiblesData`, `Core/CollectibleContracts.swift`) where they fit; that PR is not merged, so this lane
// keeps its own small protocol that one app file can later connect to it.
//
// Nothing here calls a server. Until the app registers a live source, `L21StudioNotOpen` answers "not open yet" and
// the page shows that once, with a way back.

@MainActor protocol L21StudioSource: AnyObject {
    /// `POST list` plus the shop the items belong to (location, time zone: needed by `create`).
    func list() async -> L21StudioResult<L21StudioList>
    /// `POST create`: idempotent by `requestId` (one per attempt).
    func create(_ body: L21StudioBody) async -> L21StudioResult<L21StudioItem>
    /// `POST update`: DRAFT / REJECTED only, with the version last read.
    func update(_ body: L21StudioBody) async -> L21StudioResult<L21StudioItem>
    func submit(itemID: Int, version: Int) async -> L21StudioResult<L21StudioItem>
    func pause(itemID: Int, version: Int) async -> L21StudioResult<L21StudioItem>
    func resume(itemID: Int, version: Int) async -> L21StudioResult<L21StudioItem>
    /// 下架: terminal. People who have it keep it.
    func retire(itemID: Int, version: Int) async -> L21StudioResult<L21StudioItem>
    /// 换一个码: the old code stops working at once.
    func newCode(itemID: Int, version: Int) async -> L21StudioResult<L21StudioItem>
    /// `uploadOSS`: the model (`.usdz` / `.glb`) or its one small picture. Capture pictures never go up.
    func upload(_ file: URL, kind: L21StudioUploadKind) async -> L21StudioResult<L21StudioAsset>
}

enum L21StudioResult<Value: Sendable>: Sendable {
    case done(Value)
    case failed(L21StudioFailure)
}

struct L21StudioShop: Equatable, Sendable {
    /// The merchant id: with the account it owns the draft on this phone.
    var id: String
    var name: String
    var timeZone: String
    var cityName: String
    var districtName: String
    var lat: Double
    var lng: Double
    /// `WGS84` / `GCJ02` / `BD09`; the server converts once.
    var coordSystem: String
    var radiusM: Int

    var zone: TimeZone { TimeZone(identifier: timeZone) ?? TimeZone(identifier: "Asia/Shanghai") ?? .current }
}

struct L21StudioItem: Equatable, Sendable, Identifiable {
    var id: Int
    var status: L21StudioStatus
    var version: Int
    var name: String
    var story: String
    /// `COMMON` / `LIMITED` / `HIDDEN`.
    var rarity: String
    var windowStart: Date?
    var windowEnd: Date?
    var fromMinute: Int?
    var toMinute: Int?
    var hiddenHint: String
    /// Only LIVE / PAUSED items carry a usable code; the page never shows it before the review said yes.
    var shopCode: String?
    var thumbnailURL: URL?
    var reviewReason: String?
    /// Exactly what the server says; nil = not sent.
    var collectors: Int?
    var weekFinds: Int?
    /// `model.assetId` / `thumbnail.assetId` and their `reviewState` (`HOLD` / `PENDING` / `APPROVED` / `REJECTED`).
    var modelAssetID: Int?
    var modelReview: String?
    var thumbnailAssetID: Int?
    var thumbnailReview: String?
}

struct L21StudioList: Equatable, Sendable {
    var items: [L21StudioItem]
    var activeLimit: Int
    /// The merchant's shop (from its profile). nil = no location yet: nothing can be created.
    var shop: L21StudioShop?

    /// v1 is one signature item: the newest one that is not retired, else the newest retired one.
    var current: L21StudioItem? {
        items.first { $0.status != .retired } ?? items.first
    }
}

struct L21StudioAsset: Equatable, Sendable {
    var assetID: Int
    /// `HOLD` / `PENDING` (models, manual review) or `APPROVED` (pictures).
    var reviewState: String
}

/// The body of `create` / `update`: text normalized as the server stores it, no pictures, no merchant id.
struct L21StudioBody: Equatable, Sendable {
    var requestID: String?
    var itemID: Int?
    var version: Int?
    var name: String
    var story: String
    var rarity: String
    var windowStart: Date?
    var windowEnd: Date?
    var fromMinute: Int?
    var toMinute: Int?
    var hiddenHint: String?
    var timeZone: String
    var cityName: String
    var districtName: String
    var lat: Double
    var lng: Double
    var coordSystem: String
    var radiusM: Int
    var modelAssetID: Int?
    var thumbnailAssetID: Int?

    /// nil while something is missing (the page keeps 交去审核 off then).
    static func make(_ draft: L21StudioDraft, shop: L21StudioShop?, now: Date) -> L21StudioBody? {
        guard let shop, draft.missing(now: now, zone: shop.zone, hasShop: true).filter({ $0 != .model }).isEmpty else { return nil }
        let window = draft.when.kind == .days ? draft.when.window(in: shop.zone) : nil
        let hours = draft.when.kind == .hours
        let hint = L21StudioText.normalized(draft.when.hint)
        return L21StudioBody(
            requestID: draft.itemID == nil ? draft.pendingRequestID : nil,
            itemID: draft.itemID,
            version: draft.itemID == nil ? nil : draft.version,
            name: L21StudioText.normalized(draft.name),
            story: L21StudioText.normalized(draft.story),
            rarity: draft.when.rarity,
            windowStart: window?.start,
            windowEnd: window?.end,
            fromMinute: hours ? draft.when.fromMinute : nil,
            toMinute: hours ? draft.when.toMinute : nil,
            hiddenHint: hours && !hint.isEmpty ? hint : nil,
            timeZone: shop.timeZone,
            cityName: String(shop.cityName.prefix(20)),
            districtName: String(shop.districtName.prefix(20)),
            lat: shop.lat,
            lng: shop.lng,
            coordSystem: shop.coordSystem,
            radiusM: min(max(shop.radiusM, 30), 300),
            modelAssetID: draft.modelAssetID,
            thumbnailAssetID: draft.thumbnailAssetID
        )
    }

    /// Everything the review sees (not the request id, item id or version): two bodies with the same fingerprint
    /// make the same draft.
    var fingerprint: String {
        let parts: [String] = [
            name, story, rarity,
            windowStart.map { String($0.timeIntervalSince1970) } ?? "-", windowEnd.map { String($0.timeIntervalSince1970) } ?? "-",
            fromMinute.map(String.init) ?? "-", toMinute.map(String.init) ?? "-", hiddenHint ?? "-",
            modelAssetID.map(String.init) ?? "-", thumbnailAssetID.map(String.init) ?? "-"
        ]
        return parts.joined(separator: "\u{1F}")
    }

    /// ISO-8601 with an offset, as the server requires.
    static func iso(_ date: Date) -> String {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f.string(from: date)
    }
}

extension L21StudioDraft {
    /// Remembers what goes out first with the pending request id (a repeat of the attempt keeps the first one).
    mutating func noteSent(_ body: L21StudioBody) {
        if pendingFingerprint == nil { pendingFingerprint = body.fingerprint }
    }

    /// A repeated request id answers with the draft first sent; if the text changed since, it needs an update before submit.
    func needsUpdate(after body: L21StudioBody) -> Bool {
        guard let first = pendingFingerprint else { return false }
        return first != body.fingerprint
    }

    /// What has to be made again after the review said no to a file.
    enum Redo: Hashable, Sendable { case model, picture }

    /// A draft or sent-back item from the server: everything the shop made comes back (text, time, model and picture),
    /// except a file the review said no to.
    mutating func take(_ item: L21StudioItem, zone: TimeZone, today: L21StudioDay) -> Set<Redo> {
        itemID = item.id
        version = item.version
        pendingRequestID = nil
        name = item.name
        story = item.story
        when = L21StudioWhen.taken(rarity: item.rarity, windowStart: item.windowStart, windowEnd: item.windowEnd,
                                   fromMinute: item.fromMinute, toMinute: item.toMinute, hint: item.hiddenHint, zone: zone, today: today)
        var redo: Set<Redo> = []
        if item.modelReview == "REJECTED" || item.modelAssetID == nil {
            // The picture is made from the model: a new model brings a new picture.
            modelAssetID = nil
            thumbnailAssetID = nil
            if item.modelReview == "REJECTED" { redo.insert(.model) }
        } else {
            modelAssetID = item.modelAssetID
            if item.thumbnailReview == "REJECTED" {
                thumbnailAssetID = nil
                redo.insert(.picture)
            } else {
                thumbnailAssetID = item.thumbnailAssetID
            }
        }
        return redo
    }
}

/// The live source until the app connects one: always "not open yet".
@MainActor final class L21StudioNotOpen: L21StudioSource {
    func list() async -> L21StudioResult<L21StudioList> { .failed(.notOpen) }
    func create(_ body: L21StudioBody) async -> L21StudioResult<L21StudioItem> { .failed(.notOpen) }
    func update(_ body: L21StudioBody) async -> L21StudioResult<L21StudioItem> { .failed(.notOpen) }
    func submit(itemID: Int, version: Int) async -> L21StudioResult<L21StudioItem> { .failed(.notOpen) }
    func pause(itemID: Int, version: Int) async -> L21StudioResult<L21StudioItem> { .failed(.notOpen) }
    func resume(itemID: Int, version: Int) async -> L21StudioResult<L21StudioItem> { .failed(.notOpen) }
    func retire(itemID: Int, version: Int) async -> L21StudioResult<L21StudioItem> { .failed(.notOpen) }
    func newCode(itemID: Int, version: Int) async -> L21StudioResult<L21StudioItem> { .failed(.notOpen) }
    func upload(_ file: URL, kind: L21StudioUploadKind) async -> L21StudioResult<L21StudioAsset> { .failed(.notOpen) }
}

enum L21StudioSources {
    /// A registered source, the DEBUG sample where samples are allowed, otherwise not open.
    @MainActor static func current() -> L21StudioSource {
        if let live = CheinData.resolve(L21StudioSource.self) { return live }
        #if DEBUG
        if CheinData.samplesAllowed { return L21StudioSample.shared }
        #endif
        return L21StudioNotOpen()
    }
}

#if DEBUG
/// Previews, CheinHost and tests only. Follows the server's status machine and its text rule.
@MainActor final class L21StudioSample: L21StudioSource {
    static let shared = L21StudioSample()
    static let shop = L21StudioShop(id: "5", name: "河畔咖啡", timeZone: "Asia/Shanghai", cityName: "上海", districtName: "静安",
                                    lat: 31.2421, lng: 121.4605, coordSystem: "WGS84", radiusM: 100)
    var items: [L21StudioItem] = []
    /// Small pictures the server refuses at submit (an older non-PNG upload).
    var nonPNGThumbnails: Set<Int> = []
    private var byRequest: [String: Int] = [:]
    private var nextID = 42
    private let alphabet = Array("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")

    static func item(_ status: L21StudioStatus) -> L21StudioItem {
        L21StudioItem(id: 42, status: status, version: 5, name: "河畔铜壶", story: "老板从苏州河边的旧货摊淘来，每天第一壶都用它。",
                      rarity: "HIDDEN", fromMinute: 1200, toMinute: 1440, hiddenHint: "有人在晚上 8 点以后见过它",
                      shopCode: status.showsCode ? "AB3C9D" : nil,
                      reviewReason: status == .rejected ? "故事里有优惠信息" : nil,
                      collectors: status.showsNumbers ? 118 : nil, weekFinds: status.showsNumbers ? 23 : nil,
                      modelAssetID: 100, modelReview: status == .review ? "HOLD" : "APPROVED",
                      thumbnailAssetID: 101, thumbnailReview: "APPROVED")
    }

    private func wait() async { try? await Task.sleep(nanoseconds: 350_000_000) }

    func list() async -> L21StudioResult<L21StudioList> {
        await wait()
        return .done(L21StudioList(items: items.reversed(), activeLimit: 6, shop: Self.shop))
    }

    func create(_ body: L21StudioBody) async -> L21StudioResult<L21StudioItem> {
        await wait()
        if let rid = body.requestID, let id = byRequest[rid], let item = items.first(where: { $0.id == id }) { return .done(item) }
        if let refused = check(body) { return .failed(refused) }
        var item = Self.item(.draft)
        item.id = nextID; nextID += 1; item.version = 0
        apply(body, to: &item)
        items.append(item)
        if let rid = body.requestID { byRequest[rid] = item.id }
        return .done(item)
    }

    func update(_ body: L21StudioBody) async -> L21StudioResult<L21StudioItem> {
        await wait()
        guard let id = body.itemID, let index = items.firstIndex(where: { $0.id == id }) else { return .failed(.notFound) }
        guard items[index].status.editable else { return .failed(.stateConflict) }
        guard body.version == items[index].version else { return .failed(.versionConflict) }
        if let refused = check(body) { return .failed(refused) }
        apply(body, to: &items[index])
        items[index].status = .draft
        items[index].reviewReason = nil
        items[index].version += 1
        return .done(items[index])
    }

    func submit(itemID: Int, version: Int) async -> L21StudioResult<L21StudioItem> {
        if let item = items.first(where: { $0.id == itemID }), let picture = item.thumbnailAssetID, nonPNGThumbnails.contains(picture) {
            return .failed(.thumbnailNotPNG)
        }
        return await move(itemID, version, from: [.draft, .rejected], to: .review)
    }
    func pause(itemID: Int, version: Int) async -> L21StudioResult<L21StudioItem> { await move(itemID, version, from: [.live], to: .paused) }
    func resume(itemID: Int, version: Int) async -> L21StudioResult<L21StudioItem> { await move(itemID, version, from: [.paused], to: .live) }
    func retire(itemID: Int, version: Int) async -> L21StudioResult<L21StudioItem> {
        await move(itemID, version, from: [.draft, .review, .live, .paused, .rejected, .retired], to: .retired)
    }

    func newCode(itemID: Int, version: Int) async -> L21StudioResult<L21StudioItem> {
        await wait()
        guard let index = items.firstIndex(where: { $0.id == itemID }) else { return .failed(.notFound) }
        guard items[index].version == version else { return .failed(.versionConflict) }
        guard items[index].status.showsCode else { return .failed(.stateConflict) }
        items[index].shopCode = String((0..<6).map { _ in alphabet.randomElement() ?? "A" })
        items[index].version += 1
        return .done(items[index])
    }

    func upload(_ file: URL, kind: L21StudioUploadKind) async -> L21StudioResult<L21StudioAsset> {
        await wait()
        return .done(L21StudioAsset(assetID: kind == .model ? 100 : 101, reviewState: kind == .model ? "HOLD" : "APPROVED"))
    }

    private func check(_ body: L21StudioBody) -> L21StudioFailure? {
        if L21StudioText.looksPromotional([body.name, body.story, body.hiddenHint ?? ""].joined(separator: " ")) {
            return .textRejected("收藏品不带价格和优惠信息,写这件东西本身的故事就好")
        }
        return nil
    }

    private func apply(_ body: L21StudioBody, to item: inout L21StudioItem) {
        item.name = body.name; item.story = body.story; item.rarity = body.rarity
        item.windowStart = body.windowStart; item.windowEnd = body.windowEnd
        item.fromMinute = body.fromMinute; item.toMinute = body.toMinute; item.hiddenHint = body.hiddenHint ?? ""
        item.modelAssetID = body.modelAssetID; item.thumbnailAssetID = body.thumbnailAssetID
    }

    private func move(_ id: Int, _ version: Int, from: Set<L21StudioStatus>, to: L21StudioStatus) async -> L21StudioResult<L21StudioItem> {
        await wait()
        guard let index = items.firstIndex(where: { $0.id == id }) else { return .failed(.notFound) }
        guard items[index].version == version else { return .failed(.versionConflict) }
        guard from.contains(items[index].status) else { return .failed(.stateConflict) }
        items[index].status = to
        items[index].version += 1
        if to.showsCode, items[index].shopCode == nil { items[index].shopCode = "AB3C9D" }
        if to.showsNumbers {
            items[index].collectors = items[index].collectors ?? 0
            items[index].weekFinds = items[index].weekFinds ?? 0
        }
        return .done(items[index])
    }
}
#endif
