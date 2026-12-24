import CheinDesign
import CheinRoute
import Foundation
import SwiftUI

/// Pure rules of the channel. Tested in L19GamesTests/CityPlayTests.
public enum L19CityPlayRules {
    /// The presence answer says when to ask again; never more often than this, never less often than the maximum.
    public static let minimumPoll = 10
    public static let maximumPoll = 300
    /// When the answer has no `nextInSeconds`.
    public static let fallbackPoll = 30
    /// At most this many faces around the character (C2).
    public static let maximumPeople = 20
    /// The incoming invite pill stays this long, then lives on as the number on the button (C4).
    public static let noticeSeconds: Double = 8

    /// Presence is read only while the game is on screen and the app is active.
    public static func polls(onScreen: Bool, appActive: Bool, available: Bool) -> Bool {
        onScreen && appActive && available
    }

    /// The question of C1 shows when the channel opens and the server says the player was never asked, unless an answer is
    /// already on its way.
    public static func asks(serverAsked: Bool, answerPending: Bool) -> Bool {
        !serverAsked && !answerPending
    }

    /// Fixed slots around the character: a person keeps the slot they had, so nobody jumps when the list is read again.
    /// Newcomers take the lowest free slot in the order friends, then the same club, then the others (the server's order
    /// within each). Slot numbers mean nothing about distance. Team mates sit in the seats, not here.
    public static func slots(previous: [String: Int], people: [L19CityPerson]) -> [String: Int] {
        let shown = people.filter { $0.relation != .team }.prefix(maximumPeople)
        let refs = Set(shown.map(\.personRef))
        var result = previous.filter { refs.contains($0.key) && $0.value < maximumPeople }
        var taken = Set(result.values)
        let newcomers = shown.enumerated()
            .filter { result[$0.element.personRef] == nil }
            .sorted { ($0.element.relation.order, $0.offset) < ($1.element.relation.order, $1.offset) }
        for (_, person) in newcomers {
            guard let free = (0..<maximumPeople).first(where: { !taken.contains($0) }) else { break }
            result[person.personRef] = free
            taken.insert(free)
        }
        return result
    }

    /// The people of the orbit in slot order (for the plain list and VoiceOver: friends first as well).
    public static func ordered(_ people: [L19CityPerson]) -> [L19CityPerson] {
        people.filter { $0.relation != .team }.enumerated()
            .sorted { ($0.element.relation.order, $0.offset) < ($1.element.relation.order, $1.offset) }
            .map(\.element)
            .prefix(maximumPeople).map { $0 }
    }

    /// What the button says for one person. `UNAVAILABLE` gets no button at all, only the name.
    public enum InviteButton: Equatable, Sendable {
        case invite
        /// 已邀请 · N 分钟内有效, with 撤回.
        case sent(minutes: Int)
        /// Expired. A decline is never shown: the server keeps it `SENT` until it runs out, so the sender sees the same.
        case expired
        /// This person already invited this player (a send answered `RECEIVED`): the row offers accept. Never by itself.
        case accept(L19CityInvite)
        case inTeam
        case none
    }

    public static func button(for person: L19CityPerson, sent: L19CitySentInvite?, received: L19CityInvite? = nil,
                              now: Date = Date()) -> InviteButton {
        if person.invite == .inYourTeam || person.relation == .team { return .inTeam }
        if let received, received.expiresAt > now { return .accept(received) }
        if let sent {
            switch sent.state {
            case .accepted: return .inTeam
            case .expired: return .expired
            case .waiting:
                guard sent.expiresAt > now else { return .expired }
                return .sent(minutes: max(1, Int((sent.expiresAt.timeIntervalSince(now) / 60).rounded(.up))))
            case .received:
                break
            }
        }
        switch person.invite {
        case .canInvite: return .invite
        // The server knows of an invite this phone did not send in this visit (or forgot): it is waiting, time unknown.
        case .sent: return .sent(minutes: 0)
        case .inYourTeam: return .inTeam
        case .unavailable: return .none
        }
    }

    /// The four seats of the team (C3, C5): the player, the team mates the presence answer returned (faces), team mates it
    /// did not return (a filled seat without a face), then open seats. Never more than four.
    public enum Seat: Equatable, Sendable {
        case me
        case mate(L19CityPerson)
        case taken
        case open
    }

