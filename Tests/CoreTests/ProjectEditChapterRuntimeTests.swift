import XCTest
@testable import QuestifyCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// cloud-1209 content-gaps: the chapter runtime fields (章节奖励 / 章末消耗 / 章末配给 / 互斥选项 / 背包 / 途中彩蛋)
/// round-trip through the real edit-detail decoder and save payload, and fields the editor does not know survive.
/// Same fixture route as `ProjectEditAuthorSaveContractTests` (synthetic values only).
@MainActor final class ProjectEditChapterRuntimeTests: XCTestCase {
    private let themeText = """
    {"schemaVersion":1,"capacity":6,"allowDiscard":true,"grants":[],"events":[],"futureField":{"a":1},
     "items":[{"id":"i1","kind":"ITEM","name":"Water","image":"https://example.invalid/w.png"},
              {"id":"m1","kind":"MEDAL","name":"Star","image":"https://example.invalid/s.png"}],
     "chapters":[{"index":0,"hpCost":2,"luckCost":0,"futureChapterField":"keep",
                  "grants":[{"itemId":"i1","quantity":1,"timing":"START"}],
                  "eggs":[{"id":"e1","name":"Fox","content":"A fox crosses","trigger":"TIME","threshold":10,
                           "rewards":[{"itemId":"m1","quantity":1}],"futureEggField":"keep"}]}]}
    """

    private func detail() throws -> Data {
        var root = try JSONDecoder().decode([String: ProjectEditJSON].self, from: ProjectEditRemoteFixtures.detail(product: .freeExplore))
        guard var body = root["data"]?.object, var topic = body["topic"]?.object,
              var chapters = body["chapters"]?.array, var chapter = chapters.first?.object else { throw ProjectEditError.invalidContract }
        topic["themeRuntimeConfig"] = .string(themeText)
        chapter["rewardText"] = .string("A lantern for the road")
        chapters[0] = .object(chapter)
        body["topic"] = .object(topic); body["chapters"] = .array(chapters); root["data"] = .object(body)
        return try JSONEncoder().encode(root)
    }

    private func snapshot() throws -> ProjectEditSnapshot {
        try ProjectEditContract.decodeEditDetail(detail(), expectedTopicID: 71, owner: .personal)
    }

    private func theme(_ payload: [String: ProjectEditJSON]) throws -> [String: ProjectEditJSON] {
        let text = try XCTUnwrap(payload["themeRuntimeConfig"]?.text)
        return try JSONDecoder().decode([String: ProjectEditJSON].self, from: Data(text.utf8))
    }

    func testReadbackShowsEveryChapterField() throws {
        let draft = try snapshot().draft
        XCTAssertEqual(ProjectEditChapterRuntime.rewardText(draft.chapters[0]), "A lantern for the road")
        XCTAssertEqual(ProjectEditChapterRuntime.costs(in: draft, chapterIndex: 0), [.init(key: "HP", amount: 2)])
        XCTAssertEqual(ProjectEditChapterRuntime.grant(itemID: "i1", in: draft, chapterIndex: 0), .init(timing: .start, quantity: 1))
        XCTAssertEqual(ProjectEditChapterRuntime.grant(itemID: "m1", in: draft, chapterIndex: 0), .init(timing: .off, quantity: 1))
        let eggs = ProjectEditChapterRuntime.eggs(in: draft, chapterIndex: 0)
        XCTAssertEqual(eggs.map(\.name), ["Fox"])
        XCTAssertEqual(eggs.first?.rewards, [.init(itemID: "m1", quantity: 1)])
        XCTAssertEqual(eggs.first?.extra["futureEggField"], .string("keep"))
        XCTAssertNil(ProjectEditChapterRuntime.eggIssue(eggs, in: draft))
        XCTAssertEqual(ProjectEditChapterRuntime.backpack(in: draft), .init(capacity: 6, allowDiscard: true))
    }

    func testUneditedSaveSendsTheSameFields() throws {
        let baseline = try snapshot()
        let payload = try ProjectEditContract.payload(baseline.draft, topicID: 71, scope: baseline.scope, baseline: baseline)
        let chapter = try XCTUnwrap(payload["chapters"]?.array?.first?.object)
        XCTAssertEqual(chapter["rewardText"], .string("A lantern for the road"))
        let sent = try theme(payload)
        let original = try JSONDecoder().decode([String: ProjectEditJSON].self, from: Data(themeText.utf8))
        XCTAssertEqual(sent, original)
    }

