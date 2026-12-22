import SwiftUI
import XCTest
@testable import Questify

final class StudioKitContractTests: XCTestCase {
    private struct Vector: Decodable {
        let kind, a, b, extra: String
        let cards, pass, fail: [String]
        let number: Int
    }

    func testReviewedProjectionsAndMobilePayloadsMatchTheJavaFixture() throws {
        let now = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-12-20T03:00:00Z"))
        let cases = try JSONDecoder().decode([Vector].self, from: Data(vectors.utf8))
        XCTAssertEqual(cases.count, 42)
        XCTAssertEqual(Set(cases.map(\.kind)), Set(StudioKitEditorKind.allCases.map(\.rawValue)))
        for v in cases {
            let board = StudioKitBoard(kind: v.kind, cards: v.cards, prompt: "观察", number: v.number, challengeId: UUID())
            XCTAssertTrue(StudioKitProjection.valid(board, prompt: "观察"), v.kind)
            XCTAssertNotNil(StudioKitProjection.answer(board, values: v.pass), v.kind)
            XCTAssertTrue(StudioKitRules.accepts(board, v.a, v.b, v.pass, now: now), v.kind)
            XCTAssertFalse(StudioKitRules.accepts(board, v.a, v.b, v.fail, now: now), v.kind)
            XCTAssertEqual(StudioKitRules.rawConsequence(board, v.b, v.pass), v.extra, v.kind)
            XCTAssertEqual(StudioKitRules.rawConsequence(board, v.b, v.fail), "", v.kind)
            let draw = ["coinFlip", "diceRoll", "random"].contains(v.kind)
            XCTAssertEqual(StudioKitRules.consequence(board, v.b, v.pass), draw ? "结果：\(v.extra)。" : v.extra, v.kind)
        }
    }

