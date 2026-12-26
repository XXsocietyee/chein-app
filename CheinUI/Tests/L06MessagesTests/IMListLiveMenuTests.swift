import Testing
@testable import L06Messages

/// The live 消息 list offers only what the server does: no local-only edits, no way into a page without live data.
@MainActor
struct IMListLiveMenuTests {
    @Test func liveMoreMenuLeavesOutPagesWithoutLiveData() {
        #expect(IMListView.morePages(live: true) == ["notify-settings", "blocked-users", "report-list"])
        #expect(!IMListView.morePages(live: true).contains("social-privacy"))
    }

    @Test func sampleMoreMenuKeepsThePrototypeEntries() {
        #expect(IMListView.morePages(live: false) == ["read-all", "notify-settings", "social-privacy", "blocked-users", "report-list"])
    }

    @Test func liveRowsOfferNoLocalOnlyDelete() {
        #expect(IMListView.offersLocalEdits(live: true) == false)
        #expect(IMListView.offersLocalEdits(live: false) == true)
    }
}

/// Batch-27 pictures: the `@live` host states draw the live view from scripted answers; other states never do.
@MainActor
struct L06LiveSampleStateTests {
    @Test func onlyTheLivePictureStatesGetTheScriptedSource() {
        #expect(L06LiveSample.make(pageID: "im-list", state: "live") != nil)
        #expect(L06LiveSample.make(pageID: "im-new", state: "live-empty") != nil)
        #expect(L06LiveSample.make(pageID: "post-detail", state: "live-error") != nil)
        #expect(L06LiveSample.make(pageID: "post-compose", state: "live") != nil)
        #expect(L06LiveSample.make(pageID: "post-compose", state: "live-error") == nil)
        #expect(L06LiveSample.make(pageID: "im-list", state: "normal") == nil)
        // The chats have their own scripted source (U3ChatLiveSample).
        #expect(L06LiveSample.make(pageID: "im-chat", state: "live") == nil)
        #expect(L06LiveSample.make(pageID: "channel-chat", state: "live") == nil)
    }

    @Test func thePostPageOpensARealLookingPost() async {
        #expect(L06LiveSample.params(pageID: "post-detail") == ["post": String(L06LiveSample.postID)])
        guard let data = L06LiveSample.make(pageID: "post-detail", state: "live"),
              case .loaded(let detail) = await data.postDetail(id: L06LiveSample.postID, community: true) else {
            Issue.record("no post")
            return
        }
        #expect(detail.comments.count == 3)
        #expect(Set(detail.comments.map(\.authorName)).count == 3)
    }

    @Test func theInboxHasNoRepeatedRows() async {
        guard let data = L06LiveSample.make(pageID: "im-list", state: "live"),
              case .loaded(let list) = await data.conversations() else {
            Issue.record("no list")
            return
        }
        #expect(Set(list.map(\.title)).count == list.count)
        #expect(!list.contains { $0.title.lowercased().contains("test") })
    }
}

/// One person, one colour: the member id picks the letter colour.
struct L06PersonColourTests {
    @Test func theMemberIDPicksTheColour() {
        #expect(L06Lists.personColorIndex(memberID: 13) == 13 % L06Lists.groupColors.count)
        #expect(L06Lists.personColorIndex(memberID: 13 + L06Lists.groupColors.count) == L06Lists.personColorIndex(memberID: 13))
    }
}
