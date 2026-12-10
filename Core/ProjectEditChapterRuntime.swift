import Foundation

/// cloud-1209 content-gaps: the chapter sheet's runtime fields from the mini-program editor
/// (`pages/publish/fabu/index.wxml:1189-1280, 1330`, `theme-runtime.js`).
///
/// - 章节奖励: `chapters[].rewardText` on the topic save (D-82; one line on the chapter-end card, empty = none).
/// - 章末消耗: `themeRuntimeConfig.chapters[index].hpCost / luckCost / statCosts` (`_applyChapterCosts`).
/// - 章末配给: `themeRuntimeConfig.gameplayRuntime.survival.rations[]` keyed by the chapter's act (`_applyChapterRation`).
/// - 互斥选项: `themeRuntimeConfig.chapters[index].exclusiveGroups` (saved node ids), with the completion sync of
///   `_syncGroupCompletion` (a group counts once, so the chapter becomes ANY_N over the counted units).
/// - 背包: theme `capacity` / `allowDiscard` and this chapter's `grants[]` (`{itemId, quantity, timing}`).
/// - 途中彩蛋: `themeRuntimeConfig.chapters[index].eggs[]` (`{id, name, trigger, threshold, content, rewards}`).
///
/// Every function returns a new draft and never posts; the topic save already carries `themeRuntimeConfig`.
/// Fields this editor does not know (on the theme, a chapter row, a ration, an egg) are kept as they are.
public enum ProjectEditChapterRuntime {
    public enum Copy {
        public static let rationNoMode = "contentGaps.ration.reason.mode"
        public static let rationSaveNodes = "contentGaps.ration.reason.saveNodes"
        public static let rationNoPlay = "contentGaps.ration.reason.noPlay"
        public static let rationNoItems = "contentGaps.ration.reason.noItems"
        public static let rationPickItem = "contentGaps.ration.issue.item"
        public static let rationQuantity = "contentGaps.ration.issue.quantity"
        public static let rationFallback = "contentGaps.ration.issue.fallback"
        public static let costAmount = "contentGaps.cost.issue.amount"
        public static let groupTooSmall = "contentGaps.exclusive.issue.size"
        public static let groupOverlap = "contentGaps.exclusive.issue.overlap"
        public static let groupUnsaved = "contentGaps.exclusive.issue.unsaved"
        public static let capacity = "contentGaps.bag.issue.capacity"
        public static let grantQuantity = "contentGaps.bag.issue.grantQuantity"
        public static let eggText = "contentGaps.eggs.issue.text"
        public static let eggTrigger = "contentGaps.eggs.issue.trigger"
        public static let eggReward = "contentGaps.eggs.issue.reward"
        public static let unreadable = "mpPublish.rules.unreadable"
    }

    /// MP `maxlength="24"` on the 章节奖励 input.
    public static let rewardLimit = 24
    public static let amountRange = 0...999
    public static let rationQuantityRange = 1...999
    public static let grantQuantityRange = 1...99
    public static let capacityRange = 1...999
    public static let eggThresholdRange = 1...99_999

    // MARK: 章节奖励

    /// The opening and ending chapters have no chapter-end card, so the MP hides the field there.
    public static func showsReward(_ chapter: ProjectEditChapter) -> Bool {
        chapter.preserved["opening"] != .bool(true) && chapter.preserved["ending"]?.object == nil
    }

    public static func rewardText(_ chapter: ProjectEditChapter) -> String {
        chapter.preserved["rewardText"]?.text ?? ""
    }

    /// Empty clears the field (MP sends `''`, the player shows nothing).
    public static func settingRewardText(_ text: String, on chapter: ProjectEditChapter) -> ProjectEditChapter {
        var next = chapter
        let value = String(text.prefix(rewardLimit))
        if value.isEmpty && next.preserved["rewardText"] == nil { return next }
        next.preserved["rewardText"] = .string(value)
        return next
    }

    // MARK: Theme items (背包 rows, 配给 / 彩蛋 pickers)

    public struct Item: Identifiable, Equatable, Sendable {
        public let id: String
        public let name: String
        /// `ITEM` or `MEDAL`.
        public let kind: String
        public let wear: Bool
    }

    public static func items(in draft: ProjectEditDraft) -> [Item] {
        guard let theme = try? NativeRuntimeStructureAuthorDraft.readTheme(draft) else { return [] }
        return (theme["items"]?.array ?? []).compactMap(\.object).compactMap { row -> Item? in
            guard let id = row["id"]?.text, !id.isEmpty else { return nil }
            return Item(id: id, name: row["name"]?.text ?? "", kind: row["kind"]?.text ?? "ITEM", wear: row["wear"] == .bool(true))
        }
    }

