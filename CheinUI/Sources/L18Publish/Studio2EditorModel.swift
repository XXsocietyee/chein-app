import CheinRoute
import Foundation

// studio2-editor · the pure document model (no UI). Everything here is unit tested in
// Tests/L18PublishTests/Studio2EditorModelTests.swift.
//
// Offsets are *display* UTF-16 offsets: what the text view holds. A place chip is one attachment character
// (U+FFFC) on screen, whatever the length of its name, so `Studio2EditorRuns.length` counts a place run as 1.

// MARK: - Insert menu

/// The five lines or blocks the slash menu and the insert button offer, in menu order.
public enum Studio2EditorInsert: String, CaseIterable, Sendable {
    case place, game, fork, dialogue, clue

    var name: (zh: String, en: String) {
        switch self {
        case .place: return ("地点", "Place")
        case .game: return ("玩法", "Gameplay")
        case .fork: return ("选择分支", "Choice")
        case .dialogue: return ("对话", "Dialogue")
        case .clue: return ("线索卡", "Clue card")
        }
    }

    var systemImage: String {
        switch self {
        case .place: return "mappin.and.ellipse"
        case .game: return "gamecontroller"
        case .fork: return "arrow.triangle.branch"
        case .dialogue: return "bubble.left"
        case .clue: return "doc.text"
        }
    }

    /// Words a query may start with: pinyin, initials and English.
    var keys: [String] {
        switch self {
        case .place: return ["didian", "dd", "place"]
        case .game: return ["wanfa", "wf", "game", "gameplay"]
        case .fork: return ["xuanze", "fenzhi", "xzfz", "choice", "fork"]
        case .dialogue: return ["duihua", "dh", "dialogue", "chat"]
        case .clue: return ["xiansuoka", "xiansuo", "xsk", "clue"]
        }
    }
}

// MARK: - Slash menu

enum Studio2EditorSlash {
    /// Characters a query may have after the slash.
    static let maxQuery = 7

    /// The query after a `/` that the caret is still typing, or nil when no menu should show.
    /// `text` is the caret's paragraph up to the caret.
    /// The slash counts only at the start of a line or after a space, so "1/2" or a URL never opens it.
    static func query(beforeCaret text: String) -> String? {
        guard let slash = text.lastIndex(of: "/") else { return nil }
        if slash > text.startIndex, !text[text.index(before: slash)].isWhitespace { return nil }
        let query = text[text.index(after: slash)...]
        guard query.count <= maxQuery, !query.contains(where: { $0.isNewline }) else { return nil }
        return query.trimmingCharacters(in: .whitespaces)
    }

    /// Items whose name contains the query or whose keys start with it; every item for an empty query.
    static func matches(_ query: String) -> [Studio2EditorInsert] {
        let q = query.lowercased()
        guard !q.isEmpty else { return Studio2EditorInsert.allCases }
        return Studio2EditorInsert.allCases.filter { item in
            item.name.zh.contains(q) || item.name.en.lowercased().hasPrefix(q) || item.keys.contains { $0.hasPrefix(q) }
        }
    }

    /// The UTF-16 length of `/query` that ends at the caret, for removing it before an insert.
    static func typedLength(beforeCaret text: String) -> Int? {
        guard query(beforeCaret: text) != nil, let slash = text.lastIndex(of: "/") else { return nil }
        return text[slash...].utf16.count
    }
}

// MARK: - Word count

enum Studio2EditorCount {
    /// Characters that are list, divider or menu marks, not writing.
    static let marks: Set<Character> = ["/", "•", "⁂"]

    /// Every character the author typed, without spaces or marks (Chinese counts one per character).
    static func count(_ text: String) -> Int {
        text.reduce(0) { $0 + ($1.isWhitespace || marks.contains($1) ? 0 : 1) }
    }

    static func count(_ paragraph: Studio2Paragraph) -> Int {
        paragraph.runs.reduce(0) { $0 + count($1.text) }
    }

    static func count(_ block: Studio2Block) -> Int {
        switch block {
        case .text(let paragraph):
            return count(paragraph)
        case .placeGate:
            return 0
        case .puzzle(let puzzle):
            // Older drafts only; they open as a paragraph with the question.
            return count(puzzle.question)
        case .game:
            // A template's name is not the author's writing.
            return 0
        case .fork(let choices):
            return choices.reduce(0) { $0 + count($1.label) }
        case .dialogue(_, let line):
            return count(line)
        case .clue(let title, let body):
            return count(title) + count(body)
        case .image(_, let caption):
            return count(caption)
        }
    }

