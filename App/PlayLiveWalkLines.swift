import SwiftUI

extension PlayWalkMemory {
    /// Nil without a signed-in account and a run: such a page forgets with itself.
    @MainActor init?(run model: PlayExperienceCoordinator) {
        guard let member = model.soundMember, let runID = model.snapshot?.route?.sessionID else { return nil }
        self.init(owner: member + "|" + model.scope.fields.map { $0.key + "=" + $0.value }.sorted().joined(separator: "&"), runID: runID)
    }
}

/// r17 L10 on the L19 run page: the route's walking lines and its characters' reactions, over the page while it is in
/// front. It reads location only in the foreground and only when location was already allowed; it never asks, never runs
/// in the background, and a route with neither lines nor characters reads nothing.
@MainActor struct PlayLiveWalkLines: View {
    @ObservedObject var session: AppSession
    let scope: PlaySessionScope

    var body: some View {
        if let model = session.playExperience(for: scope) { PlayLiveWalkLinesHost(model: model) }
    }
}

@MainActor private struct PlayLiveWalkLinesHost: View {
    @Bindable var model: PlayExperienceCoordinator
    @StateObject private var location = CityOrientationLocationObserver()
    @State private var moments = PlayWalkMoments()
    @State private var spoken: PlayWalkCue?
    /// The walk to the current stop: where it started and which shares of it already asked the companion.
    @State private var leg: (nodeID: Int, start: Double, asked: Set<Int>)?
    @Environment(\.scenePhase) private var scenePhase

    private var cast: [CastMember] { CastRuntimeFacts(raw: model.castPayload).config?.cast ?? [] }
    private var wanted: Bool {
        scenePhase == .active && model.snapshot?.availability == .active && (!model.corridorBeats.isEmpty || !cast.isEmpty)
    }
    private var target: PlayNode? {
        guard let snapshot = model.snapshot else { return nil }
        return snapshot.visibleNodes.first { !snapshot.isDone($0) && !snapshot.isLocked($0) }
    }

    var body: some View {
        Color.clear
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .modifier(PlayCorridorCueOverlay(
                beats: model.corridorBeats, latitude: location.fix?.latitude, longitude: location.fix?.longitude,
                progress: model.snapshot.map { Double(max(0, $0.result.doneCount ?? 0)) / Double(max(1, $0.result.total ?? 1)) },
                accuracy: location.fix?.accuracyMeters, targetNodeID: target?.id, doneNodeIDs: model.walkDoneNodeIDs,
                cast: cast, memory: PlayWalkMemory(run: model), spoken: spoken, topInset: CYDS.Space.x4))
            .onChange(of: wanted, initial: true) { _, on in if on { location.start() } else { location.stop() } }
            // Location may have been allowed by the arrival button meanwhile; `start` does nothing while it is running.
            .onChange(of: model.phase) { _, phase in if phase == .ready, wanted { location.start() } }
            .onDisappear { location.stop() }
            .onChange(of: location.fix) { _, _ in react() }
    }

    private func react() {
        guard !cast.isEmpty, let stop = target, let meters = location.distance(toLatitude: stop.latitude, longitude: stop.longitude),
              let accuracy = location.fix?.accuracyMeters, accuracy <= PlayCorridorBeat.defaultMinAccuracyM else { return }
        if let moment = moments.update(nodeID: stop.id, meters: meters, now: Date().timeIntervalSince1970) {
            Task { say(await model.characterLine(concept: moment.concept, nodeID: stop.id)) }
            return
        }
        guard let current = leg, current.nodeID == stop.id else { leg = (stop.id, meters, []); return }
        guard current.start > 0 else { return }
        // MP `_updateNav`: the companion speaks at half way and near the end of the walk to a stop.
        let share = 1 - meters / current.start
        guard let mark = [90, 50].first(where: { share * 100 >= Double($0) }), !current.asked.contains(mark) else { return }
        leg = (current.nodeID, current.start, current.asked.union(mark == 90 ? [50, 90] : [50]))
        Task { say(await model.companionLine()) }
    }

    private func say(_ line: ReactiveLine?) {
        guard let line else { return }
        spoken = PlayWalkCue(id: line.lineID + ":" + UUID().uuidString, speaker: line.speaker ?? "", text: line.text)
    }
}
