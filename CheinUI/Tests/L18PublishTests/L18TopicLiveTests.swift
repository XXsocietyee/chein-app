import CheinDesign
import Testing
@testable import L18Publish

/// publish-topic / project-edit, what a live author sees: date rows as the approved `fmtDate`, a stored story flow
/// counts as written, a failed category read keeps the route's own, an unread publisher status is not "unregistered".
@MainActor @Test func dateRowsAreWrittenAsTheApprovedRows() {
    let timed = L18TopicDates.parts("2026-12-13 19:30:00")
    #expect(timed?.month == 12)
    #expect(timed?.day == 13)
    #expect(timed?.time == "19:30")
    #expect(L18TopicDates.parts("2026-12-13")?.time == nil)
    #expect(L18TopicDates.parts("2026-12-13 00:00")?.time == nil)
    #expect(L18TopicDates.parts("soon") == nil)
}

@MainActor @Test func aStoredStoryFlowIsWritten() {
    var chapter = TopicEditorScreen.Chapter.fresh(id: "c1", title: "第一章")
    #expect(!TopicEditorScreen.storyWritten(chapter))
    chapter.blocks[0].text = "老城厢的门牌藏着年份。"
    #expect(TopicEditorScreen.storyWritten(chapter))
}

@MainActor @Test func aFailedCategoryReadKeepsTheRoutesOwn() {
    #expect(L18TopicCats.answered(.failed(message: "")) == nil)
    #expect(L18TopicCats.answered(.empty) == [])
    #expect(L18TopicCats.answered(.loaded([L18PublishOption(id: 11, name: "城市定向")]))?.count == 1)
}

@MainActor @Test func anUnreadPublisherStatusIsNotUnregistered() {
    #expect(L18TopicSend.identityUnknown(.failed(network: true)))
    #expect(L18TopicSend.identityUnknown(.unconfirmed))
    #expect(!L18TopicSend.identityUnknown(.unregistered))
    #expect(!L18TopicSend.identityUnknown(.registered))
}

/// The 开场白 and the story flow's first paragraph are one text: typed, changed or removed, it is sent once.
@MainActor @Test func aParagraphTypedIntoTheFlowIsSentOnce() {
    var chapter = TopicEditorScreen.Chapter.fresh(id: "c1", title: "第一章")
    for typed in ["老", "老城", "老城厢的门牌藏着年份。"] { chapter.blocks[0].text = typed }
    #expect(chapter.story == "老城厢的门牌藏着年份。")
    #expect(L18TopicWire.story(chapter, index: 0).blocks.map(\.content) == ["老城厢的门牌藏着年份。"])
    chapter.blocks.append(TopicEditorScreen.Block(id: "b2", type: "text", text: "第二段。", node: "", playing: false, img: 0))
    chapter.blocks.remove(at: 0)
    #expect(L18TopicWire.story(chapter, index: 0).blocks.map(\.content) == ["第二段。"])
}

@MainActor @Test func aChangedOpeningChangesTheFirstParagraph() {
    var chapter = TopicEditorScreen.Chapter.fresh(id: "c1", title: "第一章")
    chapter.story = "旧的开场白。"
    #expect(chapter.blocks[0].text == "旧的开场白。")
    chapter.story = "新的开场白。"
    #expect(L18TopicWire.story(chapter, index: 0).blocks.map(\.content) == ["新的开场白。"])
}

@MainActor @Test func aDraftWithOnlyTheFirstLettersIsSentOnce() {
    var chapter = TopicEditorScreen.Chapter.fresh(id: "c1", title: "第一章")
    chapter.blocks[0].text = "老城厢的门牌藏着年份。"
    chapter.story = "老"
    chapter.blocks[0].text = "老城厢的门牌藏着年份。"
    let stored = TopicEditorScreen.Chapter(id: "c2", title: "", story: "老", outro: "", reward: "", hostUnlock: false, ending: false,
                                           need: "all", minStops: 1, opening: false, audio: false, cover: nil, nodes: [], blocks: chapter.blocks)
    #expect(L18TopicWire.story(stored, index: 0).blocks.map(\.content) == ["老城厢的门牌藏着年份。"])
}
