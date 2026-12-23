import Foundation
import Testing
@testable import L06Messages

// UI-3 12-23: 草稿箱 keeps several drafts per account (post.js `CH.drafts`, `cmpSaveDraft`, `draftPick`, `draftDel`).
// Pictures are files of their own (`drafts/<id>-media/`), so listing never opens one.

private func draftsRoot() throws -> URL {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent("post-drafts-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    return root
}

private let picture = L06PostComposeImage(data: Data([0xFF, 0xD8, 0xFF, 0x01]), mimeType: "image/jpeg")
private let otherPicture = L06PostComposeImage(data: Data([0xFF, 0xD8, 0xFF, 0x02]), mimeType: "image/jpeg")
private let day = Date(timeIntervalSince1970: 1_800_000_000)

private func savedID(_ saved: L06PostComposeDraftStore.Saved) -> String? {
    if case .saved(let id) = saved { return id }
    return nil
}

private func texts(_ account: Int, _ root: URL) -> [String] {
    L06PostComposeDraftStore.entries(account: account, root: root).map { $0.text }
}

private func accountFolder(_ account: Int, _ root: URL) -> URL {
    root.appendingPathComponent(L06PostComposeDraftStore.folder, isDirectory: true).appendingPathComponent(String(account), isDirectory: true)
}

private func listFolder(_ account: Int, _ root: URL) -> URL {
    accountFolder(account, root).appendingPathComponent(L06PostComposeDraftStore.listFolder, isDirectory: true)
}

private func media(_ id: String, _ account: Int, _ root: URL) -> URL {
    listFolder(account, root).appendingPathComponent(id + L06PostComposeDraftStore.mediaSuffix, isDirectory: true)
}

private func mediaNames(_ id: String, _ account: Int, _ root: URL) -> [String] {
    ((try? FileManager.default.contentsOfDirectory(atPath: media(id, account, root).path)) ?? []).sorted()
}

/// The draft file of earlier builds, pictures inside.
private func writeOld(_ text: String, _ images: [L06PostComposeImage], to url: URL) throws {
    let pictures = images.map { #"{"data":"\#($0.data.base64EncodedString())","mimeType":"\#($0.mimeType)"}"# }.joined(separator: ",")
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data(#"{"text":"\#(text)","images":[\#(pictures)]}"#.utf8).write(to: url)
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
    let rows = L06PostComposeDraftStore.entries(account: 3, root: root)
    #expect(Set(rows.map { $0.id }).count == 3)
    #expect(rows.map { $0.pictures } == [0, 1, 0])
    #expect(rows[2].savedAt == day)
    #expect(L06PostComposeDraftStore.draft(rows[1].id, account: 3, root: root)?.images.map { $0.data } == [picture.data])
    // The draft's file names its picture; the picture is a file of its own.
    #expect(mediaNames(rows[1].id, 3, root).count == 1)
    #expect(!FileManager.default.fileExists(atPath: media(rows[0].id, 3, root).path))
}

@Test func listingDoesNotOpenAPicture() throws {
    let root = try draftsRoot()
    defer { try? FileManager.default.removeItem(at: root) }
    let id = try #require(savedID(L06PostComposeDraftStore.save(text: "夜跑", images: [picture, otherPicture], account: 3, root: root, now: day)))
    // Both pictures damaged: the row still shows with its text and its count.
    for name in mediaNames(id, 3, root) {
        try Data("not a picture".utf8).write(to: media(id, 3, root).appendingPathComponent(name))
    }
    let rows = L06PostComposeDraftStore.entries(account: 3, root: root)
    #expect(rows.map { $0.text } == ["夜跑"])
    #expect(rows.first?.pictures == 2)
}

@Test func aDraftWithAMissingPictureShowsWhatIsThere() throws {
    let root = try draftsRoot()
    defer { try? FileManager.default.removeItem(at: root) }
    let id = try #require(savedID(L06PostComposeDraftStore.save(text: "夜跑", images: [picture, otherPicture], account: 3, root: root, now: day)))
    let names = mediaNames(id, 3, root)
    let gone = try #require(names.first { $0.contains(".") })
    try FileManager.default.removeItem(at: media(id, 3, root).appendingPathComponent(gone))
    let draft = try #require(L06PostComposeDraftStore.draft(id, account: 3, root: root))
    #expect(draft.text == "夜跑")
    #expect(draft.images.count == 1)
    #expect(L06PostComposeDraftStore.entries(account: 3, root: root).first?.pictures == 2)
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

@Test func anUpdateKeepsUnchangedPicturesAndDropsRemovedOnes() throws {
    let root = try draftsRoot()
    defer { try? FileManager.default.removeItem(at: root) }
    let id = try #require(savedID(L06PostComposeDraftStore.save(text: "夜跑", images: [picture, otherPicture], account: 3, root: root, now: day)))
    let before = mediaNames(id, 3, root)
    #expect(before.count == 2)
    let kept = try #require(before.first { name in
        (try? Data(contentsOf: media(id, 3, root).appendingPathComponent(name))) == picture.data
    })
    let keptFile = media(id, 3, root).appendingPathComponent(kept)
    let attributes = try FileManager.default.attributesOfItem(atPath: keptFile.path)
    let keptDate = try #require(attributes[.modificationDate] as? Date)
    #expect(L06PostComposeDraftStore.save(text: "夜跑", images: [picture], replacing: id, account: 3, root: root,
                                          now: day.addingTimeInterval(60)) == .saved(id: id))
    #expect(mediaNames(id, 3, root) == [kept])
    let after = try FileManager.default.attributesOfItem(atPath: keptFile.path)
    #expect(after[.modificationDate] as? Date == keptDate)
    #expect(L06PostComposeDraftStore.draft(id, account: 3, root: root)?.images.map { $0.data } == [picture.data])
    // Without pictures the folder goes.
    #expect(L06PostComposeDraftStore.save(text: "夜跑", images: [], replacing: id, account: 3, root: root) == .saved(id: id))
    #expect(!FileManager.default.fileExists(atPath: media(id, 3, root).path))
}

