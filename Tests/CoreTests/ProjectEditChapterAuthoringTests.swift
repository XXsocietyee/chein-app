import XCTest
@testable import QuestifyCore

final class ProjectEditChapterAuthoringTests: XCTestCase {
    func testUnknownChapterAndNodeFieldsRoundTripAndLocalKeysStayLocal() throws {
        var draft = ProjectEditSyntheticFixtures.draft()
        draft.chapters[0].preserved["futureFlag"] = .string("keep")
        draft.chapters[0].preserved["routeRules"] = .object(["a": .string("local")])
        draft.chapters[0].preserved["completionMode"] = .string("ANY_N")
        draft.chapters[0].nodes[0].localMetadata["vendorNote"] = .string("keep-node")
        draft.chapters[0].nodes[0].localMetadata["_scratch"] = .string("local")
        let chapter = try XCTUnwrap(try ProjectEditContract.payload(draft, topicID: 71, scope: .full)["chapters"]?.array?.first?.object)
        XCTAssertEqual(chapter["futureFlag"], .string("keep"))
        XCTAssertNil(chapter["routeRules"])
        XCTAssertNil(chapter["completionMode"])
        let node = try XCTUnwrap(chapter["nodes"]?.array?.first?.object)
        XCTAssertEqual(node["vendorNote"], .string("keep-node"))
        XCTAssertNil(node["_scratch"])
    }

