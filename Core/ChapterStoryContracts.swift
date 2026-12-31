import Foundation

/// The authorized runtime chapter, not public topic/chapter marketing detail.
public struct ChapterStoryDocument: Equatable {
    public let chapterID: Int
    public let title: String?
    public let cover: String?
    public let description: String?
    public let blocks: [PlayWireValue]
    /// The route's own chapter colour, painted flat behind the reading column. Nil keeps the page colour.
    public let atmosphere: ProjectChapterAtmosphere?
    /// G8 tools_popups #20: MP wave2 `faceDownRitual` / `face_down_ritual` (pages/play/index.js:5347). Nil when absent or off.
    public let faceDownRitual: PlayFaceDownRitual?
    /// `cap` blocks (open / end): the chapter's opening line and closing line, shown on the
    /// chapter gate and end card rather than in the flow (mini-program l-editor v2).
    public var openingLine: String? { capLine("open") }
    public var closingLine: String? { capLine("end") }
    /// MP story-narration.js: the cap blocks' own `voice` recordings (read when the line is shown).
    public var openingVoice: ChapterStoryVoice? { capVoice("open") }
    public var closingVoice: ChapterStoryVoice? { capVoice("end") }
    private func capVoice(_ kind: String) -> ChapterStoryVoice? {
        blocks.last { $0["type"].text == "cap" && $0["cap"].text == kind }.flatMap { ChapterStoryVoice(block: $0, chapterID: chapterID) }
    }
    private func capLine(_ kind: String) -> String? {
        blocks.last { $0["type"].text == "cap" && $0["cap"].text == kind }.flatMap { ParticipationRecord.text($0["content"]) }
    }
    public init(raw: PlayWireValue) throws {
        guard let id = raw["chapterId"].tolerantInteger, id > 0 else { throw APIError.malformedResponse }
        chapterID = id
        title = ParticipationRecord.text(raw["title"]) ?? ParticipationRecord.text(raw["name"])
        cover = ParticipationRecord.text(raw["imgArr"]).flatMap { $0.components(separatedBy: ",").first }.flatMap { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        description = ParticipationRecord.text(raw["description"])
        atmosphere = ProjectChapterAtmosphere.forRead(raw["atmospherePreset"])
        faceDownRitual = PlayFaceDownRitual(raw: raw["faceDownRitual"] == .null ? raw["face_down_ritual"] : raw["faceDownRitual"])
        if raw["blocks"] == .null { blocks = [] }
        else {
            guard let blocks = raw["blocks"].array, blocks.allSatisfy({ $0.object != nil }) else { throw APIError.malformedResponse }
            self.blocks = blocks
        }
    }
}

/// MP wave2 `_openFaceDownRitual(cfg)` (pages/play/index.js:4152-4166): `true`, a number of seconds, or
/// `{enabled, seconds | durationSeconds, title, prompt | hint}`. `enabled: false`, `false`, 0 and missing mean no ritual.
/// Seconds default to 30 and are held to 5…120; title / prompt stay nil when the author left them empty.
public struct PlayFaceDownRitual: Equatable, Sendable {
    public let seconds: Int
    public let title: String?
    public let prompt: String?

