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
