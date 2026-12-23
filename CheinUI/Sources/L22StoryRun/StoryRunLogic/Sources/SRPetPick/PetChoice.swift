import Foundation
import SRCore

/// 本机记着的那一个；`pending` 是还没送到账号上。
public struct PetPick: Codable, Equatable, Sendable {
    public var pet: Pet, pending: Bool
    public init(_ pet: Pet, pending: Bool) { self.pet = pet; self.pending = pending }
}

/// 本机存哪。没登录的那份 `who` 是 `PetChoice.guest`。
@MainActor public protocol PetChoiceBox: AnyObject {
    func read(_ who: String) -> PetPick?
    func write(_ pick: PetPick?, _ who: String)
}

/// 选中的伙伴：先存本机，再存到账号，断网也能选。规则和小程序 `utils/pet-choice.js` 一样。
/// 以谁为准：本机没送出去的 > 账号上的 > 没登录时选的（账号上没有才带过去，只带一次）> 阿蓬。
@MainActor public final class PetChoice {
    public static let guest = "guest"
    private let box: PetChoiceBox
    private let member: () -> String?
    private let post: (Pet) async throws -> Void
    private var sending: [String: Task<Bool, Never>] = [:]
    private var turn = 0

    /// `member` 没登录回 nil；`post` 存上了才正常返回。
    public init(box: PetChoiceBox, member: @escaping () -> String?, post: @escaping (Pet) async throws -> Void) {
        self.box = box; self.member = member; self.post = post
    }

    private var who: String { member().flatMap { $0.isEmpty ? nil : $0 } ?? Self.guest }

    public var signedIn: Bool { who != Self.guest }

    public var current: Pet { (box.read(who) ?? box.read(Self.guest))?.pet ?? .peng }

    /// 马上生效；返回有没有存到账号。
    @discardableResult public func choose(_ pet: Pet) async -> Bool {
        turn += 1
        box.write(PetPick(pet, pending: true), who)
        return await flush(who).value
    }

    /// 读资料之前先拿一个，回来时交给 `sync`：这期间又选过，旧资料就不算数。
    public func mark() -> String { "\(turn)|\(who)" }

    /// 资料回来了。`server` 是账号上那个，没选过是 nil。
    @discardableResult public func sync(server: String?, since: String? = nil) -> Pet {
        let me = who
        guard me != Self.guest, since == nil || since == mark() else { return current }
        if box.read(me)?.pending != true {
            if let pet = server.flatMap(Pet.init) { box.write(PetPick(pet, pending: false), me) }
            else { box.write(box.read(Self.guest).map { PetPick($0.pet, pending: true) }, me) }
        }
        box.write(nil, Self.guest)
        _ = flush(me)
        return current
    }

    /// 一次只送一个；送的时候又换了，送完接着送新的，所以最后点的那个总是最后到。
    private func flush(_ me: String) -> Task<Bool, Never> {
        if let going = sending[me] { return going }
        let task = Task { @MainActor [self] in
            defer { sending[me] = nil }
            guard me != Self.guest else { return false }
            while let pick = box.read(me), pick.pending {
                guard who == me, (try? await post(pick.pet)) != nil else { return false }
                if box.read(me)?.pet == pick.pet { box.write(PetPick(pick.pet, pending: false), me) }
            }
            return true
        }
        sending[me] = task
        return task
    }
}

/// 存在本机设置里：`pet_choice.<会员 id>`。
@MainActor public final class PetChoiceDefaults: PetChoiceBox {
    private let store: UserDefaults
    public init(_ store: UserDefaults = .standard) { self.store = store }
    public func read(_ who: String) -> PetPick? {
        store.data(forKey: "pet_choice." + who).flatMap { try? JSONDecoder().decode(PetPick.self, from: $0) }
    }
    public func write(_ pick: PetPick?, _ who: String) {
        store.set(pick.flatMap { try? JSONEncoder().encode($0) }, forKey: "pet_choice." + who)
    }
}
