import CheinDesign
import CheinRoute
import Foundation
import SwiftUI

// studio2-invite · 请人试玩 (ui2-1222 spec `#iv`; HTML `proto/pages/studio2/zz-studio2-invite.js`, `P.s2invite`).
//
// The logic here is the HTML's `P.s2invite`, ported 1:1. The server cannot create, expire or withdraw an invite code
// yet; it can only start a run for an existing team. So the live source reports "not open" for everything, and a code
// is only ever shown when it came from a source. The sample source exists only in Debug builds.
// Codes never go to a log or to analytics.

// MARK: - The code

/// Six characters from an alphabet without 0, O, 1, I and L, so a code read aloud or copied by hand cannot be misread.
public enum Studio2InviteCode {
    public static let alphabet: [Character] = Array("ABCDEFGHJKMNPQRSTUVWXYZ23456789")
    public static let length = 6

    public static func isValid(_ code: String) -> Bool {
        code.count == length && code.allSatisfy { alphabet.contains($0) }
    }

    /// What someone typed, pasted or scanned: upper case, without spaces, dashes or other separators.
    /// Nil when what is left is not a valid code.
    public static func normalized(_ raw: String) -> String? {
        let plain = String(raw.uppercased().filter { $0.isASCII && ($0.isLetter || $0.isNumber) })
        return isValid(plain) ? plain : nil
    }

    /// For the sample source and tests only: a real code always comes from the server.
    public static func make<G: RandomNumberGenerator>(using generator: inout G) -> String {
        String((0..<length).map { _ in alphabet[Int.random(in: 0..<alphabet.count, using: &generator)] })
    }

    /// "7K2M9Q" → "7 K 2 M 9 Q", so VoiceOver reads it one character at a time.
    public static func spelled(_ code: String) -> String {
        code.map(String.init).joined(separator: " ")
    }
}

// MARK: - The author's side

public struct Studio2InviteFriend: Equatable, Hashable, Sendable, Identifiable {
    public var id: String
    public var name: String
    public var avatarURL: URL?

    public init(id: String, name: String, avatarURL: URL? = nil) {
        self.id = id
        self.name = name
        self.avatarURL = avatarURL
    }

    public var initial: String { name.first.map(String.init) ?? "" }
}

/// The author's group for one unpublished version: the code, who has joined, and whether the code still works.
public struct Studio2InviteLobby: Equatable, Sendable {
    /// The author and three friends.
    public static let seats = 4

    public var storyTitle: String
    public var version: Int
    public var coverURL: URL?
    public var author: Studio2InviteFriend
    public var code: String
    public var expiresAt: Date
    public var friends: [Studio2InviteFriend]
    public private(set) var withdrawn: Bool

    public init(storyTitle: String, version: Int, coverURL: URL? = nil, author: Studio2InviteFriend, code: String,
                expiresAt: Date, friends: [Studio2InviteFriend] = [], withdrawn: Bool = false) {
        self.storyTitle = storyTitle
        self.version = version
        self.coverURL = coverURL
        self.author = author
        self.code = code
        self.expiresAt = expiresAt
        self.friends = friends
        self.withdrawn = withdrawn
    }

    /// 开始试玩 turns black once one friend is there.
    public var canStart: Bool { !friends.isEmpty }
    public var isFull: Bool { 1 + friends.count >= Self.seats }
    public var openSeats: Int { max(0, Self.seats - 1 - friends.count) }
    /// Copy, QR and share stop working while the code is withdrawn.
    public var canShare: Bool { !withdrawn }

    /// The code is struck out; people who already joined stay.
    public mutating func withdraw() {
        withdrawn = true
    }

    /// A new code from the source. False (and nothing changes) when it is not a valid code or the same as before.
    @discardableResult
    public mutating func renew(with newCode: String) -> Bool {
        guard Studio2InviteCode.isValid(newCode), newCode != code else { return false }
        code = newCode
        withdrawn = false
        return true
    }

    /// A friend arrives. Refused when every seat is taken, the code is withdrawn, or they are already in.
    @discardableResult
    public mutating func arrive(_ friend: Studio2InviteFriend) -> Bool {
        guard !isFull, !withdrawn, friend.id != author.id, !friends.contains(where: { $0.id == friend.id }) else { return false }
        friends.append(friend)
        return true
    }
}

// MARK: - The friend's side

public struct Studio2InviteInvitation: Equatable, Sendable {
    public enum Status: Equatable, Sendable {
        case open
        case expired
        case withdrawn
        case started
    }

