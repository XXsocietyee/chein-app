import Foundation

/// U04-04 reading resume (mini-program `story-resume.js` `pos`). Where the reader was in a
/// chapter, per account + namespace + run scope + content identity + chapter. It stores a
/// segment id only (no text), is never sent anywhere and is not progress: arrival, completion
/// and rewards stay server facts. A missing identity stores and reads nothing.
public struct ChapterReadingPositionStore {
    static let prefix = "cy.chapterRead.v1:"
    static let limit = 40
    private let defaults: UserDefaults
    public init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    /// `runIdentity` is `PlayExperienceCoordinator.identity`; `contentVersion` nil (unknown) does not store.
    public static func key(runIdentity: String?, contentVersion: String?, chapterID: Int) -> String? {
        guard let runIdentity, !runIdentity.isEmpty, let contentVersion, !contentVersion.isEmpty, chapterID > 0 else { return nil }
        return prefix + runIdentity + "|" + contentVersion + "|" + String(chapterID)
    }
    public func read(_ key: String?) -> String? {
        guard let key else { return nil }
        return defaults.string(forKey: key)
    }
    public func save(_ segmentID: String, key: String?) {
        guard let key, !segmentID.isEmpty, segmentID.utf8.count <= 128, read(key) != segmentID else { return }
        defaults.set(segmentID, forKey: key)
        var order = defaults.stringArray(forKey: Self.prefix + "order") ?? []
        order.removeAll { $0 == key }; order.append(key)
        // Bounded: the oldest chapters drop first.
        while order.count > Self.limit { defaults.removeObject(forKey: order.removeFirst()) }
        defaults.set(order, forKey: Self.prefix + "order")
    }
    /// MP story-resume.js `gates`: chapters whose opening gate this run has already shown. Kept per run and content
    /// version (the same key), so a re-entry does not replay the gate; a new run starts clean.
    public func gateSeen(_ key: String?) -> Bool {
        guard let key else { return false }
        return defaults.bool(forKey: key + "|gate")
    }
    public func markGateSeen(_ key: String?) {
        guard let key, !gateSeen(key) else { return }
        let gateKey = key + "|gate"
        defaults.set(true, forKey: gateKey)
        var order = defaults.stringArray(forKey: Self.prefix + "order") ?? []
        order.removeAll { $0 == gateKey }; order.append(gateKey)
        while order.count > Self.limit * 2 { defaults.removeObject(forKey: order.removeFirst()) }
        defaults.set(order, forKey: Self.prefix + "order")
    }
    /// Once-per-run reader moments, remembered with the reading positions (MP story-resume.js per-run flags):
    /// `stats` is the 初始状态 page (index.js:4645-4651), `boot` the opening black-line sweep (index.js:4858-4877).
    public static func runOnceKey(runIdentity: String?, flag: String) -> String? {
        guard let runIdentity, !runIdentity.isEmpty, !flag.isEmpty else { return nil }
        return prefix + runIdentity + "|" + flag
    }
    /// An unknown run counts as seen, so nothing replays for it.
    public func runOnceSeen(runIdentity: String?, flag: String) -> Bool {
        guard let key = Self.runOnceKey(runIdentity: runIdentity, flag: flag) else { return true }
        return defaults.bool(forKey: key)
    }
    public func markRunOnceSeen(runIdentity: String?, flag: String) {
        guard let key = Self.runOnceKey(runIdentity: runIdentity, flag: flag), !defaults.bool(forKey: key) else { return }
        defaults.set(true, forKey: key)
        var order = defaults.stringArray(forKey: Self.prefix + "order") ?? []
        order.removeAll { $0 == key }; order.append(key)
        while order.count > Self.limit * 2 { defaults.removeObject(forKey: order.removeFirst()) }
        defaults.set(order, forKey: Self.prefix + "order")
    }
    /// Segment to scroll back to: only one still rendered, and never the very first (stay at the top).
    public static func resumeTarget(saved: String?, rendered: [String]) -> String? {
        guard let saved, let index = rendered.firstIndex(of: saved), index > 0 else { return nil }
        return saved
    }
}
