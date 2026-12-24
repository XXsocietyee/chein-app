import XCTest
@testable import L22StoryRun

/// 标准答案是小程序 scene-pic/scene.js 跑出来的，和 vectors/Scene.json 同一批，抄成常量，不读文件。
final class SRSceneTests: XCTestCase {
    private typealias Answer = (look: DGLook, width: Double, height: Double, fit: [Double], boxes: [[Double]])
    private let answers: [Answer] = [
        (.survival, 375, 667, [-27.3717, -10, 187.5, 231.7], [[-27.3717, -10, 429.7435, 316.7823], [-27.3717, 235.5677, 429.7435, 416.8512], [-27.3717, 556.3405, 429.7435, 385.2343]]),
        (.cyber, 375, 667, [-27.3717, -10, 187.5, 231.7], [[-27.3717, -10, 429.7435, 310.0292], [-27.3717, 244.7765, 429.7435, 439.5662], [-27.3717, 631.5456, 429.7435, 310.0292]]),
        (.stardust, 375, 667, [-27.3717, -10, 187.5, 231.7], [[-27.3717, -10, 429.7435, 275.3428], [-27.3717, 223.5963, 429.7435, 306.6527], [-27.3717, 450.4394, 429.7435, 491.1354]]),
        (.survival, 393, 852, [-34.8183, -10, 196.5, 250.2], [[-34.8183, -10, 462.6365, 341.0292], [-34.8183, 254.3637, 462.6365, 448.7574], [-34.8183, 599.6888, 462.6365, 414.7206]]),
        (.cyber, 393, 852, [-34.8183, -10, 196.5, 250.2], [[-34.8183, -10, 462.6365, 333.7592], [-34.8183, 264.2774, 462.6365, 473.2111], [-34.8183, 680.6502, 462.6365, 333.7592]]),
        (.stardust, 393, 852, [-34.8183, -10, 196.5, 250.2], [[-34.8183, -10, 462.6365, 296.4178], [-34.8183, 241.476, 462.6365, 330.1242], [-34.8183, 485.682, 462.6365, 528.7275]]),
        (.survival, 440, 956, [-26.7426, -16.9501, 220, 260.6], [[-26.7426, -16.9501, 493.4851, 363.769], [-26.7426, 265.0414, 493.4851, 478.6805], [-26.7426, 633.3927, 493.4851, 442.3741]]),
        (.cyber, 440, 956, [-26.7426, -16.9501, 220, 260.6], [[-26.7426, -16.9501, 493.4851, 356.0143], [-26.7426, 275.616, 493.4851, 504.7648], [-26.7426, 719.7526, 493.4851, 356.0143]]),
        (.stardust, 440, 956, [-26.7426, -16.9501, 220, 260.6], [[-26.7426, -16.9501, 493.4851, 316.183], [-26.7426, 251.2943, 493.4851, 352.1369], [-26.7426, 511.7839, 493.4851, 563.983]])
    ]
    private func set(_ look: DGLook) throws -> SRScenePictures.Scene { try XCTUnwrap(SRScenePictures.scene(look, .standard)) }

    func testPlacesMatchTheMiniProgram() throws {
        for a in answers {
            let camera = DGCamera(width: a.width, height: a.height), layers = try set(a.look).layers, name = "\(a.look) \(a.width)"
            let f = SRScenePictures.fit(width: a.width, height: a.height, horizon: camera.horizon)
            for (mine, theirs) in zip([f.x, f.y, f.middle, f.horizon], a.fit) { XCTAssertEqual(mine, theirs, accuracy: 0.5, name) }
            let boxes = SRScenePictures.boxes(layers, f), still = SRScenePictures.place(layers, camera: camera).layers
            XCTAssertEqual(boxes.count, 3)
            for i in 0..<3 {
                for b in [boxes[i], still[i]] {
                    for (mine, theirs) in zip([b.x, b.y, b.width, b.height], a.boxes[i]) { XCTAssertEqual(mine, theirs, accuracy: 0.5, "\(name) 第\(i)层") }
                }
            }
        }
    }

