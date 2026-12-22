import Foundation
import CryptoKit

/// A local manuscript can name a reviewed clip, but conveys no rights, login credentials,
/// signed player packages, live gameplay commands or rewards.
struct StudioStory: Codable, Equatable {
    enum Style: String, Codable, CaseIterable { case paper, cyber, stardust, survival }
    enum Route: String, Codable, CaseIterable { case both, first, second }
    enum Game: String, Codable, CaseIterable {
        case quiz, order, find, scratch, fork, shake, partners, field, kit
        var label: String {
            switch self {
            case .quiz: return "单选"
            case .order: return "排序"
            case .find: return "找物"
            case .scratch: return "刮卡"
            case .fork: return "分支选择"
            case .shake: return "摇动或点按"
            case .partners: return "同屏合作"
            case .field: return "场景互动"
            case .kit: return "玩法库"
            }
        }
    }

    struct Scene: Identifiable, Codable, Equatable {
        struct Echo: Codable, Equatable {
            var source: UUID
            var first: String
            var second: String

            fileprivate var valid: Bool {
                let link = #"(?i)://|//[a-z0-9]|(?:https?|javascript|vbscript|data|file|mailto|tel)\s*:|www[.]|(?:[a-z0-9-]+\.)+[a-z]{2,}\b"#
                return first.trimmingCharacters(in: .whitespacesAndNewlines) != second.trimmingCharacters(in: .whitespacesAndNewlines)
                    && [first, second].allSatisfy { text in
                        !text.studioBlank && text.unicodeScalars.count <= 300 &&
                            text.rangeOfCharacter(from: .newlines) == nil &&
                            !text.unicodeScalars.contains { $0.properties.generalCategory == .control || $0.properties.isBidiControl } &&
                            text.precomposedStringWithCompatibilityMapping.range(of: link, options: .regularExpression) == nil
                    }
            }
        }

        var id = UUID()
        var game: Game
        var prompt: String
        var items = ""
        var payoff: String
        var route: Route = .both
        var hint = ""
        var clueA = ""
        var clueB = ""
        var echo: Echo? = nil

        static let directedFork = "studio.directed.v1"
        var usesClip: Bool { game == .field && items == "clip" }

        // Never repurpose a private asset receipt as a partner clue, puzzle answer or director cue.
        func replacingInteraction(with next: Game, field: String? = nil) -> Self {
            var value = self
            value.game = next
            if let field { value.items = field }
            if usesClip && next != .field { value.items = "" }
            if usesClip != value.usesClip {
                value.clueA = ""
                value.clueB = ""
            }
            if next == .fork { value.route = .both }
            return value
        }
        var capability: String {
            game == .field || game == .kit ? game.rawValue + "." + items : game.rawValue
        }
        var suggestsRoute: Bool { game == .fork && clueA == Self.directedFork && clueB.isEmpty }

        var choices: [String] {
            items.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        }

        /// Include all distractors in pairs. More than four pairs need a taller grid.
        var findBoard: [String] {
            let values = choices
            guard game == .find, (2...8).contains(values.count) else { return [] }
            var cards = [values[0]]
            for i in 0..<max(4, values.count - 1) {
                let item = values[1 + i % (values.count - 1)]
                cards += [item, item]
            }
            return cards.shuffled()
        }

        fileprivate var clipReceipt: String? {
            usesClip ? StudioClipReference(key: clueA)?.receipt : nil
        }

        var issue: String? { storedIssue(receipts: clipReceipt.map { [$0] } ?? []) ?? kitPromptIssue }

        fileprivate var kitPromptIssue: String? {
            game == .kit ? StudioKitProjection.promptIssue(prompt) : nil
        }

