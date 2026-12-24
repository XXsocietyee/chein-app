import CoreGraphics
import Foundation
import SRCore

/// 护照里写什么。空的就不写，不留「暂无」。
struct SRPassportContent {
    /// day 是几点到的，没有时刻就空着。photo 是玩家自己拍的。
    struct Stop { var name: String, day: String, photo: CGImage?
        /// 往东、往北各几米。
        var point: CGPoint?
        /// 玩家没拍时印的那张：这站配图、这一章的图、主题封面，取到哪张是哪张。都没有就印站名。
        var picture: CGImage? = nil
        var image: CGImage? { photo ?? picture } }
    struct Item { var name: String, picture: CGImage? }
    var title: String, city: String, number: String, date: String, echo: String
    var start: [Int], end: [Int], kilometres: Double?
    var stops: [Stop], items: [Item], dice: [Int], ending: String
    var sticker: CGImage?
    /// 走过几站；没给就当全走过了。全程几站是 stops.count。
    var walked: Int? = nil
    /// 手上有几条线索，清点的时候数。clue 是最后一条，印在清点那页的纸条上。
    var clues = 0, clue = ""
    /// 迟到的图来过几张。变了就在停着的时候换上。
    var late = 0
    /// 谁的哪一局，记住这本走完过没有，重看不再停。没有就不记。
    var key: String? = nil
    /// 「第几站 / 共几站」。
    var stations: String? { SRPassportWords.stations(walked: walked, of: stops.count) }
}
/// 每一面放什么，四套都从这里拿。
extension SRPassportContent {
    static let mostItems = 12
    var book: SRPassportBook { SRPassportBook(stops: stops.count) }
    var hasPhotos: Bool { stops.contains { $0.photo != nil } }
    var hasImages: Bool { stops.contains { $0.image != nil } }
    /// 清点那页上半印的是走过的那条线：东西和图都没有。
    var tallyIsLine: Bool { items.isEmpty && !hasImages }
    /// 一站都没有时写的字：路线名，再没有就是日期、编号。
    var label: String { [title, city, date, number].first { !$0.isEmpty } ?? "护照" }
    /// 第几站；-1 是一站都没有。
    func visited(_ i: Int) -> Stop { stops.indices.contains(i) ? stops[i] : Stop(name: label, day: "", photo: nil, point: nil) }
    func name(_ i: Int) -> String { let name = visited(i).name; return name.isEmpty ? label : name }
    /// 结局那句话。主题没写就用玩家自己写过的那句；清点那页下半什么都没有时写路线名，不留空页。
    var closing: String {
        let words = [ending, echo].map(SRPassportPlaces.flat).first { !$0.isEmpty }
        return words ?? (clue.isEmpty && dice.isEmpty ? label : "")
    }
    func places(_ index: Int, _ W: Double, _ H: Double) -> [SRPassportStopPlace] {
        let side = book.front[index]
        return SRPassportPlaces.stops(side, low: index % 2 == 1, timed: side.stops.map { !stops[$0].day.isEmpty }, width: W, height: H)
    }
    var walkedNames: [String] { stops.isEmpty ? [label] : stops.indices.map(name) }
    func walk(_ W: Double, _ H: Double) -> SRPassportLine {
        SRPassportPlaces.line(stops.count, longest: SRPassportPlaces.longest(walkedNames), hasPicture: !stops.isEmpty, width: W, height: H)
    }
    func notes(_ W: Double, _ H: Double) -> SRPassportNotes {
        SRPassportPlaces.notes(hasClue: !clue.isEmpty, dice: dice.count, hasSaid: !closing.isEmpty, width: W, height: H)
    }
    /// 章里刻什么：小章刻不下的字就不刻，站名在旁边写着。
    func engraving(_ i: Int, side: Double, _ W: Double) -> (stop: String, route: String) {
        let name = self.name(i), hasName = SRPassportPlaces.engraves(SRPassportPlaces.longest([name]), side: side, width: W, room: 1.16, most: 0.222, turns: 0.13)
        let hasRoute = SRPassportPlaces.engraves(SRPassportPlaces.longest([title]), side: side, width: W, room: 1.2, most: 0.16, turns: 0.105)
        return (hasName ? name : "", hasRoute ? title : "")
    }
}
/// 一张纸的一面。各层同样大，没有的留空。
/// 纸本、末世存的是颜色：ink 平时看见的，stamped 盖过章的，shine 光扫过才亮的。
/// 星尘、城市存的是「哪里印了多少」，颜色在着色器里按灯算，每层是什么写在 SRPassportShaderStardust、SRPassportShaderCyber 开头；没有印的页，stamped 是贴在、夹在上面的东西（颜色）。
struct SRPassportSheet { var ink: CGImage, stamped: CGImage?, glow: CGImage?, shine: CGImage? }
/// 一套外观怎么画。纸面 0 是翻开第一眼看见的那一面，往后数，先后照 SRPassportBook。page 是一面的大小（点），scale 是屏幕倍数。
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
