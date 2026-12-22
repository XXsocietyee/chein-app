import Foundation

/// Keys the editor keeps on the draft and must not post. `routeRules` is the local route-sentence
/// home (`ProjectEditChapterRulesSection`). `completionMode` / `minNodes` were an earlier local
/// stand-in for `themeRuntimeConfig.chapters[].completion` and are never a server field.
public enum ProjectEditUnknownFields {
    public static let chapterLocalOnly: Set<String> = ["routeRules", "completionMode", "minNodes"]
    private static let chapterStructural: Set<String> = ["name", "description", "nodes", "cmsTopicNodeList", "blocks", "blocksJson", "schemaVersion", "required", "opening", "ending", "id"]
    private static let nodeWritten: Set<String> = ["name", "sortID", "nodeTime", "description", "address", "longitude", "latitude", "imgUrl", "templateId", "clientNodeKey"]
    /// The joined template read (`templateInfo`, with its `advancedConfigJson`) belongs to the template, not the topic save.
    private static let nodeReadOnly: Set<String> = ["templateInfo"]

    public static func isChapterLocalOnly(_ key: String) -> Bool {
        key.hasPrefix("_") || chapterLocalOnly.contains(key)
    }

    /// Copies every source key the typed decoder does not already own, so a field this editor
    /// does not show still comes back on the next save (`preserve-json-edit.js`).
    public static func captureChapter(_ source: [String: ProjectEditJSON], into chapter: inout ProjectEditChapter) {
        for (key, value) in source where !chapterStructural.contains(key) && !isChapterLocalOnly(key) && chapter.preserved[key] == nil {
            chapter.preserved[key] = value
        }
    }

    public static func applyChapter(_ payload: inout [String: ProjectEditJSON], from chapter: ProjectEditChapter) {
        for (key, value) in chapter.preserved where payload[key] == nil && !chapterStructural.contains(key) && !isChapterLocalOnly(key) {
            payload[key] = value
        }
    }

    public static func applyNode(_ row: inout [String: ProjectEditJSON], from node: ProjectEditNode, editing: Bool) {
        for (key, value) in node.localMetadata {
            // The chosen template is referenced by ID. Its private editor snapshot is never a node field.
            if key == "templateInfo" || key == "advancedConfigJson" { continue }
            if row[key] != nil || nodeWritten.contains(key) || nodeReadOnly.contains(key) || key.hasPrefix("_") { continue }
            if key == "id" && !editing { continue }
            row[key] = value
        }
    }
}

/// Chapter sheet writes from `pages/publish/fabu/index.wxml` and `theme-runtime.js`.
/// Shown fields are patched. Every other key on the theme object and on the chapter row stays.
public enum ProjectEditChapterAuthoring {
    public static let rewardLimit = 24
    public static let ownSlot = "__own"
    public static let slotPattern = "^[a-z][a-z0-9_]{0,31}$"

    public struct Completion: Equatable, Sendable {
        public var all: Bool
        public var quantity: Int
        public var overflowSlot: String
        public init(all: Bool = true, quantity: Int = 1, overflowSlot: String = "") {
            self.all = all; self.quantity = quantity; self.overflowSlot = overflowSlot
        }
    }

    public struct Cost: Equatable, Sendable {
        public var hp: Int
        public var luck: Int
        public var stats: [(key: String, amount: Int)]
        public init(hp: Int = 0, luck: Int = 0, stats: [(key: String, amount: Int)] = []) {
            self.hp = hp; self.luck = luck; self.stats = stats
        }
        public static func == (lhs: Cost, rhs: Cost) -> Bool {
            lhs.hp == rhs.hp && lhs.luck == rhs.luck && lhs.stats.elementsEqual(rhs.stats, by: { $0.key == $1.key && $0.amount == $1.amount })
        }
    }

    public struct Ration: Equatable, Sendable {
        public var enabled: Bool
        public var actKey: String
        public var rationKey: String
        public var itemID: String
        public var quantity: Int
        public var fallbackKey: String
        public var fallbackAmount: Int
        public init(enabled: Bool = false, actKey: String = "", rationKey: String = "", itemID: String = "", quantity: Int = 1, fallbackKey: String = "HP", fallbackAmount: Int = 0) {
            self.enabled = enabled; self.actKey = actKey; self.rationKey = rationKey; self.itemID = itemID
            self.quantity = quantity; self.fallbackKey = fallbackKey; self.fallbackAmount = fallbackAmount
        }
    }

