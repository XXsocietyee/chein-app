import CheinRoute
import L19Games
import SwiftUI
#if canImport(QuestifyCore)
import QuestifyCore
#endif

extension AppSession {
    /// Records a moment for the signed-in account, only while the privacy agreement stands accepted.
    /// True when the moment's events are in the queue (see `UsageMomentRecorder.record`).
    @discardableResult func recordUsage(_ moment: UsageMoment) -> Bool {
        UsageRecorderCache.recorder(for: self).record(moment)
    }
}

@MainActor private enum UsageRecorderCache {
    private static weak var session: AppSession?
    private static var recorder: UsageMomentRecorder?

    static func recorder(for owner: AppSession) -> UsageMomentRecorder {
        if session === owner, let recorder { return recorder }
        let made = UsageMomentRecorder(consented: { UsageConsentEnvironment.policy.granted },
                                       client: { [weak owner] in owner?.analyticsEventClient })
        session = owner; recorder = made
        return made
    }
}

/// `CheinUsageData` for the native pages.
@MainActor final class CheinUsageLive: CheinUsageData {
    private let record: (UsageMoment) -> Void
    init(record: @escaping (UsageMoment) -> Void) { self.record = record }

    func topicOpened(id: Int) { record(.topicOpened(topicID: id)) }
    func searchSubmitted(results: Int?, categoryID: Int?) {
        record(.searchSubmitted(resultCount: results, categoryID: categoryID))
    }
    func topicPosterSaved(id: Int, saved: Bool) { record(.topicShared(topicID: id, channel: "album", done: saved)) }
    func postLinkCopied(id: Int) { record(.postShared(postID: id)) }
    /// G7: only the known game keys and failure codes become moments; anything else is dropped.
    func cityGameStarted(game: String, resumed: Bool) {
        guard let game = UsageMoment.CityGame(rawValue: game) else { return }
        record(.cityGameStarted(game, resumed: resumed))
    }
    func cityGameFinished(game: String) {
        guard let game = UsageMoment.CityGame(rawValue: game) else { return }
        record(.cityGameFinished(game))
    }
    func cityGameFailed(game: String, reason: String) {
        guard let game = UsageMoment.CityGame(rawValue: game), let reason = UsageMoment.CityGameFailure(rawValue: reason) else { return }
        record(.cityGameFailed(game, reason: reason))
    }
}

/// Passes every play-session call through and reports what the server's own reads confirm.
@MainActor final class L19GamesUsage: L19GamesData {
    private struct Key: Hashable { let owner: Int; let scope: L19PlayScope }
    private let base: any L19GamesData
    private let owner: () -> Int?
    private let record: (UsageMoment) -> Void
    private var trackers: [Key: PlayUsageTracker] = [:]

    init(_ base: any L19GamesData, owner: @escaping () -> Int?, record: @escaping (UsageMoment) -> Void) {
        self.base = base; self.owner = owner; self.record = record
    }

    var l19SignedIn: Bool { base.l19SignedIn }

    func l19Play(scope: L19PlayScope) async -> CheinLoad<L19PlayRead> {
        let key = runKey(scope)
        let load = await base.l19Play(scope: scope)
        if case .loaded(let read) = load { observe(read, key) }
        return load
    }

    func l19Arrive(scope: L19PlayScope, stationID: Int) async -> L19CommandOutcome {
        await command(scope, stationID) { await self.base.l19Arrive(scope: scope, stationID: stationID) }
    }

    func l19Answer(scope: L19PlayScope, stationID: Int, answer: String) async -> L19CommandOutcome {
        await command(scope, stationID) { await self.base.l19Answer(scope: scope, stationID: stationID, answer: answer) }
    }

    func l19Scan(scope: L19PlayScope, stationID: Int, code: String) async -> L19CommandOutcome {
        await command(scope, stationID) { await self.base.l19Scan(scope: scope, stationID: stationID, code: code) }
    }

    func l19Scanner(onCode: @escaping (String) -> Void) -> AnyView? { base.l19Scanner(onCode: onCode) }

    // #593's members have protocol defaults, so without these the wrapper would hide the live versions.
    var l19AccountKey: String? { base.l19AccountKey }