    public static func seats(team: L19CityTeam?, people: [L19CityPerson]) -> [Seat] {
        var seats: [Seat] = [.me]
        let count = min(max(team?.count ?? 1, 1), L19CityTeam.seats)
        let mates = team == nil ? [] : people.filter { $0.relation == .team || $0.invite == .inYourTeam }
        for mate in mates.prefix(count - 1) { seats.append(.mate(mate)) }
        while seats.count < count { seats.append(.taken) }
        while seats.count < L19CityTeam.seats { seats.append(.open) }
        return seats
    }

    /// The number on the channel button: open invites first; else how many others are in this game now. Nil shows none.
    public static func badge(invites: Int, people: Int, available: Bool) -> Int? {
        guard available else { return nil }
        if invites > 0 { return invites }
        return people > 0 ? people : nil
    }
}

/// The only place that talks to the server about this game (BRIEF-5, lane city-channel). It reads who else is here while
/// the game is on screen, keeps the team and the invites, and does create, join, leave, invite, accept, decline, cancel and
/// setVisible. While the switch `playTogether` is off, or a route answers 404, `available` is false and nothing about teams,
/// people or invites is published. Nothing is stored on the phone: `personRef`, the code and the lists live in memory only.
@MainActor
public final class L19CityPlay: ObservableObject {
    public static let shared = L19CityPlay()

    public enum Phase: Equatable, Sendable {
        /// The channel has not read anything in this visit yet.
        case loading
        case ready
        /// The last read failed; 重试 reads again.
        case failed
        /// 401: sign in, then back here.
        case signedOut
        /// No network. The last list is not shown as current.
        case offline
    }

    /// One line for the player after an action that did not go as asked. Cleared by the next action.
    public enum Notice: Equatable, Sendable {
        case visibilityFailed
        case inviteGone
        case inviteLimit
        case personUnavailable
        case teamFull
        case codeWrong
        case teamGone
        case tryAgain
        /// The answer did not come in time; the same request is sent again on 重试.
        case unsure
        case blocked
        case reported
        case safetyFailed
        /// A read failed while the channel was already showing: what is shown stays, with this line, until a good read.
        case offline
    }

    @Published public private(set) var available = false { didSet { syncLobbyGuest() } }
    /// The last read of `playTogether`: `unknown` is read again when the game opens and 30 s later; a real off is not.
    @Published public private(set) var playSwitch: L19CitySwitch = .unknown
    @Published public private(set) var team: L19CityTeam? {
        didSet {
            // Another team starts clean on the channel page: no phrase request or line of the last one carries over.
            if oldValue?.teamID != team?.teamID { L19CityLobbyModel.shared.follow(teamID: team?.teamID) }
        }
    }
    @Published public private(set) var people: [L19CityPerson] = []
    /// Invites somebody sent to this player, newest first, as the server sends them.
    @Published public private(set) var invites: [L19CityInvite] = []
    @Published public private(set) var phase: Phase = .loading
    /// The server's `asked`; true until an answer says otherwise.
    @Published public private(set) var asked = true
    @Published public private(set) var visible = false { didSet { syncLobbyGuest() } }
    /// Other people in this game now, as the server counted them; nil when it did not say.
    @Published public private(set) var count: Int? { didSet { syncLobbyGuest() } }
    /// Invites this player sent in this visit, by `personRef`. Memory only. A `SENT` the server knows of without an id
    /// here (the app was restarted) is not in it: that row shows waiting without 撤回, and no id is guessed.
    @Published public private(set) var sent: [String: L19CitySentInvite] = [:]
    /// People whose send answered `RECEIVED`: their open invite to this player, by `personRef`, so the row offers accept.
    @Published public private(set) var incoming: [String: L19CityInvite] = [:]
    /// `ALREADY_IN_TEAM` on accept and the player's team did not change: the view asks "leave first" for this invite.
    @Published public private(set) var leaveFirst: L19CityInvite?
    @Published public private(set) var slots: [String: Int] = [:]
    @Published public private(set) var notice: Notice?
    /// An invite that just came in, for the pill over the three screens (C4).
    @Published public private(set) var arriving: L19CityInvite?
    /// A create, join, leave, accept or invite is on its way.
    @Published public private(set) var busy = false
    /// Counters the views use as haptic triggers: a light tap on send / invite, success on "in the team".
    @Published public private(set) var tapped = 0
    @Published public private(set) var joined = 0
    /// A create whose answer did not come: 重试 sends the same request id.
    @Published public private(set) var createPending = false
    /// 拉黑 and 举报 for people in the list. A 404 from either route hides both entries until the next sign-in.
    @Published public private(set) var safetyAvailable = true

