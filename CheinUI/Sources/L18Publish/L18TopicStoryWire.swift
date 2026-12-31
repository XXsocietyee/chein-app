import CheinDesign
import CheinRoute
import Foundation

// publish-topic · 故事流 → wire. Every block of the page maps to one `L18TopicStoryBlock` (the app turns it into a
// `ProjectEditBlock` of the same kind, in order). A block that can not be sent yet becomes a gap that the page shows
// before sending; nothing is dropped in silence.

/// One 故事流 block in wire shape. `kind` names the `ProjectEditBlock.Kind` it becomes.
public struct L18TopicStoryBlock: Sendable, Equatable {
    public enum Kind: String, Sendable, Equatable, CaseIterable {
        case text, node, image, audio, branch, line, divider, gallery, dream
    }

    public struct Option: Sendable, Equatable {
        public var text: String
        /// `continue`, `end` or `chapter:<n>`.
        public var to: String

        public init(text: String, to: String = "continue") {
            self.text = text
            self.to = to
        }
    }

    public var layout: Int?
    public var images: [L18StoryPhoto] = []
    public var replies: [String] = []
    public var kind: Kind
    /// Paragraph text, branch question, or dialogue line.
    public var content: String
    /// Node blocks: the `L18TopicStop.id` they place in the flow.
    public var stopID: String
    /// Image / audio: the uploaded URL.
    public var url: String
    /// Dialogue speaker.
    public var speaker: String
    /// Branch options (2–3).
    public var options: [Option]
    /// Node blocks: `false` for a 序章 story game (played without reaching a place); nil = the default (a place).
    public var locationRequired: Bool?

    public init(kind: Kind, content: String = "", stopID: String = "", url: String = "", speaker: String = "", options: [Option] = [],
                locationRequired: Bool? = nil) {
        self.kind = kind
        self.content = content
        self.stopID = stopID
        self.url = url
        self.speaker = speaker
        self.options = options
        self.locationRequired = locationRequired
    }
}

/// Why a part of the page can not be sent yet. Shown in the page's 还有 N 项未填 list.
enum L18TopicGap: Equatable {
    case imageNotUploaded(chapter: Int)
    case audioNotUploaded(chapter: Int)
    case branchOptions(chapter: Int)
    /// A fork option leads to a chapter the route no longer has (or to its own chapter).
    case forkTarget(chapter: Int)
    case dialogueSpeaker(chapter: Int)
    case unsupportedBlock(chapter: Int)
    /// 自由探索 chapters carry text and stops only.
    case freeExploreBlock(chapter: Int)
    /// A 玩法 block names a stop the chapter no longer has.
    case staleStop(chapter: Int)
    /// The same stop placed twice in one flow.
    case repeatedStop(chapter: Int)
    case stopLocation(chapter: Int, stop: String)
    case templateMissing(chapter: Int, stop: String)
    case templateUnconfirmed(chapter: Int, stop: String)
    case mixedCountries
    /// 序章 must be the first chapter.
    case openingFirst(chapter: Int)
    /// A 序章 stop is a story game: a gameplay template and no place.
    case openingTemplate(chapter: Int, stop: String)
    case openingPlace(chapter: Int, stop: String)
    /// A 结局 chapter has no stops; a route has at most one (no ending conditions on this page).
    case endingStops(chapter: Int)
    case oneEnding
    /// 自由探索 has no 序章 or 结局.
    case freeExploreBookend(chapter: Int)
    case meetingPoint(ticket: String)
    /// 通行证 routes are city routes (the server refuses a self-play price on 自由探索).
    case passCityOnly
    /// The end of sale is the route's end; it must lie after now.
    case passSaleEnd

    /// The page's issue key (where 去填写 goes).
    var key: String {
        switch self {
        case .meetingPoint: return "tickets"
        case .passSaleEnd: return "dates"
        case .passCityOnly: return "detail"
        default: return "chapters"
        }
    }

