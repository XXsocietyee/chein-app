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
        let data = Data(#"{"code":200,"data":{"editScope":"FULL","topic":{"id":71,"productType":1,"name":"Route","description":"Description","categoryIds":"7","imgUrl":"fixture://cover","startDate":"2030-05-01","endDate":"2030-05-30","updateTime":"r1"},"chapters":[{"id":11,"name":"One","description":"Opening","futureFlag":"keep","rewardText":"通关印章","cmsTopicNodeList":[{"id":22,"name":"Stop","longitude":"121","latitude":"31"}]}],"tickets":[{"name":"Free","price":0,"totalInventory":15,"startTime":"2030-05-02 10:00","endTime":"2030-05-02 12:00","meetingPoint":"Pier"}]}}"#.utf8)
        let snapshot = try ProjectEditContract.decodeEditDetail(data, expectedTopicID: 71, owner: .personal)
        let chapter = snapshot.draft.chapters[0]
        XCTAssertEqual(chapter.preserved["futureFlag"], .string("keep"))
        XCTAssertEqual(chapter.preserved["rewardText"], .string("通关印章"))
        // QA-219: the decoded fixture is not publishable (no cover, dates or ticket times), so payload() rightly throws
        // invalidDraft; carry its chapter fields onto a valid draft to check the round trip.
        var valid = ProjectEditSyntheticFixtures.draft()
        valid.chapters[0].preserved.merge(chapter.preserved) { _, decoded in decoded }
        let again = try XCTUnwrap(try ProjectEditContract.payload(valid, topicID: 71, scope: .full)["chapters"]?.array?.first?.object)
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
        draft.preserved["themeRuntimeConfig"] = .string(#"{"allowDiscard":true,"gameplayRuntime":{"quests":[{"nodeId":22,"actKey":"act_1"}],"survival":{"zeroHpPolicy":"BLOCK_HP_COST","rations":[{"rationKey":"ration_9","actKey":"other","itemId":"x","quantity":1}]}}}"#)
        XCTAssertNil(ProjectEditChapterAuthoring.saveRation(.init(enabled: true, itemID: "water", quantity: 2, fallbackKey: "HP", fallbackAmount: 1), chapterIndex: 0, in: &draft))
        let theme = try JSONDecoder().decode(ProjectEditJSON.self, from: Data(draft.preserved["themeRuntimeConfig"]!.text!.utf8))
        let survival = try XCTUnwrap(theme.object?["gameplayRuntime"]?.object?["survival"]?.object)
        XCTAssertEqual(survival["zeroHpPolicy"], .string("BLOCK_HP_COST"))
        let rations = try XCTUnwrap(survival["rations"]?.array)
        XCTAssertEqual(rations.count, 2)
        XCTAssertNil(ProjectEditChapterAuthoring.saveBackpack(capacity: 6, allowDiscard: true, grants: [], chapterIndex: 0, in: &draft))
        let bag = try JSONDecoder().decode(ProjectEditJSON.self, from: Data(draft.preserved["themeRuntimeConfig"]!.text!.utf8))
        // QA-219 / MP theme-runtime.js _saveRuntime: a stored document without allowDiscard drops the default true.
        XCTAssertNil(bag.object?["allowDiscard"])
        XCTAssertEqual(bag.object?["capacity"], .number(6))
        var fresh = ProjectEditSyntheticFixtures.draft()
        XCTAssertNil(ProjectEditChapterAuthoring.saveBackpack(capacity: 6, allowDiscard: true, grants: [], chapterIndex: 0, in: &fresh))
        let omitted = try JSONDecoder().decode(ProjectEditJSON.self, from: Data(fresh.preserved["themeRuntimeConfig"]!.text!.utf8))
        XCTAssertNil(omitted.object?["allowDiscard"])
    }

    func testPhotosClubCopyAndSharedTemplateGate() throws {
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
        XCTAssertNil(payload["id"])
        _ = template
        var draft = ProjectEditSyntheticFixtures.draft()
        draft.chapters[0].nodes[0].templateID = 8
        var second = draft.chapters[0].nodes[0]
        second.id = "other"
        second.templateID = 8
        draft.chapters[0].nodes.append(second)
        XCTAssertTrue(ProjectEditBoundTemplate.mustAsk(sharedCount: ProjectEditBoundTemplate.sharedCount(draft, templateID: 8)))
        XCTAssertEqual(draft.chapters[0].nodes[1].templateID, 8)
        XCTAssertFalse(ProjectEditPendingPlaceState.configured(ProjectEditNode()))
        XCTAssertEqual(ProjectEditPendingPlaceState.label(configured: true), "地点已配置 · 待归章")
    }

    func testBoundTemplateCopyPostsFieldsRebindsOneNodeAndDoesNotRetry() throws {
        var source: [String: ProjectEditJSON] = [
            "id": .number(31), "title": .string("共用玩法"), "interactionType": .string("city_story_card"),
            "validationMethod": .number(1), "isSync": .number(1),
            "advancedConfigJson": .string(#"{"interactionRules":{"resourceSlots":[{"key":"value_1","kind":"VALUE","label":"恢复的数值","required":true}]}}"#),
            "rewardRulesJson": .string(#"{"reward":1}"#), "merchantGuide": .string("请到柜台"),
            "sensorType": .string("steps"), "sensorConfig": .string(#"{"goal":10}"#)
        ]
        let payload = ProjectEditBoundTemplate.copyPayload(source, scope: "")
        XCTAssertNil(payload["id"])
        XCTAssertEqual(payload["interactionType"], .string("city_story_card"))
        XCTAssertEqual(payload["isSync"], .number(0))
        XCTAssertEqual(payload["scope"], .string(""))
        XCTAssertEqual(payload["sensorType"], .string("steps"))
        XCTAssertEqual(payload["advancedConfigJson"], source["advancedConfigJson"])
        var guessed = source
        guessed.removeValue(forKey: "interactionType")
        XCTAssertNil(ProjectEditBoundTemplate.copyPayload(guessed, scope: "")["interactionType"])
        XCTAssertTrue(ProjectEditBoundTemplate.acceptedAuthorDetail(source, sourceID: 31))
        var untitled = source
        untitled["title"] = .number(1)
        XCTAssertFalse(ProjectEditBoundTemplate.acceptedAuthorDetail(untitled, sourceID: 31))

        var draft = ProjectEditSyntheticFixtures.draft()
        draft.chapters[0].name = "第一章"
        draft.chapters[0].nodes[0].name = "第一站"
        draft.chapters[0].nodes[0].templateID = 31
        draft.chapters[0].nodes[0].localMetadata["templateInfo"] = .object(source)
        var other = draft.chapters[0].nodes[0]
        other.id = "n2"
        other.name = "第二站"
        draft.chapters[0].nodes.append(other)
        let nodeID = draft.chapters[0].nodes[0].id
        let nodeKey = ProjectEditTemplateBinding.nodeKey(draft.chapters[0].nodes[0])
        let digest = ProjectEditTemplateBinding.slotDigest(ProjectEditTemplateBinding.slots(in: source))
        draft.preserved["journeyRules"] = .string(#"{"stateEnabled":true,"attributes":[{"key":"counter.focus","name":"专注","enabled":true}]}"#)
        draft.preserved["themeRuntimeConfig"] = .string("{\"templateBindings\":{\"\(nodeKey)\":{\"templateId\":31,\"values\":{\"value_1\":\"counter.focus\"},\"items\":{}}}}")
        XCTAssertEqual(ProjectEditBoundTemplate.sites(draft, templateID: 31, node: draft.chapters[0].nodes[0]).map(\.label), ["第一章 · 第一站", "第一章 · 第二站"])

        var failed = ProjectEditBoundTemplate.CopySession()
        XCTAssertTrue(failed.claim(templateID: 31, siteCount: 2))
        failed.markDraftPosted()
        failed.finish(ProjectEditBoundTemplate.interpretDraft(httpFailed: false, code: 500, data: nil, message: "保存失败"))
        XCTAssertEqual(failed.error, "保存失败")
        XCTAssertFalse(failed.uncertain)
        XCTAssertEqual(failed.draftPosts, 1)
        XCTAssertEqual(draft.chapters[0].nodes[0].templateID, 31)
        XCTAssertEqual(draft.chapters[0].nodes[1].templateID, 31)
        XCTAssertTrue(failed.claim(templateID: 31, siteCount: 2))

        var uncertain = ProjectEditBoundTemplate.CopySession()
        XCTAssertTrue(uncertain.claim(templateID: 31, siteCount: 2))
        uncertain.markDraftPosted()
        let transport = ProjectEditBoundTemplate.interpretDraft(httpFailed: true, code: nil, data: nil, message: nil)
        uncertain.finish(transport)
        XCTAssertTrue(uncertain.uncertain)
        XCTAssertTrue(uncertain.error?.contains("我的玩法") == true)
        XCTAssertFalse(uncertain.claim(templateID: 31, siteCount: 2))
        XCTAssertEqual(uncertain.draftPosts, 1)
        let unusable = ProjectEditBoundTemplate.interpretDraft(httpFailed: false, code: 200, data: .string("nope"), message: nil)
        if case .uncertain(let message) = unusable { XCTAssertTrue(message.contains("我的玩法")) } else { XCTFail("unusable id") }
        XCTAssertEqual(draft.chapters[0].nodes[0].templateID, 31)

        XCTAssertTrue(ProjectEditBoundTemplate.rebind(&draft, nodeID: nodeID, sourceID: 31, source: source, newID: 88, nodeKeyAtStart: nodeKey))
        XCTAssertEqual(draft.chapters[0].nodes[0].templateID, 88)
        XCTAssertEqual(draft.chapters[0].nodes[1].templateID, 31)
        XCTAssertEqual(draft.chapters[0].nodes[0].localMetadata["templateInfo"]?.object?["status"], .number(0))
        XCTAssertEqual(draft.chapters[0].nodes[0].localMetadata["templateInfo"]?.object?["id"], .number(88))
        XCTAssertEqual(ProjectEditBoundTemplate.sites(draft, templateID: 88, node: draft.chapters[0].nodes[0]).count, 1)
        let theme = try JSONDecoder().decode(ProjectEditJSON.self, from: Data(draft.preserved["themeRuntimeConfig"]!.text!.utf8))
        let binding = try XCTUnwrap(theme.object?["templateBindings"]?.object?[nodeKey]?.object)
        XCTAssertEqual(binding["templateId"], .number(88))
        XCTAssertEqual(binding["values"]?.object?["value_1"], .string("counter.focus"))
        XCTAssertEqual(binding["slotDigest"]?.text, digest)
        let otherBinding = theme.object?["templateBindings"]?.object?.filter { $0.key != nodeKey }
        XCTAssertTrue(otherBinding?.isEmpty != false)

        var kind = ProjectEditSyntheticFixtures.draft()
        kind.chapters[0].nodes[0].templateID = 31
        kind.chapters[0].nodes[0].localMetadata["templateInfo"] = .object(source)
        var kindOther = kind.chapters[0].nodes[0]
        kindOther.id = "n2"
        kindOther.templateID = 31
        kind.chapters[0].nodes.append(kindOther)
        let kindKey = ProjectEditTemplateBinding.nodeKey(kind.chapters[0].nodes[0])
        kind.preserved["journeyRules"] = draft.preserved["journeyRules"]
        kind.preserved["themeRuntimeConfig"] = .string("{\"templateBindings\":{\"\(kindKey)\":{\"templateId\":31,\"values\":{\"value_1\":\"counter.focus\"},\"items\":{}}}}")
        var changed = source
        changed["advancedConfigJson"] = .string(#"{"interactionRules":{"resourceSlots":[{"key":"value_1","kind":"ITEM","label":"支付的物资","required":true}]}}"#)
        XCTAssertTrue(ProjectEditBoundTemplate.rebind(&kind, nodeID: kind.chapters[0].nodes[0].id, sourceID: 31, source: changed, newID: 89, nodeKeyAtStart: kindKey))
        let kindTheme = try JSONDecoder().decode(ProjectEditJSON.self, from: Data(kind.preserved["themeRuntimeConfig"]!.text!.utf8))
        let kindBinding = try XCTUnwrap(kindTheme.object?["templateBindings"]?.object?[kindKey]?.object)
        XCTAssertEqual(kindBinding["values"]?.object ?? [:], [:])
        XCTAssertEqual(kindBinding["items"]?.object ?? [:], [:])
        XCTAssertEqual(kind.chapters[0].nodes[1].templateID, 31)

        draft.chapters[0].nodes[0].templateID = 32
        XCTAssertFalse(ProjectEditBoundTemplate.rebind(&draft, nodeID: nodeID, sourceID: 31, source: source, newID: 90, nodeKeyAtStart: nodeKey))
        XCTAssertEqual(draft.chapters[0].nodes[0].templateID, 32)
        XCTAssertEqual(draft.chapters[0].nodes[1].templateID, 31)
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