    private var data: (any L19CityPlayData)?
    private var flagOn = false
    private var scope: L19CityScope?
    /// The scope the list on screen was read with; block and report use it, also after the switch went off or presence
    /// ended.
    private var listScope: L19CityScope?
    private(set) var onScreen = false { didSet { syncLobbyGuest() } }
    /// What the channel page's guest last showed (number, visibility); nil: no guest is set.
    var lobbyGuestShown: L19CityLobbyRules.GuestKey?
    /// The one re-read of the switch 30 s after the game opened.
    private var switchRetry: Task<Void, Never>?
    private var switchReading = false
    private var appActive = true
    private var poll: Task<Void, Never>?
    /// Bumped on every connect and close, so an answer for an earlier visit is dropped.
    private var generation = 0
    /// The player's answer or switch, to send in the very next presence call only.
    private var visibleToSend: Bool?
    private var createRequest: UUID?
    private var inviteRequests: [String: UUID] = [:]
    /// One presence call is out; another one asked for meanwhile is sent right after it (`read`).
    private var presenceInFlight = false
    private var presenceAgain = false
    /// Bumped on every switch change, so an answer to an older call never puts the switch back.
    private var visibleEpoch = 0
    /// This player is leaving on their own: the team going away then needs no line.
    private var leaving = false
    /// Invite ids the pill already showed, so it shows each once.
    private var announced: Set<String> = []
    /// People this player blocked in this visit: hidden at once, before the next presence answer leaves them out.
    private var blockedRefs: Set<String> = []

    init() {}

    #if DEBUG
    /// Previews and tests: a channel with its own data, not the shared one.
    public static func preview(_ data: any L19CityPlayData) -> L19CityPlay {
        let play = L19CityPlay()
        play.connect(data)
        return play
    }
    #endif

    // MARK: - Set up by the app

    /// The app's live client after sign-in, or nil on sign-out (then everything is forgotten). Reads the switch once.
    public func connect(_ data: (any L19CityPlayData)?) {
        generation += 1
        poll?.cancel()
        poll = nil
        self.data = data
        flagOn = false
        forget()
        available = false
        playSwitch = .unknown
        switchReading = false
        switchRetry?.cancel()
        switchRetry = nil
        guard data != nil else { return }
        startSwitchRead()
    }

    /// Starts one read of the switch at once, unless one is out.
    private func startSwitchRead() {
        guard data != nil, !switchReading else { return }
        switchReading = true
        Task { await self.readSwitchNow() }
    }

    /// One read of `playTogether`. A read that fails keeps the channel hidden but says `unknown`, so it is read again.
    func readSwitch() async {
        guard data != nil, !switchReading else { return }
        switchReading = true
        await readSwitchNow()
    }

    private func readSwitchNow() async {
        guard let data else {
            switchReading = false
            return
        }
        let stamp = generation
        let state = await data.l19PlayTogether()
        guard generation == stamp else { return }
        switchReading = false
        playSwitch = state
        let on = state == .on
        flagOn = on
        available = on
        if on, onScreen {
            await readTeam()
            await read()
        }
    }

    /// The tap of an action that has no call here (a phrase of the team): the same counter as the other taps.
    func countTap() {
        tapped += 1
    }

    /// For lane city-messages: connects the registered live client (or, in DEBUG builds without one, the sample) so that
    /// `available` can turn true before the channel button is in the bar.
    public func prepare() {
        resolveData()
    }

    /// The app's live client, or in DEBUG builds without one the sample.
    func resolveData() {
        guard data == nil else { return }
        if let live = CheinData.resolve((any L19CityPlayData).self) {
            connect(live)
            return
        }
        #if DEBUG
        if CheinData.samplesAllowed { connect(L19CityPlaySample()) }
        #endif
    }