    public struct EggReward: Equatable, Sendable { public var itemID: String; public var quantity: Int
        public init(itemID: String, quantity: Int) { self.itemID = itemID; self.quantity = quantity }
    }
    public struct Egg: Equatable, Identifiable, Sendable {
        public var id: String
        public var name: String
        public var trigger: String
        public var threshold: Int
        public var content: String
        public var rewards: [EggReward]
        public init(id: String, name: String = "", trigger: String = "TIME", threshold: Int = 10, content: String = "", rewards: [EggReward] = []) {
            self.id = id; self.name = name; self.trigger = trigger; self.threshold = threshold; self.content = content; self.rewards = rewards
        }
    }

    public struct Grant: Equatable, Sendable {
        public var itemID: String
        public var quantity: Int
        public var timing: String
        public init(itemID: String, quantity: Int, timing: String) { self.itemID = itemID; self.quantity = quantity; self.timing = timing }
    }

    public static func isBookend(_ chapter: ProjectEditChapter) -> Bool {
        chapter.preserved["opening"] == .bool(true) || chapter.preserved["ending"] != nil && chapter.preserved["ending"] != .null && chapter.preserved["ending"] != .bool(false)
    }

    public static func rewardText(in chapter: ProjectEditChapter) -> String { chapter.preserved["rewardText"]?.text ?? "" }

    /// Empty reward text is hidden, not stored. Opening and ending chapters do not carry a reward
    /// (`index.js` clears it; the sheet hides the field).
    public static func setReward(_ text: String, on chapter: inout ProjectEditChapter) {
        if isBookend(chapter) { chapter.preserved.removeValue(forKey: "rewardText"); return }
        let clipped = clipUTF16(text, rewardLimit)
        if clipped.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { chapter.preserved.removeValue(forKey: "rewardText") }
        else { chapter.preserved["rewardText"] = .string(clipped) }
    }

    public static func video(in chapter: ProjectEditChapter) -> (url: String, poster: String) {
        (chapter.preserved["videoUrl"]?.text ?? "", chapter.preserved["videoPosterUrl"]?.text ?? "")
    }

    /// Opening and ending only. Any other chapter drops both refs (`index.js` around the chapter video clear).
    public static func setVideo(url: String, poster: String, on chapter: inout ProjectEditChapter) {
        guard isBookend(chapter) else {
            if chapter.preserved["videoUrl"] != nil { chapter.preserved["videoUrl"] = .string("") }
            if chapter.preserved["videoPosterUrl"] != nil { chapter.preserved["videoPosterUrl"] = .string("") }
            return
        }
        chapter.preserved["videoUrl"] = .string(url)
        chapter.preserved["videoPosterUrl"] = .string(poster)
    }

    public static func clearVideoIfNeeded(_ chapter: inout ProjectEditChapter) {
        if !isBookend(chapter) { setVideo(url: "", poster: "", on: &chapter) }
    }

    public static func completion(in draft: ProjectEditDraft, chapterIndex: Int) -> Completion {
        let row = chapterRow(read(draft), index: chapterIndex)
        let object = row?["completion"]?.object
        let any = object?["type"] == .string("ANY_N")
        return Completion(all: !any, quantity: object?["quantity"]?.integer ?? 1, overflowSlot: object?["overflowSlot"]?.text ?? "")
    }

    public static func costs(in draft: ProjectEditDraft, chapterIndex: Int) -> Cost {
        let row = chapterRow(read(draft), index: chapterIndex)
        let stats = (row?["statCosts"]?.array ?? []).compactMap { item -> (key: String, amount: Int)? in
            guard let object = item.object, let key = object["statKey"]?.text, let amount = object["amount"]?.integer else { return nil }
            return (key, amount)
        }
        return Cost(hp: row?["hpCost"]?.integer ?? 0, luck: row?["luckCost"]?.integer ?? 0, stats: stats)
    }

    public static func exclusiveGroups(in draft: ProjectEditDraft, chapterIndex: Int) -> [[Int]] {
        let row = chapterRow(read(draft), index: chapterIndex)
        return (row?["exclusiveGroups"]?.array ?? []).compactMap { group in
            group.array?.compactMap(\.integer)
        }
    }

