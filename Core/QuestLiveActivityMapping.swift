import Foundation

/// Which Live Activity an update addresses. `key` separates two play sessions of the same kind.
public struct QuestLiveActivityDescriptor: Equatable, Sendable {
    public let kind: QuestLiveActivityKind
    public let key: String
    public let title: String?
    /// Components r1 C1: an event session's venue (`QuestLiveActivityAttributes.place`); nil for runs and audio.
    public let place: String?
    /// mp-nav r3 (29): the event session's wallet ticket id (`QuestLiveActivityAttributes.ticketID`); nil otherwise.
    public let ticketID: Int?
    public init(kind: QuestLiveActivityKind, key: String, title: String?, place: String? = nil, ticketID: Int? = nil) {
        self.kind = kind; self.key = key; self.title = title; self.place = place; self.ticketID = ticketID
    }
}

/// One display update. `show` starts the activity or updates it; `end` removes it.
/// `end` with a nil key ends whatever activity of that kind is running.
public enum QuestLiveActivityUpdate: Equatable, Sendable {
    case show(QuestLiveActivityDescriptor, QuestLiveActivityContent)
    case end(QuestLiveActivityKind, key: String?, last: QuestLiveActivityContent?)
}

/// Receives updates from the roam and play coordinators. The app's ActivityKit owner implements it;
/// tests use a recorder. Never a source of truth: the in-app screens keep their own state.
@MainActor public protocol QuestLiveActivityPublishing: AnyObject {
    func publish(_ update: QuestLiveActivityUpdate)
}

/// Pure state mapping from coordinator facts to Live Activity content. No I/O, no clocks of its own.
public enum QuestLiveActivityMapping {
    public static let roamKey = "roam"

    /// Live roam walk. A walk without a local record shows nothing. A finished walk ends with its final values;
    /// its record is already cleared, so nil distance and places keep the last published values.
    /// `elapsedSeconds` is the controller's foreground clock; when it is nil (screen locked or app in the background)
    /// the previous timer anchor is kept so the system timer keeps counting on the Lock Screen.
    public static func roam(phase: RoamLivePhase, hasRecord: Bool, distanceMeters: Double?, placesRevealed: Int?,
                            elapsedSeconds: Int?, now: Date, previous: QuestLiveActivityContent?) -> QuestLiveActivityUpdate {
        let status: QuestLiveActivityStatus
        switch phase {
        case .active: status = .active
        case .paused, .recoveryRequired, .recovering, .finishing: status = .paused
        case .finished: status = .finished
        case .ready, .acquiring, .unavailable, .locationDenied: return .end(.roam, key: roamKey, last: nil)
        }
        guard hasRecord || status == .finished else { return .end(.roam, key: roamKey, last: nil) }
        let meters = distanceMeters.flatMap { $0.isFinite && $0 >= 0 ? Int($0.rounded()) : nil } ?? previous?.distanceMeters
        let timer = clock(status: status, reported: elapsedSeconds, now: now, previous: previous)
        let content = QuestLiveActivityContent(status: status, elapsedSeconds: timer.seconds, runningSince: timer.since,
                                               distanceMeters: meters, placesRevealed: placesRevealed.map { max(0, $0) } ?? previous?.placesRevealed)
        if status == .finished { return .end(.roam, key: roamKey, last: content) }
        return .show(.init(kind: .roam, key: roamKey, title: nil), content)
    }

    /// Active play session. Only an `.active` route with a loaded snapshot shows; completion ends with final values.
    /// The run clock only exists for city-orientation runs; other modes show stop and clue progress without a timer.
    @available(macOS 14.0, *)
    /// Components r1 C1: `score` / `rank` are the player's own leaderboard row (`PlayCompanionLeaderboard.me`), when read.
    public static func play(key: String, snapshot: PlaySnapshot?, clockPhase: PlayRunClock.Phase, elapsedSeconds: Int,
                            now: Date, score: Int? = nil, rank: Int? = nil) -> QuestLiveActivityUpdate {
        guard let snapshot else { return .end(.play, key: key, last: nil) }
        let availability = snapshot.availability
        guard availability == .active || availability == .completed else { return .end(.play, key: key, last: nil) }
        let visible = snapshot.visibleNodes
        let current = visible.first(where: { !snapshot.isDone($0) && !snapshot.isLocked($0) }) ?? visible.first(where: { !snapshot.isDone($0) })
        let solved = snapshot.displayedDoneCount ?? visible.filter(snapshot.isDone).count
        let total = snapshot.route?.isBranch == true ? visible.count : (snapshot.result.total ?? visible.count)
        let finished = availability == .completed || clockPhase == .ended
        let status: QuestLiveActivityStatus = finished ? .finished : (clockPhase == .paused ? .paused : .active)
        let seconds: Int? = clockPhase == .idle ? nil : max(0, elapsedSeconds)
        let since: Date? = status == .active && clockPhase == .running ? now.addingTimeInterval(-Double(seconds ?? 0)) : nil
        let name = current?.name?.trimmingCharacters(in: .whitespacesAndNewlines)
        let content = QuestLiveActivityContent(status: status, elapsedSeconds: seconds, runningSince: since,
            stopName: finished ? nil : (name?.isEmpty == false ? name : nil),
            stopIndex: finished ? nil : current.flatMap { node in visible.firstIndex(where: { $0.id == node.id }).map { $0 + 1 } },
            stopCount: visible.isEmpty ? nil : visible.count, cluesSolved: max(0, solved), cluesTotal: total > 0 ? total : nil,
            score: score.map { max(0, $0) }, rank: rank.flatMap { $0 > 0 ? $0 : nil })
        if finished { return .end(.play, key: key, last: content) }
        let title = snapshot.result.topicName?.trimmingCharacters(in: .whitespacesAndNewlines)
        return .show(.init(kind: .play, key: key, title: title?.isEmpty == false ? title : nil), content)
    }