    /// The meta line's N 字: title and every block.
    static func count(_ chapter: Studio2Chapter) -> Int {
        count(chapter.title) + chapter.blocks.reduce(0) { $0 + count($1) }
    }
}

// MARK: - Runs

enum Studio2EditorRuns {
    /// Display length of one run: a place chip is one attachment character.
    static func length(_ run: Studio2Run) -> Int { run.isPlace ? 1 : run.text.utf16.count }

    static func length(_ paragraph: Studio2Paragraph) -> Int { paragraph.runs.reduce(0) { $0 + length($1) } }

    static func sameMarks(_ a: Studio2Run, _ b: Studio2Run) -> Bool {
        a.bold == b.bold && a.italic == b.italic && a.underline == b.underline && a.strikethrough == b.strikethrough
    }

    /// Drops empty text runs and joins neighbours with the same marks. Place runs are never joined.
    static func normalize(_ runs: [Studio2Run]) -> [Studio2Run] {
        var out: [Studio2Run] = []
        for run in runs where run.isPlace || !run.text.isEmpty {
            if let last = out.last, !last.isPlace, !run.isPlace, sameMarks(last, run) {
                out[out.count - 1].text += run.text
            } else {
                out.append(run)
            }
        }
        return out
    }

    /// Splits at a display offset; a place chip is never cut in half.
    static func split(_ runs: [Studio2Run], at offset: Int) -> (before: [Studio2Run], after: [Studio2Run]) {
        var before: [Studio2Run] = []
        var after: [Studio2Run] = []
        var position = 0
        for run in runs {
            let len = length(run)
            if position + len <= offset {
                before.append(run)
            } else if position >= offset || run.isPlace {
                after.append(run)
            } else {
                let utf16 = Array(run.text.utf16)
                let cut = offset - position
                var head = run
                var tail = run
                head.text = String(decoding: utf16[..<cut], as: UTF16.self)
                tail.text = String(decoding: utf16[cut...], as: UTF16.self)
                before.append(head)
                after.append(tail)
            }
            position += len
        }
        return (normalize(before), normalize(after))
    }

    /// Sets one mark (bold, italic, underline, strikethrough) on the display range `lower..<upper`.
    static func set(_ mark: WritableKeyPath<Studio2Run, Bool>, to value: Bool, in runs: [Studio2Run],
                    from lower: Int, to upper: Int) -> [Studio2Run] {
        guard upper > lower else { return runs }
        let (head, rest) = split(runs, at: lower)
        let (middle, tail) = split(rest, at: upper - lower)
        let marked = middle.map { run -> Studio2Run in
            var run = run
            run[keyPath: mark] = value
            return run
        }
        return normalize(head + marked + tail)
    }

    /// True when every character in the range already has the mark (so the button turns it off).
    static func all(_ mark: KeyPath<Studio2Run, Bool>, in runs: [Studio2Run], from lower: Int, to upper: Int) -> Bool {
        guard upper > lower else { return false }
        let middle = split(split(runs, at: lower).after, at: upper - lower).before
        return !middle.isEmpty && middle.allSatisfy { $0[keyPath: mark] }
    }
}

// MARK: - Document

/// A place in a chapter's text: the block index of a `.text` paragraph and a display offset in it.
public struct Studio2EditorCaret: Equatable, Hashable, Sendable {
    public var block: Int
    public var offset: Int

    public init(block: Int, offset: Int) {
        self.block = block
        self.offset = offset
    }
}

/// A run of consecutive `.text` blocks (one text view) or one other block, by index into `Studio2Chapter.blocks`.
struct Studio2EditorSegment: Equatable, Identifiable {
    enum Kind: Equatable { case text, block }
    var kind: Kind
    var range: Range<Int>
    var id: String { (kind == .text ? "t" : "b") + "\(range.lowerBound)" }
}

enum Studio2EditorDocument {
    static func paragraph(_ block: Studio2Block) -> Studio2Paragraph? {
        if case .text(let paragraph) = block { return paragraph }
        return nil
    }

    static func emptyParagraph(_ style: Studio2Paragraph.Style = .body) -> Studio2Block {
        .text(Studio2Paragraph(style: style, runs: []))
    }