@Test func pickingWithOtherTextKeepsThatTextAsItsOwnDraft() throws {
    let root = try draftsRoot()
    defer { try? FileManager.default.removeItem(at: root) }
    let night = try #require(savedID(L06PostComposeDraftStore.save(text: "夜跑", images: [], account: 3, root: root, now: day)))
    var desk = L06PostDraftDesk()
    #expect(desk.pick(night, text: "新的一条", images: [picture], account: 3, root: root, now: day.addingTimeInterval(60)) == .open(id: night))
    #expect(desk.opened == night)
    let rows = L06PostComposeDraftStore.entries(account: 3, root: root)
    #expect(rows.map { $0.text } == ["新的一条", "夜跑"])
    #expect(rows[0].pictures == 1)

    // Edited, then another draft picked: the edit goes into the draft the editor came from.
    let other = rows[0].id
    #expect(desk.pick(other, text: "夜跑，改过", images: [], account: 3, root: root, now: day.addingTimeInterval(120)) == .open(id: other))
    #expect(L06PostComposeDraftStore.entry(night, account: 3, root: root)?.text == "夜跑，改过")
    #expect(L06PostComposeDraftStore.entries(account: 3, root: root).count == 2)

    // Edited, then the same draft picked again: the edit becomes a new draft and the stored one is untouched.
    #expect(desk.pick(other, text: "新的一条，改过", images: [], account: 3, root: root, now: day.addingTimeInterval(180)) == .open(id: other))
    #expect(texts(3, root) == ["新的一条，改过", "夜跑，改过", "新的一条"])

    // Into an empty editor nothing is written.
    var fresh = L06PostDraftDesk()
    #expect(fresh.pick(night, text: "", images: [], account: 3, root: root) == .open(id: night))
    #expect(L06PostComposeDraftStore.entries(account: 3, root: root).count == 3)
}

