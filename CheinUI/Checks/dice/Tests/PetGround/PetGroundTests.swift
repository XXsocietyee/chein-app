import XCTest
@testable import L22StoryRun

/// 标准答案和 vectors/PetGround.json 是同一批，抄成常量，不读文件。
final class PetGroundTests: XCTestCase {
    private let sizes: [(Double, Double)] = [(375, 667), (393, 852), (402, 874), (440, 956)]
    private typealias CellAnswer = (look: DGLook, palette: DGPalette, sky: String, ground: String, ink: String, pool: Double, wet: Double, rain: Double, snow: Double, sun: Double, neon: Double, light: Bool)
    private let cells: [CellAnswer] = [
        (.stardust, .standard, "#0e0e0f", "#131416", "#f2f2f0", 0.27, 0, 0, 0, 0, 0, false),
        (.stardust, .red, "#2d1217", "#31171d", "#fff4f5", 0.27, 0, 0, 0, 0, 0, false),
        (.stardust, .yellow, "#2d260d", "#312a14", "#fffbef", 0.27, 0, 0, 0, 0, 0, false),
        (.stardust, .blue, "#121d19", "#17221f", "#f2f4ef", 0.27, 0, 0, 0, 0, 0, false),
        (.stardust, .white, "#edeef1", "#e6e8eb", "#111318", 0.22, 0, 0, 0, 0, 0, true),
        (.paper, .standard, "#252421", "#262421", "#eee6d2", 0.27, 0, 0, 0, 0, 0, false),
        (.paper, .red, "#ede5d5", "#e9e2d1", "#2a2420", 0.22, 0, 0, 0, 0, 0, true),
        (.paper, .yellow, "#dccaa5", "#d8c7a2", "#2e2416", 0.22, 0, 0, 0, 0, 0, true),
        (.paper, .blue, "#cfb289", "#ccaf87", "#1e140a", 0.22, 0, 0, 0, 0, 0, true),
        (.paper, .white, "#eae6de", "#e5e1d9", "#1f1c18", 0.22, 0, 0, 0, 0, 0, true),
        (.survival, .standard, "#2a3348", "#0c111f", "#e4e7e9", 0.22, 1, 1, 0, 0, 0, false),
        (.survival, .red, "#7d8d9f", "#384f67", "#f3e3e0", 0.22, 0.8, 0.55, 0, 0, 0, false),
        (.survival, .yellow, "#47699c", "#4f6e9c", "#fff2dc", 0.22, 0.25, 0, 0, 1, 0, false),
        (.survival, .blue, "#a7b1be", "#465870", "#eaf0e6", 0.22, 0, 0, 1, 0, 0, false),
        (.survival, .white, "#b3b2aa", "#acafac", "#14202b", 0.22, 0.45, 0, 0, 0, 0, true),
        (.cyber, .standard, "#07070b", "#07080c", "#ecebe4", 0.22, 1, 0, 0, 0, 1, false),
        (.cyber, .red, "#171527", "#181629", "#fff1ec", 0.22, 0.7, 0, 0, 0, 0.7, false),
        (.cyber, .yellow, "#140d0d", "#150d0e", "#ffebdd", 0.22, 0.6, 0, 0, 0, 0.7, false),
        (.cyber, .blue, "#0f1319", "#10141a", "#eef2f6", 0.22, 0.8, 0, 0, 0, 0.4, false),
        (.cyber, .white, "#0c1018", "#0c111a", "#ffffff", 0.22, 0.2, 0, 0, 0, 0.18, false)
    ]
    private let folds: [(look: DGLook, p: Double, angle: Double, opacity: Double)] = [
        (.stardust, 0.1, 1.8000000000000003, 1),
        (.stardust, 0.3, 16.2, 1),
        (.stardust, 0.5, 45, 0.84375),
        (.stardust, 0.7, 73.8, 0.37615740740740733),
        (.stardust, 0.8, 82.8, 0.15624999999999978),
        (.stardust, 0.9, 88.2, 0.01967592592592593),
        (.paper, 0.1, 0.7380510154284128, 1),
        (.paper, 0.3, 10.308070814546868, 1),
        (.paper, 0.5, 35.124843062338776, 1),
        (.paper, 0.7, 78.76289635678137, 0.8856976235602858),
        (.paper, 0.8, 88.01063202527762, 0.5394372357486512),
        (.paper, 0.9, 88.59747563597188, 0.1713077708120716),
        (.survival, 0.1, 2.6753864447086806, 1),
        (.survival, 0.3, 24.078478002378127, 1),
        (.survival, 0.5, 66.88466111771702, 1),
        (.survival, 0.7, 90, 1),
        (.survival, 0.8, 90, 1),
        (.survival, 0.9, 90, 0.5),
        (.cyber, 0.1, 3.6734693877551017, 1),
        (.cyber, 0.3, 14.693877551020407, 1),
        (.cyber, 0.5, 56.938775510204074, 1),
        (.cyber, 0.7, 75.3061224489796, 1),
        (.cyber, 0.8, 86.3265306122449, 1),
        (.cyber, 0.9, 86.3265306122449, 0.7407407407407404)
    ]

