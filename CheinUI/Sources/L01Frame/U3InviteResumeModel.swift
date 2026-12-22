import Foundation
import SwiftUI

// u3b · invite-resume: what a pasted invitation turned out to be, the page's states, and the "shown once" gate.
// The lookup and the join are the host's existing calls (team invite lookup + join, event and theme pages); this lane
// only describes them. No new server route.

/// What the server said about a link. Every field the page shows comes from here; nothing is guessed.
public struct U3InviteResumeInvite: Identifiable, Hashable, Sendable {
    public enum Detail: Hashable, Sendable {
        case team(name: String, joined: Int)
        case event(signedUp: Int)
        case theme(stops: Int)
    }

    public enum Cover: Hashable, Sendable {
        /// A picture in `CheinAssets` (previews and the review host).
        case bundle(String)
        /// The cover URL from the server's answer.
        case remote(URL)
    }

    public let link: U3InviteResumeLink
    /// The sender's display name.
    public let inviter: String
    /// Theme, event or team title.
    public let title: String
    /// The start time as the server formatted it, when there is one.
    public let when: String?
    public let detail: Detail
    public let cover: Cover?

    public var id: U3InviteResumeLink { link }

    public init(link: U3InviteResumeLink, inviter: String, title: String, when: String?, detail: Detail, cover: Cover?) {
        self.link = link
        self.inviter = inviter
        self.title = title
        self.when = when
        self.detail = detail
        self.cover = cover
    }
}

/// The lookup's answer for one of our links.
public enum U3InviteResumeAnswer: Equatable, Sendable {
    case found(U3InviteResumeInvite)
    case alreadyJoined(U3InviteResumeInvite)
    case full(U3InviteResumeInvite)
    case expired(inviter: String?)
    /// The server does not know this code or token.
    case unknown
    /// Network or server error: not an answer. The pasted text stays and 重试 reads it again.
    case failed
}

/// The result of 加入小队 / 去看活动 / 打开主题 / 进入小队.
public enum U3InviteResumeAcceptResult: Equatable, Sendable {
    /// Joined (team) or nothing to join (event, theme): open this page.
    case open(page: String, params: [String: String])
    case alreadyJoined(U3InviteResumeInvite)
    case full(U3InviteResumeInvite)
    case expired(inviter: String?)
    case failed
}

/// The host's existing calls. Without one the page is not offered (release: hidden until wired).
public struct U3InviteResumeService: Sendable {
    /// Verified link hosts or origins (`AppSession.verifiedLinkOrigins()`).
    public var hosts: Set<String>
    public var lookUp: @Sendable (U3InviteResumeLink) async -> U3InviteResumeAnswer
    public var accept: @Sendable (U3InviteResumeInvite) async -> U3InviteResumeAcceptResult
    /// 以后再说 / leaving: keep the found invitation in 消息 › 通知. True once the server has it.
    public var keep: @Sendable (U3InviteResumeInvite) async -> Bool

    public init(
        hosts: Set<String>,
        lookUp: @escaping @Sendable (U3InviteResumeLink) async -> U3InviteResumeAnswer,
        accept: @escaping @Sendable (U3InviteResumeInvite) async -> U3InviteResumeAcceptResult,
        keep: @escaping @Sendable (U3InviteResumeInvite) async -> Bool
    ) {
        self.hosts = hosts
        self.lookUp = lookUp
        self.accept = accept
        self.keep = keep
    }
}

private struct U3InviteResumeServiceKey: EnvironmentKey {
    static let defaultValue: U3InviteResumeService? = nil
}

public extension EnvironmentValues {
    /// Set by the App once it wires the existing invite lookup and join calls.
    var u3InviteResumeService: U3InviteResumeService? {
        get { self[U3InviteResumeServiceKey.self] }
        set { self[U3InviteResumeServiceKey.self] = newValue }
    }
}

// MARK: - Page model

@MainActor
public final class U3InviteResumeModel: ObservableObject {
    public enum Phase: Equatable {
        case empty
        case reading
        case found(U3InviteResumeInvite)
        case joining(U3InviteResumeInvite)
        case alreadyJoined(U3InviteResumeInvite)
        case full(U3InviteResumeInvite)
        case expired(inviter: String?)
        case notOurs
        case error

