import CheinRoute
import Testing
@testable import L01Frame

private let page = L01LiveOwnPosts(rows: [], hasMore: true)

/// ui-1 12-24: 主页 › 帖文 never hangs on the skeleton. A read that was cancelled leaves `.loading` (or nothing);
/// the next visit reads again. A list that came back stays until the account changes or a post is published or deleted.
@Test func ownPostsAreReadAgainUntilARealAnswerCame() {
    #expect(L01MePostsRead.needsRead(nil, owner: nil, account: 7, revision: "0-0", readAt: ""))
    #expect(L01MePostsRead.needsRead(.loading, owner: 7, account: 7, revision: "0-0", readAt: "0-0"))
    #expect(!L01MePostsRead.needsRead(.loaded(page), owner: 7, account: 7, revision: "0-0", readAt: "0-0"))
    #expect(!L01MePostsRead.needsRead(.empty, owner: 7, account: 7, revision: "0-0", readAt: "0-0"))
    #expect(!L01MePostsRead.needsRead(.failed(message: ""), owner: 7, account: 7, revision: "0-0", readAt: "0-0"))
}

@Test func ownPostsAreReadAgainForAnotherAccountOrAfterPublishOrDelete() {
    #expect(L01MePostsRead.needsRead(.loaded(page), owner: 7, account: 8, revision: "0-0", readAt: "0-0"))
    #expect(L01MePostsRead.needsRead(.loaded(page), owner: 7, account: 7, revision: "1-0", readAt: "0-0"))
    #expect(L01MePostsRead.needsRead(.empty, owner: 7, account: 7, revision: "1-1", readAt: "1-0"))
}
