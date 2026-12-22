import ActivityKit
import Foundation
import WidgetKit
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// The app's only ActivityKit owner. Starts, updates and ends the roam-walk and play-session Live Activities
/// from `QuestLiveActivityUpdate`s published by `RoamLiveSessionController` and `PlayExperienceCoordinator`,
/// plus (native r2 M4, `nativeR2.island`) the story-audio activity and the orientation / explore play context.
/// Local only (no push token). A refused request (Live Activities off, system limit) leaves the in-app flow unchanged.
/// Design P1 L9: the play stop also feeds the next-stop widget (`QuestWidgetStore`, dormant without the App Group).
/// ui-1 live-activity: one Live Activity per run (`QuestLiveActivityPolicy`). A play run or roam walk holds the only card:
/// story audio, the ticket countdown, the team / plan cards and City Monopoly's island end when it starts and do not start
/// while it runs. The final card stays 20 minutes; a running card goes stale after 7.5 hours. No sound, no alert.
@MainActor final class QuestLiveActivityCenter: QuestLiveActivityPublishing {
    static let shared = QuestLiveActivityCenter()
    private struct Running {
        let key: String
        let activity: Activity<QuestLiveActivityAttributes>
        var content: QuestLiveActivityContent
        /// When this activity was requested; a run's card goes stale 7.5 h later. A run's card left by an earlier
        /// process is ended at launch (`endOrphanedActivities`), so a resumed run starts a new card with a new 7.5 h.
        /// Only the ticket countdown is adopted, and its stale date is its own session start.
        var startedAt = Date()
        /// When a run ended; its final card leaves 20 min later.
        var endedAt: Date?
    }
    private var running: [QuestLiveActivityKind: Running] = [:]
    /// Native r2 M4: what the visible play screen knows and Core mapping does not (flow, distance to the next stop,
    /// and — components r1 C1 — whether the player stands in the current stop's 50 m highlight).
    private var playContext: (mode: QuestLiveActivityMode, nextDistanceMeters: Int?, arrived: Bool)?
    /// Components r1 C1: the run owners a Live Activity button acts on (weak; AppSession keeps them alive).
    private weak var roamController: RoamLiveSessionController?
    private var playCoordinators: [String: WeakPlayCoordinator] = [:]
    private struct WeakPlayCoordinator { weak var value: PlayExperienceCoordinator? }
    /// The run screen's punch-sheet opener for the current stop, while that screen is up.
    private var checkInHandler: (() -> Void)?
    /// A run that ended moments ago, so the score / rank read after completion still reaches its final card.
    private var recentlyEnded: [QuestLiveActivityKind: Running] = [:]
    private static let storyKey = "story.audio"
    /// Last next-stop values handed to the widget; the widget reloads only when what it shows changes.
    private var lastNextStop: QuestNextStopSnapshot?
    /// ui-1 live-activity: the run's team line (`QuestLiveActivityPolicy.team`), nil without a team readback.
    private var teamLine: (arrived: Int, size: Int)?
    /// The observers that end team / plan and City Monopoly cards appearing during a run (started with the first run).
    private var otherCardGuards = false
    private init() {
        QuestLiveActivityActionRouter.handler = { [weak self] action, kind in self?.perform(action, kind: kind) ?? false }
        QuestAppIntentRoute.runningPlay = { [weak self] in self?.runningPlayCoordinator()?.scope }
    }

    // MARK: ui-1 live-activity (one card per run)

    /// True while a play run or roam walk has its system card. Other card owners check it before they request one.
    var isRunActive: Bool { !QuestLiveActivityPolicy.allowsOtherCards(running: Set(running.keys)) }

    /// Live Activities switched on for the app (Settings → 通知 may show 实时活动 · 已关闭). Play never depends on it.
    static var activitiesEnabled: Bool { ActivityAuthorizationInfo().areActivitiesEnabled }

    /// The run's same-team readback (`PlayPlayerTeamState.members`); nil when the player leaves the team view or the run.
    /// Only the count of teammates who finished the current stop and the team size reach the card.
    func team(_ members: [PlayPlayerTeamMember]?) {
        team(line: QuestLiveActivityPolicy.team(members))
    }