    /// A puzzle saved before 22 Dec opens as a paragraph with its question, so none of the author's text is lost.
    /// Nothing writes a puzzle any more; a chapter picks a gameplay template instead.
    static func upgraded(_ blocks: [Studio2Block]) -> [Studio2Block] {
        blocks.compactMap { block in
            guard case .puzzle(let puzzle) = block else { return block }
            let question = puzzle.question.trimmingCharacters(in: .whitespacesAndNewlines)
            return question.isEmpty ? nil : .text(Studio2Paragraph(style: .body, runs: [Studio2Run(question)]))
        }
    }

    /// Every block is followed by a paragraph to type in, and a chapter always has one.
    static func normalized(_ blocks: [Studio2Block]) -> [Studio2Block] {
        let blocks = upgraded(blocks)
        var out: [Studio2Block] = []
        for (index, block) in blocks.enumerated() {
            if case .text(var paragraph) = block {
                paragraph.runs = Studio2EditorRuns.normalize(paragraph.runs)
                out.append(.text(paragraph))
            } else {
                out.append(block)
                let next = index + 1 < blocks.count ? blocks[index + 1] : nil
                if next.flatMap(paragraph) == nil { out.append(emptyParagraph()) }
            }
        }
        if out.isEmpty { out.append(emptyParagraph()) }
        return out
    }

    static func segments(_ blocks: [Studio2Block]) -> [Studio2EditorSegment] {
        var out: [Studio2EditorSegment] = []
        var index = 0
        while index < blocks.count {
            if paragraph(blocks[index]) != nil {
                var end = index
                while end < blocks.count, paragraph(blocks[end]) != nil { end += 1 }
                out.append(Studio2EditorSegment(kind: .text, range: index..<end))
                index = end
            } else {
                out.append(Studio2EditorSegment(kind: .block, range: index..<(index + 1)))
                index += 1
            }
        }
        return out
    }

    /// Text view location ↔ (paragraph, offset). Paragraphs are joined by one newline each.
    static func locate(_ paragraphs: [Studio2Paragraph], location: Int) -> (paragraph: Int, offset: Int) {
        var start = 0
        for (index, paragraph) in paragraphs.enumerated() {
            let len = Studio2EditorRuns.length(paragraph)
            if location <= start + len || index == paragraphs.count - 1 {
                return (index, max(0, min(len, location - start)))
            }
            start += len + 1
        }
        return (0, 0)
    }

    static func location(_ paragraphs: [Studio2Paragraph], paragraph: Int, offset: Int) -> Int {
        var start = 0
        for index in 0..<min(paragraph, paragraphs.count) {
            start += Studio2EditorRuns.length(paragraphs[index]) + 1
        }
        return start + offset
    }

    /// Splits the paragraph at the caret and puts `block` between the halves. The half before is dropped when it
    /// is empty; the half after always stays as the line to keep typing in. Returns the blocks and the new index.
    static func insert(_ block: Studio2Block, in blocks: [Studio2Block], at caret: Studio2EditorCaret) -> ([Studio2Block], Int) {
        var blocks = blocks
        guard blocks.indices.contains(caret.block), let paragraph = paragraph(blocks[caret.block]) else {
            blocks.append(block)
            let normalizedBlocks = normalized(blocks)
            return (normalizedBlocks, blocks.count - 1)
        }
        let (head, tail) = Studio2EditorRuns.split(paragraph.runs, at: caret.offset)
        var replacement: [Studio2Block] = []
        if !head.isEmpty { replacement.append(.text(Studio2Paragraph(style: paragraph.style, runs: head))) }
        replacement.append(block)
        replacement.append(.text(Studio2Paragraph(style: paragraph.style, runs: tail)))
        blocks.replaceSubrange(caret.block...caret.block, with: replacement)
        let index = caret.block + (head.isEmpty ? 0 : 1)
        return (normalized(blocks), index)
    }