@Test func pickingTheDraftTheEditorHoldsWritesNothing() throws {
    let root = try draftsRoot()
    defer { try? FileManager.default.removeItem(at: root) }
    let id = try #require(savedID(L06PostComposeDraftStore.save(text: "夜跑", images: [picture], account: 3, root: root, now: day)))
    var desk = L06PostDraftDesk()
    _ = desk.restore(account: 3, root: root)
    let restored = try #require(L06PostComposeDraftStore.draft(id, account: 3, root: root))
    #expect(desk.pick(id, text: restored.text, images: restored.images, account: 3, root: root, now: day.addingTimeInterval(60)) == .same)
    let rows = L06PostComposeDraftStore.entries(account: 3, root: root)
    #expect(rows.count == 1)
    #expect(rows[0].savedAt == day)
    // The same text with other pictures is other text.
    #expect(!L06PostComposeDraftStore.holds(id, text: "夜跑", images: [], account: 3, root: root))
    #expect(!L06PostComposeDraftStore.holds(id, text: "夜跑", images: [otherPicture], account: 3, root: root))
    #expect(!restored.holds(text: "夜跑", images: [picture, picture]))
    #expect(L06PostComposeDraftStore.holds(id, text: "夜跑", images: [picture], account: 3, root: root))
}

@Test func publishingOrNotKeepingRemovesOnlyTheOpenedDraft() throws {
    let root = try draftsRoot()
    defer { try? FileManager.default.removeItem(at: root) }
    _ = L06PostComposeDraftStore.save(text: "夜跑", images: [], account: 3, root: root, now: day)
    _ = L06PostComposeDraftStore.save(text: "看展", images: [picture], account: 3, root: root, now: day.addingTimeInterval(60))
    var desk = L06PostDraftDesk()
    let opened = desk.restore(account: 3, root: root)
    let restored = try #require(opened)
    desk.leave(account: 3, root: root)
    #expect(texts(3, root) == ["夜跑"])
    #expect(!FileManager.default.fileExists(atPath: media(restored.id, 3, root).path))
    #expect(desk.opened == nil)

    // An editor that came from no draft removes nothing.
    desk.leave(account: 3, root: root)
    #expect(texts(3, root) == ["夜跑"])

    // After a pick with other text, the picked draft goes and the kept text stays.
    let night = try #require(L06PostComposeDraftStore.entries(account: 3, root: root).first?.id)
    #expect(desk.pick(night, text: "胶片", images: [], account: 3, root: root, now: day.addingTimeInterval(120)) == .open(id: night))
    desk.leave(account: 3, root: root)
    #expect(texts(3, root) == ["胶片"])
}

@Test func theTrashButtonRemovesOnlyItsRowAndItsPictures() throws {
    let root = try draftsRoot()
    defer { try? FileManager.default.removeItem(at: root) }
    let first = try #require(savedID(L06PostComposeDraftStore.save(text: "夜跑", images: [picture], account: 3, root: root, now: day)))
    let second = try #require(savedID(L06PostComposeDraftStore.save(text: "看展", images: [picture], account: 3, root: root, now: day.addingTimeInterval(60))))
    var desk = L06PostDraftDesk()
    #expect(desk.pick(first, text: "", images: [], account: 3, root: root) == .open(id: first))
    desk.remove(first, account: 3, root: root)
    #expect(texts(3, root) == ["看展"])
    #expect(!FileManager.default.fileExists(atPath: media(first, 3, root).path))
    #expect(mediaNames(second, 3, root).count == 1)
    // The editor's text is no longer a stored draft: 不保存 removes nothing.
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
    let id = try #require(L06PostComposeDraftStore.entries(account: 3, root: root).first?.id)
    #expect(desk.pick(id, text: "", images: [], account: 4, root: root) == .gone)
    _ = desk.keep(text: "看展", images: [], account: 4, root: root)
    #expect(texts(3, root) == ["夜跑，第二站"])
    #expect(texts(4, root) == ["看展"])
}

