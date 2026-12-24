import CheinDesign
import Foundation
import Testing
@testable import L06Messages

@Test func liveComposerNeverShowsTheExplorerPlaceholder() {
    #expect(L06PostComposeRules.identityName(liveRegistered: true, signedIn: true, viewerName: "阿年", accountName: "探索者", preview: false) == "阿年")
    #expect(L06PostComposeRules.identityName(liveRegistered: true, signedIn: true, viewerName: nil, accountName: "林间", preview: false) == "林间")
    #expect(L06PostComposeRules.identityName(liveRegistered: true, signedIn: true, viewerName: "  ", accountName: nil, preview: false) == "城瘾玩家")
    #expect(L06PostComposeRules.identityName(liveRegistered: true, signedIn: false, viewerName: "阿年", accountName: "阿年", preview: false) == nil)
    #expect(L06PostComposeRules.identityName(liveRegistered: false, signedIn: false, viewerName: nil, accountName: nil, preview: true) == "探索者")
    #expect(L06PostComposeRules.identityName(liveRegistered: false, signedIn: false, viewerName: nil, accountName: "阿年", preview: false) == "阿年")
}

@Test func dirtyCancelAsksBeforeClosing() {
    #expect(L06PostComposeRules.cancelDecision(dirty: false) == .close)
    #expect(L06PostComposeRules.cancelDecision(dirty: true) == .confirmDiscard)
    // Editing: an unchanged post closes at once, a changed one asks first.
    #expect(L06PostComposeRules.cancelDecision(dirty: true, editing: true, changed: false) == .close)
    #expect(L06PostComposeRules.cancelDecision(dirty: true, editing: true, changed: true) == .confirmDiscard)
    #expect(L06PostComposeRules.cancelDecision(dirty: false, editing: true) == .close)
    #expect(L06PostComposeRules.editChanged(text: "灯谜解开了", original: "灯谜解开了 ") == false)
    #expect(L06PostComposeRules.editChanged(text: "灯谜解开了！", original: "灯谜解开了") == true)
    #expect(L06PostComposeRules.editChanged(text: "", original: nil) == false)
    #expect(L06PostComposeRules.cancelDecision(dirty: true, editing: false) == .confirmDiscard)
    #expect(L06PostComposeRules.isDirty(text: "  ", photoCount: 0) == false)
    #expect(L06PostComposeRules.isDirty(text: "夜跑", photoCount: 0) == true)
    #expect(L06PostComposeRules.isDirty(text: "", photoCount: 1) == true)
}

@Test func squarePublishNeedsABodyAndAtMostSixPhotos() {
    #expect(L06PostComposeRules.canSubmit(text: "", photoCount: 1, editing: false) == false)
    #expect(L06PostComposeRules.canSubmit(text: "外滩夜行", photoCount: 0, editing: false) == true)
    #expect(L06PostComposeRules.canSubmit(text: "外滩夜行", photoCount: 6, editing: false) == true)
    #expect(L06PostComposeRules.canSubmit(text: "外滩夜行", photoCount: 7, editing: false) == false)
    #expect(L06PostComposeRules.canSubmit(text: String(repeating: "字", count: 5001), photoCount: 0, editing: false) == false)
    #expect(L06PostComposeRules.remainingPhotoSlots(current: 4) == 2)
    #expect(L06PostComposeRules.remainingPhotoSlots(current: 6) == 0)
}

@Test func libraryPhotosBecomeJpegOrPngForUpload() {
    let jpeg = Data([0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10])
    #expect(L06PostComposeRules.uploadImage(from: jpeg)?.mimeType == "image/jpeg")
    var png = Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])
    png.append(contentsOf: [0x00, 0x00, 0x00, 0x0D])
    #expect(L06PostComposeRules.uploadImage(from: png)?.mimeType == "image/png")
    #expect(L06PostComposeRules.uploadImage(from: Data()) == nil)
}

@Test func doneCopyMatchesThePrototype() {
    let review = L06PostComposeRules.doneCopy(underReview: true)
    #expect(review.title.zh == "内容审核中")
    #expect(review.detail.zh == "通常 10 分钟内完成")
    #expect(review.detail.en == "Usually within 10 minutes")
    #expect(L06PostComposeRules.doneCopy(underReview: false).title.zh == "帖文已发布")
    #expect(L06PostComposeRules.postAgain.zh == "再发一条")
    #expect(L06PostComposeRules.deletedToast.zh == "动态已删除")
}

// MARK: The draft on the phone

private func draftRoot() throws -> URL {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent("drafts-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    return root
}

@Test func aPostDraftBelongsToOneAccount() throws {
    let root = try draftRoot()
    defer { try? FileManager.default.removeItem(at: root) }
    let picture = L06PostComposeImage(data: Data([0xFF, 0xD8, 0xFF]), mimeType: "image/jpeg")
    #expect(L06PostComposeDraftStore.save(text: "夜跑", images: [picture], account: 7, root: root) != .failed)

    #expect(L06PostComposeDraftStore.entries(account: 8, root: root).isEmpty)
    let own = try #require(L06PostComposeDraftStore.newest(account: 7, root: root))
    #expect(own.text == "夜跑")
    #expect(own.images.map(\.data) == [picture.data])

    #expect(L06PostComposeDraftStore.save(text: "看展", images: [], account: 8, root: root) != .failed)
    L06PostComposeDraftStore.clear(account: 8, root: root)
    #expect(L06PostComposeDraftStore.entries(account: 8, root: root).isEmpty)
    #expect(L06PostComposeDraftStore.newest(account: 7, root: root)?.text == "夜跑")
}

@Test func theOldDraftOfTheWholePhoneIsRemovedAndNeverShown() throws {
    let root = try draftRoot()
    defer { try? FileManager.default.removeItem(at: root) }
    let old = root.appendingPathComponent(L06PostComposeDraftStore.sharedFile)
    try Data(#"{"text":"别人的草稿","images":[]}"#.utf8).write(to: old)

    #expect(L06PostComposeDraftStore.entries(account: 7, root: root).isEmpty)
    #expect(!FileManager.default.fileExists(atPath: old.path))
}

@Test func aDraftThatCannotBeWrittenIsNotReportedAsSaved() throws {
    let root = try draftRoot()
    defer { try? FileManager.default.removeItem(at: root) }
    // A file stands where the folder would go.
    try Data().write(to: root.appendingPathComponent(L06PostComposeDraftStore.folder))
    #expect(L06PostComposeDraftStore.save(text: "夜跑", images: [], account: 7, root: root) == .failed)
}

@Test func theDonePageHasNoCancel() {
    #expect(!L06PostComposeRules.showsCancel(phase: "success"))
    #expect(!L06PostComposeRules.showsCancel(phase: "review"))
    #expect(L06PostComposeRules.showsCancel(phase: "normal"))
    #expect(L06PostComposeRules.showsCancel(phase: "submitting"))
}

@Test func onlyAPublishedPostArrivesAsPublished() {
    #expect(L06PostComposeRules.feedArrival(phase: "success") == CheinCopy(zh: "已发布到 帖文", en: "Published to Posts"))
    #expect(L06PostComposeRules.feedArrival(phase: "review") == nil)
}