    public static func eggs(in draft: ProjectEditDraft, chapterIndex: Int) -> [Egg] {
        let row = chapterRow(read(draft), index: chapterIndex)
        return (row?["eggs"]?.array ?? []).compactMap(egg)
    }

    public static func grants(in draft: ProjectEditDraft, chapterIndex: Int) -> [Grant] {
        let row = chapterRow(read(draft), index: chapterIndex)
        return (row?["grants"]?.array ?? []).compactMap { item in
            guard let object = item.object, let id = object["itemId"]?.text, let quantity = object["quantity"]?.integer, let timing = object["timing"]?.text else { return nil }
            return Grant(itemID: id, quantity: quantity, timing: timing)
        }
    }

    public static func ration(in draft: ProjectEditDraft, chapterIndex: Int) -> Ration {
        let theme = read(draft)
        let act = actKey(theme, chapter: draft.chapters.indices.contains(chapterIndex) ? draft.chapters[chapterIndex] : nil)
        let rows = theme["gameplayRuntime"]?.object?["survival"]?.object?["rations"]?.array ?? []
        guard let act, let row = rows.compactMap(\.object).first(where: { $0["actKey"]?.text == act }) else {
            return Ration(enabled: false, actKey: act ?? "")
        }
        let fallback = row["fallback"]?.object
        return Ration(enabled: true, actKey: act, rationKey: row["rationKey"]?.text ?? "", itemID: row["itemId"]?.text ?? "",
                      quantity: row["quantity"]?.integer ?? 1,
                      fallbackKey: fallback?["statKey"]?.text ?? "HP",
                      fallbackAmount: fallback?["amount"]?.integer ?? row["fallbackHpCost"]?.integer ?? 0)
    }

    public static func capacity(in draft: ProjectEditDraft) -> Int { read(draft)["capacity"]?.integer ?? 6 }
    public static func allowDiscard(in draft: ProjectEditDraft) -> Bool {
        if case .bool(let value) = read(draft)["allowDiscard"] { return value }
        return true
    }

    /// Writes completion, overflow, exclusive groups, and leaves `extraNodes` and every other row key in place.
    /// Returns the mini-program issue string when the write is refused. Nil means the draft was updated.
    @discardableResult
    public static func saveRules(_ completion: Completion, groups: [[Int]], chapterIndex: Int, nodeIDs: [Int], in draft: inout ProjectEditDraft) -> String? {
        var theme = read(draft)
        let saved = Set(nodeIDs)
        let kept = groups.map { $0.filter { saved.contains($0) } }.filter { $0.count >= 2 }
        var next = completion
        if !kept.isEmpty {
            let units = max(1, nodeIDs.count - kept.reduce(0) { $0 + max(0, $1.count - 1) })
            next.all = false
            next.quantity = min(max(1, next.quantity), units)
        }
        if let issue = ruleIssue(next, groups: kept, nodeIDs: saved, extra: extraNodeIDs(chapterRow(theme, index: chapterIndex))) { return issue }
        let had = hadRules(chapterRow(theme, index: chapterIndex))
        theme = updateChapter(theme, index: chapterIndex, create: had || !next.all || !kept.isEmpty) { row in
            if next.all {
                if had { row["completion"] = .object(["type": .string("ALL")]) } else { row.removeValue(forKey: "completion") }
                row.removeValue(forKey: "exclusiveGroups")
            } else {
                var object: [String: ProjectEditJSON] = ["type": .string("ANY_N"), "quantity": .number(Decimal(next.quantity))]
                let slot = next.overflowSlot.trimmingCharacters(in: .whitespacesAndNewlines)
                if !slot.isEmpty { object["overflowSlot"] = .string(slot) }
                row["completion"] = .object(object)
                if kept.isEmpty { row.removeValue(forKey: "exclusiveGroups") }
                else { row["exclusiveGroups"] = .array(kept.map { .array($0.map { .number(Decimal($0)) }) }) }
            }
        }
        draft = write(theme, into: draft)
        return nil
    }

    /// `单独额度` becomes a fresh `overflow_<n>` slot (`onChapterOverflowPick` when the pick is `__own`).
    public static func uniqueOverflowSlot(chapterIndex: Int, existing: [String]) -> String {
        var name = "overflow_\(chapterIndex + 1)", number = 2
        while existing.contains(name) { name = "overflow_\(chapterIndex + 1)_\(number)"; number += 1 }
        return name
    }