    public init?(raw: PlayWireValue) {
        func clamp(_ value: Double?) -> Int {
            guard let value, value.isFinite, value != 0 else { return 30 }
            return max(5, min(120, Int(value.rounded(.down))))
        }
        func nonEmpty(_ value: PlayWireValue) -> String? {
            guard let text = value.text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
            return text
        }
        switch raw {
        case .bool(true):
            seconds = 30; title = nil; prompt = nil
        case .string(let text) where !text.isEmpty:
            seconds = 30; title = nil; prompt = nil
        case .integer, .number:
            guard let value = raw.double, value != 0 else { return nil }
            seconds = clamp(value); title = nil; prompt = nil
        case .object:
            if raw["enabled"] == .bool(false) { return nil }
            let rawSeconds = raw["seconds"] == .null ? raw["durationSeconds"] : raw["seconds"]
            seconds = clamp(rawSeconds.double ?? rawSeconds.text.flatMap { Double($0.trimmingCharacters(in: .whitespacesAndNewlines)) })
            title = nonEmpty(raw["title"])
            prompt = nonEmpty(raw["prompt"]) ?? nonEmpty(raw["hint"])
        default:
            return nil
        }
    }
}

extension ProjectChapterAtmosphere {
    /// Reader projection. Trimmed and case-insensitive, with the legacy aliases.
    /// Unknown, empty or missing presets paint nothing. This is not the editor's missing → black default.
    static func forRead(_ value: PlayWireValue) -> Self? {
        guard case .string(let raw) = value else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !trimmed.isEmpty else { return nil }
        if let preset = Self(rawValue: trimmed) { return preset }
        switch trimmed {
        case "NIGHT": return .blue
        case "ARCHIVE": return .yellow
        case "NEON": return .red
        case "MOSS": return .black
        default: return nil
        }
    }
}

/// MP pages/play/index.js:3908 `voiceOf`: a text / cap block's pure-voice recording, hung on the first paragraph the
/// block lays out. The key is chapter + block key (or the URL), so re-laying the chapter still knows it is the same line.
/// Only https is kept here; the player also requires an approved media host.
public struct ChapterStoryVoice: Equatable, Hashable, Sendable {
    public let key: String
    public let url: String
    public init(key: String, url: String) { self.key = key; self.url = url }
    init?(block: PlayWireValue, chapterID: Int) {
        guard var url = block["voice"].text?.trimmingCharacters(in: .whitespacesAndNewlines), !url.isEmpty else { return nil }
        if url.lowercased().hasPrefix("http://") { url = "https://" + url.dropFirst("http://".count) }
        guard url.lowercased().hasPrefix("https://") else { return nil }
        let blockKey = block["key"].text?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.key = "\(chapterID)|" + ((blockKey?.isEmpty == false ? blockKey : nil) ?? url)
        self.url = url
    }
}

public struct ChapterStorySegment: Equatable, Identifiable {
    public enum Content: Equatable {
        case text(String), image(String), audio(String), voice(speaker: String, text: String)
        case reveal(speaker: String, lines: [String]), dream(title: String?, images: [ChapterStoryDreamImage])
        case thought(name: String, description: String?), game(nodeID: Int)
        /// Author divider: one thin rule.
        case divider
        /// A block this build has no renderer for. Its content is never shown; the reader is told
        /// that part of the chapter needs another version instead of the flow silently skipping it.
        case unsupported
        /// Text block marked `optional: true`: 「延伸阅读」, collapsed by default; `who` is its subtitle.
        case optionalReading(subtitle: String?, paragraphs: [String])
        /// Cast contract: a book-style paragraph whose speaker name sits in the leading margin.
        case line(ChapterStoryLine)
        /// E3: an unanswered story branch, numbered inside the reading column. Nothing after it shows.
        case choice(ChapterStoryChoice)
    }
    public let id: String
    public let content: Content
    public let mood: String?
    public let odd: Int
    /// Author alt text: image accessibility label, or the same-version transcript of an audio block.
    public var alt: String? = nil
    /// MP story-narration.js: this paragraph's narration, read once when it scrolls into view.
    public var voice: ChapterStoryVoice? = nil
    /// MP story-font.js `handPara`: a paragraph that began with 「[手写]」 (a letter / note), set in the hand font.
    public var hand: Bool = false
}

/// MP pages/play/utils/story-font.js:16-40 `handPara`: 「[手写]」 at the start of a paragraph (optionally followed by one
/// ASCII or full-width space) marks a handwritten note. The marker is never shown; a marker-only paragraph is dropped.
public enum ChapterStoryHand {
    public static func paragraph(_ raw: String) -> (text: String, hand: Bool)? {
        guard raw.hasPrefix("[手写]") else { return (raw, false) }
        var rest = raw.dropFirst("[手写]".count)
        if let first = rest.first, first == " " || first == "\u{3000}" { rest = rest.dropFirst() }
        let text = rest.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : (text, true)
    }
}
public struct ChapterStoryDreamImage: Equatable { public let url: String; public let line: String? }
/// One reading-column paragraph with an optional margin speaker. Never a bubble.
public struct ChapterStoryLine: Equatable {
    public enum Speaker: Equatable {
        /// A configured cast member (`castConfig.cast[].id`).
        case cast(String)
        /// The player; the margin shows the chosen name, or 「你」.
        case player
        /// Legacy `type:"text"` block `who`: a name with no card.
        case named(String)
    }
    /// Nil renders the line as plain text with no name (e.g. a removed cast id).
    public let speaker: Speaker?
    public let text: String
    /// Author recording (`media-asset:N` or https); empty means none.
    public let audioURL: String?
    /// Block key used for the lazy TTS request.
    public let blockKey: String?
    /// E3 「{name}会记住这件事」: cast ids whose trust the player's picked option changed.
    public let rememberedBy: [String]
    public init(speaker: Speaker?, text: String, audioURL: String? = nil, blockKey: String? = nil, rememberedBy: [String] = []) {
        self.speaker = speaker; self.text = text; self.audioURL = audioURL; self.blockKey = blockKey; self.rememberedBy = rememberedBy
    }
}

/// F06 「到站自动播放」 for chapter narration and the station voice guide. Default on.
/// The `.playback` start lives on `PlatformAudioPlayback`, which this package does not own.
public enum PlatformNarrationAutoplayPreference {
    public static let storageKey = "play.narrationOn"
    public static let defaultValue = true
    public static func isEnabled(in defaults: UserDefaults) -> Bool {
        (defaults.object(forKey: storageKey) as? Bool) ?? defaultValue
    }
    public static func set(_ enabled: Bool, in defaults: UserDefaults) { defaults.set(enabled, forKey: storageKey) }
}

/// F06 background music for the theme and the station. Same rule as narration: missing or unreadable is on.
public enum PlatformBGMPreference {
    public static let storageKey = "play.bgmOn"
    public static let defaultValue = true
    public static func isEnabled(in defaults: UserDefaults) -> Bool {
        (defaults.object(forKey: storageKey) as? Bool) ?? defaultValue
    }
    public static func set(_ enabled: Bool, in defaults: UserDefaults) { defaults.set(enabled, forKey: storageKey) }
}

/// MP pages/play/utils/sound-prefs.js (2026-11-25 owner): the play tools have exactly two independent switches.
/// 旁白 (`voiceOn`): every human voice — chapter narration and the station voice guide. 背景音乐 (`musicOn`): all music —
/// theme loop, chapter music clip and station music. Stored per account on this device; unreadable means on. When
/// music was never stored it is seeded from the legacy keys (either one stored false means off) and written at once;
/// 旁白 always defaults on.
/// MP pages/play/utils/story-narration.js `createStoryNarration`, as pure state: one voice at a time; each key is read
/// once; a newly revealed batch replaces what is playing and what is queued; with 旁白 off, reveals are still recorded
/// as read, so switching it on starts from the next paragraph; background / leaving stops without queueing.
/// `start` and `halt` are the caller's player; `duck` flips only when the ducked state changes.
@MainActor public final class PlayStoryNarrationQueue {
    public private(set) var isOn: Bool
    public private(set) var current: ChapterStoryVoice?
    private var queue: [ChapterStoryVoice] = []
    /// MP wave2 (8234bf29) `pausedItem` / `pausedQueue`: kept by `pause()` so `resume()` continues the same line.
    public private(set) var pausedItem: ChapterStoryVoice?
    private var pausedQueue: [ChapterStoryVoice] = []
    private var seen = Set<String>()
    private var ducked = false
    private let start: (ChapterStoryVoice) -> Void
    private let halt: () -> Void
    private let duck: (Bool) -> Void
    private let pausePlayer: () -> Void
    private let resumePlayer: (ChapterStoryVoice) -> Bool
    /// `pausePlayer` / `resumePlayer` keep the player's position (MP `ctx.pause()` / `ctx.play()`); by default they
    /// fall back to `halt` / `start` (the line restarts).
    public init(on: Bool, start: @escaping (ChapterStoryVoice) -> Void, halt: @escaping () -> Void, duck: @escaping (Bool) -> Void,
                pausePlayer: (() -> Void)? = nil, resumePlayer: ((ChapterStoryVoice) -> Bool)? = nil) {
        isOn = on; self.start = start; self.halt = halt; self.duck = duck
        self.pausePlayer = pausePlayer ?? halt
        self.resumePlayer = resumePlayer ?? { start($0); return true }
    }
    private func setDuck(_ value: Bool) {
        guard ducked != value else { return }
        ducked = value; duck(value)
    }
    private func play(_ item: ChapterStoryVoice) {
        current = item; setDuck(true); start(item)
    }
    /// Paragraphs that just came into view, in display order. Returns true when one started.
    @discardableResult public func reveal(_ list: [ChapterStoryVoice]) -> Bool {
        var fresh: [ChapterStoryVoice] = []
        for item in list where !item.key.isEmpty && item.url.lowercased().hasPrefix("https://") && !seen.contains(item.key) {
            seen.insert(item.key); fresh.append(item)
        }
        guard isOn, let first = fresh.first else { return false }
        pausedItem = nil; pausedQueue = []
        queue = Array(fresh.dropFirst())
        if current != nil { halt() }
        play(first)
        return true
    }
    /// The player finished or failed the current line: go on to the next queued one.
    public func finished() {
        guard current != nil else { return }
        current = nil
        if isOn, !queue.isEmpty { play(queue.removeFirst()); return }
        queue = []
        setDuck(false)
    }
    public func setOn(_ value: Bool) {
        isOn = value
        if !value { stop() }
    }
    /// MP wave2 `playClip`: a single clip (e.g. a line tapped to replay) outside the read-once queue.
    @discardableResult public func playClip(_ item: ChapterStoryVoice) -> Bool {
        guard isOn, item.url.lowercased().hasPrefix("https://") else { return false }
        pausedItem = nil; pausedQueue = []; queue = []
        if current != nil { halt() }
        play(item)
        return true
    }
    /// Leaving the flow or switching off: stop, drop the queue and any paused line, lift the music.
    public func stop() {
        pausedItem = nil; pausedQueue = []
        queue = []
        if current != nil { halt() }
        current = nil
        setDuck(false)
    }
    /// MP wave2 `pause()` = `halt('pause', true)`: going to the background keeps the current line and the queue.
    public func pause() {
        if let current { pausedItem = current; pausedQueue = queue } else { pausedItem = nil; pausedQueue = [] }
        queue = []
        if current != nil { pausePlayer() }
        current = nil
        setDuck(false)
    }
    /// MP wave2 `resume()`: back in the foreground, continue the paused line, then its queue. Returns true when it did.
    @discardableResult public func resume() -> Bool {
        guard isOn, current == nil, let item = pausedItem else { return false }
        queue = pausedQueue
        pausedItem = nil; pausedQueue = []
        current = item; setDuck(true)
        if !resumePlayer(item) { current = nil; finishedAfterFailure() ; return false }
        return true
    }
    private func finishedAfterFailure() {
        if isOn, !queue.isEmpty { play(queue.removeFirst()); return }
        queue = []
        setDuck(false)
    }
}

public enum PlaySoundPreferences {
    public static let voiceKey = "play.voiceOn"
    public static let musicKey = "play.musicOn"
    public static func key(_ base: String, member: String?) -> String {
        let id = member?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return id.isEmpty ? base : base + "." + id
    }
    public static func read(member: String?, defaults: UserDefaults = .standard) -> (voiceOn: Bool, musicOn: Bool) {
        let voice = defaults.object(forKey: key(voiceKey, member: member)) as? Bool
        var music = defaults.object(forKey: key(musicKey, member: member)) as? Bool
        if music == nil {
            let seeded = (defaults.object(forKey: PlatformNarrationAutoplayPreference.storageKey) as? Bool) != false
                && (defaults.object(forKey: PlatformBGMPreference.storageKey) as? Bool) != false
            defaults.set(seeded, forKey: key(musicKey, member: member))
            music = seeded
        }
        return (voice ?? true, music ?? true)
    }
    public static func write(member: String?, music: Bool, on: Bool, defaults: UserDefaults = .standard) {
        defaults.set(on, forKey: key(music ? musicKey : voiceKey, member: member))
    }
}

/// `utils/motion-preference.js`. Primary key wins when it is a bool, including false.
/// A missing primary falls back to the legacy key, and only an explicit true there is on.
public enum PlayReducedMotionPreference {
    public static let storageKey = "play_reduced_motion"
    public static let legacyKey = "roam_reduced_motion"
    public static func isEnabled(in defaults: UserDefaults) -> Bool {
        if let current = defaults.object(forKey: storageKey) as? Bool { return current }
        return (defaults.object(forKey: legacyKey) as? Bool) == true
    }
    public static func set(_ enabled: Bool, in defaults: UserDefaults) {
        defaults.set(enabled, forKey: storageKey)
        defaults.set(enabled, forKey: legacyKey)
    }
}

public enum ChapterStoryProjection {
    /// Scalar replacement only. Missing variables keep the authored token unless a fallback exists.
    public static func substitute(_ text: String, variables: [String: PlayWireValue]) -> String {
        guard let regex = try? NSRegularExpression(pattern: #"\{([a-zA-Z][a-zA-Z0-9_]{0,15})(?:\|([^}]{0,20}))?\}"#) else { return text }
        var output = text
        for match in regex.matches(in: text, range: NSRange(text.startIndex..., in: text)).reversed() {
            guard let full = Range(match.range, in: text), let key = Range(match.range(at: 1), in: text) else { continue }
            let name = String(text[key]).trimmingCharacters(in: .whitespacesAndNewlines)
            let value: String?
            switch variables[name] {
            case .string(let s): value = s.isEmpty ? nil : s
            case .integer(let n): value = String(n)
            case .number(let n): value = n.isFinite ? String(n) : nil
            case .bool(let b): value = b ? "true" : "false"
            default: value = nil
            }
            let fallback = Range(match.range(at: 2), in: text).map { String(text[$0]) }
            if let replacement = value ?? fallback, !replacement.isEmpty { output.replaceSubrange(full, with: replacement) }
        }
        return output
    }
    /// U04-02: the stop where the flow ended because the server locked it (not merely incomplete),
    /// so the reader sees the server's lock reason instead of a silent end. Nothing past it is read.
    public static func lockedStop(chapter: ChapterStoryDocument, snapshot: PlaySnapshot) -> PlayNode? {
        for block in chapter.blocks where block["type"].text == "node" {
            guard let nodeID = block["nodeId"].tolerantInteger,
                  let node = snapshot.visibleNodes.first(where: { $0.id == nodeID && $0.chapterID == chapter.chapterID }) else { return nil }
            if snapshot.isLocked(node) { return node }
            if !snapshot.isDone(node) { return nil }
        }
        return nil
    }
    /// Client rendering never reveals a block beyond the first incomplete OR unknown node.
    /// Backend projection is an independent security boundary; this is a spoiler guard.
    public static func segments(chapter: ChapterStoryDocument, snapshot: PlaySnapshot,
                                variables: [String: PlayWireValue], thoughts: [PlayWireValue] = [],
                                storyVoices: [String: PlayWireValue] = [:], activeInlineNodeID: Int? = nil,
                                cast: CastStoryContext? = nil, includeCompletedStops: Bool = false, includePickupMarkers: Bool = false) -> [ChapterStorySegment] {
        var result: [ChapterStorySegment] = []
        var mood: String?
        var odd = 0
        func append(_ content: ChapterStorySegment.Content, id: String, alt: String? = nil, voice: ChapterStoryVoice? = nil, hand: Bool = false) {
            result.append(.init(id: id, content: content, mood: mood, odd: odd, alt: alt, voice: voice, hand: hand))
        }
        func fill(_ text: String) -> String {
            let value = substitute(text, variables: variables)
            return cast.map { CastStoryVariables.fill(value, profile: $0.profile, config: $0.config) } ?? value
        }
        func paragraphs(_ raw: String?, prefix: String, who: String? = nil, voice: ChapterStoryVoice? = nil) {
            guard let raw else { return }
            var named = false
            var voice = voice
            for (index, value) in raw.components(separatedBy: .newlines).enumerated() {
                let raw = value.trimmingCharacters(in: .whitespacesAndNewlines)
                // MP order: handPara first, then story vars (index.js:4248).
                guard !raw.isEmpty, let para = ChapterStoryHand.paragraph(raw) else { continue }
                let trimmed = para.text
                // `who` is drawn once, in the margin beside the first paragraph; never a 「某某：」 prefix.
                if let who, !named {
                    named = true
                    append(.line(.init(speaker: .named(who), text: fill(trimmed))), id: "\(prefix).\(index)", voice: voice, hand: para.hand)
                } else {
                    append(.text(fill(trimmed)), id: "\(prefix).\(index)", voice: voice, hand: para.hand)
                }
                voice = nil
            }
        }
        func altText(_ raw: PlayWireValue) -> String? { ParticipationRecord.text(raw["altText"]) }
        func voices(_ nodeID: Int, prefix: String) {
            for (index, voice) in (storyVoices[String(nodeID)]?.array ?? []).enumerated() {
                if let text = ParticipationRecord.text(voice["text"]) {
                    append(.voice(speaker: voice["who"].text ?? "", text: fill(text)), id: "\(prefix).voice.\(index)")
                }
            }
        }
        if let cover = chapter.cover { append(.image(cover), id: "cover") }
        if chapter.blocks.isEmpty {
            paragraphs(chapter.description, prefix: "legacy")
            for node in snapshot.visibleNodes where node.chapterID == chapter.chapterID && snapshot.isDone(node) && !snapshot.isLocked(node) {
                if activeInlineNodeID == node.id { append(.game(nodeID: node.id), id: "game.\(node.id)") }
                voices(node.id, prefix: "legacy.\(node.id)")
                paragraphs(node.storyText, prefix: "note.\(node.id)")
            }
            if let node = snapshot.visibleNodes.first(where: { $0.chapterID == chapter.chapterID && !snapshot.isDone($0) && !snapshot.isLocked($0) }) {
                append(.game(nodeID: node.id), id: "game.\(node.id)")
            }
            return result
        }
        // MP index.js:4282: every opening cap enters the flow first, as ordinary paragraphs (voice and 「[手写]」 apply).
        for (index, block) in chapter.blocks.enumerated() where block["type"].text == "cap" && block["cap"].text == "open" {
            paragraphs(block["content"].text, prefix: "cap.open.\(index)", voice: ChapterStoryVoice(block: block, chapterID: chapter.chapterID))
        }
        var truncated = false
        flow: for (index, block) in chapter.blocks.enumerated() {
            let id = "block.\(index)"
            switch block["type"].text {
            case "node":
                guard let nodeID = block["nodeId"].tolerantInteger,
                      let node = snapshot.visibleNodes.first(where: { $0.id == nodeID && $0.chapterID == chapter.chapterID }),
                      !snapshot.isLocked(node) else { truncated = true; break flow }
                if !snapshot.isDone(node) {
                    append(.game(nodeID: nodeID), id: id)
                    voices(nodeID, prefix: id)
                    truncated = true; break flow
                }
                if includeCompletedStops || activeInlineNodeID == nodeID { append(.game(nodeID: nodeID), id: id + ".game") }
                voices(nodeID, prefix: id)
                paragraphs(node.storyText, prefix: id + ".note")
            case "text":
                let previousOdd = odd
                if let level = block["level"].tolerantInteger { odd = max(0, min(3, level)) }
                if block["optional"].bool == true {
                    let lines = (block["content"].text ?? "").components(separatedBy: .newlines).compactMap { value -> String? in
                        let value = value.trimmingCharacters(in: .whitespacesAndNewlines)
                        return value.isEmpty ? nil : fill(value)
                    }
                    let subtitle = block["who"].text?.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !lines.isEmpty { append(.optionalReading(subtitle: subtitle?.isEmpty == false ? subtitle : nil, paragraphs: lines), id: id) }
                } else {
                    let who = block["who"].text?.trimmingCharacters(in: .whitespacesAndNewlines)
                    paragraphs(block["content"].text, prefix: id, who: who?.isEmpty == false ? who : nil,
                               voice: ChapterStoryVoice(block: block, chapterID: chapter.chapterID))
                }
                odd = previousOdd
            case "line":
                guard let rawContent = block["content"].text?.trimmingCharacters(in: .whitespacesAndNewlines), !rawContent.isEmpty,
                      let para = ChapterStoryHand.paragraph(rawContent) else { break }
                let content = para.text
                let speakerID = block["speaker"].text
                let speaker: ChapterStoryLine.Speaker?
                if speakerID == "player" { speaker = .player }
                else if let member = cast?.config.member(speakerID) { speaker = .cast(member.id) }
                else { speaker = nil }
                let audio = ParticipationRecord.text(block["audioUrl"])
                // MP wave2 (8234bf29, index.js:4365): a 台词 block may carry its own `voice` narration too.
                // MP cast-play.js:69-76: the line is not truncated.
                append(.line(.init(speaker: speaker, text: fill(content), audioURL: audio,
                                   blockKey: ParticipationRecord.text(block["key"]))), id: id,
                       voice: ChapterStoryVoice(block: block, chapterID: chapter.chapterID), hand: para.hand)
            case "branch":
                // Without cast the story branch stays hidden and the text flows on.
                guard let cast, let choice = ChapterStoryChoice(raw: block, chapterID: chapter.chapterID, fill: fill) else { break }
                let key = CastStoryContext.pickKey(chapterID: chapter.chapterID, blockKey: choice.blockKey)
                guard let picked = cast.picks[key], choice.options.indices.contains(picked) else {
                    append(.choice(choice), id: id)
                    truncated = true; break flow
                }
                let option = choice.options[picked]
                let remembered = CastTrustDelta.remembered(option.trust, config: cast.config).map(\.id)
                append(.line(.init(speaker: .player, text: option.text, rememberedBy: remembered)), id: id)
                if option.endsFlow { truncated = true; break flow }
            case "image": if let url = ParticipationRecord.text(block["url"]) { append(.image(url), id: id, alt: altText(block)) }
            case "audio": if let url = ParticipationRecord.text(block["url"]) { append(.audio(url), id: id, alt: altText(block)) }
            case "gallery":
                for (offset, image) in (block["images"].array ?? []).enumerated() {
                    guard let url = ParticipationRecord.text(image["url"]) else { continue }
                    append(.image(url), id: "\(id).\(offset)", alt: altText(image) ?? (offset == 0 ? altText(block) : nil))
                }
            case "storyPickup" where includePickupMarkers:
                // An invisible anchor in the authorized prefix, consumed by PlayLiveChapters.
                append(.divider, id: id)
            case "divider": append(.divider, id: id)
            case "cap": break
            case "voice":
                if let text = ParticipationRecord.text(block["content"]) {
                    append(.voice(speaker: block["who"].text ?? "", text: fill(text)), id: id)
                }
            case "reveal":
                let lines = (block["content"].text ?? "").components(separatedBy: .newlines).compactMap { value -> String? in
                    let value = value.trimmingCharacters(in: .whitespacesAndNewlines)
                    return value.isEmpty ? nil : fill(value)
                }
                if !lines.isEmpty { append(.reveal(speaker: block["who"].text ?? "", lines: lines), id: id) }
            case "dream":
                let images = (block["images"].array ?? []).compactMap { raw -> ChapterStoryDreamImage? in
                    guard let url = ParticipationRecord.text(raw["url"]) else { return nil }
                    return .init(url: url, line: raw["line"].text.map { fill($0) })
                }
                if !images.isEmpty { append(.dream(title: block["title"].text, images: images), id: id) }
            case "thought":
                if let key = block["thoughtKey"].text, let thought = thoughts.first(where: { $0["key"].text == key }),
                   let name = ParticipationRecord.text(thought["name"]) {
                    append(.thought(name: name, description: thought["desc"].text), id: id)
                }
            case "mood": mood = block["mood"].text
            case "odd": odd = max(0, min(3, block["level"].tolerantInteger ?? 0))
            default: append(.unsupported, id: id)
            }
        }
        // MP index.js:4369/4385: closing caps join the end of the flow only when it was read to the end.
        if !truncated {
            for (index, block) in chapter.blocks.enumerated() where block["type"].text == "cap" && block["cap"].text == "end" {
                paragraphs(block["content"].text, prefix: "cap.end.\(index)", voice: ChapterStoryVoice(block: block, chapterID: chapter.chapterID))
            }
        }
        return result
    }
}

/// MP pages/play/utils/story-scene.js: the particle layer behind the story flow changes with the plot. Parameters are
/// the prototype's SC table (density, colour, size, drift, alpha). Atmosphere → scene; a dream block → `awake`.
public enum PlayStoryScene: String, CaseIterable, Sendable {
    case void, awake, city, afternoon, hush, grown, office
    public struct Params: Equatable, Sendable {
        public let density: Double, red: Double, green: Double, blue: Double, size: Double, vx: Double, vy: Double, alpha: Double
    }
    public var params: Params {
        switch self {
        case .void: return .init(density: 0.06, red: 255, green: 255, blue: 255, size: 0.9, vx: 0, vy: -0.04, alpha: 0.35)
        case .awake: return .init(density: 0.4, red: 200, green: 215, blue: 255, size: 1, vx: 0, vy: -0.12, alpha: 0.6)
        case .city: return .init(density: 0.35, red: 255, green: 225, blue: 190, size: 1, vx: 0.05, vy: -0.05, alpha: 0.5)
        case .afternoon: return .init(density: 0.95, red: 255, green: 212, blue: 140, size: 1.7, vx: 0.04, vy: -0.2, alpha: 0.85)
        case .hush: return .init(density: 0.8, red: 236, green: 240, blue: 246, size: 1.2, vx: 0, vy: 0.01, alpha: 0.45)
        case .grown: return .init(density: 0.5, red: 210, green: 215, blue: 220, size: 1, vx: 0, vy: -0.3, alpha: 0.5)
        case .office: return .init(density: 0.9, red: 190, green: 236, blue: 255, size: 1.1, vx: 0, vy: 0, alpha: 0.55)
        }
    }
    /// `sceneFor(mood, inDream)`: DEFAULT city, BLUE hush, RED grown, YELLOW afternoon, WHITE office.
    public static func scene(for atmosphere: ProjectChapterAtmosphere?, inDream: Bool) -> PlayStoryScene {
        if inDream { return .awake }
        switch atmosphere {
        case .blue?: return .hush
        case .red?: return .grown
        case .yellow?: return .afternoon
        case .white?: return .office
        default: return .city
        }
    }
    /// `step(cur, name, k)`: one interpolation step toward the target; k ≥ 1 lands at once (Reduce Motion).
    public static func blend(_ from: Params, _ to: Params, _ k: Double) -> Params {
        let t = max(0, min(1, k))
        func mix(_ a: Double, _ b: Double) -> Double { a + (b - a) * t }
        return .init(density: mix(from.density, to.density), red: mix(from.red, to.red), green: mix(from.green, to.green),
                     blue: mix(from.blue, to.blue), size: mix(from.size, to.size), vx: mix(from.vx, to.vx),
                     vy: mix(from.vy, to.vy), alpha: mix(from.alpha, to.alpha))
    }
}

/// MP pages/play/utils/npc-figure.js: the shop avatar's low-poly figure, generated in code (no model asset) — head,
/// torso, shoulders, neck and two arms; rotated about Y, weak-perspective projected, back faces culled, painter-sorted
/// and shaded by one light from the upper left front. Pure geometry: colours stay at the call site.
public enum PlayNPCFigure {
    public struct Face: Equatable { public let points: [(x: Double, y: Double)]; public let shade: Double
        public static func == (a: Face, b: Face) -> Bool { a.shade == b.shade && a.points.count == b.points.count } }
    public typealias Vec = (x: Double, y: Double, z: Double)