    public var code: String
    public var author: Studio2InviteFriend
    public var storyTitle: String
    public var chapters: Int
    /// Walking distance in kilometres, when the story has places.
    public var walkKilometres: Double?
    public var coverURL: URL?
    /// Already in the group, the author first. Does not include this person.
    public var seated: [Studio2InviteFriend]
    public var status: Status
    public var signedIn: Bool
    /// This person already has a seat.
    public var joined: Bool
    /// The server said every seat is taken (the seat list may lag behind).
    public var full: Bool = false

    public init(code: String, author: Studio2InviteFriend, storyTitle: String, chapters: Int, walkKilometres: Double? = nil,
                coverURL: URL? = nil, seated: [Studio2InviteFriend], status: Status = .open, signedIn: Bool = true, joined: Bool = false) {
        self.code = code
        self.author = author
        self.storyTitle = storyTitle
        self.chapters = chapters
        self.walkKilometres = walkKilometres
        self.coverURL = coverURL
        self.seated = seated
        self.status = status
        self.signedIn = signedIn
        self.joined = joined
    }

    public enum Phase: Equatable, Sendable {
        case open
        case joined
        case full
        case expired
        case withdrawn
        case started
        case signedOut
    }

    public var phase: Phase {
        switch status {
        case .expired: return .expired
        case .withdrawn: return .withdrawn
        case .started: return .started
        case .open: break
        }
        if joined { return .joined }
        if full || seated.count >= Studio2InviteLobby.seats { return .full }
        if !signedIn { return .signedOut }
        return .open
    }

    public enum Seat: Equatable, Sendable {
        case person(Studio2InviteFriend, isAuthor: Bool)
        case me
        case empty
    }

    /// Four seats: who is there, this person in the next free seat once joined, then the empty ones.
    public var seats: [Seat] {
        var cells: [Seat] = seated.prefix(Studio2InviteLobby.seats).map { .person($0, isAuthor: $0.id == author.id) }
        if joined, cells.count < Studio2InviteLobby.seats { cells.append(.me) }
        while cells.count < Studio2InviteLobby.seats { cells.append(.empty) }
        return cells
    }
}

// MARK: - The source

public enum Studio2InviteLoad<Value: Sendable>: Sendable {
    case loaded(Value)
    /// The server has no such feature yet.
    case notOpen
    case signedOut
    case failed
}

public enum Studio2InviteJoinResult: Equatable, Sendable {
    case joined
    case full
    case expired
    case withdrawn
    case started
    case signedOut
    case notOpen
    case failed
}

/// What studio2-invite needs from the server. The fields it needs are listed in the PR under "Needs from the server".
@MainActor
public protocol Studio2InviteSource: AnyObject {
    func lobby(draftID: String) async -> Studio2InviteLoad<Studio2InviteLobby>
    /// Friends as they join, until the page goes away.
    func arrivals(code: String) -> AsyncStream<Studio2InviteFriend>
    func withdraw(code: String) async -> Bool
    /// A new code, or nil when none was made.
    func renew(draftID: String) async -> String?
    func start(draftID: String) async -> Bool
    func invitation(code: String) async -> Studio2InviteLoad<Studio2InviteInvitation>
    func join(code: String) async -> Studio2InviteJoinResult
    func leave(code: String) async -> Bool
}

/// The real build today: nothing is open, nothing is made up.
@MainActor
public final class Studio2InviteLive: Studio2InviteSource {
    public init() {}
    public func lobby(draftID: String) async -> Studio2InviteLoad<Studio2InviteLobby> { .notOpen }
    public func arrivals(code: String) -> AsyncStream<Studio2InviteFriend> { AsyncStream { $0.finish() } }
    public func withdraw(code: String) async -> Bool { false }
    public func renew(draftID: String) async -> String? { nil }
    public func start(draftID: String) async -> Bool { false }
    public func invitation(code: String) async -> Studio2InviteLoad<Studio2InviteInvitation> { .notOpen }
    public func join(code: String) async -> Studio2InviteJoinResult { .notOpen }
    public func leave(code: String) async -> Bool { false }
}

@MainActor
enum Studio2InviteSources {
    /// A registered provider when the app has one; in Debug without a live session, the sample for `state`;
    /// otherwise the live source, which reports not open.
    static func current(state: String) -> any Studio2InviteSource {
        if let provider = CheinData.resolve((any Studio2InviteSource).self) { return provider }
        #if DEBUG
        if CheinData.samplesAllowed { return Studio2InviteSample(state: state) }
        #endif
        return Studio2InviteLive()
    }
}

