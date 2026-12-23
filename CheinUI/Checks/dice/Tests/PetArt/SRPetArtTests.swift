import XCTest
@testable import L22StoryRun

/// 标准答案和 vectors/PetArt.json 是同一批（真的跑小程序的 move.js、cam.js 和网页的公式得来的），抄成常量，不读文件。
final class SRPetArtTests: XCTestCase {
    private let boxes: [(width: Double, height: Double, name: String, distance: Double, x: Double, box: [Double])] = [
        (393, 852, "clock", 27, 1.4, [151.1389614, 139.1179628, 148.3760154, 347.9423106]),
        (393, 852, "tree", 60, 2.4, [203.8172693, 266.4821288, 35.5287028, 83.552816]),
        (393, 852, "gate", 27, 0, [68.1105991, 229.31429, 263.3439128, 253.5142825]),
        (393, 852, "mailbox", 157, 2.4, [194.5303978, 241.9416286, 22.5496189, 48.6778653]),
        (375, 667, "clock", 27, 1.4, [151.9884827, 144.7378888, 116.1582186, 272.3914568])
    ]
    private let caps: [(swing: Double, fur: Double, time: Double, x: Double, y: Double, lean: Double, angle: Double)] = [
        (0, 0, 0, 0, 0.985, 0, 0),
        (0, 0, 0.9, 0, 0.985, -0.0383855, -0.0383855),
        (0, -0.07, 0, 0, 0.964, 0, 0),
        (0, -0.07, 0.9, 0, 0.964, -0.0383855, -0.0383855),
        (0.3, 0, 0, -0.0487608, 0.9776305, 0.09, -0.21),
        (0.3, 0, 0.9, -0.0487608, 0.9776305, 0.0516145, -0.2483855),
        (0.3, -0.07, 0, -0.0425549, 0.9575685, 0.09, -0.21),
        (0.3, -0.07, 0.9, -0.0425549, 0.9575685, 0.0516145, -0.2483855),
        (0.3, 0.1, 0, -0.0576264, 1.0062906, 0.09, -0.21),
        (0.3, 0.1, 0.9, -0.0576264, 1.0062906, 0.0516145, -0.2483855),
        (-0.6, 0, 0, 0.093166, 0.9561804, -0.18, 0.42),
        (-0.6, 0, 0.9, 0.093166, 0.9561804, -0.2183855, 0.3816145),
        (-0.6, -0.07, 0, 0.0813085, 0.9388483, -0.18, 0.42),
        (-0.6, -0.07, 0.9, 0.0813085, 0.9388483, -0.2183855, 0.3816145),
        (-0.6, 0.1, 0, 0.1101053, 0.9809404, -0.18, 0.42),
        (-0.6, 0.1, 0.9, 0.1101053, 0.9809404, -0.2183855, 0.3816145)
    ]
    private static func play(turned: Double = 0, speed: Double = 0, down: Bool = false, hits: Int = 0, minute: Double? = nil, open: Double = 0, lift: Double = 0) -> SRPetArtPlay {
        var p = SRPetArtPlay()
        p.turned = turned; p.speed = speed; p.isDown = down; p.hits = hits; p.minute = minute; p.open = open; p.lift = lift
        return p
    }
    private let camera = DGCamera(width: 393, height: 852), hours = 15.3416667

