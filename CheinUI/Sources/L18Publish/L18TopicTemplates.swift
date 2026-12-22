import CheinRoute
import Foundation

// publish-topic · 玩法模板: a stop only picks one of the author's own gameplay templates (`api/template/my-list`,
// read through `l18Options(.templates)` like the activity form), or opens 创建玩法. Nothing of a template is edited here.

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

    /// The first stop title for each chosen id (used as the search keyword when the id is not in the loaded list).
    static func titles(_ chapters: [TopicEditorScreen.Chapter]) -> [Int: String] {
        var titles: [Int: String] = [:]
        for chapter in chapters {
            for stop in chapter.nodes {
                if let id = stop.templateID, id > 0, titles[id] == nil { titles[id] = stop.game }
            }
        }
        return titles
    }

    /// Checks one id against a list answer. `.loaded` / `.empty` are definite; `.failed` / `.loading` stay unknown.
    static func check(_ id: Int, in answer: CheinLoad<[L18PublishOption]>) -> L18TopicTemplateCheck {
        switch answer {
        case .loaded(let rows):
            return rows.contains(where: { $0.id == id }) ? .ready : .missing
        case .empty:
            return .missing
        case .failed, .loading:
            return .unknown
        }
    }

    /// Checks the ids that have no definite answer yet: first against `known` (the list the sheet loaded), then with a
    /// keyword search by the template's title (the list is paged on the server).
    @MainActor
    static func verify(ids: [Int], titles: [Int: String], known: [L18PublishOption]?, current: [Int: L18TopicTemplateCheck],
                       data: L18PublishData) async -> [Int: L18TopicTemplateCheck] {
        var next: [Int: L18TopicTemplateCheck] = [:]
        for id in ids {
            if let state = current[id], state != .unknown {
                next[id] = state
                continue
            }
            if let known, known.contains(where: { $0.id == id }) {
                next[id] = .ready
                continue
            }
            let keyword: String = titles[id]?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let answer: CheinLoad<[L18PublishOption]> = await data.l18Options(.templates(keyword: keyword))
            var state = check(id, in: answer)
            // A keyword answer without the id is definite only when the keyword was the template's own title.
            if state == .missing, keyword.isEmpty { state = .unknown }
            next[id] = state
        }
        return next
    }

    /// Local filter of the loaded list (title contains the query, case-insensitive).
    static func filter(_ rows: [L18PublishOption], query: String) -> [L18PublishOption] {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return rows }
        return rows.filter { $0.name.localizedCaseInsensitiveContains(text) }
    }

    /// A live row in the sheet's existing line layout (no sample facts: no minutes, players or difficulty).
    static func line(_ row: L18PublishOption) -> TopicEditorScreen.GameItem {
        TopicEditorScreen.GameItem(id: "t\(row.id)", title: row.name, sub: row.detail, cat: "", mins: 0, people: "", diff: "", uses: 0, cover: "")
    }
}
