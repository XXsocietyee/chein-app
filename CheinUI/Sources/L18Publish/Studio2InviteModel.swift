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

/// Contract values from the invitation server draft (12-22).
public enum Studio2InviteRules {
    /// Testers per version, not counting the author: results need at least 5 groups.
    public static let maxTesters = 36
    /// `expiresInDays`: a code is valid for one day by default.
    public static let expiresInDays = 1
    /// Faces shown before `+N`.
    public static let faces = 3
    /// Wrong tries before the server blocks, and for how long.
    public static let wrongTries = 5
    public static let blockMinutes = 15

    /// The first three people, then how many more (`+N`).
    public static func faces<T>(_ people: [T]) -> (shown: [T], more: Int) {
        (Array(people.prefix(faces)), max(0, people.count - faces))
    }

    /// 今天 / 明天 HH:mm 前有效, from `expiresAt`; a later day is written as a date. Never a fixed 24:00.
    public static func expiryText(_ at: Date, now: Date, english: Bool, calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.hour, .minute, .month, .day], from: at)
        let time = String(format: "%02d:%02d", parts.hour ?? 0, parts.minute ?? 0)
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: at)).day ?? 0
        switch days {
        case 0: return english ? "Valid until \(time) today" : "今天 \(time) 前有效"
        case 1: return english ? "Valid until \(time) tomorrow" : "明天 \(time) 前有效"
        default:
            let month = parts.month ?? 1, day = parts.day ?? 1
            return english ? "Valid until \(month)/\(day) \(time)" : "\(month)月\(day)日 \(time) 前有效"
        }
    }
}

/// What the server returns for 延长 / 换一个新码: the code (the same one while it is live) and its new end.
public struct Studio2InviteRenewal: Equatable, Sendable {
    public var code: String
    public var expiresAt: Date

    public init(code: String, expiresAt: Date) {
        self.code = code
        self.expiresAt = expiresAt
    }
}

/// The author's group for one unpublished version: the code, who has joined, and whether the code still works.
public struct Studio2InviteLobby: Equatable, Sendable {
    public var storyTitle: String
    public var version: Int
    /// A web address; in samples the name of a picture bundled in CheinAssets.
    public var coverURL: URL?
    public var author: Studio2InviteFriend
    public private(set) var code: String
    public private(set) var expiresAt: Date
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

    /// 开始试玩 turns black once one friend is there, whether or not the code is withdrawn.
    public var canStart: Bool { !friends.isEmpty }
    /// 已满: the version has all its testers.
    public var isFull: Bool { friends.count >= Studio2InviteRules.maxTesters }
    public var openPlaces: Int { max(0, Studio2InviteRules.maxTesters - friends.count) }
    /// The code has run out (`expiresAt` passed) without being withdrawn.
    public func isExpired(now: Date) -> Bool { !withdrawn && expiresAt <= now }
    /// Withdrawn or run out: the friend's page cannot tell the two apart, so the author's card treats them alike.
    public func isDead(now: Date) -> Bool { withdrawn || isExpired(now: now) }
    /// Copy, QR and share stop working once the code is withdrawn or has run out.
    public func canShare(now: Date) -> Bool { !isDead(now: now) }
    /// Everyone in the group, the author first (for the faces and `+N`).
    public var people: [Studio2InviteFriend] { [author] + friends }

    /// The code is struck out; people who already joined stay.
    public mutating func withdraw() {
        withdrawn = true
    }

    /// The server's answer to 延长 (live code: the same code, a later end), 换一个新码 after 收回 (a new code), or
    /// 换一个新码 on a code that has run out (the contract does not say yet: a new code, or the same one extended).
    /// The new end must be after `now`. False, and nothing changes, when the answer does not fit.
    @discardableResult
    public mutating func apply(_ renewal: Studio2InviteRenewal, now: Date) -> Bool {
        guard Studio2InviteCode.isValid(renewal.code), renewal.expiresAt > now else { return false }
        if withdrawn {
            guard renewal.code != code else { return false }
        } else if !isExpired(now: now) {
            guard renewal.code == code else { return false }
        }
        code = renewal.code
        withdrawn = false
        expiresAt = renewal.expiresAt
        return true
    }

