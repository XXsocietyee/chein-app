import Foundation

// 要等服务器的三件事（到站、交答案、要提示）怎么等。不碰界面，也不猜结果：到没到、对没对只听回话。

/// 谁的哪一局。回话来的时候换了局，那份回话不要。
public struct StoryRunKey: Equatable, Sendable {
    public var account: String?, run: String?
    public init(account: String?, run: String?) { self.account = account; self.run = run }
    /// 有一边还不知道，不算换：头一次交答案以后才有局号。
    public func isSame(_ other: StoryRunKey) -> Bool {
        func agrees(_ a: String?, _ b: String?) -> Bool { a == nil || b == nil || a == b }
        return agrees(account, other.account) && agrees(run, other.run)
    }
}

/// 等的时候按钮是什么样子。
public enum StoryWaitLook: Equatable, Sendable {
    /// 刚发出去，还看不出在等。
    case sent
    /// 按钮里出安静的等待。
    case waiting
    /// 太久了，给「再试一次」。
    case again
}

/// 发出去还没了结的事，一件一个编号。同一件事在路上时再来，只等同一个结果，不再发。
public struct StoryErrands<Value: Sendable>: Sendable {
    /// 多久没回才出等待。
    public static var quiet: Double { 0.6 }
    /// 多久没回给「再试一次」。
    public static var limit: Double { 8 }

    public enum Ask: Sendable {
        case send(Int)
        case join(Int)
        /// 「再试一次」以前结果已经回来了，直接用，不再发。
        case have(Value)
    }
    public enum Back: Equatable, Sendable { case give, hold, drop }

    private struct Trip: Sendable { var ticket: Int, run: StoryRunKey, askedAt: Double, value: Value? }
    private var trips: [String: Trip] = [:]
    private var last = 0

    public init() {}

    public mutating func ask(_ key: String, run: StoryRunKey, now: Double) -> Ask {
        if var trip = trips[key], trip.run.isSame(run) {
            if let value = trip.value { trips[key] = nil; return .have(value) }
            // 过了时限点的才从头等；还没到就点的不往后推
            if now - trip.askedAt >= Self.limit { trip.askedAt = now; trips[key] = trip }
            return .join(trip.ticket)
        }
        last += 1
        trips[key] = Trip(ticket: last, run: run, askedAt: now, value: nil)
        return .send(last)
    }

    /// 回来了。没人在等、又值得留的先收着，等玩家点「再试一次」；换了局、离开过的不要。
    public mutating func back(_ ticket: Int, _ value: Value, run: StoryRunKey, isWaited: Bool, keeps: Bool) -> Back {
        guard let key = trips.first(where: { $0.value.ticket == ticket })?.key, let trip = trips[key] else { return .drop }
        guard trip.run.isSame(run) else { trips[key] = nil; return .drop }
        if !isWaited, keeps { trips[key]?.value = value; return .hold }
        trips[key] = nil
        return isWaited ? .give : .drop
    }

    public func isOut(_ ticket: Int) -> Bool { trips.values.contains { $0.ticket == ticket && $0.value == nil } }

    /// 没有这件事、已经了结了是 nil。
    public func look(_ key: String, now: Double) -> StoryWaitLook? {
        guard let trip = trips[key], trip.value == nil else { return nil }
        let waited = now - trip.askedAt
        return waited >= Self.limit ? .again : waited >= Self.quiet ? .waiting : .sent
    }

    public mutating func leave() { trips = [:] }
}

/// 把上面的规则接到真的等待上。一种事用一个。
@MainActor public final class StoryErrandDesk<Value: Sendable> {
    public typealias Look = @MainActor (StoryWaitLook?) -> Void
    private var errands = StoryErrands<Value>()
    private var waiters: [Int: [CheckedContinuation<Value?, Never>]] = [:]
    private var looks: [Int: Look] = [:]
    private var timers: [Int: Task<Void, Never>] = [:]
    private let clock: @MainActor () -> Double, pause: @MainActor (Double) async -> Void

