import CheinDesign
import CheinRoute
import Foundation
import SwiftUI

// City Orienteering on the channel page (design/ui1-1222 channel-lobby/city-lobby.js): the game's groups hang into the
// approved page as one more server. This file holds the pure rules, which sheet is open, the team's four phrases and the
// guest the game hands to the page. Nothing about teams, people or codes is stored or logged.

/// Pure rules of the game's part of the channel page. Tested in L19GamesTests/CityLobbyTests.
public enum L19CityLobbyRules {
    /// 在玩 shows at most this many people; 全部 opens the rest.
    public static let rowsShown = 5
    /// A switch that could not be read is read again this long after the game opened (once).
    public static let switchRetrySeconds = 30
    /// A phrase button stays disabled this long after a send.
    public static let phraseCooldown: Double = 1.6

    // MARK: Guest

    /// What the guest shows: the number of 在玩 and the visibility (隐身 / 公开显示 in the menu).
    public struct GuestKey: Equatable, Sendable {
        public let playing: Int?
        public let visible: Bool
    }

    public enum GuestAction: Equatable, Sendable {
        case set(GuestKey)
        case remove
        case keep
    }

    /// The guest is there only while the game is open and the channel is available; it is set again when what it shows
    /// changes, and never while the game is closed.
    public static func guestAction(open: Bool, available: Bool, key: GuestKey, shown: GuestKey?) -> GuestAction {
        guard open, available else { return shown == nil ? .keep : .remove }
        return shown == key ? .keep : .set(key)
    }

    /// 在玩 counts the player too: the server's `count` is the others. Nil when the server did not say.
    public static func playing(count: Int?) -> Int? {
        count.map { $0 + 1 }
    }

    // MARK: Switch

    /// Only a read that failed is read again (when the game opens, and once 30 s later); a real off is not.
    public static func rereadsSwitch(_ state: L19CitySwitch, reading: Bool) -> Bool {
        state == .unknown && !reading
    }

    /// The 30 s retry is planned whenever the switch is unknown when the game opens, also while a read is out: that
    /// read may fail too.
    public static func plansSwitchRetry(_ state: L19CitySwitch) -> Bool {
        state == .unknown
    }

    // MARK: Groups

    public enum Group: Hashable, Sendable {
        case invite
        case team
        case playing
        /// 暂无其他玩家 with 邀请好友.
        case nobody
        /// Quiet rows while the first read is out.
        case loading
        case signedOut
        case offline
        case failed
    }

    /// The groups in the page's order. A state that is not ready shows one group only; the page's channels stay usable.
    /// `others`: everybody the presence answer returned, team mates included; 暂无其他玩家 only when nobody.
    public static func groups(phase: L19CityPlay.Phase, hasInvite: Bool, others: Int) -> [Group] {
        switch phase {
        case .loading: return [.loading]
        case .signedOut: return [.signedOut]
        case .offline: return [.offline]
        case .failed: return [.failed]
        case .ready: return (hasInvite ? [.invite] : []) + [.team, others > 0 ? .playing : .nobody]
        }
    }

    /// The order of 在玩 and 全部: team mates, friends, the same club, the others (the server's order within each).
    /// Unlike `L19CityPlayRules.ordered` (the older channel), team mates are listed, with 队友 and no button.
    public static func lobbyOrder(_ people: [L19CityPerson]) -> [L19CityPerson] {
        func rank(_ person: L19CityPerson) -> Int {
            person.invite == .inYourTeam ? L19CityRelation.team.order : person.relation.order
        }
        return people.enumerated()
            .sorted { (rank($0.element), $0.offset) < (rank($1.element), $1.offset) }
            .map(\.element)
    }

    /// The people of 在玩, at most five; `more` when 全部 has more.
    public static func playingRows(_ people: [L19CityPerson]) -> (rows: [L19CityPerson], more: Bool) {
        let all = lobbyOrder(people)
        return (Array(all.prefix(rowsShown)), all.count > rowsShown)
    }

    /// The pill shows the newest open invite: the server sends the newest first.
    public static func pillInvite(_ invites: [L19CityInvite]) -> L19CityInvite? {
        invites.first
    }