    // MARK: 章末消耗

    public struct Cost: Identifiable, Equatable, Sendable {
        /// `HP`, `LUCK`, or a custom counter `statKey`.
        public let key: String
        public var amount: Int
        public var id: String { key }
    }

    public static func costs(in draft: ProjectEditDraft, chapterIndex: Int) -> [Cost] {
        guard let row = chapterRow(in: draft, index: chapterIndex) else { return [] }
        var out: [Cost] = []
        if let hp = row["hpCost"]?.integer, hp > 0 { out.append(Cost(key: "HP", amount: hp)) }
        if let luck = row["luckCost"]?.integer, luck > 0 { out.append(Cost(key: "LUCK", amount: luck)) }
        for cost in (row["statCosts"]?.array ?? []).compactMap(\.object) {
            if let key = cost["statKey"]?.text, !key.isEmpty { out.append(Cost(key: key, amount: cost["amount"]?.integer ?? 0)) }
        }
        return out
    }

    /// MP `purposeOptions` limited to the two built-in values; custom counters already on the chapter stay editable.
    public static func costOptions(in draft: ProjectEditDraft, chapterIndex: Int) -> [String] {
        let present = Set(costs(in: draft, chapterIndex: chapterIndex).map(\.key))
        var out: [String] = []
        if ProjectEditRuntimeStats.enabled(.hp, in: draft), !present.contains("HP") { out.append("HP") }
        if ProjectEditRuntimeStats.enabled(.luck, in: draft), !present.contains("LUCK") { out.append("LUCK") }
        return out
    }

    /// MP `_chapterCostsPatch` + `_applyChapterCosts`: writes the whole list. A chapter that never had a cost
    /// and still has none is left untouched.
    public static func settingCosts(_ list: [Cost], chapterIndex: Int, in draft: ProjectEditDraft) throws -> ProjectEditDraft {
        guard draft.chapters.indices.contains(chapterIndex) else { throw ProjectEditError.invalidDraft }
        var hp = 0, luck = 0
        var stats: [ProjectEditJSON] = []
        for cost in list {
            guard amountRange.contains(cost.amount) else { throw ProjectEditChapterRuntimeError.refused(Copy.costAmount) }
            switch cost.key {
            case "HP": hp = cost.amount
            case "LUCK": luck = cost.amount
            default:
                if cost.amount > 0 { stats.append(.object(["statKey": .string(cost.key), "amount": .number(Decimal(cost.amount))])) }
            }
        }
        var theme = try readable(draft)
        let had = !costs(in: draft, chapterIndex: chapterIndex).isEmpty
        if !had && hp == 0 && luck == 0 && stats.isEmpty { return draft }
        var row = chapterRowOrNew(theme, index: chapterIndex)
        row["hpCost"] = .number(Decimal(hp))
        row["luckCost"] = .number(Decimal(luck))
        if stats.isEmpty { row["statCosts"] = nil } else { row["statCosts"] = .array(stats) }
        theme = settingChapterRow(row, index: chapterIndex, in: theme)
        return try ProjectEditThemeRules.write(theme, into: draft)
    }

    // MARK: 章末配给

    public struct Ration: Equatable, Sendable {
        public var enabled: Bool
        public var itemID: String?
        public var quantity: Int
        /// The value taken when the item runs out: `HP` (`fallbackHpCost`) or a custom counter (`fallback.statKey`).
        public var fallbackKey: String
        public var fallbackAmount: Int
        public init(enabled: Bool, itemID: String?, quantity: Int = 1, fallbackKey: String = "HP", fallbackAmount: Int = 0) {
            self.enabled = enabled; self.itemID = itemID; self.quantity = quantity
            self.fallbackKey = fallbackKey; self.fallbackAmount = fallbackAmount
        }
    }

    public struct RationState: Equatable, Sendable {
        public let ration: Ration
        /// The chapter's act, from the quest bound to one of its saved nodes. Nil = nothing to attach to yet.
        public let actKey: String?
        /// Why the switch cannot turn on (MP `reason`), a catalog key.
        public let reasonKey: String?
        /// Consumable items: `ITEM` and not worn (MP `_openChapterRation`).
        public let items: [Item]
    }