        fileprivate func storedIssue(receipts: Set<String>?) -> String? {
            if prompt.studioBlank { return payoff.studioBlank ? "请填写剧情和完成后的回应" : "请填写剧情" }
            if payoff.studioBlank { return "请填写完成后的回应" }
            // Imported documents do not pass through replacingInteraction. Only clip.clueA
            // is structured media data, even if a different game ignores one of its fields.
            if let receipts {
                let texts = [prompt, items, payoff, hint, usesClip ? "" : clueA, clueB,
                             echo?.first ?? "", echo?.second ?? ""]
                if texts.contains(where: { $0.containsStudioClip(receipts) }) { return StudioStory.privateClipIssue }
            }
            if let echo {
                guard game != .fork, route == .both else { return "选择回应只能放在共同的非分支场景" }
                guard echo.valid else { return "请填写两段不同的单行回应，每段最多 300 字，不含链接或控制字符" }
            }
            if game == .kit || echo != nil {
                let kitExtra = game != .kit ? 0 : (["branch", "profile"].contains(items) ? 301 :
                    (["coinFlip", "diceRoll", "random"].contains(items) ? 81 : 0))
                let echoExtra = echo.map { 1 + max($0.first.unicodeScalars.count, $0.second.unicodeScalars.count) } ?? 0
                if payoff.unicodeScalars.count + kitExtra + echoExtra > 4096 { return "请为选择带来的后果预留回应字数" }
            }
            switch game {
            case .kit:
                return StudioKitRules.issue(items, clueA, clueB)
            case .shake: return nil
            case .field:
                guard StudioField.keys.contains(items) else { return "请选择可用的场景互动" }
                if usesClip {
                    guard clipReceipt != nil else { return "请重新选择本人已审音视频" }
                    guard !clueB.studioBlank, prompt.unicodeScalars.count + 1 + clueB.unicodeScalars.count <= 4096
                        else { return "请写出可独立完成的文字线索，连同剧情不超过 4096 字" }
                }
                if items == "site" { return StudioSitePuzzle.issue(for: self) }
                if items == "director" && (clueA.studioBlank || clueB.studioBlank) {
                    return "请分别填写人物线和物证线提示"
                }
                return nil
            case .scratch: return items.studioBlank ? "请填写刮开的内容" : nil
            case .partners:
                guard !clueA.studioBlank, !clueB.studioBlank else { return "两位玩家各需要一份线索" }
            default: break
            }
            let values = choices
            let count = game == .fork ? 2...2 : 2...8
            guard count.contains(values.count) else { return game == .fork ? "分支需要两行选项" : "请写 2 至 8 行选项" }
            guard Set(values).count == values.count else { return "选项不能重复" }
            return nil
        }
    }

    var title: String
    var style: Style
    var scenes: [Scene]
    var hasEcho: Bool { scenes.contains { $0.echo != nil } }
    private static let privateClipIssue = "请从正文和标题移除音视频引用或回执"

    var issue: String? { storedIssue ?? kitPromptIssue }

    var kitPromptIssue: String? {
        for (index, scene) in scenes.enumerated() {
            if let reason = scene.kitPromptIssue { return "第 \(index + 1) 场 · " + reason }
        }
        return nil
    }

    // Preserve preflight-incompatible manuscripts for repair without accepting them for play.
    var storedIssue: String? { storedIssue(receipts: Set(scenes.compactMap(\.clipReceipt))) }

    // An empty set still rejects clip keys. Only the archive compatibility check passes nil.
    fileprivate func storedIssue(receipts: Set<String>?) -> String? {
        guard !title.studioBlank else { return "请填写主题名称" }
        if let receipts, title.containsStudioClip(receipts) { return Self.privateClipIssue }
        guard !scenes.isEmpty else { return "请添加一个场景" }
        guard Set(scenes.map(\.id)).count == scenes.count else { return "场景编号重复" }
        for (index, scene) in scenes.enumerated() {
            if let issue = scene.storedIssue(receipts: receipts) { return "第 \(index + 1) 场 · " + issue }
        }
        return routeIssue
    }

    struct WritingIssue: Identifiable, Equatable {
        let id: UUID
        let number: Int
        let reason: String
    }

    // Work in manuscript order, including both sides of every fork, even before a title is chosen.
    var writingIssues: [WritingIssue] {
        guard Set(scenes.map(\.id)).count == scenes.count else { return [] }
        let receipts = Set(scenes.compactMap(\.clipReceipt))
        return scenes.enumerated().compactMap { index, scene in
            guard let reason = scene.storedIssue(receipts: receipts) ?? scene.kitPromptIssue else { return nil }
            return WritingIssue(id: scene.id, number: index + 1, reason: reason)
        }
    }

    // A pushed editor follows one scene, never the moving first issue or an old list offset.
    subscript(editing id: UUID) -> Scene? {
        get {
            guard let i = uniqueIndex(id) else { return nil }
            return scenes[i]
        }
        set {
            guard let newValue, newValue.id == id, let i = uniqueIndex(id) else { return }
            scenes[i] = newValue
        }
    }

    private func uniqueIndex(_ id: UUID) -> Int? {
        guard let i = scenes.firstIndex(where: { $0.id == id }),
              i == scenes.lastIndex(where: { $0.id == id }) else { return nil }
        return i
    }

    static let maximumForks = 4

