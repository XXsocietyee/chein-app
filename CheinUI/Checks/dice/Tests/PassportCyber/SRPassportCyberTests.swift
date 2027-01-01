// 要 CoreGraphics 和 App 里的画法，check.sh 那个只编 Logic 的小包没有它们，所以只在 iOS 上编。
#if canImport(UIKit)
import CoreGraphics
import XCTest
@testable import L22StoryRun

final class SRPassportCyberTests: XCTestCase {
    private let page = CGSize(width: 180, height: 110)
    private static let points = [(-42, 602), (-215, 351), (-62, 163), (-204, 6), (-8, -210), (-103, -405), (-39, -531), (252, -567)].map { CGPoint(x: $0.0, y: $0.1) }

    private func content(stops: Int, isBare: Bool = false) -> SRPassportContent {
        SRPassportContent(title: "最后一件失物", city: "", number: "", date: "2026.12.23", echo: isBare ? "" : "录音机底下压着半张船票，日期是十一年前的今天。", start: [14, 5], end: [15, 40], kilometres: isBare ? nil : 2.33,
                          stops: (0..<stops).map { .init(name: "失物招领处\($0 + 1)", day: "", photo: nil, point: isBare ? nil : Self.points[$0 % 8]) }, items: isBare ? [] : [.init(name: "饭盒", picture: nil)], dice: isBare ? [] : [12, 20, 17], ending: isBare ? "" : "物归原主\n灯还亮着。", sticker: nil)
    }
    private func bytes(_ image: CGImage) -> Data { (image.dataProvider?.data as Data?) ?? Data() }

    func testSameTwice() {
        let a = SRPassportCyber(content: content(stops: 8), page: page, scale: 1), b = SRPassportCyber(content: content(stops: 8), page: page, scale: 1)
        for i in 0..<a.count {
            let p = a.sheet(i), q = b.sheet(i)
            XCTAssertEqual([p.ink, p.stamped, p.glow, p.shine].map { $0.map(bytes) }, [q.ink, q.stamped, q.glow, q.shine].map { $0.map(bytes) }, "第 \(i) 面")
        }
        XCTAssertEqual(bytes(a.cover()), bytes(b.cover())); XCTAssertEqual(bytes(a.back()), bytes(b.back())); XCTAssertEqual(bytes(a.seal()), bytes(b.seal()))
        XCTAssertEqual(bytes(a.desk(CGSize(width: 90, height: 190))), bytes(b.desk(CGSize(width: 90, height: 190))))
    }

    /// 站少到 1 个、多到 12 个，什么都没有：路线不越出纸边，没有的东西不留发光的一层；一面里的各层一样大。
    func testFewAndMany() {
        for c in [content(stops: 1, isBare: true), content(stops: 1), content(stops: 12)] {
            let art = SRPassportCyber(content: c, page: page, scale: 1), s = SRPassportSurvivalSpread(c, page, 1), hasRoad = c.stops[0].point != nil
            for p in s.road(high: 0.88, x: 0.592, y: 0.495)?.path ?? [] { XCTAssertTrue(s.rect(true).union(s.rect(false)).contains(p)) }
            for i in 0..<art.count {
                let sheet = art.sheet(i)
                for layer in [sheet.stamped, sheet.glow, sheet.shine].compactMap({ $0 }) { XCTAssertEqual([layer.width, layer.height], [sheet.ink.width, sheet.ink.height]) }
                if i / 2 == SRPassportSurvivalSpread.before { XCTAssertEqual(sheet.glow != nil, hasRoad); XCTAssertEqual(sheet.stamped != nil, i % 2 == 1) }
            }
            XCTAssertNil(art.photo(0, CGSize(width: 40, height: 50)))
            XCTAssertEqual(art.stop(0, CGSize(width: 40, height: 48)).width, 40)
        }
    }

    /// 393 宽、三倍屏：一面最多四层，不超过 12 MB。
    func testMemory() {
        let art = SRPassportCyber(content: content(stops: 8), page: CGSize(width: 362, height: 222), scale: 3)
        let most = (0..<art.count).map { i in let s = art.sheet(i); return [s.ink, s.stamped, s.glow, s.shine].compactMap { $0 }.reduce(0) { $0 + $1.bytesPerRow * $1.height } }.max() ?? 0
        print("城市一面最多 \(most) 字节"); XCTAssertLessThanOrEqual(most, 12_000_000)
    }
}
#endif