    @MainActor
    func testEveryEditedKitKeepsIndependentBoardsAndOutcomesAcrossFourFrozenLooks() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appendingPathComponent("library.json")
        let now = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-12-20T03:00:00Z"))
        let cases = try JSONDecoder().decode([Vector].self, from: Data(vectors.utf8))
        let looks: [StudioStory.Style] = [.paper, .cyber, .stardust, .survival]
        var challenges = Set<UUID>()
        for v in cases {
            let empty = StudioKitEditorValue("")
            var editor = StudioKitEditorSession(empty)
            let kind = try XCTUnwrap(StudioKitEditorKind(rawValue: v.kind))
            XCTAssertTrue(editor.choose(kind, confirmed: false))
            let config = StudioKitEditorValue(v.kind, v.a, v.b)
            editor.draft = try XCTUnwrap(StudioKitEditorDraft(reading: config), v.kind)
            XCTAssertTrue(editor.hasChanges, v.kind)
            let applied = try editor.prepared(for: empty)
            XCTAssertEqual(applied, config, v.kind)
            let scene = StudioStory.Scene(game: .kit, prompt: "核对展品", items: applied.kind,
                                          payoff: "已归档", clueA: applied.a, clueB: applied.b)
            var project = StudioProject(draft: .init(title: "夜访", style: .paper, scenes: [scene]))
            // Keep even the scene UUID identical. Only the selected look distinguishes these editions.
            for style in looks {
                project.draft.style = style
                try project.freeze()
                let edition = try XCTUnwrap(project.editions.last)
                var run = edition.run
                run.prepareKit(in: edition.story, now: now)
                let board = try XCTUnwrap(run.kit, v.kind)
                XCTAssertTrue(challenges.insert(board.challengeId).inserted, v.kind)
                XCTAssertEqual(board.kind, v.kind)
                try project.bookmark(run, version: edition.id)
                let saved = run
                let wrong = try attempts(v, on: board).wrong
                XCTAssertFalse(run.submit(.kit(board.challengeId, wrong), for: scene.id, in: edition.story), v.kind)
                run.advance(from: scene.id, in: edition.story)
                XCTAssertEqual(run, saved, v.kind)
            }
            guard project.editions.map(\.story.style) == looks else {
                return XCTFail("Lost a frozen look for \(v.kind)")
            }
            try StudioArchive(projects: [project]).save(to: file)
            var resumed = try XCTUnwrap(StudioArchive.read(from: file).projects.first)
            for (i, edition) in resumed.editions.enumerated() {
                let style = looks[i], story = edition.story
                let label = "\(style.rawValue) / \(v.kind)"
                XCTAssertEqual(story.style.studioLook.style.rawValue, style.rawValue.uppercased(), label)
                XCTAssertEqual(story.style.studioLook.colorScheme, style == .paper ? .light : .dark, label)
                var run = edition.run
                run.prepareKit(in: story, now: now.addingTimeInterval(86_400))
                XCTAssertEqual(run, project.editions[i].run, label)
                let board = try XCTUnwrap(run.kit, label)
                let other = project.editions[(i + 1) % looks.count]
                XCTAssertThrowsError(try resumed.bookmark(run, version: other.id), label)
                let stale = try XCTUnwrap(other.run.kit, label)
                let answer = try attempts(v, on: board, choice: i)
                XCTAssertNotNil(StudioKitProjection.answer(board, values: answer.correct), label)
                XCTAssertFalse(run.submit(.kit(stale.challengeId, answer.correct), for: scene.id, in: story), label)
                XCTAssertTrue(run.submit(.kit(board.challengeId, answer.correct), for: scene.id, in: story), label)
                XCTAssertEqual(run.consequence, answer.extra, label)
                try resumed.bookmark(run, version: edition.id)
            }
            try StudioArchive(projects: [resumed]).save(to: file)
            let reopened = try XCTUnwrap(StudioArchive.read(from: file).projects.first)
            for edition in reopened.editions {
                var run = edition.run
                XCTAssertTrue(run.solved, v.kind)
                XCTAssertEqual(run, resumed.editions[edition.id - 1].run, v.kind)
                let board = try XCTUnwrap(run.kit, v.kind)
                let replay = try attempts(v, on: board, choice: edition.id - 1)
                XCTAssertFalse(run.submit(.kit(board.challengeId, replay.correct), for: scene.id, in: edition.story), v.kind)
                run.advance(from: scene.id, in: edition.story)
                XCTAssertEqual(run.index, edition.story.scenes.count, v.kind)
                XCTAssertNil(run.kit)
                XCTAssertNil(run.consequence)
                XCTAssertTrue(run.valid(in: edition.story), v.kind)
            }
        }
        XCTAssertEqual(challenges.count, 168)
    }

    private func attempts(_ v: Vector, on board: StudioKitBoard, choice: Int = 0) throws
        -> (wrong: [String], correct: [String], extra: String) {
        switch v.kind {
        case "branch", "profile":
            // Sibling editions can finish with different choices despite identical scene IDs.
            let outcomes = v.b.components(separatedBy: "\n")
            let i = choice % outcomes.count
            return (v.fail, [String(i)], outcomes[i])
        case "sort", "silentOrder", "match":
            func remap(_ picks: [String]) throws -> [String] {
                try picks.map { value in
                    let index = try XCTUnwrap(Int(value))
                    let card = try XCTUnwrap(v.cards.indices.contains(index) ? v.cards[index] : nil)
                    return String(try XCTUnwrap(board.cards.firstIndex(of: card)))
                }
            }
            return (try remap(v.fail), try remap(v.pass), "")
        case "coinFlip", "diceRoll", "random":
            let i = board.number
            let card = try XCTUnwrap(board.cards.indices.contains(i) ? board.cards[i] : nil)
            return ([String((i + 1) % board.cards.count)], [String(i)], "结果：\(card)。")
        case "steps", "walk", "photoCheck", "scan", "compass":
            let archive = try XCTUnwrap(v.b.components(separatedBy: "|").last)
            let i = try XCTUnwrap(board.cards.firstIndex(of: archive))
            return (["archive", String(1 - i)], ["archive", String(i)], "")
        default:
            return (v.fail, v.pass, v.extra)
        }
    }

    func testAuthorFileRoundTripBookmarkAndChoiceConsequence() throws {
        let scene = StudioStory.Scene(game: .kit, prompt: "选一条路", items: "branch",
            payoff: "下一扇门打开了。", clueA: "镜廊\n庭院", clueB: "留下一枚印章\n找回钥匙")
        let story = StudioStory(title: "夜访", style: .paper, scenes: [scene])
        XCTAssertEqual(try StudioStory.decodeDocument(story.encodedFile()), story)
        XCTAssertEqual(story.emptyAdaptation().scenes[0].items, "branch")
        XCTAssertTrue(story.emptyAdaptation().scenes[0].clueB.isEmpty)
        var run = StudioRun()
        run.prepareKit(in: story)
        let board = try XCTUnwrap(run.kit)
        run = try JSONDecoder().decode(StudioRun.self, from: JSONEncoder().encode(run))
        run.prepareKit(in: story)
        XCTAssertEqual(board, run.kit)
        XCTAssertFalse(run.submit(.kit(UUID(), ["1"]), for: scene.id, in: story))
        XCTAssertFalse(run.submit(.kit(board.challengeId, ["2"]), for: scene.id, in: story))
        XCTAssertTrue(run.submit(.kit(board.challengeId, ["1"]), for: scene.id, in: story))
        XCTAssertEqual(run.consequence, "找回钥匙")
        run.advance(from: scene.id, in: story)
        XCTAssertNil(run.kit)
        XCTAssertNil(run.consequence)
        XCTAssertTrue(run.valid(in: story))
    }

    // Test target only. Same bytes as Java's fixtures/studio-kit-vectors.json.
    private let vectors = #"""