    public static let model: (verts: [Vec], faces: [[Int]]) = {
        var verts: [Vec] = [], faces: [[Int]] = []
        func ring(_ n: Int) -> [(Double, Double)] { (0..<n).map { let a = Double($0) / Double(n) * 2 * .pi; return (cos(a), sin(a)) } }
        func tube(_ cx: Double, _ cz: Double, _ y0: Double, _ r0: Double, _ y1: Double, _ r1: Double, _ seg: Int, top: Bool, bottom: Bool) {
            let c = ring(seg), base = verts.count
            for i in 0..<seg { verts.append((cx + c[i].0 * r0, y0, cz + c[i].1 * r0)) }
            for i in 0..<seg { verts.append((cx + c[i].0 * r1, y1, cz + c[i].1 * r1)) }
            for i in 0..<seg { let j = (i + 1) % seg; faces.append([base + i, base + j, base + seg + j]); faces.append([base + i, base + seg + j, base + seg + i]) }
            if top { let t = verts.count; verts.append((cx, y1, cz)); for i in 0..<seg { faces.append([base + seg + i, base + seg + (i + 1) % seg, t]) } }
            if bottom { let b = verts.count; verts.append((cx, y0, cz)); for i in 0..<seg { faces.append([base + (i + 1) % seg, base + i, b]) } }
        }
        func sphere(_ cx: Double, _ cy: Double, _ cz: Double, _ r: Double, _ seg: Int, _ rings: Int) {
            let base = verts.count
            for k in 0...rings {
                let phi = Double(k) / Double(rings) * .pi, y = cos(phi) * r, rr = sin(phi) * r
                for i in 0..<seg { let a = Double(i) / Double(seg) * 2 * .pi; verts.append((cx + cos(a) * rr, cy + y, cz + sin(a) * rr)) }
            }
            for k in 0..<rings { for i in 0..<seg {
                let j = (i + 1) % seg, r0 = base + k * seg, r1 = base + (k + 1) * seg
                faces.append([r0 + i, r0 + j, r1 + j]); faces.append([r0 + i, r1 + j, r1 + i])
            } }
        }
        sphere(0, 0.74, 0, 0.185, 14, 10)
        tube(0, 0, -0.60, 0.235, 0.30, 0.255, 16, top: false, bottom: true)
        tube(0, 0, 0.30, 0.255, 0.46, 0.215, 16, top: true, bottom: false)
        tube(0, 0, 0.46, 0.09, 0.58, 0.085, 10, top: true, bottom: false)
        tube(-0.255, 0, -0.22, 0.05, 0.34, 0.062, 10, top: true, bottom: true)
        tube(0.255, 0, -0.22, 0.05, 0.34, 0.062, 10, top: true, bottom: true)
        return (verts, faces)
    }()

