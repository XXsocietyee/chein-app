import Foundation
import Observation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

// r17 L34 teammate signals and team phrases, mirroring the mini-program `pages/playkit/utils/team-signal.js`:
// one directed 求助 / 请提示 / 准备好 / 感谢星 to one teammate, and six platform phrases sent into the team's group chat.
// Seats only mean something inside this team. The server decides who sees what, and picks the phrase text by id.

public enum TeamSignalKind: String, CaseIterable, Sendable { case help, hint, ready, thanks }
public enum TeamSignalReason: String, CaseIterable, Sendable { case harassment = "HARASSMENT", spam = "SPAM", inappropriate = "INAPPROPRIATE" }

/// `GET /api/team/signal/state`, validated. `available == false` means not in a team: draw nothing.
public struct TeamSignalState: Equatable, Sendable {
    public struct Peer: Equatable, Identifiable, Sendable {
        public let slot: Int
        public let name: String
        public var id: Int { slot }
    }
    public struct Signal: Equatable, Identifiable, Sendable {
        public let id: String
        public let fromSlot: Int
        public let toSlot: Int
        public let kind: TeamSignalKind
        public let reported: Bool
    }
    public struct Phrase: Equatable, Identifiable, Sendable { public let id: String; public let text: String }

    public let available: Bool
    /// The run is over: only a thanks star is left.
    public let ended: Bool
    public let mySlot: Int
    public let peers: [Peer]
    /// Oldest first, as the server sends them (at most 24).
    public let signals: [Signal]
    public let mutedSlots: Set<Int>
    public let muteRevision: Int
    public let phrases: [Phrase]

    public static let unavailable = TeamSignalState(available: false, ended: false, mySlot: 0, peers: [], signals: [],
                                                    mutedSlots: [], muteRevision: 0, phrases: [])

    private init(available: Bool, ended: Bool, mySlot: Int, peers: [Peer], signals: [Signal],
                 mutedSlots: Set<Int>, muteRevision: Int, phrases: [Phrase]) {
        self.available = available; self.ended = ended; self.mySlot = mySlot; self.peers = peers; self.signals = signals
        self.mutedSlots = mutedSlots; self.muteRevision = muteRevision; self.phrases = phrases
    }

    /// Nil for a malformed reply (the caller keeps its last good state).
    public init?(_ data: PlayWireValue) {
        guard data.object != nil else { return nil }
        guard data["available"].bool == true else { self = .unavailable; return }
        guard let me = data["mySlot"].integer, me > 0 else { return nil }
        func text(_ value: PlayWireValue) -> String { (value.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines) }
        let peers = (data["peers"].array ?? []).compactMap { row -> Peer? in
            guard let slot = row["slot"].integer, slot > 0, slot != me else { return nil }
            return Peer(slot: slot, name: text(row["name"]))
        }
        let signals = (data["signals"].array ?? []).compactMap { row -> Signal? in
            let id = text(row["id"])
            guard !id.isEmpty, let from = row["fromSlot"].integer, let to = row["toSlot"].integer,
                  from == me || to == me, let kind = TeamSignalKind(rawValue: text(row["kind"])) else { return nil }
            return Signal(id: id, fromSlot: from, toSlot: to, kind: kind, reported: row["reported"].bool == true)
        }
        let phrases = (data["phrases"].array ?? []).compactMap { row -> Phrase? in
            let id = text(row["id"]), line = text(row["text"])
            return id.isEmpty || line.isEmpty ? nil : Phrase(id: id, text: line)
        }
        self.init(available: !peers.isEmpty, ended: data["ended"].bool == true, mySlot: me, peers: peers, signals: signals,
                  mutedSlots: Set((data["mutedSlots"].array ?? []).compactMap(\.integer)),
                  muteRevision: max(0, data["muteRevision"].integer ?? 0), phrases: phrases)
    }

    /// After the run only the thanks star is offered (same as the mini-program `signalView`).
    public var kinds: [TeamSignalKind] { ended ? [.thanks] : TeamSignalKind.allCases }
    public func name(_ slot: Int) -> String? {
        guard let name = peers.first(where: { $0.slot == slot })?.name, !name.isEmpty else { return nil }
        return name
    }
    public func isIncoming(_ signal: Signal) -> Bool { signal.toSlot == mySlot }
    public func canReport(_ signal: Signal) -> Bool { isIncoming(signal) && !signal.reported }
    public var lastIncoming: Signal? { signals.last(where: isIncoming) }
    /// The chosen teammate, or the first one when that teammate has left.
    public func target(_ picked: Int?) -> Int? {
        if let picked, peers.contains(where: { $0.slot == picked }) { return picked }
        return peers.first?.slot
    }
}

// MARK: routes (one request each, no retry)

extension PlayerGapService {
    public static let teamSignalPaths: Set<String> = [
        "api/team/signal/state", "api/team/signal/send", "api/team/signal/mute", "api/team/signal/report", "api/team/signal/phrase"
    ]
    public static let teamSignalPollSeconds: UInt64 = 6

