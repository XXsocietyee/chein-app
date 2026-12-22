import CheinRoute
import Foundation
import Testing
@testable import L18Publish

// studio2-editor · document model, undo, slash filter, word count, story flow and the store's load / save.

private func run(_ text: String, bold: Bool = false, place: Bool = false) -> Studio2Run {
    var run = Studio2Run(text)
    run.bold = bold
    run.isPlace = place
    return run
}

private func para(_ runs: [Studio2Run], _ style: Studio2Paragraph.Style = .body) -> Studio2Block {
    .text(Studio2Paragraph(style: style, runs: runs))
}

private func para(_ text: String, _ style: Studio2Paragraph.Style = .body) -> Studio2Block {
    para(text.isEmpty ? [] : [run(text)], style)
}

private let card = Studio2Block.game(Studio2GameRef(templateID: 7, title: "钟声几下", players: "2–4", minutes: 20))

private func texts(_ blocks: [Studio2Block]) -> [String] {
    blocks.map { block in
        switch block {
        case .text(let paragraph): return "t:" + paragraph.runs.map { $0.isPlace ? "[\($0.text)]" : $0.text }.joined()
        case .puzzle: return "puzzle"
        case .game: return "game"
        case .fork: return "fork"
        case .dialogue: return "dialogue"
        case .clue: return "clue"
        case .image: return "image"
        case .placeGate: return "gate"
        }
    }
}

// MARK: slash menu

@Test func studio2EditorSlashOpensOnASlashBeforeTheCaret() {
    #expect(Studio2EditorSlash.query(beforeCaret: "/") == "")
    #expect(Studio2EditorSlash.query(beforeCaret: "门开了 /谜") == "谜")
    #expect(Studio2EditorSlash.query(beforeCaret: "门开了/谜") == nil)
    #expect(Studio2EditorSlash.query(beforeCaret: "/mi") == "mi")
    #expect(Studio2EditorSlash.query(beforeCaret: "没有斜杠") == nil)
    #expect(Studio2EditorSlash.query(beforeCaret: "/abcdefgh") == nil)
    #expect(Studio2EditorSlash.typedLength(beforeCaret: "你好 /谜") == 2)
    // Only at the start of a line or after a space.
    #expect(Studio2EditorSlash.query(beforeCaret: "1/") == nil)
    #expect(Studio2EditorSlash.query(beforeCaret: "见 http://") == nil)
    #expect(Studio2EditorSlash.query(beforeCaret: "门开了 /") == "")
}

@Test func studio2EditorSlashFiltersByNameAndPinyin() {
    #expect(Studio2EditorSlash.matches("") == Studio2EditorInsert.allCases)
    #expect(Studio2EditorSlash.matches("玩") == [.game])
    #expect(Studio2EditorSlash.matches("wf") == [.game])
    #expect(Studio2EditorSlash.matches("game") == [.game])
    #expect(Studio2EditorSlash.matches("x") == [.fork, .clue])
    #expect(Studio2EditorSlash.matches("对话") == [.dialogue])
    #expect(Studio2EditorSlash.matches("zzz").isEmpty)
    #expect(Studio2EditorInsert.allCases.map { $0.name.zh } == ["地点", "玩法", "选择分支", "对话", "线索卡"])
}

// MARK: word count

@Test func studio2EditorCountsCharactersWithoutSpacesOrMarks() {
    #expect(Studio2EditorCount.count("雨停 了 /") == 3)
    #expect(Studio2EditorCount.count("• 一\u{3000}二") == 2)
    let chapter = Studio2Chapter(title: "外滩源", blocks: [
        para([run("你在 "), run("外滩源", place: true), run(" 门口")]),
        card,
        .dialogue(speaker: "周", line: "你好"),
    ])
    // 外滩源 3 + 你在 2 + 外滩源 3 + 门口 2 + 你好 2; a template's name is not the author's writing.
    #expect(Studio2EditorCount.count(chapter) == 12)
}

// MARK: runs

