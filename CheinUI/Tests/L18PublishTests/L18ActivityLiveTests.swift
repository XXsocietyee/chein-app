import CheinDesign
import Testing
@testable import L18Publish

/// publish-activity's live rows: a person without a nickname, a template card without people or minutes.
@Test func aCollaboratorWithoutANicknameIsAChienPlayer() {
    #expect(L18PALive.name("  ").zh == "城瘾玩家")
    #expect(L18PALive.name("").en == "Chein player")
    #expect(L18PALive.name("林野").en == "林野")
}

@Test func aTemplateCaptionLeavesOutWhatIsMissing() {
    let people = CheinCopy(zh: "2-4 人", en: "2-4 people")
    #expect(L18PALive.caption(people: people, minutes: 30).zh == "2-4 人 · 30分钟")
    #expect(L18PALive.caption(people: people, minutes: 0).zh == "2-4 人")
    #expect(L18PALive.caption(people: CheinCopy(zh: "", en: ""), minutes: 20).en == "20 min")
    #expect(L18PALive.caption(people: CheinCopy(zh: "", en: ""), minutes: 0).zh.isEmpty)
}

/// After a send the form stays open with one of three lines; only a refusal is an error.
@Test func eachAnswerOfASendHasItsOwnWords() {
    #expect(L18ActivityAnswer.refused.title.zh == "活动尚未发布")
    #expect(L18ActivityAnswer.lost.title.zh == "发布结果暂未确认")
    #expect(L18ActivityAnswer.lost.note.zh == "还没确认是否保存成功，再提交一次即可，不会重复保存")
    #expect(L18ActivityAnswer.lost.publish.zh == "发布")
    #expect(L18ActivityAnswer.earlier.title.zh == "上次提交的活动已创建")
    #expect(L18ActivityAnswer.earlier.note.zh == "本次内容未提交")
    #expect(L18ActivityAnswer.earlier.publish.zh == "发布为新活动")
}