    private func seen(_ tone: SRGroundTone, die: Double) -> Double {
        let now = SRGroundRGB(hex: tone.ground).mixed(SRGroundRGB(hex: tone.lit), tone.pool), patch = tone.patch(dieLuminance: die)
        return now.mixed(patch.color, patch.alpha).luminance
    }
    private func skyContrast(_ tone: SRGroundTone) -> Double {
        let shade = tone.topShade()
        return SRGroundRGB(hex: tone.ink).contrast(with: SRGroundRGB(hex: tone.sky).mixed(shade.color, shade.alpha))
    }

    func testTwentyCellsMatchThePrototype() {
        XCTAssertEqual(cells.count, 20)
        for c in cells {
            let t = SRGroundTone.make(look: c.look, palette: c.palette), name = "\(c.look)-\(c.palette)"
            XCTAssertEqual([t.sky, t.ground, t.ink, t.haze], [c.sky, c.ground, c.ink, c.sky], name)
            // 换成场景图的，水洼在图上，至少有图上那么湿
            XCTAssertEqual(t.palette, c.palette, name)
            XCTAssertEqual([t.pool, t.wet, t.rain, t.snow, t.sun, t.neon], [c.pool, max(c.wet, SRScenePictures.scene(c.look, c.palette)?.wet ?? 0), c.rain, c.snow, c.sun, c.neon], name)
            XCTAssertEqual(t.isLight, c.light, name)
            XCTAssertEqual(t.sheet != nil, c.look == .paper, name)
        }
    }

    func testTwentyCellsAreReadable() {
        for look in DGLook.allCases { for palette in DGPalette.allCases {
            let t = SRGroundTone.make(look: look, palette: palette)
            XCTAssertGreaterThanOrEqual(SRGroundRGB(hex: t.ink).contrast(with: SRGroundRGB(hex: t.ground)), 4.5, "\(look)-\(palette)")
            XCTAssertGreaterThanOrEqual(skyContrast(t), 4.5, "\(look)-\(palette)")
            for die in [t.dieLuminance, 0, 0.05, 0.1, 0.2, 0.4, 0.6, 0.8, 1] {
                XCTAssertGreaterThanOrEqual(SRGroundRGB.contrast(seen(t, die: die), die), 1.75 - 1e-9, "\(look)-\(palette) \(die)")
            }
        } }
    }

    func testShadeFromBlackToWhite() {
        for i in 0...100 { for j in 0...100 {
            let g = Double(i) / 100, d = Double(j) / 100, s = SRGroundTone.shade(under: g, dieLuminance: d)
            XCTAssertTrue((0...1).contains(s))
            XCTAssertGreaterThanOrEqual(SRGroundRGB.contrast(s, d), 1.75 - 1e-9)
            let down = (d + 0.05) / 1.95 - 0.05, up = (d + 0.05) * 1.95 - 0.05
            if s != g, down > 0.003, up <= 0.9 { XCTAssertEqual(abs(s - g), min(abs(down - g), abs(up - g)), accuracy: 1e-9) }
        } }
    }

