import Testing
import Foundation
import Combine
@testable import L18Publish

@MainActor private final class DraftItem {
    var bytes: Data?
    var current = true
    var ignoreWrites = false
    var reads = 0

    func open() -> L18TopicNotebook {
        L18TopicNotebook(changes: Empty<Void, Never>().eraseToAnyPublisher(),
                         current: { self.current },
                         read: { self.reads += 1; return self.bytes },
                         replace: { if !self.ignoreWrites { self.bytes = $0 } })
    }
}

@MainActor @Test func localTopicDraftReopensWithAuthorContentButNoCredentialsOrApproval() throws {
    let item = DraftItem()
    var form = TopicEditorScreen.Draft()
    form.name = "潮声回廊"
    form.lookPalette = 3
    form.cast = [.init(id: "r", name: "守桥人", identity: "船工", color: 2, low: "甲", mid: "乙", high: "丙")]
    form.realName = "sensitive-name"
    form.idNo = "sensitive-number"
    form.saved = "review"
    var chapter = TopicEditorScreen.Chapter.fresh(id: "ch-52", title: "雨幕")
    chapter.blocks[0].text = "开头的字"
    chapter.blocks[0].playing = true
    let scope = UUID()
    let game = L18TopicTemplate(id: 9, scope: scope, title: "听潮", detail: "", minutes: nil, players: "")
    let place = try #require(L18PublishPlace(name: "岸", address: "河畔", latitude: 31.12, longitude: 121.23))
    chapter.nodes = [.init(id: "n", name: "桥", addr: "河畔", game: game.title, desc: "找一座桥", visit: 5,
                           radius: 80, photos: 0, selectedPlace: place, selectedTemplate: game)]
    form.chapters = [chapter]
    form.tickets = [.init(id: "t", name: "早场", price: 0, stock: 3, child: false, saleStart: "", saleEnd: "", note: "雨具")]
    let first = try item.open().save(form, sequence: 52, replacing: nil)
    #expect(item.reads == 2)
    let stored = String(decoding: try #require(item.bytes), as: UTF8.self)
    for forbidden in ["realName", "idNo", "sensitive-", "saved", "review", "selectedTemplate", scope.uuidString] {
        #expect(!stored.contains(forbidden))
    }
    let reopened = try #require(try item.open().entries().first)
    #expect(reopened == first)
    #expect(reopened.sequence == 52)
    #expect(reopened.draft == form.localSnapshot)
    #expect(reopened.draft.realName.isEmpty && reopened.draft.idNo.isEmpty && reopened.draft.saved.isEmpty)
    #expect(reopened.draft.chapters.first?.nodes.first?.selectedPlace == place)
    #expect(reopened.draft.chapters.first?.blocks.first?.playing == false)
    #expect(reopened.draft.requiresTemplateSelection)
    #expect(!form.requiresTemplateSelection)
}

@MainActor @Test func localDraftConcurrentEditorsCannotOverwriteOrDeleteLaterVersions() throws {
    let item = DraftItem()
    let a = item.open(), b = item.open()
    var draft = TopicEditorScreen.Draft()
    draft.name = "同名"
    let first = try a.save(draft, sequence: 40, replacing: nil)
    let second = try b.save(draft, sequence: 40, replacing: nil)
    #expect(first.id != second.id)
    draft.plot = "只改剧情"
    let next = try a.save(draft, sequence: 41, replacing: first)
    #expect(next.id == first.id && next.revision != first.revision)
    #expect(throws: L18TopicNotebook.Failure.conflict) { try b.save(draft, sequence: 41, replacing: first) }
    #expect(throws: L18TopicNotebook.Failure.conflict) { try b.delete(first) }
    try a.delete(next)
    #expect(try b.entries() == [second])
    item.current = false
    #expect(throws: L18TopicNotebook.Failure.expired) { try a.entries() }
    #expect(throws: L18TopicNotebook.Failure.expired) { try b.delete(second) }
    #expect(throws: L18TopicNotebook.Failure.expired) { try b.save(draft, sequence: 41, replacing: nil) }
    item.current = true
    try b.delete(second)
    #expect(item.bytes == nil)
}

@MainActor @Test func localDraftNeverAcknowledgesLostWritesOrReplacesAnUnreadableArchive() throws {
    let item = DraftItem()
    let book = item.open()
    var draft = TopicEditorScreen.Draft()
    draft.name = "未完成"
    item.ignoreWrites = true
    #expect(throws: L18TopicNotebook.Failure.unconfirmed) { try book.save(draft, sequence: 40, replacing: nil) }
    item.ignoreWrites = false
    let bad = Data(#"{"schema":2,"entries":[]}"#.utf8)
    item.bytes = bad
    #expect(throws: L18TopicNotebook.Failure.invalid) { try book.save(draft, sequence: 40, replacing: nil) }
    #expect(item.bytes == bad)
    item.bytes = nil
    draft.plot = String(repeating: "字", count: 180_000)
    #expect(throws: L18TopicNotebook.Failure.limit) { try book.save(draft, sequence: 40, replacing: nil) }
    draft.plot = ""
    draft.coverV = "https://example.invalid/image?signature=temporary"
    #expect(throws: L18TopicNotebook.Failure.invalid) { try book.save(draft, sequence: 40, replacing: nil) }
    #expect(item.bytes == nil)
    draft.coverV = ""
    for _ in 0..<8 { _ = try book.save(draft, sequence: 40, replacing: nil) }
    #expect(throws: L18TopicNotebook.Failure.limit) { try book.save(draft, sequence: 40, replacing: nil) }
    #expect(try book.entries().count == 8)
}

@Test func selectedStopKeepsExactPlaceAndMemberTemplateThroughDraft() throws {
    let place = try #require(L18PublishPlace(name: "A", address: "B", latitude: 31.245678, longitude: 121.512345))
    let selected = L18TopicTemplate(id: 72, scope: UUID(), title: "A", detail: "", minutes: nil, players: "")
    var stop = L18TopicStop(name: "C", address: "B", about: "", minutes: 12, selectedPlace: place, selectedTemplate: selected)
    #expect(stop.confirmedPlace == place)
    #expect(stop.selectedTemplate == selected)
    stop.address = "another place"
    #expect(stop.confirmedPlace == nil)
    #expect(L18TopicStop(name: "A", address: "B", about: "", minutes: 12).selectedTemplate == nil)
    #expect(L18PublishPlace(name: "A", address: "B", latitude: 0, longitude: 121.5) == nil)
    #expect(L18PublishPlace(name: "A", address: "B", latitude: 31.2, longitude: .nan) == nil)
}

enum L18PublishContract {
    static let ids = [
        "studio2-public",
        "studio2-site",
        "studio2-results",
        "studio2-invite",
        "studio2-invite-join",
        "studio2-editor",
        "studio2-versions",
        "studio2-place",
        "publish-template",
        "template-editor",
        "publish-activity",
        "publish-topic",
        "project-edit",
        "publish-map",
        "topic-pricing",
        "topic-pricing-partner",
        "topic-merchant-info",
        "topic-merchant-apply",
        "game-import",
        "ar-import"
    ]
}

@Test func listsEveryAssignedPageInOrder() {
    #expect(L18Publish.pages.map(\.id) == L18PublishContract.ids)
}

@Test func everyPageDeclaresStates() {
    #expect(L18Publish.pages.count == L18PublishContract.ids.count)
    for page in L18Publish.pages {
        #expect(page.states.isEmpty == false)
        #expect(page.title.isEmpty == false)
    }
}

@Test func stopTapUsesThePrototypeMovementThreshold() {
    #expect(L18TopicEdDnD.hold == 0.35)
    #expect(!L18TopicEdDnD.exceededTapSlop(dx: -8, dy: 8))
    #expect(L18TopicEdDnD.exceededTapSlop(dx: 8.1, dy: 0))
    #expect(L18TopicEdDnD.exceededTapSlop(dx: 0, dy: -8.1))
}

@Test func editorsOpenAsFullScreenCovers() {
    for id in ["template-editor", "publish-activity", "publish-topic", "project-edit"] {
        #expect(L18Publish.isEditor(id))
    }
    #expect(!L18Publish.isEditor("game-import"))
    #expect(!L18Publish.isEditor("ar-import"))
}