    private func forget() {
        team = nil
        people = []
        invites = []
        sent = [:]
        incoming = [:]
        leaveFirst = nil
        listScope = nil
        slots = [:]
        count = nil
        notice = nil
        arriving = nil
        asked = true
        visible = false
        phase = .loading
        busy = false
        createPending = false
        visibleToSend = nil
        createRequest = nil
        inviteRequests = [:]
        announced = []
        safetyAvailable = true
        blockedRefs = []
        presenceInFlight = false
        presenceAgain = false
    }

    /// A route answered 404 or `CREW_OFF`: hide everything until the next sign-in.
    private func switchOff() {
        poll?.cancel()
        poll = nil
        flagOn = false
        forget()
        available = false
        playSwitch = .off
    }

    // MARK: - The game on screen

    /// The game opened (`L19CityCorner` appeared over it). Starts reading who is here.
    public func gameOpened(pageID: String, city: String? = nil) {
        resolveData()
        scope = L19CityScope(city: city ?? data?.l19CityCode())
        onScreen = true
        if L19CityLobbyRules.plansSwitchRetry(playSwitch) {
            // A read that is already out is not doubled; the retry is planned anyway, in case that read fails.
            startSwitchRead()
            let stamp = generation
            switchRetry?.cancel()
            switchRetry = Task { [weak self] in
                try? await Task.sleep(nanoseconds: UInt64(L19CityLobbyRules.switchRetrySeconds) * 1_000_000_000)
                guard !Task.isCancelled, let self, self.generation == stamp, self.onScreen,
                      L19CityLobbyRules.rereadsSwitch(self.playSwitch, reading: self.switchReading) else { return }
                await self.readSwitch()
            }
        }
        guard available else { return }
        Task { await self.readTeam() }
        Task { await self.read() }
    }

    /// The game closed: stop reading and tell the server this player left the game.
    public func gameClosed() {
        onScreen = false
        poll?.cancel()
        poll = nil
        switchRetry?.cancel()
        switchRetry = nil
        arriving = nil
        guard let data, let scope, flagOn else { return }
        Task { await data.l19PresenceLeave(scope: scope) }
    }

    /// The app went to the background or came back. Polling stops in the background.
    public func setAppActive(_ active: Bool) {
        guard active != appActive else { return }
        appActive = active
        if active {
            if onScreen, available { Task { await self.read() } }
        } else {
            poll?.cancel()
            poll = nil
        }
    }

    public var polling: Bool { poll != nil }

    /// C1 shows when the channel opens.
    public var needsAsk: Bool {
        phase == .ready && L19CityPlayRules.asks(serverAsked: asked, answerPending: visibleToSend != nil)
    }

    /// 重试 on the error, offline and signed-out states.
    public func retry() {
        resolveData()
        phase = .loading
        Task {
            if !self.flagOn, self.data != nil {
                await self.readSwitch()
                // On screen, the read of the switch already read the team and who is here.
                guard self.flagOn, !self.onScreen else { return }
            }
            await self.readTeam()
            await self.read()
        }
    }

