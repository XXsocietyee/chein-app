import CheinDesign
import Foundation
import Testing
@testable import L06Messages

// UI-3 12-22: the post editor as approved (threads.js 新建帖文). What is shown in which state, the counter and
// the who-can-see icon.

@Test func aNewPostShowsTheWholeEditor() {
    let live = U3PostEditorLayout.make(editing: false, extras: false, failed: false)
    #expect(live.drafts)
    #expect(live.pictures)
    #expect(live.icons)
    #expect(live.options)
    #expect(live.audience)
    #expect(!live.editNote)
    #expect(!live.failed)
    #expect(live.action.zh == "发布")
}

@Test func whatTheLiveCallDoesNotSendStaysOutOfALiveBuild() {
    let live = U3PostEditorLayout.make(editing: false, extras: false, failed: false)
    // ⋯ holds only 添加地点 / 关联活动 / 发到俱乐部, none of which is sent: it is left out with them.
    #expect(!live.more)
    #expect(!live.target)
    #expect(!live.moreIcon)
    let preview = U3PostEditorLayout.make(editing: false, extras: true, failed: false)
    #expect(preview.more)
    #expect(preview.target)
    #expect(preview.moreIcon)
}

@Test func anEditShowsTheTextOnly() {
    for extras in [false, true] {
        let edit = U3PostEditorLayout.make(editing: true, extras: extras, failed: false)
        #expect(!edit.drafts)
        #expect(!edit.more)
        #expect(!edit.target)
        #expect(!edit.pictures)
        #expect(!edit.icons)
        #expect(!edit.audience)
        #expect(!edit.options)
        #expect(edit.editNote)
        #expect(edit.action.zh == "保存")
    }
    #expect(U3PostEditorLayout.title(editing: true).zh == "编辑帖文")
    #expect(U3PostEditorLayout.title(editing: false).zh == "新建帖文")
}

@Test func theFailedLineFollowsThePublishResult() {
    #expect(U3PostEditorLayout.make(editing: false, extras: false, failed: true).failed)
    #expect(U3PostEditorLayout.make(editing: true, extras: false, failed: true).failed)
    #expect(!U3PostEditorLayout.make(editing: false, extras: false, failed: false).failed)
}

@Test func theCounterCountsAgainstThePublishLimit() {
    #expect(U3PostEditorLayout.counter(0) == "0/\(L06PostComposeRules.maxBody)")
    #expect(U3PostEditorLayout.counter(12) == "12/\(L06PostComposeRules.maxBody)")
    #expect(U3PostEditorLayout.counter(9_999) == "\(L06PostComposeRules.maxBody)/\(L06PostComposeRules.maxBody)")
    #expect(U3PostEditorLayout.counter(-3, limit: 8000) == "0/8000")
}

@Test func onlyMeShowsTheLockAndEveryOtherChoiceTheGlobe() {
    #expect(U3PostAudience.onlyMe.systemImage == "lock")
    #expect(U3PostAudience.everyone.systemImage == "globe")
    #expect(U3PostAudience.followers.systemImage == "globe")
    #expect(U3PostAudience.clubMembers.systemImage == "globe")
    #expect(U3PostAudience.everyone.title.zh == "公开")
}

@Test func clubMembersIsOfferedOnlyWhereNothingIsSent() {
    #expect(U3PostAudience.choices(extras: false) == [.everyone, .followers, .onlyMe])
    #expect(U3PostAudience.choices(extras: true) == U3PostAudience.allCases)
    #expect(U3PostAudience.followers.live == .followers)
    #expect(U3PostAudience.onlyMe.live == .onlyMe)
}

@Test func theTargetButtonNamesTheTopicThenTheClub() {
    var extras = U3PostExtras()
    #expect(extras.isEmpty)
    #expect(extras.targetTitle == nil)
    extras.club = "夜行者俱乐部"
    #expect(extras.targetTitle == "夜行者俱乐部")
    extras.topic = "#外滩夜行"
    #expect(extras.targetTitle == "#外滩夜行")
    #expect(!extras.isEmpty)
}

@Test func theDraftRowCountsItsPictures() {
    let entry = U3PostDraftEntry(text: "夜跑", pictures: 2, savedAt: nil)
    #expect(entry.detail(.zh) == "2 张图片")
    #expect(entry.detail(.en) == "2 photos")
    #expect(U3PostDraftEntry(text: "夜跑", pictures: 1, savedAt: nil).detail(.en) == "1 photo")
    #expect(U3PostDraftEntry(text: "夜跑", pictures: 0, savedAt: nil).detail(.zh).isEmpty)
}

@Test func aSavedDraftKnowsWhenItWasSaved() throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent("drafts-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: root) }
    #expect(L06PostComposeDraftStore.save(text: "看展", images: [], account: 3, root: root))
    let draft = try #require(L06PostComposeDraftStore.load(account: 3, root: root))
    #expect(draft.savedAt != nil)
}

// MARK: Review 12-23: the stored draft is removed only when it is the editor's own text

@Test func restoreThenPublishClearsTheDraft() {
    var link = U3PostDraftLink()
    link.restored()
    #expect(link.clearsOnLeave)
}

@Test func swapThenPublishKeepsTheOtherText() {
    var link = U3PostDraftLink()
    link.restored()
    link.picked(swapped: true)
    #expect(!link.clearsOnLeave)
}

@Test func swapThenDontSaveKeepsTheOtherText() {
    var link = U3PostDraftLink()
    link.picked(swapped: true)
    #expect(!link.clearsOnLeave)
}

@Test func pickIntoAnEmptyEditorKeepsTheFileUntilTheEditorLeaves() throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent("drafts-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: root) }
    #expect(L06PostComposeDraftStore.save(text: "夜跑", images: [], account: 5, root: root))
    var link = U3PostDraftLink()
    // Picking into an empty editor writes nothing and removes nothing.
    link.picked(swapped: false)
    #expect(L06PostComposeDraftStore.load(account: 5, root: root)?.text == "夜跑")
    // The stored draft is now the editor's text, so 不保存 or a published post may remove it.
    #expect(link.clearsOnLeave)
}

@Test func savingAndStartingAgainMoveTheLink() {
    var link = U3PostDraftLink()
    #expect(!link.clearsOnLeave)
    link.kept()
    #expect(link.clearsOnLeave)
    link.detached()
    #expect(!link.clearsOnLeave)
}

@Test func theFailedLineSaysOneReason() {
    #expect(U3PostEditorLayout.failedText(reason: nil).zh == "发布失败：网络开小差了")
    #expect(U3PostEditorLayout.failedText(reason: "  ").zh == "发布失败：网络开小差了")
    #expect(U3PostEditorLayout.failedText(reason: "第 2 张图片上传失败").zh == "发布失败：第 2 张图片上传失败")
    #expect(U3PostEditorLayout.failedText(reason: "Photo 2 didn't upload").en == "Couldn't post: Photo 2 didn't upload")
}