    /// A place chip and a space at the caret. Returns the blocks and the caret after the space.
    static func insertPlace(_ name: String, in blocks: [Studio2Block], at caret: Studio2EditorCaret) -> ([Studio2Block], Studio2EditorCaret) {
        var blocks = blocks
        guard blocks.indices.contains(caret.block), var paragraph = paragraph(blocks[caret.block]) else { return (blocks, caret) }
        let (head, tail) = Studio2EditorRuns.split(paragraph.runs, at: caret.offset)
        var chip = Studio2Run(name)
        chip.isPlace = true
        var space = Studio2Run(" ")
        if let mark = head.last, !mark.isPlace {
            space.bold = mark.bold
            space.italic = mark.italic
        }
        paragraph.runs = Studio2EditorRuns.normalize(head + [chip, space] + tail)
        blocks[caret.block] = .text(paragraph)
        return (blocks, Studio2EditorCaret(block: caret.block, offset: caret.offset + 2))
    }

    /// Joins the paragraph at `index` onto the paragraph before it. Returns the caret at the join.
    static func merge(_ blocks: [Studio2Block], at index: Int) -> ([Studio2Block], Studio2EditorCaret)? {
        guard index > 0, blocks.indices.contains(index),
              let previous = paragraph(blocks[index - 1]), let current = paragraph(blocks[index]) else { return nil }
        var blocks = blocks
        let offset = Studio2EditorRuns.length(previous)
        blocks[index - 1] = .text(Studio2Paragraph(style: previous.style, runs: Studio2EditorRuns.normalize(previous.runs + current.runs)))
        blocks.remove(at: index)
        return (blocks, Studio2EditorCaret(block: index - 1, offset: offset))
    }

    /// Removes a block (not a paragraph). An empty paragraph left right after it goes too when text precedes it.
    /// Returns the blocks and where the caret goes.
    static func remove(_ blocks: [Studio2Block], at index: Int) -> ([Studio2Block], Studio2EditorCaret) {
        var blocks = blocks
        guard blocks.indices.contains(index), paragraph(blocks[index]) == nil else {
            return (blocks, Studio2EditorCaret(block: 0, offset: 0))
        }
        blocks.remove(at: index)
        if index > 0, let before = paragraph(blocks[index - 1]) {
            if blocks.indices.contains(index), let after = paragraph(blocks[index]), after.runs.isEmpty {
                blocks.remove(at: index)
            }
            return (normalized(blocks), Studio2EditorCaret(block: index - 1, offset: Studio2EditorRuns.length(before)))
        }
        let normalizedBlocks = normalized(blocks)
        return (normalizedBlocks, Studio2EditorCaret(block: min(index, normalizedBlocks.count - 1), offset: 0))
    }

    static func setStyle(_ style: Studio2Paragraph.Style, in blocks: [Studio2Block], at indices: [Int]) -> [Studio2Block] {
        var blocks = blocks
        for index in indices where blocks.indices.contains(index) {
            if case .text(var paragraph) = blocks[index] {
                paragraph.style = style
                blocks[index] = .text(paragraph)
            }
        }
        return blocks
    }

    /// One field holding several entries ("三下、3") → the entries.
    static func splitList(_ raw: [String]) -> [String] {
        raw.joined(separator: "、")
            .split(whereSeparator: { "、,，;；/\n".contains($0) })
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    /// The list mark and the indent are text at the start of the line until the draft has fields for them
    /// (see the PR's "Needs from the draft").
    static let listMark = "• "
    static let indentMark = "\u{3000}\u{3000}"
    static let divider = "⁂"

    /// Adds `mark` at the start of every paragraph in `indices`, or removes it when all of them have it.
    static func toggleLeading(_ mark: String, in blocks: [Studio2Block], at indices: [Int]) -> [Studio2Block] {
        var blocks = blocks
        let targets = indices.filter { blocks.indices.contains($0) && paragraph(blocks[$0]) != nil }
        let allHave = !targets.isEmpty && targets.allSatisfy { index in
            paragraph(blocks[index]).map { leadingText($0).hasPrefix(mark) } ?? false
        }
        for index in targets {
            guard var paragraph = paragraph(blocks[index]) else { continue }
            if allHave {
                paragraph.runs = Studio2EditorRuns.split(paragraph.runs, at: mark.utf16.count).after
            } else {
                paragraph.runs = Studio2EditorRuns.normalize([Studio2Run(mark)] + paragraph.runs)
            }
            blocks[index] = .text(paragraph)
        }
        return blocks
    }

    static func leadingText(_ paragraph: Studio2Paragraph) -> String {
        var text = ""
        for run in paragraph.runs {
            if run.isPlace { break }
            text += run.text
        }
        return text
    }

    /// The first place chip in the chapter's text, used when the chapter has no place yet.
    static func firstPlaceName(_ blocks: [Studio2Block]) -> String? {
        for block in blocks {
            if let paragraph = paragraph(block), let run = paragraph.runs.first(where: { $0.isPlace }) { return run.text }
        }
        return nil
    }

    /// The empty block the menu inserts for `kind` (nil for a place, which is a chip in the text, and for gameplay,
    /// which opens the template list first).
    static func block(for kind: Studio2EditorInsert, speaker: String) -> Studio2Block? {
        switch kind {
        case .place, .game: return nil
        case .fork: return .fork([Studio2Choice(), Studio2Choice()])
        case .dialogue: return .dialogue(speaker: speaker, line: "")
        case .clue: return .clue(title: "", body: "")
        }
    }
}

// MARK: - Arrival

/// Where the editor opens when another page sends the author to a spot: studio2-versions (去改这一句: `quote`,
/// `start`, `length`) or studio2-results (改这一章: `focus`).
enum Studio2EditorArrival {
    struct Match: Equatable {
        var block: Int
        /// Display offset and length (a place chip is one character).
        var offset: Int
        var length: Int
    }

