import CheinDesign
import CheinRoute
import Foundation

// sc-find / sc-item — what the page needs from the server (chengyin `docs/api/collectibles.md`, switch `collectibles`,
// draft, off by default). The names follow the draft data layer of PR 495 (`Core/CollectibleContracts.swift`:
// `PlayerCollectible`, `CollectibleFound`, `CollectibleCollectBody`, `CollectibleFailure`) where they fit; that PR is not
// merged and its Core types are not visible from this package, so the lane keeps its own small value types and one
// app file can map Core onto them later (`CheinData.register(L21ShopSource.self, …)`).
//
// Rules the page keeps:
// - The proof of presence is the counter code or one position fix. That the object was placed in AR never is.
// - The collector number, the date and "第 N 个" come only from the server's answer.
// - One request id per attempt; a retry after an unknown result (the request may have reached the server) keeps it.

/// `availability` of a player item.
enum L21ShopAvailability: String, Equatable, Sendable {
    case available = "AVAILABLE"
    case notStarted = "NOT_STARTED"
    case ended = "ENDED"
    case hiddenNotNow = "HIDDEN_NOT_NOW"
    case notFindable = "NOT_FINDABLE"
}

/// `found` of a player item, or the collect answer.
struct L21ShopFound: Equatable, Sendable {
    let findID: String
    let collectorNo: Int
    let foundAt: Date
    /// The place was kept because the person ticked 记下在哪找到的 (`locationRecorded`).
    let locationRecorded: Bool
}

/// The player view of one collectible (`PlayerCollectible`).
struct L21ShopItem: Equatable, Sendable {
    let id: String
    let availability: L21ShopAvailability
    /// Hidden and not found: no name, story or model, only `hint`.
    let locked: Bool
    let name: String?
    let story: String?
    let hint: String?
    /// `place.merchantName`; nil while a hidden object is still hidden (the server leaves out the shop).
    let shopName: String?
    /// `place.address`; nil while hidden.
    let address: String?
    /// `place.districtName`; also sent while hidden.
    var districtName: String? = nil
    /// `window.endsAt` of a limited item.
    var endsAt: Date? = nil
    /// The shop's time zone (`place.timeZone`), for dates shown to the person.
    var timeZone: TimeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
    /// The model, already downloaded by the source (`model.url` is a short-lived signed URL). The page only reads it.
    /// Contract for the source: the file lives in the app's Caches directory under `L21Shop/<account>/<itemId>.<usdz|glb>`
    /// (never Documents, never backed up); it is replaced on the next `item(id:)` read, and the account's folder is removed
    /// on sign-out or account change. The system may also purge Caches at any time: the source downloads again.
    var modelFile: URL? = nil
    /// Debug samples only: the flat sticker that stands in for a model.
    var sampleArt: String? = nil
    var found: L21ShopFound? = nil
}

extension L21ShopItem {
    /// 去这家店 and 导航过去 need a shop and its address.
    var canGo: Bool { !(shopName ?? "").isEmpty && !(address ?? "").isEmpty }

    /// The title of the outline while the object is hidden: its hint, else 藏在<district>, else 还藏着. Never empty.
    func hiddenTitle(english: Bool) -> String {
        if let hint, !hint.isEmpty { return hint }
        if let districtName, !districtName.isEmpty { return english ? "Hidden in \(districtName)" : "藏在\(districtName)" }
        return english ? "Still hidden" : "还藏着"
    }
}

/// What proves the person is in the shop.
enum L21ShopProof: Equatable, Sendable {
    /// The six characters on the counter, already normalised.
    case code(String)
    /// One fix of 100 m or better.
    case position(latitude: Double, longitude: Double, accuracy: Double)

    var isCode: Bool { if case .code = self { true } else { false } }
}

/// The answer to 收下.
struct L21ShopCollectAnswer: Equatable, Sendable {
    /// A repeat returns the first record.
    let already: Bool
    let found: L21ShopFound
}

/// Why a call did not give a yes (`CollectibleFailure`, plus the two network outcomes the page must tell apart).
enum L21ShopFailure: Error, Equatable, Sendable {
    /// Switch off, or no live source: the page says "not open yet" once.
    case notOpen
    case signedOut
    case notFound
    case notAvailable(L21ShopAvailability?)
    /// Position outside the radius, or the wrong counter code.
    case notAtShop
    /// Position worse than 100 m: offer the code.
    case locationUnknown
    case badRequest
    case rateLimited
    /// The request did not leave the phone.
    case offline
    /// The request may have reached the server (timeout, connection lost after sending).
    case unknownResult
    case server

    /// `code` + `errorCode` of the RuoYi envelope.
    init(code: Int, errorCode: String?, availability: String? = nil) {
        switch errorCode {
        case "COLLECTIBLE_DISABLED": self = .notOpen
        case "COLLECTIBLE_LOGIN_REQUIRED": self = .signedOut
        case "COLLECTIBLE_NOT_FOUND": self = .notFound
        case "COLLECTIBLE_NOT_AVAILABLE": self = .notAvailable(availability.flatMap(L21ShopAvailability.init(rawValue:)))
        case "COLLECTIBLE_NOT_AT_SHOP": self = .notAtShop
        case "COLLECTIBLE_LOCATION_UNKNOWN": self = .locationUnknown
        case "COLLECTIBLE_BAD_REQUEST": self = .badRequest
        default:
            switch code {
            case 401: self = .signedOut
            case 404: self = .notFound
            case 429: self = .rateLimited
            case 400, 422: self = .badRequest
            default: self = .server
            }
        }
    }
}

