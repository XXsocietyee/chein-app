import Foundation
import Testing
@testable import L06Messages

// UI-3 12-23: 草稿箱 keeps several drafts per account (post.js `CH.drafts`, `cmpSaveDraft`, `draftPick`, `draftDel`).

private func draftsRoot() throws -> URL {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent("post-drafts-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    return root
}

private let picture = L06PostComposeImage(data: Data([0xFF, 0xD8, 0xFF]), mimeType: "image/jpeg")
private let day = Date(timeIntervalSince1970: 1_800_000_000)

private func savedID(_ saved: L06PostComposeDraftStore.Saved) -> String? {
    if case .saved(let id) = saved { return id }
    return nil
}

private func texts(_ account: Int, _ root: URL) -> [String] {
    L06PostComposeDraftStore.list(account: account, root: root).map(\.text)
}

private func accountFolder(_ account: Int, _ root: URL) -> URL {
    root.appendingPathComponent(L06PostComposeDraftStore.folder, isDirectory: true).appendingPathComponent(String(account), isDirectory: true)
}

@Test func severalDraftsAreKeptNewestFirst() throws {
    let root = try draftsRoot()
    defer { try? FileManager.default.removeItem(at: root) }
    var desk = L06PostDraftDesk()
    #expect(savedID(desk.keep(text: "夜跑", images: [], account: 3, root: root, now: day)) != nil)
    desk.detach()
    #expect(savedID(desk.keep(text: "看展", images: [picture], account: 3, root: root, now: day.addingTimeInterval(60))) != nil)
    desk.detach()
    #expect(savedID(desk.keep(text: "胶片", images: [], account: 3, root: root, now: day.addingTimeInterval(120))) != nil)
    #expect(texts(3, root) == ["胶片", "看展", "夜跑"])
    let list = L06PostComposeDraftStore.list(account: 3, root: root)
    #expect(Set(list.map(\.id)).count == 3)
    #expect(list[1].images.map(\.data) == [picture.data])
    #expect(list[2].savedAt == day)
}

@Test func savingAnOpenedDraftUpdatesIt() throws {
    let root = try draftsRoot()
    defer { try? FileManager.default.removeItem(at: root) }
    _ = L06PostComposeDraftStore.save(text: "夜跑", images: [], account: 3, root: root, now: day)
    _ = L06PostComposeDraftStore.save(text: "看展", images: [], account: 3, root: root, now: day.addingTimeInterval(60))
    var desk = L06PostDraftDesk()
    // Opening restores the newest.
    let opened = desk.restore(account: 3, root: root)
    let restored = try #require(opened)
    #expect(restored.text == "看展")
    let saved = desk.keep(text: "看展，第二站", images: [], account: 3, root: root, now: day.addingTimeInterval(120))
    #expect(savedID(saved) == restored.id)
    #expect(texts(3, root) == ["看展，第二站", "夜跑"])
}

@Test func pickingWithOtherTextKeepsThatTextAsItsOwnDraft() throws {
    let root = try draftsRoot()
    defer { try? FileManager.default.removeItem(at: root) }
    let night = try #require(savedID(L06PostComposeDraftStore.save(text: "夜跑", images: [], account: 3, root: root, now: day)))
    var desk = L06PostDraftDesk()
    #expect(desk.pick(night, text: "新的一条", images: [picture], account: 3, root: root, now: day.addingTimeInterval(60)) == .open(id: night))
    #expect(desk.opened == night)
    let list = L06PostComposeDraftStore.list(account: 3, root: root)
    #expect(list.map(\.text) == ["新的一条", "夜跑"])
    #expect(list[0].images.map(\.data) == [picture.data])

    // Edited, then another draft picked: the edit goes into the draft the editor came from.
    let other = list[0].id
    #expect(desk.pick(other, text: "夜跑，改过", images: [], account: 3, root: root, now: day.addingTimeInterval(120)) == .open(id: other))
    #expect(L06PostComposeDraftStore.draft(night, account: 3, root: root)?.text == "夜跑，改过")
    #expect(L06PostComposeDraftStore.list(account: 3, root: root).count == 2)

    // Edited, then the same draft picked again: the edit becomes a new draft and the stored one is untouched.
    #expect(desk.pick(other, text: "新的一条，改过", images: [], account: 3, root: root, now: day.addingTimeInterval(180)) == .open(id: other))
    #expect(texts(3, root) == ["新的一条，改过", "夜跑，改过", "新的一条"])

    // Into an empty editor nothing is written.
    var fresh = L06PostDraftDesk()
    #expect(fresh.pick(night, text: "", images: [], account: 3, root: root) == .open(id: night))
    #expect(L06PostComposeDraftStore.list(account: 3, root: root).count == 3)
}

@Test func pickingTheDraftTheEditorHoldsWritesNothing() throws {
    let root = try draftsRoot()
    defer { try? FileManager.default.removeItem(at: root) }
    let id = try #require(savedID(L06PostComposeDraftStore.save(text: "夜跑", images: [picture], account: 3, root: root, now: day)))
    var desk = L06PostDraftDesk()
    let opened = desk.restore(account: 3, root: root)
    let restored = try #require(opened)
    #expect(desk.pick(id, text: restored.text, images: restored.images, account: 3, root: root, now: day.addingTimeInterval(60)) == .same)
    let list = L06PostComposeDraftStore.list(account: 3, root: root)
    #expect(list.count == 1)
    #expect(list[0].savedAt == day)
    // The same text with other pictures is other text.
    #expect(!restored.holds(text: "夜跑", images: []))
    #expect(!restored.holds(text: "夜跑", images: [picture, picture]))
}

@Test func publishingOrNotKeepingRemovesOnlyTheOpenedDraft() throws {
    let root = try draftsRoot()
    defer { try? FileManager.default.removeItem(at: root) }
    _ = L06PostComposeDraftStore.save(text: "夜跑", images: [], account: 3, root: root, now: day)
    _ = L06PostComposeDraftStore.save(text: "看展", images: [], account: 3, root: root, now: day.addingTimeInterval(60))
    var desk = L06PostDraftDesk()
    _ = desk.restore(account: 3, root: root)
    desk.leave(account: 3, root: root)
    #expect(texts(3, root) == ["夜跑"])
    #expect(desk.opened == nil)

    // An editor that came from no draft removes nothing.
    desk.leave(account: 3, root: root)
    #expect(texts(3, root) == ["夜跑"])

    // After a pick with other text, the picked draft goes and the kept text stays.
    let night = try #require(L06PostComposeDraftStore.newest(account: 3, root: root)?.id)
    #expect(desk.pick(night, text: "胶片", images: [], account: 3, root: root, now: day.addingTimeInterval(120)) == .open(id: night))
    desk.leave(account: 3, root: root)
    #expect(texts(3, root) == ["胶片"])
}

@Test func theTrashButtonRemovesOnlyItsRow() throws {
    let root = try draftsRoot()
    defer { try? FileManager.default.removeItem(at: root) }
    let first = try #require(savedID(L06PostComposeDraftStore.save(text: "夜跑", images: [], account: 3, root: root, now: day)))
    _ = L06PostComposeDraftStore.save(text: "看展", images: [], account: 3, root: root, now: day.addingTimeInterval(60))
    var desk = L06PostDraftDesk()
    #expect(desk.pick(first, text: "", images: [], account: 3, root: root) == .open(id: first))
    desk.remove(first, account: 3, root: root)
    #expect(texts(3, root) == ["看展"])
    // The editor's text is no longer a stored draft: 不保存 removes nothing, 保存草稿 adds it again.
    #expect(desk.opened == nil)
    desk.leave(account: 3, root: root)
    #expect(texts(3, root) == ["看展"])
    #expect(desk.pick(first, text: "夜跑", images: [], account: 3, root: root) == .gone)
}

@Test func twoAccountsKeepTheirOwnDrafts() throws {
    let root = try draftsRoot()
    defer { try? FileManager.default.removeItem(at: root) }
    var desk = L06PostDraftDesk()
    _ = desk.keep(text: "夜跑", images: [], account: 3, root: root, now: day)
    // Another account takes the page: the text stays with the account that wrote it.
    desk.handOver(text: "夜跑，第二站", images: [], account: 3, root: root, now: day.addingTimeInterval(60))
    #expect(desk.opened == nil)
    #expect(texts(3, root) == ["夜跑，第二站"])
    #expect(texts(4, root).isEmpty)
    let id = try #require(L06PostComposeDraftStore.newest(account: 3, root: root)?.id)
    #expect(desk.pick(id, text: "", images: [], account: 4, root: root) == .gone)
    _ = desk.keep(text: "看展", images: [], account: 4, root: root)
    #expect(texts(3, root) == ["夜跑，第二站"])
    #expect(texts(4, root) == ["看展"])
}

@Test func clearingRemovesEveryDraftOfOneAccount() throws {
    let root = try draftsRoot()
    defer { try? FileManager.default.removeItem(at: root) }
    _ = L06PostComposeDraftStore.save(text: "夜跑", images: [], account: 3, root: root, now: day)
    _ = L06PostComposeDraftStore.save(text: "看展", images: [], account: 3, root: root, now: day)
    _ = L06PostComposeDraftStore.save(text: "胶片", images: [], account: 4, root: root, now: day)
    try Data(#"{"text":"旧的","images":[]}"#.utf8).write(to: accountFolder(3, root).appendingPathComponent(L06PostComposeDraftStore.oldFile))
    L06PostComposeDraftStore.clear(account: 3, root: root)
    #expect(texts(3, root).isEmpty)
    #expect(!FileManager.default.fileExists(atPath: accountFolder(3, root).path))
    #expect(texts(4, root) == ["胶片"])
}

@Test func theDraftOfTheEarlierVersionJoinsTheList() throws {
    let root = try draftsRoot()
    defer { try? FileManager.default.removeItem(at: root) }
    let folder = accountFolder(3, root)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let old = folder.appendingPathComponent(L06PostComposeDraftStore.oldFile)
    let image = picture.data.base64EncodedString()
    try Data(#"{"text":"夜跑","images":[{"data":"\#(image)","mimeType":"image/jpeg"}]}"#.utf8).write(to: old)
    try FileManager.default.setAttributes([.modificationDate: day], ofItemAtPath: old.path)
    _ = L06PostComposeDraftStore.save(text: "看展", images: [], account: 3, root: root, now: day.addingTimeInterval(60))

    let list = L06PostComposeDraftStore.list(account: 3, root: root)
    #expect(list.map(\.text) == ["看展", "夜跑"])
    #expect(list[1].id == L06PostComposeDraftStore.oldID)
    #expect(list[1].images.map(\.data) == [picture.data])
    #expect(list[1].savedAt.map { abs($0.timeIntervalSince(day)) < 1 } == true)
    // The old file goes only once its copy is in the list; reading again does not add it twice.
    #expect(!FileManager.default.fileExists(atPath: old.path))
    #expect(L06PostComposeDraftStore.list(account: 3, root: root).count == 2)
}

@Test func theEarlierDraftStaysWhenItsCopyCannotBeWritten() throws {
    let root = try draftsRoot()
    defer { try? FileManager.default.removeItem(at: root) }
    let folder = accountFolder(3, root)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let old = folder.appendingPathComponent(L06PostComposeDraftStore.oldFile)
    try Data(#"{"text":"夜跑","images":[]}"#.utf8).write(to: old)
    // A file stands where the list folder would go.
    try Data().write(to: folder.appendingPathComponent(L06PostComposeDraftStore.listFolder))
    #expect(L06PostComposeDraftStore.list(account: 3, root: root).isEmpty)
    #expect(FileManager.default.fileExists(atPath: old.path))
}

@Test func aDamagedFileDoesNotHideTheOtherDrafts() throws {
    let root = try draftsRoot()
    defer { try? FileManager.default.removeItem(at: root) }
    _ = L06PostComposeDraftStore.save(text: "夜跑", images: [], account: 3, root: root, now: day)
    _ = L06PostComposeDraftStore.save(text: "看展", images: [], account: 3, root: root, now: day.addingTimeInterval(60))
    let list = accountFolder(3, root).appendingPathComponent(L06PostComposeDraftStore.listFolder, isDirectory: true)
    try Data("not a draft".utf8).write(to: list.appendingPathComponent("broken.json"))
    // A damaged file of the earlier version stays where it is and hides nothing.
    try Data("{".utf8).write(to: accountFolder(3, root).appendingPathComponent(L06PostComposeDraftStore.oldFile))
    #expect(texts(3, root) == ["看展", "夜跑"])
    #expect(FileManager.default.fileExists(atPath: list.appendingPathComponent("broken.json").path))
}

@Test func theTwentiethDraftIsTheLast() throws {
    let root = try draftsRoot()
    defer { try? FileManager.default.removeItem(at: root) }
    for index in 0..<L06PostComposeDraftStore.limit {
        #expect(savedID(L06PostComposeDraftStore.save(text: "草稿 \(index)", images: [], account: 3, root: root,
                                                     now: day.addingTimeInterval(Double(index)))) != nil)
    }
    var desk = L06PostDraftDesk()
    #expect(desk.keep(text: "第二十一条", images: [], account: 3, root: root) == .full)
    #expect(desk.opened == nil)
    // Nothing old was dropped.
    #expect(L06PostComposeDraftStore.list(account: 3, root: root).count == L06PostComposeDraftStore.limit)
    #expect(texts(3, root).last == "草稿 0")
    // A pick with other text cannot keep it, so the editor stays as it is.
    let newest = try #require(L06PostComposeDraftStore.newest(account: 3, root: root)?.id)
    #expect(desk.pick(newest, text: "第二十一条", images: [], account: 3, root: root) == .full)
    #expect(desk.opened == nil)
    // An opened draft can still be updated.
    #expect(desk.pick(newest, text: "", images: [], account: 3, root: root) == .open(id: newest))
    #expect(savedID(desk.keep(text: "草稿 19，改过", images: [], account: 3, root: root, now: day.addingTimeInterval(100))) == newest)
    // The text of an account that left the page is never lost.
    var other = L06PostDraftDesk()
    other.handOver(text: "第二十一条", images: [], account: 3, root: root)
    #expect(L06PostComposeDraftStore.list(account: 3, root: root).count == L06PostComposeDraftStore.limit + 1)
}

@Test func theSampleDraftsAreThoseOfThePrototype() {
    #if DEBUG
    #expect(U3PostEditorSamples.drafts.map(\.text) == ["外滩夜行第三站的线索，我觉得在老码头附近……", "胶片计划第二站，光线刚刚好。"])
    #expect(U3PostEditorSamples.drafts.map { $0.detail(.zh) } == ["昨天 22:14 · 1 张图片", "12月6日"])
    #expect(U3PostEditorSamples.drafts.allSatisfy { $0.sample })
    #endif
}
