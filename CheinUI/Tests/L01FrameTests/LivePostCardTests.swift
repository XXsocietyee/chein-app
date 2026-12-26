import Foundation
import Testing
@testable import L01Frame

private func livePost(id: String = "4021", mine: Bool = false, authorID: Int? = 1217, liked: Bool = false) -> L01LivePost {
    L01LivePost(id: id, author: "城瘾玩家", topic: nil, createTime: "2026-12-18T22:48:00", body: "今天打卡", likes: 3,
                comments: 1, reposts: nil, verified: false, photoURLs: [], avatarURL: nil,
                authorID: authorID, mine: mine, liked: liked)
}

/// QA-087: the card id is `live-<id>`; 帖文详情 and 回复 must get the bare server id.
@MainActor
@Test func liveCardOpensTheDetailWithTheServerPostID() {
    let card = PostFeedPage.card(livePost())
    #expect(card.id == "live-4021")
    #expect(card.liveID == 4021)
    #expect(card.detailParams == ["id": "4021"])
    #expect(card.authorID == 1217)
}

@MainActor
@Test func liveCardCarriesOwnershipLikeAndAFormattedTime() {
    let card = PostFeedPage.card(livePost(mine: true, authorID: 0, liked: true))
    #expect(card.mine)
    #expect(card.liveLiked)
    #expect(card.authorID == nil)
    #expect(!card.when.zh.contains("T"))
    #expect(PostFeedPage.card(livePost(id: "abc")).liveID == nil)
}

/// QA-090: own posts get 编辑 / 删除, others 屏蔽 / 举报; 复制链接 only with a share base URL.
@Test func livePostMenuFollowsOwnershipAndShareBase() {
    #expect(L01LivePostAction.offered(mine: true, canCopyLink: false) == [.edit, .delete])
    #expect(L01LivePostAction.offered(mine: false, canCopyLink: false) == [.block, .report])
    #expect(L01LivePostAction.offered(mine: true, canCopyLink: true) == [.copyLink, .edit, .delete])
    // An author without a member id cannot be blocked: no 屏蔽 that only refuses.
    #expect(L01LivePostAction.offered(mine: false, canCopyLink: true, canBlock: false) == [.copyLink, .report])
}