    func testEditsRoundTripAndKeepUnknownFields() throws {
        let baseline = try snapshot()
        var draft = baseline.draft
        draft.chapters[0] = ProjectEditChapterRuntime.settingRewardText("Two lanterns", on: draft.chapters[0])
        draft = try ProjectEditChapterRuntime.settingCosts([.init(key: "HP", amount: 3)], chapterIndex: 0, in: draft)
        draft = try ProjectEditChapterRuntime.settingGrant(.init(timing: .end, quantity: 2), itemID: "i1", chapterIndex: 0, in: draft)
        draft = try ProjectEditChapterRuntime.settingGrant(.init(timing: .start, quantity: 1), itemID: "m1", chapterIndex: 0, in: draft)
        var eggs = ProjectEditChapterRuntime.eggs(in: draft, chapterIndex: 0)
        eggs[0].trigger = .steps; eggs[0].threshold = 500
        eggs.append(.new(id: "e2"))
        draft = try ProjectEditChapterRuntime.settingEggs(eggs, chapterIndex: 0, in: draft)
        draft = try ProjectEditChapterRuntime.settingBackpack(.init(capacity: 8, allowDiscard: false), in: draft)

        let payload = try ProjectEditContract.payload(draft, topicID: 71, scope: baseline.scope, baseline: baseline)
        XCTAssertEqual(payload["chapters"]?.array?.first?.object?["rewardText"], .string("Two lanterns"))
        let sent = try theme(payload)
        XCTAssertEqual(sent["futureField"], .object(["a": .number(1)]))
        XCTAssertEqual(sent["capacity"], .number(8))
        XCTAssertEqual(sent["allowDiscard"], .bool(false))
        let row = try XCTUnwrap(sent["chapters"]?.array?.first?.object)
        XCTAssertEqual(row["futureChapterField"], .string("keep"))
        XCTAssertEqual(row["hpCost"], .number(3))
        let grants = (row["grants"]?.array ?? []).compactMap(\.object)
        XCTAssertEqual(grants.first { $0["itemId"] == .string("i1") }?["timing"], .string("END"))
        XCTAssertEqual(grants.first { $0["itemId"] == .string("i1") }?["quantity"], .number(2))
        XCTAssertEqual(grants.first { $0["itemId"] == .string("m1") }?["timing"], .string("START"))
        let sentEggs = (row["eggs"]?.array ?? []).compactMap(\.object)
        XCTAssertEqual(sentEggs.count, 2)
        XCTAssertEqual(sentEggs[0]["futureEggField"], .string("keep"))
        XCTAssertEqual(sentEggs[0]["trigger"], .string("STEPS"))
        XCTAssertEqual(sentEggs[0]["threshold"], .number(500))
        XCTAssertEqual(sentEggs[1]["id"], .string("e2"))

        // The unfinished new egg is kept (the MP writes as it edits) and named as the issue.
        let reread = ProjectEditChapterRuntime.eggs(in: draft, chapterIndex: 0)
        XCTAssertEqual(ProjectEditChapterRuntime.eggIssue(reread, in: draft), ProjectEditChapterRuntime.Copy.eggText)

        // Turning a grant off removes only that row.
        let off = try ProjectEditChapterRuntime.settingGrant(.init(timing: .off, quantity: 1), itemID: "m1", chapterIndex: 0, in: draft)
        XCTAssertEqual(ProjectEditChapterRuntime.grant(itemID: "m1", in: off, chapterIndex: 0).timing, .off)
        XCTAssertEqual(ProjectEditChapterRuntime.grant(itemID: "i1", in: off, chapterIndex: 0).timing, .end)
    }

    func testExclusiveGroupsNeedSavedNodesAndSetCompletion() throws {
        var draft = try snapshot().draft
        var second = ProjectEditNode(); second.name = "Second"; second.localMetadata["id"] = .number(23)
        var third = ProjectEditNode(); third.name = "Third"; third.localMetadata["id"] = .number(24)
        draft.chapters[0].nodes += [second, third]
        XCTAssertEqual(ProjectEditChapterRuntime.savedNodes(in: draft, chapterIndex: 0).map(\.id), [22, 23, 24])

        XCTAssertThrowsError(try ProjectEditChapterRuntime.settingExclusiveGroups([[22]], chapterIndex: 0, in: draft)) {
            XCTAssertEqual($0 as? ProjectEditChapterRuntimeError, .refused(ProjectEditChapterRuntime.Copy.groupTooSmall))
        }
        XCTAssertThrowsError(try ProjectEditChapterRuntime.settingExclusiveGroups([[22, 99]], chapterIndex: 0, in: draft)) {
            XCTAssertEqual($0 as? ProjectEditChapterRuntimeError, .refused(ProjectEditChapterRuntime.Copy.groupUnsaved))
        }
        XCTAssertThrowsError(try ProjectEditChapterRuntime.settingExclusiveGroups([[22, 23], [23, 24]], chapterIndex: 0, in: draft)) {
            XCTAssertEqual($0 as? ProjectEditChapterRuntimeError, .refused(ProjectEditChapterRuntime.Copy.groupOverlap))
        }

        let grouped = try ProjectEditChapterRuntime.settingExclusiveGroups([[22, 23]], chapterIndex: 0, in: draft)
        XCTAssertEqual(ProjectEditChapterRuntime.exclusiveGroups(in: grouped, chapterIndex: 0), [[22, 23]])
        let row = try XCTUnwrap(ProjectEditChapterRuntime.chapterRow(in: grouped, index: 0))
        // 3 stops, one group of 2 → 2 counted units; the chapter completes ANY_N 2.
        XCTAssertEqual(row["completion"], .object(["type": .string("ANY_N"), "quantity": .number(2)]))
        XCTAssertEqual(row["futureChapterField"], .string("keep"))

        let cleared = try ProjectEditChapterRuntime.settingExclusiveGroups([], chapterIndex: 0, in: grouped)
        XCTAssertEqual(ProjectEditChapterRuntime.exclusiveGroups(in: cleared, chapterIndex: 0), [])
    }

