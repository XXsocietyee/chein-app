import Testing
import CheinDesign
@testable import L08Clubs

private func managedPost(id: String = "7", author: Int? = 31, notice: Bool = false, pinned: Bool = false,
                         edited: Bool = false, themeID: Int? = nil, themeTitle: String? = nil) -> L08Post {
    L08LiveMap.post(L08LivePost(id: id, author: "阿柚", when: "", text: "hi", imageURL: "", likes: 1, liked: false,
                                pinned: pinned, edited: edited, notice: notice, authorID: author,
                                themeID: themeID, themeTitle: themeTitle))
}

private let manageAll = L08PostManageOpen(edit: true, pin: true, delete: true, history: true)

/// Closed writes are hidden, never dead controls.
@Test func postManageHiddenWhenClosed() {
    let post: L08Post = managedPost(notice: true, edited: true)
    #expect(!L08PostManageRules.editShown(post, open: .closed, manage: true, viewerID: "31"))
    #expect(!L08PostManageRules.pinShown(post, open: .closed, manage: true))
    #expect(!L08PostManageRules.deleteShown(post, open: .closed, manage: true, viewerID: "31"))
    #expect(!L08PostManageRules.historyShown(post, open: .closed))
}

/// An ordinary post: its author edits and deletes it; a manager deletes it but does not edit it.
@Test func postManageOrdinaryPostRights() {
    let post: L08Post = managedPost(author: 31)
    #expect(L08PostManageRules.editShown(post, open: manageAll, manage: false, viewerID: "31"))
    #expect(L08PostManageRules.deleteShown(post, open: manageAll, manage: false, viewerID: "31"))
    #expect(!L08PostManageRules.editShown(post, open: manageAll, manage: true, viewerID: "5"))
    #expect(L08PostManageRules.deleteShown(post, open: manageAll, manage: true, viewerID: "5"))
    #expect(!L08PostManageRules.deleteShown(post, open: manageAll, manage: false, viewerID: "5"))
    #expect(!L08PostManageRules.mine(managedPost(author: nil), viewerID: "31"))
}

/// Pin and notice edits belong to managers, and only a notice can be pinned.
@Test func postManagePinIsForManagersOnNotices() {
    #expect(L08PostManageRules.pinShown(managedPost(notice: true), open: manageAll, manage: true))
    #expect(!L08PostManageRules.pinShown(managedPost(notice: false), open: manageAll, manage: true))
    #expect(!L08PostManageRules.pinShown(managedPost(notice: true), open: manageAll, manage: false))
    #expect(!L08PostManageRules.editShown(managedPost(author: 31, notice: true), open: manageAll, manage: false, viewerID: "31"))
}

/// 历史 only for an edited post.
@Test func postManageHistoryOnlyWhenEdited() {
    #expect(L08PostManageRules.historyShown(managedPost(edited: true), open: manageAll))
    #expect(!L08PostManageRules.historyShown(managedPost(edited: false), open: manageAll))
}

/// The rows change only after the server confirmed the write.
@Test func postManageAppliesOnlyConfirmedWrites() {
    let posts: [L08Post] = [managedPost(id: "7", notice: true), managedPost(id: "8")]
    #expect(L08PostManageRules.applying(.unknown(message: nil), .delete, postID: "7", to: posts).count == 2)
    #expect(L08PostManageRules.applying(.rejected(message: nil), .pin(true), postID: "7", to: posts)[0].pinned == false)
    #expect(L08PostManageRules.applying(.done, .delete, postID: "7", to: posts).map { (post: L08Post) -> String in post.id } == ["8"])
    #expect(L08PostManageRules.applying(.done, .pin(true), postID: "7", to: posts)[0].pinned)
    let edited: [L08Post] = L08PostManageRules.applying(.done, .edit(base: "hi", text: " new "), postID: "8", to: posts)
    #expect(edited[1].body(.zh) == "new" && edited[1].edited)
}

/// An unclear answer says so and reads again; a confirmed pin moves only that post.
@Test func postManageUnclearAnswerReadsAgain() {
    #expect(L08PostManageRules.rereads(.unknown(message: nil), .pin(true)))
    #expect(!L08PostManageRules.rereads(.done, .pin(true)))
    #expect(L08PostManageRules.rereads(.done, .delete))
    #expect(!L08PostManageRules.rereads(.rejected(message: nil), .delete))
    #expect(L08PostManageRules.notice(.unknown(message: nil), .delete) == .unconfirmed(L08PostActCopy.unconfirmed))
}

/// A refusal: the server's short Chinese sentence, our own English line, never a code.
@Test func postManageRefusalNeverShowsACode() {
    let said: CheinCopy = L08PostManageRules.refusal("帖文已被删除")
    #expect(said.zh == "帖文已被删除" && said.en == L08PostActCopy.refused.en)
    #expect(L08PostManageRules.refusal("club.community.forbidden") == L08PostActCopy.refused)
    #expect(L08PostManageRules.refusal("40301") == L08PostActCopy.refused)
    #expect(L08PostManageRules.refusal(nil) == L08PostActCopy.refused)
}

/// An edit must have text within the limit.
@Test func postManageEditProblem() {
    #expect(L08PostManageRules.editProblem("  ") != nil)
    #expect(L08PostManageRules.editProblem(String(repeating: "字", count: L08PostTalkRules.textLimit + 1)) != nil)
    #expect(L08PostManageRules.editProblem("新的内容") == nil)
}

/// A linked theme needs an id and a title; otherwise no row is drawn.
@Test func postManageThemeNeedsIDAndTitle() {
    #expect(managedPost(themeID: 12, themeTitle: " 外滩夜行 ").acts?.themeTitle == "外滩夜行")
    #expect(managedPost(themeID: 12, themeTitle: "").acts?.themeID == nil)
    #expect(managedPost(themeID: 0, themeTitle: "外滩夜行").acts?.themeID == nil)
}

/// One management write at a time.
@Test func postManageOneWriteAtATime() {
    var state = L08PostManageState()
    let first: Bool = state.begin("7")
    let other: Bool = state.begin("8")
    #expect(first && !other && state.busy("7"))
    state.end("7")
    #expect(state.idle)
}