    private func same(_ name: String, _ width: Double, _ height: Double, _ shift: Double, _ scale: Double, _ top: Double, _ mouth: Double?, _ picture: [Double], _ layers: [String]) {
        guard let t = SRPetArtTable.thing("o:" + name) else { return XCTFail(name) }
        XCTAssertEqual([t.width, t.height, t.shift, t.scale, t.top], [width, height, shift, scale, top], name); XCTAssertEqual(t.mouth, mouth, name)
        XCTAssertEqual([t.picture.width, t.picture.height, t.picture.x, t.picture.y], picture, name); XCTAssertEqual(t.layers.map(\.name), layers, name)
        if let spin = t.spin { XCTAssertNotNil(t.axis(spin), name) }
    }
    func testTableMatchesTheMiniProgram() {
        same("gramo", 9.8, 12.8, 0.2, 1, 11, nil, [8.086, 8.134, -0.09, -1.035], ["shine", "horn", "arm", "grip"])
        same("telegraph", 9.4, 5, 0, 1.12, 5, nil, [13.031, 4.677, -1.284, -0.62], ["lever", "front", "lamp"])
        same("clock", 9.4, 17.5, 0, 0.82, 17, nil, [8.026, 18.821, -0.148, -1.105], ["hour", "min", "bell", "front"])
        same("rail", 17.2, 10.8, 0, 0.78, 10.5, nil, [17.294, 11.816, 0.364, -0.819], [])
        same("portico", 16, 14.7, 0, 0.8, 14.6, nil, [16.77, 16.397, 0.078, -1.357], [])
        same("camera", 6.3, 14, 0.6, 1, 13, nil, [6.969, 15.064, 0.173, -0.917], [])
        same("frame", 9.6, 11.8, 0, 1, 11.5, nil, [9.69, 12.252, 0.01, -0.49], [])
        same("mailbox", 5.8, 11.6, 0, 1, 11.6, 8.1, [5.816, 12.555, 0, -0.825], [])
        same("sign", 8.5, 11.6, 2.9, 1, 11.6, nil, [2.612, 12.16, -0.006, -0.362], ["a", "b"])
        same("gate", 14, 12.6, 0, 0.8, 15.5, nil, [14.601, 14.056, 0.182, -0.898], ["left", "right", "front"])
        same("tree", 10, 14.9, 0.1, 0.85, 15, nil, [4.12, 9.689, 0.085, -0.283], ["crown"])
        same("safe", 9.6, 9.7, 0, 1, 9.8, nil, [11.26, 11.361, -0.251, -1.067], ["wheel", "dial"])
        same("well", 9.3, 11.3, 0.3, 1, 11.4, nil, [9.959, 12.491, -0.133, -0.843], ["rope", "bucket", "front", "arm", "grip"])
        same("meter", 6.6, 12.5, 0, 1, 12.4, nil, [7.817, 13.276, -0.247, -0.506], ["mark", "knob"])
        same("radio", 11, 13.5, 0, 1, 10, nil, [12.092, 14.368, -0.049, -0.614], ["horn", "needle", "knob"])
        same("boat", 16.4, 12.3, 0.5, 0.72, 11.5, 4, [17.098, 11.309, 0.608, -0.838], ["smoke"])
        same("seal", 8.4, 8.7, 0, 1, 9, nil, [8.483, 2.679, -0.004, -1.007], ["stamp"])
        same("crate", 8.4, 5.4, 0, 1, 5.4, 5, [10.051, 6.209, -0.286, -0.595], [])
        same("column", 3.4, 12, 0, 1, 12, nil, [4.36, 12.828, -0.077, -0.56], [])
        same("doll", 6.8, 10.4, 0, 0.95, 10.4, nil, [6.906, 11.263, 0, -0.757], [])
        same("robot", 8.6, 13.7, 0, 0.82, 13.4, nil, [6.515, 8.913, -0.091, -0.733], ["key", "left", "right", "head0", "head1", "head2", "head3", "head4", "eye"])
        same("projector", 10.8, 13.2, 0, 0.82, 13, nil, [9.527, 10.713, -0.238, -0.383], ["beam", "reel2", "reel"])
        XCTAssertEqual(SRPetArtTable.things.count, 22)
        XCTAssertEqual(SRPetArtTable.clockFace?.x ?? 0, -0.934548, accuracy: 1e-6); XCTAssertEqual(SRPetArtTable.clockFace?.y ?? 0, 7.326808, accuracy: 1e-6)
    }
    func testEveryNameTheAppKnowsHasAPicture() {
        for thing in SRPetModeThing.allCases { XCTAssertTrue(SRPetArtTable.has(SRPetArtSource.thing(thing.rawValue)), thing.rawValue) }
        for part in SRPetModePart.allCases { XCTAssertEqual(SRPetArtSource.item(part.rawValue), "p:" + part.rawValue); XCTAssertTrue(SRPetArtTable.has("p:" + part.rawValue)) }
        for paper in SRPetModePaper.allCases {
            let code = SRPetArtSource.item(paper.rawValue)
            XCTAssertEqual(code, (paper == .stamp ? "p:" : "c:") + paper.rawValue); XCTAssertTrue(SRPetArtTable.has(code))
            if paper != .stamp { XCTAssertEqual((SRPetArtTable.small(code)?.ratio ?? 1) < 1, paper.isTall) }
        }
        for look in DGLook.allCases { XCTAssertTrue(SRPetArtTable.has(SRPetArtSource.ball(look))) }
    }
    func testAddresses() {
        XCTAssertEqual(SRPetArtSource.file("o:clock").flatMap { SRPetArtSource.url($0, SRPetArtSource.lighting(.survival)) }?.absoluteString, SRPetArtSource.base + "snow/o-clock.webp")
        XCTAssertEqual(DGLook.allCases.map(SRPetArtSource.lighting), [.night, .paper, .snow, .night])
        XCTAssertEqual(SRPetArtSource.files("o:projector"), ["o-projector", "o-projector-beam", "o-projector-reel"], "两个片盘是同一张图")
        XCTAssertEqual(SRPetArtSource.buttonFile("o:clock"), "o-clock-all"); XCTAssertEqual(SRPetArtSource.buttonFile("o:mailbox"), "o-mailbox"); XCTAssertNil(SRPetArtSource.buttonFile("x:cookie"))
        XCTAssertNil(SRPetArtSource.file("o:旧棚子")); XCTAssertEqual(SRPetArtSource.files("o:旧棚子"), [])
        let codes = SRPetArtTable.things.keys.map { "o:" + $0 } + SRPetArtTable.smalls.keys
        XCTAssertEqual(Set(codes.flatMap { SRPetArtSource.files($0) }).count, 94); XCTAssertEqual(Set(codes.compactMap { SRPetArtSource.buttonFile($0) }).count, 46)
    }