    func l19RetryPending(scope: L19PlayScope) async -> L19CommandOutcome { await base.l19RetryPending(scope: scope) }

    func l19SaveAndExit(scope: L19PlayScope) async -> Bool { await base.l19SaveAndExit(scope: scope) }

    func l19SkipClosed(scope: L19PlayScope, stationID: Int) async -> L19CommandOutcome {
        await base.l19SkipClosed(scope: scope, stationID: stationID)
    }

    func l19TeamEntry(scope: L19PlayScope) -> AnyView? { base.l19TeamEntry(scope: scope) }

    func l19Distance(scope: L19PlayScope, stationID: Int) -> AsyncStream<Double> { base.l19Distance(scope: scope, stationID: stationID) }

    func l19Directions(scope: L19PlayScope, stationID: Int) -> AnyView? { base.l19Directions(scope: scope, stationID: stationID) }

    func l19Extras(scope: L19PlayScope) async -> L19PlayExtras? { await base.l19Extras(scope: scope) }

    func l19Speeds() -> AsyncStream<Double>? { base.l19Speeds() }

    func l19CanReportIssue(scope: L19PlayScope) -> Bool { base.l19CanReportIssue(scope: scope) }

    func l19ReportIssue(scope: L19PlayScope, stationID: Int?, choice: L19IssueChoice) async -> L19IssueOutcome {
        await base.l19ReportIssue(scope: scope, stationID: stationID, choice: choice)
    }

    func l19Note(_ note: L19PlayNote, scope: L19PlayScope) { base.l19Note(note, scope: scope) }

    func l19StationPage(scope: L19PlayScope, stationID: Int) -> AnyView? {
        guard let page = base.l19StationPage(scope: scope, stationID: stationID) else { return nil }
        // The station page submits on the same run; the read after it closes shows whether the stop landed.
        if let key = runKey(scope) { trackers[key, default: .init()].acting(on: stationID) }
        return page
    }

    func l19HintPage(scope: L19PlayScope, stationID: Int) -> AnyView? { base.l19HintPage(scope: scope, stationID: stationID) }

    func l19WalkLines(scope: L19PlayScope) -> AnyView? { base.l19WalkLines(scope: scope) }

    func l19ArrivalLine(scope: L19PlayScope, stationID: Int) async -> L19SpokenLine? {
        await base.l19ArrivalLine(scope: scope, stationID: stationID)
    }

    func l19FinaleLine(scope: L19PlayScope) async -> L19SpokenLine? { await base.l19FinaleLine(scope: scope) }

    private func runKey(_ scope: L19PlayScope) -> Key? { owner().map { Key(owner: $0, scope: scope) } }

    private func command(_ scope: L19PlayScope, _ station: Int, _ send: () async -> L19CommandOutcome) async -> L19CommandOutcome {
        let key = runKey(scope)
        if let key { trackers[key, default: .init()].acting(on: station) }
        let outcome = await send()
        switch outcome {
        case .confirmed(let read):
            observe(read, key)
        case .pending(let read):
            if let read { observe(read, key) }
        case .rejected(_, let read):
            if let key { trackers[key]?.refused(station) }
            if let read { observe(read, key) }
        case .unavailable:
            if let key { trackers[key]?.refused(station) }
        }
        return outcome
    }

    private func observe(_ read: L19PlayRead, _ key: Key?) {
        // A reply for an account that has since signed out belongs to nobody.
        guard let key, key.owner == owner() else { return }
        let play: UsageMoment.Play
        switch key.scope {
        case .activity(let id): play = .activity(id)
        case .topic(let id): play = .topic(id)
        }
        let landed = Set(read.stations.filter { $0.done || $0.arrived }.map(\.id))
        trackers[key, default: .init()].observe(play: play, landed: landed, completed: read.availability == .completed).forEach(record)
    }
}

@MainActor enum CheinUsageLiveRegistration {
    static func register(_ session: AppSession) {
        CheinData.register((any CheinUsageData).self, CheinUsageLive { [weak session] in session?.recordUsage($0) })
    }
}