    // MARK: Components r1 C1 — event "Starts in mm:ss · 加入" countdown

    public static let eventKey = "event.next"
    /// mp-nav r3 (29): one key per ticket, so a different next ticket starts a fresh activity with its own title,
    /// place and pass link instead of updating the old ticket's attributes.
    public static func eventActivityKey(ticketID: Int?) -> String {
        guard let ticketID, ticketID > 0 else { return eventKey }
        return "event.\(ticketID)"
    }
    /// The countdown shows from this long before a session starts (the system timer reads `h:mm:ss` above an hour).
    public static let eventLeadTime: TimeInterval = 3 * 60 * 60
    /// …and stays this long after the start (reading 已开始 · 加入) so a late player still reaches the pass.
    public static let eventGrace: TimeInterval = 30 * 60

    /// The soonest wallet ticket (MP `usableTicket`, F13) whose session start carries a time of day and falls inside
    /// `[now - eventGrace, now + eventLeadTime]`. Date-only starts never count down (no time to count to).
    /// Nothing inside the window ends the countdown (whichever ticket it showed). No code or account reaches the
    /// activity; only the wallet ticket id, as the 加入 link target (mp-nav r3 (29)).
    public static func event(tickets: [TicketWalletTicket], now: Date) -> QuestLiveActivityUpdate {
        let candidates: [(ticket: TicketWalletTicket, start: Date)] = tickets.compactMap { ticket in
            guard ticket.isWalletUsable, ticket.status != .verified, let start = eventStart(ticket),
                  start <= now.addingTimeInterval(eventLeadTime), start > now.addingTimeInterval(-eventGrace) else { return nil }
            return (ticket, start)
        }
        guard let next = candidates.min(by: { $0.start < $1.start }) else { return .end(.event, key: nil, last: nil) }
        let title = next.ticket.title?.trimmingCharacters(in: .whitespacesAndNewlines)
        let place = next.ticket.addressName?.trimmingCharacters(in: .whitespacesAndNewlines)
        let content = QuestLiveActivityContent(status: .active, startsAt: next.start)
        return .show(.init(kind: .event, key: eventActivityKey(ticketID: next.ticket.id),
                           title: title?.isEmpty == false ? title : nil,
                           place: place?.isEmpty == false ? place : nil, ticketID: next.ticket.id), content)
    }

    /// Session start (`usableFrom`, else the owner's `startDate`) only when the server text has a time of day.
    public static func eventStart(_ ticket: TicketWalletTicket) -> Date? {
        for text in [ticket.usableFrom, ticket.startDate] {
            guard let raw = text?.trimmingCharacters(in: .whitespaces), raw.count > 10 else { continue }
            if let date = TicketWalletTicket.sourceDate(raw) { return date }
        }
        return nil
    }

    /// G6-perf: ActivityKit has an update budget and every update wakes the widget renderer. The roam controller
    /// republishes on every fix and every foreground second, and the re-anchored `runningSince` jitters by a fraction
    /// of a second each time, so almost every call used to reach ActivityKit with nothing visible changed.
    /// False when `next` would draw the same Live Activity as `sent` (the content last handed to ActivityKit):
    /// a running timer re-anchored by less than `timerSlack` (the system draws it from `runningSince`), and a walked
    /// distance less than `distanceSlackMeters` from the sent one (measured from the sent value, so drift never builds up).
    /// Any other change, including status, places, stops, clues, arrival, score or rank, still updates at once.
    public static let timerSlack: TimeInterval = 2
    public static let distanceSlackMeters = 10

    public static func needsSystemUpdate(from sent: QuestLiveActivityContent, to next: QuestLiveActivityContent) -> Bool {
        guard sent != next else { return false }
        var a = sent, b = next
        if a.status == .active, b.status == .active, let s1 = a.runningSince, let s2 = b.runningSince,
           abs(s1.timeIntervalSince(s2)) < timerSlack {
            a.runningSince = nil; b.runningSince = nil
            a.elapsedSeconds = nil; b.elapsedSeconds = nil
        }
        if let d1 = a.distanceMeters, let d2 = b.distanceMeters, abs(d1 - d2) < distanceSlackMeters {
            a.distanceMeters = nil; b.distanceMeters = nil
        }
        return a != b
    }