    func testLayersPartByDistance() throws {
        var camera = DGCamera(width: 393, height: 852)
        let set = try set(.survival), rest = SRScenePictures.place(set.layers, camera: camera).layers
        camera.pan = 4
        let moved = SRScenePictures.place(set.layers, camera: camera).layers
        XCTAssertEqual(zip(rest, moved).map { ($0.x - $1.x).rounded() }, [3, 7, 12])
        // 减弱动态：不错开
        XCTAssertEqual(SRScenePictures.place(set.layers, camera: camera, still: true).layers, rest)
    }

    func testNoEdgeShows() throws {
        for a in answers {
            let layers = try set(a.look).layers
            for pan in [-20.0, -4, 0, 4, 20] { for push in [-18.0, 0, 0.7, 1.2, 9] { for rise in [-90.0, -30, 0, 40, 160] {
                var camera = DGCamera(width: a.width, height: a.height)
                camera.pan = pan; camera.push = push; camera.rise = rise
                let b = SRScenePictures.place(layers, camera: camera).layers, name = "\(a.look) \(a.width) \(pan) \(push) \(rise)"
                for box in b { XCTAssertLessThanOrEqual(box.x, 0, name); XCTAssertGreaterThanOrEqual(box.x + box.width, a.width, name) }
                XCTAssertLessThanOrEqual(SRScenePictures.cap(over: b[0]).y, 0, name)
                XCTAssertGreaterThanOrEqual(b[2].y + b[2].height, a.height, name)
                for i in 0..<2 { XCTAssertGreaterThan(b[i].y + b[i].height, b[i + 1].y, name) }
            } } }
        }
    }

    func testEveryLookAndPaletteHasPictures() throws {
        for look in DGLook.allCases { for palette in DGPalette.allCases {
            let scene = SRScenePictures.scene(look, palette)
            XCTAssertNotNil(scene, "\(look)-\(palette)")
            // 末世的白是浅底深字，故事底先不换
            XCTAssertEqual(SRScenePictures.story(look, palette) != nil, !(look == .survival && palette == .white), "\(look)-\(palette)")
            guard let scene else { continue }
            XCTAssertEqual(scene.files(.ground).count, 3)
            for file in scene.files(.ground) + scene.files(.story) { XCTAssertNotNil(URL(string: file)); XCTAssertTrue(file.hasPrefix(SRScenePictures.base + "\(look.rawValue)-\(palette.rawValue)-")) }
        } }
        XCTAssertEqual(try set(.cyber).files(.ground)[0], SRScenePictures.base + "cyber-default-far-00bb79b8.webp")
    }

    /// 没有图的、发布者自己配颜色的走旧画法；宠物模式那条路看这一局穿的是什么。
    func testWhichGroundUsesPictures() {
        XCTAssertEqual(SRScenePictures.scene(for: .make(look: .paper, palette: .red), worn: nil)?.palette, .red)
        XCTAssertEqual(SRScenePictures.scene(for: .make(look: .stardust, palette: .white), worn: nil)?.palette, .white)
        XCTAssertNil(SRScenePictures.scene(for: .make(look: .survival, base: "#223344", ink: "#ffffff"), worn: (.survival, .red)))
        XCTAssertEqual(SRScenePictures.scene(for: .make(look: .cyber, palette: .red), worn: nil)?.palette, .red)
        XCTAssertEqual(SRScenePictures.scene(for: .road(.cyber), worn: (.cyber, .blue))?.palette, .blue)
        XCTAssertEqual(SRScenePictures.scene(for: .road(.cyber), worn: (.paper, .blue))?.palette, .standard)
        XCTAssertEqual(SRScenePictures.scene(for: .road(.paper), worn: (.paper, .blue))?.palette, .blue)
        XCTAssertEqual(SRScenePictures.scene(for: .road(.stardust), worn: (.stardust, .red))?.palette, .red)
    }