@Test func studio2EditorSplitsRunsWithoutCuttingAChip() {
    let runs = [run("ab"), run("cd", bold: true)]
    let (head, tail) = Studio2EditorRuns.split(runs, at: 3)
    #expect(head == [run("ab"), run("c", bold: true)])
    #expect(tail == [run("d", bold: true)])

    let chipped = [run("a"), run("外滩源", place: true), run("b")]
    #expect(Studio2EditorRuns.length(Studio2Paragraph(runs: chipped)) == 3)
    #expect(Studio2EditorRuns.split(chipped, at: 1).after == [run("外滩源", place: true), run("b")])
    #expect(Studio2EditorRuns.split(chipped, at: 2).before == [run("a"), run("外滩源", place: true)])
}

@Test func studio2EditorSetsAndReadsMarks() {
    let runs = [run("hello world")]
    let bolded = Studio2EditorRuns.set(\.bold, to: true, in: runs, from: 0, to: 5)
    #expect(bolded == [run("hello", bold: true), run(" world")])
    #expect(Studio2EditorRuns.all(\.bold, in: bolded, from: 0, to: 5))
    #expect(!Studio2EditorRuns.all(\.bold, in: bolded, from: 0, to: 6))
    let back = Studio2EditorRuns.set(\.bold, to: false, in: bolded, from: 0, to: 5)
    #expect(back == runs)
}

// MARK: document

@Test func studio2EditorInsertSplitsTheParagraphAtTheCaret() {
    let blocks = [para("hello world")]
    let (middle, index) = Studio2EditorDocument.insert(card, in: blocks, at: Studio2EditorCaret(block: 0, offset: 5))
    #expect(texts(middle) == ["t:hello", "game", "t: world"])
    #expect(index == 1)

    let (start, at) = Studio2EditorDocument.insert(.clue(title: "", body: ""), in: blocks, at: Studio2EditorCaret(block: 0, offset: 0))
    #expect(texts(start) == ["clue", "t:hello world"])
    #expect(at == 0)

    let (end, last) = Studio2EditorDocument.insert(.fork([]), in: blocks, at: Studio2EditorCaret(block: 0, offset: 11))
    #expect(texts(end) == ["t:hello world", "fork", "t:"])
    #expect(last == 1)
}

@Test func studio2EditorInsertsAPlaceChipWithASpace() {
    let (blocks, caret) = Studio2EditorDocument.insertPlace("外白渡桥", in: [para("走到桥上")], at: Studio2EditorCaret(block: 0, offset: 2))
    #expect(texts(blocks) == ["t:走到[外白渡桥] 桥上"])
    #expect(caret == Studio2EditorCaret(block: 0, offset: 4))
    #expect(Studio2EditorDocument.firstPlaceName(blocks) == "外白渡桥")
}

@Test func studio2EditorNormalizesAndSegments() {
    #expect(texts(Studio2EditorDocument.normalized([])) == ["t:"])
    #expect(texts(Studio2EditorDocument.normalized([card])) == ["game", "t:"])
    let blocks = [para("a"), para("b"), card, para("c")]
    let segments = Studio2EditorDocument.segments(blocks)
    #expect(segments.map { $0.kind } == [.text, .block, .text])
    #expect(segments.map { $0.range } == [0..<2, 2..<3, 3..<4])
}

@Test func studio2EditorMapsTextViewLocations() {
    let paragraphs = [
        Studio2Paragraph(runs: [run("ab")]),
        Studio2Paragraph(runs: [run("x"), run("桥", place: true)]),
        Studio2Paragraph(runs: []),
    ]
    let at: (Int) -> [Int] = { location in
        let found = Studio2EditorDocument.locate(paragraphs, location: location)
        return [found.paragraph, found.offset]
    }
    #expect(at(0) == [0, 0])
    #expect(at(2) == [0, 2])
    #expect(at(3) == [1, 0])
    #expect(at(5) == [1, 2])
    #expect(at(6) == [2, 0])
    for (p, o) in [(0, 1), (1, 2), (2, 0)] {
        #expect(at(Studio2EditorDocument.location(paragraphs, paragraph: p, offset: o)) == [p, o])
    }
}

@Test func studio2EditorRemovesAndMerges() {
    let blocks = [para("a"), card, para("")]
    let (removed, caret) = Studio2EditorDocument.remove(blocks, at: 1)
    #expect(texts(removed) == ["t:a"])
    #expect(caret == Studio2EditorCaret(block: 0, offset: 1))

    let kept = Studio2EditorDocument.remove([para("a"), card, para("b")], at: 1)
    #expect(texts(kept.0) == ["t:a", "t:b"])

    let merged = Studio2EditorDocument.merge([para("前"), para("后", .letter)], at: 1)
    #expect(merged.map { texts($0.0) } == ["t:前后"])
    #expect(merged?.1 == Studio2EditorCaret(block: 0, offset: 1))
    #expect(Studio2EditorDocument.merge([card, para("x")], at: 1) == nil)
}