    func testAnyNewPaletteWorks() {
        var r = DGRandom(seed: 5)
        func color() -> String { SRGroundRGB(Double(r.next() % 256), Double(r.next() % 256), Double(r.next() % 256)).hex }
        for i in 0..<800 {
            let t = SRGroundTone.make(look: DGLook.allCases[i % 4], base: color(), ink: color())
            XCTAssertGreaterThanOrEqual(SRGroundRGB(hex: t.ink).contrast(with: SRGroundRGB(hex: t.ground)), 4.5)
            XCTAssertGreaterThanOrEqual(skyContrast(t), 4.5)
            XCTAssertGreaterThanOrEqual(SRGroundRGB.contrast(seen(t, die: t.dieLuminance), t.dieLuminance), 1.75 - 1e-9)
        }
        XCTAssertEqual(SRGroundTone.make(look: .paper, base: "坏的", ink: "#fff").ground, "#888888")
        XCTAssertEqual(SRGroundTone.make(look: .cyber, base: "#ABC", ink: "#000").ground, "#aabbcc")
    }

    func testFoldMatchesThePrototype() {
        for f in folds {
            let pose = SRGroundFold().pose(at: f.p, look: f.look)
            XCTAssertEqual(pose.angle, f.angle, accuracy: 1e-9, "\(f.look) \(f.p)")
            XCTAssertEqual(pose.textOpacity, f.opacity, accuracy: 1e-9, "\(f.look) \(f.p)")
        }
    }

    func testFoldEndsMeet() {
        let fold = SRGroundFold()
        for look in DGLook.allCases {
            let up = fold.pose(at: 0, look: look), flat = fold.pose(at: 1, look: look)
            XCTAssertEqual(up.angle, 0, accuracy: 1e-9); XCTAssertEqual(up.textOpacity, 1, accuracy: 1e-9); XCTAssertEqual(up.dissolve, 0, accuracy: 1e-9)
            XCTAssertEqual(flat.angle, 90, accuracy: 1e-9); XCTAssertEqual(flat.textOpacity, 0, accuracy: 1e-9); XCTAssertEqual(flat.dissolve, 1, accuracy: 1e-9)
            XCTAssertEqual(fold.pose(at: 7, look: look).angle, flat.angle)
            XCTAssertEqual(fold.pose(at: .nan, look: look).angle, up.angle)
        }
        XCTAssertEqual(Set(DGLook.allCases.map { fold.pose(at: 0.5, look: $0).angle }).count, 4)
    }

    func testFlatPageLiesOnTheGround() {
        for size in sizes {
            let camera = DGCamera(width: size.0, height: size.1)
            for angle in [0.0, 30, 60, 90] {
                let m = SRGroundFold.matrix(angle: angle, camera: camera)
                for x in [0, size.0 / 2, size.0] {
                    let p = SRGroundFold.apply(m, x: x, y: size.1)
                    XCTAssertEqual(p.x, x, accuracy: 1e-6); XCTAssertEqual(p.y, size.1, accuracy: 1e-6)
                }
            }
            let top = SRGroundFold.apply(SRGroundFold.matrix(angle: 90, camera: camera), x: 0, y: 0)
            XCTAssertGreaterThan(top.y, camera.horizon); XCTAssertLessThan(top.y, size.1)
        }
    }