    public static func ration(in draft: ProjectEditDraft, chapterIndex: Int) -> RationState {
        let theme = (try? NativeRuntimeStructureAuthorDraft.readTheme(draft)) ?? [:]
        let game = theme["gameplayRuntime"]?.object ?? [:]
        let act = actKey(in: draft, theme: theme, chapterIndex: chapterIndex)
        let consumables = items(in: draft).filter { $0.kind == "ITEM" && !$0.wear }
        let row = act.flatMap { key in
            (game["survival"]?.object?["rations"]?.array ?? []).compactMap(\.object).first { $0["actKey"]?.text == key }
        }
        let saved = savedNodeIDs(in: draft, chapterIndex: chapterIndex)
        let reason: String?
        if game["runtimeScope"]?.text == nil { reason = Copy.rationNoMode }
        else if act == nil { reason = saved.isEmpty ? Copy.rationSaveNodes : Copy.rationNoPlay }
        else if consumables.isEmpty { reason = Copy.rationNoItems }
        else { reason = nil }
        let fallback = row?["fallback"]?.object
        let ration = Ration(
            enabled: row != nil,
            itemID: row?["itemId"]?.text,
            quantity: row?["quantity"]?.integer ?? 1,
            fallbackKey: fallback?["statKey"]?.text ?? "HP",
            fallbackAmount: fallback?["amount"]?.integer ?? row?["fallbackHpCost"]?.integer ?? 0
        )
        return RationState(ration: ration, actKey: act, reasonKey: reason, items: consumables)
    }

    /// MP `_chapterRationIssue` + `_applyChapterRation`. Turning off removes this act's row; other acts' rows stay.
    public static func settingRation(_ ration: Ration, chapterIndex: Int, in draft: ProjectEditDraft) throws -> ProjectEditDraft {
        let state = Self.ration(in: draft, chapterIndex: chapterIndex)
        guard let act = state.actKey else {
            if ration.enabled { throw ProjectEditChapterRuntimeError.refused(state.reasonKey ?? Copy.rationSaveNodes) }
            return draft
        }
        if ration.enabled {
            if let reason = state.reasonKey { throw ProjectEditChapterRuntimeError.refused(reason) }
            guard let itemID = ration.itemID, state.items.contains(where: { $0.id == itemID }) else { throw ProjectEditChapterRuntimeError.refused(Copy.rationPickItem) }
            guard rationQuantityRange.contains(ration.quantity) else { throw ProjectEditChapterRuntimeError.refused(Copy.rationQuantity) }
            guard amountRange.contains(ration.fallbackAmount) else { throw ProjectEditChapterRuntimeError.refused(Copy.rationFallback) }
        }
        var theme = try readable(draft)
        var game = theme["gameplayRuntime"]?.object ?? [:]
        var survival = game["survival"]?.object ?? ["zeroHpPolicy": .string("BLOCK_HP_COST"), "actionLimitPolicy": .string("BLOCK_OVERFLOW")]
        let existing = (survival["rations"]?.array ?? []).compactMap(\.object)
        let previous = existing.first { $0["actKey"]?.text == act }
        var rations = existing.filter { $0["actKey"]?.text != act }
        if ration.enabled, let itemID = ration.itemID {
            var key = previous?["rationKey"]?.text ?? ""
            if key.isEmpty {
                var n = 1
                while rations.contains(where: { $0["rationKey"]?.text == "ration_\(n)" }) { n += 1 }
                key = "ration_\(n)"
            }
            var row = previous ?? [:]
            row["rationKey"] = .string(key)
            row["actKey"] = .string(act)
            row["itemId"] = .string(itemID)
            row["quantity"] = .number(Decimal(ration.quantity))
            if ration.fallbackKey == "HP" {
                row["fallbackHpCost"] = .number(Decimal(ration.fallbackAmount)); row["fallback"] = nil
            } else {
                row["fallback"] = .object(["statKey": .string(ration.fallbackKey), "amount": .number(Decimal(ration.fallbackAmount))])
                row["fallbackHpCost"] = nil
            }
            rations.append(row)
        } else if previous == nil {
            return draft
        }
        if rations.isEmpty { survival["rations"] = nil } else { survival["rations"] = .array(rations.map { ProjectEditJSON.object($0) }) }
        game["survival"] = .object(survival)
        theme["gameplayRuntime"] = .object(game)
        return try ProjectEditThemeRules.write(theme, into: draft)
    }

    // MARK: 互斥选项

    public struct SavedNode: Identifiable, Equatable, Sendable {
        public let id: Int
        public let name: String
    }

