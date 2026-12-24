import XCTest
@testable import L22StoryRun

/// 四套的纸、封面、章各照各的。着色器是字符串，这里没有 Metal，只查写法；颜色对不对看 node/PassportShade.mjs --shade。
final class SRPassportMaterialTests: XCTestCase {
    private static let looks = ["stardust", "paper", "survival", "cyber"]

    private func source(_ name: String) throws -> String {
        guard let root = ProcessInfo.processInfo.environment["DICE_SRC"] else { throw XCTSkip("只在 check.sh 里查源码") }
        return try String(contentsOfFile: "\(root)/Passport/\(name).swift", encoding: .utf8)
    }
    private func part(_ look: String) throws -> String { try source("SRPassportShader" + look.prefix(1).uppercased() + String(look.dropFirst())) }

    func testEveryLookHasItsOwnMaterial() throws {
        var pages = Set<Substring>()
        for look in Self.looks {
            let s = try part(look)
            XCTAssertTrue(s.contains("static let \(look) = \"\"\"") && s.contains("namespace \(look) {"), look)
            for name in ["plate", "side", "front", "page", "thing"] { XCTAssertEqual(s.components(separatedBy: "static float4 \(name)(Out i").count, 2, "\(look) \(name)") }
            for other in Self.looks where other != look { XCTAssertFalse(s.contains("\(other)::"), "\(look) 用到了 \(other)") }
            let from = try XCTUnwrap(s.range(of: "static float4 page(")), to = try XCTUnwrap(s.range(of: "static float4 thing("))
            pages.insert(s[from.lowerBound..<to.lowerBound])
        }
        XCTAssertEqual(pages.count, 4)
    }

    /// 入口里四套各叫各的，次序和 DGLook 一样。
    func testNoLookFallsToAnother() throws {
        let lines = try source("SRPassportShaderParts").components(separatedBy: "\n").filter { $0.contains("LOOK_; return") }
        XCTAssertEqual(lines.count, 7)
        for name in ["plate", "side", "front", "page", "thing"] {
            let line = try XCTUnwrap(lines.first { $0.contains("stardust::\(name)(") }, name)
            let at = try Self.looks.map { try XCTUnwrap(line.range(of: "\($0)::\(name)("), "\($0) \(name)").lowerBound }
            XCTAssertEqual(at, at.sorted(), name)
        }
        XCTAssertEqual(DGLook.allCases.map { "\($0)" }, Self.looks)
    }

    /// 桌面先算银线的光，再打灯；反了整片都会发光。
    func testDeskKeepsItsOrder() throws {
        let s = try source("SRPassportShader"), desk = s[try XCTUnwrap(s.range(of: "fragment float4 srPassDesk(")).lowerBound...]
        let at = try ["stardust::bg(", "float pool", "bgk(", "uDim.rgb", "stardust::bgd("].map { try XCTUnwrap(desk.range(of: $0), $0).lowerBound }
        XCTAssertEqual(at, at.sorted())
    }

    /// 传给显卡的还是 28 组、每组四个数；拼起来的次序是共用的在前，入口在后。
    func testBufferAndOrder() throws {
        let s = try source("SRPassportShader")
        XCTAssertTrue(s.contains("static let slots = 28\n"))
        XCTAssertTrue(s.contains("[common, desk, stardust, paper, survival, cyber, parts]"))
        XCTAssertEqual(MemoryLayout<SIMD4<Float>>.stride * 28, 448)
        for look in Self.looks {
            let used = try part(look).components(separatedBy: "K_[").dropFirst().compactMap { Int($0.prefix { $0.isNumber }) }
            XCTAssertLessThan(used.max() ?? 0, 28, look)
        }
    }

    // MARK: 章

    /// 柄顶朝着人：最上面那层是朝上的一面，底下一圈和印一样大。
    func testStardustToolIsTurnedSteel() {
        let l = SRPassportLathe.layers
        XCTAssertEqual(l.count, 78); XCTAssertEqual(l[0].radius, 0.985, accuracy: 1e-9); XCTAssertEqual(l.map(\.radius).max() ?? 0, 1, accuracy: 1e-9)
        XCTAssertTrue(l[77].isTop); XCTAssertEqual(l[77].next, 0); XCTAssertEqual(l[20].radius, 0.40, accuracy: 1e-9)
        for (a, b) in zip(l, l.dropFirst()) { XCTAssertEqual(a.next, b.radius, accuracy: 1e-9); XCTAssertEqual(a.isTop, b.radius < a.radius - 0.012) }
    }

    /// 座、颈、柄上的一点 (12, -40)，抬 0、1、2.2 时在哪，是拿 seal.js 的 set(h) 算出来的。
    func testCarvedPiecesMoveLikeTheWeb() {
        let web = [0.0: [(12.54, -39.3), (12.54, -22.5342), (12.54, -26.4046)], 1: [(14.04, -81.5), (23.4188, -105.8729), (20.4262, -94.5467)], 2.2: [(15.84, -150.1448), (39.1187, -196.4484), (30.1115, -175.2935)]]
        for (lift, want) in web { for (p, w) in zip(SRPassportCarved.pieces(lift: lift), want) {
            XCTAssertEqual(p.x + (12 + p.shear * (-40 - p.pivot)) * p.wide, w.0, accuracy: 1e-3, "\(lift)")
            XCTAssertEqual(p.y - 40 * p.tall, w.1, accuracy: 1e-3, "\(lift)")
        } }
        XCTAssertEqual(SRPassportCarved.pieces(lift: -0.03), SRPassportCarved.pieces(lift: 0))
    }

    /// 新添的几个数只在盖章那一段有，停稳以后回到原样；动作没有动。
    func testPressNumbersSettle() {
        for look in DGLook.allCases {
            let script = SRPassportScript(look: look, camera: SRPassportCamera(width: 390, height: 844)), start = SRPassportTimes.Part.press.start, hit = SRPassportTimes.Press.hit(look)
            for t in stride(from: 0.0, through: 1690, by: 10) {
                let p = script.pose(start + t)
                XCTAssertTrue([p.soak, p.dent, p.tool.lift, p.tool.hot].allSatisfy { $0.isFinite && $0 >= 0 }, "\(look) \(t)")
                XCTAssertLessThanOrEqual(p.soak, 1); XCTAssertLessThanOrEqual(p.dent, 1)
                if t < hit { XCTAssertEqual(p.dent, 0) }
            }
            let end = script.pose(SRPassportTimes.rests - 1)
            XCTAssertEqual(end.soak, 1); XCTAssertEqual(end.dent, 0); XCTAssertEqual(end.tool, .init())
        }
        let wood = SRPassportScript(look: .paper, camera: SRPassportCamera(width: 390, height: 844)), start = SRPassportTimes.Part.press.start
        XCTAssertEqual(wood.pose(start + 230).tool.lift, 2.2, accuracy: 1e-9); XCTAssertEqual(wood.pose(start + 560).tool.lift, 0, accuracy: 1e-9)
    }
}