@Test func studio2EditorStylesAndLineMarks() {
    let blocks = [para("一"), para("二"), card]
    let styled = Studio2EditorDocument.setStyle(.letter, in: blocks, at: [1, 2])
    #expect(Studio2EditorDocument.paragraph(styled[1])?.style == .letter)
    #expect(Studio2EditorDocument.paragraph(styled[0])?.style == .body)

    let listed = Studio2EditorDocument.toggleLeading(Studio2EditorDocument.listMark, in: blocks, at: [0, 1])
    #expect(Array(texts(listed).prefix(2)) == ["t:• 一", "t:• 二"])
    let unlisted = Studio2EditorDocument.toggleLeading(Studio2EditorDocument.listMark, in: listed, at: [0, 1])
    #expect(Array(texts(unlisted).prefix(2)) == ["t:一", "t:二"])
}

// MARK: undo

@Test func studio2EditorHistoryJoinsTypingAndKeepsSteps() {
    var history = Studio2EditorHistory<String>()
    let t0 = Date(timeIntervalSince1970: 0)
    history.record("", at: t0, typing: true)
    history.record("a", at: t0.addingTimeInterval(0.3), typing: true)
    history.record("ab", at: t0.addingTimeInterval(0.6), typing: true)
    history.record("abc", at: t0.addingTimeInterval(2), typing: true)
    history.record("abcd", at: t0.addingTimeInterval(2.1), typing: false)
    #expect(history.stack == ["", "abc", "abcd"])
    #expect(history.undo() == "abcd")
    #expect(history.undo() == "abc")
    #expect(history.undo() == "")
    #expect(history.undo() == nil)
    #expect(!history.canUndo)
}

// MARK: story flow

private func flowDraft() -> Studio2Draft {
    Studio2Draft(id: "d1", title: "雨夜的来信", chapters: [
        Studio2Chapter(id: "c1", title: "外滩源", place: Studio2Place(name: "外滩源 33 号", latitude: 31.2436, longitude: 121.4905), blocks: [para("你好")]),
        Studio2Chapter(id: "c2", title: "钟楼下", place: Studio2Place(name: "海关大楼", latitude: 31.2382, longitude: 121.4908), blocks: [
            .fork([Studio2Choice(label: "走进咖啡馆", chapterID: "c3"), Studio2Choice(label: "沿江继续走", chapterID: nil)]),
        ]),
        Studio2Chapter(id: "c3", title: "靠窗的位子", blocks: []),
    ])
}

@Test func studio2EditorFlowRows() {
    let rows = Studio2EditorFlow.rows(flowDraft())
    #expect(rows.map { $0.number } == [1, 2, 3])
    #expect(rows.map { $0.unfinished } == [false, false, true])
    #expect(rows[0].words == 5)
    #expect(rows[1].forks == [[.init(label: "走进咖啡馆", target: 3), .init(label: "沿江继续走", target: nil)]])
    #expect(Studio2EditorFlow.targetLabel(3, en: false) == "去第 3 章")
    #expect(Studio2EditorFlow.targetLabel(nil, en: false) == "去新的一章")
}

@Test func studio2EditorFlowMovesAndRenumbersForks() {
    var draft = flowDraft()
    draft.chapters = Studio2EditorFlow.move(draft.chapters, from: IndexSet(integer: 2), to: 0)
    #expect(draft.chapters.map { $0.id } == ["c3", "c1", "c2"])
    #expect(Studio2EditorFlow.rows(draft)[2].forks.first?.first?.target == 1)
    let back = Studio2EditorFlow.move(draft.chapters, from: IndexSet(integer: 0), to: 3)
    #expect(back.map { $0.id } == ["c1", "c2", "c3"])
}

