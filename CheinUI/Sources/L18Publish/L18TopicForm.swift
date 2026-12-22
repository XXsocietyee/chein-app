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
        var chapters: [TopicEditorScreen.Chapter] = []
        for (index, row) in draft.chapters.enumerated() {
            // The stored key when the route has one, so the provider matches this row by id.
            let id = row.id.isEmpty ? "lc\(index)" : row.id
            var stops: [TopicEditorScreen.Stop] = []
            for (stopIndex, stop) in row.stops.enumerated() {
                stops.append(TopicEditorScreen.Stop(id: stop.id.isEmpty ? "\(id)n\(stopIndex)" : stop.id, name: stop.name, addr: stop.address, game: "",
                                                    desc: stop.about, visit: stop.minutes, radius: 300, photos: 1))
            }
            let text = TopicEditorScreen.Block(id: id + "-b", type: "text", text: row.story, node: "", playing: false, img: 0)
            chapters.append(TopicEditorScreen.Chapter(id: id, title: row.title, story: row.story, outro: "", reward: row.reward,
                                                      hostUnlock: false, ending: false, need: "all", minStops: max(1, stops.count),
                                                      opening: false, audio: false, cover: nil, nodes: stops, blocks: [text]))
        }
        form.chapters = chapters
        var tickets: [TopicEditorScreen.Ticket] = []
        for (index, row) in draft.tickets.enumerated() {
            let price: Int = Int((Double(row.price) ?? 0).rounded(.down))
            tickets.append(TopicEditorScreen.Ticket(id: row.id.isEmpty ? "lt\(index)" : row.id, name: row.name, price: max(0, price), stock: Int(row.stock) ?? 0,
                                                    child: false, saleStart: row.saleStart, saleEnd: row.saleEnd, note: row.note))
        }
        form.tickets = tickets
        return form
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
