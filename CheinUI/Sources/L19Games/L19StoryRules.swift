import Foundation

// Story-game rules for the theme world: seeded D20 checks, the backpack, station item gates, chapter carry-over and the
// narrator's place in the story. Pure Swift (Foundation only, no SwiftUI, no clock, no global random): every result is
// a function of the rules, the progress and the seed, so it is unit-tested and a run resumes exactly after a kill.

// MARK: - Seed and rolls

/// The seed every roll of one run is drawn from. Online it comes from the server (the run's seed string), so the same
/// run rolls the same numbers on every device and after a reinstall; the DEBUG fixture world uses `fixture`.
public struct L19Seed: Codable, Hashable, Sendable {
    public let value: UInt64

    public init(_ value: UInt64) { self.value = value }

    /// A server-provided seed string, hashed with FNV-1a 64 (stable across platforms and app versions).
    public init(server: String) {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in server.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x0000_0100_0000_01b3
        }
        value = hash
    }

    /// The DEBUG fixture world's local seed (`--fixture-world`): testers get the same rolls on every launch.
    public static let fixture = L19Seed(0x1224_0D20)
}

/// SplitMix64: small, fast, and identical on every platform.
struct L19SplitMix: RandomNumberGenerator {
    private var state: UInt64

    init(_ seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state = state &+ 0x9e37_79b9_7f4a_7c15
        var z = state
        z = (z ^ (z >> 30)) &* 0xbf58_476d_1ce4_e5b9
        z = (z ^ (z >> 27)) &* 0x94d0_49bb_1331_11eb
        return z ^ (z >> 31)
    }
}

public enum L19Dice {
    /// The natural d20 for `checkID`'s `attempt`-th roll (0-based) in the run seeded by `seed`. Each roll has its own
    /// stream, so it does not depend on which other checks were rolled before it or in which order.
    public static func d20(seed: L19Seed, checkID: String, attempt: Int) -> Int {
        let key = L19Seed(server: checkID).value
        var rng = L19SplitMix(seed.value ^ key ^ (UInt64(truncatingIfNeeded: attempt) &* 0x9e37_79b9_7f4a_7c15))
        // Explicit rejection sampling (not `Int.random(in:using:)`, whose algorithm is a library detail), so the server
        // and every app version map a seed to the same face.
        let limit = UInt64.max - UInt64.max % 20
        while true {
            let draw = rng.next()
            if draw < limit { return Int(draw % 20) + 1 }
        }
    }
}

// MARK: - Checks

public enum L19CheckOutcome: String, Codable, Sendable, CaseIterable {
    case criticalSuccess
    case success
    case failure
    case criticalFailure

    public var passed: Bool { self == .criticalSuccess || self == .success }
}

/// One bonus that went into a roll: an item in the backpack or the player's role.
public struct L19Modifier: Codable, Hashable, Sendable {
    public enum Source: Codable, Hashable, Sendable {
        case item(String)
        case role(String)
    }

    public let source: Source
    public let value: Int

    public init(source: Source, value: Int) {
        self.source = source
        self.value = value
    }
}

/// A D20 check: roll + modifiers against `target`. A natural 20 always succeeds and a natural 1 always fails (owner
/// decision 19); each outcome can lead to its own scene (`scenes`), critical outcomes falling back to the plain one.
public struct L19Check: Codable, Hashable, Sendable {
    public let id: String
    public let target: Int
    /// What the check tests ("climb", "talk"…); items and roles give bonuses per tag, `*` applies to every check.
    public let tag: String
    public let scenes: [L19CheckOutcome: String]

    public init(id: String, target: Int, tag: String, scenes: [L19CheckOutcome: String] = [:]) {
        self.id = id
        self.target = target
        self.tag = tag
        self.scenes = scenes
    }

    public func scene(for outcome: L19CheckOutcome) -> String? {
        if let scene = scenes[outcome] { return scene }
        switch outcome {
        case .criticalSuccess: return scenes[.success]
        case .criticalFailure: return scenes[.failure]
        case .success, .failure: return nil
        }
    }

    /// The bonuses the backpack and the role give this check, items in backpack order, each item counted once.
    public func modifiers(backpack: L19Backpack, rules: L19StoryRules) -> [L19Modifier] {
        var out: [L19Modifier] = []
        var seen: Set<String> = []
        for id in backpack.items where seen.insert(id).inserted {
            if let bonus = rules.items[id]?.bonus(for: tag), bonus != 0 {
                out.append(L19Modifier(source: .item(id), value: bonus))
            }
        }
        if let role = rules.role, let bonus = role.bonus(for: tag), bonus != 0 {
            out.append(L19Modifier(source: .role(role.id), value: bonus))
        }
        return out
    }