    /// Each common fork starts a fresh segment. Shared scenes do not erase its choice.
    var routeIssue: String? {
        var segment = 0
        var seen = Set<Route>()
        var forks = Set<UUID>()
        for (index, scene) in scenes.enumerated() {
            let prefix = "第 \(index + 1) 场 · "
            if let echo = scene.echo {
                guard scene.game != .fork, scene.route == .both else { return prefix + "选择回应只能放在共同的非分支场景" }
                guard forks.contains(echo.source) else { return prefix + "请选择前面共同场景中的分支" }
            }
            if scene.game == .fork {
                guard scene.route == .both else { return prefix + "分支选择必须是共同场景" }
                guard segment < Self.maximumForks else { return prefix + "最多安排四次分支选择" }
                guard segment == 0 || seen.count == 2 else {
                    return prefix + "请先为第 \(segment) 段的两条路线各安排至少一场独有剧情"
                }
                segment += 1
                forks.insert(scene.id)
                seen.removeAll()
            } else if scene.route != .both {
                guard segment > 0 else { return prefix + "要先放置分支选择" }
                seen.insert(scene.route)
            }
        }
        if segment > 0 && seen.count != 2 {
            return "请为第 \(segment) 段的两条路线各安排至少一场独有剧情"
        }
        return nil
    }
}

private extension String {
    var studioBlank: Bool { trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    func containsStudioClip(_ receipts: Set<String>) -> Bool {
        func matches(_ value: String) -> Bool {
            // NSRange can end before a combining mark. A Swift Character range would miss that key.
            guard value.utf16.count >= 64 else { return false }
            let text = value as NSString
            if text.contains(":"), text.range(
                of: #"(?i)(?:audio|video):[0-9]{1,19}:[0-9]{1,19}:[0-9a-f]{64}"#,
                options: .regularExpression).location != NSNotFound { return true }
            guard !receipts.isEmpty else { return false }
            let lower = value.lowercased() as NSString
            return receipts.contains { lower.range(of: $0, options: .literal).location != NSNotFound }
        }
        // NFKC folds fullwidth forms, but can also compose a receipt's final letter with an accent.
        if matches(self) { return true }
        let normalized = precomposedStringWithCompatibilityMapping
        return !normalized.utf8.elementsEqual(utf8) && matches(normalized)
    }
}

/// Only public fork choices and original scene ordinals. No story or private-role payload.
struct StudioRecap: Codable, Equatable {
    struct Decision: Codable, Equatable {
        let scene: Int
        let route: StudioStory.Route
        let text: String

        fileprivate var valid: Bool {
            guard (1...128).contains(scene), route != .both, !text.studioBlank,
                  text.unicodeScalars.count <= 4096, text.rangeOfCharacter(from: .newlines) == nil,
                  !text.unicodeScalars.contains(where: {
                      $0.properties.generalCategory == .control || $0.properties.isBidiControl
                  }) else { return false }
            // Match the script/contact exclusions in StudioPreviewService.unsafe after NFKC.
            let normalized = text.precomposedStringWithCompatibilityMapping
            let active = #"(?i)://|//[a-z0-9]|www[.]|(?:javascript|vbscript|data|file|mailto|tel)\s*:|<\s*/?\s*[a-z]|\b(?:eval|fetch|alert|require|import|function)\s*\(|\b(?:window|document|webkit)\s*\.|=>|\bfunction\s+[a-z_$][a-z0-9_$]*\s*\("#
            let contact = #"(?i)(?:^|[^0-9])(?:1[3-9][0-9]{9}|[0-9]{17}[0-9x])(?![0-9])|[a-z0-9._+-]@[a-z0-9.-]+\.[a-z]{2,}|(?:微信号|手机号|身份证号|银行卡号|密码|authorization|access_token)\s*[:=]"#
            return normalized.range(of: active, options: .regularExpression) == nil &&
                normalized.range(of: contact, options: .regularExpression) == nil
        }
    }

    let stages: Int
    let partners: [Int]
    let decisions: [Decision]
    var lastRoute: StudioStory.Route? { decisions.last?.route }

    var valid: Bool {
        guard (1...128).contains(stages), decisions.count <= StudioStory.maximumForks,
              stages + decisions.count <= 128, partners.count + decisions.count <= stages,
              partners.allSatisfy({ (1...128).contains($0) }),
              zip(partners, partners.dropFirst()).allSatisfy({ $0.0 < $0.1 }),
              decisions.allSatisfy({ $0.valid && !partners.contains($0.scene) }) else { return false }
        guard let first = decisions.first else { return (partners.last ?? 0) <= stages }
        // Before the first fork every stage is played. Each segment needs one visited
        // exclusive scene and space for at least one unvisited scene on the other route.
        var minimum = first.scene - 1
        for (index, decision) in decisions.enumerated() {
            let end = index + 1 < decisions.count ? decisions[index + 1].scene : 129
            let played = max(1, partners.filter { $0 > decision.scene && $0 < end }.count)
            guard end - decision.scene >= played + 2 else { return false }
            minimum += 1 + played
        }
        return stages >= minimum
    }

