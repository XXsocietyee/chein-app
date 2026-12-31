import SwiftUI

/// 进场要的东西：票夹那一页的样子，和这张票。ticket 是票在页里的位置，单位是点。
struct SREntranceInput { var page: CGImage, cover: CGImage, ticket: CGRect, size: CGSize, scale: CGFloat }
/// 一套进场。叠在真的掷骰屏上面，露出底下的地方画成透明；给一个毫秒数就画出那一刻，倒着给就倒着放。
protocol SREntranceScene: View {
    static var length: Double { get }
    static func pose(at ms: Double, in size: CGSize) -> SREntrancePose
    init(input: SREntranceInput, ms: Double)
}