    public func resolve(natural: Int, modifiers: [L19Modifier], attempt: Int = 0) -> L19CheckResult {
        let total = natural + modifiers.reduce(0) { $0 + $1.value }
        let outcome: L19CheckOutcome
        if natural >= 20 { outcome = .criticalSuccess }
        else if natural <= 1 { outcome = .criticalFailure }
        else { outcome = total >= target ? .success : .failure }
        return L19CheckResult(checkID: id, attempt: attempt, natural: natural, modifiers: modifiers, total: total, target: target, outcome: outcome, scene: scene(for: outcome))
    }
}

public struct L19CheckResult: Codable, Hashable, Sendable {
    public let checkID: String
    public let attempt: Int
    public let natural: Int
    public let modifiers: [L19Modifier]
    public let total: Int
    public let target: Int
    public let outcome: L19CheckOutcome
    /// The scene this outcome leads to, nil when the check has none for it.
    public let scene: String?

    public var bonus: Int { total - natural }
}

// MARK: - Items, roles, stations

public struct L19ItemDef: Codable, Hashable, Sendable {
    public let id: String
    public let zh: String
    public let en: String
    /// Check bonuses per tag while the item is in the backpack; `*` applies to every check.
    public let bonuses: [String: Int]
    /// Can be used up from the backpack (food, tea…); keys and clues are not.
    public let consumable: Bool

    public init(id: String, zh: String, en: String, bonuses: [String: Int] = [:], consumable: Bool = false) {
        self.id = id
        self.zh = zh
        self.en = en
        self.bonuses = bonuses
        self.consumable = consumable
    }

    func bonus(for tag: String) -> Int? {
        let sum = (bonuses[tag] ?? 0) + (tag == "*" ? 0 : bonuses["*"] ?? 0)
        return sum == 0 ? nil : sum
    }
}

public struct L19Role: Codable, Hashable, Sendable {
    public let id: String
    public let bonuses: [String: Int]

    public init(id: String, bonuses: [String: Int]) {
        self.id = id
        self.bonuses = bonuses
    }

    func bonus(for tag: String) -> Int? {
        let sum = (bonuses[tag] ?? 0) + (tag == "*" ? 0 : bonuses["*"] ?? 0)
        return sum == 0 ? nil : sum
    }
}

/// What one station gives and asks for.
public struct L19StationRule: Codable, Hashable, Sendable {
    public let stationID: String
    /// Items given when the station is completed (after a check, only when it passed unless `grantsOnFail`).
    public let grants: [String]
    /// Items that must be in the backpack before the station opens.
    public let requires: [String]
    /// The required items are used up when the station is completed.
    public let consumesRequired: Bool
    public let check: L19Check?
    /// A critical success gives this extra item.
    public let criticalBonus: String?
    public let grantsOnFail: Bool

    public init(stationID: String, grants: [String] = [], requires: [String] = [], consumesRequired: Bool = false,
                check: L19Check? = nil, criticalBonus: String? = nil, grantsOnFail: Bool = true) {
        self.stationID = stationID
        self.grants = grants
        self.requires = requires
        self.consumesRequired = consumesRequired
        self.check = check
        self.criticalBonus = criticalBonus
        self.grantsOnFail = grantsOnFail
    }
}

public struct L19StoryRules: Codable, Hashable, Sendable {
    public let items: [String: L19ItemDef]
    public let stations: [String: L19StationRule]
    public let role: L19Role?
    /// Backpack slots (the prototype bag shows 9).
    public let capacity: Int

    public init(items: [L19ItemDef], stations: [L19StationRule], role: L19Role? = nil, capacity: Int = 9) {
        self.items = Dictionary(items.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        self.stations = Dictionary(stations.map { ($0.stationID, $0) }, uniquingKeysWith: { first, _ in first })
        self.role = role
        self.capacity = capacity
    }
}

// MARK: - Backpack

public struct L19Backpack: Codable, Hashable, Sendable {
    /// Item ids in the order they were received; the same item can be held more than once.
    public private(set) var items: [String] = []
    public let capacity: Int

    public init(capacity: Int = 9, items: [String] = []) {
        self.capacity = capacity
        self.items = Array(items.prefix(capacity))
    }

    public var isFull: Bool { items.count >= capacity }

    public func contains(_ id: String) -> Bool { items.contains(id) }

    /// Adds `id`; false when the backpack is full.
    @discardableResult
    public mutating func add(_ id: String) -> Bool {
        guard !isFull else { return false }
        items.append(id)
        return true
    }