    /// A friend arrives. Refused when the version is full, the code is withdrawn or has run out, or they are already in.
    @discardableResult
    public mutating func arrive(_ friend: Studio2InviteFriend, now: Date = Date()) -> Bool {
        guard !isFull, !isDead(now: now), friend.id != author.id, !friends.contains(where: { $0.id == friend.id }) else { return false }
        friends.append(friend)
        return true
    }
}

// MARK: - The friend's side

public struct Studio2InviteInvitation: Equatable, Sendable {
    public var code: String
    public var author: Studio2InviteFriend
    public var storyTitle: String
    public var chapters: Int
    /// Walking distance in kilometres, when the story has places.
    public var walkKilometres: Double?
    /// A web address; in samples the name of a picture bundled in CheinAssets.
    public var coverURL: URL?
    /// Already in, the author first. Does not include this person.
    public var inside: [Studio2InviteFriend]
    public var signedIn: Bool
    /// This person is in.
    public var joined: Bool
    /// The server said the version is full (the list may lag behind).
    public var full: Bool = false

    public init(code: String, author: Studio2InviteFriend, storyTitle: String, chapters: Int, walkKilometres: Double? = nil,
                coverURL: URL? = nil, inside: [Studio2InviteFriend], signedIn: Bool = true, joined: Bool = false) {
        self.code = code
        self.author = author
        self.storyTitle = storyTitle
        self.chapters = chapters
        self.walkKilometres = walkKilometres
        self.coverURL = coverURL
        self.inside = inside
        self.signedIn = signedIn
        self.joined = joined
    }

    public enum Phase: Equatable, Sendable {
        case open
        case joined
        case full
        case signedOut
    }

    public var phase: Phase {
        if joined { return .joined }
        // Testers are everyone but the author.
        if full || inside.filter({ $0.id != author.id }).count >= Studio2InviteRules.maxTesters { return .full }
        if !signedIn { return .signedOut }
        return .open
    }

    public enum Face: Equatable, Sendable {
        case person(Studio2InviteFriend)
        case me
    }

    /// Who is in: the author, this person once joined, then the others.
    public var people: [Face] {
        var list = inside.map(Face.person)
        if joined { list.insert(.me, at: min(1, list.count)) }
        return list
    }
}

// MARK: - The source

public enum Studio2InviteLoad<Value: Sendable>: Sendable {
    case loaded(Value)
    /// The server has no such feature yet.
    case notOpen
    case signedOut
    /// Invitation only: a wrong, expired or withdrawn code (the server gives one answer for all three).
    case unusable
    /// Invitation only: too many wrong tries; the server blocks for `Studio2InviteRules.blockMinutes`.
    case blocked
    case failed
}

public enum Studio2InviteJoinResult: Equatable, Sendable {
    case joined
    /// The version has all its testers.
    case full
    case unusable
    case blocked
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
    /// 延长 while the code is live (the same code, a later end) or 换一个新码 after 收回 (a new code); nil when it failed.
    func renew(draftID: String) async -> Studio2InviteRenewal?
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
    public func renew(draftID: String) async -> Studio2InviteRenewal? { nil }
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
/// Debug and previews only, for the prototype's states. Author: iv-wait (friends arrive), iv-one, iv-two, iv-many,
/// iv-full, iv-qr, iv-soon, iv-expired, iv-withdrawn, iv-withdrawn-empty, iv-new, loading, error, iv-not-open. Friend: iv-open,
/// iv-joined, iv-many, iv-full, iv-unusable, iv-blocked, signed-out, loading, error, iv-not-open.
@MainActor
final class Studio2InviteSample: Studio2InviteSource {
    let state: String
    private var generator = SystemRandomNumberGenerator()
    private var code: String
    private var withdrawn = false
    private var runOut = false

    init(state: String) {
        self.state = state
        code = state == "iv-new" ? "4XT8PN" : "7K2M9Q"
        withdrawn = state.hasPrefix("iv-withdrawn")
        runOut = state == "iv-expired"
    }

