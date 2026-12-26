import CheinDesign
import CoreLocation
import L19Games
import SwiftUI
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// 到点提醒, a choice of this phone, on by default.
@MainActor @Observable final class PlayLiveWalkReminder {
    static let shared = PlayLiveWalkReminder()
    private static let key = "play.live.walkReminder"
    private(set) var isOn: Bool

    private init() { isOn = UserDefaults.standard.object(forKey: Self.key) as? Bool ?? true }

    func set(_ on: Bool) {
        isOn = on
        UserDefaults.standard.set(on, forKey: Self.key)
    }
}

/// What a run can say on the way: the open stops still to reach, and the eggs the server sent. A paused or ended run
/// says nothing.
struct PlayLiveWalkPlan: Equatable {
    struct Stop: Equatable {
        let id: Int
        let name: String
        let latitude: Double
        let longitude: Double
    }

    /// The member, the play and the run: another one starts with nothing announced. In memory only.
    let run: String
    let stops: [Stop]
    let eggs: [JourneyEgg]
    let topicID: Int?

    @MainActor init?(_ runtime: PlayExperienceCoordinator) {
        guard let snapshot = runtime.snapshot, let owner = runtime.identity else { return nil }
        let phase = runtime.clock.phase
        let walking = snapshot.availability == .active && phase != .paused && phase != .ended
        run = owner + "#" + String(snapshot.route?.sessionID ?? 0)
        stops = walking ? Self.openStops(snapshot) : []
        eggs = walking ? snapshot.result.eggs : []
        topicID = snapshot.result.topicID
    }

    @MainActor static func openStops(_ snapshot: PlaySnapshot) -> [Stop] {
        snapshot.visibleNodes.compactMap { (node: PlayNode) -> Stop? in
            guard !snapshot.isDone(node), !snapshot.isLocked(node), node.arrived != true, L19GamesLive.closedReason(node) == nil,
                  let latitude = node.latitude, let longitude = node.longitude,
                  latitude.isFinite, longitude.isFinite, latitude != 0, longitude != 0 else { return nil }
            return Stop(id: node.id, name: node.playerName ?? "", latitude: latitude, longitude: longitude)
        }
    }

    func needsPosition(reminds: Bool) -> Bool { (reminds && !stops.isEmpty) || !eggs.isEmpty }
}

/// One visit's foreground-only hold in the app's location table, so the privacy page lists it and can stop it. It is taken
/// only with the agreement and the permission already given, and never asks. The positions stay on the phone.
@MainActor private final class PlayLiveWalkPosition {
    private let tracker = SessionBackgroundLocationTracker.shared
    private let key = "play:walk:" + UUID().uuidString
    private var listener: UUID?
    private var stopObserving: (() -> Void)?

    func start(isCurrent: @escaping () -> Bool, revoked: @escaping () -> Void) -> AsyncStream<CLLocation>? {
        guard SessionBackgroundLocationTracker.locationAlreadyAuthorized else { return nil }
        let (stream, feed) = AsyncStream<CLLocation>.makeStream(bufferingPolicy: .bufferingNewest(1))
        let ledger = tracker.ledger
        let holdKey = key
        listener = tracker.addFixListener { locations in
            // Another hold may keep the tracker running after this one ended (account change).
            guard ledger.hasOwner(holdKey) else { feed.finish(); return }
            if let last = locations.last { feed.yield(last) }
        }
        stopObserving = ledger.observeRevocation(holdKey) {
            revoked()
            feed.finish()
        }
        guard ledger.acquire(holdKey, foregroundOnly: true, isCurrent: isCurrent, onFailure: { _ in feed.finish() }) else {
            stop()
            return nil
        }
        return stream
    }

    func stop() {
        if let listener { tracker.removeFixListener(listener) }
        listener = nil
        stopObserving?()
        stopObserving = nil
        tracker.ledger.release(key)
    }
}

@MainActor private final class PlayLiveWalkFollower {
    /// Kept while the play is read again, as the page keeps its content.
    var plan: PlayLiveWalkPlan?
    /// Stopped on the privacy page: this visit does not take the position again.
    private var revoked = false
    /// For this launch, so opening the page again does not repeat a stop.
    private static var memory = L19WalkMemory()

    func follow(runtime: PlayExperienceCoordinator, eggs: JourneyAmbientCoordinator?) async {
        guard !revoked, let owner = runtime.identity else { return }
        let position = PlayLiveWalkPosition()
        guard let fixes = position.start(isCurrent: { [weak runtime] in runtime?.identity == owner },
                                         revoked: { [weak self] in self?.revoked = true }) else { return }
        defer { position.stop() }
        for await fix in fixes {
            guard !Task.isCancelled else { break }
            await take(fix, eggs: eggs)
        }
    }