    /// Removes one `id` (the oldest); false when it is not held.
    @discardableResult
    public mutating func remove(_ id: String) -> Bool {
        guard let index = items.firstIndex(of: id) else { return false }
        items.remove(at: index)
        return true
    }
}

public enum L19Gate: Hashable, Sendable {
    case open
    case missing([String])
    case done
    case unknown
}

public enum L19StoryError: Error, Equatable {
    case unknownStation
    case alreadyDone
    case missing([String])
    /// The station has a check and no roll was made for it yet.
    case notRolled
    case notConsumable
    case notHeld
}

/// What completing a station did.
public struct L19Completion: Hashable, Sendable {
    public let stationID: String
    public let granted: [String]
    /// Items that did not fit (backpack full).
    public let overflow: [String]
    public let consumed: [String]
    public let check: L19CheckResult?
}

// MARK: - Narration

/// One narrated line (a station's story paragraph). Narration is content audio: it runs only when the player turned
/// narration on, uses the ambient audio category (the Ring/Silent switch mutes it), and always shows its caption.
public struct L19NarrationLine: Codable, Hashable, Sendable {
    public let stationID: String
    public let index: Int
    public let zh: String
    public let en: String

    public init(stationID: String, index: Int, zh: String, en: String) {
        self.stationID = stationID
        self.index = index
        self.zh = zh
        self.en = en
    }
}

/// The narrator's queue across stations: lines are appended as stations open, so the narration carries on from one
/// station to the next instead of restarting; pause keeps the place, and the place survives a kill.
public struct L19NarrationTrack: Codable, Hashable, Sendable {
    public private(set) var lines: [L19NarrationLine] = []
    /// Index of the line being read (== lines.count when everything queued has been read).
    public private(set) var position = 0
    public private(set) var paused = false

    public init() {}

    public var current: L19NarrationLine? { lines.indices.contains(position) ? lines[position] : nil }
    public var finished: Bool { position >= lines.count }

    /// Queues a station's lines once; a station already queued (read or not) is not queued again.
    public mutating func enqueue(_ new: [L19NarrationLine]) {
        guard let station = new.first?.stationID, !lines.contains(where: { $0.stationID == station }) else { return }
        lines.append(contentsOf: new.filter { !$0.zh.isEmpty || !$0.en.isEmpty })
    }

    /// The current line finished; move to the next one (also across stations).
    public mutating func advance() {
        guard position < lines.count else { return }
        position += 1
    }

    public mutating func pause() { paused = true }
    public mutating func resume() { paused = false }

    /// Splits a story text into narrated lines (one per paragraph / sentence group).
    public static func lines(stationID: String, zh: String, en: String) -> [L19NarrationLine] {
        func split(_ text: String) -> [String] {
            text.components(separatedBy: "\n").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        }
        let zhParts = split(zh)
        let enParts = split(en)
        let count = max(zhParts.count, enParts.count)
        return (0..<count).map { i in
            L19NarrationLine(stationID: stationID, index: i, zh: i < zhParts.count ? zhParts[i] : "", en: i < enParts.count ? enParts[i] : "")
        }
    }
}

/// What the narrator does right now.
public enum L19NarrationOutput: Hashable, Sendable {
    case off
    /// Speak the line and show its caption.
    case speak(L19NarrationLine)
    /// Paused: keep the caption of the line, no audio.
    case holding(L19NarrationLine)
    case idle
}

extension L19NarrationTrack {
    public func output(enabled: Bool) -> L19NarrationOutput {
        guard enabled else { return .off }
        guard let line = current else { return .idle }
        return paused ? .holding(line) : .speak(line)
    }
}

// MARK: - Progress

/// The whole state of one story run. Codable: it is saved after every change and restored on launch, so a run
/// killed mid-station resumes with the same backpack, chapter, rolls and narration place.
public struct L19StoryProgress: Codable, Hashable, Sendable {
    public static let version = 1

    public var formatVersion = L19StoryProgress.version
    public let themeID: String
    public let seed: L19Seed
    public private(set) var chapter = 0
    /// Completed stations, in order.
    public private(set) var done: [String] = []
    public private(set) var backpack: L19Backpack
    /// Rolls made per check (the next roll is attempt `attempts[id]`).
    public private(set) var attempts: [String: Int] = [:]
    /// The last roll per station (kept so a resumed run shows the same result, never a re-roll).
    public private(set) var rolls: [String: L19CheckResult] = [:]
    /// The scene each station's check led to.
    public private(set) var scenes: [String: String] = [:]
    public var narration = L19NarrationTrack()