    func testSwapsWhenStillButNeverWaitsLong() {
        var calm = SRSceneCalm()
        XCTAssertTrue(calm.isCalm(at: 0, since: 0))
        calm.move(at: 10)
        XCTAssertFalse(calm.isCalm(at: 10.49, since: 10)); XCTAssertTrue(calm.isCalm(at: 10.5, since: 10))
        // 一直在动：每一帧都动，等满就换
        for i in 0...20 { calm.move(at: 10 + Double(i) * 0.1); XCTAssertEqual(calm.isCalm(at: 10 + Double(i) * 0.1, since: 10), i >= 15, "\(i)") }
        calm.isEntering = true
        XCTAssertFalse(calm.isCalm(at: 99, since: 98)); XCTAssertTrue(calm.isCalm(at: 99, since: 97))
    }

    /// 没人来用就什么都不取；最后一个走了才放。
    func testHoldsOnlyWhatIsOnScreen() {
        var use = SRSceneUse()
        let slot = SRSceneUse.Slot(look: .cyber, palette: .red, part: .story)
        XCTAssertTrue(use.slots.isEmpty)
        XCTAssertFalse(use.drop(slot))
        XCTAssertTrue(use.hold(slot)); XCTAssertFalse(use.hold(slot))
        XCTAssertFalse(use.drop(slot)); XCTAssertEqual(use.slots, [slot])
        XCTAssertTrue(use.drop(slot)); XCTAssertTrue(use.slots.isEmpty)
    }

    /// 落一下只出一圈。
    func testOneRingPerLanding() {
        var light = SRGroundLight()
        light.pageLanded(now: 3)
        XCTAssertEqual(light.ripples.count, 2); XCTAssertEqual(light.rings.count, 1)
        light.ripple(SRGroundRipple(spot: DGGround(distance: 14, x: 0), strength: 1, born: 4))
        XCTAssertEqual(light.rings.map(\.born), [3, 4])
    }

    func testHalfAPictureIsNotKept() {
        let whole = Data("RIFF".utf8) + Data([8, 0, 0, 0]) + Data("WEBP".utf8) + Data([1, 2, 3, 4])
        XCTAssertTrue(SRScenePictures.isWhole(whole))
        XCTAssertFalse(SRScenePictures.isWhole(whole.dropLast()))
        XCTAssertFalse(SRScenePictures.isWhole(Data("<html>not found</html>".utf8)))
        XCTAssertFalse(SRScenePictures.isWhole(Data()))
    }

    /// 整张图照哪一层的错法摆，都能从那一层倒推回来。
    func testWholeFollowsALayer() throws {
        for a in answers {
            let layers = try set(a.look).layers, camera = DGCamera(width: a.width, height: a.height), place = SRScenePictures.place(layers, camera: camera)
            for (box, layer) in zip(place.layers, layers) {
                let b = SRScenePictures.whole(from: box, layer)
                for (mine, theirs) in zip([b.x, b.y, b.width, b.height], [place.whole.x, place.whole.y, place.whole.width, place.whole.height]) { XCTAssertEqual(mine, theirs, accuracy: 0.01, "\(a.look)") }
            }
        }
    }

    func testOnlyTheWetGroundsAnswerTheFarDie() throws {
        XCTAssertEqual(try set(.survival).gold, SRGroundRGB(205, 122, 44))
        for look in [DGLook.cyber, .stardust, .paper] { XCTAssertNil(try set(look).gold) }
        for look in DGLook.allCases { XCTAssertEqual(try set(look).isSmeared, look == .cyber) }
    }

    /// 平地上没有缝；一道暗的线，线上是缝，旁边不是。
    func testSeams() {
        let w = 40, h = 40
        XCTAssertEqual(SRSceneRelief.seams([UInt8](repeating: 90, count: w * h), width: w, height: h), [UInt8](repeating: 0, count: w * h))
        var light = [UInt8](repeating: 90, count: w * h)
        for y in 0..<h { light[y * w + 20] = 20 }
        let out = SRSceneRelief.seams(light, width: w, height: h)
        XCTAssertEqual(out.count, w * h)
        for y in 0..<h { XCTAssertGreaterThan(out[y * w + 20], 200); XCTAssertEqual(out[y * w + 18], 0); XCTAssertEqual(out[y * w + 5], 0) }
        XCTAssertEqual(SRSceneRelief.seams([1, 2], width: 3, height: 3), [])
    }
}