[
{"kind":"qa","a":"月影展厅\n星砂展厅\n云帆展厅","b":"星砂展厅","cards":["月影展厅","星砂展厅","云帆展厅"],"number":0,"pass":["1"],"fail":["0"],"extra":""},
{"kind":"predict","a":"蓝灯亮起\n银幕落下\n暗门开启","b":"暗门开启","cards":["蓝灯亮起","银幕落下","暗门开启"],"number":0,"pass":["2"],"fail":["1"],"extra":""},
{"kind":"blindTaste","a":"青柚香\n桂花香\n薄荷香\n莓果香","b":"桂花香","cards":["青柚香","桂花香","薄荷香","莓果香"],"number":0,"pass":["1"],"fail":["3"],"extra":""},
{"kind":"musicCorner","a":"玻璃风铃\n木琴回声\n铜钟低鸣\n纸叶沙响","b":"铜钟低鸣","cards":["玻璃风铃","木琴回声","铜钟低鸣","纸叶沙响"],"number":0,"pass":["2"],"fail":["0"],"extra":""},
{"kind":"trueFalse","a":"画框藏有暗格\n画框没有暗格","b":"画框藏有暗格","cards":["画框藏有暗格","画框没有暗格"],"number":0,"pass":["0"],"fail":["1"],"extra":""},
{"kind":"branch","a":"走进镜廊\n登上旋梯\n穿过庭院","b":"镜面浮现一枚星印\n梯顶露出一张旧图\n石凳下藏着一把铜钥匙","cards":["走进镜廊","登上旋梯","穿过庭院"],"number":0,"pass":["1"],"fail":["3"],"extra":"梯顶露出一张旧图"},
{"kind":"profile","a":"色彩观察者\n光影记录者\n纹理收藏者","b":"你发现了颜料中的金粉\n你辨认出墙上的月影\n你读懂了画布背面的纹路","cards":["色彩观察者","光影记录者","纹理收藏者"],"number":0,"pass":["2"],"fail":["3"],"extra":"你读懂了画布背面的纹路"},
{"kind":"estimate","a":"块","b":"128|5","cards":["块"],"number":0,"pass":["133"],"fail":["134"],"extra":""},
{"kind":"typeIn","a":"","b":"雾城美术馆","cards":[],"number":0,"pass":["雾城美术馆"],"fail":["雾城艺术馆"],"extra":""},
{"kind":"note","a":"","b":"","cards":[],"number":0,"pass":["sealed"],"fail":["named"],"extra":""},
{"kind":"diyName","a":"","b":"","cards":[],"number":0,"pass":["named"],"fail":["sealed"],"extra":""},
{"kind":"sort","a":"铺开画布\n勾勒轮廓\n填入色彩\n装裱画框","b":"","cards":["填入色彩","铺开画布","装裱画框","勾勒轮廓"],"number":0,"pass":["1","3","0","2"],"fail":["0","1","2","3"],"extra":""},
{"kind":"silentOrder","a":"晨雾初升\n正午映窗\n暮色入廊\n夜灯点亮","b":"","cards":["夜灯点亮","正午映窗","晨雾初升","暮色入廊"],"number":0,"pass":["2","1","3","0"],"fail":["0","1","2","3"],"extra":""},
{"kind":"match","a":"月纹画框|银色钥匙\n星纹画框|金色钥匙\n叶纹画框|绿色钥匙","b":"","cards":["月纹画框","星纹画框","叶纹画框","绿色钥匙","银色钥匙","金色钥匙"],"number":0,"pass":["4","5","3"],"fail":["3","4","5"],"extra":""},
{"kind":"classify","a":"朱红颜料|甲\n湖蓝颜料|乙\n橙黄颜料|甲\n靛青颜料|乙","b":"","cards":["朱红颜料","湖蓝颜料","橙黄颜料","靛青颜料"],"number":0,"pass":["0","1","0","1"],"fail":["0","1","1","0"],"extra":""},
{"kind":"compare","a":"圆月浮雕\n方窗素描\n弯月浮雕\n长桥油画","b":"圆月浮雕|弯月浮雕","cards":["圆月浮雕","方窗素描","弯月浮雕","长桥油画"],"number":0,"pass":["0","2"],"fail":["0","3"],"extra":""},
{"kind":"pricePair","a":"云帆版画\n星河版画\n晨露版画\n暮光版画","b":"星河版画|暮光版画","cards":["云帆版画","星河版画","晨露版画","暮光版画"],"number":0,"pass":["1","3"],"fail":["1","2"],"extra":""},
{"kind":"barter","a":"银羽徽章\n月纹书签\n星砂玻璃珠\n密室地图\n展柜钥匙\n暗纹拓片","b":"月纹书签|展柜钥匙","cards":["银羽徽章","月纹书签","星砂玻璃珠","密室地图","展柜钥匙","暗纹拓片"],"number":0,"pass":["1","4"],"fail":["1","5"],"extra":""},
{"kind":"coinFlip","a":"月纹朝上\n星纹朝上","b":"","cards":["月纹朝上","星纹朝上"],"number":1,"pass":["1"],"fail":["0"],"extra":"星纹朝上"},
{"kind":"diceRoll","a":"红色展柜\n橙色展柜\n黄色展柜\n绿色展柜\n蓝色展柜\n紫色展柜","b":"","cards":["红色展柜","橙色展柜","黄色展柜","绿色展柜","蓝色展柜","紫色展柜"],"number":4,"pass":["4"],"fail":["3"],"extra":"蓝色展柜"},
{"kind":"random","a":"镜湖画室\n浮云画室\n星灯画室\n花影画室","b":"","cards":["镜湖画室","浮云画室","星灯画室","花影画室"],"number":2,"pass":["2"],"fail":["1"],"extra":"星灯画室"},
{"kind":"reaction","a":"","b":"1200","cards":[],"number":1200,"pass":["ms","1200"],"fail":["ms","1201"],"extra":""},
{"kind":"ballShake","a":"","b":"8","cards":[],"number":8,"pass":["shake","8"],"fail":["shake","7"],"extra":""},
{"kind":"quietHold","a":"","b":"6","cards":[],"number":6,"pass":["still","7"],"fail":["still","5"],"extra":""},
{"kind":"countdown","a":"","b":"12","cards":[],"number":12,"pass":["ms","12000"],"fail":["ms","12001"],"extra":""},
{"kind":"stopwatch","a":"","b":"10","cards":[],"number":10,"pass":["ms","10500"],"fail":["ms","10501"],"extra":""},
{"kind":"imageGuess","a":"key\n银色羽毛\n铜制钥匙\n玻璃星星\n木雕小船","b":"铜制钥匙","cards":["key","银色羽毛","铜制钥匙","玻璃星星","木雕小船"],"number":0,"pass":["2"],"fail":["0"],"extra":""},
{"kind":"jigsaw","a":"moon","b":"","cards":["moon"],"number":0,"pass":["0","1","2","3","4","5","6","7","8"],"fail":["1","0","2","3","4","5","6","7","8"],"extra":""},
{"kind":"scratchCard","a":"银箔下藏着月纹印记","b":"","cards":["银箔下藏着月纹印记"],"number":0,"pass":["scratch","60"],"fail":["scratch","59"],"extra":""},
{"kind":"hiddenObject","a":"白瓷花瓶\n褐色画架\n蓝绒座椅\n金色羽毛\n透明灯罩","b":"金色羽毛","cards":["白瓷花瓶","褐色画架","蓝绒座椅","金色羽毛","透明灯罩"],"number":3,"pass":["3"],"fail":["2"],"extra":""},
{"kind":"bingo","a":"月牙\n飞鸟\n小船\n树叶\n星辰\n铜铃\n花瓣\n石桥\n太阳","b":"","cards":["月牙","飞鸟","小船","树叶","星辰","铜铃","花瓣","石桥","太阳"],"number":0,"pass":["0","4","8"],"fail":["0","4","7"],"extra":""},
{"kind":"hangman","a":"星\n光\n画\n廊\n云\n月\n灯\n影","b":"星光画廊","cards":["灯","画","月","星","影","廊","云","光"],"number":4,"pass":["星光画廊"],"fail":["月光画廊"],"extra":""},
{"kind":"mixer","a":"庭院风声\n展厅脚步\n远处钟声\n屋檐雨滴","b":"2|0|3|1","cards":["庭院风声","展厅脚步","远处钟声","屋檐雨滴"],"number":0,"pass":["2","0","3","1"],"fail":["2","1","3","1"],"extra":""},
{"kind":"shout","a":"","b":"","cards":[],"number":0,"pass":["tap","4"],"fail":["tap","3"],"extra":""},
{"kind":"slowTask","a":"","b":"15","cards":[],"number":15,"pass":["seconds","16"],"fail":["seconds","14"],"extra":""},
{"kind":"dailySign","a":"","b":"","cards":["2026-12-20"],"number":0,"pass":["day","2026-12-20"],"fail":["day","2026-12-19"],"extra":""},
{"kind":"timeWindow","a":"14:00\n17:30\n晨光展览档案\n午后展览档案","b":"午后展览档案","cards":["14:00","17:30","晨光展览档案","午后展览档案"],"number":0,"pass":["archive","3"],"fail":["archive","2"],"extra":""},
{"kind":"steps","a":"东廊足迹记录\n西廊足迹记录","b":"60|东廊足迹记录","cards":["东廊足迹记录","西廊足迹记录"],"number":60,"pass":["steps","60"],"fail":["steps","59"],"extra":""},
{"kind":"walk","a":"庭院短径图\n花园长径图","b":"120|花园长径图","cards":["庭院短径图","花园长径图"],"number":120,"pass":["meters","125"],"fail":["meters","119"],"extra":""},
{"kind":"photoCheck","a":"展签文字档案\n画框轮廓档案","b":"1|展签文字档案","cards":["展签文字档案","画框轮廓档案"],"number":1,"pass":["vision","1"],"fail":["vision","0"],"extra":""},
{"kind":"scan","a":"星灯展柜档案\n月影展柜档案","b":"CHEIN-MOON728|月影展柜档案","cards":["星灯展柜档案","月影展柜档案"],"number":0,"pass":["scan","CHEIN-MOON728"],"fail":["scan","CHEIN-MOON729"],"extra":""},
{"kind":"compass","a":"北侧天窗方位图\n南侧拱门方位图","b":"350|北侧天窗方位图","cards":["北侧天窗方位图","南侧拱门方位图"],"number":350,"pass":["bearing","5"],"fail":["bearing","6"],"extra":""}
]
"""#
}