    @discardableResult
    public static func saveCosts(_ cost: Cost, chapterIndex: Int, in draft: inout ProjectEditDraft) -> String? {
        guard (0...999).contains(cost.hp), (0...999).contains(cost.luck), cost.stats.allSatisfy({ (0...999).contains($0.amount) && !$0.key.isEmpty }) else {
            return "请开启对应数值，并填写 0 到 999 的章节消耗"
        }
        var theme = read(draft)
        let existing = chapterRow(theme, index: chapterIndex)
        let had = (existing?["hpCost"]?.integer ?? 0) > 0 || (existing?["luckCost"]?.integer ?? 0) > 0 || !(existing?["statCosts"]?.array ?? []).isEmpty
        if !had && cost.hp == 0 && cost.luck == 0 && cost.stats.isEmpty { return nil }
        theme = updateChapter(theme, index: chapterIndex, create: true) { row in
            row["hpCost"] = .number(Decimal(cost.hp))
            row["luckCost"] = .number(Decimal(cost.luck))
            if cost.stats.isEmpty { row.removeValue(forKey: "statCosts") }
            else { row["statCosts"] = .array(cost.stats.map { .object(["statKey": .string($0.key), "amount": .number(Decimal($0.amount))]) }) }
        }
        draft = write(theme, into: draft)
        return nil
    }

    @discardableResult
    public static func saveRation(_ ration: Ration, chapterIndex: Int, in draft: inout ProjectEditDraft) -> String? {
        var theme = read(draft)
        let chapter = draft.chapters.indices.contains(chapterIndex) ? draft.chapters[chapterIndex] : nil
        let act = ration.actKey.isEmpty ? actKey(theme, chapter: chapter) : ration.actKey
        guard let act, !act.isEmpty else { return ration.enabled ? "请先保存本章节点" : nil }
        if ration.enabled {
            guard !ration.itemID.isEmpty else { return "请选择章末配给的物品" }
            guard (1...999).contains(ration.quantity) else { return "配给数量须为 1 到 999 的整数" }
            guard (0...999).contains(ration.fallbackAmount) else { return "物品不足时减少的数值须为 0 到 999 的整数" }
        }
        var game = theme["gameplayRuntime"]?.object ?? [:]
        var survival = game["survival"]?.object ?? [:]
        var rows = (survival["rations"]?.array ?? []).compactMap(\.object).filter { $0["actKey"]?.text != act }
        if ration.enabled {
            var key = ration.rationKey
            if key.isEmpty {
                var number = 1
                let taken = Set(rows.compactMap { $0["rationKey"]?.text })
                while taken.contains("ration_\(number)") { number += 1 }
                key = "ration_\(number)"
            }
            var row: [String: ProjectEditJSON] = ["rationKey": .string(key), "actKey": .string(act), "itemId": .string(ration.itemID), "quantity": .number(Decimal(ration.quantity))]
            if ration.fallbackKey == "HP" { row["fallbackHpCost"] = .number(Decimal(ration.fallbackAmount)) }
            else { row["fallback"] = .object(["statKey": .string(ration.fallbackKey), "amount": .number(Decimal(ration.fallbackAmount))]) }
            rows.append(row)
        }
        if rows.isEmpty { survival.removeValue(forKey: "rations") } else { survival["rations"] = .array(rows.map { .object($0) }) }
        if survival.isEmpty { game.removeValue(forKey: "survival") } else { game["survival"] = .object(survival) }
        if game.isEmpty { theme.removeValue(forKey: "gameplayRuntime") } else { theme["gameplayRuntime"] = .object(game) }
        draft = write(theme, into: draft)
        return nil
    }

