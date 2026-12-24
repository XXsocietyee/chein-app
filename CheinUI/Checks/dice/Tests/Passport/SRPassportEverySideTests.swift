// 要 CoreGraphics 和 App 里的画法，check.sh 那个只编 Logic 的小包没有它们，所以只在 iOS 上编。
#if canImport(UIKit)
import CoreGraphics
import SRCore
import XCTest
@testable import L22StoryRun

/// 四套真的画出来：任何一种数据，没有一面只有底纹。
final class SRPassportEverySideTests: XCTestCase {
    private struct Player { var name: String, stops = 8, isLong = false, hasPhotos = true, hasPictures = true, items = 5, hasClue = true, dice = [12, 20, 17], ending = "物归原主" }
    private static let players = [
        Player(name: "什么都有"), Player(name: "什么都没拍", hasPhotos: false), Player(name: "没有东西", items: 0), Player(name: "没有线索", hasClue: false), Player(name: "没有结局名", ending: ""),
        Player(name: "1 站", stops: 1), Player(name: "2 站", stops: 2), Player(name: "9 站", stops: 9), Player(name: "10 站", stops: 10), Player(name: "12 站", stops: 12, items: 12),
        Player(name: "名字很长", stops: 12, isLong: true, hasPhotos: false, items: 12), Player(name: "全都没有", stops: 0, hasPhotos: false, hasPictures: false, items: 0, hasClue: false, dice: [], ending: ""),
        Player(name: "一站，别的都没有", stops: 1, hasPhotos: false, hasPictures: false, items: 0, hasClue: false, dice: [], ending: ""),
    ]
    /// 一半亮一半暗的占位图。
    private static let picture = SRPassportSurvivalKit.picture(CGSize(width: 40, height: 40), 1) { x in
        x.setFillColor(SRPassportSurvivalKit.rgb(20, 40, 60)); x.fill(CGRect(x: 0, y: 0, width: 40, height: 40))
        x.setFillColor(SRPassportSurvivalKit.rgb(240, 200, 120)); x.fill(CGRect(x: 0, y: 0, width: 40, height: 20))
    }
    private func content(_ p: Player) -> SRPassportContent {
        let names = ["旧书店", "失物招领处", "老钟楼", "江边码头", "三号仓库", "邮局", "电车站", "照相馆", "面馆", "修表铺", "灯塔", "尽头的长椅"]
        return SRPassportContent(title: "最后一件失物", city: "", number: "", date: "2026.12.24", echo: "", start: [], end: [], kilometres: nil,
                                 stops: (0..<p.stops).map { .init(name: p.isLong ? "很久以前关门的临街旧书店" : names[$0 % 12], day: "", photo: p.hasPhotos ? Self.picture : nil, point: nil, picture: p.hasPictures ? Self.picture : nil) },
                                 items: (0..<p.items).map { .init(name: "一只写了名字的旧皮箱", picture: $0 % 2 == 0 ? Self.picture : nil) }, dice: p.dice, ending: p.ending, sticker: nil,
                                 clues: p.hasClue ? 1 : 0, clue: p.hasClue ? "雨伞的伞骨上缠着一截红线。" : "")
    }
    /// 这一面除了底纹还有几样：印在纸里的，加上会落上去的。
    private func boxes(_ c: SRPassportContent, _ i: Int, _ W: Double, _ H: Double) -> [SRPassportBox] {
        let book = c.book, isLow = i % 2 == 1, line = c.walk(W, H)
        if i < book.front.count { return c.places(i, W, H).flatMap { [$0.picture, $0.name, $0.stamp] }.compactMap { $0 } }
        if isLow { let g = c.notes(W, H); return book.isSeal(i) ? [SRPassportBox(x: W * 0.46, y: H * 0.1, width: W * 0.44, height: H * 0.7)] : g.dice + [g.slip, g.said].compactMap { $0 } }
        return (book.isSeal(i) ? !c.hasPhotos : c.tallyIsLine) ? line.dots.map(\.name) + [line.picture].compactMap { $0 } : []
    }
    /// 一块里最亮和最暗差多少。
    private func contrast(_ image: CGImage, _ b: SRPassportBox, _ W: Double) -> Int {
        let k = Double(image.width) / W, r = CGRect(x: b.x * k, y: b.y * k, width: b.width * k, height: b.height * k).integral.intersection(CGRect(x: 0, y: 0, width: image.width, height: image.height))
        guard let part = image.cropping(to: r) else { return 0 }
        var low = 255, high = 0
        _ = SRPassportSurvivalKit.picture(CGSize(width: part.width, height: part.height), 1, touch: { d, w, h in for i in 0..<(w * h) { let v = Int(d[i * 4 + 1]); low = min(low, v); high = max(high, v) } }) { SRPassportSurvivalKit.put(part, CGRect(x: 0, y: 0, width: part.width, height: part.height), in: $0) }
        return high - low
    }

    func testNoSideIsJustPattern() {
        for (w, h) in [(320.0, 568.0), (390, 844), (430, 932)] { for look in Look.allCases { for p in Self.players {
            let camera = SRPassportCamera(width: w, height: h), W = camera.width, H = camera.height, c = content(p), book = c.book
            let art = SRPassportArtFor.make(look, content: c, page: CGSize(width: W, height: H), scale: 1)
            XCTAssertEqual(art.count, book.count)
            let named = Set(c.items.indices.filter { c.items[$0].picture == nil })
            let falling = SRPassportLayout.front(photos: min(2, c.stops.filter { $0.photo != nil }.count), stickerRatio: nil, width: W) + SRPassportLayout.tally(stops: c.stops.count, hasImages: c.hasImages, clues: c.clues, items: c.items.count, named: named, dice: c.dice.count, width: W, height: H)
            for i in 0..<book.count { autoreleasepool {
                let tag = "\(look) \(p.name) 第 \(i) 面 宽 \(w)", all = boxes(c, i, W, H), here = falling.filter { !$0.isLow && i % 2 == 0 && (book.isSeal(i) && $0.spread == 0 || book.isTally(i) && $0.spread == SRPassportScript.last) }
                XCTAssertFalse(all.isEmpty && here.isEmpty, tag)
                guard !all.isEmpty else { return }
                let image = art.flat(i)
                for b in all { XCTAssertGreaterThan(contrast(image, b, W), 60, tag) }
            } }
        } } }
    }
    /// 答案和过关句不进护照：清点那页只写线索。
    func testClosingFallsBackWithoutInventing() {
        var c = content(Player(name: "", ending: "")); XCTAssertEqual(c.closing, "", "有线索、有骰子就不用垫")
        c.echo = "我把它带回家了"; XCTAssertEqual(c.closing, "我把它带回家了")
        c = content(Self.players[11]); XCTAssertEqual(c.closing, "最后一件失物"); XCTAssertEqual(c.walkedNames, ["最后一件失物"]); XCTAssertTrue(c.tallyIsLine)
    }
}
#endif
