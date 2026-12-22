import CheinRoute
import Foundation
import SwiftUI

/// Text that could not be written to disk stays here for the rest of the session, so leaving the page after a
/// failed save never loses it; the next open of the same draft by the same account picks it up and saves again.
/// Keyed by account and draft; everything is dropped when another account opens the editor.
@MainActor
enum Studio2EditorPending {
    private(set) static var account: String?
    private static var drafts: [String: Studio2Draft] = [:]

    private static func key(_ account: String, _ draftID: String) -> String { account + "/" + draftID }

    /// The account now writing; a different one clears what the previous account left.
    static func use(account: String) {
        if self.account != account { drafts.removeAll() }
        self.account = account
    }

    static func draft(account: String, id: String) -> Studio2Draft? {
        self.account == account ? drafts[key(account, id)] : nil
    }

    static func keep(_ draft: Studio2Draft?, account: String, id: String) {
        use(account: account)
        drafts[key(account, id)] = draft
    }
}

/// One undo step: every chapter and which one was open, so moving or adding chapters can be undone too.
struct Studio2EditorSnapshot: Equatable {
    var chapters: [Studio2Chapter]
    var chapterID: String
}

/// Which block field has the keyboard. Text segments are UIKit views with their own focus request.
enum Studio2EditorFocus: Hashable {
    case title
    case field(block: Int, field: Int)
}

/// The live document of one studio2-editor page: load, edits, undo and autosave.
@MainActor
final class Studio2EditorStore: ObservableObject {
    enum Phase: Equatable {
        case loading
        case ready
        case signedOut
        /// The draft file is there but could not be read. The file is left alone.
        case failed(String)
    }

    enum SaveState: Equatable {
        case idle
        case saving
        case saved
        case failed(String)
    }

    /// A text-view selection, by block index of the paragraphs it starts and ends in.
    struct Selection: Equatable {
        var start: Studio2EditorCaret
        var end: Studio2EditorCaret
        var isEmpty: Bool { start == end }
    }

    /// The slash menu, anchored to the text segment that starts at `segment`.
    struct Slash: Equatable {
        var segment: Int
        var query: String
        var items: [Studio2EditorInsert]
        var selected = 0
        /// Opened from the insert button (no `/` typed): Return still inserts, but no text is removed.
        var fromButton = false
    }

    @Published private(set) var phase: Phase = .loading
    @Published private(set) var draft = Studio2Draft()
    @Published private(set) var chapterIndex = 0
    @Published private(set) var saveState: SaveState = .idle
    @Published private(set) var canUndo = false
    @Published var slash: Slash?
    /// A menu row was tapped: the text segment that owns the `/query` removes it, then inserts.
    @Published var pendingSlashCommit: Studio2EditorInsert?
    /// The 玩法 sheet: open while set.
    @Published var gamePick: Studio2EditorGamePick?
    @Published var formatting = false
    /// A text segment or a block field has the keyboard.
    @Published var editing = false
    /// Where the caret is in the text (the last place it was, while a block field or the format panel is up).
    @Published var selection: Selection?
    /// Set to move the keyboard into a text segment; the segment clears it once it has taken focus.
    @Published var textFocus: Studio2EditorCaret?
    /// Characters to select from `textFocus` (an arrival from studio2-versions selects the quote).
    var textFocusLength = 0
    /// Set to move the keyboard into a block field; the page copies it into its `FocusState`.
    @Published var fieldFocus: Studio2EditorFocus?
    /// Bumped when the chapter is replaced as a whole (undo, chapter switch) so text views re-render.
    @Published private(set) var revision = 0

    let draftID: String
    private var files: Studio2DraftStore?
    private var accountID: String?
    private var history = Studio2EditorHistory<Studio2EditorSnapshot>()
    private var saveTask: Task<Void, Never>?
    private var dirty = false
    /// Debounce before an autosave.
    static let pause: UInt64 = 800_000_000

    init(draftID: String?) {
        let id = draftID.flatMap { $0.isEmpty ? nil : $0 } ?? UUID().uuidString
        self.draftID = id
        draft = Studio2Draft(id: id)
    }

    var chapter: Studio2Chapter {
        draft.chapters.indices.contains(chapterIndex) ? draft.chapters[chapterIndex] : Studio2Chapter()
    }

    var segments: [Studio2EditorSegment] { Studio2EditorDocument.segments(chapter.blocks) }

    var words: Int { Studio2EditorCount.count(chapter) }

    // MARK: load and save