    /// The one button of a row.
    public enum RowButton: Equatable, Sendable {
        case invite
        /// 已邀请; `withdraw` when this phone knows the invite (a tap offers 撤回邀请).
        case invited(withdraw: Bool)
        /// This person invited the player (`InviteButton.accept`).
        case accept(L19CityInvite)
        /// 队友, no button.
        case mate
        /// Nobody can invite this person now: no button.
        case none
    }

    public static func rowButton(for person: L19CityPerson, sent: L19CitySentInvite?, received: L19CityInvite?,
                                 now: Date = Date()) -> RowButton {
        switch L19CityPlayRules.button(for: person, sent: sent, received: received, now: now) {
        case .invite, .expired: return .invite
        case .sent: return .invited(withdraw: sent?.state == .waiting)
        case .accept(let invite): return .accept(invite)
        case .inTeam: return .mate
        case .none: return .none
        }
    }

    /// The invite sheet lists the people who can be invited now (never team mates).
    public static func invitable(_ people: [L19CityPerson], sent: [String: L19CitySentInvite], now: Date = Date()) -> [L19CityPerson] {
        L19CityPlayRules.ordered(people).filter {
            rowButton(for: $0, sent: sent[$0.personRef], received: nil, now: now) == .invite
        }
    }

    // MARK: Team

    /// Only the leader gets a code from the server: the code row and 分享 show for the leader only.
    public static func showsCode(_ team: L19CityTeam?) -> Bool {
        guard let team, team.isLeader, let code = team.code else { return false }
        return !code.isEmpty
    }

    /// The line of the question before leaving: 队伍将解散 only to the leader.
    public static func leaveDetail(_ team: L19CityTeam?) -> CheinCopy? {
        team?.isLeader == true ? L19CityLobbyCopy.teamEnds : nil
    }

    /// 1 小时 42 分 / 42 分钟.
    public static func timeLeft(_ minutes: Int) -> CheinCopy {
        let h = minutes / 60, m = minutes % 60
        return h > 0 ? CheinCopy(zh: "\(h) 小时 \(m) 分", en: "\(h) h \(m) min") : CheinCopy(zh: "\(m) 分钟", en: "\(m) min")
    }

    // MARK: Phrases

    /// What the player sees after a phrase was sent.
    public enum PhraseOutcome: Equatable, Sendable {
        case sent
        /// One short line; the same request id is kept for the next tap when `keepsRequest`.
        case line(CheinCopy, keepsRequest: Bool)
        /// The row goes (`CREW_OFF`, or a 404 without a code: the route is not there).
        case hideRow
        /// `CREW_GONE`: the team ended or the player is no longer in it. The team is read again; 队伍已解散.
        case teamGone
    }

    public static func outcome(_ answer: L19CityPhraseAnswer) -> PhraseOutcome {
        switch answer {
        case .sent: return .sent
        // Not a failure: the server asks to wait.
        case .tooFast: return .line(L19CityLobbyCopy.tooFast, keepsRequest: false)
        case .timeout: return .line(L19CityLobbyCopy.timedOut, keepsRequest: true)
        case .failed: return .line(L19CityLobbyCopy.sendFailed, keepsRequest: true)
        case .signedOut: return .line(L19CityLobbyCopy.signedOut, keepsRequest: false)
        case .off: return .hideRow
        case .gone: return .teamGone
        }
    }
}

// MARK: - The four phrases of the team

/// The phrases of the team chat, by the server's id.
public enum L19CityPhrase: String, CaseIterable, Identifiable, Sendable {
    case ready = "READY", wait = "WAIT", arrived = "ARRIVED", help = "HELP"

    public var id: String { rawValue }

    var title: CheinCopy {
        switch self {
        case .ready: return CheinCopy(zh: "准备好了", en: "I’m ready")
        case .wait: return CheinCopy(zh: "等我一下", en: "Wait for me")
        case .arrived: return CheinCopy(zh: "我到了", en: "I’m here")
        case .help: return CheinCopy(zh: "需要帮忙", en: "I need help")
        }
    }
}