    /// Visible faces, far to near, for a turn of `degrees` (clamped by the caller to ±38) in a `width`×`height` box.
    public static func faces(degrees: Double, width: Double, height: Double, lift: Double = 0) -> [Face] {
        let rad = degrees * .pi / 180, cs = cos(rad), sn = sin(rad)
        let s = min(width, height) * 0.55, cx = width / 2, cy = height / 2 + lift, dist = 4.2
        let projected: [(x: Double, y: Double, z: Double)] = model.verts.map { v in
            let x = v.x * cs + v.z * sn, zz = -v.x * sn + v.z * cs, k = dist / (dist - zz)
            return (cx + x * s * k, cy - v.y * s * k, -zz)
        }
        let light = (x: -0.45, y: 0.78, z: 0.44)
        var out: [(z: Double, face: Face)] = []
        for f in model.faces {
            let a = projected[f[0]], b = projected[f[1]], c = projected[f[2]]
            let area = (b.x - a.x) * (c.y - a.y) - (c.x - a.x) * (b.y - a.y)
            guard area < 0 else { continue }
            let A = model.verts[f[0]], B = model.verts[f[1]], C = model.verts[f[2]]
            let ux = B.x - A.x, uy = B.y - A.y, uz = B.z - A.z, vx = C.x - A.x, vy = C.y - A.y, vz = C.z - A.z
            let nx = uy * vz - uz * vy, ny = uz * vx - ux * vz, nz = ux * vy - uy * vx
            let rx = nx * cs + nz * sn, rz = -nx * sn + nz * cs
            let len = max(1e-9, (rx * rx + ny * ny + rz * rz).squareRoot())
            let d = (rx * light.x + ny * light.y + rz * light.z) / len
            out.append(((a.z + b.z + c.z) / 3, Face(points: [(a.x, a.y), (b.x, b.y), (c.x, c.y)], shade: max(0, min(1, 0.26 + max(0, d) * 0.74)))))
        }
        return out.sorted { $0.z > $1.z }.map(\.face)
    }
}