    var shareSummary: String {
        String(localized: "TEST · 我们走完了 \(stages) 场，做了 \(decisions.count) 次分路选择，共同解开了 \(partners.count) 道合作题。")
    }
}

struct StudioRun: Codable, Equatable {
    enum Answer {
        case kit(UUID, [String]), pick(String), order([String]), reveal, pulses(Int), field, partners(String, read: Set<Int>)
    }
    private(set) var index = 0
    private(set) var route: StudioStory.Route = .both
    private(set) var solved = false
    private(set) var kit: StudioKitBoard?
    private(set) var consequence: String?

    // Pre-graph bookmarks have only the last route, and can represent at most one choice.
    private var selections: [StudioStory.Route]?
    private var checkpoint: Data?
    var routeHistory: [StudioStory.Route] {
        selections ?? (route == .both ? [] : [route])
    }

    // Detect stale bookmarks even when an author edits a scene without changing its UUID.
    // This local consistency check is not an authorization or a server completion receipt.
    private func fingerprint(in story: StudioStory) -> Data? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        var snapshot = self
        snapshot.checkpoint = nil
        guard let content = try? encoder.encode(story), let position = try? encoder.encode(snapshot) else { return nil }
        var digest = SHA256()
        digest.update(data: content)
        digest.update(data: position)
        return Data(digest.finalize())
    }

    private mutating func bind(to story: StudioStory) {
        if selections == nil { selections = routeHistory }
        checkpoint = fingerprint(in: story)
    }

    mutating func prepareKit(in story: StudioStory, now: Date = Date()) {
        guard !solved, kit == nil, story.scenes.indices.contains(index) else { return }
        let scene = story.scenes[index]
        guard scene.game == .kit, scene.kitPromptIssue == nil, valid(in: story) else { return }
        kit = StudioKitRules.open(scene.items, scene.clueA, scene.clueB,
                                  prompt: scene.prompt, challengeId: UUID(), now: now)
        if kit != nil { bind(to: story) }
    }

    func valid(in story: StudioStory) -> Bool {
        guard (0...story.scenes.count).contains(index), story.routeIssue == nil else { return false }
        let passed = story.scenes.prefix(index + (solved ? 1 : 0))
        let history = routeHistory
        guard history.count == passed.filter({ $0.game == .fork }).count,
              !history.contains(.both), (history.last ?? .both) == route else { return false }
        if let checkpoint {
            guard selections != nil, checkpoint == fingerprint(in: story) else { return false }
        } else {
            guard selections == nil else { return false }
            if self != StudioRun(), story.hasEcho || story.scenes.filter({ $0.game == .fork }).count > 1 { return false }
        }
        if index == story.scenes.count { return !solved && kit == nil && consequence == nil }
        let scene = story.scenes[index]
        if let kit {
            guard scene.game == .kit, kit.kind == scene.items,
                  StudioKitProjection.valid(kit, prompt: scene.prompt) else { return false }
        }
        if solved && scene.game == .kit && kit == nil { return false }
        if consequence != nil && (!solved || kit == nil) { return false }
        return scene.route == .both || scene.route == route
    }

    /// Resolve the referenced fork, even if later choices have changed the active route.
    func echoText(in story: StudioStory) -> String? {
        guard solved, story.scenes.indices.contains(index), let echo = story.scenes[index].echo,
              valid(in: story), story.issue == nil else { return nil }
        let forks = story.scenes.prefix(index).filter { $0.game == .fork }
        guard let step = forks.firstIndex(where: { $0.id == echo.source }),
              routeHistory.indices.contains(step) else { return nil }
        return routeHistory[step] == .first ? echo.first : echo.second
    }

    func recap(in story: StudioStory) -> StudioRecap? {
        guard index == story.scenes.count, (1...128).contains(index),
              valid(in: story), story.issue == nil,
              let path = StudioRehearsalPlan(story: story).routes.first(where: { $0.id.choices == routeHistory })
        else { return nil }
        var decisions: [StudioRecap.Decision] = []
        var partners: [Int] = []
        for number in path.numbers {
            let scene = story.scenes[number - 1]
            if scene.game == .partners { partners.append(number) }
            if scene.game == .fork {
                let selected = path.id.choices[decisions.count]
                decisions.append(.init(scene: number, route: selected, text: scene.choices[selected == .first ? 0 : 1]))
            }
        }
        let recap = StudioRecap(stages: path.numbers.count, partners: partners, decisions: decisions)
        return recap.valid ? recap : nil
    }