    /// 每层六个数：转多少、横挪、竖挪、横拉、竖拉、多透。
    private func moves(_ name: String, _ play: SRPetArtPlay, _ dt: Double, _ steps: Int, _ time: Double, _ angle: Double, _ want: [(String, [Double])]) {
        guard let thing = SRPetArtTable.thing("o:" + name) else { return XCTFail(name) }
        var m = SRPetArtMotion()
        for _ in 0..<steps { m.step(play, dt) }
        let q = SRPetArtMove.Input(motion: m, play: play, time: time, hours: hours, still: false, picture: thing.picture)
        XCTAssertEqual(SRPetArtMove.whole(name, q).angle, angle, accuracy: 1e-6, name)
        var mine: [(String, SRPetArtPose)] = []
        for layer in thing.layers { for p in SRPetArtMove.poses(name, layer.name, q) { mine.append((layer.name == "reel2" ? "reel" : layer.name, p)) } }
        XCTAssertEqual(mine.map(\.0), want.map(\.0), name)
        for (one, answer) in zip(mine, want) {
            let p = one.1, got: [Double] = [p.angle, p.dx, p.dy, p.scaleX, p.scaleY, p.alpha]
            for (x, y) in zip(got, answer.1) { XCTAssertEqual(x, y, accuracy: 1e-6, "\(name) \(one.0)") }
        }
    }
    func testLayersMoveLikeTheMiniProgram() {
        moves("gramo", Self.play(turned: 1.1, speed: 5), 1 / 60.0, 12, 1.2, 0, [("shine", [0, -0.1377463, -0.0055488, 1, 1, 1]), ("horn", [0, 0, 0, 0.9851383, 0.9851383, 1]), ("arm", [-0.5928641, 0, 0, 1, 0.5469338, 1]), ("grip", [0, 0.0536659, -0.0953889, 1, 1, 1])])
        moves("telegraph", Self.play(turned: 4.4, speed: 2, down: true), 0.05, 1, 2.86, 0, [("lever", [0.125, 0, 0, 1, 1, 1]), ("front", [0, 0, 0, 1, 1, 1]), ("lamp", [0, 0, 0, 1, 1, 1])])
        moves("clock", Self.play(hits: 1, minute: 0.8), 1 / 60.0, 12, 3.69, 0, [("hour", [1.7496926, 0, 0, 1, 1, 1]), ("min", [0.8, 0, 0, 1, 1, 1]), ("bell", [0.4053626, 0, 0, 1, 1, 1]), ("front", [0, 0, 0, 1, 1, 1])])
        moves("sign", Self.play(turned: -2.6, speed: 9), 1 / 30.0, 45, 2.03, 0, [("b", [0, 0, 0, 0.9817022, 1, 1])])
        moves("gate", Self.play(turned: 1.1, speed: 5), 1 / 60.0, 12, 1.2, 0, [("left", [0, 0, 0, 1, 1, 1]), ("right", [0, 0, 0, 1, 1, 1]), ("front", [0, 0, 0, 1, 1, 1])])
        moves("gate", Self.play(open: 1, lift: 1), 0.05, 1, 5.35, 0, [("left", [0, 0, 0, 0.7254082, 1, 1]), ("right", [0, 0, 0, 1.056746, 1, 1]), ("front", [0, 0, 0, 1, 1, 1])])
        moves("tree", Self.play(), 0.05, 1, 0.37, 0, [("crown", [-0.0039226, 0, 0, 1, 1, 1])])
        moves("safe", Self.play(turned: 1.1, speed: 5), 1 / 60.0, 12, 1.2, 0, [("wheel", [-0.33, 0, 0, 1, 1, 1]), ("dial", [1.1, 0, 0, 1, 1, 1])])
        moves("well", Self.play(turned: 1.1, speed: 5), 1 / 60.0, 12, 1.2, 0, [("rope", [0, 0, 0, 1, 1, 1]), ("bucket", [0, 0, 0, 1, 1, 1]), ("front", [0, 0, 0, 1, 1, 1]), ("arm", [-0.5928641, 0, 0, 1, 0.5469338, 1]), ("grip", [0, 0.0490962, -0.0699901, 1, 1, 1])])
        moves("well", Self.play(turned: 0.35, lift: 0.4), 1 / 60.0, 12, 6.18, 0, [("rope", [0, 0, 0, 1, 0.654902, 1]), ("bucket", [0, 0, -0.1409014, 1, 1, 1]), ("front", [0, 0, 0, 1, 1, 1]), ("arm", [-0.1245199, 0, 0, 1, 0.9467026, 1]), ("grip", [0, 0.0188901, -0.0077659, 1, 1, 1])])
        moves("meter", Self.play(turned: -2.6, speed: 9), 1 / 30.0, 45, 2.03, 0, [("knob", [-2.6, 0, 0, 1, 1, 1])])
        moves("radio", Self.play(turned: 1.1, speed: 5), 1 / 60.0, 12, 1.2, 0, [("horn", [0, 0, 0, 1.0273884, 1.0273884, 1]), ("needle", [0, -0.0690288, -0.0040666, 1, 1, 1]), ("knob", [1.1, 0, 0, 1, 1, 1])])
        moves("boat", Self.play(), 0.05, 1, 0.37, 0.0079171, [("smoke", [0, -0.0168792, -0.0353347, 0.3577, 0.3577, 0.48895]), ("smoke", [0, -0.0675674, -0.1414449, 0.8443333, 0.8443333, 0.3056167]), ("smoke", [0, -0.1182555, -0.247555, 1.5309667, 1.5309667, 0.1222833])])
        moves("seal", Self.play(hits: 1, minute: 0.8), 1 / 60.0, 12, 3.69, 0, [("stamp", [0, 0, -1.0295394, 1, 1, 1])])
        moves("doll", Self.play(), 0.05, 1, 0.37, -0.0115666, [])
        moves("robot", Self.play(turned: 1.1, speed: 5), 1 / 60.0, 12, 1.2, 0, [("key", [0, 0, 0, 1, 0.4535961, 1]), ("left", [0, 0, 0, 1, 0.8920207, 1]), ("right", [0, 0, 0, 1, 0.8920207, 1]), ("head2", [0, 0, 0, 1, 1, 1]), ("eye", [0, 0, 0, 0.9393727, 1, 0.3993176]), ("eye", [0, 0.2883723, 0, 0.9393727, 1, 0.3993176])])
        moves("robot", Self.play(turned: -2.6, speed: 9), 1 / 30.0, 45, 2.03, 0, [("key", [0, 0, 0, 1, 0.8568888, 1]), ("left", [0, 0, 0, 1, 0.996425, 1]), ("right", [0, 0, 0, 1, 0.996425, 1]), ("head0", [0, 0, 0, 1, 1, 1]), ("eye", [0, -0.0643111, 0, 0.7316889, 1, 0.7999013]), ("eye", [0, 0.1603056, 0, 0.7316889, 1, 0.7999013])])
        moves("projector", Self.play(turned: 4.4, speed: 2, down: true), 0.05, 1, 2.86, 0, [("beam", [0, 0, 0, 1, 1, 0.34]), ("reel", [4.4, 0, 0, 1, 1, 1]), ("reel", [4.4, 0, 0, 1, 1, 1])])
    }
    func testStillKeepsTheResultAndDropsTheShaking() {
        guard let bell = SRPetArtTable.thing("o:clock"), let gate = SRPetArtTable.thing("o:gate") else { return XCTFail() }
        var hit = SRPetArtMotion(); hit.swing = 1
        XCTAssertEqual(SRPetArtMove.poses("clock", "bell", .init(motion: hit, play: .init(), time: 0.2, hours: 1, still: true, picture: bell.picture)).first?.angle, 0)
        let done = SRPetArtPlay.progress(0, isDone: true)
        XCTAssertLessThan(SRPetArtMove.poses("gate", "left", .init(motion: .settled(done), play: done, time: 0, hours: 0, still: true, picture: gate.picture)).first?.scaleX ?? 1, 0.2)
        XCTAssertEqual(SRPetArtPlay.progress(.nan).open, 0); XCTAssertEqual(SRPetArtPlay.progress(3).lift, 1)
    }
    func testClockReadsRealTime() {
        let h = SRPetArtMove.hands(15.5)
        XCTAssertEqual(h.minute, .pi, accuracy: 1e-9); XCTAssertEqual(h.hour, 3.5 * .pi / 6, accuracy: 1e-9); XCTAssertEqual(SRPetArtMove.hands(.infinity).hour, 0)
    }