    enum Focus: String {
        /// The chapter's first text (studio2-results 改这一章 · story): the cursor goes there.
        case story
        case question, hint, place, game
    }

    /// The chapter's first paragraph with text, or its first paragraph when none has text yet.
    static func firstText(in blocks: [Studio2Block]) -> Int? {
        let paragraphs = blocks.indices.filter { Studio2EditorDocument.paragraph(blocks[$0]) != nil }
        return paragraphs.first { index in
            Studio2EditorDocument.paragraph(blocks[index]).map { !$0.runs.isEmpty } ?? false
        } ?? paragraphs.first
    }

    /// The quote in the chapter's text. When it occurs more than once, `start` (its UTF-16 position in the
    /// chapter's text, paragraphs joined by a newline, chips as their names) picks the nearest one. Nil when the
    /// quote is no longer there.
    static func find(_ quote: String, near start: Int?, in blocks: [Studio2Block]) -> Match? {
        guard !quote.isEmpty else { return nil }
        var best: (match: Match, distance: Int)?
        var base = 0
        for (index, block) in blocks.enumerated() {
            guard case .text(let paragraph) = block else { continue }
            let plain = paragraph.runs.map(\.text).joined() as NSString
            var from = 0
            while from < plain.length {
                let found = plain.range(of: quote, options: [], range: NSRange(location: from, length: plain.length - from))
                if found.location == NSNotFound { break }
                let lower = display(paragraph.runs, found.location)
                let upper = display(paragraph.runs, found.location + found.length)
                let match = Match(block: index, offset: lower, length: upper - lower)
                let distance = start.map { abs(base + found.location - $0) } ?? 0
                if best == nil || distance < best!.distance { best = (match, distance) }
                if start == nil { return match }
                from = found.location + 1
            }
            base += plain.length + 1
        }
        return best?.match
    }

    /// Plain (chip names spelled out) UTF-16 position → display position.
    static func display(_ runs: [Studio2Run], _ position: Int) -> Int {
        var plain = 0
        var shown = 0
        for run in runs {
            let length = run.text.utf16.count
            if position <= plain + length {
                if run.isPlace { return shown + (position > plain ? 1 : 0) }
                return shown + (position - plain)
            }
            plain += length
            shown += Studio2EditorRuns.length(run)
        }
        return shown
    }

    /// The first block for a results-page focus, and the field that takes the cursor (nil = scroll only).
    static func target(_ focus: Focus, in blocks: [Studio2Block]) -> (block: Int, field: Int?)? {
        switch focus {
        case .story:
            // Text is a text view, not a block field: the page puts the caret at its start.
            return firstText(in: blocks).map { ($0, nil) }
        case .question, .hint, .game:
            // Questions and hints live in the gameplay template now, which is not edited here: scroll to the
            // chapter's first gameplay card.
            let index = blocks.firstIndex { block in
                if case .game = block { return true }
                return false
            }
            return index.map { ($0, nil) }
        case .place:
            let index = blocks.firstIndex { block in
                switch block {
                case .placeGate: return true
                case .text(let paragraph): return paragraph.runs.contains(where: \.isPlace)
                default: return false
                }
            }
            return index.map { ($0, nil) }
        }
    }
}

// MARK: - Undo

/// Snapshots for the top bar's undo. Typing within `window` seconds of the last snapshot joins it, so one undo
/// takes back a burst of typing; every insert, delete, style or move is its own step.
struct Studio2EditorHistory<Value: Equatable> {
    var limit = 100
    var window: TimeInterval = 0.8
    private(set) var stack: [Value] = []
    private var lastTyping: Date?

