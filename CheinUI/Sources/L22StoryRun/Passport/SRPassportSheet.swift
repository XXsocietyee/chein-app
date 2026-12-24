import CoreGraphics
import Foundation
import SRCore

/// 护照里写什么。空的就不写，不留「暂无」。
struct SRPassportContent {
    struct Stop { var name: String, day: String, photo: CGImage?
        /// 往东、往北各几米。
        var point: CGPoint? }
    struct Item { var name: String, picture: CGImage? }
    var title: String, city: String, number: String, date: String, echo: String
    var start: [Int], end: [Int], kilometres: Double?
    var stops: [Stop], items: [Item], dice: [Int], ending: String
    var sticker: CGImage?
    /// 走过几站；没给就当全走过了。全程几站是 stops.count。
    var walked: Int? = nil
    /// 手上有几条线索，清点的时候数。
    var clues = 0
    /// 谁的哪一局，记住这本走完过没有，重看不再停。没有就不记。
    var key: String? = nil
    /// 「第几站 / 共几站」。
    var stations: String? { SRPassportWords.stations(walked: walked, of: stops.count) }
}
/// 一张纸的一面。各层同样大，没有的留空。
/// 纸本、末世存的是颜色：ink 平时看见的，stamped 盖过章的，shine 光扫过才亮的。
/// 星尘、城市存的是「哪里印了多少」，颜色在着色器里按灯算，每层是什么写在 SRPassportShaderStardust、SRPassportShaderCyber 开头；没有印的页，stamped 是贴在、夹在上面的东西（颜色）。
struct SRPassportSheet { var ink: CGImage, stamped: CGImage?, glow: CGImage?, shine: CGImage? }
/// 一套外观怎么画。纸面 0 是翻开第一眼看见的那一面，往后数。page 是一面的大小（点），scale 是屏幕倍数。
protocol SRPassportArt {
    init(content: SRPassportContent, page: CGSize, scale: CGFloat)
    var count: Int { get }
    func sheet(_ index: Int) -> SRPassportSheet
    /// 拿不到显卡时平着看的那一面：灯停住的样子。
    func flat(_ index: Int) -> CGImage
    func cover() -> CGImage
    func back() -> CGImage
    func desk(_ size: CGSize) -> CGImage
    func seal() -> CGImage
    /// 会落下来的单件：贴在上页的两张照片、走过的一站（没照片的排站名）、收到的一样东西。影子和位置归翻书那边。
    func photo(_ index: Int, _ size: CGSize) -> CGImage?
    func stop(_ index: Int, _ size: CGSize) -> CGImage
    func item(_ index: Int, _ size: CGSize) -> CGImage
}
extension SRPassportArt {
    func flat(_ index: Int) -> CGImage { let s = sheet(index); return s.stamped ?? s.ink }
}