    /// Any other team source that counts teammates who finished the current stop. Not `PlayLeadProgress`: its
    /// `arrived` / `total` mean turned up at the event / paid for it (review on #762). Nil clears the line. The line is also cleared when the play run's card ends.
    func team(line: (arrived: Int, size: Int)?) {
        let next = line.flatMap { QuestLiveActivityPolicy.team(arrived: $0.arrived, size: $0.size) }
        if next?.arrived == teamLine?.arrived, next?.size == teamLine?.size { return }
        teamLine = next
        redecoratePlay()
    }

    /// A run just took the card: end the team / plan and City Monopoly cards, and keep ending new ones while it runs
    /// (a server push-to-start). `QuestPlanActivityCenter.present` and `CityIslandModel.deliver` check `isRunActive`
    /// before they request a card; Monopoly drops its ended card and requests a new one on its next update after the run.
    private func holdTheOnlyCard() {
        for activity in Activity<QuestPlanActivityAttributes>.activities {
            Task { await activity.end(nil, dismissalPolicy: .immediate) }
        }
        for activity in Activity<CityIslandActivityAttributes>.activities {
            Task { await activity.end(nil, dismissalPolicy: .immediate) }
        }
        guard !otherCardGuards else { return }
        otherCardGuards = true
        Task { [weak self] in
            for await activity in Activity<QuestPlanActivityAttributes>.activityUpdates where self?.isRunActive == true {
                await activity.end(nil, dismissalPolicy: .immediate)
            }
        }
        Task { [weak self] in
            for await activity in Activity<CityIslandActivityAttributes>.activityUpdates where self?.isRunActive == true {
                await activity.end(nil, dismissalPolicy: .immediate)
            }
        }
    }

    /// Ends only the system card of `kind` (the in-app island keeps its entry): a starting run displaced it.
    private func dismissSystemCard(_ kind: QuestLiveActivityKind) {
        guard let current = running.removeValue(forKey: kind) else { return }
        recentlyEnded[kind] = nil
        let activity = current.activity
        Task { await activity.end(nil, dismissalPolicy: .immediate) }
    }

    // MARK: Components r1 C1 (interactive Live Activity buttons)

    /// Called where AppSession hands the coordinator its `liveActivity` sink.
    func attach(play coordinator: PlayExperienceCoordinator) {
        playCoordinators = playCoordinators.filter { $0.value.value != nil }
        playCoordinators["play:\(coordinator.scope)"] = WeakPlayCoordinator(value: coordinator)
    }

    func attach(roam controller: RoamLiveSessionController) { roamController = controller }

    /// Plan audit H-02b: the scope of the play run published under `key` (`play:<scope>`), while its coordinator lives.
    /// The P21 HUD uses it to reopen that run's game screen; nil once the run is gone.
    func playScope(forKey key: String) -> PlaySessionScope? {
        playCoordinators[key]?.value?.scope
    }

    /// The run screen's punch sheet for the current stop. A check-in that launched the app is applied now.
    func setCheckInHandler(_ handler: (() -> Void)?) {
        checkInHandler = handler
        guard handler != nil, let pending = QuestLiveActivityActionRouter.takePending() else { return }
        _ = perform(pending.action, kind: pending.kind)
    }

    /// Same calls as the in-app pause / resume buttons (`PlayExperienceView.cityRunPrimary`, `CityLiveOnMap`).
    private func perform(_ action: QuestLiveActivityAction, kind: QuestLiveActivityKind) -> Bool {
        switch (action, kind) {
        case (.checkIn, _):
            guard let checkInHandler else { return false }
            checkInHandler(); return true
        case (.pause, .roam):
            guard let roamController, roamController.phase == .active else { return false }
            roamController.pause(); return true
        case (.resume, .roam):
            guard let roamController, roamController.phase == .paused else { return false }
            Task { await roamController.resume(purposeAccepted: true) }
            return true
        case (.pause, .play):
            guard let coordinator = runningPlayCoordinator(), coordinator.clock.phase == .running else { return false }
            let savedAt = Int64(Date().timeIntervalSince1970 * 1000)
            Task { await coordinator.pauseRun(now: ProcessInfo.processInfo.systemUptime, savedAt: savedAt) }
            return true
        case (.resume, .play):
            guard let coordinator = runningPlayCoordinator(), coordinator.clock.phase == .paused else { return false }
            coordinator.startRun(now: ProcessInfo.processInfo.systemUptime)
            return true
        case (.pause, _), (.resume, _):
            return false
        }
    }

