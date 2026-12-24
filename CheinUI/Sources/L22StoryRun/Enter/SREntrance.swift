import SwiftUI

/// 进场要的东西：票夹那一页的样子，和这张票。ticket 是票在页里的位置，单位是点。
struct SREntranceInput { var page: CGImage, cover: CGImage, ticket: CGRect, size: CGSize, scale: CGFloat
    /// 这条路线的编号，纸本那座城哪几扇窗亮照它定。
    var route: String?
}
/// 一套进场分两层，真的宠物和骰子夹在中间。back 是后面的景，叠在真的地上面；front 是前面的纸和票。
/// whole 是掷骰那一屏还没备好时，两层先画在一张上。
enum SREntranceLayer { case back, front, whole
    var hasBack: Bool { self != .front }
    var hasFront: Bool { self != .back }
}
/// 两层用的是同一份图，只备一次。景那一层画出来第一帧，前面那层就不再替它画。
@MainActor final class SREntranceShare: ObservableObject {
    @Published private(set) var isBackReady = false
    private var made: Task<(any Sendable)?, Never>?
    func ready() { if !isBackReady { isBackReady = true } }
    func get<T: Sendable>(_ make: @escaping @Sendable () -> T?) async -> T? {
        let task = made ?? Task.detached(priority: .userInitiated) { make() }
        made = task
        return await task.value as? T
    }
}
/// 一套进场。给一个毫秒数就画出那一刻，倒着给就倒着放。
protocol SREntranceScene: View {
    static var length: Double { get }
    static func pose(at ms: Double, in size: CGSize) -> SREntrancePose
    init(input: SREntranceInput, ms: Double, layer: SREntranceLayer, share: SREntranceShare)
}