    /// MP `_chapterSavedNodes`: only nodes with a server id can join a group.
    public static func savedNodes(in draft: ProjectEditDraft, chapterIndex: Int) -> [SavedNode] {
        guard draft.chapters.indices.contains(chapterIndex) else { return [] }
        return draft.chapters[chapterIndex].nodes.compactMap { node -> SavedNode? in
            guard let id = node.localMetadata["id"]?.integer, id > 0 else { return nil }
            return SavedNode(id: id, name: node.name)
        }
    }

    public static func exclusiveGroups(in draft: ProjectEditDraft, chapterIndex: Int) -> [[Int]] {
        (chapterRow(in: draft, index: chapterIndex)?["exclusiveGroups"]?.array ?? []).map { ($0.array ?? []).compactMap(\.integer) }
    }

    /// MP `_saveChapterRules` for the group part: every group has ≥ 2 saved nodes of this chapter, no node in two
    /// groups or in `extraNodes`; with groups the chapter completes ANY_N over the counted units (a group counts once,
    /// extra nodes do not count). Removing the last group on a chapter that had rules writes `{type: ALL}`, unless
    /// the author had set ANY_N themselves.
    public static func settingExclusiveGroups(_ groups: [[Int]], chapterIndex: Int, in draft: ProjectEditDraft) throws -> ProjectEditDraft {
        guard draft.chapters.indices.contains(chapterIndex) else { throw ProjectEditError.invalidDraft }
        let ids = Set(savedNodeIDs(in: draft, chapterIndex: chapterIndex))
        let existing = chapterRow(in: draft, index: chapterIndex) ?? [:]
        let extra = (existing["extraNodes"]?.array ?? []).compactMap { $0.object?["nodeId"]?.integer }
        var used = Set(extra)
        for group in groups {
            guard group.count >= 2 else { throw ProjectEditChapterRuntimeError.refused(Copy.groupTooSmall) }
            for id in group {
                guard ids.contains(id) else { throw ProjectEditChapterRuntimeError.refused(Copy.groupUnsaved) }
                guard used.insert(id).inserted else { throw ProjectEditChapterRuntimeError.refused(Copy.groupOverlap) }
            }
        }
        let hadRules = existing["completion"] != nil || existing["exclusiveGroups"] != nil || existing["extraNodes"] != nil
        if groups.isEmpty && !hadRules { return draft }
        var theme = try readable(draft)
        var row = chapterRowOrNew(theme, index: chapterIndex)
        if groups.isEmpty {
            row["exclusiveGroups"] = nil
            if row["completion"]?.object?["type"]?.text != "ANY_N" { row["completion"] = .object(["type": .string("ALL")]) }
        } else {
            row["exclusiveGroups"] = .array(groups.map { .array($0.map { .number(Decimal($0)) }) })
            let units = draft.chapters[chapterIndex].nodes.count - extra.count - groups.reduce(0) { $0 + $1.count - 1 }
            var completion = row["completion"]?.object ?? [:]
            completion["type"] = .string("ANY_N")
            completion["quantity"] = .number(Decimal(max(1, units)))
            row["completion"] = .object(completion)
        }
        theme = settingChapterRow(row, index: chapterIndex, in: theme)
        return try ProjectEditThemeRules.write(theme, into: draft)
    }

    // MARK: 背包

    public enum GrantTiming: String, CaseIterable, Identifiable, Sendable {
        /// 不自动发放 (no grant row), 章节开始, 章节结束.
        case off = "", start = "START", end = "END"
        public var id: String { rawValue }
    }

    public struct Grant: Equatable, Sendable {
        public var timing: GrantTiming
        public var quantity: Int
    }

    public struct Backpack: Equatable, Sendable {
        public var capacity: Int
        public var allowDiscard: Bool
    }

    public static func backpack(in draft: ProjectEditDraft) -> Backpack {
        let theme = (try? NativeRuntimeStructureAuthorDraft.readTheme(draft)) ?? [:]
        return Backpack(capacity: theme["capacity"]?.integer ?? 6, allowDiscard: theme["allowDiscard"] != .bool(false))
    }

    public static func settingBackpack(_ bag: Backpack, in draft: ProjectEditDraft) throws -> ProjectEditDraft {
        let lower = items(in: draft).isEmpty ? 0 : 1
        guard bag.capacity >= lower, bag.capacity <= capacityRange.upperBound else { throw ProjectEditChapterRuntimeError.refused(Copy.capacity) }
        var theme = try readable(draft)
        theme["capacity"] = .number(Decimal(bag.capacity))
        theme["allowDiscard"] = .bool(bag.allowDiscard)
        return try ProjectEditThemeRules.write(theme, into: draft)
    }

