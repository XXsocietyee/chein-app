import Observation

/// 一局的状态放在这里，界面只读。一次只办一件事：上一件没回来，后面点的都不算。
@MainActor @Observable
public final class RunStore {
    public private(set) var snapshot: RunSnapshot?
    public private(set) var busy: RunAct?
    public private(set) var failure: RunFailure?
    public var run: RunState? { snapshot?.run }

    @ObservationIgnored private var service: any RunService
    /// 换账号、换局就加一；带着旧数字回来的回应都不要。
    @ObservationIgnored private var epoch = 0

    /// 没有掷骰的局逐项判题走这里；这个服务不会，就整份交。
    public var nodes: (any NodeCheckService)? { service as? any NodeCheckService }

    public init(service: any RunService) { self.service = service }

    public func reset(service: any RunService) {
        epoch += 1; self.service = service; snapshot = nil; busy = nil; failure = nil
    }

    /// 进来、回到前台、答完题、到站以后都读一次。断网以后也是先读：骰子有结果就演那个，没有就让玩家再扔。
    public func reload() async {
        await take { try await $0.state() }
    }

    /// 发一件事。没发出去（没开掷骰、还没轮到、上一件没回来）返回 false。
    @discardableResult
    public func send(_ act: RunAct) async -> Bool {
        guard busy == nil, let run, RunRules.allows(act, in: run) else { return false }
        busy = act
        let mine = epoch
        await take { try await $0.send(act) }
        guard mine == epoch else { return true }
        busy = nil
        // 两边同时改了：只重新读，不自动重发
        if case .refused(code: "DR_CONFLICT", _) = failure { await reload() }
        return true
    }

    /// 正文和宠物页共用同一把锁。回执丢失先读，不自动补交；只有本局当前站的零件才算到手。
    @discardableResult
    public func takePart(stop: Int, part: String, session: String?) async -> Bool {
        guard let session, !session.isEmpty, let current = run, current.sessionId == session,
              current.road.now == stop, current.leg.leg?.stop == stop, current.leg.leg?.part == part,
              busy == nil else { return false }
        func confirmed(_ state: RunState) -> Bool {
            state.items.contains { $0.stop == stop && $0.from == "part" }
        }
        if confirmed(current) { return true }
        let mine = epoch
        if failure != nil {
            await reload()
        } else {
            guard await send(.takePart(stop: stop, part: part)), mine == epoch else { return false }
            if failure != nil { await reload() }
        }
        guard mine == epoch, failure == nil, let receipt = run, receipt.sessionId == session,
              receipt.road.now == stop else { return false }
        return confirmed(receipt)
    }

    private func take(_ call: (any RunService) async throws -> RunSnapshot) async {
        let mine = epoch
        do {
            let new = try await call(service)
            guard mine == epoch else { return }
            failure = nil
            if let old = run, let next = new.run, old.sessionId == next.sessionId, next.stateVersion < old.stateVersion { return }
            snapshot = new
        } catch {
            guard mine == epoch else { return }
            failure = error as? RunFailure ?? .offline
        }
    }
}