    /// Opens the draft for `accountID` from `files`. A missing draft starts a new story; an unreadable one shows
    /// the error state and keeps the file.
    func load(files: Studio2DraftStore?, accountID: String?, chapterID: String?) {
        guard let accountID, let files else {
            phase = .signedOut
            return
        }
        self.files = files
        self.accountID = accountID
        Studio2EditorPending.use(account: accountID)
        phase = .loading
        do {
            if let pending = Studio2EditorPending.draft(account: accountID, id: draftID) {
                draft = pending
                dirty = true
            } else if let stored = try files.load(draftID) {
                draft = stored
            } else {
                draft = Studio2Draft(id: draftID, chapters: [Self.newChapter()])
            }
            if draft.chapters.isEmpty { draft.chapters = [Self.newChapter()] }
            draft.chapters = draft.chapters.map { chapter in
                var chapter = chapter
                chapter.blocks = Studio2EditorDocument.normalized(chapter.blocks)
                return chapter
            }
            chapterIndex = chapterID.flatMap { id in draft.chapters.firstIndex(where: { $0.id == id }) } ?? 0
            phase = .ready
            revision += 1
            if dirty { scheduleSave() }
        } catch {
            phase = .failed(String(describing: error))
        }
    }

    /// Back from studio2-place or studio2-test: they write the same draft file (the place, the radius), so read it
    /// again unless this page has edits that are not on disk yet.
    func reloadIfSaved() {
        guard phase == .ready, !dirty, let files else { return }
        let current = chapter.id
        guard let stored = try? files.load(draftID), stored != draft else { return }
        draft = stored
        draft.chapters = draft.chapters.map { chapter in
            var chapter = chapter
            chapter.blocks = Studio2EditorDocument.normalized(chapter.blocks)
            return chapter
        }
        if draft.chapters.isEmpty { draft.chapters = [Self.newChapter()] }
        chapterIndex = draft.chapters.firstIndex(where: { $0.id == current }) ?? 0
        revision += 1
    }

    /// Previews and CheinHost only: a draft that is never written to disk.
    func loadSample(_ sample: Studio2Draft, chapterIndex: Int = 0) {
        files = nil
        draft = sample
        self.chapterIndex = min(max(0, chapterIndex), max(0, sample.chapters.count - 1))
        phase = .ready
        revision += 1
    }

    func showFailure(_ message: String) { phase = .failed(message) }

    static func newChapter() -> Studio2Chapter {
        Studio2Chapter(blocks: [Studio2EditorDocument.emptyParagraph()])
    }

