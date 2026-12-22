import Foundation
import Testing
@testable import L18Publish

// studio2-versions · 版本和审核: one live version, the button per state, the required reason, the empty appeal,
// and the fallback for a note without a position.

private func version(_ number: Int, _ status: Studio2VersionsStatus, notes: [Studio2VersionsNote]? = nil,
                     feedback: String? = nil, chapters: [Studio2VersionsChapterText]? = nil,
                     appeal: Studio2VersionsAppeal? = nil) -> Studio2VersionsVersion {
    Studio2VersionsVersion(id: "v\(number)", number: number, change: "改动 \(number)", status: status,
                           feedback: feedback, notes: notes, chapters: chapters, appeal: appeal)
}

private func sampleList(defaultID: String? = "v3", appealsOpen: Bool = true) -> Studio2VersionsList {
    Studio2VersionsList(versions: [
        version(2, .approved), version(4, .returned, feedback: "换成虚构的。"), version(1, .approved), version(3, .approved)
    ], defaultID: defaultID, appealsOpen: appealsOpen)
}

private let chapters = [
    Studio2VersionsChapterText(id: "c1", title: "外滩源", text: "雨停的时候，你捡到一封信。"),
    Studio2VersionsChapterText(id: "c2", title: "钟楼下", text: "信封里只有一张旧船票。"),
    Studio2VersionsChapterText(id: "c3", title: "靠窗的位子", text: "你翻开登记簿，周德明，四楼 402 室。")
]

// MARK: one live version

@Test func studio2VersionsHasExactlyOneLiveVersion() {
    let list = sampleList()
    let live = list.versions.filter { Studio2VersionsLogic.isLive($0, in: list) }
    #expect(live.map(\.id) == ["v3"])
    #expect(Studio2VersionsLogic.liveNumber(list) == 3)
}

@Test func studio2VersionsNeverMakesAReturnedOrUnknownVersionLive() {
    // A default that names a returned version, or a version that is not in the list, gives no live version at all.
    #expect(Studio2VersionsLogic.liveID(sampleList(defaultID: "v4")) == nil)
    #expect(Studio2VersionsLogic.liveID(sampleList(defaultID: "v9")) == nil)
    #expect(Studio2VersionsLogic.liveID(sampleList(defaultID: nil)) == nil)
    let list = sampleList(defaultID: "v4")
    #expect(list.versions.allSatisfy { !Studio2VersionsLogic.isLive($0, in: list) })
}

@Test func studio2VersionsOrdersNewestFirstAndSelectsTheLiveOne() {
    let list = sampleList()
    #expect(Studio2VersionsLogic.ordered(list).map(\.number) == [4, 3, 2, 1])
    #expect(Studio2VersionsLogic.initialSelection(list) == "v3")
    #expect(Studio2VersionsLogic.initialSelection(sampleList(defaultID: nil)) == "v4")
}

// MARK: which button each state gets

@Test func studio2VersionsButtonPerState() {
    let list = Studio2VersionsList(versions: [
        version(5, .inReview), version(4, .returned), version(3, .approved), version(2, .approved)
    ], defaultID: "v3")
    let action = { (id: String) in Studio2VersionsLogic.action(for: list.versions.first { $0.id == id }!, in: list) }
    #expect(action("v3") == .results)
    #expect(action("v4") == .reviewNote)
    #expect(action("v2") == .restore(number: 2))
    #expect(action("v5") == .waiting)
}

@Test func studio2VersionsBadgePerState() {
    let list = sampleList()
    let badge = { (id: String) in Studio2VersionsLogic.badge(list.versions.first { $0.id == id }!, in: list) }
    #expect(badge("v3") == .live)
    #expect(badge("v4") == .notLive)
    #expect(badge("v2") == .older)
}

@Test func studio2VersionsOnlyOneVersion() {
    let list = Studio2VersionsList(versions: [version(1, .approved)], defaultID: "v1")
    #expect(Studio2VersionsLogic.action(for: list.versions[0], in: list) == .results)
    #expect(!Studio2VersionsLogic.canRestore("v1", in: list, reason: .other))
}

// MARK: a reason is required

@Test func studio2VersionsRestoreNeedsAReason() {
    let list = sampleList()
    #expect(!Studio2VersionsLogic.canRestore("v2", in: list, reason: nil))
    for reason in Studio2VersionsReason.allCases {
        #expect(Studio2VersionsLogic.canRestore("v2", in: list, reason: reason))
    }
}

@Test func studio2VersionsRestoreOnlyForAnOlderApprovedVersion() {
    let list = sampleList()
    #expect(!Studio2VersionsLogic.canRestore("v3", in: list, reason: .other)) // already live
    #expect(!Studio2VersionsLogic.canRestore("v4", in: list, reason: .other)) // returned
    #expect(!Studio2VersionsLogic.canRestore("v9", in: list, reason: .other)) // unknown
}

@MainActor
@Test func studio2VersionsStoreMovesTheLiveMarkOnlyWithAReason() async {
    let source = Studio2VersionsTestSource(list: sampleList())
    let store = Studio2VersionsStore(draftID: "d1", source: source)
    await store.load()
    #expect(store.phase == .ready)
    #expect(await store.restore("v2", reason: nil) == false)
    #expect(source.published.isEmpty)
    #expect(await store.restore("v2", reason: .compareAgain) == true)
    #expect(source.published.map { $0.reason } == [.compareAgain])
    #expect(Studio2VersionsLogic.liveID(store.list) == "v2")
    #expect(store.list.versions.filter { Studio2VersionsLogic.isLive($0, in: store.list) }.count == 1)
}

