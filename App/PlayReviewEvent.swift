import Foundation

/// Opt-in local counters. Only the explicitly shared CSV leaves this notebook.
enum PlayReviewEvent {
    enum Action: String, Codable, CaseIterable { case visit, hint, wrong, solve, finish, exit, replay }
    struct Sample: Codable, Equatable {
        let storyID: UUID
        let version: Int
        let sceneID: UUID
        var counts: [String: Int] = [:]
        var round: Int = 1
        func count(_ action: Action) -> Int { counts[action.rawValue, default: 0] }
    }
    static let consentKey = "playtest.review.enabled.v1"
    static let recordsKey = "playtest.review.records.v1"
    private static let secondRoundKey = "playtest.review.secondRound.v1"
    static let weights = [20, 15, 10, 10, 10, 10, 10, 5, 5, 5]
    static func grade(_ scores: [Int]) -> Double? {
        guard scores.count == weights.count, scores.allSatisfy({ (0...10).contains($0) }) else { return nil }
        return Double(zip(weights, scores).reduce(0) { $0 + $1.0 * $1.1 }) / 10
    }

    @MainActor static func samples(_ store: UserDefaults = .standard) -> [Sample] {
        guard store.bool(forKey: consentKey), let bytes = store.data(forKey: recordsKey),
              let rows = try? JSONDecoder().decode([Sample].self, from: bytes) else { return [] }
        return rows.filter { $0.version > 0 && (1...2).contains($0.round) && $0.counts.values.allSatisfy { $0 >= 0 } }
    }

    @MainActor static func round(storyID: UUID, version: Int, store: UserDefaults = .standard) -> Int {
        guard version > 0, store.bool(forKey: consentKey) else { return 1 }
        return store.stringArray(forKey: secondRoundKey)?.contains("\(storyID).\(version)") == true ? 2 : 1
    }

    @MainActor static func selectRound(_ round: Int, storyID: UUID, version: Int, store: UserDefaults = .standard) {
        guard version > 0, (1...2).contains(round), store.bool(forKey: consentKey) else { return }
        let key = "\(storyID).\(version)"
        var second = (store.stringArray(forKey: secondRoundKey) ?? []).filter { $0 != key }
        if round == 2 { second.append(key) }
        store.set(Array(second.suffix(512)), forKey: secondRoundKey)
    }

    @MainActor static func note(storyID: UUID, version: Int, sceneID: UUID, action: Action,
                                store: UserDefaults = .standard, round: Int? = nil) {
        guard version > 0, store.bool(forKey: consentKey) else { return }
        let current = round ?? Self.round(storyID: storyID, version: version, store: store)
        guard (1...2).contains(current) else { return }
        var rows = samples(store)
        var row = Sample(storyID: storyID, version: version, sceneID: sceneID, round: current)
        if let idx = rows.firstIndex(where: {
            $0.storyID == storyID && $0.version == version && $0.sceneID == sceneID && $0.round == current
        }) {
            row = rows.remove(at: idx)
        }
        let old = row.count(action)
        guard old >= 0, old < Int.max else { return }
        row.counts[action.rawValue] = old + 1
        rows.append(row)
        if let data = try? JSONEncoder().encode(rows.suffix(512)) { store.set(data, forKey: recordsKey) }
    }
    /// The only columns are typed UUIDs, positive integers and counts in the fixed Action allowlist.
    /// Recheck consent and scope when the share extension requests the data, not when the view opens.
    @MainActor static func csv(storyID: UUID, version: Int, sceneID: UUID? = nil,
                               store: UserDefaults = .standard) -> Data? {
        let rows = samples(store).filter {
            $0.storyID == storyID && $0.version == version && (sceneID == nil || $0.sceneID == sceneID)
        }.sorted {
            ($0.round, $0.sceneID.uuidString) < ($1.round, $1.sceneID.uuidString)
        }
        guard !rows.isEmpty else { return nil }
        let columns = ["project_id", "version", "round", "scene_id"] + Action.allCases.map(\.rawValue)
        var lines = [columns.joined(separator: ",")]
        for row in rows {
            let ids = [row.storyID.uuidString, String(row.version), String(row.round), row.sceneID.uuidString]
            let counts = Action.allCases.map { String(row.count($0)) }
            lines.append((ids + counts).joined(separator: ","))
        }
        return Data((lines.joined(separator: "\r\n") + "\r\n").utf8)
    }

    @MainActor static func erase(_ store: UserDefaults = .standard) {
        store.removeObject(forKey: consentKey)
        store.removeObject(forKey: recordsKey)
        store.removeObject(forKey: secondRoundKey)
    }
}

// The original v1 notebook has no round field. Keep its counts as the first round.
extension PlayReviewEvent.Sample {
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        storyID = try values.decode(UUID.self, forKey: .storyID)
        version = try values.decode(Int.self, forKey: .version)
        sceneID = try values.decode(UUID.self, forKey: .sceneID)
        counts = try values.decode([String: Int].self, forKey: .counts)
        round = try values.decodeIfPresent(Int.self, forKey: .round) ?? 1
    }
}