    @discardableResult
    public static func saveEggs(_ eggs: [Egg], chapterIndex: Int, in draft: inout ProjectEditDraft) -> String? {
        for egg in eggs {
            if egg.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || egg.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return "请填写彩蛋名称和内容" }
            if !["TIME", "STEPS"].contains(egg.trigger) || !(1...99999).contains(egg.threshold) { return "请填写彩蛋触发方式与数值" }
            if egg.rewards.contains(where: { $0.itemID.isEmpty || !(1...99).contains($0.quantity) }) { return "请选择彩蛋奖励并填写数量" }
        }
        var theme = read(draft)
        theme = updateChapter(theme, index: chapterIndex, create: !eggs.isEmpty) { row in
            var previous: [String: [String: ProjectEditJSON]] = [:]
            for item in row["eggs"]?.array ?? [] {
                guard let object = item.object, let id = object["id"]?.text else { continue }
                previous[id] = object
            }
            row["eggs"] = .array(eggs.map { egg in
                var object = previous[egg.id] ?? [:]
                object["id"] = .string(egg.id); object["name"] = .string(egg.name); object["trigger"] = .string(egg.trigger)
                object["threshold"] = .number(Decimal(egg.threshold)); object["content"] = .string(egg.content)
                object["rewards"] = .array(egg.rewards.map { reward in
                    .object(["itemId": .string(reward.itemID), "quantity": .number(Decimal(reward.quantity))])
                })
                return .object(object)
            })
        }
        draft = write(theme, into: draft)
        return nil
    }

    public static func saveBackpack(capacity: Int, allowDiscard: Bool, grants: [Grant], chapterIndex: Int, in draft: inout ProjectEditDraft) -> String? {
        let itemCount = (read(draft)["items"]?.array ?? []).count
        let lower = itemCount > 0 ? 1 : 0
        guard (lower...999).contains(capacity) else { return "物品容量请输入 1 到 999 的整数" }
        if grants.contains(where: { !(1...99).contains($0.quantity) || !["START", "END"].contains($0.timing) }) { return "发放数量请输入 1 到 99 的整数" }
        var theme = read(draft)
        theme["capacity"] = .number(Decimal(capacity))
        theme["allowDiscard"] = .bool(allowDiscard)
        theme = updateChapter(theme, index: chapterIndex, create: !grants.isEmpty) { row in
            row["grants"] = .array(grants.map { .object(["itemId": .string($0.itemID), "quantity": .number(Decimal($0.quantity)), "timing": .string($0.timing)]) })
        }
        draft = write(theme, into: draft)
        return nil
    }

    public static func items(in draft: ProjectEditDraft) -> [(id: String, name: String)] {
        (read(draft)["items"]?.array ?? []).compactMap { item in
            guard let object = item.object, let id = object["id"]?.text else { return nil }
            return (id, object["name"]?.text ?? id)
        }
    }

    // MARK: - theme document

    static func read(_ draft: ProjectEditDraft) -> [String: ProjectEditJSON] {
        (try? NativeRuntimeStructureAuthorDraft.readTheme(draft)) ?? [:]
    }

    static func write(_ theme: [String: ProjectEditJSON], into draft: ProjectEditDraft) -> ProjectEditDraft {
        var next = theme
        let previous = draft.preserved["themeRuntimeConfig"]?.text.flatMap { raw in try? ApprovedTopicReleaseWire.envelope(Data(raw.utf8)) } ?? [:]
        let defaults: [(String, ProjectEditJSON)] = [("allowDiscard", .bool(true)), ("grants", .array([])), ("events", .array([]))]
        for (key, fallback) in defaults where previous[key] == nil && next[key] == fallback { next.removeValue(forKey: key) }
        return (try? ProjectEditThemeRules.write(next, into: draft)) ?? draft
    }

    private static func chapterRow(_ theme: [String: ProjectEditJSON], index: Int) -> [String: ProjectEditJSON]? {
        (theme["chapters"]?.array ?? []).compactMap(\.object).first { $0["index"]?.integer == index }
    }

    private static func hadRules(_ row: [String: ProjectEditJSON]?) -> Bool {
        guard let row else { return false }
        return row["completion"] != nil || row["exclusiveGroups"] != nil || row["extraNodes"] != nil
    }

    private static func extraNodeIDs(_ row: [String: ProjectEditJSON]?) -> Set<Int> {
        Set((row?["extraNodes"]?.array ?? []).compactMap { $0.object?["nodeId"]?.integer })
    }

    private static func updateChapter(_ theme: [String: ProjectEditJSON], index: Int, create: Bool, _ body: (inout [String: ProjectEditJSON]) -> Void) -> [String: ProjectEditJSON] {
        var theme = theme
        var rows = theme["chapters"]?.array ?? []
        if let found = rows.firstIndex(where: { $0.object?["index"]?.integer == index }), var object = rows[found].object {
            body(&object)
            rows[found] = .object(object)
        } else if create {
            var row: [String: ProjectEditJSON] = ["index": .number(Decimal(index)), "hpCost": .number(0), "luckCost": .number(0), "grants": .array([]), "eggs": .array([])]
            body(&row)
            rows.append(.object(row))
        }
        if rows.isEmpty && theme["chapters"] == nil { return theme }
        theme["chapters"] = .array(rows)
        return theme
    }

    static func actKey(_ theme: [String: ProjectEditJSON], chapter: ProjectEditChapter?) -> String? {
        guard let chapter else { return nil }
        let ids = Set(chapter.nodes.compactMap { $0.localMetadata["id"]?.integer })
        return (theme["gameplayRuntime"]?.object?["quests"]?.array ?? []).compactMap(\.object).first { ids.contains($0["nodeId"]?.integer ?? 0) }?["actKey"]?.text
    }

    private static func ruleIssue(_ completion: Completion, groups: [[Int]], nodeIDs: Set<Int>, extra: Set<Int>) -> String? {
        var used = extra
        for group in groups {
            if group.count < 2 { return "互斥选项每组至少选择 2 个节点" }
            for id in group {
                if !nodeIDs.contains(id) { return "互斥选项须先保存，且必须属于本章" }
                if used.contains(id) { return "节点不能同时属于多个互斥组或额外节点" }
                used.insert(id)
            }
        }
        if !completion.all {
            let count = nodeIDs.count - extra.count - groups.reduce(0) { $0 + $1.count - 1 }
            if !(1...max(count, 1)).contains(completion.quantity) || completion.quantity > count { return "任选数量须在 1 到本章可完成的节点数之间" }
            let slot = completion.overflowSlot.trimmingCharacters(in: .whitespacesAndNewlines)
            if !slot.isEmpty && slot.range(of: slotPattern, options: .regularExpression) == nil {
                return "超量任务槽名称须以小写字母开头，只能使用小写字母、数字或下划线，最多 32 位"
            }
        }
        return nil
    }

    private static func egg(_ value: ProjectEditJSON) -> Egg? {
        guard let object = value.object, let id = object["id"]?.text else { return nil }
        let rewards = (object["rewards"]?.array ?? []).compactMap { item -> EggReward? in
            guard let row = item.object, let itemID = row["itemId"]?.text, let quantity = row["quantity"]?.integer else { return nil }
            return EggReward(itemID: itemID, quantity: quantity)
        }
        return Egg(id: id, name: object["name"]?.text ?? "", trigger: object["trigger"]?.text ?? "TIME", threshold: object["threshold"]?.integer ?? 10, content: object["content"]?.text ?? "", rewards: rewards)
    }

    private static func clipUTF16(_ text: String, _ limit: Int) -> String {
        guard text.utf16.count > limit else { return text }
        return String(decoding: text.utf16.prefix(limit), as: UTF16.self)
    }
}

