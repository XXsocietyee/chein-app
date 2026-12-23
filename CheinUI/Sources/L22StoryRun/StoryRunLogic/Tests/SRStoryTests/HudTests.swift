import XCTest
import SRCore
@testable import SRStory

/// 顶栏第二排。数字从网页量来，见 `CheinUI/Checks/story/WEB-A2-U.md`。
final class HudTests: XCTestCase {
    // MARK: 罗盘

    func testTurnsTheShortWay() {
        XCTAssertEqual(StoryCompass.turn(from: 359, to: 1), 361); XCTAssertEqual(StoryCompass.turn(from: 1, to: 359), -1)
        XCTAssertEqual(StoryCompass.turn(from: 10, to: 100), 100); XCTAssertEqual(StoryCompass.turn(from: 361, to: 350), 350)
        XCTAssertEqual(StoryCompass.turn(from: -1, to: 0), 0); XCTAssertEqual(StoryCompass.turn(from: 725, to: 0), 720)
        XCTAssertEqual(StoryCompass.turn(from: 30, to: .nan), 30)
    }
    /// 一直往一个方向走，累出来的角度再大，也每次最多转半圈，停的方向是对的。
    func testManyTurns() {
        var angle = 0.0
        for step in 0..<400 {
            let to = Double(step * 137 % 360), next = StoryCompass.turn(from: angle, to: to)
            XCTAssertLessThanOrEqual(abs(next - angle), 180)
            XCTAssertEqual((next - to).truncatingRemainder(dividingBy: 360), 0, accuracy: 1e-9)
            angle = next
        }
    }

    // MARK: 那一行字

    func testLabel() {
        func of(_ m: Int?, _ has: Bool = true, _ ending: Bool = false) -> String? { StoryHudLabel.of(metres: m, hasStop: has, isEnding: ending)?.text(english: false) }
        XCTAssertEqual(of(140), "140 米"); XCTAssertEqual(of(21), "21 米"); XCTAssertEqual(of(20), "到了"); XCTAssertEqual(of(0), "到了")
        XCTAssertNil(of(nil), "不知道多远就不写")
        XCTAssertEqual(of(nil, false), "本章走完"); XCTAssertEqual(of(300, false), "本章走完")
        XCTAssertEqual(of(nil, false, true), "结局")
        XCTAssertEqual(StoryHudLabel.metres(140).spoken(english: false), "离下一站 140 米")
    }
    func testTitle() {
        XCTAssertEqual(StoryHudTitle.text(theme: "最后一件失物", chapter: "失物柜台"), "最后一件失物 · 失物柜台")
        XCTAssertEqual(StoryHudTitle.text(theme: "最后一件失物", chapter: "结局 · 天亮"), "最后一件失物 · 天亮")
        XCTAssertEqual(StoryHudTitle.text(theme: "", chapter: "失物柜台"), "失物柜台")
    }

    // MARK: 进度、背包

    func testProgress() {
        XCTAssertNil(StoryHudProgress(done: 0, total: nil)); XCTAssertNil(StoryHudProgress(done: 0, total: 0)); XCTAssertNil(StoryHudProgress(done: nil, total: 8))
        XCTAssertEqual(StoryHudProgress(done: 0, total: 8)?.text, "0/8"); XCTAssertEqual(StoryHudProgress(done: 2, total: 8)?.share, 0.25)
        XCTAssertEqual(StoryHudProgress(done: 9, total: 8)?.share, 1)
    }
    func testBagCount() {
        var read = StoryToolsRead(scope: "a", topic: "最后一件失物", stops: [StoryToolsStop(id: 1, name: "旧物柜台")])
        XCTAssertNil(StoryHudBag.count(read), "没有背包就没有按钮")
        read.bag = StoryThemeBag(); XCTAssertEqual(StoryHudBag.count(read), 0, "空的背包还是有")
        read.stops[0].photo = URL(string: "https://example.com/a.jpg"); XCTAssertEqual(StoryHudBag.count(read), 1)
    }

    // MARK: 尺寸

    func testHeights() {
        let l = StoryHudLayout(scale: 1)
        XCTAssertEqual(l.height(hasLabel: true), 63); XCTAssertEqual(l.height(hasLabel: false), 46)
        XCTAssertEqual(l.sealLeft(label: "280 米"), 76); XCTAssertEqual(l.sealLeft(label: "本章走完"), 76)
        XCTAssertGreaterThan(StoryHudLayout(scale: 3.1).sealLeft(label: "本章走完"), 76)
    }
    /// 四种手机宽、字最大时也是一行；分屏那么窄才把进度挪下去。
    func testOneRowOnEveryPhone() {
        let progress = StoryHudProgress(done: 10, total: 12)
        for width in [375.0, 393, 402, 440] { for scale in [1.0, 1.4, 3.1] { for label in ["12000 米", "本章走完"] {
            XCTAssertFalse(StoryHudLayout(scale: scale).stacks(width: width, label: label, progress: progress, buttons: 3), "\(width) \(scale)")
        } } }
        let narrow = StoryHudLayout(scale: 1.4)
        XCTAssertTrue(narrow.stacks(width: 320, label: "本章走完", progress: progress, buttons: 3))
        XCTAssertFalse(narrow.stacks(width: 320, label: "本章走完", progress: nil, buttons: 3))
        XCTAssertGreaterThan(narrow.height(hasLabel: false, stacked: true), 46)
    }
    /// 网页 390 × 844、安全区 47：正文上边从 166 开始出来，有红印是 172，再用 34 看清。
    func testTopFade() {
        func page(_ sealed: Bool, _ hud: Double = 63) -> StoryPageLayout { StoryPageLayout(width: 390, height: 844, safeTop: 47, safeBottom: 34, sealed: sealed, hud: hud) }
        XCTAssertEqual(page(false).hudTop, 100)
        XCTAssertEqual(page(false).seen, 166...844, "开题时只收看得见的字")
        XCTAssertEqual(47 + StoryNoticeMotion.top, 148, "得到东西的提示在这一排下面")
        XCTAssertEqual(page(false).fadeStart, 166); XCTAssertEqual(page(false).fadeTop, 200)
        XCTAssertEqual(page(true).fadeStart, 172); XCTAssertEqual(page(false, 46).fadeStart, 149)
    }
    func testFaceStaysInsideTheCell() {
        let web = StoryHudFace.of(.peng)
        XCTAssertEqual(web.x, 0.2736, accuracy: 0.001); XCTAssertEqual(web.y, 0.2457, accuracy: 0.001); XCTAssertEqual(web.width, 0.4715, accuracy: 0.001)
        for pet in Pet.allCases {
            let f = StoryHudFace.of(pet)
            XCTAssertGreaterThanOrEqual(f.x, 0); XCTAssertLessThanOrEqual(f.x + f.width, 1)
            XCTAssertGreaterThanOrEqual(f.y, 0); XCTAssertLessThanOrEqual(f.y + f.width / StoryHudFace.cell, 1)
        }
    }
}
