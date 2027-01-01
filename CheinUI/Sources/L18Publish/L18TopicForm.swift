import Foundation
import CheinRoute

/// publish-topic's form as it is kept in a saved draft: everything the page shows, except the publisher's real name and
/// ID number (never saved: they are typed again or read from the registration status).
enum L18TopicForm {
    static let version = 1

    private struct Archive: Codable {
        var version: Int
        var form: TopicEditorScreen.Draft
    }

    static func newRouteID() -> String { UUID().uuidString.lowercased() }

    /// The form without the identity fields and without the save marker.
    static func cleared(_ form: TopicEditorScreen.Draft) -> TopicEditorScreen.Draft {
        var copy = form
        copy.realName = ""
        copy.idNo = ""
        copy.saved = ""
        return copy
    }

    static func archive(_ form: TopicEditorScreen.Draft) -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return (try? encoder.encode(Archive(version: version, form: cleared(form)))) ?? Data()
    }

    /// Nil when the data is missing, damaged or from another form version.
    static func restore(_ data: Data?) -> TopicEditorScreen.Draft? {
        guard let data, !data.isEmpty, let archive = try? JSONDecoder().decode(Archive.self, from: data),
              archive.version == version else { return nil }
        var form = cleared(archive.form)
        // An upload that was running when the draft was kept did not finish: it is failed now, and its file is gone.
        for chapter in form.chapters.indices {
            for block in form.chapters[chapter].blocks.indices where form.chapters[chapter].blocks[block].upload == "uploading" {
                form.chapters[chapter].blocks[block].upload = "failed"
            }
        }
        return form
    }

    /// A stored route (wire shape) as the page's form, for an existing route or a draft whose form can't be read back.
    static func seeded(_ draft: L18TopicDraft, base: TopicEditorScreen.Draft = TopicEditorScreen.Draft()) -> TopicEditorScreen.Draft {
        var form = base
        form.idents = []
        form.cast = []
        form.name = String(draft.name.prefix(30))
        form.desc = String(draft.about.prefix(200))
        form.cats = draft.categoryIDs.map { String($0) }
        form.coverV = draft.coverURL ?? ""
        form.coversH = draft.galleryURLs
        form.playMode = draft.freeExplore ? 2 : 1
        form.club = draft.clubID.map { String($0) } ?? ""
        form.startDate = draft.start
        form.endDate = draft.end
        form.recruitDate = draft.recruitDeadline
        // 招商截止 is asked only when the stored route has one (the wire has no separate merchant switch).
        form.merchantOpen = !draft.recruitDeadline.isEmpty
        let chapterIDs: [String] = draft.chapters.enumerated().map { $0.element.id.isEmpty ? "lc\($0.offset)" : $0.element.id }
        var chapters: [TopicEditorScreen.Chapter] = []
        for (index, row) in draft.chapters.enumerated() {
            // The stored key when the route has one, so the provider matches this row by id.
            let id = chapterIDs[index]
            var stops: [TopicEditorScreen.Stop] = []
            for (stopIndex, stop) in row.stops.enumerated() {
                stops.append(TopicEditorScreen.Stop(id: stop.id.isEmpty ? "\(id)n\(stopIndex)" : stop.id, name: stop.name, addr: stop.address, game: "",
                                                    desc: stop.about, visit: 0, radius: 300, photos: 0,
                                                    latitude: stop.latitude, longitude: stop.longitude, countryCode: stop.countryCode,
                                                    templateID: stop.templateID, templateMinutes: stop.templateID == nil ? nil : stop.minutes,
                                                    photoURL: stop.photoURL, timeZone: stop.timeZone,
                                                    storyOnly: row.blocks.first(where: { $0.kind == .node && $0.stopID == stop.id })?.locationRequired == false ? true : nil))
            }
            let flow: [TopicEditorScreen.Block] = Self.blocks(row, chapterID: id, stops: stops, chapterIDs: chapterIDs)
            // A stored story flow comes back whole as blocks (its 开场白 is the first paragraph); a plain story is one paragraph.
            // The flow's first paragraph is the 开场白: the chapter shows 剧情已写 and the wire sends it once.
            let opening: String = flow.first.flatMap { $0.type == "text" ? $0.text : nil } ?? ""
            let story: String = flow.isEmpty ? row.story : opening
            let blocks: [TopicEditorScreen.Block] = flow.isEmpty
                ? [TopicEditorScreen.Block(id: id + "-b", type: "text", text: row.story, node: "", playing: false, img: 0)]
                : flow
            chapters.append(TopicEditorScreen.Chapter(id: id, title: row.title, story: story, outro: "", reward: row.reward,
                                                      hostUnlock: false, ending: row.ending, need: "all", minStops: max(1, stops.count),
                                                      opening: row.opening, audio: false, cover: nil, nodes: stops, blocks: blocks,
                                                      atmosphere: row.atmosphere, castOn: row.castOn, castIds: row.castIds, voices: row.voices))
        }
        if let style = draft.storyStyle, let index = L18StoryEditing.styles.firstIndex(of: style) { form.lookStyle = index }
        if let palette = draft.storyPalette, let index = L18StoryEditing.palettes.firstIndex(of: palette) { form.lookPalette = index }
        form.storyMembers = draft.storyMembers
        form.storyCastEnabled = draft.storyCastEnabled
        form.chapters = chapters
        var tickets: [TopicEditorScreen.Ticket] = []
        for (index, row) in draft.tickets.enumerated() {
            let price: Int = Int((Double(row.price) ?? 0).rounded(.down))
            tickets.append(TopicEditorScreen.Ticket(id: row.id.isEmpty ? "lt\(index)" : row.id, name: row.name, price: max(0, price), stock: Int(row.stock) ?? 0,
                                                    child: false, saleStart: row.saleStart, saleEnd: row.saleEnd, note: row.note,
                                                    meetingPoint: row.meetingPoint))
        }
        form.tickets = tickets
        return form
    }

    /// The stored story flow as the page's blocks: a stop block names its stop (the page refers to stops by name), a
    /// fork's `chapter:<n>` points at that chapter's id. The reverse of `L18TopicWire.story`.
    static func blocks(_ row: L18TopicChapter, chapterID: String, stops: [TopicEditorScreen.Stop],
                       chapterIDs: [String]) -> [TopicEditorScreen.Block] {
        var out: [TopicEditorScreen.Block] = []
        for (index, item) in row.blocks.enumerated() {
            let id = "\(chapterID)-s\(index)"
            var block = TopicEditorScreen.Block(id: id, type: "text", text: "", node: "", playing: false, img: 0)
            switch item.kind {
            case .text:
                block.text = item.content
            case .node:
                block.type = "game"
                block.node = stops.first(where: { $0.id == item.stopID })?.name ?? ""
                block.stopID = item.stopID.isEmpty ? nil : item.stopID
            case .image:
                block.type = "image"
                block.url = item.url
            case .audio:
                block.type = "audio"
                block.url = item.url
            case .branch:
                block.type = "branch"
                block.text = item.content
                block.options = item.options.map { option in
                    var target: String = option.to
                    if option.to.hasPrefix("chapter:"), let position = Int(option.to.dropFirst("chapter:".count)),
                       position >= 1, position <= chapterIDs.count {
                        target = chapterIDs[position - 1]
                    }
                    return TopicEditorScreen.Fork(text: option.text, target: target)
                }
            case .line:
                block.type = "line"
                block.text = item.content
                block.replies = item.replies
                block.speaker = item.speaker
                block.url = item.url
            case .gallery, .dream:
                block.type = item.kind.rawValue
                block.layout = item.layout
                block.text = item.content
                block.images = item.images
            case .divider:
                block.type = "divider"
            }
            out.append(block)
        }
        return out
    }

    /// A restored cloud draft: its rows get the stored keys back. A row that already has a stored key keeps it. Any
    /// other row takes the key at its own place only when that stored row is not taken and holds the same content
    /// (chapter: title; stop: name and address; ticket: name and price). Everything else stays a new row.
    /// An opened route's stops carry only their template id: the title comes from the template list. Only stops
    /// without a title are filled, so a title the author sees is never replaced.
    static func templateTitles(_ chapters: [TopicEditorScreen.Chapter], rows: [Studio2GameRef]) -> [TopicEditorScreen.Chapter] {
        var titles: [Int: String] = [:]
        for row in rows where titles[row.templateID] == nil { titles[row.templateID] = row.title }
        var out = chapters
        for c in out.indices {
            for s in out[c].nodes.indices where out[c].nodes[s].game.isEmpty {
                if let id = out[c].nodes[s].templateID, let title = titles[id], !title.isEmpty { out[c].nodes[s].game = title }
            }
        }
        return out
    }

    static func rekey(_ form: inout TopicEditorScreen.Draft, to stored: L18TopicDraft) {
        let earlier: [String] = form.chapters.map(\.id)
        let chapterKeys: Set<String> = Set(stored.chapters.map(\.id).filter { !$0.isEmpty })
        var takenChapters: Set<String> = Set(form.chapters.map(\.id)).intersection(chapterKeys)
        let stopKeys: Set<String> = Set(stored.chapters.flatMap { $0.stops.map(\.id) }.filter { !$0.isEmpty })
        var takenStops: Set<String> = Set(form.chapters.flatMap { $0.nodes.map(\.id) }).intersection(stopKeys)
        for index in form.chapters.indices {
            if !chapterKeys.contains(form.chapters[index].id), index < stored.chapters.count {
                let row = stored.chapters[index]
                if !row.id.isEmpty, !takenChapters.contains(row.id), row.title == form.chapters[index].title {
                    form.chapters[index].id = row.id
                    takenChapters.insert(row.id)
                }
            }
            // Stops match against the stored chapter with this chapter's key (or the one at its place).
            let storedChapter: L18TopicChapter? = stored.chapters.first { $0.id == form.chapters[index].id }
                ?? (index < stored.chapters.count ? stored.chapters[index] : nil)
            guard let storedChapter else { continue }
            for stop in form.chapters[index].nodes.indices where !stopKeys.contains(form.chapters[index].nodes[stop].id) {
                guard stop < storedChapter.stops.count else { continue }
                let row = storedChapter.stops[stop]
                let page = form.chapters[index].nodes[stop]
                if !row.id.isEmpty, !takenStops.contains(row.id), row.name == page.name, row.address == page.addr {
                    form.chapters[index].nodes[stop].id = row.id
                    for bi in form.chapters[index].blocks.indices where form.chapters[index].blocks[bi].stopID == page.id {
                        form.chapters[index].blocks[bi].stopID = row.id
                    }
                    if let old = L18StoryEditing.station(page.id), let new = L18StoryEditing.station(row.id),
                       var voices = form.chapters[index].voices {
                        for i in voices.indices where voices[i].nodeId == old { voices[i].nodeId = new }
                        form.chapters[index].voices = voices
                    }
                    takenStops.insert(row.id)
                }
            }
        }
        // A fork names its chapter by id: it follows the chapter's new one.
        let moved: [String: String] = Dictionary(zip(earlier, form.chapters.map(\.id)), uniquingKeysWith: { (first: String, _: String) in first })
        for index in form.chapters.indices {
            for block in form.chapters[index].blocks.indices {
                for option in form.chapters[index].blocks[block].options.indices {
                    if let target = moved[form.chapters[index].blocks[block].options[option].target] {
                        form.chapters[index].blocks[block].options[option].target = target
                    }
                }
            }
        }
        let ticketKeys: Set<String> = Set(stored.tickets.map(\.id).filter { !$0.isEmpty })
        var takenTickets: Set<String> = Set(form.tickets.map(\.id)).intersection(ticketKeys)
        for index in form.tickets.indices where !ticketKeys.contains(form.tickets[index].id) {
            guard index < stored.tickets.count else { continue }
            let row = stored.tickets[index]
            if !row.id.isEmpty, !takenTickets.contains(row.id), row.name == form.tickets[index].name,
               row.price == String(form.tickets[index].price) {
                form.tickets[index].id = row.id
                takenTickets.insert(row.id)
            }
        }
    }
}

/// The route id kept in a saved page (`L18TopicForm.archive`), read without the rest of the form. Nil for a page
/// without one (older pages) or data that is not a page.
public enum L18TopicPage {
    private struct Probe: Decodable {
        struct Form: Decodable { var routeID: String? }
        var form: Form
    }

    public static func routeID(_ page: Data?) -> String? {
        guard let page, !page.isEmpty, let probe = try? JSONDecoder().decode(Probe.self, from: page),
              let id = probe.form.routeID, !id.isEmpty else { return nil }
        return id
    }
}
