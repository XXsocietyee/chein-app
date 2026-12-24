import Foundation

/// 照片落定以后停不停。照 core.js：pass 走到头停住，按了「盖章」才接着盖；走完过的护照重看就不停。
struct SRPassportGate: Equatable {
    /// 停在这一刻：照片都落定，章的影子还没下来。
    static let at = SRPassportTimes.Pass.long
    /// 「盖章」和「回到票夹」在同一个位置。减弱动态时后一颗马上就出来，这么多秒以内的第二下不算。
    static let calm = 0.6

    private(set) var isHeld = false, isPassed: Bool
    private var pressed: Double?

    init(isSealed: Bool) { isPassed = isSealed }

    /// 想走到 next，实际走到哪。停着的时候再怎么叫都还是那一刻。
    mutating func step(to next: Double) -> Double {
        guard !isPassed, next >= Self.at else { return next }
        isHeld = true
        return Self.at
    }
    /// 按下「盖章」。没停着、已经按过，都不算。now 是秒。
    mutating func press(at now: Double) -> Bool {
        guard isHeld else { return false }
        isHeld = false; isPassed = true; pressed = now
        return true
    }
    func mayLeave(at now: Double) -> Bool { pressed.map { now - $0 >= Self.calm } ?? true }
}

/// 哪几本护照走完过，记在这台手机上。没有 key（没登录、没有局号）就不记，每次都停。
struct SRPassportSeals {
    private let defaults: UserDefaults
    init(_ defaults: UserDefaults = .standard) { self.defaults = defaults }
    private func name(_ key: String) -> String { "story.passport." + key }
    func has(_ key: String?) -> Bool { key.map { defaults.bool(forKey: name($0)) } ?? false }
    func add(_ key: String?) { if let key { defaults.set(true, forKey: name(key)) } }
}
