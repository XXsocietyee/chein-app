import Foundation

/// 撞满以后怎么跟服务器说。回几颗由服务器定；同一个 seq 发几遍都只算一次。
struct SRHealSession: Equatable, Sendable {
    enum Phase: String, Sendable { case playing, submitting, retry, finished }
    /// what：hp、sta，两样都归零就是 all。
    enum Effect: Equatable, Sendable { case submit(what: String, seq: Int), refetchState, close }

    let what: String, seq: Int
    private(set) var phase = Phase.playing
    private var isRefetching = false

    /// heals 是服务器给的各恢复过几次。
    init(stats: [DGStat], healsHp: Int, healsStamina: Int) {
        let both = stats.contains(.hp) && stats.contains(.stamina)
        what = both ? "all" : stats.contains(.stamina) ? "sta" : "hp"
        seq = both ? healsHp + healsStamina : stats.contains(.stamina) ? healsStamina : healsHp
    }

    /// 撞满了；或者没问到以后玩家点了重试。
    mutating func submit() -> [Effect] {
        guard phase == .playing || phase == .retry else { return [] }
        phase = .submitting; isRefetching = false
        return [.submit(what: what, seq: seq)]
    }
    mutating func accepted() -> [Effect] { finish() }
    /// 断网：先取一次状态，也许已经补上了。连状态也取不到，就留在这一屏等重试。
    mutating func failed() -> [Effect] {
        guard phase == .submitting else { return [] }
        if isRefetching { phase = .retry; return [] }
        isRefetching = true
        return [.refetchState]
    }
    mutating func stateFetched(stillZero: Bool) -> [Effect] {
        guard phase != .finished else { return [] }
        if !stillZero { return finish() }
        if phase == .submitting { phase = .retry }
        return []
    }
    private mutating func finish() -> [Effect] {
        guard phase != .finished else { return [] }
        phase = .finished
        return [.close]
    }
}