    static let author = Studio2InviteFriend(id: "a", name: "林然")
    static let crowd: [Studio2InviteFriend] = {
        let names = "乔乔 周也 小满 阿北 小鹿 子墨 一禾 安安 春生 青青 大宇 米粒 夏至 远山 南风 若溪 木木 星河 晚晴 知秋 小山 白露 石头 阿杰 糖糖 冬冬 叶子 晓雨 小麦 半夏 西西 乐乐 果果 京京 小舟 嘉禾"
        return names.split(separator: " ").enumerated().map { Studio2InviteFriend(id: "f\($0.offset + 1)", name: String($0.element)) }
    }()

    private func crowd(_ n: Int) -> [Studio2InviteFriend] { Array(Self.crowd.prefix(n)) }
    /// The sample story's cover, bundled in CheinAssets (the same picture studio2-versions shows).
    private static let cover = URL(string: "fe-night.jpg")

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
        let now = Date()
        let ends = state == "iv-soon" ? now.addingTimeInterval(3600) : state == "iv-expired" ? now.addingTimeInterval(-3600) : Calendar.current.date(byAdding: .day, value: Studio2InviteRules.expiresInDays, to: now) ?? now
        var lobby = Studio2InviteLobby(storyTitle: "雨夜的来信", version: 4, coverURL: Self.cover, author: Self.author, code: code, expiresAt: ends)
        switch state {
        case "iv-one", "iv-qr", "iv-new", "iv-soon", "iv-expired", "iv-withdrawn": lobby.friends = crowd(1)
        case "iv-two": lobby.friends = crowd(2)
        case "iv-many": lobby.friends = crowd(12)
        case "iv-full": lobby.friends = crowd(Studio2InviteRules.maxTesters)
        default: break
        }
        if withdrawn { lobby.withdraw() }
        return .loaded(lobby)
    }

