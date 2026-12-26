import Foundation
import Observation
import CheinRoute
import L05Journey

/// batch 28: live data for the native journey-seats (`L05JourneySeatsData`, 开局大厅). A thin adapter around the older
/// `PlayerJourneySeatsModel` (`App/PlayerJourneyReadBindings.swift`): the same reads (seats, then the topic head,
/// choices and own profile), the same writes (`seatInvite`, `seatCancel`, `seatTransferPhone`) with the request ids
/// Core keeps, in the same order and behind the same guards (`AuthRequestBuilder.isValidToken`,
/// `JourneySeatsSessionGate`). No new call, no Core change.
///
/// The seat link an invitation answer carries stays in the model; the page's share sheet reads it once
/// (`l05InviteLink`). Name and phone of a companion go only into `l05Transfer`; nothing here keeps or logs them.
@MainActor @Observable final class L05JourneySeatsLive: L05JourneySeatsData {
    @ObservationIgnored private weak var session: AppSession?
    /// One source per session: its request store remembers an invitation or hand-over whose answer is still
    /// unknown, so the next tap asks again with the same request id instead of sending a new one.
    @ObservationIgnored private var source: JourneyLoopSource?
    /// The account whose requests `source` remembers; another account gets a source of its own.
    @ObservationIgnored private var sourceAccount: Int?
    /// The account the page was opened for; `NativeSessionLinkIntake` updates it (`accountChanged`).
    private(set) var l05SeatsAccount: String?

    init(session: AppSession) {
        self.session = session
        sourceAccount = session.account?.id
        l05SeatsAccount = L05JourneyInviteLive.owner(session)
    }

    private func journeySource() -> JourneyLoopSource? {
        if let source { return source }
        let made = session?.composition.playerJourneySource()
        source = made
        return made
    }

    /// The same person back after an expired sign-in keeps the requests whose answer is unknown; another account never
    /// sends or sees them (a hand-over's key holds a companion's name and phone).
    private func keepRequests(for account: Int?) {
        guard let account else { return }
        if let last = sourceAccount, last != account { source = nil }
        sourceAccount = account
    }

    /// The lobby can open in this build (a journey source exists), as the old order detail's `journeySeats != nil`.
    var opens: Bool { session != nil && journeySource() != nil }

    func l05Lobby(registrationID: String) -> (any L05SeatsLobby)? {
        guard l05SeatsPlainID(registrationID), let session, let source = journeySource() else { return nil }
        // Exactly what `fillingPlayerJourneyReads` builds for the old screen.
        let model = PlayerJourneySeatsModel(registrationID: registrationID, source: source, token: { [weak session] in session?.token },
                                            onSignInExpired: { [weak session] credential in
            // The app's own expiry, as journey-landing does it: the page shows 登录后进入开局大厅.
            guard let session else { return }
            session.expireIfMatching(error: APIError.unauthorized, stamp: session.sessionRevision, credential: credential)
        })
        return L05SeatsLobbyLive(model: model)
    }

    /// `NativeSessionLinkIntake`: the native lobby for a seats link, with the registration as plain digits; nil keeps
    /// the old screen (no provider, no journey source, or an id the link rules would not take).
    static func request(for link: MiniProgramPageLink) -> CheinOpenRequest? {
        guard link.page == "subpackageJourney/pages/seats/index",
              let id = link.query["registrationId"], l05SeatsPlainID(id),
              let seats = CheinData.resolve(L05JourneySeatsData.self) as? L05JourneySeatsLive,
              seats.journeySource() != nil else { return nil }
        return CheinOpenRequest(page: "journey-seats", params: ["registrationId": id])
    }

    /// `NativeSessionLinkIntake`, when the account id changes: the open page closes its hand-over form and reads again.
    static func accountChanged(_ session: AppSession) {
        guard let seats = CheinData.resolve(L05JourneySeatsData.self) as? L05JourneySeatsLive else { return }
        // First: the open page makes its new lobby as soon as the account below changes.
        seats.keepRequests(for: session.account?.id)
        seats.l05SeatsAccount = L05JourneyInviteLive.owner(session)
    }
}

@MainActor enum L05JourneySeatsLiveRegistration {
    static func register(_ session: AppSession) {
        CheinData.register(L05JourneySeatsData.self, L05JourneySeatsLive(session: session))
    }
}

/// One opened lobby: the older model, read as the native page's values. `l05Live` reads `model.phase` and
/// `model.writing` (`@Observable`), so the page redraws whenever the model changes.
@MainActor final class L05SeatsLobbyLive: L05SeatsLobby {
    private let model: PlayerJourneySeatsModel
    /// The seat whose hand-over got no clear answer. A read since then may show it as given away: 查询结果 must still
    /// ask the server, not answer 转赠失败 by itself.
    private var unclearSeat: Int?

    init(model: PlayerJourneySeatsModel) {
        self.model = model
    }

    var l05Live: L05SeatsLive { L05SeatsMapping.live(model.phase, writing: model.writing) }

    var l05SignInShown: Bool { PlayerJourneySignInBridge.shared.presented }

    var l05InviteLink: String? { model.phase.l05Content?.inviteShareURL?.absoluteString }

    var l05PlayPage: String? { model.facts.flatMap(L05SeatsMapping.playPage) }

    func l05Load() { model.load() }

    func l05Refresh() async { await model.refresh() }

    var l05Reads: Int { model.reads }

    func l05ReloadOnShow() { model.reloadOnShow() }

    /// Only while the buyer can invite, and never while a write is on its way (the model guards it too).
    func l05Invite() {
        guard !model.writing, let content = model.phase.l05Content, content.canInvite else { return }
        model.requestInvite()
    }

