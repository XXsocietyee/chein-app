import CheinDesign
import CheinRoute
import Foundation

// publish-topic · 玩法模板: a stop only picks one of the author's own gameplay templates (`Studio2TemplatesData`, every
// page of `api/template/my-list`, refused ones left out), or opens 创建玩法. Nothing of a template is edited here.

enum L18TopicTemplateCheck: Equatable {
    /// Found in the author's own list.
    case ready
    /// The list answered and the template is not in it (deleted, or no longer the author's).
    case missing
    /// Not checked yet, or the check failed: the page does not send until it is confirmed.
    case unknown
}

enum L18TopicTemplates {
    /// Every chosen template id on the page, sorted (the check task's identity).
    static func chosenIDs(_ chapters: [TopicEditorScreen.Chapter]) -> [Int] {
        var ids: Set<Int> = []
        for chapter in chapters {
            for stop in chapter.nodes {
                if let id = stop.templateID, id > 0 { ids.insert(id) }
            }
        }
        return ids.sorted()
    }

    /// Checks one id against the author's whole own list (`studio2Templates`, every page read). `.loaded` / `.empty`
    /// are definite; `.failed` / `.loading` stay unknown.
    static func check(_ id: Int, in answer: CheinLoad<[Studio2GameRef]>) -> L18TopicTemplateCheck {
        switch answer {
        case .loaded(let rows):
            return rows.contains(where: { $0.templateID == id }) ? .ready : .missing
        case .empty:
            return .missing
        case .failed, .loading:
            return .unknown
        }
    }

    /// Checks every id by id against one list answer; a definite answer already held is kept.
    static func verify(ids: [Int], answer: CheinLoad<[Studio2GameRef]>, current: [Int: L18TopicTemplateCheck]) -> [Int: L18TopicTemplateCheck] {
        var next: [Int: L18TopicTemplateCheck] = [:]
        for id in ids {
            let fresh = check(id, in: answer)
            next[id] = fresh == .unknown ? (current[id] ?? .unknown) : fresh
        }
        return next
    }

    /// Local filter of the loaded list (title contains the query, case-insensitive).
    static func filter(_ rows: [Studio2GameRef], query: String) -> [Studio2GameRef] {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return rows }
        return rows.filter { $0.title.localizedCaseInsensitiveContains(text) }
    }

    /// A live row in the sheet's existing line layout: the template's own picture, length and players when the server
    /// has them, nothing invented.
    static func line(_ row: Studio2GameRef) -> TopicEditorScreen.GameItem {
        TopicEditorScreen.GameItem(id: "t\(row.templateID)", title: row.title, sub: "", cat: "", mins: row.minutes ?? 0,
                                   people: row.players ?? "", diff: "", uses: 0, cover: row.cover ?? "")
    }

    /// The tag on a live row: 草稿 / 审核中 for the author's unfinished ones, 我的 otherwise.
    static func mark(_ row: Studio2GameRef) -> CheinCopy {
        switch row.status {
        case .draft: return CheinCopy(zh: "草稿", en: "Draft")
        case .review: return CheinCopy(zh: "审核中", en: "In review")
        case .ready: return CheinCopy(zh: "我的", en: "Mine")
        }
    }
}