    /// Stale view callbacks cannot solve a later scene. Failed guesses change no state.
    mutating func submit(_ answer: Answer, for id: UUID, in story: StudioStory) -> Bool {
        guard !solved, story.scenes.indices.contains(index) else { return false }
        let scene = story.scenes[index]
        guard scene.id == id, scene.issue == nil, valid(in: story) else { return false }
        let choices = scene.choices
        switch (scene.game, answer) {
        case (.kit, .kit(let challengeId, let values)):
            guard let kit, kit.challengeId == challengeId,
                  StudioKitRules.accepts(kit, scene.clueA, scene.clueB, values, now: Date()) else { return false }
            consequence = StudioKitRules.consequence(kit, scene.clueB, values)
        case (.quiz, .pick(let item)), (.find, .pick(let item)):
            guard item == choices.first else { return false }
        case (.order, .order(let ordered)):
            guard ordered == choices else { return false }
        case (.fork, .pick(let item)):
            guard let choice = choices.firstIndex(of: item) else { return false }
            let next: StudioStory.Route = choice == 0 ? .first : .second
            selections = routeHistory + [next]
            route = next
        case (.partners, .partners(let item, let read)):
            guard read == [1, 2], item == choices.first else { return false }
        case (.shake, .pulses(let count)):
            guard count == 3 else { return false }
        case (.scratch, .reveal), (.field, .field): break
        default: return false
        }
        solved = true
        bind(to: story)
        return true
    }

    mutating func advance(from id: UUID, in story: StudioStory) {
        guard solved, story.scenes.indices.contains(index), story.scenes[index].id == id,
              valid(in: story) else { return }
        solved = false
        kit = nil
        consequence = nil
        index += 1
        while index < story.scenes.count {
            let next = story.scenes[index].route
            if next == .both || next == route { break }
            index += 1
        }
        bind(to: story)
    }
}

struct StudioProject: Identifiable, Equatable, Codable {
    struct Edition: Identifiable, Equatable, Codable {
        let id: Int
        let story: StudioStory
        var run = StudioRun()
    }
    let id: UUID
    // The library id identifies this local copy. Only the server assigns a derived cloud project.
    let adaptation: StudioAdaptationOrigin?
    var draft: StudioStory
    private(set) var editions: [Edition] = []
    private(set) var current: Int?

    init(draft: StudioStory, adaptation: StudioAdaptationOrigin? = nil) {
        id = UUID()
        self.adaptation = adaptation
        self.draft = draft
    }

    mutating func freeze() throws {
        guard draft.issue == nil else { throw StudioArchive.Failure.invalid }
        if let existing = editions.last(where: { $0.story == draft }) {
            current = existing.id
        } else {
            let number = editions.count + 1
            editions.append(.init(id: number, story: draft))
            current = number
        }
    }

    mutating func restore(_ version: Int) {
        guard let saved = editions.first(where: { $0.id == version }) else { return }
        current = saved.id
        draft = saved.story
    }

    mutating func bookmark(_ run: StudioRun, version: Int) throws {
        guard let i = editions.firstIndex(where: { $0.id == version }), run.valid(in: editions[i].story)
        else { throw StudioArchive.Failure.invalid }
        editions[i].run = run
    }

    fileprivate enum ArchiveState { case active, isolated, invalid }

    fileprivate var archiveState: ArchiveState {
        guard adaptation?.valid != false, Set(draft.scenes.map(\.id)).count == draft.scenes.count,
              current.map({ $0 >= 1 && $0 <= editions.count }) ?? editions.isEmpty else { return .invalid }
        var state = ArchiveState.active
        for (offset, edition) in editions.enumerated() {
            guard edition.id == offset + 1, edition.run.valid(in: edition.story) else { return .invalid }
            if edition.story.storedIssue != nil {
                guard edition.story.storedIssue(receipts: nil) == nil else { return .invalid }
                state = .isolated
            }
        }
        return state
    }
}

struct StudioArchive: Codable, Equatable {
    enum Failure: Error { case invalid, storageLimit }
    static let localFile = URL.applicationSupportDirectory.appending(path: "LocalStoryStudio/library.json")