    /// 几个数抄自网页跑出来的那一份（vectors/Paper.json），全部角和纤维由 node/Paper.mjs 比。
    func testPaperTownIsTheSameCity() {
        XCTAssertEqual(SRGroundTown.corners.count, 276)
        let c = SRGroundTown.corners[100], s = SRGroundStrand.all(isLight: true)[7]
        for (got, want) in [(c.x, 39.021391), (c.y, 19.828444), (c.distance, 92.386968), (c.u, 4.792773), (c.top, 19.828444), (c.id, 28.281121), (Double(c.row), 0.0), (s.x, 523.236695), (s.y, 533.658079), (s.width, 1.323388)] { XCTAssertEqual(got, want, accuracy: 1e-5) }
        for look in DGLook.allCases { for palette in DGPalette.allCases { XCTAssertEqual(SRGroundTone.make(look: look, palette: palette).isPaved, look == .paper) } }
        XCTAssertFalse(SRGroundTone.road(.paper).isPaved)
    }

    func testTextureRepeatsAndStaysInside() {
        for look in DGLook.allCases { for palette in DGPalette.allCases {
            let a = SRGroundTexture.make(look: look, palette: palette, seed: 7)
            XCTAssertEqual(a, SRGroundTexture.make(look: look, palette: palette, seed: 7))
            XCTAssertNotEqual(a, SRGroundTexture.make(look: look, palette: palette, seed: 8))
            XCTAssertTrue(a.fibres.allSatisfy { (0...410).contains($0.endX) && (0...864).contains($0.endY) && (0...410).contains($0.midX) && (0...864).contains($0.midY) })
            XCTAssertEqual(a.rules.count, look == .paper && palette == .red ? 4 : 0)
        } }
        for size in sizes { for (look, palette) in [(DGLook.stardust, DGPalette.standard), (.survival, .blue)] {
            let texture = SRGroundTexture.make(look: look, palette: palette, seed: 3)
            for push in [0.0, 6, -4] { for scroll in [0.0, 13.7, 500.2] {
                var camera = DGCamera(width: size.0, height: size.1); camera.push = push; camera.pan = push / 4
                let spots = texture.visible(camera: camera, scroll: scroll)
                XCTAssertGreaterThan(spots.count, 150)
                XCTAssertTrue(spots.allSatisfy { $0.x >= 0 && $0.x <= size.0 && $0.y >= camera.horizon && $0.y <= size.1 })
                XCTAssertTrue(spots.allSatisfy { $0.y - camera.horizon >= 10 || $0.alpha < 0.02 })
            } }
        } }
    }

    func testRutsAndStreaks() {
        for seed in 0..<50 {
            let ruts = SRGroundTexture.make(look: .survival, palette: .blue, seed: UInt64(seed)).ruts
            for d in stride(from: 6.0, to: 90, by: 3) { XCTAssertGreaterThan(ruts[1].center(at: d) - ruts[1].half, ruts[0].center(at: d) + ruts[0].half) }
            let cyber = SRGroundTexture.make(look: .cyber, palette: .standard, seed: UInt64(seed))
            XCTAssertEqual(cyber.streaks.count, 14)
            XCTAssertTrue(cyber.streakProfile(count: 128).allSatisfy { $0.count == 128 && $0.allSatisfy { (0...1).contains($0) } })
        }
    }

    func testFeetDoNotSlide() {
        func run(_ fps: Int) -> SRGroundScroll {
            var s = SRGroundScroll()
            for i in 0..<(fps * 7) { s.walk(seconds: 1 / Double(fps), spot: DGGround(distance: 15, x: 0), now: Double(i) / Double(fps)) }
            return s
        }
        let a = run(60), b = run(120), c = run(23)
        XCTAssertEqual(a.offset, 140 * SRGroundScroll.unitsPerFrame, accuracy: 1e-9)
        XCTAssertEqual(a.offset, b.offset, accuracy: 1e-9); XCTAssertEqual(a.offset, c.offset, accuracy: 1e-9)
        XCTAssertEqual(SRGroundScroll.frame(at: a.offset), 12, accuracy: 1e-6)
        XCTAssertEqual(SRGroundScroll.rate(forSpeed: 3.375), 1, accuracy: 1e-9)
        XCTAssertEqual(a.prints.count, 17)
        for (i, p) in a.prints.enumerated() {
            XCTAssertEqual(p.at, 15 + SRGroundScroll.step * Double(i + 1), accuracy: 1e-9)
            XCTAssertEqual(p.x, i % 2 == 1 ? 0.7 : -0.7)
        }
        var long = SRGroundScroll()
        long.walk(frames: 1e6, spot: DGGround(distance: 15, x: 0), now: 1)
        long.walk(frames: -5, spot: DGGround(distance: 15, x: 0), now: 1)
        XCTAssertEqual(long.prints.count, SRGroundScroll.printLimit)
    }