    func testRationAttachesToTheChapterActAndKeepsOtherActs() throws {
        var draft = try snapshot().draft
        var theme = try JSONDecoder().decode([String: ProjectEditJSON].self, from: Data(themeText.utf8))
        theme["gameplayRuntime"] = .object([
            "runtimeScope": .string("TEAM"),
            "quests": .array([.object(["nodeId": .number(22), "actKey": .string("act_1")])]),
            "survival": .object(["zeroHpPolicy": .string("BLOCK_HP_COST"),
                                 "rations": .array([.object(["rationKey": .string("ration_1"), "actKey": .string("act_9"),
                                                             "itemId": .string("i1"), "quantity": .number(1)])])])
        ])
        let encoded = try JSONEncoder().encode(ProjectEditJSON.object(theme))
        draft.preserved["themeRuntimeConfig"] = .string(String(decoding: encoded, as: UTF8.self))

        let state = ProjectEditChapterRuntime.ration(in: draft, chapterIndex: 0)
        XCTAssertNil(state.reasonKey)
        XCTAssertFalse(state.ration.enabled)
        XCTAssertEqual(state.items.map(\.id), ["i1"])

        XCTAssertThrowsError(try ProjectEditChapterRuntime.settingRation(.init(enabled: true, itemID: nil), chapterIndex: 0, in: draft)) {
            XCTAssertEqual($0 as? ProjectEditChapterRuntimeError, .refused(ProjectEditChapterRuntime.Copy.rationPickItem))
        }
        let on = try ProjectEditChapterRuntime.settingRation(.init(enabled: true, itemID: "i1", quantity: 2, fallbackAmount: 1),
                                                             chapterIndex: 0, in: draft)
        let read = ProjectEditChapterRuntime.ration(in: on, chapterIndex: 0).ration
        XCTAssertEqual(read, .init(enabled: true, itemID: "i1", quantity: 2, fallbackKey: "HP", fallbackAmount: 1))
        let rations = try NativeRuntimeStructureAuthorDraft.readTheme(on)["gameplayRuntime"]?.object?["survival"]?.object?["rations"]?.array ?? []
        let keys = rations.compactMap { $0.object?["rationKey"]?.text }
        XCTAssertEqual(Set(keys), ["ration_1", "ration_2"])

        let off = try ProjectEditChapterRuntime.settingRation(.init(enabled: false, itemID: "i1"), chapterIndex: 0, in: on)
        let left = try NativeRuntimeStructureAuthorDraft.readTheme(off)["gameplayRuntime"]?.object?["survival"]?.object?["rations"]?.array ?? []
        XCTAssertEqual(left.compactMap { $0.object?["actKey"]?.text }, ["act_9"])
    }

    func testSharedTemplateSitesAndCopyRebindOnlyThisNode() throws {
        var draft = try snapshot().draft
        var twin = ProjectEditNode(); twin.name = "Twin"; twin.templateID = 73
        draft.chapters[0].nodes.append(twin)
        let first = draft.chapters[0].nodes[0]
        XCTAssertTrue(ProjectEditSharedTemplate.isShared(templateID: 73, in: draft))
        XCTAssertEqual(ProjectEditSharedTemplate.sites(templateID: 73, in: draft).map(\.nodeID), [first.id, twin.id])

        let copied = try XCTUnwrap(ProjectEditSharedTemplate.rebinding(chapterID: draft.chapters[0].id, nodeID: first.id,
                                                                       from: 73, to: 501, in: draft))
        XCTAssertEqual(copied.chapters[0].nodes[0].templateID, 501)
        XCTAssertEqual(copied.chapters[0].nodes[1].templateID, 73)
        XCTAssertFalse(ProjectEditSharedTemplate.isShared(templateID: 73, in: copied))
        // A node that no longer uses the source is not rebound.
        XCTAssertNil(ProjectEditSharedTemplate.rebinding(chapterID: copied.chapters[0].id, nodeID: first.id, from: 73, to: 502, in: copied))

        let payload = ProjectEditSharedTemplate.copyPayload(source: ["title": .string("Quiz"), "advancedConfigJson": .string("{}"),
                                                                     "id": .integer(73), "status": .integer(1)], scope: "")
        XCTAssertEqual(payload["title"], .string("Quiz"))
        XCTAssertNil(payload["id"]); XCTAssertNil(payload["status"])
        XCTAssertEqual(payload["isSync"], .integer(0))
        XCTAssertEqual(payload["scope"], .string(""))
    }
}