    func label(chapterTitle: (Int) -> CheinCopy) -> CheinCopy {
        switch self {
        case .imageNotUploaded(let ci):
            let t = chapterTitle(ci)
            return CheinCopy(zh: "\(t.zh) 的图片未上传", en: "\(t.en): image not uploaded")
        case .audioNotUploaded(let ci):
            let t = chapterTitle(ci)
            return CheinCopy(zh: "\(t.zh) 的音频未上传", en: "\(t.en): audio not uploaded")
        case .branchOptions(let ci):
            let t = chapterTitle(ci)
            return CheinCopy(zh: "\(t.zh) 的分支未填写完整", en: "\(t.en): branch incomplete")
        case .forkTarget(let ci):
            let t = chapterTitle(ci)
            return CheinCopy(zh: "\(t.zh) 的分支指向的章节已删除", en: "\(t.en): branch leads to a deleted chapter")
        case .dialogueSpeaker(let ci):
            let t = chapterTitle(ci)
            return CheinCopy(zh: "\(t.zh) 的对白缺少角色", en: "\(t.en): dialogue speaker missing")
        case .unsupportedBlock(let ci):
            let t = chapterTitle(ci)
            return CheinCopy(zh: "\(t.zh) 含不支持的内容", en: "\(t.en): unsupported content")
        case .freeExploreBlock(let ci):
            let t = chapterTitle(ci)
            return CheinCopy(zh: "\(t.zh) 仅支持文字和节点", en: "\(t.en): text and stops only")
        case .staleStop(let ci):
            let t = chapterTitle(ci)
            return CheinCopy(zh: "\(t.zh) 的玩法节点已删除", en: "\(t.en): game stop deleted")
        case .repeatedStop(let ci):
            let t = chapterTitle(ci)
            return CheinCopy(zh: "\(t.zh) 的节点重复", en: "\(t.en): repeated stop")
        case .stopLocation(_, let stop):
            return CheinCopy(zh: "「\(stop)」缺少地点", en: "“\(stop)”: location missing")
        case .templateMissing(_, let stop):
            return CheinCopy(zh: "「\(stop)」的玩法模板不可用", en: "“\(stop)”: gameplay template unavailable")
        case .templateUnconfirmed(_, let stop):
            return CheinCopy(zh: "「\(stop)」的玩法模板未确认", en: "“\(stop)”: gameplay template not confirmed")
        case .openingFirst(let ci):
            let t = chapterTitle(ci)
            return CheinCopy(zh: "\(t.zh) 须为第一章", en: "\(t.en) must be the first chapter")
        case .openingTemplate(_, let stop):
            return CheinCopy(zh: "「\(stop)」需要玩法模板", en: "“\(stop)”: gameplay template required")
        case .openingPlace(_, let stop):
            return CheinCopy(zh: "「\(stop)」在序章中不设地点", en: "“\(stop)”: no location in the prologue")
        case .endingStops(let ci):
            let t = chapterTitle(ci)
            return CheinCopy(zh: "\(t.zh) 为结局，不设节点", en: "\(t.en) is an ending and has no stops")
        case .oneEnding:
            return CheinCopy(zh: "仅可设置一个结局", en: "Only one ending is allowed")
        case .freeExploreBookend(let ci):
            let t = chapterTitle(ci)
            return CheinCopy(zh: "\(t.zh)：自由探索不设序章和结局", en: "\(t.en): free exploration has no prologue or ending")
        case .mixedCountries:
            return CheinCopy(zh: "地点须在同一国家或地区", en: "All locations must be in one country or region")
        case .passCityOnly:
            return CheinCopy(zh: "通行证路线须为城市路线", en: "A pass route must be a city route")
        case .passSaleEnd:
            return CheinCopy(zh: "结束日期须晚于现在", en: "End date must be later than now")
        case .meetingPoint(let ticket):
            return CheinCopy(zh: "「\(ticket)」缺少集合地点", en: "“\(ticket)”: meeting point missing")
        }
    }
}

enum L18TopicWire {
    /// The stops of one chapter, page order. Coordinates and country only come from a picked place.
    static func stops(_ chapter: TopicEditorScreen.Chapter) -> [L18TopicStop] {
        chapter.nodes.map { stop in
            // A 序章 stop is played where the player is: it never carries a place.
            let picked = !chapter.opening && stop.storyOnly != true && L18TopicPlaces.usable(latitude: stop.latitude, longitude: stop.longitude)
            return L18TopicStop(name: stop.name, address: stop.addr, about: stop.desc,
                                minutes: minutes(stop), id: stop.id,
                                latitude: picked ? stop.latitude : nil, longitude: picked ? stop.longitude : nil,
                                countryCode: picked ? L18PublishPlace.normalizedCountry(stop.countryCode) : nil,
                                templateID: (stop.templateID ?? 0) > 0 ? stop.templateID : nil,
                                photoURL: stop.photoURL.flatMap { $0.isEmpty ? nil : $0 },
                                timeZone: picked ? stop.timeZone : nil)
        }
    }

    /// `nodeTime`: the chosen template's own length when the server has one, else 30 (the contract always sends the
    /// field). `visit` is the visit method, never a duration.
    static func minutes(_ stop: TopicEditorScreen.Stop) -> Int {
        if let value = stop.templateMinutes, value > 0 { return value }
        return 30
    }