public enum L19CityPhraseAnswer: Equatable, Sendable {
    case sent, tooFast, timeout, off, gone, signedOut, failed

    /// The answer of `POST /api/play/crew/phrases/send` from its status, `{code}` envelope and `errorCode`.
    public static func from(status: Int, envelope: Int?, errorCode: String?) -> L19CityPhraseAnswer {
        let code = envelope.map { $0 == 0 ? 200 : $0 }
        let effective = (200..<300).contains(status) ? (code ?? 200) : status
        if (200..<300).contains(effective) { return .sent }
        switch errorCode?.uppercased() {
        case "PHRASE_TOO_FAST": return .tooFast
        case "CREW_OFF": return .off
        case "CREW_GONE": return .gone
        default: break
        }
        switch effective {
        case 401: return .signedOut
        // A 404 without any code: the route is not there.
        case 404 where errorCode == nil: return .off
        default: return .failed
        }
    }
}

/// `POST /api/play/crew/phrases/send {teamId, conversationId, phraseId, requestId}`. The app registers the live version.
@MainActor
public protocol L19CityPhrasesData: AnyObject {
    func l19SendPhrase(teamID: Int, conversationID: Int, phrase: L19CityPhrase, requestID: UUID) async -> L19CityPhraseAnswer
}

// MARK: - Which sheet is open

/// The state of the game's part of the page: the open sheet, the folded groups, the first-visit question and the phrases.
/// Memory only.
@MainActor
public final class L19CityLobbyModel: ObservableObject {
    public static let shared = L19CityLobbyModel()

    public enum Sheet: String, Identifiable, Sendable {
        case team, invite, code, game, everyone
        public var id: String { rawValue }
    }

    @Published public var sheet: Sheet?
    /// The invite pill is closed by default.
    @Published public var inviteOpen = false
    @Published public var folded: Set<String> = []
    /// The first-visit question was shown in this visit.
    @Published var asked = false
    /// The phrase that was just sent (its button is disabled for a moment), and the one line after a send.
    @Published private(set) var cooling: Set<L19CityPhrase> = []
    @Published private(set) var phraseLine: CheinCopy?
    @Published private(set) var phrasesHidden = false

    /// The visit the channel page opened with: 登录 calls its `signIn`. The app sets it where it builds the page
    /// (`CheinCityShell.channelPage`); the page may still be open when the session ends.
    public var visit: CheinCityShell.Visit?
    /// The team's chat, by conversation id; nil hides 队伍频道. Set by the app, which owns the messages module.
    public var teamChat: (@MainActor (Int) -> AnyView?)?

    var phrasesData: (any L19CityPhrasesData)?
    /// The team the phrase state belongs to; another team starts clean.
    private(set) var phraseTeam: Int?
    /// How long a sent phrase's button stays disabled (tests set 0).
    var cooldown = L19CityLobbyRules.phraseCooldown
    private var requests: [L19CityPhrase: UUID] = [:]

    init() {}

    public func toggle(_ group: String) {
        if folded.contains(group) { folded.remove(group) } else { folded.insert(group) }
    }

    private var resolvedPhrases: (any L19CityPhrasesData)? {
        if let phrasesData { return phrasesData }
        if let live = CheinData.resolve((any L19CityPhrasesData).self) { return live }
        #if DEBUG
        if CheinData.samplesAllowed { return L19CityPhrasesSample.shared }
        #endif
        return nil
    }

    /// The row shows while a client is there and the server did not answer `CREW_OFF`.
    var showsPhrases: Bool { !phrasesHidden && resolvedPhrases != nil }

    /// The player's team changed (or ended): requests, the disabled buttons, the line and a hidden row are forgotten,
    /// so a request id of the old team is never sent for the new one.
    func follow(teamID: Int?) {
        guard teamID != phraseTeam else { return }
        phraseTeam = teamID
        requests = [:]
        cooling = []
        phraseLine = nil
        phrasesHidden = false
    }