    struct FrozenCopy: Identifiable {
        let id: String
        let version: Int
        let story: StudioStory
        var adaptation: StudioAdaptationOrigin? = nil
    }

    /// Local selection only. The caller can explicitly export a story, never this identifier or the run.
    static func frozenCopies(from file: URL = localFile) throws -> [FrozenCopy] {
        try read(from: file).frozenEditions
    }

    var frozenEditions: [FrozenCopy] {
        projects.flatMap { project in
            project.editions.reversed().compactMap { edition -> FrozenCopy? in
                guard edition.story.kitPromptIssue == nil else { return nil }
                return FrozenCopy(id: "\(project.id.uuidString)-v\(edition.id)", version: edition.id, story: edition.story,
                           adaptation: project.adaptation)
            }
        }
    }

    var projects: [StudioProject]
    private let isolated: [StudioProject]
    var isolatedCount: Int { isolated.count }
    private static let maximumBytes = 8 * 1024 * 1024

    init(projects: [StudioProject] = []) {
        self.projects = projects
        isolated = []
    }

    private enum Keys: String, CodingKey { case projects }

    init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: Keys.self)
        let all = try fields.decode([StudioProject].self, forKey: .projects)
        guard Set(all.map(\.id)).count == all.count else { throw Failure.invalid }
        var kept: [StudioProject] = [], hidden: [StudioProject] = []
        for project in all {
            switch project.archiveState {
            case .active: kept.append(project)
            case .isolated: hidden.append(project)
            case .invalid: throw Failure.invalid
            }
        }
        projects = kept
        isolated = hidden
    }

    func encode(to encoder: Encoder) throws {
        // Preserve the original storage shape and all bookmarks. New edits cannot opt into isolation.
        let all = projects + isolated
        guard Set(all.map(\.id)).count == all.count,
              projects.allSatisfy({ $0.archiveState == .active }) else { throw Failure.invalid }
        var fields = encoder.container(keyedBy: Keys.self)
        try fields.encode(all, forKey: .projects)
    }

    /// Explicit recovery returns only a new empty structure, never the old draft or its text.
    func isolatedStructure(at index: Int) throws -> StudioProject {
        guard isolated.indices.contains(index), let version = isolated[index].current else { throw Failure.invalid }
        let project = isolated[index]
        let story = project.editions[version - 1].story.emptyAdaptation()
        return StudioProject(draft: story, adaptation: project.adaptation)
    }

    static func read(from file: URL) throws -> StudioArchive {
        guard FileManager.default.fileExists(atPath: file.path) else { return .init() }
        guard let size = try file.resourceValues(forKeys: [.fileSizeKey]).fileSize,
              size <= maximumBytes else { throw Failure.storageLimit }
        return try JSONDecoder().decode(Self.self, from: Data(contentsOf: file))
    }

    func save(to file: URL) throws {
        let bytes = try JSONEncoder().encode(self)
        guard bytes.count <= Self.maximumBytes else { throw Failure.storageLimit }
        var directory = file.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        #if os(iOS)
        var attributes = URLResourceValues()
        attributes.isExcludedFromBackup = true
        try directory.setResourceValues(attributes)
        try bytes.write(to: file, options: [.atomic, .completeFileProtection])
        #else
        try bytes.write(to: file, options: .atomic)
        #endif
    }
}

extension StudioStory {
    /// Each tap starts a genuinely separate editable draft, including fresh scene identities.
    static func ferry() -> Self {
        .init(title: "渡口的蓝信封", style: .paper, scenes: [
            .init(game: .scratch, prompt: "你在家整理外婆留下的信箱。末班船今晚停航，她要寄出的那封信还压在箱底。刮去信封上沾住的旧邮票。",
                  items: "蓝信封上有一只朝左飞的纸鹤。", payoff: "外婆的便条写着「找到纸鹤，我才知道信没寄错」。"),
            .init(game: .find, prompt: "箱底有一层夹袋。找出和邮票底纹一样的东西。",
                  items: "纸鹤\n纸船\n海鸥\n风筝", payoff: "纸鹤里夹着两张便签。一张写给掌舵的人，另一张留给岸上的人。",
                  hint: "再想想蓝信封上的折纸。"),
            .init(game: .fork, prompt: "只有一张邮票。你想先替外婆回哪一张？",
                  items: "船上的人\n岸上的人", payoff: "你把另一张夹回信箱，摊开选中的便签。"),
            .init(game: .order, prompt: "船长问，回家的路还记得吗？外婆画了三格。先离开码头，绕过浮标，最后靠岸。按顺序复原航程。",
                  items: "离开码头\n绕过浮标\n靠岸", payoff: "船长认出了那条航线。他回信说，旧船退役后，船铃会留给外婆。", route: .first),
            .init(game: .quiz, prompt: "岸上看灯的人写道「日落才点灯，日出就收灯」。你替外婆约他在灯亮的那一刻见面。",
                  items: "日落\n正午\n日出", payoff: "他把第一盏灯留在了窗边。往后外婆在家里就能看见它。", route: .second),
            .init(game: .shake, prompt: "外婆在信封背后画了三道短线。轻摇或点按三次，替她敲响回家的门。",
                  payoff: "你把回信收进蓝信封。末班船停了，外婆等的那声招呼却到了。")
        ])
    }

