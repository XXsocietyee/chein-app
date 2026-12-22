#if DEBUG
import Foundation
import CheinRoute
import CheinDesign

/// Fixture-world provider for lane L05 (the `journey` block of `handoff/fixtures/fixture-passport-1224.json`).
/// Debug only: reads come from the fixture document, writes succeed in memory and never reach a server, Core or the disk.
@MainActor
public final class L05JourneyFixtureData: L05JourneyData {
    private let signedIn: Bool
    private let cameraEnabled: Bool
    private let promo: L05JourneyPromoLive
    private let xmas: L05JourneyXmasLive
    private let badges: L05JourneyBadgeWallLive
    private let stamps: [L05JourneyStampLive]
    private var objects: [L05JourneyObjectLive]
    private var nextStampID = 7001

    /// `doc` is the whole passport fixture document; the lane reads its `journey` block (or the top level when the
    /// document has no such block).
    public init(_ doc: CheinFixtureNode) {
        let j = doc["journey"] ?? doc
        signedIn = j.bool("signedIn", true)
        cameraEnabled = j.bool("stampCameraEnabled", true)

        let p = j["promo"] ?? .null
        promo = L05JourneyPromoLive(
            buckets: p.list("buckets").map { b in
                L05JourneyPromoBucket(kind: b.str("kind"), amount: b.optStr("amount"), multiCurrency: b.bool("multiCurrency"), count: b.optInt("count"))
            },
            heldOrders: p.optInt("heldOrders"),
            deals: p.list("deals").map { d in
                L05JourneyPromoDeal(id: d.str("id"), title: d.optStr("title"), attributed: d.optInt("attributed"),
                                    paid: d.optInt("paid"), refunded: d.optInt("refunded"))
            },
            links: p.list("links").map { l in
                L05JourneyPromoLink(id: l.str("id"), title: l.optStr("title"), active: l.bool("active"), expires: l.optStr("expires"))
            }
        )

        let x = j["xmas"] ?? .null
        xmas = L05JourneyXmasLive(cities: x.list("cities").map { c in
            L05JourneyXmasCity(id: c.str("id"), trees: c.int("trees"), routes: c.int("routes"), lit: c.int("lit"))
        })

        let w = j["badges"] ?? .null
        badges = L05JourneyBadgeWallLive(
            badges: w.list("items").map { b in
                L05JourneyBadgeLive(
                    id: b.str("id"),
                    code: b.str("code"),
                    family: L05JourneyBadgeLive.Family(rawValue: b.str("family")) ?? .achievement,
                    name: b.str("name"),
                    nameEn: b.str("nameEn"),
                    track: b.int("track"),
                    statement: b.str("statement"),
                    condition: b.str("condition"),
                    obtained: b.optStr("obtained"),
                    locked: b.bool("locked"),
                    image: b.str("image")
                )
            },
            partial: w.bool("partial")
        )

        stamps = j.list("stamps").map { s in
            L05JourneyStampLive(id: s.str("id"), picture: s.str("picture"), caption: s.str("caption"), date: s.str("date"))
        }

        objects = j.list("objects").map { o in
            L05JourneyObjectLive(id: o.str("id"), title: o.str("title"), category: o.str("category", "other"),
                                 place: o.str("place"), picture: o.str("picture"), generating: o.bool("generating"))
        }
    }

    // MARK: L05JourneyData

    public var l05IsSignedIn: Bool { signedIn }

    public func l05Promo() async -> CheinLoad<L05JourneyPromoLive> { .loaded(promo) }

    public func l05Xmas() async -> CheinLoad<L05JourneyXmasLive> { .loaded(xmas) }

    public func l05Badges() async -> CheinLoad<L05JourneyBadgeWallLive> {
        if badges.badges.isEmpty && !badges.partial { return .empty }
        return .loaded(badges)
    }

    public func l05Stamps(page: Int, pageSize: Int) async -> CheinLoad<L05JourneyStampPageLive> {
        let size = max(1, pageSize)
        let start = max(0, page - 1) * size
        if stamps.isEmpty && page <= 1 { return .empty }
        guard start < stamps.count else { return .loaded(L05JourneyStampPageLive(stamps: [], hasMore: false)) }
        let end = min(stamps.count, start + size)
        return .loaded(L05JourneyStampPageLive(stamps: Array(stamps[start..<end]), hasMore: end < stamps.count))
    }

    public func l05Objects(category: String) async -> CheinLoad<L05JourneyObjectsLive> {
        let picked = category == "all" || category.isEmpty ? objects : objects.filter { $0.category == category }
        if picked.isEmpty { return .empty }
        return .loaded(L05JourneyObjectsLive(objects: picked))
    }

    public func l05RenameObject(id: String, title: String) async -> L05JourneyRenameResult {
        guard let index = objects.firstIndex(where: { $0.id == id }) else { return .failed(message: CheinFixtureCopy.refused.zh) }
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .failed(message: nil) }
        objects[index].title = trimmed
        return .renamed(title: trimmed)
    }

    public var l05StampCameraEnabled: Bool { cameraEnabled }

    public func l05SaveStamp(jpeg: Data, caption: String) async -> L05JourneyStampSaveResult {
        nextStampID += 1
        return .saved(id: nextStampID)
    }
}
#endif