    func send(_ phrase: L19CityPhrase, team: L19CityTeam, play: L19CityPlay) {
        follow(teamID: team.teamID)
        guard !cooling.contains(phrase), let data = resolvedPhrases else { return }
        let request = requests[phrase] ?? UUID()
        requests[phrase] = request
        cooling.insert(phrase)
        phraseLine = nil
        play.countTap()
        Task {
            let answer = await data.l19SendPhrase(teamID: team.teamID, conversationID: team.conversationID, phrase: phrase,
                                                  requestID: request)
            // An answer for a team the player is no longer in says nothing about the new one.
            guard self.phraseTeam == team.teamID else { return }
            self.apply(L19CityLobbyRules.outcome(answer), phrase: phrase, play: play)
            if self.cooldown > 0 { try? await Task.sleep(nanoseconds: UInt64(self.cooldown * 1_000_000_000)) }
            guard self.phraseTeam == team.teamID else { return }
            self.cooling.remove(phrase)
        }
    }

    func apply(_ outcome: L19CityLobbyRules.PhraseOutcome, phrase: L19CityPhrase, play: L19CityPlay) {
        switch outcome {
        case .sent:
            requests[phrase] = nil
        case .line(let line, let keeps):
            if !keeps { requests[phrase] = nil }
            phraseLine = line
        case .hideRow:
            requests = [:]
            phrasesHidden = true
        case .teamGone:
            requests = [:]
            phraseLine = L19CityLobbyCopy.notice(.teamGone)
            Task { await play.readTeam() }
        }
    }

    /// Sign-out or another team: nothing of the last one carries over.
    func forget() {
        sheet = nil
        inviteOpen = false
        asked = false
        cooling = []
        phraseLine = nil
        phrasesHidden = false
        requests = [:]
    }
}

// MARK: - The guest on the channel page

extension L19CityPlay {
    /// Sets, sets again or removes the game's guest on the channel page (`CheinChannelGuests`).
    func syncLobbyGuest() {
        let key = L19CityLobbyRules.GuestKey(playing: L19CityLobbyRules.playing(count: count), visible: visible)
        switch L19CityLobbyRules.guestAction(open: onScreen, available: available, key: key, shown: lobbyGuestShown) {
        case .keep:
            return
        case .remove:
            lobbyGuestShown = nil
            CheinChannelGuests.shared.remove(L19CityLobbyCopy.guestID)
            L19CityLobbyModel.shared.forget()
        case .set(let key):
            lobbyGuestShown = key
            CheinChannelGuests.shared.set(Self.guest(key))
        }
    }

    private static func guest(_ key: L19CityLobbyRules.GuestKey) -> CheinChannelGuest {
        let model = L19CityLobbyModel.shared
        let play = L19CityPlay.shared
        return CheinChannelGuest(
            id: L19CityLobbyCopy.guestID, name: L19CityLobbyCopy.gameName,
            icon: L19CityLobbyCopy.icon, banner: L19CityLobbyCopy.banner,
            subtitle: key.playing.map(L19CityLobbyCopy.playing) ?? CheinCopy(zh: "", en: ""),
            menu: [
                .init(id: "invite", title: L19CityLobbyCopy.inviteFriends) { model.sheet = .invite },
                .init(id: "visible", title: key.visible ? L19CityLobbyCopy.hide : L19CityLobbyCopy.show) {
                    play.setVisible(!play.visible)
                },
            ],
            info: { model.sheet = .game },
            invite: { model.sheet = .invite },
            groups: { AnyView(L19CityLobby()) }
        )
    }
}

#if DEBUG
/// Previews and DEBUG builds without a live session: every phrase is sent.
@MainActor
final class L19CityPhrasesSample: L19CityPhrasesData {
    static let shared = L19CityPhrasesSample()
    var answer: L19CityPhraseAnswer = .sent
    private(set) var sent: [(phrase: L19CityPhrase, requestID: UUID)] = []

    func l19SendPhrase(teamID: Int, conversationID: Int, phrase: L19CityPhrase, requestID: UUID) async -> L19CityPhraseAnswer {
        sent.append((phrase, requestID))
        return answer
    }
}
#endif