    var canUndo: Bool { !stack.isEmpty }

    mutating func record(_ before: Value, at now: Date = Date(), typing: Bool) {
        if typing, let last = lastTyping, now.timeIntervalSince(last) < window {
            lastTyping = now
            return
        }
        if stack.last != before { stack.append(before) }
        if stack.count > limit { stack.removeFirst(stack.count - limit) }
        lastTyping = typing ? now : nil
    }

    mutating func undo() -> Value? {
        lastTyping = nil
        return stack.popLast()
    }

    mutating func clear() {
        stack.removeAll()
        lastTyping = nil
    }
}

// MARK: - Story flow

struct Studio2EditorFlowRow: Equatable, Identifiable {
    struct Branch: Equatable {
        var label: String
        /// 1-based chapter number, nil for a chapter not written yet.
        var target: Int?
    }

    var id: String
    var number: Int
    var title: String
    var place: String?
    var words: Int
    var unfinished: Bool
    var forks: [[Branch]]
}

enum Studio2EditorFlow {
    static func rows(_ draft: Studio2Draft) -> [Studio2EditorFlowRow] {
        let numbers: [String: Int] = Dictionary(draft.chapters.enumerated().map { ($1.id, $0 + 1) }, uniquingKeysWith: { first, _ in first })
        return draft.chapters.enumerated().map { index, chapter in
            let words = Studio2EditorCount.count(chapter)
            let place = chapter.place?.name
            let forks: [[Studio2EditorFlowRow.Branch]] = chapter.blocks.compactMap { block in
                guard case .fork(let choices) = block else { return nil }
                return choices.map { Studio2EditorFlowRow.Branch(label: $0.label, target: $0.chapterID.flatMap { numbers[$0] }) }
            }
            return Studio2EditorFlowRow(
                id: chapter.id, number: index + 1, title: chapter.title, place: place, words: words,
                unfinished: place == nil || words == Studio2EditorCount.count(chapter.title), forks: forks
            )
        }
    }

    /// `Array.move(fromOffsets:toOffset:)` without SwiftUI, for List's onMove.
    static func move(_ chapters: [Studio2Chapter], from source: IndexSet, to destination: Int) -> [Studio2Chapter] {
        let moving = source.sorted().filter { chapters.indices.contains($0) }.map { chapters[$0] }
        var rest: [Studio2Chapter] = []
        var insertAt = destination
        for (index, chapter) in chapters.enumerated() {
            if source.contains(index) {
                if index < destination { insertAt -= 1 }
            } else {
                rest.append(chapter)
            }
        }
        insertAt = max(0, min(insertAt, rest.count))
        rest.insert(contentsOf: moving, at: insertAt)
        return rest
    }

    /// The walk through the chapters' places in story order: `Studio2Place.routeMetres`, the one route length
    /// studio2 uses, so the flow and the test report agree.
    static func walkMetres(_ draft: Studio2Draft) -> Double {
        Studio2Place.routeMetres(draft.chapters.compactMap(\.place))
    }

    /// `4 章 · 3 个地点 · 步行约 1.5 公里`.
    static func summary(_ draft: Studio2Draft, en: Bool) -> String {
        let chapters = draft.chapters.count
        let places = Set(draft.chapters.compactMap { $0.place?.name }).count
        let km = (walkMetres(draft) / 100).rounded() / 10
        var parts = en ? ["\(chapters) chapters", "\(places) places"] : ["\(chapters) 章", "\(places) 个地点"]
        if km > 0 {
            let value = String(format: "%.1f", km)
            parts.append(en ? "about \(value) km on foot" : "步行约 \(value) 公里")
        }
        return parts.joined(separator: " · ")
    }

    /// `去第 3 章` / `去新的一章`.
    static func targetLabel(_ target: Int?, en: Bool) -> String {
        guard let target else { return en ? "To a new chapter" : "去新的一章" }
        return en ? "To chapter \(target)" : "去第 \(target) 章"
    }
}