#if DEBUG
/// Debug and previews only. The prototype's states: iv-wait (friends arrive), iv-one, iv-two, iv-qr, iv-withdrawn,
/// iv-new, loading, error, iv-not-open; for the friend iv-open, iv-joined, iv-full, iv-expired, iv-revoked,
/// iv-started, signed-out.
@MainActor
final class Studio2InviteSample: Studio2InviteSource {
    let state: String
    private var generator = SystemRandomNumberGenerator()

    init(state: String) { self.state = state }

    static let author = Studio2InviteFriend(id: "a", name: "林然")
    static let pool = [Studio2InviteFriend(id: "f1", name: "乔乔"), Studio2InviteFriend(id: "f2", name: "周也"), Studio2InviteFriend(id: "f3", name: "小满")]

    private var endOfToday: Date {
        let start = Calendar.current.startOfDay(for: Date())
        return Calendar.current.date(byAdding: DateComponents(day: 1, second: -1), to: start) ?? start
    }

    func lobby(draftID: String) async -> Studio2InviteLoad<Studio2InviteLobby> {
        switch state {
        case "loading":
            try? await Task.sleep(for: .seconds(3600))
            return .failed
        case "error": return .failed
        case "iv-not-open": return .notOpen
        case "signed-out": return .signedOut
        default: break
        }
        var lobby = Studio2InviteLobby(storyTitle: "雨夜的来信", version: 4, author: Self.author,
                                       code: state == "iv-new" ? "4XT8PN" : "7K2M9Q", expiresAt: endOfToday)
        switch state {
        case "iv-one", "iv-qr", "iv-new": lobby.friends = [Self.pool[0]]
        case "iv-two": lobby.friends = Array(Self.pool.prefix(2))
        case "iv-withdrawn":
            lobby.friends = [Self.pool[0]]
            lobby.withdraw()
        default: break
        }
        return .loaded(lobby)
    }