@Test func studio2EditorFlowSummaryWalksBetweenPlaces() {
    let metres = Studio2EditorFlow.walkMetres(flowDraft())
    // Along the street grid (north-south plus east-west), so longer than the straight line between the two places.
    let places = flowDraft().chapters.compactMap(\.place)
    #expect(metres > places[0].metres(to: places[1]))
    #expect(metres > 600 && metres < 660)
    #expect(metres == Studio2Place.routeMetres(flowDraft().chapters.compactMap { $0.place }))
    #expect(Studio2EditorFlow.summary(flowDraft(), en: false) == "3 章 · 2 个地点 · 步行约 0.6 公里")
}

// MARK: store

private func tempRoot() -> URL {
    FileManager.default.temporaryDirectory.appendingPathComponent("studio2-editor-tests-" + UUID().uuidString, isDirectory: true)
}

@MainActor @Test func studio2EditorStoreStartsANewStoryAndSaves() throws {
    let root = tempRoot()
    defer { try? FileManager.default.removeItem(at: root) }
    let files = try Studio2DraftStore(accountID: "42", root: root)
    let store = Studio2EditorStore(draftID: "draft-1")
    store.load(files: files, accountID: "42", chapterID: nil)
    #expect(store.phase == .ready)
    #expect(store.draft.chapters.count == 1)

    store.setTitle("外滩源")
    store.replaceText(0..<1, with: [Studio2Paragraph(runs: [Studio2Run("雨停了")])])
    store.flush()
    #expect(store.saveState == .saved)
    let saved = try files.load("draft-1")
    #expect(saved?.chapters.first?.title == "外滩源")
    #expect(store.words == 6)
}

@MainActor @Test func studio2EditorStoreKeepsTextWhenASaveFails() throws {
    let root = tempRoot()
    defer { try? FileManager.default.removeItem(at: root) }
    let files = try Studio2DraftStore(accountID: "42", root: root)
    let store = Studio2EditorStore(draftID: "draft-2")
    store.load(files: files, accountID: "42", chapterID: nil)
    // A file where the drafts folder should be: every write fails.
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    try Data().write(to: root.appendingPathComponent("Studio2Drafts"))
    store.setTitle("写到一半")
    store.flush()
    guard case .failed = store.saveState else {
        Issue.record("save should fail")
        return
    }
    #expect(store.chapter.title == "写到一半")
    #expect(Studio2EditorPending.draft(account: "42", id: "draft-2")?.chapters.first?.title == "写到一半")

    // Reopening the same draft picks up the text that was not written.
    let again = Studio2EditorStore(draftID: "draft-2")
    again.load(files: files, accountID: "42", chapterID: nil)
    #expect(again.chapter.title == "写到一半")

    // Another account never sees it, and switching accounts drops it.
    let other = Studio2EditorStore(draftID: "draft-2")
    other.load(files: try Studio2DraftStore(accountID: "43", root: root), accountID: "43", chapterID: nil)
    #expect(other.chapter.title.isEmpty)
    #expect(Studio2EditorPending.draft(account: "42", id: "draft-2") == nil)
}

@MainActor @Test func studio2EditorStoreShowsAnUnreadableDraftAndKeepsTheFile() throws {
    let root = tempRoot()
    defer { try? FileManager.default.removeItem(at: root) }
    let files = try Studio2DraftStore(accountID: "42", root: root)
    let folder = root.appendingPathComponent("Studio2Drafts/42", isDirectory: true)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let file = folder.appendingPathComponent("broken.json")
    try Data("not json".utf8).write(to: file)
    let store = Studio2EditorStore(draftID: "broken")
    store.load(files: files, accountID: "42", chapterID: nil)
    guard case .failed = store.phase else {
        Issue.record("an unreadable draft should show the error state")
        return
    }
    #expect(FileManager.default.fileExists(atPath: file.path))
}

@MainActor @Test func studio2EditorStoreSignedOut() {
    let store = Studio2EditorStore(draftID: nil)
    store.load(files: nil, accountID: nil, chapterID: nil)
    #expect(store.phase == .signedOut)
}