@Test func clearingRemovesEveryDraftOfOneAccount() throws {
    let root = try draftsRoot()
    defer { try? FileManager.default.removeItem(at: root) }
    _ = L06PostComposeDraftStore.save(text: "夜跑", images: [picture], account: 3, root: root, now: day)
    _ = L06PostComposeDraftStore.save(text: "看展", images: [], account: 3, root: root, now: day)
    _ = L06PostComposeDraftStore.save(text: "胶片", images: [], account: 4, root: root, now: day)
    try Data("{".utf8).write(to: accountFolder(3, root).appendingPathComponent(L06PostComposeDraftStore.oldFile))
    L06PostComposeDraftStore.clear(account: 3, root: root)
    #expect(texts(3, root).isEmpty)
    #expect(!FileManager.default.fileExists(atPath: accountFolder(3, root).path))
    #expect(texts(4, root) == ["胶片"])
}

@Test func theDraftOfTheEarlierVersionJoinsTheList() throws {
    let root = try draftsRoot()
    defer { try? FileManager.default.removeItem(at: root) }
    let old = accountFolder(3, root).appendingPathComponent(L06PostComposeDraftStore.oldFile)
    try writeOld("夜跑", [picture], to: old)
    try FileManager.default.setAttributes([.modificationDate: day], ofItemAtPath: old.path)
    _ = L06PostComposeDraftStore.save(text: "看展", images: [], account: 3, root: root, now: day.addingTimeInterval(60))

    let rows = L06PostComposeDraftStore.entries(account: 3, root: root)
    #expect(rows.map { $0.text } == ["看展", "夜跑"])
    #expect(rows[1].id == L06PostComposeDraftStore.oldID)
    #expect(rows[1].savedAt.map { abs($0.timeIntervalSince(day)) < 1 } == true)
    // In the new layout: the picture is a file of its own.
    #expect(mediaNames(L06PostComposeDraftStore.oldID, 3, root).count == 1)
    #expect(L06PostComposeDraftStore.draft(L06PostComposeDraftStore.oldID, account: 3, root: root)?.images.map { $0.data } == [picture.data])
    // The old file goes once its copy is read back; reading again does not add it twice.
    #expect(!FileManager.default.fileExists(atPath: old.path))
    #expect(L06PostComposeDraftStore.entries(account: 3, root: root).count == 2)
}

@Test func anEarlierDraftBesideATakenNameGetsAFreeOne() throws {
    let root = try draftsRoot()
    defer { try? FileManager.default.removeItem(at: root) }
    let folder = accountFolder(3, root)
    try writeOld("夜跑", [], to: folder.appendingPathComponent(L06PostComposeDraftStore.oldFile))
    #expect(texts(3, root) == ["夜跑"])
    // Another earlier draft arrives (a joined account): `earlier` holds something else, so it gets a free id.
    try writeOld("看展", [picture], to: folder.appendingPathComponent("draft-7.json"))
    let rows = L06PostComposeDraftStore.entries(account: 3, root: root)
    #expect(Set(rows.map { $0.text }) == ["夜跑", "看展"])
    #expect(Set(rows.map { $0.id }) == [L06PostComposeDraftStore.oldID, "\(L06PostComposeDraftStore.oldID)-2"])
    #expect(!FileManager.default.fileExists(atPath: folder.appendingPathComponent("draft-7.json").path))
    // An old file whose copy is already there is only removed.
    try writeOld("夜跑", [], to: folder.appendingPathComponent(L06PostComposeDraftStore.oldFile))
    #expect(L06PostComposeDraftStore.entries(account: 3, root: root).count == 2)
    #expect(!FileManager.default.fileExists(atPath: folder.appendingPathComponent(L06PostComposeDraftStore.oldFile).path))
}