    public init(clock: @escaping @MainActor () -> Double = { ProcessInfo.processInfo.systemUptime },
                pause: @escaping @MainActor (Double) async -> Void = { seconds in do { try await Task.sleep(for: .seconds(seconds)) } catch {} }) {
        self.clock = clock; self.pause = pause
    }

    /// 回 nil：到时限还没回，或者离开了、换了局。
    /// - key: 同一次提交用同一个，重来时不多发。
    /// - place: 回来那一刻是谁的哪一局。
    /// - keeps: 过了时限才回来的这一份，要不要留到玩家点「再试一次」。
    public func run(_ key: String, place: @escaping @MainActor () -> StoryRunKey, keeps: @escaping @MainActor (Value) -> Bool,
                    look: @escaping Look = { _ in }, _ work: @escaping @MainActor () async -> Value) async -> Value? {
        let ticket: Int
        switch errands.ask(key, run: place(), now: clock()) {
        case .have(let value): look(nil); return value
        case .join(let old): ticket = old
        case .send(let new):
            ticket = new
            Task { @MainActor in
                let value = await work()
                self.arrived(new, value, place(), keeps(value))
            }
        }
        looks[ticket] = look
        if timers[ticket] == nil { look(.sent); watch(ticket) }
        return await withCheckedContinuation { waiters[ticket, default: []].append($0) }
    }

    /// 离开、换局：在等的都不等了，后来回来的不要。
    public func leave() {
        errands.leave()
        for ticket in Array(Set(waiters.keys).union(looks.keys)) { settle(ticket, nil) }
    }

    private func watch(_ ticket: Int) {
        timers[ticket] = Task { @MainActor in
            await self.pause(StoryErrands<Value>.quiet)
            guard !Task.isCancelled, self.errands.isOut(ticket) else { return }
            self.looks[ticket]?(.waiting)
            await self.pause(StoryErrands<Value>.limit - StoryErrands<Value>.quiet)
            guard !Task.isCancelled, self.errands.isOut(ticket) else { return }
            self.timers[ticket] = nil
            self.looks[ticket]?(.again)
            self.give(ticket, nil)
        }
    }

    private func arrived(_ ticket: Int, _ value: Value, _ run: StoryRunKey, _ keeps: Bool) {
        let isWaited = waiters[ticket]?.isEmpty == false
        switch errands.back(ticket, value, run: run, isWaited: isWaited, keeps: keeps) {
        case .give: settle(ticket, value)
        case .drop: settle(ticket, nil)
        // 「再试一次」还在，点了马上有
        case .hold: looks[ticket] = nil
        }
    }

    private func settle(_ ticket: Int, _ value: Value?) {
        timers.removeValue(forKey: ticket)?.cancel()
        looks.removeValue(forKey: ticket)?(nil)
        give(ticket, value)
    }
    private func give(_ ticket: Int, _ value: Value?) { waiters.removeValue(forKey: ticket)?.forEach { $0.resume(returning: value) } }
}

/// 重读排成一队：不两个一起读。还没开始的那一个替后来的都读了。
@MainActor public final class StoryReread {
    private var next: Task<Void, Never>?, last: Task<Void, Never>?
    public init() {}
    public func run(_ work: @escaping @MainActor () async -> Void) async {
        if let next { return await next.value }
        let before = last
        let task = Task { @MainActor in
            await before?.value
            self.next = nil
            await work()
        }
        next = task; last = task
        await task.value
    }
}

/// 没开掷骰的局：题面先起来，判到哪了后到。到了怎么接。
public enum StoryLateProgress: Equatable, Sendable {
    /// 没有新的，接上就行，画面不动。
    case attach
    /// 判到一半了，玩家还没动手：照判到的样子换一份题面。
    case rebuild
    /// 玩家已经动手了，不换掉他摆的；交的时候再和服务器对次数。
    case keep
    /// 题收起来了：下次点开重新问。
    case forget
    /// 新题面做不了这一道，换现有的画面。
    case old

    public static func meet(needsOld: Bool, hasNews: Bool, isTouched: Bool, isShown: Bool) -> StoryLateProgress {
        if needsOld { return .old }
        if !hasNews { return .attach }
        if isTouched { return .keep }
        return isShown ? .rebuild : .forget
    }
}