    func testLoopSeam() {
        for mark in SRGroundTexture.make(look: .stardust, palette: .standard, seed: 1).marks.prefix(200) {
            var last = SRGroundTexture.depth(of: mark, scroll: 0)
            for i in 1...900 {
                let d = SRGroundTexture.depth(of: mark, scroll: Double(i) / 10), step = last - d
                XCTAssertTrue(abs(step - 0.1) < 1e-6 || abs(step - 0.1 + mark.period) < 1e-6)
                last = d
            }
        }
    }

    func testLightFollowsAtAnyFrameRate() {
        func run(_ fps: Int) -> SRGroundFollow {
            var f = SRGroundFollow()
            for _ in 0..<fps { _ = f.step(1 / Double(fps), die: DGGround(distance: 14, x: 3), patch: 0.94) }
            return f
        }
        XCTAssertEqual(run(60).distance, run(120).distance, accuracy: 1e-6)
        XCTAssertEqual(run(60).patch, run(120).patch, accuracy: 1e-6)
        var light = SRGroundLight()
        for i in 0..<9 { light.ripple(SRGroundRipple(spot: DGGround(distance: 14, x: 0), strength: 1, born: Double(i))) }
        XCTAssertEqual(light.ripples.map(\.born), [5, 6, 7, 8])
        XCTAssertNil(SRGroundRipple.strength(fallSpeed: 2))
        XCTAssertEqual(SRGroundRipple.strength(fallSpeed: 12), 0.5)
    }

    /// 宠物模式一套主题一种地，配色换了它不变；字在底上、面板上都看得清。
    func testRoadIsOnePerLook() {
        XCTAssertEqual(DGLook.allCases.map { SRGroundRoad.of($0).kind }, [.space, .paper, .snow, .slabs])
        for look in DGLook.allCases {
            let r = SRGroundRoad.of(look), ink = SRGroundRGB(hex: r.ink), t = SRGroundTexture.make(tone: .road(look), seed: 1)
            XCTAssertGreaterThanOrEqual(ink.contrast(with: SRGroundRGB(hex: r.back)), 4.5); XCTAssertGreaterThanOrEqual(ink.contrast(with: SRGroundRGB(hex: r.panel)), 4.5)
            XCTAssertEqual(t.marks.filter { $0.kind == .air }.count, r.dust); XCTAssertEqual(t.marks.filter { $0.kind == .star }.count, look == .stardust ? SRGroundRoad.stars : 0)
        }
    }

    /// 远处那颗：轻轻呼吸不算变，真亮、真灭才换。
    func testFarDieLightHoldsStill() {
        var light = SRGroundLight()
        let spot = DGGround(distance: 23, x: 3.6)
        func give(_ shine: Double) { light.shine(rival: SRGroundLight.Lamp(spot: spot, size: 2.7, shine: shine)) }
        XCTAssertNil(light.rival)
        give(0.5); XCTAssertEqual(light.rival?.shine, 0.5)
        let still = light
        for i in 0..<60 { give(0.5 + 0.08 * sin(Double(i))) }
        XCTAssertEqual(light, still)
        give(0.8); XCTAssertEqual(light.rival?.shine, 0.8)
        give(0.01); XCTAssertEqual(light.rival?.shine, 0)
        give(3); XCTAssertEqual(light.rival?.shine, 1)
        light.shine(rival: nil); XCTAssertNil(light.rival)
        give(0.5); light.shine(rival: SRGroundLight.Lamp(spot: spot, size: 0, shine: 1)); XCTAssertNil(light.rival)
    }
}
