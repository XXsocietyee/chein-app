import XCTest
@testable import QuestifyCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// r17 L25 city-orientation parity: expected values were produced by the mini-program's own
/// `theme-look.normalizeLook`, `route-fly.layoutFromCoords` and `xmas-play` helpers (origin/r16-z25).
final class PlayCityParityL25Tests: XCTestCase {
    private func result(_ json: String) throws -> PlayNodesResult {
        try JSONDecoder().decode(PlayNodesResult.self, from: Data(json.utf8))
    }

    // MARK: look_json

    func testPlayNodesReadsLookKeyTheServerSends() throws {
        // PlayNodeQueryApplication: data.put("look", selectLookJsonById(...)) — a JSON string under `look`.
        let r = try result(#"{"topicId":9,"nodes":[],"look":"{\"style\":\"CYBER\",\"palette\":\"RED\",\"params\":{\"neon\":\"CYAN_PINK\"}}"}"#)
        XCTAssertEqual(r.themeFacts.look?.style, "CYBER")
        XCTAssertEqual(r.themeFacts.look?.palette, "RED")
        XCTAssertEqual(r.themeFacts.look?.neon, "CYAN_PINK")
        let legacy = try result(#"{"topicId":9,"nodes":[],"look_json":{"style":"PAPER"}}"#)
        XCTAssertEqual(legacy.themeFacts.look?.style, "PAPER")
        XCTAssertNil(try result(#"{"topicId":9,"nodes":[],"look":"not json"}"#).themeFacts.look)
    }

    func testNormalizerMatchesMiniProgram() throws {
        let doc = try JSONDecoder().decode(PlayWireValue.self, from: Data(#"""
        {"style":"stardust","palette":"xmas","story":{"year":"1937年","guide":"  老周  ","povs":["甲","","乙"],
         "keep":"一枚铜扣子一枚铜扣子一枚铜扣子一枚铜扣子一枚","mark":"封"},
         "times":["dusk","x","",""],"weathers":{"0":"RAIN","2":"SNOW"},"gate":"paper","weather":"fog","textFx":"INK","map":"2077"}
        """#.utf8))
        let look = try XCTUnwrap(PlayThemeLookTokens(document: doc))
        XCTAssertEqual(look.style, "STARDUST")
        XCTAssertEqual(look.palette, "XMAS")
        XCTAssertTrue(look.isXmas)
        XCTAssertEqual(look.params, ["density": "NORMAL", "drift": "SLOW", "tone": "WHITE"])
        XCTAssertEqual(look.times, ["DUSK"])
        XCTAssertEqual(look.weathers, ["RAIN", "", "SNOW"])
        XCTAssertEqual(look.gate, "PAPER")
        XCTAssertEqual(look.skin("pop"), "STARDUST")
        XCTAssertEqual(look.weather, "FOG")
        XCTAssertEqual(look.textFx, "ink")
        XCTAssertEqual(look.map, "2077")
        XCTAssertEqual(look.story, .init(year: 1937, guide: "老周", keep: "一枚铜扣子一枚铜扣子一枚铜扣子一枚铜扣子", mark: "封", povs: ["甲", "乙"]))
        XCTAssertEqual(look.chapterLook(1).weather, "FOG")
        XCTAssertEqual(look.chapterLook(2).weather, "SNOW")
        XCTAssertEqual(look.paragraphTextFx(5), "ink")
    }

    func testXmasOnlyOnStardustAndTransitions() throws {
        // Port note (r17 on the preview line): this line keeps XMAS on the tokens and paints it only on STARDUST
        // (CYThemeLook maps it to DEFAULT elsewhere), and resolves AUTO to 星尘 IRIS (PlayFullStoryH3Tests).
        XCTAssertEqual(PlayThemeLookTokens(style: "PAPER", palette: "XMAS", neon: nil)?.isXmas, false)
        XCTAssertEqual(PlayThemeLookTokens(style: "STARDUST", palette: nil, neon: nil)?.resolvedTransition, "IRIS")
        XCTAssertEqual(PlayThemeLookTokens(style: "CYBER", palette: nil, neon: nil)?.resolvedTransition, "SURGE")
        let survival = try JSONDecoder().decode(PlayWireValue.self, from: Data(#"{"style":"SURVIVAL","weather":"RAIN","params":{"climate":"sand"}}"#.utf8))
        let look = try XCTUnwrap(PlayThemeLookTokens(document: survival))
        XCTAssertNil(look.weather, "survival weather comes from the palette, never the field")
        XCTAssertEqual(look.params["climate"], "SAND")
        // Port note: a present but unknown style is STARDUST on this line (theme-look.js:101, PlayFullStoryH3Tests).
        XCTAssertEqual(PlayThemeLookTokens(style: "NEON", palette: nil, neon: nil)?.style, "STARDUST")
    }

    // MARK: 出发前 + 飞越

    func testDepartureBriefLiveRead() throws {
        let r = try result(#"""
        {"topicId":9,"nodes":[{"nodeId":1,"name":"1 · 外滩源","address":"圆明园路"},{"nodeId":2,"name":"2 · 乍浦路桥","addressHidden":true}]}
        """#)
        let doc = try JSONDecoder().decode(PlayWireValue.self, from: Data(#"{"style":"PAPER","times":["NIGHT"],"story":{"year":1937,"guide":"老周","open":"走吧","povs":["甲","乙"]}}"#.utf8))
        let brief = try XCTUnwrap(PlayDepartureBrief.make(look: PlayThemeLookTokens(document: doc), nodes: r.nodes))
        XCTAssertEqual(brief.when, .night)
        XCTAssertEqual(brief.stats.map(\.unit), [.stops, .year], "live read: no minutes / km, chapters dropped, year appended")
        XCTAssertEqual(brief.stats.map(\.value), ["2", "1937"])
        XCTAssertEqual(brief.firstName, "外滩源")
        XCTAssertEqual(brief.firstAddress, "圆明园路")
        XCTAssertEqual(brief.povs, ["甲", "乙"])
        XCTAssertEqual(brief.guide, "老周")
        XCTAssertEqual(brief.guideLine, "走吧")
        XCTAssertNil(PlayDepartureBrief.make(look: nil, nodes: r.nodes), "no look = legacy cover card")
    }

    func testFlyLayoutKilometresMatchMiniProgram() throws {
        let layout = try XCTUnwrap(PlayRouteFlyLayout.layout([(121.4737, 31.2304), (121.4800, 31.2350), (121.4900, 31.2320)]))
        XCTAssertEqual(layout.kilometres, 1.79, accuracy: 0.0001)
        XCTAssertEqual(layout.coordinates.count, 36)
        XCTAssertEqual(layout.coordinates.first!.latitude, 31.2304, accuracy: 1e-6)
        XCTAssertNil(PlayRouteFlyLayout.layout([(121.4, 31.2)]))
    }

    // MARK: 圣诞收尾

    func testXmasFinaleModel() throws {
        let r = try result(#"""
        {"topicId":9910101,"topicName":"圣诞寻树 · 上海 · 外滩一线","nodes":[
          {"nodeId":1,"name":"和平饭店 · 大堂","done":true,"picUrl":"https://example.com/a.jpg","hookText":"得徽章「铃铛」"},
          {"nodeId":2,"name":"选择","done":true,"hookText":"跟哪个幽灵走？"},
          {"nodeId":3,"name":"终点 · 外滩源 · 草坪","done":true,"imgUrl":"https://example.com/b.jpg,https://example.com/c.jpg"}]}
        """#)
        var seq = [0.0, 0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.5].makeIterator()
        let finale = PlayXmasFinale.make(topicID: r.topicID, topicName: r.topicName, nodes: r.nodes, stored: nil,
                                         now: Date(timeIntervalSince1970: 1_766_000_000), random: { seq.next() ?? 0 })
        XCTAssertEqual(finale.tiles.map(\.name), ["和平饭店", "外滩源"])
        XCTAssertEqual(finale.tiles.map(\.own), [true, false])
        XCTAssertEqual(finale.tiles[1].imageURL, "https://example.com/b.jpg")
        XCTAssertEqual(finale.badges, ["铃铛"])
        XCTAssertEqual(finale.city, "上海")
        XCTAssertEqual(finale.route, "外滩一线")
        XCTAssertEqual(finale.serial, "No.55000")
        XCTAssertEqual(finale.code, "ADGK-NSVY")
        XCTAssertFalse(finale.carol)
        let again = PlayXmasFinale.make(topicID: r.topicID, topicName: r.topicName, nodes: r.nodes, stored: (no: "No.1", code: "AAAA-BBBB", date: "2026.12.24"))
        XCTAssertEqual(again.serial, "No.1")
        XCTAssertEqual(again.date, "2026.12.24")
        XCTAssertTrue(PlayXmasFinale.isCarol(9920101))
        XCTAssertFalse(PlayXmasFinale.isCarol(9920102))
        XCTAssertNil(PlayXmasFinale.make(topicID: 9920001, topicName: nil, nodes: r.nodes, stored: nil).serial)
    }
}