    static func greenhouse() -> Self {
        .init(title: "温室断讯", style: .cyber, scenes: [
            .init(game: .partners, prompt: "屋顶温室停止供水。你和搭档共用一台终端，轮流查看各自的记录，合起来选出没被锁住的舱门。一个人也能轮流读。",
                  items: "蓝色三号\n红色三号\n蓝色二号", payoff: "舱门滑开。储水还够，但两条水管只能先接一条。",
                  clueA: "值班记录写着，红色舱门全部检修。", clueB: "传感器显示，二号门全部上锁。"),
            .init(game: .fork, prompt: "苗床里是今晚要发芽的新种，花房里是明天开放的旧花。先救哪一边？",
                  items: "苗床\n花房", payoff: "你把备用水管插进选中的接口。"),
            .init(game: .quiz, prompt: "幼苗的湿度目标是四成，现在只有三成。每档上升一成。该开几档？",
                  items: "一档\n二档\n三档", payoff: "种壳裂开，一点新绿顶了出来。", route: .first),
            .init(game: .order, prompt: "旧花怕冷。控制柜上写着「先加热，再开阀，浇完关阀」。复原操作顺序。",
                  items: "加热\n开阀\n关阀", payoff: "第一片花瓣在温水里展开。", route: .second),
            .init(game: .scratch, prompt: "水泵重新运转。擦去终端上的雾气，看看搭档留下的消息。",
                  items: "我已经接好另一根管子了。", payoff: "两排水滴在玻璃上汇成一条线。明天你们会一起回来。")
        ])
    }
}

/// The wire key describes a complete playthrough. A scene's route still has just three values.
struct StudioRouteKey: Hashable, Decodable {
    let choices: [StudioStory.Route]
    static let both = Self([])
    static let first = Self([.first])
    static let second = Self([.second])

    init(_ choices: [StudioStory.Route]) { self.choices = choices }

    var rawValue: String {
        choices.isEmpty ? "both" : choices.map(\.rawValue).joined(separator: "/")
    }

    var title: String {
        if choices.isEmpty { return "全程" }
        if choices.count == 1 { return choices[0] == .first ? "第一条路线" : "第二条路线" }
        return choices.map { $0 == .first ? "路线一" : "路线二" }.joined(separator: " → ")
    }

    init(from decoder: Decoder) throws {
        let field = try decoder.singleValueContainer()
        let raw = try field.decode(String.self)
        if raw == "both" { self.init([]); return }
        guard raw.utf8.count <= StudioStory.maximumForks * 7 - 1 else {
            throw DecodingError.dataCorruptedError(in: field, debugDescription: "Studio path too long")
        }
        let steps = raw.components(separatedBy: "/")
        let values = steps.compactMap { StudioStory.Route(rawValue: $0) }
        guard (1...StudioStory.maximumForks).contains(steps.count),
              values.count == steps.count, !values.contains(.both) else {
            throw DecodingError.dataCorruptedError(in: field, debugDescription: "Invalid studio path")
        }
        self.init(values)
    }
}

/// Editor-only projection. Keep the original scene numbers, without copying prompts or answer keys.
struct StudioRehearsalPlan: Equatable {
    struct Path: Equatable, Identifiable {
        let id: StudioRouteKey
        let name: String
        var numbers: [Int] = []
        var cooperative: [Int] = []
        var fieldCandidates: [Int] = []
        var archiveOnly: [Int] = []
        var spatial: [Int] = []
    }

    let routes: [Path]

