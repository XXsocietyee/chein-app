import Foundation
import Testing
import CheinDesign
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

// MARK: - 帖文 cards of both lanes (u3 all-in 5 feed, rebuilt in all-in 7)

private func feedRow(_ id: String, at time: String, club: Int? = nil, repost: Int? = nil) -> L01FeedRow {
    let post = L01LivePost(id: id, author: "城瘾玩家", topic: nil, createTime: time, body: "今天打卡", likes: 0,
                           comments: 0, reposts: 0, verified: false, photoURLs: [], avatarURL: nil)
    return L01FeedRow(post: post, clubID: club, repostID: repost)
}

/// A club row and a community row with one number are two cards.
@MainActor
@Test func clubAndCommunityRowsAreTwoCards() {
    #expect(PostFeedPage.card(feedRow("5", at: "2026-12-20 10:00:00")).id == "live-5")
    #expect(PostFeedPage.card(feedRow("5", at: "2026-12-20 10:00:00", club: 2)).id == "live-club-5")
}

/// MP cy-post-card `repostBy`: a reposted post says who reposted it; the original does not.
@MainActor
@Test func aRepostedPostNamesWhoRepostedIt() {
    let post = feedRow("5", at: "2026-12-20 10:00:00", club: 2, repost: 9).post
    #expect(L01ThreadCard.repostCopy(L01FeedRow(post: post, clubID: 2, repostID: 9, reposter: "阿城"))?.zh == "阿城 转发了")
    #expect(L01ThreadCard.repostCopy(L01FeedRow(post: post, clubID: 2, repostID: 9, reposter: " "))?.en == "Chein player reposted")
    #expect(L01ThreadCard.repostCopy(L01FeedRow(post: post, clubID: 2)) == nil)
    #expect(L01ThreadCard.repostCopy(nil) == nil)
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
    #expect(entry.id == "club-r88")
}

/// All-in 14 posts: a live theme card's 试玩 opens topic-detail on the theme; 改编 only on a template post.
@MainActor
@Test func liveThemeCardActs() {
    let plain = L01ThreadCard.livePlayActs(topicID: 31, remix: false)
    #expect(plain.count == 1)
    #expect(plain[0].page == "topic-detail")
    #expect(plain[0].params == ["id": "31"])
    #expect(plain[0].remixTopic == nil)
    let template = L01ThreadCard.livePlayActs(topicID: 31, remix: true)
    #expect(template.count == 2)
    #expect(template[1].primary)
    #expect(template[1].remixTopic == 31)
}

/// All-in 14 posts: a template row needs its theme; the remix answer opens the editor only on the server's draft.
@Test func feedRemixSteps() {
    #expect(L01FeedRow(post: livePost(), topicID: 31, isTopicTemplate: true).isTopicTemplate)
    #expect(!L01FeedRow(post: livePost(), isTopicTemplate: true).isTopicTemplate)
    #expect(L01TemplateRemixStep.of(.copied(topicID: 77)) == .open(["topicId": "77"]))
    #expect(L01TemplateRemixStep.of(.signIn) == .signIn)
    #expect(L01TemplateRemixStep.of(.busy) == .wait)
    #expect(L01TemplateRemixStep.of(.unconfirmed) == .say(L01TemplateRemixStep.unconfirmed))
    #expect(L01TemplateRemixStep.of(.refused(message: "模板已下架")) == .say(CheinCopy(zh: "模板已下架", en: L01TemplateRemixStep.refused.en)))
    #expect(L01TemplateRemixStep.of(.refused(message: "NullPointerException")) == .say(L01TemplateRemixStep.refused))
    #expect(L01TemplateRemixStep.of(.refused(message: nil)) == .say(L01TemplateRemixStep.refused))
}