    func scheduleSave() {
        dirty = true
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: Self.pause)
            guard !Task.isCancelled else { return }
            self?.save()
        }
    }

    /// Writes now (leaving the page, going to the background, retry).
    func flush() {
        saveTask?.cancel()
        saveTask = nil
        if dirty { save() }
    }

    func save() {
        guard phase == .ready else { return }
        guard let files else {
            // Sample draft (previews): nothing to write.
            dirty = false
            return
        }
        saveState = .saving
        do {
            try files.save(draft)
            dirty = false
            if let accountID { Studio2EditorPending.keep(nil, account: accountID, id: draftID) }
            saveState = .saved
        } catch {
            if let accountID { Studio2EditorPending.keep(draft, account: accountID, id: draftID) }
            saveState = .failed(String(describing: error))
        }
    }

    // MARK: edits

    private var snapshot: Studio2EditorSnapshot { Studio2EditorSnapshot(chapters: draft.chapters, chapterID: chapter.id) }

    private func remember(typing: Bool = false) {
        history.record(snapshot, typing: typing)
        canUndo = history.canUndo
    }

    private func edit(typing: Bool = false, _ change: (inout Studio2Chapter) -> Void) {
        guard draft.chapters.indices.contains(chapterIndex) else { return }
        let before = draft.chapters[chapterIndex]
        var chapter = before
        change(&chapter)
        guard chapter != before else { return }
        remember(typing: typing)
        draft.chapters[chapterIndex] = chapter
        scheduleSave()
    }

    func setTitle(_ title: String) {
        edit(typing: true) { $0.title = title }
    }

    /// A text segment changed: its paragraphs replace `range` (the segment's block range when it rendered).
    func replaceText(_ range: Range<Int>, with paragraphs: [Studio2Paragraph]) {
        edit(typing: true) { chapter in
            guard range.lowerBound >= 0, range.upperBound <= chapter.blocks.count else { return }
            chapter.blocks.replaceSubrange(range, with: paragraphs.map(Studio2Block.text))
        }
    }

    func updateBlock(_ index: Int, typing: Bool = true, _ block: Studio2Block) {
        edit(typing: typing) { chapter in
            guard chapter.blocks.indices.contains(index) else { return }
            chapter.blocks[index] = block
        }
    }

    func removeBlock(_ index: Int) {
        var caret: Studio2EditorCaret?
        edit { chapter in
            let (blocks, next) = Studio2EditorDocument.remove(chapter.blocks, at: index)
            chapter.blocks = blocks
            caret = next
        }
        revision += 1
        if let caret { textFocus = caret }
    }

    /// Backspace at the very start of a text segment: the block just before it goes (with undo).
    func backspace(atSegmentStart start: Int) {
        guard start > 0, Studio2EditorDocument.paragraph(chapter.blocks[start - 1]) == nil else { return }
        removeBlock(start - 1)
    }

    /// Inserts at the caret (or at the end of the chapter when the caret was never in the text).
    func insert(_ kind: Studio2EditorInsert) {
        let caret = selection?.start ?? endCaret()
        slash = nil
        if kind == .game {
            // A template is picked first; the block goes in where the caret was when the sheet opened.
            gamePick = Studio2EditorGamePick(replacing: nil, current: nil, caret: caret)
            return
        }
        if kind == .place {
            let name = chapter.place?.name ?? Studio2EditorDocument.firstPlaceName(chapter.blocks) ?? Self.unsetPlace
            var after = caret
            edit { chapter in
                let (blocks, next) = Studio2EditorDocument.insertPlace(name, in: chapter.blocks, at: caret)
                chapter.blocks = blocks
                after = next
            }
            textFocus = after
            return
        }
        guard let block = Studio2EditorDocument.block(for: kind, speaker: lastSpeaker()) else { return }
        var index = 0
        edit { chapter in
            let (blocks, at) = Studio2EditorDocument.insert(block, in: chapter.blocks, at: caret)
            chapter.blocks = blocks
            index = at
        }
        revision += 1
        fieldFocus = .field(block: index, field: 0)
    }

    /// Inserts a ready-made block (an image) at the caret.
    func insertBlock(_ block: Studio2Block, at caret: Studio2EditorCaret? = nil) {
        let caret = caret ?? selection?.start ?? endCaret()
        slash = nil
        var index = 0
        edit { chapter in
            let (blocks, at) = Studio2EditorDocument.insert(block, in: chapter.blocks, at: caret)
            chapter.blocks = blocks
            index = at
        }
        revision += 1
        if case .game = block {
            // A gameplay card has no field to type in: the caret goes to the line after it.
            textFocus = Studio2EditorCaret(block: index + 1, offset: 0)
        } else {
            fieldFocus = .field(block: index, field: 0)
        }
    }

    /// Tapping a gameplay card: the sheet again, with this template checked.
    func editGame(at index: Int) {
        guard chapter.blocks.indices.contains(index), case .game(let game) = chapter.blocks[index] else { return }
        slash = nil
        gamePick = Studio2EditorGamePick(replacing: index, current: game, caret: nil)
    }

    /// 确定 in the sheet (or a template the games editor created): a new block, or the tapped one changed.
    func pickGame(_ game: Studio2GameRef, for pick: Studio2EditorGamePick) {
        gamePick = nil
        if let index = pick.replacing {
            guard chapter.blocks.indices.contains(index), case .game = chapter.blocks[index] else { return }
            updateBlock(index, typing: false, .game(game))
            revision += 1
        } else {
            insertBlock(.game(game), at: pick.caret)
        }
    }

    /// The chip's name when the chapter has no place yet; tapping it opens studio2-place.
    static let unsetPlace = "选地点"

    func insertDivider() {
        let caret = selection?.end ?? endCaret()
        var after = caret
        edit { chapter in
            let line = Studio2Paragraph(style: .body, runs: [Studio2Run(Studio2EditorDocument.divider)])
            let index = min(caret.block + 1, chapter.blocks.count)
            chapter.blocks.insert(.text(line), at: index)
            chapter.blocks.insert(Studio2EditorDocument.emptyParagraph(), at: index + 1)
            after = Studio2EditorCaret(block: index + 1, offset: 0)
        }
        textFocus = after
    }

    func endCaret() -> Studio2EditorCaret {
        let blocks = chapter.blocks
        let last = blocks.lastIndex(where: { Studio2EditorDocument.paragraph($0) != nil }) ?? 0
        let length = blocks.indices.contains(last) ? Studio2EditorDocument.paragraph(blocks[last]).map(Studio2EditorRuns.length) ?? 0 : 0
        return Studio2EditorCaret(block: last, offset: length)
    }

    private func lastSpeaker() -> String {
        for block in chapter.blocks.reversed() {
            if case .dialogue(let speaker, _) = block, !speaker.isEmpty { return speaker }
        }
        return ""
    }

    // MARK: format

    /// Block indices of the paragraphs in the selection.
    var selectedParagraphs: [Int] {
        guard let selection else { return [] }
        let lower = min(selection.start.block, selection.end.block)
        let upper = max(selection.start.block, selection.end.block)
        return (lower...upper).filter { chapter.blocks.indices.contains($0) && Studio2EditorDocument.paragraph(chapter.blocks[$0]) != nil }
    }

    /// The style the format panel shows as selected (nil when the selection mixes styles).
    var selectedStyle: Studio2Paragraph.Style? {
        let styles = Set(selectedParagraphs.compactMap { Studio2EditorDocument.paragraph(chapter.blocks[$0])?.style })
        return styles.count == 1 ? styles.first : nil
    }

    func setStyle(_ style: Studio2Paragraph.Style) {
        let indices = selectedParagraphs
        edit { $0.blocks = Studio2EditorDocument.setStyle(style, in: $0.blocks, at: indices) }
    }

    func toggleLeading(_ mark: String) {
        let indices = selectedParagraphs
        edit { $0.blocks = Studio2EditorDocument.toggleLeading(mark, in: $0.blocks, at: indices) }
    }

    /// Per paragraph, the display range of the selection inside it.
    private func selectedRanges() -> [(block: Int, lower: Int, upper: Int)] {
        guard let selection else { return [] }
        let (a, b) = selection.start.block <= selection.end.block ? (selection.start, selection.end) : (selection.end, selection.start)
        return selectedParagraphs.compactMap { index in
            guard let paragraph = Studio2EditorDocument.paragraph(chapter.blocks[index]) else { return nil }
            let lower = index == a.block ? a.offset : 0
            let upper = index == b.block ? b.offset : Studio2EditorRuns.length(paragraph)
            return upper > lower ? (index, lower, upper) : nil
        }
    }

    func isMarked(_ mark: KeyPath<Studio2Run, Bool>) -> Bool {
        let ranges = selectedRanges()
        return !ranges.isEmpty && ranges.allSatisfy { range in
            Studio2EditorDocument.paragraph(chapter.blocks[range.block]).map {
                Studio2EditorRuns.all(mark, in: $0.runs, from: range.lower, to: range.upper)
            } ?? false
        }
    }

    func toggle(_ mark: WritableKeyPath<Studio2Run, Bool>) {
        let ranges = selectedRanges()
        guard !ranges.isEmpty else { return }
        let value = !isMarked(mark)
        edit { chapter in
            for range in ranges {
                guard case .text(var paragraph) = chapter.blocks[range.block] else { continue }
                paragraph.runs = Studio2EditorRuns.set(mark, to: value, in: paragraph.runs, from: range.lower, to: range.upper)
                chapter.blocks[range.block] = .text(paragraph)
            }
        }
    }

    // MARK: undo

    func undo() {
        guard let previous = history.undo() else {
            canUndo = history.canUndo
            return
        }
        draft.chapters = previous.chapters
        chapterIndex = previous.chapters.firstIndex(where: { $0.id == previous.chapterID }) ?? 0
        selection = nil
        canUndo = history.canUndo
        slash = nil
        revision += 1
        scheduleSave()
    }

    // MARK: chapters (story flow)

    func openChapter(_ id: String) {
        guard let index = draft.chapters.firstIndex(where: { $0.id == id }) else { return }
        flush()
        chapterIndex = index
        selection = nil
        slash = nil
        revision += 1
    }

    func moveChapters(from source: IndexSet, to destination: Int) {
        let current = chapter.id
        let moved = Studio2EditorFlow.move(draft.chapters, from: source, to: destination)
        guard moved != draft.chapters else { return }
        remember()
        draft.chapters = moved
        chapterIndex = draft.chapters.firstIndex(where: { $0.id == current }) ?? 0
        scheduleSave()
    }

    func addChapter() {
        flush()
        remember()
        draft.chapters.append(Self.newChapter())
        chapterIndex = draft.chapters.count - 1
        selection = nil
        revision += 1
        fieldFocus = .title
        scheduleSave()
    }

    // MARK: slash menu

    func updateSlash(segment: Int, query: String?) {
        // Typing anything that is not a `/query` closes the menu, also one opened with the insert button.
        guard let query else {
            slash = nil
            return
        }
        let items = Studio2EditorSlash.matches(query)
        let keep = slash.map { $0.segment == segment && $0.items == items } ?? false
        slash = Slash(segment: segment, query: query, items: items, selected: keep ? slash?.selected ?? 0 : 0)
    }

    func openInsertMenu(segment: Int) {
        if slash != nil {
            slash = nil
            return
        }
        slash = Slash(segment: segment, query: "", items: Studio2EditorInsert.allCases, fromButton: true)
    }

    func moveSlashSelection(_ delta: Int) {
        guard var current = slash, !current.items.isEmpty else { return }
        current.selected = (current.selected + delta + current.items.count) % current.items.count
        slash = current
    }

    /// The item Return inserts.
    var slashChoice: Studio2EditorInsert? {
        guard let slash, slash.items.indices.contains(slash.selected) else { return nil }
        return slash.items[slash.selected]
    }
}