@MainActor @Test func studio2EditorStoreInsertsUndoesAndFormats() {
    let store = Studio2EditorStore(draftID: "s")
    store.loadSample(Studio2Draft(id: "s", title: "故事", chapters: [Studio2Chapter(id: "c1", blocks: [para("hello world")])]))
    store.selection = .init(start: Studio2EditorCaret(block: 0, offset: 5), end: Studio2EditorCaret(block: 0, offset: 5))
    store.insert(.dialogue)
    #expect(texts(store.chapter.blocks) == ["t:hello", "dialogue", "t: world"])
    #expect(store.fieldFocus == .field(block: 1, field: 0))
    #expect(store.canUndo)
    store.undo()
    #expect(texts(store.chapter.blocks) == ["t:hello world"])

    store.selection = .init(start: Studio2EditorCaret(block: 0, offset: 0), end: Studio2EditorCaret(block: 0, offset: 5))
    store.toggle(\.bold)
    #expect(store.isMarked(\.bold))
    store.setStyle(.heading)
    #expect(store.selectedStyle == .heading)

    store.insert(.place)
    #expect(Studio2EditorDocument.firstPlaceName(store.chapter.blocks) == Studio2EditorStore.unsetPlace)
}

@Test func studio2EditorSplitsAnswerAndOptionLists() {
    #expect(Studio2EditorDocument.splitList(["三下、3"]) == ["三下", "3"])
    #expect(Studio2EditorDocument.splitList(["A, B，C；"]) == ["A", "B", "C"])
    #expect(Studio2EditorDocument.splitList([""]).isEmpty)
}

@MainActor @Test func studio2EditorStoreInsertMenuClosesOnTypingAndMovesUndo() {
    let store = Studio2EditorStore(draftID: "s")
    store.loadSample(flowDraft())
    store.openInsertMenu(segment: 0)
    #expect(store.slash?.fromButton == true)
    store.updateSlash(segment: 0, query: nil)
    #expect(store.slash == nil)

    store.moveChapters(from: IndexSet(integer: 2), to: 0)
    #expect(store.draft.chapters.map { $0.id } == ["c3", "c1", "c2"])
    #expect(store.canUndo)
    store.undo()
    #expect(store.draft.chapters.map { $0.id } == ["c1", "c2", "c3"])
    #expect(store.chapter.id == "c1")
}

@MainActor @Test func studio2EditorStoreSlashMenuAndChapters() {
    let store = Studio2EditorStore(draftID: "s")
    store.loadSample(flowDraft())
    store.updateSlash(segment: 0, query: "")
    #expect(store.slash?.items.count == 5)
    store.moveSlashSelection(-1)
    #expect(store.slashChoice == .clue)
    store.updateSlash(segment: 0, query: "wf")
    #expect(store.slashChoice == .game)
    store.updateSlash(segment: 0, query: nil)
    #expect(store.slash == nil)

    store.openChapter("c2")
    #expect(store.chapterIndex == 1)
    store.moveChapters(from: IndexSet(integer: 1), to: 0)
    #expect(store.chapter.id == "c2")
    #expect(store.chapterIndex == 0)
    store.addChapter()
    #expect(store.draft.chapters.count == 4)
    #expect(store.chapterIndex == 3)
    #expect(store.fieldFocus == .title)
}

// MARK: arrival (studio2-versions quote, studio2-results focus)

@Test func studio2EditorArrivalFindsTheQuote() {
    let blocks: [Studio2Block] = [
        para([run("你在 "), run("外滩源", place: true), run(" 门口捡到信。")]),
        card,
        para("门口没有人。"),
    ]
    // Found once: the offset is a display offset (the chip before it counts as one character).
    let once = Studio2EditorArrival.find("捡到信", near: nil, in: blocks)
    #expect(once == Studio2EditorArrival.Match(block: 0, offset: 7, length: 3))

    // Found twice: "门口" is in both paragraphs; `start` picks the nearer one.
    // Chapter text: "你在 外滩源 门口捡到信。\n门口没有人。" → the second "门口" starts at UTF-16 position 14.
    #expect(Studio2EditorArrival.find("门口", near: 0, in: blocks) == Studio2EditorArrival.Match(block: 0, offset: 5, length: 2))
    #expect(Studio2EditorArrival.find("门口", near: 14, in: blocks) == Studio2EditorArrival.Match(block: 2, offset: 0, length: 2))

    // Gone: no match, the chapter opens at the top.
    #expect(Studio2EditorArrival.find("不在这里", near: 3, in: blocks) == nil)
    #expect(Studio2EditorArrival.find("", near: nil, in: blocks) == nil)
}

