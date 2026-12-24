import XCTest
@testable import SRCore
@testable import SRStory

final class StoryBodyTests: XCTestCase {
    private typealias Source = StoryBody.Source
    private func url(_ name: String) -> URL { URL(string: "https://example.com/\(name).jpg")! }
    private func station(_ id: Int, done: Bool) -> [StoryBlock] {
        [StoryBlock(id: "1/\(id).stop", kind: .stop(StoryStop(id: id, name: "第 \(id) 站", state: done ? .done(.none) : .open)))] + (done ? [StoryBlock(id: "1/\(id).story", kind: .text("第 \(id) 站的话"))] : [])
    }
    private var sources: [Source] {
        [Source(type: "cap", key: "z", content: "这一章说完了。", cap: "end"), Source(type: "text", key: "a", content: "今晚是最后一夜。\n\n明早八点，车就到。"), Source(type: "mood", key: "m"),
         Source(type: "node", key: "n1", node: 11), Source(type: "text", key: "b", content: "架子上还有一件。"),
         Source(type: "image", key: "p", pictures: [.init(url: url("签"))], alt: "一张旧签"), Source(type: "node", key: "n2", node: 12),
         Source(type: "line", key: "c", content: "「听得见。」"), Source(type: "cap", key: "o", content: "先听它说。", cap: "open")]
    }
    private func weave(_ sources: [Source], done: Set<Int>, shown: URL? = nil, known: Set<Int> = [11, 12]) -> (words: [String], stations: Set<Int>) {
        let made = StoryBody.blocks(chapter: "1", sources, done: done, shown: shown) { known.contains($0) ? self.station($0, done: done.contains($0)) : nil }
        XCTAssertEqual(Set(made.blocks.map(\.id)).count, made.blocks.count, "id 不重复")
        return (made.blocks.map { switch $0.kind { case .text(let t): t; case .image(_, let alt, let aspect): "图：\(alt) \(aspect)"; case .stop(let s): "站 \(s.id) \(s.isDone)"; default: "别的" } }, made.stations)
    }

    func testNothingAfterTheFirstOpenStationIsShown() {
        XCTAssertEqual(weave(sources, done: []).words, ["先听它说。", "今晚是最后一夜。\n明早八点，车就到。", "站 11 false"])
        XCTAssertEqual(weave(sources, done: []).stations, [11])
        let one = weave(sources, done: [11])
        XCTAssertEqual(one.words, ["先听它说。", "今晚是最后一夜。\n明早八点，车就到。", "站 11 true", "第 11 站的话", "架子上还有一件。", "图：一张旧签 0.0", "站 12 false"])
        // 第二站先做完：照样停在第一站，后面的字不露
        XCTAssertEqual(weave(sources, done: [12]).stations, [11, 12], "主机也不许把第二站的话接在后面")
        XCTAssertFalse(weave(sources, done: [12]).words.contains { $0.contains("架子上") || $0.contains("听得见") || $0.contains("说完了") })
    }
    func testTheClosingWordsWaitForEveryStation() {
        XCTAssertEqual(weave(sources, done: [11, 12]).words.suffix(3), ["第 12 站的话", "「听得见。」", "这一章说完了。"])
        XCTAssertFalse(weave(sources, done: [11]).words.contains("这一章说完了。"))
    }
    func testAnUnknownStationOrAnOpenChoiceStopsTheStory() {
        let gone = weave(sources, done: [11, 12], known: [11])
        XCTAssertEqual(gone.words.last, "图：一张旧签 0.0"); XCTAssertEqual(gone.stations, [11, 12])
        let fork = weave([Source(type: "text", key: "a", content: "前面"), Source(type: "branch", key: "f", content: "走哪边"), Source(type: "text", key: "b", content: "后面")], done: [])
        XCTAssertEqual(fork.words, ["前面"])
    }
    func testPicturesKeepTheirPlaceAndTheChapterPictureIsNotRepeated() {
        let all = [Source(type: "image", key: "h", pictures: [.init(url: url("章首"))]), Source(type: "gallery", key: "g", pictures: [.init(url: url("一")), .init(url: url("二"))], alt: "两张"),
                   Source(type: "dream", key: "d", pictures: [.init(url: url("三"), line: "它一直在响")])]
        XCTAssertEqual(weave(all, done: [], shown: url("章首")).words, ["图：两张 0.0", "图： 0.0", "图：它一直在响 0.0", "它一直在响"])
    }
    func testKeysAreTheServersSoTheDieLandsWhereItWasPut() {
        let made = StoryBody.blocks(chapter: "7", [Source(type: "text", key: "k3", content: "甲"), Source(type: "text", key: "k3", content: "乙"), Source(type: "text", content: "丙")], done: [], shown: nil) { _ in nil }
        XCTAssertEqual(made.blocks.map(\.id), ["7/k3", "7/b1", "7/b2"])
    }
    func testAuthorMarksBecomeWords() {
        XCTAssertEqual(StoryBody.plain("[手写] 给{玩家}的\r\n\n {shop|这家店}还开着 "), "给你的\n这家店还开着")
        XCTAssertEqual(StoryBody.plain("{shop}"), "{shop}")
        XCTAssertEqual(StoryBody.plain("[手写]"), "")
    }
}
