// 画图要整包一起编；check.sh 只收纯逻辑，那边没有 CheinDesign，这一份就空着。
#if canImport(CheinDesign)
import CoreGraphics
@testable import L22StoryRun
import XCTest

final class SRPassportStardustTests: XCTestCase {
    private let page = CGSize(width: 360, height: 221)

    private func art(stops n: Int, name: String = "旧书店", isBare: Bool = false) -> SRPassportStardust {
        let stops = (0..<n).map { SRPassportContent.Stop(name: name, day: "", photo: nil, point: CGPoint(x: Double($0 % 3) * 40, y: Double($0) * 90)) }
        return SRPassportStardust(content: SRPassportContent(title: "最后一件失物", city: "", number: "", date: "2026.12.23", echo: "", start: [], end: [], kilometres: isBare ? nil : 2.4, stops: stops,
                                                    items: [], dice: isBare ? [] : [12, 20, 17], ending: isBare ? "" : name, sticker: nil), page: page, scale: 2)
    }
    private func bytes(_ image: CGImage?) -> Data? { image?.dataProvider?.data as Data? }
    private func layers(_ s: SRPassportSheet) -> [CGImage] { [s.ink, s.stamped, s.glow, s.shine].compactMap { $0 } }

    func testSameContentDrawsTheSame() {
        let a = art(stops: 4), b = art(stops: 4)
        for i in 0..<a.count { XCTAssertEqual(layers(a.sheet(i)).map(bytes), layers(b.sheet(i)).map(bytes), "第 \(i) 面") }
        XCTAssertEqual(bytes(a.cover()), bytes(b.cover())); XCTAssertEqual(bytes(a.back()), bytes(b.back())); XCTAssertEqual(bytes(a.seal()), bytes(b.seal()))
        XCTAssertEqual(bytes(a.desk(page)), bytes(b.desk(page)))
    }

    /// 名字再长，纸边那一条也和短名字时一模一样，说明字没有伸到边上去。
    func testLongNamesStayInsideThePage() throws {
        let long = "很久以前就关了门的那一家临街旧书店二楼靠窗的位置"
        for n in [1, 12] {
            let short = art(stops: n), wide = art(stops: n, name: long)
            for i in 12..<short.count {
                let a = short.sheet(i), b = wide.sheet(i)
                for (p, q) in zip(layers(a), layers(b)) {
                    let x = try XCTUnwrap(bytes(p)), y = try XCTUnwrap(bytes(q)), strip = 4 * Int(page.width * 2 * 0.02)
                    for row in 0..<p.height {
                        let from = row * p.bytesPerRow, to = from + p.width * 4
                        XCTAssertEqual(x[from..<from + strip], y[from..<from + strip], "\(n) 站，第 \(i) 面，左边第 \(row) 行")
                        XCTAssertEqual(x[to - strip..<to], y[to - strip..<to], "\(n) 站，第 \(i) 面，右边第 \(row) 行")
                    }
                }
            }
        }
    }

    func testBarePassportStillDraws() {
        for n in [1, 12] {
            let bare = art(stops: n, isBare: true)
            for i in 0..<bare.count { for layer in layers(bare.sheet(i)) { XCTAssertEqual([layer.width, layer.height], [720, 442]) } }
            XCTAssertNil(bare.photo(0, page))
            XCTAssertEqual(bare.stop(n - 1, CGSize(width: 60, height: 72)).width, 120)
        }
    }

    /// 三倍屏上一面最多四层，每层不到 3 MB。
    func testMemoryOfOneSide() {
        let content = SRPassportContent(title: "最后一件失物", city: "", number: "", date: "2026.12.23", echo: "", start: [], end: [], kilometres: 2.4,
                                        stops: (0..<4).map { .init(name: "旧书店", day: "", photo: nil, point: CGPoint(x: 0, y: Double($0))) }, items: [], dice: [12], ending: "", sticker: nil)
        let art = SRPassportStardust(content: content, page: page, scale: 3)
        let most = (0..<art.count).map { i in autoreleasepool { layers(art.sheet(i)).reduce(0) { $0 + $1.bytesPerRow * $1.height } } }.max() ?? 0
        XCTAssertLessThan(most, 12_000_000)
    }
}
#endif
