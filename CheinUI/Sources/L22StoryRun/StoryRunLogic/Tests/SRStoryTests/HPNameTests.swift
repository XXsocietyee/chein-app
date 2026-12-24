import SRCore
import SRSamples
import XCTest
@testable import SRStory

/// HP 叫什么：没起、起过、起了空格；没开掷骰的主题一个字不变；源码里不再写死。
final class HPNameTests: XCTestCase {
    private func read(_ values: [StoryThemeBag.Value], run: RunState?) -> StoryToolsRead {
        StoryToolsRead(scope: "u1/r1", topic: "最后一件失物", stops: [], run: run, bag: StoryThemeBag(values: values))
    }

    func testNames() {
        for own in [nil, "", " ", " \n", "生命", "生命值", " 生命值 ", "Health"] as [String?] { XCTAssertEqual(StoryHPName.of(own), "HP", own ?? "nil") }
        XCTAssertEqual(StoryHPName.of("保温储备"), "保温储备"); XCTAssertEqual(StoryHPName.of(" 体温 "), "体温")
        for own in [nil, "", "幸运", "幸运值", "Luck"] as [String?] { XCTAssertNil(StoryHPName.ownLuck(own)) }
        XCTAssertEqual(StoryHPName.ownLuck("手气"), "手气")
    }

    func testSentences() {
        XCTAssertEqual(["{hp}归零了", "没{hp}了。", "把{hp}撞满", "{hp}还剩 3"].map { StoryHPName.line($0) }, ["HP 归零了", "没 HP 了。", "把 HP 撞满", "HP 还剩 3"])
        XCTAssertEqual(StoryHPName.line("没{hp}了。", "体温"), "没体温了。"); XCTAssertEqual(StoryHPName.line("走不动了。"), "走不动了。")
    }

    func testNamesComeFromTheTheme() {
        let run = Samples.run("走故事")
        XCTAssertEqual(read([], run: run).names, StoryStatNames()); XCTAssertEqual(read([], run: run).names.hp, "HP"); XCTAssertNil(read([], run: run).names.luck)
        let own = read([.init(id: "hp", name: "体温", value: "3"), .init(id: "luck", name: "手气", value: "2")], run: run).names
        XCTAssertEqual(own.hp, "体温"); XCTAssertEqual(own.luck, "手气")
        XCTAssertEqual(read([.init(id: "hp", name: "生命值", value: "3"), .init(id: "luck", name: "幸运值", value: "2")], run: run).names, StoryStatNames())
    }

    /// 没开掷骰：背包里照样是主题自己那份的名字和数，不改叫 HP，也没有画小图的那三样。
    func testThemesWithoutDiceStayTheSame() {
        let bag = StoryBagView(read([.init(id: "hp", name: "生命值", value: "3", max: "5"), .init(id: "luck", name: "幸运值", value: "2")], run: nil))
        XCTAssertEqual(bag.stats.map(\.name), ["生命值", "幸运值"]); XCTAssertEqual(bag.stats.map(\.kind), [nil, nil]); XCTAssertEqual(bag.stats.map(\.value), ["3", "2"])
        XCTAssertEqual(bag.zero, [])
    }

    /// 掷骰这一局的源码里，除了 `StoryHPName` 那一处，不再有写死的两个旧名字。注释不算。
    func testNoOldNameIsLeft() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        // 别的代理正在改的两份（b9-duel、b10-points），改完了把它们从这里删掉；最后一份是没开掷骰的样例，照旧。
        let others = ["Dice/Duel/Logic/SRDuelLines.swift", "Dice/Duel/SRDuelDealView.swift"], plain = ["Story/Tools/StoryToolsPreviews.swift"]
        let only = "StoryRunLogic/Sources/SRStory/Bar/StoryHPName.swift"
        var bad: [String] = [], seen = 0, hasName = false
        for case let file as URL in try XCTUnwrap(FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil)) where file.pathExtension == "swift" {
            let path = String(file.path.dropFirst(root.path.count + 1))
            if path.hasPrefix("StoryRunLogic/Tests/") || path.contains("/.build/") || others.contains(path) || plain.contains(path) { continue }
            seen += 1
            for (i, line) in try String(contentsOf: file, encoding: .utf8).components(separatedBy: "\n").enumerated() {
                let code = line.range(of: "//").map { String(line[..<$0.lowerBound]) } ?? line
                guard code.contains("生命") else { continue }
                if path == only { hasName = true } else { bad.append("\(path):\(i + 1)") }
            }
        }
        XCTAssertGreaterThan(seen, 200, "没找到源码"); XCTAssertTrue(hasName); XCTAssertEqual(bad, [])
    }
}