    private func signalPost(_ path: String, _ json: [String: PlayWireValue]) async -> PlayerGapReply {
        guard let request = try? makeRequest(path, method: "POST", json: json) else { return .unknown }
        return await send(request)
    }
    public func teamSignalState(activityID: Int) async -> PlayerGapReply {
        guard activityID > 0, let request = try? makeRequest("api/team/signal/state", method: "GET",
                                                            query: ["activityId": String(activityID)]) else { return .unknown }
        return await send(request)
    }
    public func teamSignalSend(activityID: Int, toSlot: Int, kind: TeamSignalKind, requestID: String) async -> PlayerGapReply {
        guard activityID > 0, toSlot > 0 else { return .unknown }
        return await signalPost("api/team/signal/send", ["activityId": .int(activityID), "toSlot": .int(toSlot),
                                                          "kind": .string(kind.rawValue), "requestId": .string(requestID)])
    }
    public func teamSignalMute(activityID: Int, slot: Int, muted: Bool, expectedRevision: Int, requestID: String) async -> PlayerGapReply {
        guard activityID > 0, slot > 0, expectedRevision >= 0 else { return .unknown }
        return await signalPost("api/team/signal/mute", ["activityId": .int(activityID), "slot": .int(slot), "muted": .bool(muted),
                                                          "expectedRevision": .int(expectedRevision), "requestId": .string(requestID)])
    }
    public func teamSignalReport(activityID: Int, signalID: String, reason: TeamSignalReason, requestID: String) async -> PlayerGapReply {
        guard activityID > 0, !signalID.isEmpty else { return .unknown }
        return await signalPost("api/team/signal/report", ["activityId": .int(activityID), "signalId": .string(signalID),
                                                            "reason": .string(reason.rawValue), "requestId": .string(requestID)])
    }
    /// Only the phrase id travels. The server owns the text.
    public func teamPhrase(activityID: Int, phraseID: String, requestID: String) async -> PlayerGapReply {
        guard activityID > 0, !phraseID.isEmpty else { return .unknown }
        return await signalPost("api/team/signal/phrase", ["activityId": .int(activityID), "phraseId": .string(phraseID),
                                                            "requestId": .string(requestID)])
    }
}

// MARK: coordinator

/// Memory-only signals for one activity. The host polls `refresh()` every 6 s while the scene is active.
@MainActor @Observable public final class TeamSignalCoordinator {
    public let activityID: Int
    public private(set) var state: TeamSignalState = .unavailable
    public private(set) var busy = false
    /// Set once per failed write: the server sentence, or an empty string for the app's own line.
    public private(set) var failure: String?
    /// The phrase the server accepted last (the panel ticks that row).
    public private(set) var sentPhraseID: String?
    /// The server said there is no teammate here (and no ended run to thank for): the host stops polling.
    public private(set) var alone = false
    private var seenID: String?
    private var loaded = false
    private var pending: (key: String, id: String)?
    private let service: PlayerGapService
    private let makeID: () -> String

    public init(service: PlayerGapService, activityID: Int, makeID: @escaping () -> String = { UUID().uuidString.lowercased() }) {
        self.service = service; self.activityID = activityID; self.makeID = makeID
    }

    /// A signal that arrived after this page opened and has not been looked at.
    public var fresh: TeamSignalState.Signal? {
        guard let last = state.lastIncoming, last.id != seenID else { return nil }
        return last
    }
    public func markSeen() { seenID = state.lastIncoming?.id ?? seenID }
    public func clearFailure() { failure = nil }

    public func refresh() async { apply(await service.teamSignalState(activityID: activityID)) }

    public func send(_ kind: TeamSignalKind, to slot: Int) async {
        await write("send|\(slot)|\(kind.rawValue)") { id in
            await self.service.teamSignalSend(activityID: self.activityID, toSlot: slot, kind: kind, requestID: id)
        }
    }
    public func setMuted(_ muted: Bool, slot: Int) async {
        let revision = state.muteRevision
        await write("mute|\(slot)|\(muted)|\(revision)") { id in
            await self.service.teamSignalMute(activityID: self.activityID, slot: slot, muted: muted, expectedRevision: revision, requestID: id)
        }
    }
    public func report(_ signalID: String, reason: TeamSignalReason) async {
        await write("report|\(signalID)|\(reason.rawValue)") { id in
            await self.service.teamSignalReport(activityID: self.activityID, signalID: signalID, reason: reason, requestID: id)
        }
    }
    public func say(_ phraseID: String) async {
        sentPhraseID = nil
        let accepted = await write("phrase|\(phraseID)", appliesState: false) { id in
            await self.service.teamPhrase(activityID: self.activityID, phraseID: phraseID, requestID: id)
        }
        if accepted { sentPhraseID = phraseID }
    }

    /// Without a definite answer the same request id is kept, so tapping again cannot send twice.
    @discardableResult
    private func write(_ key: String, appliesState: Bool = true, _ call: (String) async -> PlayerGapReply) async -> Bool {
        guard !busy else { return false }
        let id = pending?.key == key ? pending!.id : makeID()
        pending = (key, id)
        busy = true
        defer { busy = false }
        let reply = await call(id)
        switch reply {
        case .ok:
            pending = nil
            if appliesState { apply(reply) }
            return true
        case .refused, .unauthorized:
            pending = nil
        case .unknown, .retryable:
            break
        }
        failure = PlayerGapReply.sentence(reply.message) ?? ""
        return false
    }

    private func apply(_ reply: PlayerGapReply) {
        guard case .ok(let data, _) = reply, let next = TeamSignalState(data) else { return }
        state = next; alone = !next.available
        // Signals from before this page opened are in the list; they do not light the chip.
        if !loaded { loaded = true; markSeen() }
    }
}
