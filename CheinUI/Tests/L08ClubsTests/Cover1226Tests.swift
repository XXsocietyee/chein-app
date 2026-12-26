import CheinDesign
import Testing
@testable import L08Clubs

// 12-26 cover: club settings blockers and refund answers (#1569, #1588), live post management (#1581).

private func coverPost(id: String = "7", author: Int? = 31, notice: Bool = false, edited: Bool = false) -> L08Post {
    L08LiveMap.post(L08LivePost(id: id, author: "阿柚", when: "", text: "hi", imageURL: "", likes: 1, liked: false,
                                pinned: false, edited: edited, notice: notice, authorID: author))
}

/// A deposit row without a real id offers no retry, even when the server says retryable.
@Test func cover1226DepositWithoutIdOffersNoRetry() {
    #expect(L08DissolveBlocker.deposit(id: 0, status: 2, amount: 50, retryable: true, refunds: true).refundInviteID == nil)
    #expect(L08DissolveBlocker.deposit(id: -3, status: 2, amount: 50, retryable: true, refunds: true).refundInviteID == nil)
    // Only status 4 turns the button into a check.
    #expect(!L08DissolveBlocker.deposit(id: 42, status: 2, amount: 50, retryable: true, refunds: true).checksRefund)
    #expect(L08DissolveBlocker.deposit(id: 42, status: 4, amount: 50, retryable: true, refunds: true).checksRefund)
}

/// A deposit and a settlement with the same number are two rows; an amount that is not a real sum is left out.
@Test func cover1226BlockerIdsAndAmounts() {
    let deposit = L08DissolveBlocker.deposit(id: 5, status: 5, amount: -1, retryable: false, refunds: true)
    let settlement = L08DissolveBlocker.openSettlement(id: 5, amount: 120)
    #expect(deposit.id != settlement.id)
    #expect(deposit.detail == CheinCopy(zh: "未缴纳", en: "Not paid"))
    #expect(settlement.settlement && !deposit.settlement)
    #expect(settlement.title == CheinCopy(zh: "结算 #5", en: "Settlement #5"))
    #expect(settlement.detail == CheinCopy(zh: "未结清 · ¥120.00", en: "Not settled · ¥120.00"))
    #expect(L08DissolveBlocker.openSettlement(id: 6, amount: .infinity).detail.en == "Not settled")
    #expect(L08DissolveBlocker.deposit(id: 7, status: 3, amount: nil, retryable: false, refunds: true).detail.en == "Deducted")
}

/// Every answer that started, continued or needs no refund counts as handled; the two others do not.
@Test func cover1226RefundAnswersThatCountAsHandled() {
    let handled: Set<String> = Set(L08DepositRefundState.allCases.filter { (state: L08DepositRefundState) -> Bool in state.isProgress }
        .map { (state: L08DepositRefundState) -> String in "\(state)" })
    #expect(handled == ["registered", "processing", "refunded", "unpaid", "notRequired"])
    // Each answer has its own sentence in both languages.
    let english: Set<String> = Set(L08DepositRefundState.allCases.map { (state: L08DepositRefundState) -> String in state.words.en })
    #expect(english.count == L08DepositRefundState.allCases.count)
    #expect(L08DepositRefundState.refunded.words.zh.contains("成功"))
}

/// Switches with writes allowed but nothing sent show nothing; a confirmed member-post switch keeps the others.
@Test func cover1226OpenSettingsKeepWhatWasRead() {
    #expect(L08OpenSettings(switchesWritable: true).shownSwitches.isEmpty)
    let read = L08OpenSettings(publicVisible: true, memberPost: nil, switchesWritable: true, welcomeNote: "欢迎", noteWritable: true,
                               notePending: true)
    let next = read.setting(.memberPost, to: false)
    #expect(next.memberPost == false && next.publicVisible == true)
    #expect(next.notePending && next.welcomeNote == "欢迎")
    #expect(next.shownSwitches == [.publicVisible, .memberPost])
    #expect(read.note(" 新 ").shownNote == "新")
}

/// A post is the viewer's only by a real author id; an empty viewer or author 0 never is.
@Test func cover1226MineNeedsARealAuthor() {
    #expect(!L08PostManageRules.mine(coverPost(author: 0), viewerID: "0"))
    #expect(!L08PostManageRules.mine(coverPost(author: 31), viewerID: ""))
    #expect(!L08PostManageRules.mine(coverPost(author: 31), viewerID: nil))
    #expect(L08PostManageRules.mine(coverPost(author: 31), viewerID: "31"))
    let open = L08PostManageOpen(edit: true, pin: false, delete: true, history: false)
    #expect(!L08PostManageRules.deleteShown(coverPost(author: 31), open: open, manage: false, viewerID: nil))
    #expect(!L08PostManageRules.pinShown(coverPost(notice: true), open: open, manage: true))
}

/// What is said after each answer: nothing invented, the edit and the pin each have their own line.
@Test func cover1226ManageNoticeWords() {
    #expect(L08PostManageRules.notice(.done, .pin(true)) == .say(CheinCopy(zh: "已置顶为公告", en: "Pinned as announcement")))
    #expect(L08PostManageRules.notice(.done, .pin(false)) == .say(CheinCopy(zh: "已取消置顶", en: "Unpinned")))
    #expect(L08PostManageRules.notice(.done, .delete) == .say(L08Strings.deleted))
    #expect(L08PostManageRules.notice(.signedOut, .delete) == .signIn)
    #expect(L08PostManageRules.notice(.notSent(message: nil), .edit(base: "a", text: "b"))
            == .say(CheinCopy(zh: "没有保存，已重新读取帖文", en: "Not saved. Reloaded the posts")))
    #expect(L08PostManageRules.notice(.notSent(message: nil), .delete) == .say(L08PostActCopy.notSent))
    #expect(L08PostManageRules.rereads(.notSent(message: nil), .pin(true)))
    #expect(!L08PostManageRules.rereads(.signedOut, .edit(base: "a", text: "b")))
}

/// A refusal over 40 characters or with a code mark is never shown; a write for another post keeps the lock.
@Test func cover1226RefusalLimitsAndOneLock() {
    #expect(L08PostManageRules.refusal(String(repeating: "删", count: 41)) == L08PostActCopy.refused)
    #expect(L08PostManageRules.refusal(String(repeating: "删", count: 40)).zh == String(repeating: "删", count: 40))
    #expect(L08PostManageRules.refusal("帖文_已删除") == L08PostActCopy.refused)
    #expect(L08PostManageRules.refusal("not allowed") == L08PostActCopy.refused)
    var state = L08PostManageState()
    #expect(state.begin("7"))
    state.end("8")
    #expect(state.busy("7") && !state.idle)
}

/// A history row: the version when the server sent a real one; none and no time means no title.
@Test func cover1226RevisionRows() {
    let numbered = L08LivePostRevision(id: "r1", version: 3, when: "", text: "", pictures: -2)
    #expect(numbered.pictures == 0)
    #expect(L08PostManageRules.revisionTitle(numbered) == CheinCopy(zh: "第 3 版", en: "Version 3"))
    let bare = L08LivePostRevision(id: "r2", version: 0, when: " ", text: "", pictures: 1)
    #expect(bare.version == nil)
    #expect(L08PostManageRules.revisionTitle(bare) == nil)
}