    init(story: StudioStory) {
        let forks = story.scenes.filter { $0.game == .fork && $0.route == .both }
        guard forks.count <= StudioStory.maximumForks else { routes = []; return }
        var combinations: [[StudioStory.Route]] = [[]]
        for _ in forks {
            combinations = combinations.flatMap { [$0 + [.first], $0 + [.second]] }
        }
        let labels = forks.map(\.choices)
        routes = combinations.map { choices in
            let names = zip(labels, choices).map { options, route -> String in
                let offset = route == .first ? 0 : 1
                return options.indices.contains(offset) ? options[offset] : (offset == 0 ? "第一条路线" : "第二条路线")
            }
            let name = names.isEmpty ? "主线" : names.joined(separator: " → ")
            var result = Path(id: StudioRouteKey(choices), name: name)
            var selected = StudioStory.Route.both
            var segment = 0
            for (index, scene) in story.scenes.enumerated() {
                if scene.game == .fork && scene.route == .both {
                    selected = choices[segment]
                    segment += 1
                }
                guard scene.route == .both || scene.route == selected else { continue }
                let number = index + 1
                result.numbers.append(number)
                switch (scene.game, scene.items) {
                case (.partners, _), (.field, "duet"): result.cooperative.append(number)
                case (.field, "beacon"): result.spatial.append(number)
                case (.field, "site"):
                    if StudioSitePuzzle.allowsVisit(scene.clueA) { result.fieldCandidates.append(number) }
                    else { result.archiveOnly.append(number) }
                default: break
                }
            }
            return result
        }
    }
}

struct StudioRevisionDiff: Equatable {
    let added: Int
    let removed: Int
    let modified: Int
    let moved: Int
    let titleChanged: Bool
    let styleChanged: Bool

    init(old: StudioStory, new: StudioStory) {
        titleChanged = old.title != new.title
        styleChanged = old.style != new.style

        // 相同 UUID 按各自版本中的出现次序一一配对，避免重复键崩溃。
        var oldIndices: [UUID: [Int]] = [:]
        for (index, scene) in old.scenes.enumerated() {
            oldIndices[scene.id, default: []].append(index)
        }

        var occurrences: [UUID: Int] = [:]
        var newRanks = [Int?](repeating: nil, count: old.scenes.count)
        var commonCount = 0
        var modifiedCount = 0

        for scene in new.scenes {
            let occurrence = occurrences[scene.id, default: 0]
            occurrences[scene.id] = occurrence + 1

            guard let indices = oldIndices[scene.id],
                  occurrence < indices.count else {
                continue
            }

            let oldIndex = indices[occurrence]
            newRanks[oldIndex] = commonCount
            commonCount += 1

            if old.scenes[oldIndex] != scene {
                modifiedCount += 1
            }
        }

        added = new.scenes.count - commonCount
        removed = old.scenes.count - commonCount
        modified = modifiedCount

        // 仅比较共同场景的相对排名，交换两个场景计为移动两个。
        // 同一场景可以同时计入修改和移动。
        var oldRank = 0
        var movedCount = 0

        for case let newRank? in newRanks {
            if oldRank != newRank {
                movedCount += 1
            }
            oldRank += 1
        }

        moved = movedCount
    }
}

extension StudioStory {
    mutating func reidentify() {
        var replacements: [UUID: UUID] = [:]
        for i in scenes.indices {
            let replacement = UUID()
            replacements[scenes[i].id] = replacement
            scenes[i].id = replacement
        }
        for i in scenes.indices {
            if let source = scenes[i].echo?.source {
                scenes[i].echo?.source = replacements[source] ?? UUID()
            }
        }
    }

    /// Retain only the mechanism and branching. The new work has no inherited IDs or answers.
    func emptyAdaptation() -> StudioStory {
        var result = StudioStory(title: "", style: style, scenes: scenes.map { scene in
            Scene(id: scene.id, game: scene.game, prompt: "",
                  items: scene.game == .field || scene.game == .kit ? scene.items : "", payoff: "", route: scene.route,
                  clueA: scene.suggestsRoute ? Scene.directedFork : "",
                  echo: scene.echo.map { .init(source: $0.source, first: "", second: "") })
        })
        result.reidentify()
        return result
    }

    private func echoSource(at index: Int) -> Int? {
        guard let source = scenes[index].echo?.source else { return nil }
        return scenes.firstIndex { $0.id == source } ?? -1
    }

    func differentSteps(from reference: StudioStory) -> [Int] {
        (0..<max(scenes.count, reference.scenes.count)).compactMap { i in
            guard scenes.indices.contains(i), reference.scenes.indices.contains(i) else { return i + 1 }
            let a = scenes[i], b = reference.scenes[i]
            return a.route == b.route && a.capability == b.capability && a.suggestsRoute == b.suggestsRoute
                && echoSource(at: i) == reference.echoSource(at: i)
                ? nil : i + 1
        }
    }
}
