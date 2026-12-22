#if DEBUG
import CryptoKit
import Foundation

/// One private work-in-progress per TEST deployment, owner and team conversation.
/// A matching server projection is required before any input or command can be restored.
@MainActor struct StudioChannelRecovery {
    struct Progress: Codable, Equatable {
        var order: [String] = []
        var entry = ""
        var field: Bool?
        var pulses = 0
        var revealed = false
        var kit: StudioKitSelection?

        func fits(_ state: StudioChannelState) -> Bool {
            guard !state.finished, !state.waiting, entry.utf16.count <= 8192, (0...2).contains(pulses),
                  pulses == 0 || state.kind == .shake, !revealed || state.kind == .scratch,
                  (field == nil && entry.isEmpty) || (field != nil && state.site != nil) else { return false }
            if let kit {
                guard let board = state.kit, kit.fits(board) else { return false }
            }
            if order.isEmpty { return true }
            guard state.kind == .order, let choices = state.options else { return false }
            return order.count <= choices.count && Set(order).count == order.count &&
                order.allSatisfy { value in choices.contains { $0.utf8.elementsEqual(value.utf8) } }
        }
    }

    struct Binding: Codable, Equatable {
        let room: UUID
        let release: UUID?
        let revision, scene: Int
        let slot: Int?
        let content: Data

        init(_ state: StudioChannelState) {
            room = state.roomId
            release = state.releaseId
            revision = state.revision
            scene = state.scene
            slot = state.mySlot
            // The pack's envelope may rotate. Bind the actual answer surface, including site revocation.
            let visit = state.visit
            let identity: [String?] = [state.game, state.field, state.prompt, state.clue, state.directorA, state.directorB,
                            visit?.landmark, visit?.address, visit?.observation, visit?.alternative,
                            visit.map { String($0.revision) }, state.waiting ? "waiting" : "playing"]
            var fields = identity.map { $0 ?? "" } + (state.options ?? [])
            if let visit, let until = visit.verifiedUntil {
                fields += ["survey.v1", visit.safetyNotice ?? "", visit.indoorAlternative ?? "", String(until)]
            } else if let until = visit?.openUntil {
                fields += ["opening.v1", String(until)]
            }
            // Existing non-kit saves retain their exact digest. A reshuffled or replaced
            // board must never receive the previous selection or an old pending request.
            if let board = state.kit {
                fields += ["kit.v1", board.challengeId.uuidString, board.kind, String(board.number), board.prompt]
                fields += board.cards
            }
            content = StudioChannelRecovery.digest(fields)
        }
    }

    enum Outcome: Equatable { case none, restored, confirmed, changed }
    struct Checkpoint {
        var generation: UUID?
        var progress = Progress()
        var pending: StudioRemoteRoute.Answer?
        var outcome: Outcome = .none
    }
    /// Ephemeral evidence for an explicit discard. Never retain the key or the damaged payload.
    struct DamagedRecord: Error, Equatable {
        let binding: Binding
        fileprivate let fingerprint: Data
    }
    private struct Record: Codable {
        let generation: UUID
        let saved: Date
        let binding: Binding
        let progress: Progress
        let pending: StudioRemoteRoute.Answer?
    }

    private let key: String
    private let team: Int
    private let storage: any ProjectEditDataStorage

    init(namespace: String, host: String, account: Int, team: Int, conversation: Int,
         storage: any ProjectEditDataStorage) throws {
        guard !namespace.isEmpty, !host.isEmpty, account > 0, team > 0, conversation > 0 else {
            throw APIError.invalidConfiguration
        }
        let scope = [namespace, host, String(account), String(team), String(conversation)]
        self.key = "studio.channel.recovery.v1." + Self.digest(scope).base64EncodedString()
        self.team = team
        self.storage = storage
    }

    private nonisolated static func digest(_ fields: [String]) -> Data {
        Data(SHA256.hash(data: Data(fields.map { "\($0.utf8.count):\($0)" }.joined().utf8)))
    }

    // Both slots are WhenUnlockedThisDeviceOnly. No token, account name, question or raw text in keys.
    private func secret(create: Bool) throws -> SymmetricKey {
        let slot = key + ".seal"
        if let data = try storage.read(slot) {
            guard data.count == 32 else { throw APIError.malformedResponse }
            return SymmetricKey(data: data)
        }
        guard create else { throw APIError.malformedResponse }
        let generated = SymmetricKey(size: .bits256)
        let data = generated.withUnsafeBytes { Data($0) }
        try storage.write(data, key: slot)
        guard try storage.read(slot) == data else { throw ProjectEditError.persistenceUnavailable }
        return generated
    }