    /// The chapter's 开场白 plus its blocks, in order, and what can not be sent yet.
    /// A 玩法 block names its stop by the stop's name (the page's own reference); it maps to that stop's id.
    /// `chapterIDs` are the route's chapter ids in order: a fork to another chapter is sent as `chapter:<position>`
    /// (1-based, MP fabu `opt.to`), so moving chapters keeps it pointing at the same one.
    static func story(_ chapter: TopicEditorScreen.Chapter, index: Int, chapterIDs: [String] = []) -> (blocks: [L18TopicStoryBlock], gaps: [L18TopicGap]) {
        var blocks: [L18TopicStoryBlock] = []
        var gaps: [L18TopicGap] = []
        func gap(_ value: L18TopicGap) { if !gaps.contains(value) { gaps.append(value) } }
        let opening: String = chapter.story.trimmingCharacters(in: .whitespacesAndNewlines)
        let firstText: String? = chapter.blocks.first.flatMap { $0.type == "text" ? $0.text.trimmingCharacters(in: .whitespacesAndNewlines) : nil }
        // The first paragraph repeats the 开场白: send it once. A draft kept by an older build may hold only its first
        // letters as the 开场白.
        if !opening.isEmpty, firstText?.hasPrefix(opening) != true {
            blocks.append(L18TopicStoryBlock(kind: .text, content: chapter.story))
        }
        var placed: Set<String> = []
        for block in chapter.blocks {
            switch block.type {
            case "text":
                // An empty paragraph carries nothing (the editor removes it when it loses focus).
                if block.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { continue }
                blocks.append(L18TopicStoryBlock(kind: .text, content: block.text))
            case "game":
                // By the stop's id when the block has one and that stop still carries the block's name, else by name.
                let byID: TopicEditorScreen.Stop? = block.stopID.flatMap { id in chapter.nodes.first { $0.id == id && $0.name == block.node } }
                guard let stop = byID ?? chapter.nodes.first(where: { $0.name == block.node }) else {
                    gap(.staleStop(chapter: index))
                    continue
                }
                guard placed.insert(stop.id).inserted else {
                    gap(.repeatedStop(chapter: index))
                    continue
                }
                blocks.append(L18TopicStoryBlock(kind: .node, stopID: stop.id, locationRequired: chapter.opening || stop.storyOnly == true ? false : nil))
            case "image":
                let url = block.url.trimmingCharacters(in: .whitespacesAndNewlines)
                if url.isEmpty { gap(.imageNotUploaded(chapter: index)) }
                blocks.append(L18TopicStoryBlock(kind: .image, url: url))
            case "audio":
                let url = block.url.trimmingCharacters(in: .whitespacesAndNewlines)
                if url.isEmpty { gap(.audioNotUploaded(chapter: index)) }
                blocks.append(L18TopicStoryBlock(kind: .audio, url: url))
            case "branch":
                var options: [L18TopicStoryBlock.Option] = []
                for fork in block.options {
                    guard let to = forkDestination(fork.target, chapterIDs: chapterIDs, current: index) else {
                        gap(.forkTarget(chapter: index))
                        options.append(L18TopicStoryBlock.Option(text: fork.text, to: "continue"))
                        continue
                    }
                    options.append(L18TopicStoryBlock.Option(text: fork.text, to: to))
                }
                if !forkComplete(block) { gap(.branchOptions(chapter: index)) }
                blocks.append(L18TopicStoryBlock(kind: .branch, content: block.text.trimmingCharacters(in: .whitespacesAndNewlines), options: options))
            case "dialogue", "line":
                if block.speaker.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { gap(.dialogueSpeaker(chapter: index)) }
                // `url` is the line's own `audioUrl` when the saved block had one.
                var line = L18TopicStoryBlock(kind: .line, content: block.text, url: block.url, speaker: block.speaker)
                line.replies = L18StoryEditing.replies(block.replies ?? [])
                blocks.append(line)
            case "gallery", "dream":
                let album = block.type == "dream"
                var group = L18TopicStoryBlock(kind: album ? .dream : .gallery, content: block.text)
                group.layout = album ? nil : L18StoryEditing.layout(block.layout ?? 1)
                group.images = block.images ?? []
                if group.images.isEmpty || group.images.count > (group.layout ?? 6) || group.images.contains(where: { $0.url.isEmpty }) {
                    gap(.imageNotUploaded(chapter: index))
                }
                blocks.append(group)
            case "divider":
                blocks.append(L18TopicStoryBlock(kind: .divider))
            default:
                gap(.unsupportedBlock(chapter: index))
            }
        }
        // 序章: every node block says it is a story game, so stops not in the flow are placed at the end here
        // (the editor would add them without that flag).
        if chapter.opening {
            for stop in chapter.nodes where !placed.contains(stop.id) {
                blocks.append(L18TopicStoryBlock(kind: .node, stopID: stop.id, locationRequired: false))
            }
        }
        return (blocks, gaps)
    }