    /// P21: the mini bar's / HUD's pause and resume, the same path as the Live Activity buttons.
    func toggleRun(kind: QuestLiveActivityKind, pause: Bool) -> Bool {
        perform(pause ? .pause : .resume, kind: kind)
    }

    private func runningPlayCoordinator() -> PlayExperienceCoordinator? {
        guard let key = running[.play]?.key, let coordinator = playCoordinators[key]?.value, coordinator.canManageRun else { return nil }
        return coordinator
    }

    // MARK: Components r1 C1 (event "Starts in mm:ss · 加入")

    /// The wallet read (`TicketWalletView`) offers its usable tickets; the soonest session inside the window counts down.
    func eventCountdown(tickets: [TicketWalletTicket]) {
        guard NativeR2Flags.island else { return }
        publish(QuestLiveActivityMapping.event(tickets: tickets, now: Date()))
    }

    // MARK: Native r2 M4 (Dynamic Island regions)

    /// City orientation run or free explore map on screen: tags the running `.play` activity with its flow and
    /// the distance to the next stop (rounded to 10 m so walking does not flood ActivityKit with updates).
    func setPlayContext(mode: QuestLiveActivityMode, nextDistanceMeters: Double?, arrived: Bool = false) {
        ActiveSessionStore.shared.setPlayScreenVisible(true)
        guard NativeR2Flags.island else { return }
        let meters = nextDistanceMeters.flatMap { $0.isFinite && $0 >= 0 ? Int(($0 / 10).rounded()) * 10 : nil }
        if let current = playContext, current.mode == mode, current.nextDistanceMeters == meters, current.arrived == arrived { return }
        playContext = (mode, meters, arrived)
        redecoratePlay()
    }

    /// The play screen left; the activity keeps its Core values without the distance.
    func clearPlayContext() {
        ActiveSessionStore.shared.setPlayScreenVisible(false)
        guard playContext != nil else { return }
        playContext = nil
        redecoratePlay()
    }

    /// Story audio playing or paused (from the story mini player). The elapsed time carries across pauses.
    func storyAudio(title: String?, isPlaying: Bool) {
        guard NativeR2Flags.island else { return }
        let now = Date()
        let previous = running[.story]?.content
        let carried: Int
        if let since = previous?.runningSince { carried = max(0, Int(now.timeIntervalSince(since))) }
        else { carried = previous?.elapsedSeconds ?? 0 }
        let name = title?.trimmingCharacters(in: .whitespacesAndNewlines)
        let content = QuestLiveActivityContent(status: isPlaying ? .active : .paused, elapsedSeconds: carried,
                                               runningSince: isPlaying ? now.addingTimeInterval(-Double(carried)) : nil,
                                               mediaTitle: name?.isEmpty == false ? name : nil, mediaPlaying: isPlaying)
        show(QuestLiveActivityDescriptor(kind: .story, key: Self.storyKey, title: content.mediaTitle), content)
    }

    func endStoryAudio() {
        end(kind: .story, key: Self.storyKey, last: nil)
    }

    private func decorate(_ content: QuestLiveActivityContent, kind: QuestLiveActivityKind) -> QuestLiveActivityContent {
        guard kind == .play else { return content }
        var decorated = content
        decorated.teamArrived = teamLine?.arrived
        decorated.teamSize = teamLine?.size
        guard let playContext else { return decorated }
        decorated.mode = playContext.mode
        let hasStop = content.stopName != nil || content.stopIndex != nil
        decorated.nextDistanceMeters = hasStop ? playContext.nextDistanceMeters : nil
        decorated.arrived = hasStop && playContext.arrived ? true : nil
        return decorated
    }

