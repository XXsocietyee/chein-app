import Foundation
import SwiftUI
import CheinRoute

// u3 · topic-records: the live data contract and the page stores.
//
// The app registers `U3TopicRecordsData` at launch (one line in App/CheinDataL17TopicsLive.swift, see the PR's
// Shared entries). Its live class maps the existing Core readers into the lane types:
// - history / card: `TopicThemeRecordsReading` (`TopicSessionReader.themeHistory` / `.themeCard`).
// - replay: the existing 再玩一次 binding (`PlayThemeReplayBridge` → `PlayThemeReplayProduction.focus` / `.replay`).
// - the game: `SessionPlayRuntimeView(session:destination: .journey(.topic(id)))`, as the retired records screen did.
// Without a provider: DEBUG previews / CheinHost / tests use `U3TopicRecordsSamples`; release shows nothing (the
// entry row on the theme page stays hidden).

@MainActor public protocol U3TopicRecordsData: AnyObject {
    /// One page of runs, newest first. Throws `U3TopicRecordsFailure` (other errors count as `.failed`).
    func u3TopicRecordsHistory(topicID: Int, beforeSessionID: Int?) async throws -> U3TopicRecordsPage
    /// The result card of one run.
    func u3TopicRecordsCard(sessionID: Int) async throws -> U3TopicRecordsCard
    /// Whether 再走一次 is offered for this run (theme state says `replayAllowed`).
    func u3TopicRecordsReplayAllowed(topicID: Int, sessionID: Int) async -> Bool
    /// The server's replay; true once the server confirmed it. The old run's record stays.
    func u3TopicRecordsReplay(topicID: Int, sessionID: Int) async -> Bool
    /// The game for this theme (continue an open run, or the run a replay started); nil when it can't open.
    func u3TopicRecordsPlayPage(topicID: Int) -> AnyView?
}

/// A scripted reader: the DEBUG samples (previews, CheinHost) and the unit tests.
struct U3TopicRecordsScript: Sendable {
    var history: @Sendable (_ before: Int?) async throws -> U3TopicRecordsPage
    var card: @Sendable (_ sessionID: Int) async throws -> U3TopicRecordsCard
    var replay: @Sendable () async -> Bool = { true }
}

/// Where the pages read from.
@MainActor enum U3TopicRecordsSource {
    case live(any U3TopicRecordsData)
    case script(U3TopicRecordsScript)
    case unavailable

    static func resolve(state: String) -> U3TopicRecordsSource {
        if let live = CheinData.resolve(U3TopicRecordsData.self) { return .live(live) }
        #if DEBUG
        if CheinData.samplesAllowed { return .script(U3TopicRecordsSamples.script(for: state)) }
        #endif
        return .unavailable
    }

    /// Whether the theme page may show its 我走过 row at all (a provider, or DEBUG samples).
    static var isAvailable: Bool {
        if CheinData.resolve(U3TopicRecordsData.self) != nil { return true }
        return CheinData.samplesAllowed
    }

    func history(topicID: Int, before: Int?) async throws -> U3TopicRecordsPage {
        switch self {
        case .live(let data): return try await data.u3TopicRecordsHistory(topicID: topicID, beforeSessionID: before)
        case .script(let script): return try await script.history(before)
        case .unavailable: throw U3TopicRecordsFailure.unavailable
        }
    }

    func card(sessionID: Int) async throws -> U3TopicRecordsCard {
        switch self {
        case .live(let data): return try await data.u3TopicRecordsCard(sessionID: sessionID)
        case .script(let script): return try await script.card(sessionID)
        case .unavailable: throw U3TopicRecordsFailure.unavailable
        }
    }

    func replayAllowed(topicID: Int, sessionID: Int) async -> Bool {
        switch self {
        case .live(let data): return await data.u3TopicRecordsReplayAllowed(topicID: topicID, sessionID: sessionID)
        case .script: return true
        case .unavailable: return false
        }
    }