    func arrivals(code: String) -> AsyncStream<Studio2InviteFriend> {
        guard state == "normal" || state == "iv-wait" else { return AsyncStream { $0.finish() } }
        let first = Self.crowd[0], second = Self.crowd[1]
        return AsyncStream { continuation in
            let task = Task {
                try? await Task.sleep(for: .milliseconds(1600))
                continuation.yield(first)
                try? await Task.sleep(for: .milliseconds(2000))
                continuation.yield(second)
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    func withdraw(code: String) async -> Bool {
        withdrawn = true
        return true
    }

    func renew(draftID: String) async -> Studio2InviteRenewal? {
        // Withdrawn, or run out (iv-expired): a new code.
        if withdrawn || runOut {
            var next: String
            repeat { next = Studio2InviteCode.make(using: &generator) } while next == code
            code = next
            withdrawn = false
            runOut = false
        }
        let ends = Calendar.current.date(byAdding: .day, value: Studio2InviteRules.expiresInDays, to: Date()) ?? Date()
        return Studio2InviteRenewal(code: code, expiresAt: ends)
    }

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
        case "iv-unusable": return .unusable
        case "iv-blocked": return .blocked
        default: break
        }
        var invitation = Studio2InviteInvitation(code: "7K2M9Q", author: Self.author, storyTitle: "雨夜的来信", chapters: 4,
                                                 walkKilometres: 1.5, coverURL: Self.cover, inside: [Self.author] + crowd(1))
        switch state {
        case "iv-joined": invitation.joined = true
        case "iv-many": invitation.inside = [Self.author] + crowd(12)
        case "iv-full": invitation.inside = [Self.author] + crowd(Studio2InviteRules.maxTesters)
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
    /// The page's clock: ticks each minute, and exactly when the code runs out, so the card switches to 已过期 by itself.
    @Published private(set) var now = Date()

    let draftID: String
    private let state: String
    private let source: any Studio2InviteSource
    private var listening: Task<Void, Never>?
    private var clock: Task<Void, Never>?
    /// Bumped by every change the author makes to the code (收回, 延长, 换一个新码), so an older read cannot put
    /// the old code back on the card.
    private var edits = 0

    /// Withdrawn or run out: copy, QR and share are off, and the one action is 换一个新码.
    var isDead: Bool { lobby?.isDead(now: now) ?? false }
    var isExpired: Bool { lobby?.isExpired(now: now) ?? false }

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
            now = Date()
            flipped = state == "iv-qr" && !isDead
            phase = .ready
            listen()
            tick()
        case .notOpen: phase = .notOpen
        case .signedOut: phase = .signedOut
        case .failed, .unusable, .blocked: phase = .failed
        }
    }

    /// Back in the front: friends only arrive through the stream, which may have ended while the app was away, so
    /// the group is read again (quietly: the card stays on screen; a failed read keeps what is shown).
    func refresh() async {
        guard phase == .ready, !working, !starting else { return }
        let asked = edits
        if case .loaded(let value) = await source.lobby(draftID: draftID), asked == edits, !working {
            lobby = value
            now = Date()
            if isDead { flipped = false }
            listen()
            tick()
        }
    }

    func stop() {
        listening?.cancel()
        listening = nil
        clock?.cancel()
        clock = nil
    }

    private func tick() {
        clock?.cancel()
        clock = Task { [weak self] in
            while !Task.isCancelled {
                // The next minute, or the moment the code runs out if that comes first.
                let untilEnd = (self?.lobby?.expiresAt.timeIntervalSinceNow ?? 60) + 0.5
                let wait = untilEnd > 0 ? min(60, untilEnd) : 60
                try? await Task.sleep(for: .seconds(wait))
                guard let self, !Task.isCancelled else { return }
                self.now = Date()
                if self.isDead { self.flipped = false }
            }
        }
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
        guard let lobby, lobby.canShare(now: Date()) else { return }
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
        edits += 1
        defer { working = false }
        if await source.withdraw(code: code) {
            lobby?.withdraw()
            flipped = false
            stop()
        } else {
            notice = CheinCopy(zh: "未成功，请重试", en: "Failed. Try again")
        }
    }

    /// 延长 while the code is live (same code, later end); 换一个新码 after 收回 or once it has run out.
    func renew() async {
        guard let before = lobby, !working else { return }
        working = true
        edits += 1
        defer { working = false }
        let dead = before.isDead(now: Date())
        if let renewal = await source.renew(draftID: draftID), lobby?.apply(renewal, now: Date()) == true {
            now = Date()
            if lobby?.code != before.code || dead { listen() }
            tick()
        } else {
            notice = dead
                ? CheinCopy(zh: "未成功，请重试", en: "Failed. Try again")
                : CheinCopy(zh: "未成功，请重试", en: "Failed. Try again")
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
        notice = CheinCopy(zh: "未成功，请重试", en: "Failed. Try again")
        return false
    }
}

@MainActor
final class Studio2InviteJoinModel: ObservableObject {
    enum Phase: Equatable {
        case loading
        case ready
        case notOpen
        /// 这个码不能用了: wrong, expired or withdrawn (one server answer).
        case unusable
        /// 尝试次数过多: 15 minutes before the next try.
        case blocked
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

    /// The Debug sample shows its states without a link; every other source needs a valid code.
    private var sampleCode: String? {
        #if DEBUG
        if source is Studio2InviteSample { return "" }
        #endif
        return nil
    }

    func load() async {
        phase = .loading
        // A link without a valid code never reaches the server: it would be a wasted request and could count towards
        // the five wrong tries. Debug samples ignore the code.
        guard let asked = code ?? sampleCode else {
            phase = .unusable
            return
        }
        switch await source.invitation(code: asked) {
        case .loaded(let value):
            invitation = value
            phase = .ready
        case .notOpen: phase = .notOpen
        case .unusable: phase = .unusable
        case .blocked: phase = .blocked
        case .signedOut, .failed: phase = .failed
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
        case .unusable: phase = .unusable
        case .blocked: phase = .blocked
        case .signedOut: invitation.signedIn = false
        case .notOpen:
            phase = .notOpen
        case .failed:
            notice = CheinCopy(zh: "未成功，请重试", en: "Failed. Try again")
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
            notice = CheinCopy(zh: "未成功，请重试", en: "Failed. Try again")
        }
    }
}