    public init(themeID: String, seed: L19Seed, capacity: Int = 9) {
        self.themeID = themeID
        self.seed = seed
        self.backpack = L19Backpack(capacity: capacity)
    }

    public func isDone(_ stationID: String) -> Bool { done.contains(stationID) }

    public func gate(_ stationID: String, rules: L19StoryRules) -> L19Gate {
        if isDone(stationID) { return .done }
        guard let rule = rules.stations[stationID] else { return .unknown }
        let missing = rule.requires.filter { !backpack.contains($0) }
        return missing.isEmpty ? .open : .missing(missing)
    }

    /// The modifiers the station's check would get now.
    public func modifiers(for stationID: String, rules: L19StoryRules) -> [L19Modifier] {
        guard let check = rules.stations[stationID]?.check else { return [] }
        return check.modifiers(backpack: backpack, rules: rules)
    }

    /// Rolls the station's check (a retry is the next attempt, so it is a new but still reproducible number).
    public mutating func roll(_ stationID: String, rules: L19StoryRules) throws -> L19CheckResult {
        guard let rule = rules.stations[stationID], let check = rule.check else { throw L19StoryError.unknownStation }
        guard !isDone(stationID) else { throw L19StoryError.alreadyDone }
        if case .missing(let ids) = gate(stationID, rules: rules) { throw L19StoryError.missing(ids) }
        let attempt = attempts[check.id, default: 0]
        let natural = L19Dice.d20(seed: seed, checkID: check.id, attempt: attempt)
        let result = check.resolve(natural: natural, modifiers: check.modifiers(backpack: backpack, rules: rules), attempt: attempt)
        attempts[check.id] = attempt + 1
        rolls[stationID] = result
        return result
    }

    /// A free-standing check that belongs to no station (the kit gallery's D20): same seed, its own attempts.
    public mutating func roll(_ check: L19Check, rules: L19StoryRules?) -> L19CheckResult {
        let attempt = attempts[check.id, default: 0]
        let natural = L19Dice.d20(seed: seed, checkID: check.id, attempt: attempt)
        let mods = rules.map { check.modifiers(backpack: backpack, rules: $0) } ?? []
        attempts[check.id] = attempt + 1
        return check.resolve(natural: natural, modifiers: mods, attempt: attempt)
    }

    /// Completes the station: uses up required items, records the check's scene, gives the station's items.
    @discardableResult
    public mutating func complete(_ stationID: String, rules: L19StoryRules) throws -> L19Completion {
        guard let rule = rules.stations[stationID] else { throw L19StoryError.unknownStation }
        guard !isDone(stationID) else { throw L19StoryError.alreadyDone }
        if case .missing(let ids) = gate(stationID, rules: rules) { throw L19StoryError.missing(ids) }
        let result = rolls[stationID]
        if rule.check != nil, result == nil { throw L19StoryError.notRolled }
        var consumed: [String] = []
        if rule.consumesRequired {
            for id in rule.requires {
                if backpack.remove(id) { consumed.append(id) }
            }
        }
        var gifts: [String] = []
        if result?.outcome.passed ?? true || rule.grantsOnFail { gifts = rule.grants }
        if result?.outcome == .criticalSuccess, let extra = rule.criticalBonus { gifts.append(extra) }
        var granted: [String] = []
        var overflow: [String] = []
        for id in gifts {
            if backpack.add(id) { granted.append(id) } else { overflow.append(id) }
        }
        if let scene = result?.scene { scenes[stationID] = scene }
        done.append(stationID)
        return L19Completion(stationID: stationID, granted: granted, overflow: overflow, consumed: consumed, check: result)
    }

    /// Uses up a consumable item.
    public mutating func use(_ itemID: String, rules: L19StoryRules) throws {
        guard backpack.contains(itemID) else { throw L19StoryError.notHeld }
        guard rules.items[itemID]?.consumable == true else { throw L19StoryError.notConsumable }
        backpack.remove(itemID)
    }

    public mutating func drop(_ itemID: String) throws {
        guard backpack.remove(itemID) else { throw L19StoryError.notHeld }
    }

    /// Moves to another chapter. The backpack, done stations, rolls and narration place carry over.
    public mutating func enterChapter(_ index: Int) {
        chapter = max(0, index)
    }

    // MARK: Saving

    public func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(self)
    }

    /// Restores a saved run; nil when the data is from another format version, another theme or unreadable.
    public static func restore(_ data: Data, themeID: String) -> L19StoryProgress? {
        guard let progress = try? JSONDecoder().decode(L19StoryProgress.self, from: data),
              progress.formatVersion == version, progress.themeID == themeID else { return nil }
        return progress
    }
}