    func testStandsWhereTheMiniProgramPutsIt() {
        for a in boxes {
            guard let item = SRPetArtItem.standing(a.name, at: DGGround(distance: a.distance, x: a.x)), let t = SRPetArtTable.thing(item.code),
                  let s = SRPetArtPlan.sheets(item, camera: DGCamera(width: a.width, height: a.height), look: .paper, time: 0, still: true).first else { XCTFail(a.name); continue }
            let h = s.width * t.picture.height / t.picture.width, corner = s.matrix.at(-s.width / 2, -h / 2)
            for (x, y) in zip([corner.x, corner.y, s.width, h], a.box) { XCTAssertEqual(x, y, accuracy: 1e-5, a.name) }
        }
    }
    func testBadNumbersDrawNothing() {
        XCTAssertNil(SRPetArtItem.standing("旧棚子", at: DGGround(distance: 27, x: 0)))
        for item in [SRPetArtItem("x:cookie", at: DGGround(distance: 0.5, x: 0)), SRPetArtItem("x:cookie", at: DGGround(distance: 20, x: 0), height: .nan), SRPetArtItem("x:cookie", at: DGGround(distance: 20, x: 0), scale: 0), SRPetArtItem("x:没有", at: DGGround(distance: 20, x: 0))] {
            XCTAssertTrue(SRPetArtPlan.sheets(item, camera: camera, look: .paper, time: 0).isEmpty)
        }
    }
    func testFarFirstAndThePetInBetween() {
        let items = [14.0, 60, 17, 27, 27].map { SRPetArtItem("x:cookie", at: DGGround(distance: $0, x: 0)) }
        XCTAssertEqual(SRPetArtPlan.order(items, pet: 17, half: .behind), [1, 3, 4, 2]); XCTAssertEqual(SRPetArtPlan.order(items, pet: 17, half: .inFront), [0])
        XCTAssertEqual(SRPetArtPlan.order(items, pet: nil, half: .behind).count, 5); XCTAssertTrue(SRPetArtPlan.order(items, pet: nil, half: .inFront).isEmpty)
        XCTAssertEqual(SRPetArtPlan.haze(70), 1); XCTAssertEqual(SRPetArtPlan.haze(1000), 0.2, accuracy: 1e-9)
    }
    func testShadows() {
        XCTAssertEqual(SRPetArtShadow.stops.map(\.at), [0, 0.35, 1]); XCTAssertEqual(SRPetArtShadow.stops.map(\.alpha), [1, 0.55, 0])
        guard let tree = SRPetArtItem.standing("tree", at: DGGround(distance: 27, x: 1)) else { return XCTFail() }
        XCTAssertNil(SRPetArtPlan.shadow(tree, camera: camera, look: .stardust)); XCTAssertEqual(tree.shadow?.width ?? 0, 10 * 0.85 * 0.62, accuracy: 1e-9)
        for look in [DGLook.paper, .survival, .cyber] {
            let s = SRPetArtPlan.shadow(tree, camera: camera, look: look), foot = camera.project(tree.spot)
            XCTAssertEqual(s?.alpha, 0.5); XCTAssertEqual(s?.x, foot.x); XCTAssertEqual(SRPetArtShadow.color(look), SRPetPlace.shade(look))
            XCTAssertTrue(s.map { abs($0.y - foot.y) < $0.halfHeight } ?? false)
        }
        XCTAssertGreaterThan(SRPetArtShadow.falling(height: 1).width, SRPetArtShadow.falling(height: 12).width); XCTAssertGreaterThan(SRPetArtShadow.ball(height: 0).width, SRPetArtShadow.ball(height: 8).width)
    }