    /// MP fabu 分支任务: one question (≤ 200), 2 or 3 options (each ≤ 40), every one filled. Lengths in UTF-16 units, as
    /// the stored story is read back (`ProjectEditRichStoryContract`): an emoji counts twice.
    static func forkComplete(_ block: TopicEditorScreen.Block) -> Bool {
        let question = block.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty, question.utf16.count <= 200, (2...3).contains(block.options.count) else { return false }
        return block.options.allSatisfy { fork in
            let text = fork.text.trimmingCharacters(in: .whitespacesAndNewlines)
            return !text.isEmpty && text.utf16.count <= 40
        }
    }

    /// `text` cut to at most `limit` UTF-16 units, never inside a character.
    static func clipped(_ text: String, utf16 limit: Int) -> String {
        var out: String = ""
        var used: Int = 0
        for character in text {
            let size: Int = character.utf16.count
            if used + size > limit { break }
            out.append(character)
            used += size
        }
        return out
    }

    /// `continue` / `end` as they are; a chapter id becomes `chapter:<1-based position>`. Nil when that chapter is gone
    /// or is the fork's own chapter.
    static func forkDestination(_ target: String, chapterIDs: [String], current: Int) -> String? {
        if target == "continue" || target == "end" { return target }
        guard let position = chapterIDs.firstIndex(of: target), position != current else { return nil }
        return "chapter:\(position + 1)"
    }