    func replay(topicID: Int, sessionID: Int) async -> Bool {
        switch self {
        case .live(let data): return await data.u3TopicRecordsReplay(topicID: topicID, sessionID: sessionID)
        case .script(let script): return await script.replay()
        case .unavailable: return false
        }
    }

    func playPage(topicID: Int) -> AnyView? {
        if case .live(let data) = self { return data.u3TopicRecordsPlayPage(topicID: topicID) }
        return nil
    }

    /// Leaving the page during a read cancels it: not a failure to show.
    nonisolated static func isCancellation(_ error: Error) -> Bool {
        error is CancellationError || (error as? URLError)?.code == .cancelled
    }

    static func failure(_ error: Error) -> U3TopicRecordsFailure {
        if let known = error as? U3TopicRecordsFailure { return known }
        if let code = (error as? URLError)?.code, [.notConnectedToInternet, .networkConnectionLost, .dataNotAllowed].contains(code) {
            return .offline
        }
        return .failed
    }
}

// MARK: - List store

@MainActor final class U3TopicRecordsStore: ObservableObject {
    enum Phase: Equatable {
        case loading, loaded, empty, failed, signedOut, unavailable
    }

    @Published private(set) var phase: Phase = .loading
    @Published private(set) var list = U3TopicRecordsList()
    @Published private(set) var loadingMore = false
    @Published private(set) var moreFailed = false
    /// The last read failed for lack of a connection: the loaded runs stay, nothing older loads.
    @Published private(set) var offline = false

    let topicID: Int
    let source: U3TopicRecordsSource
    /// Previews of the loading state stay on the skeleton.
    private let frozen: Bool
    /// Raised by `reload()`: an answer to a read started before it (the previous account's) is dropped.
    private var epoch = 0

    init(topicID: Int, source: U3TopicRecordsSource, frozen: Bool = false) {
        self.topicID = topicID
        self.source = source
        self.frozen = frozen
        if case .unavailable = source { phase = .unavailable }
        if topicID <= 0 { phase = .unavailable }
    }

    func start() async {
        guard !frozen, phase == .loading, !list.started else { return }
        await loadFirst()
    }

    /// Another account (or none): drop the runs shown and read the first page again.
    func reload() async {
        guard topicID > 0, !frozen else { return }
        if case .unavailable = source { return }
        epoch += 1
        list = U3TopicRecordsList()
        offline = false
        moreFailed = false
        loadingMore = false
        phase = .loading
        await loadFirst()
    }

    func retry() async {
        phase = .loading
        await loadFirst()
    }

    /// Pull to refresh: the first page again; on failure the loaded runs stay.
    func refresh() async {
        let started = epoch
        do {
            let page = try await source.history(topicID: topicID, before: nil)
            guard started == epoch else { return }
            var fresh = U3TopicRecordsList()
            fresh.apply(page)
            list = fresh
            offline = false
            moreFailed = false
            phase = fresh.isEmpty ? .empty : .loaded
        } catch where U3TopicRecordsSource.isCancellation(error) {
            return
        } catch {
            guard started == epoch else { return }
            take(U3TopicRecordsSource.failure(error), first: list.isEmpty)
        }
    }

    func loadMoreIfNeeded(at sessionID: Int) {
        guard list.shouldPrefetch(at: sessionID), !moreFailed else { return }
        Task { await loadMore() }
    }

    func loadMore() async {
        guard list.canLoadMore, !loadingMore, !offline else { return }
        let started = epoch
        loadingMore = true
        moreFailed = false
        defer { if started == epoch { loadingMore = false } }
        do {
            let page = try await source.history(topicID: topicID, before: list.cursor)
            guard started == epoch else { return }
            list.apply(page)
        } catch where U3TopicRecordsSource.isCancellation(error) {
            return
        } catch {
            guard started == epoch else { return }
            take(U3TopicRecordsSource.failure(error), first: false)
        }
    }