    private func read(checking state: StudioChannelState? = nil) throws -> Record? {
        guard let data = try storage.read(key) else { return nil }
        guard data.count <= 128 * 1024 else { throw APIError.malformedResponse }
        let material = try secret(create: false)
        let scope = Data(key.utf8)
        func damage() -> Error {
            guard let state, state.mySlot != nil else { return APIError.malformedResponse }
            let digest = HMAC<SHA256>.authenticationCode(for: scope + data, using: material)
            return DamagedRecord(binding: Binding(state), fingerprint: Data(digest))
        }
        // The v1 combined box requires a 12-byte nonce and 16-byte tag.
        guard data.count >= 28 else { throw damage() }
        let payload: Data
        do {
            payload = try AES.GCM.open(AES.GCM.SealedBox(combined: data), using: material, authenticating: scope)
        } catch CryptoKitError.authenticationFailure {
            throw damage()
        }
        // Authenticated but unknown formats may belong to a newer app. Keep them intact.
        return try JSONDecoder().decode(Record.self, from: payload)
    }

    /// After explicit consent and a fresh membership/room read. No suspension between
    /// rechecking the exact v1 slot and removing it. A valid replacement always wins.
    func discardDamaged(_ evidence: DamagedRecord, verified state: StudioChannelState) throws {
        guard state.valid, evidence.binding == Binding(state) else { throw APIError.invalidRequest }
        do {
            _ = try read(checking: state)
        } catch let current as DamagedRecord where current == evidence {
            try storage.remove(key)
            guard try storage.read(key) == nil else { throw ProjectEditError.persistenceUnavailable }
            return
        }
        throw ProjectEditError.persistenceUnavailable
    }

    /// MainActor, no suspension between generation check, write and readback. A second
    /// screen cannot overwrite a command or clear a newer owner's draft with a stale result.
    func save(_ progress: Progress, pending: StudioRemoteRoute.Answer?, for state: StudioChannelState,
              replacing generation: UUID?, now: Date = Date()) throws -> UUID? {
        guard state.valid, progress.fits(state) else { throw APIError.invalidRequest }
        let old = try read()
        guard old?.generation == generation else { throw ProjectEditError.persistenceUnavailable }
        if let old, old.binding != Binding(state) { throw APIError.invalidRequest }
        if let pending {
            guard pending.teamId == team, pending.roomId == state.roomId, pending.revision == state.revision,
                  state.lastAnswerRequestId != pending.requestId else { throw APIError.invalidRequest }
            let bytes = try pending.encoded()
            if let original = old?.pending, try original.encoded() != bytes { throw APIError.invalidRequest }
        }
        if pending == nil && progress == Progress() {
            if old != nil { try storage.remove(key) }
            return nil
        }
        let record = Record(generation: UUID(), saved: now, binding: Binding(state), progress: progress, pending: pending)
        let data = try JSONEncoder().encode(record)
        guard data.count <= 128 * 1024 - 28,
              let sealed = try AES.GCM.seal(data, using: secret(create: true), authenticating: Data(key.utf8)).combined
        else { throw APIError.invalidRequest }
        try storage.write(sealed, key: key)
        guard try storage.read(key) == sealed else { throw ProjectEditError.persistenceUnavailable }
        return record.generation
    }

    /// Call only after a current, authorized server read. Never infer personal acceptance
    /// from another player's progress, the scene number, or a local network timeout.
    func recover(_ state: StudioChannelState, readStarted: Date? = nil, now: Date = Date()) throws -> Checkpoint {
        guard state.valid else { throw APIError.malformedResponse }
        guard let record = try read(checking: state) else { return Checkpoint() }
        let binding = Binding(state)
        let prior = record.binding
        let age = now.timeIntervalSince(record.saved)
        let sameRoom = prior.room == binding.room && prior.release == binding.release && prior.slot == binding.slot
        if sameRoom && state.revision < prior.revision { throw APIError.malformedResponse }
        if age >= 0, age < 7200, sameRoom {
            if let pending = record.pending, pending.requestId == state.lastAnswerRequestId,
               pending.teamId == team, pending.roomId == state.roomId, pending.revision == prior.revision {
                guard state.revision > pending.revision else { throw APIError.malformedResponse }
                try storage.remove(key)
                return Checkpoint(outcome: .confirmed)
            }
            if binding == prior {
                // A newer build may have saved a selection this one cannot restore.
                guard record.progress.fits(state) else { throw APIError.malformedResponse }
                if let pending = record.pending {
                    guard pending.teamId == team, pending.roomId == binding.room,
                          pending.revision == binding.revision else { throw APIError.malformedResponse }
                    _ = try pending.encoded()
                }
                return Checkpoint(generation: record.generation, progress: record.progress,
                                  pending: record.pending, outcome: .restored)
            }
        }
        // A slow read in a second window cannot discard a newer scene's record.
        if let readStarted, record.saved > readStarted { throw ProjectEditError.persistenceUnavailable }
        try storage.remove(key)
        return Checkpoint(outcome: record.pending == nil ? .none : .changed)
    }
}
#endif