    public static func grant(itemID: String, in draft: ProjectEditDraft, chapterIndex: Int) -> Grant {
        let row = (chapterRow(in: draft, index: chapterIndex)?["grants"]?.array ?? []).compactMap(\.object).first { $0["itemId"]?.text == itemID }
        guard let row else { return Grant(timing: .off, quantity: 1) }
        return Grant(timing: GrantTiming(rawValue: row["timing"]?.text ?? "") ?? .start, quantity: row["quantity"]?.integer ?? 1)
    }

    /// MP `onRuntimeItem` timing / quantity: 不自动发放 removes the row; otherwise one row per item.
    public static func settingGrant(_ grant: Grant, itemID: String, chapterIndex: Int, in draft: ProjectEditDraft) throws -> ProjectEditDraft {
        guard draft.chapters.indices.contains(chapterIndex), items(in: draft).contains(where: { $0.id == itemID }) else { throw ProjectEditError.invalidDraft }
        guard grantQuantityRange.contains(grant.quantity) else { throw ProjectEditChapterRuntimeError.refused(Copy.grantQuantity) }
        var theme = try readable(draft)
        var row = chapterRowOrNew(theme, index: chapterIndex)
        var grants = (row["grants"]?.array ?? []).compactMap(\.object)
        let at = grants.firstIndex { $0["itemId"]?.text == itemID }
        if grant.timing == .off {
            guard let at else { return draft }
            grants.remove(at: at)
        } else {
            var g = at.map { grants[$0] } ?? [:]
            g["itemId"] = .string(itemID)
            g["quantity"] = .number(Decimal(grant.quantity))
            g["timing"] = .string(grant.timing.rawValue)
            if let at { grants[at] = g } else { grants.append(g) }
        }
        row["grants"] = .array(grants.map { ProjectEditJSON.object($0) })
        theme = settingChapterRow(row, index: chapterIndex, in: theme)
        return try ProjectEditThemeRules.write(theme, into: draft)
    }

    // MARK: 途中彩蛋

    public enum EggTrigger: String, CaseIterable, Identifiable, Sendable {
        /// 时间 (minutes into the chapter) / 步数.
        case time = "TIME", steps = "STEPS"
        public var id: String { rawValue }
    }

    public struct EggReward: Equatable, Sendable {
        public var itemID: String
        public var quantity: Int
        public init(itemID: String = "", quantity: Int = 1) { self.itemID = itemID; self.quantity = quantity }
    }

    public struct Egg: Identifiable, Equatable, Sendable {
        public var id: String
        public var name: String
        public var content: String
        public var trigger: EggTrigger
        public var threshold: Int
        public var rewards: [EggReward]
        /// Fields this editor does not show, written back unchanged.
        public var extra: [String: ProjectEditJSON]
        /// MP `addRuntimeEgg` defaults.
        public static func new(id: String = "e" + String(UInt64(Date().timeIntervalSince1970 * 1000), radix: 36)) -> Egg {
            Egg(id: id, name: "", content: "", trigger: .time, threshold: 10, rewards: [], extra: [:])
        }
    }

    public static func eggs(in draft: ProjectEditDraft, chapterIndex: Int) -> [Egg] {
        (chapterRow(in: draft, index: chapterIndex)?["eggs"]?.array ?? []).compactMap(\.object).enumerated().map { offset, row -> Egg in
            var extra = row
            for key in ["id", "name", "content", "trigger", "threshold", "rewards"] { extra[key] = nil }
            let rewards = (row["rewards"]?.array ?? []).compactMap(\.object).map {
                EggReward(itemID: $0["itemId"]?.text ?? "", quantity: $0["quantity"]?.integer ?? 1)
            }
            return Egg(id: row["id"]?.text ?? "egg-\(offset)", name: row["name"]?.text ?? "", content: row["content"]?.text ?? "",
                       trigger: EggTrigger(rawValue: row["trigger"]?.text ?? "") ?? .time,
                       threshold: row["threshold"]?.integer ?? 10, rewards: rewards, extra: extra)
        }
    }