    private func redecoratePlay() {
        guard var current = running[.play] else { return }
        var base = current.content
        base.mode = nil; base.nextDistanceMeters = nil; base.arrived = nil
        base.teamArrived = nil; base.teamSize = nil
        let decorated = decorate(base, kind: .play)
        guard decorated != current.content else { return }
        current.content = decorated
        running[.play] = current
        let activity = current.activity
        ActiveSessionStore.shared.update(QuestLiveActivityDescriptor(kind: .play, key: current.key, title: activity.attributes.title), content: decorated)
        let stale = staleDate(decorated, kind: .play, startedAt: current.startedAt)
        Task { await activity.update(ActivityContent(state: decorated, staleDate: stale)) }
        publishNextStop(title: activity.attributes.title, content: decorated)
    }

    // MARK: Next-stop widget (design P1 L9, P-016 / G-089)

    private func publishNextStop(title: String?, content: QuestLiveActivityContent) {
        guard let snapshot = QuestNextStopSnapshot(title: title, content: content, now: Date()),
              !snapshot.showsSame(as: lastNextStop) else { return }
        lastNextStop = snapshot
        if QuestWidgetStore.write(snapshot) { WidgetCenter.shared.reloadTimelines(ofKind: QuestWidgetStore.nextStopKind) }
    }

    /// A finished run leaves the widget on its passport entry.
    private func clearNextStop() {
        lastNextStop = nil
        if QuestWidgetStore.write(nil) { WidgetCenter.shared.reloadTimelines(ofKind: QuestWidgetStore.nextStopKind) }
    }

    func publish(_ update: QuestLiveActivityUpdate) {
        switch update {
        case .show(let descriptor, let content): show(descriptor, content)
        case .end(let kind, let key, let last): end(kind: kind, key: key, last: last)
        }
    }

    /// A relaunch has no coordinator state for activities left by an earlier process; remove them.
    /// Components r1 C1: an event countdown needs no coordinator, so one still inside its window is adopted instead.
    func endOrphanedActivities() {
        let tracked = Set(running.values.map(\.activity.id))
        for activity in Activity<QuestLiveActivityAttributes>.activities where !tracked.contains(activity.id) {
            let state = activity.content.state
            if activity.attributes.kind == .event, running[.event] == nil, let start = state.startsAt,
               start > Date().addingTimeInterval(-QuestLiveActivityMapping.eventGrace) {
                let key = QuestLiveActivityMapping.eventActivityKey(ticketID: activity.attributes.ticketID)
                running[.event] = Running(key: key, activity: activity, content: state)
                continue
            }
            Task { await activity.end(nil, dismissalPolicy: .immediate) }
        }
    }

    /// Signed out, or another account: the ticket countdown, the run and the story card belong to the previous account.
    func accountChanged() {
        for kind in Array(running.keys) { end(kind: kind, key: nil, last: nil) }
        let shown = recentlyEnded.values.map(\.activity) + Activity<QuestLiveActivityAttributes>.activities
        recentlyEnded = [:]; playContext = nil; lastNextStop = nil; teamLine = nil
        for activity in shown { Task { await activity.end(nil, dismissalPolicy: .immediate) } }
    }

    /// An event countdown goes stale at the session start (the views then read 已开始). ui-1 live-activity: a running
    /// card goes stale 7.5 h after it started and then asks to open the app (the system ends it at 8 h).
    private func staleDate(_ content: QuestLiveActivityContent, kind: QuestLiveActivityKind, startedAt: Date) -> Date? {
        QuestLiveActivityPolicy.staleDate(kind: kind, startedAt: startedAt, content: content)
    }