    /// 自由探索 sends one description: the 开场白 and every paragraph, in order. Anything else is a gap.
    static func freeExploreStory(_ chapter: TopicEditorScreen.Chapter, index: Int) -> (story: String, gaps: [L18TopicGap]) {
        let wire = story(chapter, index: index)
        var gaps: [L18TopicGap] = wire.gaps.filter {
            if case .staleStop = $0 { return false }
            if case .repeatedStop = $0 { return false }
            return true
        }
        if wire.blocks.contains(where: { $0.kind != .text && $0.kind != .node }) {
            gaps.removeAll()
            gaps.append(.freeExploreBlock(chapter: index))
        }
        let texts: [String] = wire.blocks.filter { $0.kind == .text }.map(\.content)
        return (texts.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines), gaps)
    }

    static func chapter(_ chapter: TopicEditorScreen.Chapter, index: Int, freeExplore: Bool, chapterIDs: [String] = []) -> L18TopicChapter {
        let reward = chapter.opening || chapter.ending ? "" : chapter.reward.trimmingCharacters(in: .whitespacesAndNewlines)
        if freeExplore {
            return L18TopicChapter(title: chapter.title, story: freeExploreStory(chapter, index: index).story,
                                   stops: stops(chapter), reward: reward)
        }
        let wire = story(chapter, index: index, chapterIDs: chapterIDs)
        let opening = wire.blocks.prefix(while: { $0.kind != .node }).filter { $0.kind == .text }.map(\.content)
        var row = L18TopicChapter(title: chapter.title,
                               story: opening.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines),
                               stops: stops(chapter), reward: reward, blocks: wire.blocks,
                               opening: chapter.opening && index == 0, ending: chapter.ending && !chapter.opening)
        row.atmosphere = chapter.atmosphere
        row.castOn = chapter.castOn
        row.castIds = chapter.castIds
        row.voices = chapter.voices ?? []
        return row
    }

    /// Country codes of the page's picked places, first appearance first (序章 stops carry none).
    static func placeCountries(_ chapters: [TopicEditorScreen.Chapter]) -> [String] {
        L18TopicDraft(name: "", about: "", categoryIDs: [], coverURL: nil, freeExplore: false, start: "", end: "", recruitDeadline: "",
                      chapters: chapters.map { L18TopicChapter(title: "", story: "", stops: stops($0)) }, tickets: []).stopCountryCodes
    }

    static func ticket(_ ticket: TopicEditorScreen.Ticket, freeExplore: Bool) -> L18TopicTicket {
        L18TopicTicket(name: ticket.name, price: String(ticket.price), stock: String(ticket.stock),
                       saleStart: ticket.saleStart, saleEnd: ticket.saleEnd, note: ticket.note,
                       meetingPoint: freeExplore ? "" : ticket.meetingPoint.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    /// Everything the live page must fix before sending: story blocks, stop locations, templates, country, meeting points.
    /// `pass`: a 通行证 route (no tickets are sent, so none is checked; `end` must lie after `now`).
    static func gaps(chapters: [TopicEditorScreen.Chapter], tickets: [TopicEditorScreen.Ticket], freeExplore: Bool,
                     templates: [Int: L18TopicTemplateCheck], pass: Bool = false, end: String = "", now: Date = Date()) -> [L18TopicGap] {
        var gaps: [L18TopicGap] = []
        func add(_ value: L18TopicGap) { if !gaps.contains(value) { gaps.append(value) } }
        var wireChapters: [L18TopicChapter] = []
        let ids: [String] = chapters.map { $0.id }
        for (ci, chapter) in chapters.enumerated() {
            let storyGaps = freeExplore ? freeExploreStory(chapter, index: ci).gaps : story(chapter, index: ci, chapterIDs: ids).gaps
            storyGaps.forEach(add)
            if freeExplore, chapter.opening || chapter.ending { add(.freeExploreBookend(chapter: ci)) }
            if chapter.opening, ci != 0 { add(.openingFirst(chapter: ci)) }
            if chapter.ending, !chapter.opening, !chapter.nodes.isEmpty { add(.endingStops(chapter: ci)) }
            for stop in chapter.nodes {
                let hasPlace = L18TopicPlaces.usable(latitude: stop.latitude, longitude: stop.longitude)
                if chapter.opening || stop.storyOnly == true {
                    if hasPlace { add(.openingPlace(chapter: ci, stop: stop.name)) }
                    if (stop.templateID ?? 0) <= 0 { add(.openingTemplate(chapter: ci, stop: stop.name)) }
                } else if !hasPlace {
                    add(.stopLocation(chapter: ci, stop: stop.name))
                }
                if let id = stop.templateID, id > 0 {
                    switch templates[id] ?? .unknown {
                    case .ready: break
                    case .missing: add(.templateMissing(chapter: ci, stop: stop.name))
                    case .unknown: add(.templateUnconfirmed(chapter: ci, stop: stop.name))
                    }
                } else if !stop.game.isEmpty {
                    // A title without a template id (sample pick): not something the server knows.
                    add(.templateUnconfirmed(chapter: ci, stop: stop.name))
                }
            }
            wireChapters.append(L18TopicChapter(title: chapter.title, story: "", stops: stops(chapter)))
        }
        let draft = L18TopicDraft(name: "", about: "", categoryIDs: [], coverURL: nil, freeExplore: freeExplore,
                                  start: "", end: "", recruitDeadline: "", chapters: wireChapters, tickets: [])
        if draft.mixedCountries { add(.mixedCountries) }
        if chapters.filter({ $0.ending && !$0.opening }).count > 1 { add(.oneEnding) }
        if pass {
            if freeExplore { add(.passCityOnly) }
            if !end.isEmpty, !L18TopicPass.saleEndIsAhead(end: end, now: now) { add(.passSaleEnd) }
        } else if !freeExplore {
            for ticket in tickets where ticket.meetingPoint.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                add(.meetingPoint(ticket: ticket.name))
            }
        }
        return gaps
    }
}

/// 故事流 audio as the mini-program uploads it (`chooseDocument` → `api/common/uploadOSS` with `fileType`, `fileName`
/// and the file): MP3, M4A or AAC, at most 10 MB (`TemplateAudioDocumentInspection`).
public enum L18TopicAudio {
    public static let maximumBytes = 10 * 1024 * 1024

    /// `mp3` / `m4a` / `aac` from the file name, nil for any other kind.
    public static func fileType(_ fileName: String) -> String? {
        let ext = (fileName as NSString).pathExtension.lowercased()
        return ["mp3", "m4a", "aac"].contains(ext) ? ext : nil
    }

    public static func mime(_ fileType: String) -> String {
        switch fileType {
        case "mp3": return "audio/mpeg"
        case "m4a": return "audio/mp4"
        default: return "audio/aac"
        }
    }

    public enum Refusal: Equatable, Sendable { case kind, size }

    /// Why a picked file can not be uploaded, nil when it can.
    public static func refusal(fileName: String, byteCount: Int) -> Refusal? {
        guard fileType(fileName) != nil else { return .kind }
        guard byteCount > 0, byteCount <= maximumBytes else { return .size }
        return nil
    }
}