/// `pages/publish/fabu/theme-media.js` `uploadChapterVideo`. The route is the existing
/// `api/common/uploadOSS` upload. Poster then video. Stored refs are `media-asset:` + assetId.
public enum ProjectEditChapterVideoUpload {
    public static let path = "api/common/uploadOSS"
    public static let maxBytes = 10 * 1024 * 1024
    public static let posterName = "poster.jpg"
    public static let videoName = "chapter.mp4"

    public static func reference(assetID: String) -> String? {
        guard assetID.range(of: "^[1-9][0-9]{0,18}$", options: .regularExpression) != nil else { return nil }
        return "media-asset:" + assetID
    }

    /// Same gates as `videoError`. Empty means the file can be uploaded.
    public static func rejection(filename: String, duration: Double, bytes: Int, hasPoster: Bool) -> String? {
        if !filename.lowercased().hasSuffix(".mp4") { return "请选择 mp4 视频" }
        if !duration.isFinite || duration <= 0 || duration > 30 { return "视频不能超过 30 秒" }
        if bytes <= 0 || bytes > maxBytes { return "视频不能超过 10 MB" }
        if !hasPoster { return "无法读取视频封面，请更换文件" }
        return nil
    }

    public static func formFields(fileName: String, fileType: String) -> [String: String] {
        ["fileName": fileName, "fileType": fileType]
    }

    /// `uploadOne` `onDone`: `data.assetId`, and `reviewState === 'APPROVED'` or the review toast.
    public static func stored(assetID: String?, reviewState: String?) -> (reference: String, notice: String)? {
        guard let assetID, let reference = reference(assetID: assetID) else { return nil }
        return (reference, reviewState == "APPROVED" ? "" : "视频已提交审核，通过后可发布")
    }
}
