import Testing
@testable import L10Teams

/// The topic-story card menu: 收藏, 复制链接 and 不感兴趣 only toast (nothing is saved, copied or sent), so Release and
/// live sessions keep 分享 and 预览; previews keep the approved menu.
@MainActor
@Test func liveStoryMenuKeepsOnlyRowsThatDoSomething() {
    #expect(L10TopicStoryMenuItem.shown(samplesAllowed: true).map(\.key) == ["share", "save", "link", "preview", "mute"])
    #expect(L10TopicStoryMenuItem.shown(samplesAllowed: false).map(\.key) == ["share", "preview"])
    #expect(L10TopicStoryMenuItem.shown(samplesAllowed: false).allSatisfy { $0.outcome == nil })
}