    func testDecodeKeepsChapterFieldsTheEditorDoesNotShow() throws {
        let data = Data(#"{"code":200,"data":{"editScope":"FULL","topic":{"id":71,"productType":1,"name":"Route","description":"Description","categoryIds":"7","updateTime":"r1"},"chapters":[{"id":11,"name":"One","description":"Opening","futureFlag":"keep","rewardText":"通关印章","cmsTopicNodeList":[{"id":22,"name":"Stop","longitude":"121","latitude":"31"}]}],"tickets":[{"name":"Free","price":0,"totalInventory":15}]}}"#.utf8)
        let snapshot = try ProjectEditContract.decodeEditDetail(data, expectedTopicID: 71, owner: .personal)
        let chapter = snapshot.draft.chapters[0]
        XCTAssertEqual(chapter.preserved["futureFlag"], .string("keep"))
        XCTAssertEqual(chapter.preserved["rewardText"], .string("通关印章"))
        let again = try XCTUnwrap(try ProjectEditContract.payload(snapshot.draft, topicID: 71, scope: .full)["chapters"]?.array?.first?.object)
        XCTAssertEqual(again["futureFlag"], .string("keep"))
        XCTAssertEqual(again["rewardText"], .string("通关印章"))
    }

    func testRewardAndVideoFollowTheChapterSheet() {
        var chapter = ProjectEditChapter()
        ProjectEditChapterAuthoring.setReward(String(repeating: "奖", count: 30), on: &chapter)
        XCTAssertEqual(chapter.preserved["rewardText"]?.text?.utf16.count, 24)
        chapter.preserved["opening"] = .bool(true)
        chapter.preserved["videoUrl"] = .string("media-asset:4")
        ProjectEditChapterAuthoring.setReward("隐藏", on: &chapter)
        XCTAssertNil(chapter.preserved["rewardText"])
        ProjectEditChapterAuthoring.setVideo(url: "media-asset:9", poster: "media-asset:8", on: &chapter)
        XCTAssertEqual(chapter.preserved["videoUrl"], .string("media-asset:9"))
        chapter.preserved["opening"] = .bool(false)
        ProjectEditChapterAuthoring.setVideo(url: "media-asset:1", poster: "media-asset:2", on: &chapter)
        XCTAssertEqual(chapter.preserved["videoUrl"], .string(""))
        XCTAssertEqual(chapter.preserved["videoPosterUrl"], .string(""))
    }

    func testChapterRulesKeepSiblingKeysAndRefuseABadOverflowSlot() throws {
        var draft = ProjectEditSyntheticFixtures.draft()
        draft.chapters[0].nodes[0].localMetadata["id"] = .number(22)
        let theme = #"{"authorNote":"keep","allowDiscard":false,"chapters":[{"index":0,"authorMark":"row","extraNodes":[{"nodeId":22,"slot":"side_a"}],"eggs":[{"id":"e1","name":"灯","trigger":"TIME","threshold":10,"content":"亮了","rewards":[],"secret":1}]}]}"#
        draft.preserved["themeRuntimeConfig"] = .string(theme)
        let saved = ProjectEditChapterAuthoring.saveRules(.init(all: false, quantity: 1, overflowSlot: "overflow_1"), groups: [], chapterIndex: 0, nodeIDs: [22, 23], in: &draft)
        XCTAssertNil(saved)
        let written = try JSONDecoder().decode(ProjectEditJSON.self, from: Data(draft.preserved["themeRuntimeConfig"]!.text!.utf8))
        XCTAssertEqual(written.object?["authorNote"], .string("keep"))
        XCTAssertEqual(written.object?["allowDiscard"], .bool(false))
        let row = try XCTUnwrap(written.object?["chapters"]?.array?.first?.object)
        XCTAssertEqual(row["authorMark"], .string("row"))
        XCTAssertEqual(row["extraNodes"]?.array?.count, 1)
        XCTAssertEqual(row["completion"]?.object?["type"], .string("ANY_N"))
        XCTAssertEqual(row["completion"]?.object?["overflowSlot"], .string("overflow_1"))
        XCTAssertEqual(row["eggs"]?.array?.first?.object?["secret"], .number(1))
        var untouched = draft.preserved["themeRuntimeConfig"]
        let refused = ProjectEditChapterAuthoring.saveRules(.init(all: false, quantity: 1, overflowSlot: "Bad"), groups: [], chapterIndex: 0, nodeIDs: [22, 23], in: &draft)
        XCTAssertEqual(refused, "超量任务槽名称须以小写字母开头，只能使用小写字母、数字或下划线，最多 32 位")
        XCTAssertEqual(draft.preserved["themeRuntimeConfig"], untouched)
        _ = untouched
    }

    func testRationPreservesOtherSurvivalFieldsAndBackpackOmitsDefaultDiscard() throws {
        var draft = ProjectEditSyntheticFixtures.draft()
        draft.chapters[0].nodes[0].localMetadata["id"] = .number(22)
        draft.preserved["themeRuntimeConfig"] = .string(#"{"gameplayRuntime":{"quests":[{"nodeId":22,"actKey":"act_1"}],"survival":{"zeroHpPolicy":"BLOCK_HP_COST","rations":[{"rationKey":"ration_9","actKey":"other","itemId":"x","quantity":1}]}}}"#)
        XCTAssertNil(ProjectEditChapterAuthoring.saveRation(.init(enabled: true, itemID: "water", quantity: 2, fallbackKey: "HP", fallbackAmount: 1), chapterIndex: 0, in: &draft))
        let theme = try JSONDecoder().decode(ProjectEditJSON.self, from: Data(draft.preserved["themeRuntimeConfig"]!.text!.utf8))
        let survival = try XCTUnwrap(theme.object?["gameplayRuntime"]?.object?["survival"]?.object)
        XCTAssertEqual(survival["zeroHpPolicy"], .string("BLOCK_HP_COST"))
        let rations = try XCTUnwrap(survival["rations"]?.array)
        XCTAssertEqual(rations.count, 2)
        XCTAssertNil(ProjectEditChapterAuthoring.saveBackpack(capacity: 6, allowDiscard: true, grants: [], chapterIndex: 0, in: &draft))
        let bag = try JSONDecoder().decode(ProjectEditJSON.self, from: Data(draft.preserved["themeRuntimeConfig"]!.text!.utf8))
        // The source document already stored allowDiscard, so the explicit true stays.
        XCTAssertEqual(bag.object?["allowDiscard"], .bool(true))
        XCTAssertEqual(bag.object?["capacity"], .number(6))
        var fresh = ProjectEditSyntheticFixtures.draft()
        XCTAssertNil(ProjectEditChapterAuthoring.saveBackpack(capacity: 6, allowDiscard: true, grants: [], chapterIndex: 0, in: &fresh))
        let omitted = try JSONDecoder().decode(ProjectEditJSON.self, from: Data(fresh.preserved["themeRuntimeConfig"]!.text!.utf8))
        XCTAssertNil(omitted.object?["allowDiscard"])
    }

    func testPhotosClubCopyAndSharedTemplateGate() {
        XCTAssertEqual(ProjectEditNodePhotos.joined([" a ", "", "b", "c", "d", "e", "f", "g", "h", "i", "j"]), "a,b,c,d,e,f,g,h,i")
        let clubs = [ProjectEditClubOption(id: 3, name: "城南"), ProjectEditClubOption(id: 4, name: "城北")]
        XCTAssertEqual(ProjectEditClubChoice.resolvedID(current: nil, clubs: [clubs[0]]), 3)
        XCTAssertNil(ProjectEditClubChoice.resolvedID(current: nil, clubs: clubs))
        XCTAssertEqual(ProjectEditClubChoice.resolvedID(current: 4, clubs: clubs), 4)
        XCTAssertEqual(ProjectEditClubChoice.publishIssue(product: .city, clubID: nil, clubs: clubs), "请选择路线归属的俱乐部")
        XCTAssertNil(ProjectEditClubChoice.publishIssue(product: .freeExplore, clubID: nil, clubs: clubs))
        var template: [String: ProjectEditJSON] = ["title": .string("寻宝"), "isSync": .number(1), "notAField": .string("drop")]
        let payload = ProjectEditBoundTemplate.copyPayload(template, scope: "PERSONAL")
        XCTAssertEqual(payload["title"], .string("寻宝"))
        XCTAssertEqual(payload["isSync"], .number(0))
        XCTAssertEqual(payload["scope"], .string("PERSONAL"))
        XCTAssertNil(payload["notAField"])
        _ = template
        var draft = ProjectEditSyntheticFixtures.draft()
        draft.chapters[0].nodes[0].templateID = 8
        var second = draft.chapters[0].nodes[0]
        second.id = "other"
        second.templateID = 8
        draft.chapters[0].nodes.append(second)
        XCTAssertTrue(ProjectEditBoundTemplate.mustAsk(sharedCount: ProjectEditBoundTemplate.sharedCount(draft, templateID: 8)))
        XCTAssertFalse(ProjectEditPendingPlaceState.configured(ProjectEditNode()))
        XCTAssertEqual(ProjectEditPendingPlaceState.label(configured: true), "地点已配置 · 待归章")
    }

    func testResourceBindingAndPlanDigestKeepUnknownBindingKeys() throws {
        var draft = ProjectEditSyntheticFixtures.draft()
        draft.chapters[0].nodes[0].localMetadata["id"] = .number(22)
        draft.chapters[0].nodes[0].templateID = 5
        draft.preserved["themeRuntimeConfig"] = .string(#"{"templateBindings":{"22":{"templateId":5,"note":"keep","values":{}}}}"#)
        let slots = [ProjectEditTemplateBinding.Slot(key: "hp", kind: "VALUE", label: "生命")]
        XCTAssertEqual(ProjectEditTemplateBinding.bind(slots[0], target: "sys.hp", node: draft.chapters[0].nodes[0], slots: slots, in: &draft), nil)
        XCTAssertEqual(ProjectEditTemplateBinding.bind(slots[0], target: "sys.luck", node: draft.chapters[0].nodes[0], slots: [ProjectEditTemplateBinding.Slot(key: "missing", kind: "VALUE", label: "无")], in: &draft), "资源槽不存在")
        let theme = try JSONDecoder().decode(ProjectEditJSON.self, from: Data(draft.preserved["themeRuntimeConfig"]!.text!.utf8))
        let binding = try XCTUnwrap(theme.object?["templateBindings"]?.object?["22"]?.object)
        XCTAssertEqual(binding["note"], .string("keep"))
        XCTAssertEqual(binding["values"]?.object?["hp"], .string("sys.hp"))
        XCTAssertFalse((binding["slotDigest"]?.text ?? "").isEmpty)
        let plans = [ProjectEditTemplateBinding.Plan(planKey: "a", title: "甲")]
        XCTAssertEqual(ProjectEditTemplateBinding.planDigest(plans), ProjectEditTemplateBinding.planDigest(plans))
        var stale = binding
        stale["planEndings"] = .object(["a": .string("9")])
        stale["planDigest"] = .string("old")
        XCTAssertEqual(ProjectEditTemplateBinding.planIssue(binding: stale, plans: plans, chapterIndex: 0, finalChapterIndex: 0), "表决方案已修改，请重新选择各方案的结局章")
    }

    func testVideoUploadUsesTheExistingRouteAndAssetReference() {
        XCTAssertEqual(ProjectEditChapterVideoUpload.path, "api/common/uploadOSS")
        XCTAssertEqual(ProjectEditChapterVideoUpload.formFields(fileName: "chapter.mp4", fileType: "mp4")["fileName"], "chapter.mp4")
        XCTAssertEqual(ProjectEditChapterVideoUpload.rejection(filename: "a.mov", duration: 3, bytes: 10, hasPoster: true), "请选择 mp4 视频")
        XCTAssertEqual(ProjectEditChapterVideoUpload.rejection(filename: "a.mp4", duration: 31, bytes: 10, hasPoster: true), "视频不能超过 30 秒")
        XCTAssertEqual(ProjectEditChapterVideoUpload.rejection(filename: "a.mp4", duration: 3, bytes: 10 * 1024 * 1024 + 1, hasPoster: true), "视频不能超过 10 MB")
        XCTAssertEqual(ProjectEditChapterVideoUpload.rejection(filename: "a.mp4", duration: 3, bytes: 10, hasPoster: false), "无法读取视频封面，请更换文件")
        XCTAssertNil(ProjectEditChapterVideoUpload.rejection(filename: "a.mp4", duration: 3, bytes: 10, hasPoster: true))
        XCTAssertEqual(ProjectEditChapterVideoUpload.stored(assetID: "42", reviewState: "PENDING")?.reference, "media-asset:42")
        XCTAssertEqual(ProjectEditChapterVideoUpload.stored(assetID: "42", reviewState: "PENDING")?.notice, "视频已提交审核，通过后可发布")
        XCTAssertNil(ProjectEditChapterVideoUpload.reference(assetID: "0"))
    }

    func testSimplePublishCopyRemapsRuntimeNodeIdsAndLeavesTheSource() throws {
        var source = ProjectEditSyntheticFixtures.draft()
        source.preserved["publishMode"] = .string("ai_simple")
        source.chapters[0].nodes[0].localMetadata["id"] = .number(22)
        source.chapters[0].nodes[0].localMetadata["clientNodeKey"] = .string("stop")
        source.preserved["themeRuntimeConfig"] = .string(#"{"chapters":[{"index":0,"exclusiveGroups":[[22,23]],"extraNodes":[{"nodeId":22,"slot":"side_a"}]}],"templateBindings":{"22":{"planEndings":{"a":"9"},"planDigest":"x","templateId":5}},"gameplayRuntime":{"quests":[{"nodeId":22}],"survival":{"zeroHpPolicy":"CHALLENGE"}}}"#)
        let copy = try ProjectDraftModeCopy.copy(source, to: .freeExplore)
        XCTAssertEqual(source.preserved["publishMode"], .string("ai_simple"))
        XCTAssertEqual(source.chapters[0].nodes[0].localMetadata["id"], .number(22))
        XCTAssertEqual(copy.preserved["publishMode"], .string("pro"))
        let theme = try JSONDecoder().decode(ProjectEditJSON.self, from: Data(copy.preserved["themeRuntimeConfig"]!.text!.utf8))
        let group = theme.object?["chapters"]?.array?.first?.object?["exclusiveGroups"]?.array?.first?.array
        XCTAssertNil(group)
        let extra = theme.object?["chapters"]?.array?.first?.object?["extraNodes"]?.array?.first?.object
        XCTAssertEqual(extra?["nodeId"], .string("client:stop"))
        XCTAssertEqual(extra?["slot"], .string("side_a"))
        let binding = theme.object?["templateBindings"]?.object?["client:stop"]?.object
        XCTAssertNil(binding?["planEndings"])
        XCTAssertEqual(binding?["templateId"], .number(5))
        XCTAssertNil(theme.object?["gameplayRuntime"]?.object?["survival"])
        XCTAssertTrue(copy.preserved["_copyReferenceNotice"]?.text?.contains("复制后需要重新选择") == true)
        XCTAssertNil(try ProjectEditContract.payload(copy, topicID: nil, scope: .full)["_copyReferenceNotice"])
    }

    func testBarterAndMixerAreSupportedAndSecretsStay() throws {
        let kept = try TemplateAdvancedDraft(raw: #"{"schemaVersion":1,"barter":{"enabled":false,"offers":[{"fb":"secret"}]}}"#)
        XCTAssertFalse(kept.issues.contains("templateAuthor.validation.advancedUnsupported"))
        XCTAssertEqual(kept.value["barter"]?.object?["offers"]?.array?.first?.object?["fb"], .string("secret"))
        var enabled = kept
        enabled.set("barter", "enabled", .bool(true))
        XCTAssertTrue(enabled.issues.contains("换物题标题不能为空"))
        var mixer = TemplateAdvancedDraft()
        mixer.value["mixer"] = TemplateBarterMixer.mixerDefault
        mixer.set("mixer", "enabled", .bool(true))
        mixer.set("mixer", "title", .string("调一调"))
        XCTAssertTrue(mixer.issues.contains("音轨名称不能为空") || mixer.issues.contains("调音台至少要有一条开局静音的音轨") || mixer.issues.contains("调音台答案必须是其中一条音轨"))
        XCTAssertEqual(mixer.value["mixer"]?.object?["answer"], .string(""))
        XCTAssertEqual(mixer.value["mixer"]?.object?["wrongReply"], .string(""))
        XCTAssertTrue(TemplateBarterMixer.isMediaURL("https://cdn.example/a.mp3"))
        XCTAssertTrue(TemplateBarterMixer.isMediaURL("media-asset:9"))
        XCTAssertFalse(TemplateBarterMixer.isMediaURL("http://cdn.example/a.mp3"))
    }
}