    func l05InviteShared() { model.inviteShared() }

    func l05Cancel(_ invitationID: String) {
        guard !model.writing, let content = model.phase.l05Content,
              content.invited.contains(where: { $0.invitationID == invitationID && $0.canCancel }) else { return }
        model.cancelInvitation(invitationID)
    }

    func l05Transfer(seat: Int, name: String, phone: String) async -> L05SeatTransferResult {
        guard let transfer = model.transferSeat,
              unclearSeat == seat || model.phase.l05Content?.transferable.contains(seat) == true else { return .failed(nil) }
        switch await transfer(seat, name, phone) {
        case .sent:
            unclearSeat = nil
            return .sent
        case .unconfirmed:
            unclearSeat = seat
            return .unconfirmed
        case .failed(let message):
            unclearSeat = nil
            return .failed(message)
        }
    }

    func l05SignIn() {
        PlayerJourneySignInBridge.shared.request(reason: appLocalized("mp.seats.auth", locale: L05AppSentence.locale))
    }
}

/// The old model's phase → the native page's values. Pure, so it is read the same way every time.
enum L05SeatsMapping {
    static func live(_ phase: JourneySeatsPhase, writing: Bool) -> L05SeatsLive {
        switch phase {
        case .loading: return .loading
        case .missing: return .missing
        case .auth: return .signedOut
        case .denied(let message): return .denied(message?.trimmingCharacters(in: .whitespacesAndNewlines).l05SeatsText)
        case .failed: return .failed
        case .ready(let content): return .ready(ready(content, writing: writing))
        }
    }

    static func ready(_ content: JourneySeatsContent, writing: Bool) -> L05SeatsContent {
        let answer = content.actionError?.trimmingCharacters(in: .whitespacesAndNewlines).l05SeatsText
        let unclear = answer.map { L05AppSentence.matches($0) { appLocalized("mp.seats.unconfirmed", locale: $0) } }
        let unconfirmed = unclear == true
        // 邀请失败 and 撤销失败 are the model's own; any other line is the server's.
        let error = answer.map { L05AppSentence.shown($0, keys: ["mp.seats.invite.failed", "mp.seats.cancel.failed"]) }
        let cover = content.headCoverURL.flatMap { URL(string: $0) }.flatMap { $0.scheme?.lowercased() == "https" ? $0.absoluteString : nil }
        let avatar = content.me?.avatarURL.flatMap { $0.scheme?.lowercased() == "https" ? $0.absoluteString : nil }
        let name = content.me?.name.trimmingCharacters(in: .whitespacesAndNewlines).l05SeatsText
        return L05SeatsContent(
            title: content.headName?.trimmingCharacters(in: .whitespacesAndNewlines).l05SeatsText,
            cover: cover,
            meName: name,
            showsParty: content.showsParty,
            occupied: content.occupied,
            seatCount: content.seatCount,
            circles: content.circles.map { circle in
                L05SeatCircle(no: circle.no, kind: kind(circle.kind),
                              avatar: circle.kind == .me ? avatar : nil,
                              initial: circle.kind == .me ? circle.initial?.l05SeatsText : nil,
                              tappable: circle.tappable)
            },
            canInvite: content.canInvite,
            openCount: content.openCount,
            invited: content.invited.map { row in
                L05SeatInvited(id: row.invitationID, no: row.no, kind: kind(row.kind), expires: row.expiresText,
                               canCancel: row.canCancel, who: row.who)
            },
            modes: content.multi ? content.tiles.map(L05InviteLandingMapping.mode) : [],
            transferable: content.transferable,
            actionError: unconfirmed ? nil : error,
            unconfirmed: unconfirmed,
            writing: writing,
            hasInviteLink: content.inviteShareURL != nil,
            canGoToStart: content.canGoToStart
        )
    }

    static func kind(_ kind: JourneySeatKind) -> L05SeatKind {
        switch kind {
        case .me: .me
        case .verified: .verified
        case .reserved: .reserved
        case .open: .open
        case .expired: .expired
        case .invited: .invited
        case .claimed: .claimed
        }
    }

    /// The old screen's play route (`PlayerJourneyProjection.playRoute`) as the native play page: the topic, and the
    /// activity for an activity ticket (owner type 2). Plain ids only; nil without a topic.
    static func playPage(_ facts: PlayerJourneyProjection.SeatsFacts) -> String? {
        guard let topic = facts.topicID, l05SeatsPlainID(topic) else { return nil }
        var query: [String] = []
        if facts.ownerType == 2, let activity = facts.ownerID, l05SeatsPlainID(activity) {
            query.append("activityId=" + activity)
        }
        // As the mini-program's lobby: the play keeps its ticket, so its finish page can show 同行席位.
        if let registration = facts.registrationID, l05SeatsPlainID(registration) {
            query.append("registrationId=" + registration)
        }
        query.append("topicId=" + topic)
        return "play-session?" + query.joined(separator: "&")
    }
}

private extension String {
    /// Nil for an empty text (a value the server did not send is left out).
    var l05SeatsText: String? { isEmpty ? nil : self }
}

private extension JourneySeatsPhase {
    var l05Content: JourneySeatsContent? {
        if case .ready(let value) = self { return value }
        return nil
    }
}

/// Canonical positive digits (the play page and the link rules take nothing else).
private func l05SeatsPlainID(_ raw: String) -> Bool {
    guard (1...18).contains(raw.utf8.count), raw.utf8.allSatisfy({ (48...57).contains($0) }),
          let value = Int(raw), value > 0, String(value) == raw else { return false }
    return true
}
