import Foundation

/// Mini-program pages/playkit/components/playkit-mixer and playkit-barter, backend
/// AdvancedGameRuntimeServiceImpl (mixer runtime view) and BarterGameplay.runtimeView.
/// These carry server facts to a screen only. The server alone judges: the mixer answer and wrong reply,
/// and every barter offer `fb`, never reach the client. Both publish through `/api/play/advanced/action`.

// MARK: - Mixer (SUBMIT_MIXER)

public struct PlayKitMixerTrack: Equatable, Identifiable {
    public let id: String
    public let label: String
    /// Muted when the round opens. Several tracks may start muted; the answer is never marked.
    public let muted: Bool
}

public struct PlayKitMixerProjection: Equatable {
    public let title: String
    public let tracks: [PlayKitMixerTrack]
    public let captionBefore: String
    public let captionAfter: String
    public let maxTries: Int
    public let attempts: Int
    /// Nil when there is no cap (`maxTries` 0).
    public let remainingTries: Int?
    public let finished: Bool
    public let passed: Bool
    public let lastCorrect: Bool
    public let lastTrackID: String
    /// Server wrong reply for the last miss. Empty once passed.
    public let lastFeedback: String

    public init(segment: PlayWireValue) {
        title = segment["title"].text ?? ""
        var seen = Set<String>()
        tracks = (segment["tracks"].array ?? []).compactMap { row in
            guard let id = row["id"].text, !id.isEmpty, seen.insert(id).inserted else { return nil }
            return PlayKitMixerTrack(id: id, label: row["label"].text ?? id, muted: row["muted"].bool == true)
        }
        captionBefore = segment["captionBefore"].text ?? ""
        captionAfter = segment["captionAfter"].text ?? ""
        maxTries = max(0, segment["maxTries"].integer ?? 0)
        attempts = max(0, segment["attempts"].integer ?? 0)
        remainingTries = maxTries > 0 ? max(0, segment["remainingTries"].integer ?? (maxTries - attempts)) : nil
        finished = segment["finished"].bool == true
        passed = segment["passed"].bool == true
        lastCorrect = segment["lastCorrect"].bool == true
        lastTrackID = segment["lastTrackId"].text ?? ""
        lastFeedback = passed ? "" : (segment["lastFeedback"].text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// The board can be played: at least two tracks and the round still open.
    public var playable: Bool { tracks.count >= 2 && !finished }

    /// Mini-program contract: tapping a fader names that track as the one that was silenced and
    /// opens it in the same write, `{trackId, unmuted: [trackId]}`.
    public func payload(trackID: String) -> [String: PlayWireValue]? {
        guard playable, tracks.contains(where: { $0.id == trackID }) else { return nil }
        return ["trackId": .string(trackID), "unmuted": .array([.string(trackID)])]
    }

    public func validate(_ payload: [String: PlayWireValue]) throws {
        guard playable, Set(payload.keys) == ["trackId", "unmuted"],
              let id = payload["trackId"]?.text, payload == self.payload(trackID: id) else { throw PlayExperienceError.invalidAction }
    }
}

// MARK: - Barter (SUBMIT_BARTER)

public struct PlayKitBarterItem: Equatable, Identifiable {
    public let id: String
    public let name: String
    /// One of the server's line icons (clip, coaster, labels, strap, parcel, tape, book, key, ticket, bag, cup, letter).
    public let icon: String?
}

public struct PlayKitBarterGoal: Equatable, Identifiable {
    public enum Kind: Equatable { case need, keep }
    public let id: String
    public let label: String
    public let kind: Kind
    public let item: String
}

public struct PlayKitBarterOffer: Equatable, Identifiable {
    public let id: String
    public let key: String
    public let give: String
    public let get: String
}

public struct PlayKitBarterProjection: Equatable {
    /// BarterGameplay.MAX_ORDER: at most six trades in one submission.
    public static let maximumOrder = 6
    public let title: String
    public let items: [PlayKitBarterItem]
    public let start: [String]
    public let goals: [PlayKitBarterGoal]
    public let offers: [PlayKitBarterOffer]
    public let maxTries: Int
    public let attempts: Int
    public let finished: Bool
    public let passed: Bool
    public let lastCorrect: Bool
    public let lastOrder: [String]
    public let lastFeedback: String
    public let failedGoals: [String]

    public init(segment: PlayWireValue) {
        title = segment["title"].text ?? ""
        var seenItems = Set<String>()
        items = (segment["items"].array ?? []).compactMap { row in
            guard let id = row["id"].text, !id.isEmpty, seenItems.insert(id).inserted else { return nil }
            return PlayKitBarterItem(id: id, name: row["name"].text ?? id, icon: row["icon"].text)
        }
        start = (segment["start"].array ?? []).compactMap(\.text).filter { seenItems.contains($0) }
        var seenGoals = Set<String>()
        goals = (segment["goals"].array ?? []).compactMap { row in
            guard let id = row["id"].text, !id.isEmpty, seenGoals.insert(id).inserted else { return nil }
            if let need = row["need"].text { return PlayKitBarterGoal(id: id, label: row["label"].text ?? "", kind: .need, item: need) }
            if let keep = row["keep"].text { return PlayKitBarterGoal(id: id, label: row["label"].text ?? "", kind: .keep, item: keep) }
            return nil
        }
        var seenOffers = Set<String>()
        offers = (segment["offers"].array ?? []).compactMap { row in
            guard let id = row["id"].text, !id.isEmpty, seenOffers.insert(id).inserted,
                  let give = row["give"].text, let get = row["get"].text else { return nil }
            return PlayKitBarterOffer(id: id, key: row["key"].text ?? "", give: give, get: get)
        }
        maxTries = max(0, segment["maxTries"].integer ?? 0)
        attempts = max(0, segment["attempts"].integer ?? 0)
        finished = segment["finished"].bool == true
        passed = segment["passed"].bool == true
        lastCorrect = segment["lastCorrect"].bool == true
        lastOrder = (segment["lastOrder"].array ?? []).compactMap(\.text)
        lastFeedback = passed ? "" : (segment["lastFeedback"].text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        failedGoals = (segment["failedGoals"].array ?? []).compactMap(\.text)
    }

    public var playable: Bool { !finished && !start.isEmpty && !offers.isEmpty && !goals.isEmpty }

    public func name(of item: String) -> String { items.first { $0.id == item }?.name ?? item }
    public func icon(of item: String) -> String? { items.first { $0.id == item }?.icon }

    /// Local rehearsal of a plan, step by step, exactly as the server replays it: each step needs its
    /// `give` in the bag. Returns nil at the first impossible step. This never decides a pass.
    public func bag(after order: [String]) -> [String]? {
        var bag = start
        for id in order {
            guard let offer = offers.first(where: { $0.id == id }), let index = bag.firstIndex(of: offer.give) else { return nil }
            bag.remove(at: index)
            bag.append(offer.get)
        }
        return bag
    }

    /// Offers that can be added next: unused, and their `give` is in the rehearsed bag.
    public func available(after order: [String]) -> Set<String> {
        guard order.count < Self.maximumOrder, let bag = bag(after: order) else { return [] }
        return Set(offers.filter { !order.contains($0.id) && bag.contains($0.give) }.map(\.id))
    }

    /// `{order: [offerId]}`: non-empty, each offer once, every step possible. The server still judges the goals.
    public func payload(order: [String]) -> [String: PlayWireValue]? {
        guard playable, !order.isEmpty, order.count <= Self.maximumOrder, Set(order).count == order.count,
              bag(after: order) != nil else { return nil }
        return ["order": .array(order.map { .string($0) })]
    }

    public func validate(_ payload: [String: PlayWireValue]) throws {
        guard Set(payload.keys) == ["order"], let rows = payload["order"]?.array else { throw PlayExperienceError.invalidAction }
        let order = rows.compactMap(\.text)
        guard order.count == rows.count, payload == self.payload(order: order) else { throw PlayExperienceError.invalidAction }
    }
}

public enum PlayKitMixerBarterWrites {
    public static let mixerKind = "mixer"
    public static let mixerAction = "SUBMIT_MIXER"
    public static let barterKind = "barter"
    public static let barterAction = "SUBMIT_BARTER"
}
