import SRSamples
import XCTest
@testable import SRCore

final class PetSheetTests: XCTestCase {
    /// pets5 组定稿清单里的数（manifest pets5-1）。
    func testSizesMatchTheFinalArt() {
        let want: [(PetAct, PetSheet.Size, Int, Int)] = [(.cheer, .small, 1920, 508), (.cheer, .stage, 2880, 762), (.idle, .small, 1920, 1016), (.idle, .stage, 2880, 1524), (.poke, .stage, 2880, 1143), (.sad, .small, 1920, 508)]
        for (act, size, w, h) in want { for pet in Pet.allCases where !PetSheet(pet, act, size).isWide { let p = PetSheet(pet, act, size).pixels; XCTAssertEqual(p.width, w); XCTAssertEqual(p.height, h, "\(act) \(size)") } }
        XCTAssertEqual(PetSheet(.gudu, .walkf, .stage).path, "gudu/walkf@stage.webp")
    }

    /// 阿蓬重新出过的六张：格子放宽，地址换了，中心和身子大小不变。
    func testPengHasSixWiderSheets() {
        XCTAssertEqual(PetAct.allCases.filter { PetSheet(.peng, $0, .stage).isWide }, PetAct.allCases.filter { [.cheer, .sniff, .talk, .walk, .walkr, .walks].contains($0) })
        for pet in Pet.allCases where pet != .peng { for act in PetAct.allCases { XCTAssertFalse(PetSheet(pet, act, .stage).isWide) } }
        let talk = PetSheet(.peng, .talk, .stage), small = PetSheet(.peng, .walk, .small)
        XCTAssertEqual([talk.pixels.width, talk.pixels.height], [3360, 1260]); XCTAssertEqual([small.pixels.width, small.pixels.height], [2240, 560])
        XCTAssertTrue(talk.url.absoluteString.hasSuffix("pets5-2/peng/talk@stage.webp")); XCTAssertTrue(PetSheet(.peng, .idle, .stage).url.absoluteString.hasSuffix("pets5-1/peng/idle@stage.webp"))
        // 身子在屏幕上一样大：放宽后的一格按倍数放大，和旧格子的每像素大小相同
        for (wide, seat) in [(talk, PetSheet.Size.stage.cell), (small, PetSheet.Size.small.cell)] {
            XCTAssertEqual(Double(wide.cell.width) / wide.spill.across, Double(seat.width), accuracy: 0.01); XCTAssertEqual(Double(wide.cell.height) / wide.spill.up, Double(seat.height), accuracy: 0.01)
        }
    }

    func testFramesStayInsideTheSheet() {
        for act in PetAct.allCases {
            let n = act.clip.frames, seen = Set((0..<600).map { act.frame(at: Double($0) / 60) }), sheet = PetSheet(.peng, act, .stage)
            XCTAssertEqual(seen, Set(0..<n), "\(act)：每一帧都要出现，不多不少")
            XCTAssertLessThan(sheet.origin(frame: n - 1).y + sheet.cell.height, sheet.pixels.height + 1)
        }
    }

    func testPingPongTurnsWithoutRepeatingTheEnds() {
        let step = 1 / PetAct.sad.clip.fps
        XCTAssertEqual((13...18).map { PetAct.sad.frame(at: (Double($0) + 0.5) * step) }, [13, 14, 15, 14, 13, 12])
        XCTAssertEqual((28...32).map { PetAct.sad.frame(at: (Double($0) + 0.5) * step) }, [2, 1, 0, 1, 2])
    }

    func testReducedMotionHoldsOneFrame() { for act in PetAct.allCases { XCTAssertEqual(Set((0..<50).map { act.frame(at: Double($0), reduced: true) }).count, 1) } }

    func testPicksTheSmallSheetOnlyWhenItIsSharpEnough() {
        XCTAssertEqual(PetSheet.size(width: 135, scale: 3), .stage)
        XCTAssertEqual(PetSheet.size(width: 90, scale: 3), .small)
    }

    func testWhoIsPlaying() {
        XCTAssertEqual(Pet.current(run: nil, picked: nil), .peng)
        XCTAssertEqual(Pet.current(run: nil, picked: "mashu"), .mashu)
        XCTAssertEqual(Pet.current(run: nil, picked: "没有的"), .peng)
        XCTAssertEqual(Pet.current(run: Samples.run("还没掷开局"), picked: "mian"), .mian)
        XCTAssertEqual(Pet.current(run: Samples.run("走故事"), picked: "mian"), .peng, "中途换了，下一局才算")
    }

    func testThirtySwitchesStayWithinTheBudget() {
        var cache = SheetCache<Int>()
        for i in 0..<30 {
            let sheet = PetSheet(.douya, PetAct.allCases[i % 13], .stage)
            cache.put(i, for: sheet)
            XCTAssertLessThanOrEqual(cache.bytes, cache.limit); XCTAssertEqual(cache.get(sheet), i)
        }
        cache.put(99, for: PetSheet(.mian, .idle, .small))
        XCTAssertEqual(cache.count, 1, "一局里只留一只")
    }

    func testTrimKeepsWhatIsOnScreen() {
        var cache = SheetCache<Int>()
        let idle = PetSheet(.peng, .idle, .small), walk = PetSheet(.peng, .walk, .small)
        cache.put(1, for: idle); cache.put(2, for: walk); XCTAssertEqual(cache.get(idle), 1)
        cache.trim()
        XCTAssertEqual(cache.get(idle), 1); XCTAssertNil(cache.get(walk))
    }

    func testSamplesCanBeAnyPet() {
        for pet in Pet.allCases {
            let run = Samples.run("支线做完", pet: pet)
            XCTAssertEqual(run.pet, pet)
            XCTAssertTrue(run.side!.gift!.contains(pet.name), pet.name)
        }
        XCTAssertNil(Samples.run("还没掷开局", pet: .mian).pet)
        XCTAssertEqual(PetSheet.still(.gudu, .stage).lastPathComponent, "still@stage.webp")
    }
}