    func testCapMatchesTheWeb() {
        for a in caps {
            let c = SRPetArtCap.place(tall: 0.98, fur: a.fur, swing: a.swing, time: a.time)
            for (x, y) in zip([c.x, c.y, c.lean, c.angle], [a.x, a.y, a.lean, a.angle]) { XCTAssertEqual(x, y, accuracy: 1e-6) }
        }
    }
    func testCapFollowsEachHead() {
        var seen: Set<Double> = []
        for pet in DGPet.allCases {
            let tall = SRPetShape.of(pet).tall, c = SRPetArtCap.place(tall: tall)
            XCTAssertEqual(c.y, tall + 0.005, accuracy: 1e-9); seen.insert(c.y)
            XCTAssertGreaterThan(c.y + 0.13, tall); XCTAssertLessThan(c.y - 0.13, tall, "下沿插在毛里")
            XCTAssertLessThan(SRPetArtCap.place(tall: tall, fur: -0.1).y, c.y, "毛被按下去，纸也下去")
            let over = SRPetArtCap.place(tall: tall, swing: 0.4)
            XCTAssertGreaterThan(over.lean, 0); XCTAssertLessThan(over.angle, 0, "身子歪过去的多，纸只歪回来三成")
            XCTAssertEqual(over.angle, -0.4 * 0.7, accuracy: 1e-9)
        }
        XCTAssertEqual(seen.count, 5); XCTAssertEqual(SRPetArtCap.place(tall: 0.98, time: 1, still: true).lean, 0)
        let item = SRPetArtCap.place(tall: 0.98).item("c:card", at: DGGround(distance: 17, x: 1), size: 5, lift: 2, mark: 3)
        XCTAssertEqual(item.height, 0.985 * 5 + 2, accuracy: 1e-9); XCTAssertEqual(item.mark, 3); XCTAssertEqual(SRPetArtPlan.order([item], pet: 17, half: .behind), [0], "在宠物后面")
    }