@MainActor
@Test func studio2VersionsStoreShowsNoSuccessTheServerDidNotGive() async {
    let source = Studio2VersionsTestSource(list: sampleList())
    source.ignoresPublish = true // the server answers, but the default did not move
    let store = Studio2VersionsStore(draftID: "d1", source: source)
    await store.load()
    #expect(await store.restore("v2", reason: .other) == false)
    #expect(store.restoreFailed)
    #expect(Studio2VersionsLogic.liveID(store.list) == "v3")
}

@MainActor
@Test func studio2VersionsClosedSourceShowsNotOpen() async {
    let store = Studio2VersionsStore(draftID: "d1", source: Studio2VersionsClosedSource())
    await store.load()
    #expect(store.phase == .notOpen)
}

// MARK: an empty appeal is refused

@Test func studio2VersionsRefusesAnEmptyAppeal() {
    #expect(!Studio2VersionsLogic.appealIsValid(""))
    #expect(!Studio2VersionsLogic.appealIsValid("   \n\t "))
    #expect(Studio2VersionsLogic.appealIsValid("周德明是我编的人物。"))
}

@MainActor
@Test func studio2VersionsStoreDoesNotSendAnEmptyAppeal() async {
    let source = Studio2VersionsTestSource(list: sampleList())
    let store = Studio2VersionsStore(draftID: "d1", source: source)
    await store.load()
    store.appealText = "  "
    #expect(await store.sendAppeal("v4") == false)
    #expect(source.appeals.isEmpty)
    store.appealText = " 是虚构的。 "
    #expect(await store.sendAppeal("v4") == true)
    #expect(source.appeals == ["是虚构的。"])
    #expect(store.version("v4")?.appeal?.state == .sent)
    // One appeal per version.
    #expect(!Studio2VersionsLogic.canAppeal(store.version("v4")!, in: store.list))
    #expect(await store.withdrawAppeal("v4") == true)
    #expect(store.version("v4")?.appeal == nil)
    #expect(store.appealText == "是虚构的。")
}

@Test func studio2VersionsNoAppealWhenTheServerHasNone() {
    let list = sampleList(appealsOpen: false)
    #expect(!Studio2VersionsLogic.canAppeal(list.versions.first { $0.id == "v4" }!, in: list))
}

// MARK: the note layout and its fallback

@Test func studio2VersionsPlacesANoteUnderItsSentence() {
    let note = Studio2VersionsNote(chapterID: "c3", sentence: "周德明，四楼 402 室。", text: "换成虚构的。")
    let layout = Studio2VersionsLogic.noteLayout(version(4, .returned, notes: [note], chapters: chapters))
    #expect(layout.loose.isEmpty)
    #expect(layout.shown == [2])
    #expect(layout.placed[2] == [note])
    #expect(layout.quiet == [0, 1])
    let text = chapters[2].text
    let range = Studio2VersionsLogic.markRange(in: text, sentence: note.sentence)
    #expect(range.map { String(text[$0]) } == "周德明，四楼 402 室。")
}

@Test func studio2VersionsFallsBackForOneFeedbackTextWithoutPosition() {
    // The server today: one text per version, no chapter, no sentence.
    let layout = Studio2VersionsLogic.noteLayout(version(4, .returned, feedback: "这里像真人的姓名。", chapters: chapters))
    #expect(layout.loose == ["这里像真人的姓名。"])
    #expect(layout.shown == [0, 1, 2]) // every chapter, nothing marked
    #expect(layout.placed.isEmpty)
    #expect(layout.quiet.isEmpty) // which chapters have no notes is not known
    #expect(Studio2VersionsLogic.noteCount(version(4, .returned, feedback: "这里像真人的姓名。")) == 1)
}

@Test func studio2VersionsFallsBackWhenTheSentenceIsNotInTheText() {
    let stale = Studio2VersionsNote(chapterID: "c3", sentence: "这句不在正文里。", text: "改一下。")
    let layout = Studio2VersionsLogic.noteLayout(version(4, .returned, notes: [stale], chapters: chapters))
    #expect(layout.loose == ["改一下。"])
    #expect(layout.placed.isEmpty)
    let noChapters = Studio2VersionsLogic.noteLayout(version(4, .returned, feedback: "改一下。"))
    #expect(noChapters.loose == ["改一下。"])
    #expect(noChapters.shown.isEmpty)
}

/// A source that records what the page asks for.
@MainActor
private final class Studio2VersionsTestSource: Studio2VersionsSource {
    var list: Studio2VersionsList
    var ignoresPublish = false
    private(set) var published: [(id: String, reason: Studio2VersionsReason)] = []
    private(set) var appeals: [String] = []

    init(list: Studio2VersionsList) { self.list = list }

    func versions(draftID: String) async throws -> Studio2VersionsList { list }

    func publish(draftID: String, versionID: String, reason: Studio2VersionsReason) async throws -> Studio2VersionsList {
        published.append((versionID, reason))
        if !ignoresPublish { list.defaultID = versionID }
        return list
    }

    func appeal(draftID: String, versionID: String, text: String) async throws -> Studio2VersionsAppeal {
        appeals.append(text)
        return Studio2VersionsAppeal(state: .sent, text: text)
    }

    func withdrawAppeal(draftID: String, versionID: String) async throws {}
}