/// The data the two pages need. The live implementation lives in the app; nothing registered means "not open yet".
/// `item(id:)` hands over the model as a local file (see `L21ShopItem.modelFile` for where it is kept and when it goes).
protocol L21ShopSource: Sendable {
    func item(id: String) async throws -> L21ShopItem
    /// `POST /api/collectible/collect`. `recordPlace` is sent true only with a position proof.
    func collect(id: String, proof: L21ShopProof, recordPlace: Bool, requestID: String) async throws -> L21ShopCollectAnswer
    /// `POST /api/collectible/find/delete`.
    func deleteFind(findID: String) async throws
}

/// The source with the switch off: every call says "not open yet".
struct L21ShopClosedSource: L21ShopSource {
    func item(id: String) async throws -> L21ShopItem { throw L21ShopFailure.notOpen }
    func collect(id: String, proof: L21ShopProof, recordPlace: Bool, requestID: String) async throws -> L21ShopCollectAnswer {
        throw L21ShopFailure.notOpen
    }
    func deleteFind(findID: String) async throws { throw L21ShopFailure.notOpen }
}

/// The counter code: six of A–Z and 2–9 without I and O. Capitals, spaces and dashes are ignored, paste works.
enum L21ShopCode {
    static let length = 6
    static let alphabet = Set("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")

    static func normalize(_ text: String) -> String {
        String(text.uppercased().filter { alphabet.contains($0) }.prefix(length))
    }

    static func isComplete(_ code: String) -> Bool {
        code.count == length && code.allSatisfy { alphabet.contains($0) }
    }
}

/// One request id per attempt. A retry after an unknown result keeps the id so the server can answer with the first
/// record; any definite answer, or a different proof, starts a new attempt.
struct L21ShopAttempt: Equatable, Sendable {
    private(set) var requestID: String?
    private(set) var proof: L21ShopProof?
    private(set) var resultUnknown = false

    /// The id to send now.
    mutating func begin(_ proof: L21ShopProof, makeID: () -> String = { UUID().uuidString.lowercased() }) -> String {
        if let requestID, resultUnknown, self.proof == proof { return requestID }
        let id = makeID()
        requestID = id
        self.proof = proof
        resultUnknown = false
        return id
    }

    mutating func finish(unknown: Bool) {
        if unknown {
            resultUnknown = true
        } else {
            requestID = nil
            proof = nil
            resultUnknown = false
        }
    }
}

enum L21ShopSources {}

#if DEBUG
/// Previews, CheinHost and unit tests only. The right code is AB3C9D; a position is always in the shop.
struct L21ShopSampleSource: L21ShopSource {
    static let code = "AB3C9D"
    var delay: UInt64 = 600_000_000

    static func item(_ sample: L21Item, found: Bool) -> L21ShopItem {
        let ended = sample.id == "c2" && !found
        let hidden = sample.rarity == .hidden && !found
        return L21ShopItem(
            id: sample.id,
            availability: ended ? .ended : (hidden ? .hiddenNotNow : .available),
            locked: hidden,
            name: hidden ? nil : sample.name.zh,
            story: hidden ? nil : sample.story.zh,
            hint: sample.hint?.zh,
            shopName: hidden ? nil : sample.shop.zh,
            address: hidden ? nil : sample.address.zh,
            districtName: sample.district.zh,
            endsAt: sample.id == "c2" ? Date(timeIntervalSince1970: 1_765_814_400) : nil,
            sampleArt: sample.art,
            found: found ? L21ShopFound(findID: "f-" + sample.id, collectorNo: sample.number ?? 4, foundAt: Date(timeIntervalSince1970: 1_766_043_720),
                                        locationRecorded: sample.id == "c2") : nil
        )
    }

    func item(id: String) async throws -> L21ShopItem {
        try await Task.sleep(nanoseconds: delay)
        guard let sample = L21Sample.item(id) else { throw L21ShopFailure.notFound }
        return Self.item(sample, found: sample.isFound || sample.id == "c9")
    }

    func collect(id: String, proof: L21ShopProof, recordPlace: Bool, requestID: String) async throws -> L21ShopCollectAnswer {
        try await Task.sleep(nanoseconds: delay)
        if case let .code(code) = proof, code != Self.code { throw L21ShopFailure.notAtShop }
        let number = L21Sample.item(id)?.number ?? 4
        return L21ShopCollectAnswer(already: false, found: L21ShopFound(findID: "f-" + id, collectorNo: number, foundAt: Date(),
                                                                         locationRecorded: recordPlace && !proof.isCode))
    }

    func deleteFind(findID: String) async throws {
        try await Task.sleep(nanoseconds: delay)
    }
}
#endif