    /// MP `chapterIssue` egg part, as a catalog key; nil when the list is fine.
    public static func eggIssue(_ list: [Egg], in draft: ProjectEditDraft) -> String? {
        let ids = Set(items(in: draft).map(\.id))
        for egg in list {
            if egg.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || egg.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return Copy.eggText }
            if !eggThresholdRange.contains(egg.threshold) { return Copy.eggTrigger }
            for reward in egg.rewards where !ids.contains(reward.itemID) || !grantQuantityRange.contains(reward.quantity) { return Copy.eggReward }
        }
        return nil
    }

    /// The MP writes each edit as it happens and checks on close; this does the same, so an unfinished egg is kept
    /// and `eggIssue` is shown beside it.
    public static func settingEggs(_ list: [Egg], chapterIndex: Int, in draft: ProjectEditDraft) throws -> ProjectEditDraft {
        guard draft.chapters.indices.contains(chapterIndex) else { throw ProjectEditError.invalidDraft }
        if list.isEmpty && chapterRow(in: draft, index: chapterIndex)?["eggs"] == nil { return draft }
        var theme = try readable(draft)
        var row = chapterRowOrNew(theme, index: chapterIndex)
        row["eggs"] = .array(list.map { egg in
            var out = egg.extra
            out["id"] = .string(egg.id)
            out["name"] = .string(egg.name)
            out["content"] = .string(egg.content)
            out["trigger"] = .string(egg.trigger.rawValue)
            out["threshold"] = .number(Decimal(egg.threshold))
            out["rewards"] = .array(egg.rewards.map { .object(["itemId": .string($0.itemID), "quantity": .number(Decimal($0.quantity))]) })
            return .object(out)
        })
        theme = settingChapterRow(row, index: chapterIndex, in: theme)
        return try ProjectEditThemeRules.write(theme, into: draft)
    }

    // MARK: Rows

    static func readable(_ draft: ProjectEditDraft) throws -> [String: ProjectEditJSON] {
        guard let theme = try? NativeRuntimeStructureAuthorDraft.readTheme(draft) else {
            throw ProjectEditChapterRuntimeError.refused(Copy.unreadable)
        }
        // MP `config()`: a topic with no runtime config yet starts from the defaults.
        return theme.isEmpty ? ProjectEditThemeRules.defaults : theme
    }

    static func chapterRow(in draft: ProjectEditDraft, index: Int) -> [String: ProjectEditJSON]? {
        guard let theme = try? NativeRuntimeStructureAuthorDraft.readTheme(draft) else { return nil }
        return chapterRow(theme, index: index)
    }

    static func chapterRow(_ theme: [String: ProjectEditJSON], index: Int) -> [String: ProjectEditJSON]? {
        (theme["chapters"]?.array ?? []).compactMap(\.object).first { $0["index"]?.integer == index }
    }

    /// MP `chapter(c, index)`: a new row is `{index, hpCost: 0, luckCost: 0, grants: [], eggs: []}`.
    static func chapterRowOrNew(_ theme: [String: ProjectEditJSON], index: Int) -> [String: ProjectEditJSON] {
        chapterRow(theme, index: index) ?? ["index": .number(Decimal(index)), "hpCost": .number(0), "luckCost": .number(0),
                                            "grants": .array([]), "eggs": .array([])]
    }

    static func settingChapterRow(_ row: [String: ProjectEditJSON], index: Int, in theme: [String: ProjectEditJSON]) -> [String: ProjectEditJSON] {
        var next = theme
        var rows = theme["chapters"]?.array ?? []
        if let at = rows.firstIndex(where: { $0.object?["index"]?.integer == index }) { rows[at] = .object(row) } else { rows.append(.object(row)) }
        next["chapters"] = .array(rows)
        return next
    }

    static func savedNodeIDs(in draft: ProjectEditDraft, chapterIndex: Int) -> [Int] {
        savedNodes(in: draft, chapterIndex: chapterIndex).map(\.id)
    }

    /// MP `_chapterActKey`: the act of the first quest bound to one of this chapter's saved nodes.
    static func actKey(in draft: ProjectEditDraft, theme: [String: ProjectEditJSON], chapterIndex: Int) -> String? {
        let ids = Set(savedNodeIDs(in: draft, chapterIndex: chapterIndex))
        guard !ids.isEmpty else { return nil }
        let quests = (theme["gameplayRuntime"]?.object?["quests"]?.array ?? []).compactMap(\.object)
        guard let key = quests.first(where: { ids.contains($0["nodeId"]?.integer ?? -1) })?["actKey"]?.text, !key.isEmpty else { return nil }
        return key
    }
}

public enum ProjectEditChapterRuntimeError: Error, Equatable {
    case refused(String)
}