    private static func clock(status: QuestLiveActivityStatus, reported: Int?, now: Date,
                              previous: QuestLiveActivityContent?) -> (seconds: Int, since: Date?) {
        let carried: Int
        if let since = previous?.runningSince { carried = max(0, Int(now.timeIntervalSince(since))) }
        else { carried = previous?.elapsedSeconds ?? 0 }
        let seconds = reported.map { max(0, $0) } ?? carried
        return (seconds, status == .active ? now.addingTimeInterval(-Double(seconds)) : nil)
    }
}

// MARK: ui-1 live-activity — one Live Activity per run

/// Which system Live Activity may exist next to which (pure; `QuestLiveActivityCenter` applies it, tests read it).
///
/// A run is a play session (`.play`) or a roam walk (`.roam`). While a run has its card there is exactly one activity:
/// - a play run ends a roam walk's card and every other card when it starts; a roam walk never starts during a play run;
/// - story audio and the ticket countdown never start during a run, and one that is up ends when the run starts;
/// - the shared team / plan cards (`QuestPlanActivityAttributes`) and City Monopoly's island
///   (`CityIslandActivityAttributes`) never show during a run (`allowsOtherCards`).
/// When ActivityKit refuses a request (Live Activities off, system limit) nothing changes in the app: play goes on.
public enum QuestLiveActivityPolicy {
    /// The final card of an ended run stays this long on the Lock Screen (`.after(endedAt + 20 min)`).
    public static let finalCardLifetime: TimeInterval = 20 * 60
    /// A running card goes stale this long after it started and then asks to open the app (the system limit is 8 h).
    public static let runStaleAfter: TimeInterval = 7.5 * 60 * 60

    public static func isRun(_ kind: QuestLiveActivityKind) -> Bool { kind == .play || kind == .roam }

    /// The run that holds the one card among the kinds that have a system activity now (play before roam).
    public static func run(among running: Set<QuestLiveActivityKind>) -> QuestLiveActivityKind? {
        if running.contains(.play) { return .play }
        if running.contains(.roam) { return .roam }
        return nil
    }

    /// Whether `kind` may start (or keep) its own system activity while `running` kinds have one.
    public static func mayShow(_ kind: QuestLiveActivityKind, running: Set<QuestLiveActivityKind>) -> Bool {
        switch kind {
        case .play: return true
        case .roam: return !running.contains(.play)
        case .story, .event: return run(among: running) == nil
        }
    }

    /// The kinds whose activities end when `kind` starts its own: every other kind when a run starts, none otherwise.
    public static func displaced(by kind: QuestLiveActivityKind, running: Set<QuestLiveActivityKind>) -> Set<QuestLiveActivityKind> {
        guard isRun(kind), mayShow(kind, running: running) else { return [] }
        return running.subtracting([kind])
    }

    /// Team / plan cards and City Monopoly's island may show only while no run has a card.
    public static func allowsOtherCards(running: Set<QuestLiveActivityKind>) -> Bool { run(among: running) == nil }

    /// When the ended run's final card leaves the Lock Screen.
    public static func dismissal(endedAt: Date) -> Date { endedAt.addingTimeInterval(finalCardLifetime) }

    /// Stale date for an update: a run's card at `startedAt + 7.5 h`, the ticket countdown at the session start,
    /// story audio never. A finished run's final card is not stale.
    public static func staleDate(kind: QuestLiveActivityKind, startedAt: Date, content: QuestLiveActivityContent) -> Date? {
        switch kind {
        case .play, .roam: return content.status == .finished ? nil : startedAt.addingTimeInterval(runStaleAfter)
        case .event: return content.startsAt
        case .story: return nil
        }
    }

    /// Teammates who finished the current stop and the team size, from the run's own same-team PLAYER readback
    /// (`PlayPlayerTeamState.members`, the values the team-status card counted). Nil for a solo player or no readback,
    /// so the card shows no team line. Never a position, a name or another team.
    public static func team(_ members: [PlayPlayerTeamMember]?) -> (arrived: Int, size: Int)? {
        guard let members else { return nil }
        let finished: Set<PlayPlayerTeamMember.Status> = [.submitted, .completed, .fallbackCompleted]
        return team(arrived: members.filter { finished.contains($0.status) }.count, size: members.count)
    }

    /// The new team panel's read (`PlayLeadProgress`, `GET api/club/lead/team-progress`, used by #757): the server's
    /// `arrived` and `total` when it sends them (`members` is capped at eight), else counted from the members.
    /// Nil for no team, a team the server says does not exist, or a solo player.
    public static func team(lead: PlayLeadProgress?) -> (arrived: Int, size: Int)? {
        guard let lead, lead.exists, !lead.members.isEmpty else { return nil }
        let size = lead.total.flatMap { $0 > 0 ? $0 : nil } ?? lead.members.count
        let arrived = lead.arrived.flatMap { $0 >= 0 ? $0 : nil } ?? lead.members.filter(\.arrived).count
        return team(arrived: arrived, size: size)
    }

    /// Shared rule for any team source: a team of two or more, `arrived` clamped to `0...size`.
    public static func team(arrived: Int, size: Int) -> (arrived: Int, size: Int)? {
        guard size >= 2 else { return nil }
        return (min(max(arrived, 0), size), size)
    }
}