@Test func studio2EditorArrivalFocusTargets() {
    let blocks: [Studio2Block] = [para("开头"), para([run("在 "), run("桥", place: true)]), card, para("")]
    // Questions and hints are in the template, which is not edited here: scroll to the gameplay card only.
    #expect(Studio2EditorArrival.target(.question, in: blocks).map { [$0.block, $0.field ?? -1] } == [2, -1])
    #expect(Studio2EditorArrival.target(.hint, in: blocks).map { [$0.block, $0.field ?? -1] } == [2, -1])
    #expect(Studio2EditorArrival.target(.game, in: blocks).map { [$0.block, $0.field ?? -1] } == [2, -1])
    #expect(Studio2EditorArrival.target(.place, in: blocks).map { [$0.block, $0.field ?? -1] } == [1, -1])
    #expect(Studio2EditorArrival.target(.question, in: [para("没有玩法")]) == nil)
    // studio2-results 改这一章: story = the first paragraph with text (cursor), game = the first gameplay card (scroll).
    #expect(Studio2EditorArrival.target(.story, in: blocks).map { [$0.block, $0.field ?? -1] } == [0, -1])
    #expect(Studio2EditorArrival.target(.story, in: [card, para(""), para("正文")]).map { [$0.block, $0.field ?? -1] } == [2, -1])
    #expect(Studio2EditorArrival.target(.story, in: [card, para("")]).map { [$0.block, $0.field ?? -1] } == [1, -1])
    #expect(Studio2EditorArrival.Focus(rawValue: "story") == .story)
    #expect(Studio2EditorArrival.Focus(rawValue: "game") == .game)
}

// MARK: gameplay block (owner, 22 Dec: a story picks a template and never edits one)

@Test func studio2EditorOldPuzzleOpensAsAParagraph() {
    let old: [Studio2Block] = [para("前"), .puzzle(Studio2Puzzle(question: " 钟敲几下？ ", answers: ["3"], hints: ["数"])), .puzzle(Studio2Puzzle())]
    let opened = Studio2EditorDocument.normalized(old)
    #expect(texts(opened) == ["t:前", "t:钟敲几下？"])
    // Nothing writes a puzzle any more.
    #expect(Studio2EditorDocument.block(for: .game, speaker: "") == nil)
}

@MainActor @Test func studio2EditorPicksChangesRemovesAndUndoesAGame() {
    let store = Studio2EditorStore(draftID: "s")
    store.loadSample(Studio2Draft(id: "s", title: "故事", chapters: [Studio2Chapter(id: "c1", blocks: [para("hello world")])]))
    store.selection = .init(start: Studio2EditorCaret(block: 0, offset: 5), end: Studio2EditorCaret(block: 0, offset: 5))

    // Pick: the sheet opens first, the block goes in where the caret was.
    store.insert(.game)
    let pick = store.gamePick
    #expect(pick?.replacing == nil)
    #expect(pick?.caret == Studio2EditorCaret(block: 0, offset: 5))
    #expect(texts(store.chapter.blocks) == ["t:hello world"])
    let first = Studio2GameRef(templateID: 1, title: "钟声几下", status: .review)
    if let pick { store.pickGame(first, for: pick) }
    #expect(store.gamePick == nil)
    #expect(texts(store.chapter.blocks) == ["t:hello", "game", "t: world"])

    // Change: tapping the card opens the sheet with it checked; 确定 only for another template.
    store.editGame(at: 1)
    #expect(store.gamePick?.current == first)
    #expect(!Studio2EditorGames.canConfirm(chosen: first, current: store.gamePick?.current))
    let second = Studio2GameRef(templateID: 2, title: "数桥灯")
    #expect(Studio2EditorGames.canConfirm(chosen: second, current: store.gamePick?.current))
    if let pick = store.gamePick { store.pickGame(second, for: pick) }
    #expect(store.chapter.blocks[1] == .game(second))

    // Undo goes back one step at a time; remove works as for every block.
    store.undo()
    #expect(store.chapter.blocks[1] == .game(first))
    store.removeBlock(1)
    #expect(texts(store.chapter.blocks) == ["t:hello", "t: world"])
    store.undo()
    #expect(store.chapter.blocks[1] == .game(first))
}

