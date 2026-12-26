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
}

// MARK: - 帖文 pages and lanes (u3 all-in 5, feed)

private func feedRow(_ id: String, at time: String, club: Int? = nil, repost: Int? = nil) -> L01FeedRow {
    let post = L01LivePost(id: id, author: "城瘾玩家", topic: nil, createTime: time, body: "今天打卡", likes: 0,
                           comments: 0, reposts: 0, verified: false, photoURLs: [], avatarURL: nil)
    return L01FeedRow(post: post, clubID: club, repostID: repost)
}

/// MP discover-feed.js createFeedMerger: rows leave newest first across both lanes.
@Test func feedLanesMergeNewestFirst() {
    var lanes = L01FeedLanes(club: true)
    #expect(lanes.lanesToFill == [.club, .community])
    lanes.fill(.club, rows: [feedRow("9", at: "2026-12-20 10:00:00", club: 3), feedRow("8", at: "2026-12-18 10:00:00", club: 3)], hasMore: false)
    lanes.fill(.community, rows: [feedRow("9", at: "2026-12-19T10:00:00"), feedRow("7", at: "2026-12-17T10:00:00")], hasMore: false)
    let rows = lanes.take(20)
    #expect(rows.map(\.id) == ["club-9", "9", "club-8", "7"])
    #expect(!lanes.hasMore)
}

/// A lane that runs dry but has more is read before the next row leaves; a row id is never given twice.
@Test func feedLanesWaitForTheEmptyLaneAndNeverRepeat() {
    var lanes = L01FeedLanes(club: false)
    #expect(lanes.lanesToFill == [.community])
    lanes.fill(.community, rows: [feedRow("5", at: "2026-12-20 10:00:00")], hasMore: true)
    #expect(lanes.take(20).map(\.id) == ["5"])
    #expect(lanes.lanesToFill == [.community])
    #expect(lanes.take(20).isEmpty)
    lanes.fill(.community, rows: [feedRow("5", at: "2026-12-20 10:00:00"), feedRow("4", at: "2026-12-19 10:00:00")], hasMore: true)
    #expect(lanes.take(20).map(\.id) == ["4"])
    // An empty page ends the lane even when the server says there is more.
    lanes.fill(.community, rows: [], hasMore: true)
    #expect(!lanes.hasMore)
}

/// A next page adds only rows that are not on screen; a club row and a community row with one number are two rows.
@MainActor
@Test func nextPageNeverRepeatsARow() {
    let shown = [feedRow("5", at: "2026-12-20 10:00:00"), feedRow("5", at: "2026-12-20 10:00:00", club: 2)]
    let page = [feedRow("5", at: "2026-12-20 10:00:00"), feedRow("4", at: "2026-12-19 10:00:00")]
    #expect(PostFeedPage.appending(page, to: shown).map(\.id) == ["5", "club-5", "4"])
    #expect(PostFeedPage.card(shown[0]).id == "live-5")
    #expect(PostFeedPage.card(shown[1]).id == "live-club-5")
}

/// MP cy-post-card: 「+」 only when the server says the viewer does not follow the author; never on an own post.
@MainActor
@Test func liveCardOffersFollowOnlyWhenTheServerSaysNotFollowed() {
    let other = livePost()
    #expect(PostFeedPage.card(L01FeedRow(post: other, followsAuthor: false)).follow?.zh == "关注 城瘾玩家")
    #expect(PostFeedPage.card(L01FeedRow(post: other, followsAuthor: true)).follow == nil)
    #expect(PostFeedPage.card(L01FeedRow(post: other)).follow == nil)
    #expect(PostFeedPage.card(L01FeedRow(post: livePost(mine: true), followsAuthor: false)).follow == nil)
    #expect(PostFeedPage.card(L01FeedRow(post: livePost(authorID: nil), followsAuthor: false)).follow == nil)
}

/// MP onPostReference: a post that refers to a theme shows its card; without an id or a name it stays a plain post.
@MainActor
@Test func liveCardShowsTheThemeItRefersTo() {
    let post = livePost()
    let card = PostFeedPage.card(L01FeedRow(post: post, topicID: 55, topicTitle: "老城寻宝"))
    #expect(card.play?.title.zh == "老城寻宝")
    #expect(card.play?.kind.zh == "主题")
    #expect(card.play?.host == nil)
    #expect(PostFeedPage.card(L01FeedRow(post: post, topicID: 55)).play == nil)
    #expect(PostFeedPage.card(L01FeedRow(post: post, topicID: 0, topicTitle: "老城寻宝")).play == nil)
}

/// MP club-post-repost.js: the counter never goes below zero; a repost entry and its original share one state.
@Test func repostStateNeverCountsBelowZero() {
    #expect(L01FeedRepost(reposted: false, count: -1).count == 0)
    #expect(L01RepostAnswer.done(L01FeedRepost(reposted: true, count: 4)) != .busy)
    let original = feedRow("40", at: "2026-12-01 10:00:00", club: 7)
    let entry = feedRow("40", at: "2026-12-21 09:00:00", club: 7, repost: 88)
    #expect(original.post.id == entry.post.id)
    #expect(original.id != entry.id)
}