    private func show(_ descriptor: QuestLiveActivityDescriptor, _ incoming: QuestLiveActivityContent) {
        // A new play run (another key): the old run's team line must not reach the new run's first card.
        if descriptor.kind == .play, let current = running[.play], current.key != descriptor.key { teamLine = nil }
        let content = decorate(incoming, kind: descriptor.kind)
        ActiveSessionStore.shared.update(descriptor, content: content)
        if var current = running[descriptor.kind], current.key == descriptor.key {
            // G6-perf: the in-app island above already has the new values; the system activity only gets visible changes.
            guard QuestLiveActivityMapping.needsSystemUpdate(from: current.content, to: content) else { return }
            current.content = content
            running[descriptor.kind] = current
            let activity = current.activity
            let stale = staleDate(content, kind: descriptor.kind, startedAt: current.startedAt)
            Task { await activity.update(ActivityContent(state: content, staleDate: stale)) }
            if descriptor.kind == .play { publishNextStop(title: descriptor.title, content: content) }
            return
        }
        // The widget follows the run even when Live Activities are off or refused.
        if descriptor.kind == .play { publishNextStop(title: descriptor.title, content: content) }
        if running[descriptor.kind] != nil { end(kind: descriptor.kind, key: nil, last: nil) }
        // ui-1 live-activity: one card per run. Refused kinds keep their in-app island entry (set above).
        guard QuestLiveActivityPolicy.mayShow(descriptor.kind, running: Set(running.keys)) else { return }
        // Live Activities off: the run goes on in the app as before, without a hint.
        guard Self.activitiesEnabled else { return }
        for kind in QuestLiveActivityPolicy.displaced(by: descriptor.kind, running: Set(running.keys)) { dismissSystemCard(kind) }
        let attributes = QuestLiveActivityAttributes(kind: descriptor.kind, title: descriptor.title, place: descriptor.place,
                                                     ticketID: descriptor.ticketID)
        let now = Date()
        let stale = staleDate(content, kind: descriptor.kind, startedAt: now)
        guard let activity = try? Activity.request(attributes: attributes,
                                                   content: ActivityContent(state: content, staleDate: stale),
                                                   pushType: nil) else { return }
        recentlyEnded[descriptor.kind] = nil
        running[descriptor.kind] = Running(key: descriptor.key, activity: activity, content: content, startedAt: now)
        // Only once iOS accepted the run's card: a refused request leaves the team / plan and Monopoly cards up.
        if QuestLiveActivityPolicy.isRun(descriptor.kind) { holdTheOnlyCard() }
    }

    private func end(kind: QuestLiveActivityKind, key: String?, last: QuestLiveActivityContent?) {
        ActiveSessionStore.shared.end(kind: kind, key: key)
        if kind == .play, last != nil { clearNextStop() }
        guard let current = running[kind], key == nil || key == current.key else {
            refreshEnded(kind: kind, key: key, last: last)
            return
        }
        running[kind] = nil
        var ended = current
        let endedAt = Date()
        ended.endedAt = endedAt
        recentlyEnded[kind] = last == nil ? nil : ended
        let activity = current.activity
        // A finished walk or run stays 20 minutes on the Lock Screen with its final values; anything else leaves at once.
        let policy: ActivityUIDismissalPolicy = last == nil ? .immediate : .after(QuestLiveActivityPolicy.dismissal(endedAt: endedAt))
        let closing = last.map { decorate($0, kind: kind) } ?? current.content
        if last != nil { recentlyEnded[kind]?.content = closing }
        // The run is over: its team line does not carry into the next run.
        if kind == .play { teamLine = nil }
        Task { await activity.end(ActivityContent(state: closing, staleDate: nil), dismissalPolicy: policy) }
    }

    /// Components r1 C1: the score / rank read after completion lands on the ended run's final card.
    private func refreshEnded(kind: QuestLiveActivityKind, key: String?, last: QuestLiveActivityContent?) {
        guard var ended = recentlyEnded[kind], key == nil || key == ended.key, let last else { return }
        var closing = decorate(last, kind: kind)
        // The final card keeps the team line it ended with (the run's line is cleared at the end).
        if kind == .play { closing.teamArrived = ended.content.teamArrived; closing.teamSize = ended.content.teamSize }
        guard closing.score != ended.content.score || closing.rank != ended.content.rank else { return }
        ended.content = closing
        recentlyEnded[kind] = ended
        let activity = ended.activity
        let leaves = QuestLiveActivityPolicy.dismissal(endedAt: ended.endedAt ?? Date())
        Task { await activity.end(ActivityContent(state: closing, staleDate: nil), dismissalPolicy: .after(leaves)) }
    }
}
