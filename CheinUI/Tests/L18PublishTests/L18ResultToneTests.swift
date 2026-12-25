import Testing
@testable import L18Publish

// The box under a result card's message is red only for an error.
@Test func resultWhyBoxIsRedOnlyForAnError() {
    #expect(L18TopicEdWhyLook.of(.bad) == .alarm)
    #expect(L18TopicEdWhyLook.of(.ok) == .neutral)
    #expect(L18TopicEdWhyLook.of(.wait) == .neutral)
}

// 城市路线已发布 with its chapter count is an ok card, so its box is grey.
@Test @MainActor func merchantOkChapterBoxIsNeutral() {
    let spec = L18TopicAuditResult.spec("merchant-ok", mode: .publish, chapters: 3)
    #expect(spec?.tone == .ok)
    #expect(spec?.why?.zh == "3 个章节")
    #expect(spec.map { L18TopicEdWhyLook.of($0.tone) } == .neutral)
}
