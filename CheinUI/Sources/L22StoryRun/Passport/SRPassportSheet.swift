import CoreGraphics
import Foundation
import SRCore

/// 护照里写什么。空的就不写，不留「暂无」。
struct SRPassportContent {
    struct Stop { var name: String, day: String, photo: CGImage?, point: CGPoint? }
    struct Item { var name: String, picture: CGImage? }
    var title: String, city: String, number: String, date: String, echo: String
    var start: [Int], end: [Int], kilometres: Double?
    var stops: [Stop], items: [Item], dice: [Int], ending: String
    var sticker: CGImage?
}
/// 一张纸的一面。各层同样大，没有的留空：ink 平时看见的，stamped 盖过章的，glow 自己发光的，shine 光扫过才亮的。
struct SRPassportSheet { var ink: CGImage, stamped: CGImage?, glow: CGImage?, shine: CGImage? }
/// 一套外观怎么画。纸面 0 是翻开第一眼看见的那一面，往后数。page 是一面的大小（点），scale 是屏幕倍数。
protocol SRPassportArt {
    init(content: SRPassportContent, page: CGSize, scale: CGFloat)
    var count: Int { get }
    func sheet(_ index: Int) -> SRPassportSheet
    func cover() -> CGImage
    func back() -> CGImage
    func desk(_ size: CGSize) -> CGImage
    func seal() -> CGImage
}