    func testDetailAndCache() {
        XCTAssertEqual([100.0, 200, 300, 900].map { SRPetArtDetail.need(pixels: $0, native: 480) }, [.quarter, .half, .full, .full]); XCTAssertLessThan(SRPetArtDetail.quarter, .full)
        var c = SRPetArtCache()
        for i in 0..<13 { XCTAssertEqual(c.add("f\(i)", bytes: 900_000, frame: min(i, 12)), []) }
        XCTAssertEqual(c.add("g", bytes: 900_000, frame: 13), ["f0"], "放最久没画的")
        c.use("f1", frame: 14); XCTAssertEqual(c.add("h", bytes: 900_000, frame: 14), ["f2"], "刚画过的不放")
        _ = c.add("大", bytes: 13_000_000, frame: 15); XCTAssertTrue(c.files.contains("大") && c.files.contains("h"), "正画着的绝不放")
        _ = c.trim(frame: 20); XCTAssertEqual(c.bytes, 0); XCTAssertTrue(c.files.isEmpty)
    }

    func testBridgeFromTheModeStage() {
        let spot = DGGround(distance: 27, x: 1)
        var rig = SRPetPlayRig(.gate); rig.open(1)
        let gate = SRPetArtItem(SRPetModeItem(.thing(.gate), spot, scale: 0.8), rig: rig, look: .paper)
        XCTAssertEqual(gate?.code, "o:gate"); XCTAssertEqual(gate?.motion.open, 1); XCTAssertEqual(gate, SRPetArtItem.standing("gate", at: spot, play: gate?.play ?? .init(), motion: gate?.motion))
        XCTAssertNil(SRPetArtItem(SRPetModeItem(.tag("旧棚子"), spot), look: .paper)); XCTAssertNil(SRPetArtItem(SRPetModeItem(.puff, spot), look: .paper))
        XCTAssertEqual(SRPetArtItem(SRPetModeItem(.paper(.poster, mark: 2), spot), look: .paper)?.mark, 2)
        let ball = SRPetArtItem(SRPetModeItem(.ball, spot, height: 3), look: .cyber, falls: true)
        XCTAssertEqual(ball?.code, "x:ball-cyber"); XCTAssertEqual(ball?.height ?? 0, 3 + SRPetModeBall.radius, accuracy: 1e-9); XCTAssertNotNil(ball?.shadow)
        XCTAssertNil(SRPetArtItem(SRPetModeItem(.part(.crank), spot, height: 6), look: .paper)?.shadow, "举在头顶的没有影子")
        var robot = SRPetPlayRig(.robot); robot.hit(true)
        XCTAssertEqual(SRPetArtItem(SRPetModeItem(.thing(.robot), spot, scale: 0.82), rig: robot, look: .paper)?.motion.eyes ?? 0, 1, accuracy: 1e-9)
    }
}