@Test func studio2EditorGameCardText() {
    let full = Studio2GameRef(templateID: 1, title: "钟声几下", players: "2–4", minutes: 20, status: .draft)
    #expect(Studio2EditorGames.detail(full, en: false) == "2–4 人 · 20 分钟")
    #expect(Studio2EditorGames.detail(Studio2GameRef(templateID: 2, title: "x", minutes: 15), en: false) == "15 分钟")
    #expect(Studio2EditorGames.detail(Studio2GameRef(templateID: 3, title: "x"), en: false).isEmpty)
    #expect(Studio2EditorGames.statusWord(.draft, en: false) == "草稿")
    #expect(Studio2EditorGames.statusWord(.review, en: false) == "审核中")
    #expect(Studio2EditorGames.statusWord(.ready, en: false) == nil)
    let rows = [full, Studio2GameRef(templateID: 4, title: "数桥灯")]
    #expect(Studio2EditorGames.filter(rows, query: "桥").map { $0.templateID } == [4])
}

@MainActor @Test func studio2EditorCreatedTemplateNeedsAServerID() {
    #expect(Studio2EditorGames.reference(L18CreatedTemplate(id: 0, title: "新玩法")) == nil)
    #expect(Studio2EditorGames.reference(L18CreatedTemplate(id: -1, title: "新玩法")) == nil)
    let mapped = Studio2EditorGames.reference(L18CreatedTemplate(id: 88, title: "新玩法", cover: "https://example.com/c.jpg"))
    #expect(mapped == Studio2GameRef(templateID: 88, title: "新玩法", cover: "https://example.com/c.jpg", players: nil, minutes: nil, status: .draft))

    // A template the editor saved goes into the chapter as a draft, where the sheet was opened.
    let store = Studio2EditorStore(draftID: "s")
    store.loadSample(Studio2Draft(id: "s", title: "故事", chapters: [Studio2Chapter(id: "c1", blocks: [para("前后")])]))
    store.selection = .init(start: Studio2EditorCaret(block: 0, offset: 1), end: Studio2EditorCaret(block: 0, offset: 1))
    store.insert(.game)
    let created = Studio2GameRef(templateID: 88, title: "新玩法", status: .draft)
    if let pick = store.gamePick, let game = Studio2EditorGames.reference(L18CreatedTemplate(id: 88, title: "新玩法")) {
        store.pickGame(game, for: pick)
    }
    #expect(texts(store.chapter.blocks) == ["t:前", "game", "t:后"])
    #expect(Studio2EditorGames.statusWord(created.status, en: false) == "草稿")
}

@Test func studio2EditorDraftWithAGameIsSavedAndReadAgain() throws {
    let root = tempRoot()
    defer { try? FileManager.default.removeItem(at: root) }
    let files = try Studio2DraftStore(accountID: "42", root: root)
    let game = Studio2GameRef(templateID: 9, title: "钟声几下", cover: "https://example.com/a.jpg", players: "2–4", minutes: 20, status: .review)
    let draft = Studio2Draft(id: "with-game", title: "故事", chapters: [Studio2Chapter(id: "c1", blocks: [para("前"), .game(game), para("")])])
    try files.save(draft)
    let read = try files.load("with-game")
    #expect(read?.chapters.first?.blocks == draft.chapters.first?.blocks)
}

private final class Studio2EditorFakeTemplates: Studio2TemplatesData {
    var calls: [Studio2TemplateList] = []
    func studio2Templates(_ list: Studio2TemplateList) async -> CheinLoad<[Studio2GameRef]> {
        calls.append(list)
        return .loaded(list == .mine ? [Studio2GameRef(templateID: 1, title: "我的")] : [])
    }
}

@MainActor @Test func studio2EditorTemplateListsPerAccount() async {
    let list = Studio2EditorGameList()
    // No source: the failed state, never sample rows.
    list.load(account: "42", source: nil)
    #expect(list.failed)

    let source = Studio2EditorFakeTemplates()
    list.load(account: "42", source: source)
    for _ in 0..<50 where list.loading { await Task.yield() }
    #expect(Studio2EditorGameList.rows(list.mine).map { $0.templateID } == [1])

    // Another account: both lists are dropped before anything new arrives.
    list.load(account: "43", source: nil)
    #expect(Studio2EditorGameList.rows(list.mine).isEmpty)
    list.load(account: nil, source: source)
    #expect(list.signedOut)
}