    private func schedule(after seconds: Int) {
        poll?.cancel()
        poll = nil
        guard L19CityPlayRules.polls(onScreen: onScreen, appActive: appActive, available: available) else { return }
        let stamp = generation
        poll = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(max(seconds, L19CityPlayRules.minimumPoll)) * 1_000_000_000)
            guard !Task.isCancelled, let self, self.generation == stamp else { return }
            await self.read()
        }
    }

    /// One presence call. Carries `visible` only right after the player answered or moved the switch.
    /// One presence call at a time, so the server never sees two switch changes in the wrong order: a call asked for while
    /// one is out is folded into a follow-up that carries the newest choice. The last choice wins.
    func read() async {
        guard let data, let scope, available else { return }
        guard !presenceInFlight else {
            presenceAgain = true
            return
        }
        presenceInFlight = true
        let stamp = generation
        let sending = visibleToSend
        let epoch = visibleEpoch
        let answer = await data.l19Presence(scope: scope, visible: sending)
        // An answer from before a reset (sign-out, another account) must not clear the flag of a call made since.
        guard generation == stamp else { return }
        presenceInFlight = false
        // The player moved the switch again while this call was out: its answer is older than the choice on screen.
        let superseded = epoch != visibleEpoch
        if presenceAgain || (superseded && visibleToSend != nil) {
            presenceAgain = false
            if case .success(let presence) = answer { apply(presence, keepVisible: true) }
            await read()
            return
        }
        guard onScreen || sending != nil else { return }
        switch answer {
        case .success(let presence):
            listScope = scope
            if visibleToSend == sending { visibleToSend = nil }
            apply(presence, keepVisible: superseded)
            phase = .ready
            if notice == .offline { notice = nil }
            // In a team, the team is read in the same rhythm: a seat fills, or the leader ended it.
            if team != nil {
                await readTeam()
                guard generation == stamp else { return }
            }
            schedule(after: presence.nextInSeconds)
        case .failure(let failure):
            if let sending, visibleToSend == sending {
                // The switch goes back and says so; the next call does not send the change again.
                visibleToSend = nil
                visible = !sending
                notice = .visibilityFailed
            }
            fail(failure)
            if available, phase != .signedOut { schedule(after: L19CityPlayRules.fallbackPoll) }
        }
    }

    /// Only this game's invites: the lists hold "my open invites, any game".
    static func ofGame(_ invites: [L19CityInvite], _ game: String?, now: Date = Date()) -> [L19CityInvite] {
        invites.filter { $0.expiresAt > now && $0.gameID == game }
    }

    private func apply(_ presence: L19CityPresence, keepVisible: Bool = false) {
        if !keepVisible { asked = presence.asked }
        if visibleToSend == nil, !keepVisible { visible = presence.visible }
        people = presence.people.filter { !blockedRefs.contains($0.personRef) }
        count = presence.count
        slots = L19CityPlayRules.slots(previous: slots, people: people)
        let now = Date()
        invites = Self.ofGame(presence.invites, scope?.id, now: now)
        incoming = incoming.filter { pair in invites.contains { $0.inviteID == pair.value.inviteID } }
        // The server sends the newest first.
        if let newest = invites.first(where: { !announced.contains($0.inviteID) }) {
            announced.formUnion(invites.map(\.inviteID))
            arriving = newest
        }
        if let arriving, !invites.contains(arriving) { self.arriving = nil }
    }

    private func fail(_ failure: L19CityPlayFailure) {
        switch failure {
        case .off:
            switchOff()
        case .signedOut:
            phase = .signedOut
            people = []
            invites = []
            team = nil
        case .offline, .timeout:
            // Only the first read shows the offline page; later, what is shown stays with one line.
            if phase == .ready { notice = .offline } else { phase = .offline }
        default:
            if phase != .ready { phase = .failed }
        }
    }

    // MARK: - Visibility (C1, the switch of C2)

    /// The answer to C1 (both answers are sent, so it is not asked again), or the switch. Off takes effect at once on screen.
    public func setVisible(_ on: Bool) {
        guard available else { return }
        visible = on
        asked = true
        notice = nil
        visibleToSend = on
        visibleEpoch += 1
        Task { await self.read() }
    }

    // MARK: - Team (C3, C5)

    func readTeam() async {
        guard let data, available else { return }
        let stamp = generation
        let had = team
        let answer = await data.l19CrewStatus(teamID: 0)
        guard generation == stamp else { return }
        switch answer {
        case .success(let read):
            team = read
            if read == nil, had != nil { teamEnded() }
        case .failure(.gone):
            team = nil
            if had != nil { teamEnded() }
        case .failure(let failure):
            fail(failure)
        }
    }

    /// The team is gone without this player leaving (the leader ended it, or its time ran out): back to "who is here"
    /// with one fixed line. When the player left on their own, `team` is already nil before the read, so no line.
    private func teamEnded() {
        createRequest = nil
        createPending = false
        guard !leaving else { return }
        notice = .teamGone
    }

    /// 创建队伍: only when the player taps it. After a timeout the state is read first; 重试 sends the same request id.
    public func createTeam() {
        guard let data, available, !busy else { return }
        let request = createRequest ?? UUID()
        createRequest = request
        busy = true
        notice = nil
        tapped += 1
        let stamp = generation
        Task {
            let answer = await data.l19CrewCreate(requestID: request)
            guard self.generation == stamp else { return }
            switch answer {
            case .success(let made):
                self.adopt(made)
                self.createRequest = nil
                self.createPending = false
            case .failure(.timeout), .failure(.offline):
                await self.readTeam()
                if self.team != nil {
                    self.createRequest = nil
                    self.createPending = false
                } else {
                    self.createPending = true
                    self.notice = .unsure
                }
            case .failure(.alreadyInTeam), .failure(.changed):
                self.createRequest = nil
                self.createPending = false
                await self.readTeam()
            case .failure(let failure):
                self.createRequest = nil
                self.createPending = false
                self.fail(failure)
                if self.available, self.phase == .ready { self.notice = .tryAgain }
            }
            self.busy = false
        }
    }

    /// 我有邀请码. `input` is normalised first; a code that cannot be one is not sent.
    @discardableResult
    public func join(code input: String) -> Bool {
        guard let code = L19CityPlayDecode.normalizedCode(input) else {
            notice = .codeWrong
            return false
        }
        guard let data, available, !busy else { return false }
        busy = true
        notice = nil
        tapped += 1
        let stamp = generation
        Task {
            let answer = await data.l19CrewJoin(code: code)
            guard self.generation == stamp else { return }
            switch answer {
            case .success(let joined): self.adopt(joined)
            case .failure(.gone), .failure(.badRequest): self.notice = .codeWrong
            case .failure(.full): self.notice = .teamFull
            case .failure(.alreadyInTeam), .failure(.changed):
                await self.readTeam()
            case .failure(.timeout), .failure(.offline):
                // Read first; when there is no team yet, say that it is not confirmed instead of showing nothing.
                await self.readTeam()
                guard self.generation == stamp else { return }
                if self.team == nil { self.notice = .unsure }
            case .failure(let failure):
                self.fail(failure)
                if self.available { self.notice = .tryAgain }
            }
            self.busy = false
        }
        return true
    }

    /// 离开队伍 (after the question). When the leader leaves, the team ends.
    public func leaveTeam() {
        guard let data, available, !busy, let team else { return }
        busy = true
        notice = nil
        let stamp = generation
        Task {
            self.leaving = true
            defer { self.leaving = false }
            let answer = await data.l19CrewLeave(teamID: team.teamID)
            guard self.generation == stamp else { return }
            switch answer {
            case .success(true), .failure(.gone):
                self.team = nil
            case .success, .failure(.changed), .failure(.timeout):
                await self.readTeam()
            case .failure(let failure):
                self.fail(failure)
                if self.available { self.notice = .tryAgain }
            }
            self.busy = false
            await self.read()
        }
    }

    private func adopt(_ team: L19CityTeam) {
        let wasIn = self.team != nil
        self.team = team
        if !wasIn { joined += 1 }
    }

    /// The team ran out of time: it is gone on screen at once, and the server is asked again.
    public func teamTimeUp() {
        guard let team, team.ended() else { return }
        self.team = nil
        notice = .teamGone
        Task { await self.readTeam() }
    }

    // MARK: - Invites (C2, C4, C5)

    /// 邀请一起玩, one person at a time. After a timeout or no network the same request id is sent once more (the server
    /// answers with the same invite); without an answer again, 还没确认 and the id is kept for the player's own 重试.
    public func invite(_ person: L19CityPerson) {
        guard let data, let scope, available, !busy, person.invite == .canInvite || sent[person.personRef]?.state == .expired else { return }
        let request = inviteRequests[person.personRef] ?? UUID()
        inviteRequests[person.personRef] = request
        busy = true
        notice = nil
        tapped += 1
        let stamp = generation
        Task {
            var answer = await data.l19InviteSend(requestID: request, scope: scope, personRef: person.personRef)
            guard self.generation == stamp else { return }
            if case .failure(let first) = answer, first == .timeout || first == .offline {
                answer = await data.l19InviteSend(requestID: request, scope: scope, personRef: person.personRef)
                guard self.generation == stamp else { return }
            }
            switch answer {
            case .success(let invite) where invite.state == .received:
                // They already invited this player: nothing was sent. Show their invite on this row; the player taps.
                self.inviteRequests[person.personRef] = nil
                await self.takeReceived(invite.inviteID, from: person, stamp: stamp)
            case .success(let invite):
                self.sent[person.personRef] = invite
                self.inviteRequests[person.personRef] = nil
            case .failure(.timeout), .failure(.offline):
                self.notice = .unsure
            case .failure(.limit):
                self.inviteRequests[person.personRef] = nil
                self.notice = .inviteLimit
            case .failure(.personUnavailable), .failure(.gone):
                self.inviteRequests[person.personRef] = nil
                self.notice = .personUnavailable
            case .failure(.full):
                self.inviteRequests[person.personRef] = nil
                self.notice = .teamFull
            case .failure(.alreadyInTeam), .failure(.changed):
                self.inviteRequests[person.personRef] = nil
                await self.readTeam()
                await self.read()
            case .failure(let failure):
                self.inviteRequests[person.personRef] = nil
                self.fail(failure)
                if self.available { self.notice = .tryAgain }
            }
            self.busy = false
        }
    }

    /// A send answered `RECEIVED` with `inviteID`: read the open invites and put that one on the person's row. Never
    /// accepted by itself.
    private func takeReceived(_ inviteID: String, from person: L19CityPerson, stamp: Int) async {
        guard let data else { return }
        let lists = await data.l19Invites()
        guard generation == stamp else { return }
        guard case .success(let lists) = lists,
              let invite = Self.ofGame(lists.received, scope?.id).first(where: { $0.inviteID == inviteID }) else {
            // Not readable now (or it ran out meanwhile): the next presence read shows it if it is still open.
            await read()
            return
        }
        if !invites.contains(where: { $0.inviteID == invite.inviteID }) { invites.insert(invite, at: 0) }
        announced.insert(invite.inviteID)
        incoming[person.personRef] = invite
    }

    /// The open invite this person sent to this player, when a send found it (`RECEIVED`).
    public func received(from person: L19CityPerson) -> L19CityInvite? {
        incoming[person.personRef]
    }

    /// 撤回.
    public func cancelInvite(to person: L19CityPerson) {
        guard let data, available, let invite = sent[person.personRef] else { return }
        notice = nil
        let stamp = generation
        Task {
            let answer = await data.l19InviteCancel(inviteID: invite.inviteID)
            guard self.generation == stamp else { return }
            switch answer {
            case .success(.accepted):
                // They were faster: read the team and the list again.
                self.sent[person.personRef] = nil
                await self.readTeam()
                await self.read()
            case .success, .failure(.gone):
                self.sent[person.personRef] = nil
            case .failure(let failure):
                self.fail(failure)
                if self.available { self.notice = .tryAgain }
            }
        }
    }

    /// ✓. When the player is in another team, the view asks once first and passes `leavingCurrent`.
    public func accept(_ invite: L19CityInvite, leavingCurrent: Bool = false) {
        guard let data, available, !busy else { return }
        busy = true
        notice = nil
        tapped += 1
        if arriving == invite { arriving = nil }
        let stamp = generation
        Task {
            if leavingCurrent, let team = self.team {
                // Leave only for an invite that is still open: by its time, then by a fresh list. Otherwise the player
                // would lose both, and a leader would end the team for everyone.
                var open = invite.expiresAt > Date()
                if open {
                    let lists = await data.l19Invites()
                    guard self.generation == stamp else { return }
                    switch lists {
                    case .success(let lists):
                        open = lists.received.contains { $0.inviteID == invite.inviteID }
                    case .failure(let failure):
                        self.fail(failure)
                        if self.available { self.notice = .tryAgain }
                        self.busy = false
                        return
                    }
                }
                guard open else {
                    self.invites.removeAll { $0.inviteID == invite.inviteID }
                    self.notice = .inviteGone
                    self.busy = false
                    return
                }
                self.leaving = true
                let left = await data.l19CrewLeave(teamID: team.teamID)
                self.leaving = false
                // The account may have changed while the leave was out: then nothing more is sent.
                guard self.generation == stamp else { return }
                if case .failure(let failure) = left, failure != .gone {
                    self.fail(failure)
                    if self.available { self.notice = .tryAgain }
                    self.busy = false
                    return
                }
                self.team = nil
            }
            let teamBefore = self.team?.teamID
            let answer = await data.l19InviteAccept(inviteID: invite.inviteID)
            guard self.generation == stamp else { return }
            switch answer {
            case .success(let team):
                self.forgetInvite(invite)
                self.adopt(team)
            case .failure(.gone):
                self.forgetInvite(invite)
                self.notice = .inviteGone
            case .failure(.full):
                self.forgetInvite(invite)
                self.notice = .teamFull
            case .failure(.alreadyInTeam):
                // Read the team; when it did not change, ask "leave first" (the view's existing question).
                await self.readTeam()
                guard self.generation == stamp else { return }
                if let now = self.team, now.teamID == teamBefore || teamBefore == nil { self.leaveFirst = invite }
            case .failure(.changed):
                await self.readTeam()
            case .failure(.timeout), .failure(.offline):
                // Read first; with no team yet, say it is not confirmed instead of showing nothing.
                await self.readTeam()
                guard self.generation == stamp else { return }
                if self.team == nil { self.notice = .unsure }
            case .failure(let failure):
                self.fail(failure)
                if self.available { self.notice = .tryAgain }
            }
            self.busy = false
        }
    }

    private func forgetInvite(_ invite: L19CityInvite) {
        invites.removeAll { $0.inviteID == invite.inviteID }
        incoming = incoming.filter { $0.value.inviteID != invite.inviteID }
    }

    /// The view showed the "leave first" question for `leaveFirst`.
    public func leaveFirstShown() {
        leaveFirst = nil
    }

    /// ✕. Gone from the screen at once. The answer `{state}` shows nothing.
    public func decline(_ invite: L19CityInvite) {
        guard let data, available else { return }
        forgetInvite(invite)
        if arriving == invite { arriving = nil }
        tapped += 1
        Task { _ = await data.l19InviteDecline(inviteID: invite.inviteID) }
    }

    /// The pill's 8 seconds are over: it lives on as the number on the button and the first row of the channel.
    public func noticeShown() {
        arriving = nil
    }

    public func clearNotice() {
        notice = nil
    }

    // MARK: - Block and report (long press on a person, or the person's ⋯)

    /// 拉黑: the person is gone from this screen at once; both sides stop seeing each other (server rule).
    public func block(_ person: L19CityPerson) {
        // Not tied to `available`: blocking works also when the switch just went off or presence ended.
        guard let data, safetyAvailable, let scope = listScope ?? scope else { return }
        notice = nil
        let stamp = generation
        Task {
            let answer = await data.l19PersonBlock(personRef: person.personRef, scope: scope)
            guard self.generation == stamp else { return }
            switch answer {
            case .success:
                self.blockedRefs.insert(person.personRef)
                self.people.removeAll { $0.personRef == person.personRef }
                self.slots[person.personRef] = nil
                self.sent[person.personRef] = nil
                self.notice = .blocked
            case .failure(.off):
                // The entries go; the tap still says once that it was not done.
                self.safetyAvailable = false
                self.notice = .safetyFailed
            case .failure(.signedOut):
                self.fail(.signedOut)
            case .failure:
                self.notice = .safetyFailed
            }
        }
    }

    /// 举报 with one of the fixed reasons (`CheinReportReason` code) and an optional note.
    public func report(_ person: L19CityPerson, reason: String, note: String? = nil) {
        guard let data, safetyAvailable, let scope = listScope ?? scope else { return }
        notice = nil
        let trimmed = note?.trimmingCharacters(in: .whitespacesAndNewlines)
        let stamp = generation
        Task {
            let answer = await data.l19PersonReport(personRef: person.personRef, scope: scope, reason: reason,
                                                    note: (trimmed?.isEmpty ?? true) ? nil : trimmed)
            guard self.generation == stamp else { return }
            switch answer {
            case .success: self.notice = .reported
            case .failure(.off):
                self.safetyAvailable = false
                self.notice = .safetyFailed
            case .failure(.signedOut): self.fail(.signedOut)
            case .failure: self.notice = .safetyFailed
            }
        }
    }
}