    private func take(_ fix: CLLocation, eggs ambient: JourneyAmbientCoordinator?) async {
        let board = L19WalkBoard.shared
        // A coarse or old reading says nothing.
        guard let plan, fix.horizontalAccuracy >= 0, fix.horizontalAccuracy <= PlayArrivalAccuracy.advisoryLimitMeters,
              let here = PlayHUDReading.gcj02(fix) else { return }
        let radius = PlayArrivalPolicy.stationHighlightMeters
        let stops = plan.stops.map { (stop: PlayLiveWalkPlan.Stop) -> L19WalkStop in
            let meters = PlayArrivalPolicy.distanceMeters(latitude: here.latitude, longitude: here.longitude,
                                                          toLatitude: stop.latitude, toLongitude: stop.longitude)
            return L19WalkStop(id: stop.id, name: stop.name, meters: meters)
        }
        // A line still waiting under a sheet is dropped once its stop is reached or behind the player.
        if let waiting = board.line?.stopID, !stops.contains(where: { $0.id == waiting && $0.meters <= radius * 2 }) {
            board.clear()
        }
        guard board.line == nil else { return }
        if PlayLiveWalkReminder.shared.isOn,
           let near = Self.memory.next(run: plan.run, stops: stops, radius: radius, now: Date()) {
            board.post(.near(near))
            return
        }
        guard let ambient, !plan.eggs.isEmpty else { return }
        ambient.project(eggs: plan.eggs, topicID: plan.topicID)
        await ambient.accept(position: .init(latitude: here.latitude, longitude: here.longitude), now: Date())
        guard !Task.isCancelled, let egg = ambient.eggBubble else { return }
        ambient.dismissBubble()
        if let line = L19WalkLine.egg(egg.text) { board.post(line) }
    }
}

/// Behind the live play page for as long as it holds the run (`L19GamesData.l19RunHost`): while the page is in front it says
/// that the next stop is near, and shows the route's eggs. It draws nothing itself (`L19WalkNotices` does).
/// The companion line of the old page is not here: its read needs the journey reads, which this release leaves off.
@MainActor struct PlayLiveWalkHost: View {
    @ObservedObject var session: AppSession
    let scope: PlaySessionScope
    @State private var follower = PlayLiveWalkFollower()
    @State private var agreements = 0
    @Environment(\.scenePhase) private var scenePhase

    private struct Trigger: Equatable {
        let run: String?
        let follows: Bool
        let agreements: Int
    }

    var body: some View {
        let runtime = session.playExperience(for: scope)
        let read = runtime.flatMap { PlayLiveWalkPlan($0) }
        let plan = read ?? follower.plan
        let follows = scenePhase == .active && plan?.needsPosition(reminds: PlayLiveWalkReminder.shared.isOn) == true
        // Always there: a view that draws nothing would never run the task.
        Color.clear
            .onChange(of: read, initial: true) { _, next in if let next { follower.plan = next } }
            .task(id: Trigger(run: plan?.run, follows: follows, agreements: agreements)) {
                guard follows, let runtime else { return }
                follower.plan = plan
                await follower.follow(runtime: runtime, eggs: session.journeyAmbient(scope: scope))
            }
            .onReceive(NotificationCenter.default.publisher(for: UsageConsentLocationGate.agreed)) { _ in agreements += 1 }
            .onDisappear { L19WalkBoard.shared.clear() }
    }
}

extension PlayLiveTools {
    /// 到点提醒 (play-session.js sheet `tools`): only while it can work, with the permission given and an open stop on the map.
    /// `id` is the row's name in `L19LiveToolID`, passed by `tools(scope:)`.
    func reminderTool(_ id: L19LiveToolID, _ snapshot: PlaySnapshot) -> L19LiveTool? {
        guard snapshot.availability == .active, !PlayLiveWalkPlan.openStops(snapshot).isEmpty,
              SessionBackgroundLocationTracker.locationAlreadyAuthorized else { return nil }
        return L19LiveTool(id: id, title: CheinCopy(zh: "到点提醒", en: "Nearby stop alert"),
                           subtitle: CheinCopy(zh: "快到下一站时轻震一下", en: "A light tap when the next stop is near"), symbol: "bell",
                           isOn: PlayLiveWalkReminder.shared.isOn)
    }
}