    private func loadFirst() async {
        guard topicID > 0 else { phase = .unavailable; return }
        let started = epoch
        do {
            let page = try await source.history(topicID: topicID, before: nil)
            guard started == epoch else { return }
            var fresh = U3TopicRecordsList()
            fresh.apply(page)
            list = fresh
            offline = false
            phase = fresh.isEmpty ? .empty : .loaded
        } catch where U3TopicRecordsSource.isCancellation(error) {
            return
        } catch {
            guard started == epoch else { return }
            take(U3TopicRecordsSource.failure(error), first: true)
        }
    }

    private func take(_ failure: U3TopicRecordsFailure, first: Bool) {
        switch failure {
        case .signedOut:
            phase = .signedOut
        case .unavailable:
            phase = .unavailable
        case .offline:
            offline = true
            if first && list.isEmpty { phase = .failed } else { moreFailed = true }
        case .failed:
            if first && list.isEmpty { phase = .failed } else { moreFailed = true }
        }
    }

    #if DEBUG
    /// Review states that start somewhere other than a fresh read.
    func preset(_ phase: Phase, offline: Bool = false, moreFailed: Bool = false, list: U3TopicRecordsList? = nil) {
        self.phase = phase
        self.offline = offline
        self.moreFailed = moreFailed
        if let list { self.list = list }
    }
    #endif
}

// MARK: - Record store

@MainActor final class U3TopicRecordsCardStore: ObservableObject {
    enum Phase: Equatable {
        case loading, loaded, failed, signedOut, unavailable
    }

    enum Replay: Equatable {
        case hidden, ready, working, failed
    }

    @Published private(set) var phase: Phase = .loading
    @Published private(set) var card: U3TopicRecordsCard?
    @Published private(set) var replay: Replay = .hidden

    let topicID: Int
    let sessionID: Int
    let source: U3TopicRecordsSource
    private let frozen: Bool
    /// Raised by every `load()`: only the newest read (the current account's) may fill the page.
    private var epoch = 0

    init(topicID: Int, sessionID: Int, source: U3TopicRecordsSource, frozen: Bool = false) {
        self.topicID = topicID
        self.sessionID = sessionID
        self.source = source
        self.frozen = frozen
        if case .unavailable = source { phase = .unavailable }
        if sessionID <= 0 { phase = .unavailable }
    }

    func start() async {
        guard !frozen, phase == .loading else { return }
        await load()
    }

    func load() async {
        guard sessionID > 0 else { phase = .unavailable; return }
        if case .unavailable = source { phase = .unavailable; return }
        guard !frozen else { return }
        epoch += 1
        let started = epoch
        phase = .loading
        card = nil
        replay = .hidden
        do {
            let value = try await source.card(sessionID: sessionID)
            guard started == epoch else { return }
            card = value
            phase = .loaded
        } catch where U3TopicRecordsSource.isCancellation(error) {
            return
        } catch {
            guard started == epoch else { return }
            switch U3TopicRecordsSource.failure(error) {
            case .signedOut: phase = .signedOut
            case .unavailable: phase = .unavailable
            case .offline, .failed: phase = .failed
            }
            return
        }
        guard topicID > 0 else { return }
        let allowed = await source.replayAllowed(topicID: topicID, sessionID: sessionID)
        if allowed, started == epoch { replay = .ready }
    }

    /// The server's replay. True → open the game.
    func startReplay() async -> Bool {
        guard topicID > 0, replay == .ready || replay == .failed else { return false }
        replay = .working
        let ok = await source.replay(topicID: topicID, sessionID: sessionID)
        replay = ok ? .ready : .failed
        return ok
    }

    #if DEBUG
    func preset(_ phase: Phase, card: U3TopicRecordsCard?, replay: Replay) {
        self.phase = phase
        self.card = card
        self.replay = replay
    }
    #endif
}