@Test func theEarlierDraftStaysWhenItsCopyCannotBeWritten() throws {
    let root = try draftsRoot()
    defer { try? FileManager.default.removeItem(at: root) }
    let folder = accountFolder(3, root)
    let old = folder.appendingPathComponent(L06PostComposeDraftStore.oldFile)
    try writeOld("夜跑", [], to: old)
    // A file stands where the list folder would go.
    try Data().write(to: folder.appendingPathComponent(L06PostComposeDraftStore.listFolder))
    #expect(L06PostComposeDraftStore.entries(account: 3, root: root).isEmpty)
    #expect(FileManager.default.fileExists(atPath: old.path))
}

@Test func aDamagedFileDoesNotHideTheOtherDrafts() throws {
    let root = try draftsRoot()
    defer { try? FileManager.default.removeItem(at: root) }
    _ = L06PostComposeDraftStore.save(text: "夜跑", images: [], account: 3, root: root, now: day)
    _ = L06PostComposeDraftStore.save(text: "看展", images: [], account: 3, root: root, now: day.addingTimeInterval(60))
    let list = listFolder(3, root)
    try Data("not a draft".utf8).write(to: list.appendingPathComponent("broken.json"))
    // A damaged file of the earlier version hides nothing; it is set aside once, its bytes kept, and not read again.
    let old = accountFolder(3, root).appendingPathComponent(L06PostComposeDraftStore.oldFile)
    let aside = accountFolder(3, root).appendingPathComponent("draft" + L06PostComposeDraftStore.damagedSuffix)
    try Data("{".utf8).write(to: old)
    #expect(texts(3, root) == ["看展", "夜跑"])
    #expect(FileManager.default.fileExists(atPath: list.appendingPathComponent("broken.json").path))
    #expect(!FileManager.default.fileExists(atPath: old.path))
    #expect((try? Data(contentsOf: aside)) == Data("{".utf8))
    // A second damaged one does not replace the first.
    try Data("[".utf8).write(to: old)
    #expect(texts(3, root) == ["看展", "夜跑"])
    #expect((try? Data(contentsOf: aside)) == Data("{".utf8))
    #expect(FileManager.default.fileExists(atPath: aside.path + "-2"))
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
    #expect(L06PostComposeDraftStore.entries(account: 3, root: root).count == L06PostComposeDraftStore.limit)
    #expect(texts(3, root).last == "草稿 0")
    // A pick with other text cannot keep it, so the editor stays as it is.
    let newest = try #require(L06PostComposeDraftStore.entries(account: 3, root: root).first?.id)
    #expect(desk.pick(newest, text: "第二十一条", images: [], account: 3, root: root) == .full)
    #expect(desk.opened == nil)
    // An opened draft can still be updated.
    #expect(desk.pick(newest, text: "", images: [], account: 3, root: root) == .open(id: newest))
    #expect(savedID(desk.keep(text: "草稿 19，改过", images: [], account: 3, root: root, now: day.addingTimeInterval(100))) == newest)
    // The text of an account that left the page is never lost.
    var other = L06PostDraftDesk()
    other.handOver(text: "第二十一条", images: [], account: 3, root: root)
    #expect(L06PostComposeDraftStore.entries(account: 3, root: root).count == L06PostComposeDraftStore.limit + 1)
}

@Test func theSampleDraftsAreThoseOfThePrototype() {
    #if DEBUG
    #expect(U3PostEditorSamples.drafts.map { $0.text } == ["外滩夜行第三站的线索，我觉得在老码头附近……", "胶片计划第二站，光线刚刚好。"])
    #expect(U3PostEditorSamples.drafts.map { $0.detail(.zh) } == ["昨天 22:14 · 1 张图片", "12月6日"])
    #expect(U3PostEditorSamples.drafts.allSatisfy { $0.sample })
    #endif
}