        /// The card shows the invitation side.
        public var invite: U3InviteResumeInvite? {
            switch self {
            case .found(let invite), .joining(let invite), .alreadyJoined(let invite), .full(let invite): invite
            default: nil
            }
        }
    }

    @Published public private(set) var phase: Phase
    /// The pasted text. Kept on a network error so 重试 reads the same text again.
    @Published public private(set) var pasted = ""
    /// Bumped when a paste is not ours (shake + error haptic).
    @Published public private(set) var misses = 0
    /// Bumped when an invitation is found (turn + success haptic).
    @Published public private(set) var finds = 0
    /// The expired invitation's sender, if the server named one.
    public var expiredInviter: String? {
        if case .expired(let inviter) = phase { return inviter }
        return nil
    }

    public private(set) var service: U3InviteResumeService?

    public init(service: U3InviteResumeService? = nil, phase: Phase = .empty) {
        self.service = service
        self.phase = phase
    }

    public func attach(_ service: U3InviteResumeService?) {
        self.service = service
    }

    /// The system paste button hands over the strings; the clipboard is never read otherwise.
    public func paste(_ strings: [String]) async {
        let text = strings.joined(separator: "\n")
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { miss(); return }
        pasted = text
        await read()
    }

    /// 重试: the same pasted text again.
    public func retry() async {
        guard !pasted.isEmpty else { phase = .empty; return }
        await read()
    }

    /// Turn the card back to the empty side to paste another link.
    public func reset() {
        phase = .empty
    }

    /// 加入小队 / 去看活动 / 打开主题 / 进入小队. Returns the page to open, or nil when the page stays.
    public func accept() async -> (page: String, params: [String: String])? {
        guard let invite = phase.invite, let service else { return nil }
        if case .joining = phase { return nil }
        let before = phase
        phase = .joining(invite)
        switch await service.accept(invite) {
        case .open(let page, let params):
            phase = before
            return (page, params)
        case .alreadyJoined(let joined): phase = .alreadyJoined(joined)
        case .full(let full): phase = .full(full)
        case .expired(let inviter): phase = .expired(inviter: inviter)
        case .failed: phase = before
        }
        return nil
    }

    private func read() async {
        guard let link = U3InviteResumeLink.read(pasted, hosts: service?.hosts ?? []) else { miss(); return }
        phase = .reading
        guard let service else { phase = .error; return }
        switch await service.lookUp(link) {
        case .found(let invite): found(.found(invite))
        case .alreadyJoined(let invite): found(.alreadyJoined(invite))
        case .full(let invite): phase = .full(invite)
        case .expired(let inviter): phase = .expired(inviter: inviter)
        case .unknown: miss()
        case .failed: phase = .error
        }
    }

    private func found(_ next: Phase) {
        phase = next
        finds += 1
    }

    private func miss() {
        phase = .notOurs
        misses += 1
    }
}

// MARK: - Shown once per install

/// Where "already shown" is kept. `UserDefaults` is cleared when the app is deleted, so "once" means once per install.
public protocol U3InviteResumeStore: AnyObject {
    func bool(forKey defaultName: String) -> Bool
    func set(_ value: Bool, forKey defaultName: String)
}

extension UserDefaults: U3InviteResumeStore {}

/// First sign-in after installing, after the last welcome step, before home. Never for someone a link already
/// brought in, never twice, and never while the host has not wired the lookup.
public struct U3InviteResumeOnce {
    public static let key = "u3.inviteResume.shown"
    private let store: U3InviteResumeStore

    public init(store: U3InviteResumeStore = UserDefaults.standard) {
        self.store = store
    }

    public var wasShown: Bool { store.bool(forKey: Self.key) }

    /// True when the page should open now. A link that opened the app counts as the invitation having arrived, so the
    /// page is used up then too.
    public func shouldShow(openedByLink: Bool, available: Bool) -> Bool {
        guard !wasShown else { return false }
        if openedByLink { markShown(); return false }
        return available
    }

    public func markShown() {
        store.set(true, forKey: Self.key)
    }
}
