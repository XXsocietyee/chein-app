import Foundation

/// publish-topic's form as it is kept in a saved draft: everything the page shows, except the publisher's real name and
/// ID number (never saved: they are typed again or read from the registration status).
enum L18TopicForm {
    static let version = 1

    private struct Archive: Codable {
        var version: Int
        var form: TopicEditorScreen.Draft
    }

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
        return cleared(archive.form)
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
                                                    desc: stop.about, visit: stop.minutes, radius: 300, photos: 1,
                                                    latitude: stop.latitude, longitude: stop.longitude, countryCode: stop.countryCode,
                                                    templateID: stop.templateID, templateMinutes: stop.templateID == nil ? nil : stop.minutes))
            }
            let flow: [TopicEditorScreen.Block] = Self.blocks(row, chapterID: id, stops: stops, chapterIDs: chapterIDs)
            // A stored story flow comes back whole as blocks (its 开场白 is the first paragraph); a plain story is one paragraph.
            let story: String = flow.isEmpty ? row.story : ""
            let blocks: [TopicEditorScreen.Block] = flow.isEmpty
                ? [TopicEditorScreen.Block(id: id + "-b", type: "text", text: row.story, node: "", playing: false, img: 0)]
                : flow
            chapters.append(TopicEditorScreen.Chapter(id: id, title: row.title, story: story, outro: "", reward: row.reward,
                                                      hostUnlock: false, ending: row.ending, need: "all", minStops: max(1, stops.count),
                                                      opening: row.opening, audio: false, cover: nil, nodes: stops, blocks: blocks))
        }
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
                block.speaker = item.speaker
                block.url = item.url
            case .divider:
                block.type = "divider"
            }
            out.append(block)
        }
        return out
    }

    /// A restored cloud draft: its rows take the stored keys by order, list by list, only where the lengths agree (the
    /// form was saved together with that stored state). Anything else keeps the page's ids and stays a new row.
    static func rekey(_ form: inout TopicEditorScreen.Draft, to stored: L18TopicDraft) {
        if form.chapters.count == stored.chapters.count {
            for index in form.chapters.indices {
                let row = stored.chapters[index]
                if !row.id.isEmpty { form.chapters[index].id = row.id }
                guard form.chapters[index].nodes.count == row.stops.count else { continue }
                for stop in form.chapters[index].nodes.indices where !row.stops[stop].id.isEmpty {
                    form.chapters[index].nodes[stop].id = row.stops[stop].id
                }
            }
        }
        if form.tickets.count == stored.tickets.count {
            for index in form.tickets.indices where !stored.tickets[index].id.isEmpty { form.tickets[index].id = stored.tickets[index].id }
        }
    }
}
