// 要 CoreGraphics 和 App 里的画法，check.sh 那个只编 Logic 的小包没有它们，所以只在 iOS 上编。
#if canImport(UIKit)
import CoreGraphics
import XCTest
@testable import L22StoryRun

final class SRPassportSurvivalTests: XCTestCase {
    private let page = CGSize(width: 180, height: 110)
    private static let points = [(-42, 602), (-215, 351), (-62, 163), (-204, 6), (-8, -210), (-103, -405), (-39, -531), (252, -567)].map { CGPoint(x: $0.0, y: $0.1) }

    private func content(stops: Int, name: String = "失物招领处", isBare: Bool = false) -> SRPassportContent {
        SRPassportContent(title: "最后一件失物", city: "", number: "", date: "2026.12.23", echo: isBare ? "" : "录音机底下压着半张船票，日期是十一年前的今天。", start: [14, 5], end: [15, 40], kilometres: isBare ? nil : 2.33,
                          stops: (0..<stops).map { .init(name: "\(name)\($0 + 1)", day: "", photo: nil, point: Self.points[$0 % 8]) }, items: isBare ? [] : [.init(name: "饭盒", picture: nil)], dice: isBare ? [] : [12, 20, 17], ending: isBare ? "" : "物归原主\n灯还亮着。", sticker: nil)
    }
    private func bytes(_ image: CGImage) -> Data { (image.dataProvider?.data as Data?) ?? Data() }

    func testSameTwice() {
        let a = SRPassportSurvival(content: content(stops: 8), page: page, scale: 1), b = SRPassportSurvival(content: content(stops: 8), page: page, scale: 1)
        XCTAssertEqual(a.count, b.count)
        for i in 0..<a.count {
            let p = a.sheet(i), q = b.sheet(i)
            XCTAssertEqual(bytes(p.ink), bytes(q.ink), "第 \(i) 面"); XCTAssertEqual(p.stamped.map(bytes), q.stamped.map(bytes), "第 \(i) 面")
        }
        XCTAssertEqual(bytes(a.cover()), bytes(b.cover())); XCTAssertEqual(bytes(a.back()), bytes(b.back())); XCTAssertEqual(bytes(a.seal()), bytes(b.seal()))
        XCTAssertEqual(bytes(a.desk(CGSize(width: 90, height: 190))), bytes(b.desk(CGSize(width: 90, height: 190))))
    }

    /// 站少到 1 个、多到 12 个，名字很长，什么都没有：东西都摆在自己那一面里，字一个不少。
    func testStaysInside() {
        let long = String(repeating: "很长的站名", count: 6)
        for c in [content(stops: 1, isBare: true), content(stops: 1), content(stops: 2), content(stops: 12), content(stops: 12, name: long), content(stops: 0, isBare: true)] {
            let s = SRPassportSurvivalSpread(c, page, 1)
            for t in s.things {
                let a = abs(t.turn) * .pi / 180, w = t.size.width / 2, h = t.size.height / 2, x = w * cos(a) + h * sin(a), y = w * sin(a) + h * cos(a), box = CGRect(x: t.at.x + w - x, y: t.at.y + h - y, width: x * 2, height: y * 2)
                XCTAssertTrue(s.rect(false).insetBy(dx: -0.5, dy: -0.5).contains(box), "\(c.stops.count) 站：\(t.kind) \(box)")
                if case let .echo(rows, _) = t.kind { XCTAssertEqual(rows.joined(), c.echo) }
            }
            for v in s.visas { XCTAssertTrue(s.rect(v.upper).contains(CGRect(x: v.at.x - v.side * 0.49, y: v.at.y - v.side * 0.49, width: v.side * 0.98, height: v.side * 0.98)), v.name) }
            let road = s.road(high: 0.90, x: 0.545, y: 0.522)
            for p in road?.path ?? [] { XCTAssertTrue(s.rect(true).union(s.rect(false)).contains(p)) }
            XCTAssertEqual(SRPassportSurvivalFigures.code(date: c.date, stops: c.stops.count, metres: 2330, dice: s.rolls).count, 40)
        }
        let set = SRPassportSurvivalKit.fit(long, 13, SRPassportSurvivalKit.bold, width: 67, height: 20, least: 6)
        XCTAssertEqual(set.rows.joined(), long)
    }

    /// 单件给多大就画多大；没有照片给 nil，没有图的东西和没有照片的站照样画得出来。
    func testPieces() {
        let art = SRPassportSurvival(content: content(stops: 12), page: page, scale: 2), size = CGSize(width: 40, height: 48)
        XCTAssertNil(art.photo(0, size))
        for i in 0..<12 { let image = art.stop(i, size); XCTAssertEqual([image.width, image.height], [80, 96]) }
        XCTAssertEqual(art.item(0, CGSize(width: 50, height: 50)).width, 100)
    }

    /// 393 宽、三倍屏：一面最多两层，不超过 6 MB。
    func testMemory() {
        let art = SRPassportSurvival(content: content(stops: 8), page: CGSize(width: 362, height: 222), scale: 3)
        let most = (0..<art.count).map { i in let s = art.sheet(i); return [s.ink, s.stamped, s.glow, s.shine].compactMap { $0 }.reduce(0) { $0 + $1.bytesPerRow * $1.height } }.max() ?? 0
        print("末世一面最多 \(most) 字节"); XCTAssertLessThanOrEqual(most, 6_000_000)
    }
}
#endif