    func arrivals(code: String) -> AsyncStream<Studio2InviteFriend> {
        guard state == "normal" || state == "iv-wait" else { return AsyncStream { $0.finish() } }
        return AsyncStream { continuation in
            let task = Task {
                try? await Task.sleep(for: .milliseconds(1600))
                continuation.yield(Self.pool[0])
                try? await Task.sleep(for: .milliseconds(2000))
                continuation.yield(Self.pool[1])
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    func withdraw(code: String) async -> Bool { true }

    func renew(draftID: String) async -> String? { Studio2InviteCode.make(using: &generator) }

    func start(draftID: String) async -> Bool {
        try? await Task.sleep(for: .milliseconds(600))
        return true
    }

    func invitation(code: String) async -> Studio2InviteLoad<Studio2InviteInvitation> {
        switch state {
        case "loading":
            try? await Task.sleep(for: .seconds(3600))
            return .failed
        case "error": return .failed
        case "iv-not-open": return .notOpen
        default: break
        }
        var invitation = Studio2InviteInvitation(code: "7K2M9Q", author: Self.author, storyTitle: "雨夜的来信", chapters: 4,
                                                 walkKilometres: 1.5, seated: [Self.author, Self.pool[0]])
        switch state {
        case "iv-joined": invitation.joined = true
        case "iv-full": invitation.seated = [Self.author] + Self.pool
        case "iv-expired": invitation.status = .expired
        case "iv-revoked": invitation.status = .withdrawn
        case "iv-started": invitation.status = .started
        case "signed-out": invitation.signedIn = false
        default: break
        }
        return .loaded(invitation)
    }

    func join(code: String) async -> Studio2InviteJoinResult {
        try? await Task.sleep(for: .milliseconds(450))
        return .joined
    }

    func leave(code: String) async -> Bool { true }
}
#endif

// MARK: - Page models

@MainActor
final class Studio2InviteModel: ObservableObject {
    enum Phase: Equatable {
        case loading
        case ready
        case notOpen
        case signedOut
        case failed
    }

    @Published private(set) var phase: Phase = .loading
    @Published private(set) var lobby: Studio2InviteLobby?
    @Published var flipped = false
    @Published private(set) var copied = false
    @Published private(set) var copyTick = 0
    @Published private(set) var working = false
    @Published private(set) var starting = false
    @Published var notice: CheinCopy?
    /// Bumped when a friend arrives (haptic and announcement).
    @Published private(set) var arrivedTick = 0

    let draftID: String
    private let state: String
    private let source: any Studio2InviteSource
    private var listening: Task<Void, Never>?

    init(draftID: String, state: String, source: (any Studio2InviteSource)? = nil) {
        self.draftID = draftID
        self.state = state
        self.source = source ?? Studio2InviteSources.current(state: state)
    }

    func load() async {
        phase = .loading
        switch await source.lobby(draftID: draftID) {
        case .loaded(let value):
            lobby = value
            flipped = state == "iv-qr"
            phase = .ready
            listen()
        case .notOpen: phase = .notOpen
        case .signedOut: phase = .signedOut
        case .failed: phase = .failed
        }
    }

    func stop() {
        listening?.cancel()
        listening = nil
    }

    private func listen() {
        listening?.cancel()
        guard let code = lobby?.code else { return }
        let stream = source.arrivals(code: code)
        listening = Task { [weak self] in
            for await friend in stream {
                guard let self, !Task.isCancelled else { return }
                if self.lobby?.arrive(friend) == true {
                    self.arrivedTick += 1
                }
            }
        }
    }

    func copyCode() {
        guard let lobby, lobby.canShare else { return }
        CheinShareTargets.copy(lobby.code)
        copied = true
        copyTick += 1
        Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(1300))
            self?.copied = false
        }
    }

    func withdraw() async {
        guard let code = lobby?.code, lobby?.withdrawn == false, !working else { return }
        working = true
        defer { working = false }
        if await source.withdraw(code: code) {
            lobby?.withdraw()
            flipped = false
            stop()
        } else {
            notice = CheinCopy(zh: "没有收回，请重试", en: "Not withdrawn. Try again")
        }
    }

    func renew() async {
        guard lobby?.withdrawn == true, !working else { return }
        working = true
        defer { working = false }
        if let code = await source.renew(draftID: draftID), lobby?.renew(with: code) == true {
            listen()
        } else {
            notice = CheinCopy(zh: "没有换成，请重试", en: "No new code. Try again")
        }
    }

    /// True when the run started.
    func start() async -> Bool {
        guard lobby?.canStart == true, !starting else { return false }
        starting = true
        defer { starting = false }
        if await source.start(draftID: draftID) {
            stop()
            return true
        }
        notice = CheinCopy(zh: "没有开始，请重试", en: "Not started. Try again")
        return false
    }
}

@MainActor
final class Studio2InviteJoinModel: ObservableObject {
    enum Phase: Equatable {
        case loading
        case ready
        case notOpen
        case failed
    }

    @Published private(set) var phase: Phase = .loading
    @Published private(set) var invitation: Studio2InviteInvitation?
    @Published private(set) var working = false
    @Published var notice: CheinCopy?
    @Published private(set) var joinedTick = 0

    /// The code from the link or QR, already normalized; nil when it was not a valid code.
    let code: String?
    private let source: any Studio2InviteSource

    init(code: String, state: String, source: (any Studio2InviteSource)? = nil) {
        self.code = Studio2InviteCode.normalized(code)
        self.source = source ?? Studio2InviteSources.current(state: state)
    }

    func load() async {
        phase = .loading
        // Debug samples ignore the code; a live source gets only a valid one.
        let asked = code ?? ""
        switch await source.invitation(code: asked) {
        case .loaded(let value):
            invitation = value
            phase = .ready
        case .notOpen: phase = .notOpen
        case .signedOut:
            phase = .failed
        case .failed: phase = .failed
        }
    }

    func join() async {
        guard var invitation, invitation.phase == .open, !working else { return }
        working = true
        defer { working = false }
        switch await source.join(code: invitation.code) {
        case .joined:
            invitation.joined = true
            joinedTick += 1
        case .full: invitation.full = true
        case .expired: invitation.status = .expired
        case .withdrawn: invitation.status = .withdrawn
        case .started: invitation.status = .started
        case .signedOut: invitation.signedIn = false
        case .notOpen:
            phase = .notOpen
        case .failed:
            notice = CheinCopy(zh: "没有加入，请重试", en: "Not joined. Try again")
        }
        self.invitation = invitation
    }

    func leave() async {
        guard var invitation, invitation.joined, !working else { return }
        working = true
        defer { working = false }
        if await source.leave(code: invitation.code) {
            invitation.joined = false
            self.invitation = invitation
        } else {
            notice = CheinCopy(zh: "没有退出，请重试", en: "Not left. Try again")
        }
    }
}
