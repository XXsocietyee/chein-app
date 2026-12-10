import Foundation

/// `advanced-game-config.js` barter and mixer. Secret fields (`offers[].fb`, `answer`, `wrongReply`)
/// stay on the draft; this validator does not remove them.
public enum TemplateBarterMixer {
    public static let icons = ["clip", "coaster", "labels", "strap", "parcel", "tape", "book", "key", "ticket", "bag", "cup", "letter"]

    public static let barterDefault: TemplateAuthoringJSON = .object([
        "enabled": .bool(false), "title": .string(""),
        "items": .array([item("item_1"), item("item_2")]),
        "start": .array([]),
        "goals": .array([.object(["id": .string("goal_1"), "label": .string(""), "need": .string("")])]),
        "offers": .array([
            .object(["id": .string("offer_1"), "key": .string("A"), "give": .string(""), "get": .string(""), "fb": .string("")]),
            .object(["id": .string("offer_2"), "key": .string("B"), "give": .string(""), "get": .string(""), "fb": .string("")])
        ]),
        "maxTries": .number(0), "xp": .number(0)
    ])

    public static let mixerDefault: TemplateAuthoringJSON = .object([
        "enabled": .bool(false), "title": .string(""),
        "tracks": .array([
            .object(["id": .string("track_1"), "label": .string(""), "muted": .bool(false)]),
            .object(["id": .string("track_2"), "label": .string(""), "muted": .bool(true)])
        ]),
        "answer": .string(""), "wrongReply": .string(""), "captionBefore": .string(""), "captionAfter": .string(""),
        "audioBefore": .string(""), "audioAfter": .string(""), "maxTries": .number(0), "xp": .number(0)
    ])

    public static func issues(_ draft: TemplateAdvancedDraft) -> [String] {
        var result: [String] = []
        if draft.enabled("barter") { result += barterIssues(draft.value["barter"]?.object ?? [:]) }
        // Adopted-library templates may leave the answer empty (`advanced-game-config.js`).
        // `TemplateAdvancedDraft` does not see `TemplateAuthoringDraft.originalTemplateID`, so an empty answer stays an error.
        if draft.enabled("mixer") { result += mixerIssues(draft.value["mixer"]?.object ?? [:], adopted: false) }
        return result
    }

    static func barterIssues(_ barter: [String: TemplateAuthoringJSON]) -> [String] {
        let title = text(barter["title"])
        if title.isEmpty { return ["换物题标题不能为空"] }
        if title.utf16.count > 40 { return ["换物题标题不能超过 40 字"] }
        let items = barter["items"]?.array ?? []
        if items.count < 2 || items.count > 10 { return ["换物题须配置 2 至 10 件物品"] }
        var itemIDs = Set<String>()
        for item in items {
            let row = item.object ?? [:]
            let name = text(row["name"])
            if name.isEmpty { return ["换物题物品名称不能为空"] }
            if name.utf16.count > 8 { return ["换物题物品名称不能超过 8 字"] }
            let icon = text(row["icon"])
            if !icon.isEmpty && !icons.contains(icon) { return ["换物题物品图标不在可选范围内"] }
            let id = text(row["id"])
            if itemIDs.contains(id) { return ["换物题物品不能重复"] }
            itemIDs.insert(id)
        }
        let start = (barter["start"]?.array ?? []).map { text($0) }
        if start.count < 1 || start.count > 6 { return ["换物题背包初始须放 1 至 6 件物品"] }
        if start.contains(where: { !itemIDs.contains($0) }) { return ["换物题背包引用了不存在的物品"] }
        let goals = barter["goals"]?.array ?? []
        if goals.count < 1 || goals.count > 3 { return ["换物题须配置 1 至 3 个目标"] }
        for goal in goals {
            let row = goal.object ?? [:]
            let label = text(row["label"])
            if label.isEmpty { return ["换物题目标名称不能为空"] }
            if label.utf16.count > 10 { return ["换物题目标名称不能超过 10 字"] }
            let need = text(row["need"]), keep = text(row["keep"])
            if need.isEmpty == keep.isEmpty { return ["换物题每个目标要选一件物品，并选「换到」或「留住」"] }
            if !itemIDs.contains(need.isEmpty ? keep : need) { return ["换物题目标引用了不存在的物品"] }
        }
        let offers = barter["offers"]?.array ?? []
        if offers.count < 2 || offers.count > 6 { return ["换物题须配置 2 至 6 条换物"] }
        var keys = Set<String>()
        for offer in offers {
            let row = offer.object ?? [:]
            let key = text(row["key"])
            if key.isEmpty { return ["换物题换物标记不能为空"] }
            if key.utf16.count > 2 { return ["换物题换物标记不能超过 2 字"] }
            if keys.contains(key) { return ["换物题换物标记不能重复"] }
            keys.insert(key)
            if !itemIDs.contains(text(row["give"])) || !itemIDs.contains(text(row["get"])) { return ["换物题换物引用了不存在的物品"] }
            if text(row["fb"]).utf16.count > 60 { return ["换物题提示不能超过 60 字"] }
        }
        guard let tries = integer(barter["maxTries"]), tries >= 0 else { return ["换物题可以交几次须为不小于 0 的整数，0 表示不限"] }
        guard let xp = integer(barter["xp"]), (0...1000).contains(xp) else { return ["换物题奖励分须为 0 至 1000"] }
        return []
    }

    static func mixerIssues(_ mixer: [String: TemplateAuthoringJSON], adopted: Bool) -> [String] {
        let title = text(mixer["title"])
        if title.isEmpty { return ["调音台标题不能为空"] }
        if title.utf16.count > 40 { return ["调音台标题不能超过 40 字"] }
        let tracks = mixer["tracks"]?.array ?? []
        if tracks.count < 2 || tracks.count > 5 { return ["调音台须配置 2 至 5 条音轨"] }
        var ids = Set<String>()
        var muted = false
        for track in tracks {
            let row = track.object ?? [:]
            let label = text(row["label"])
            if label.isEmpty { return ["音轨名称不能为空"] }
            if label.utf16.count > 6 { return ["音轨名称不能超过 6 字"] }
            let id = text(row["id"])
            if ids.contains(id) { return ["音轨不能重复"] }
            ids.insert(id)
            muted = muted || row["muted"] == .bool(true)
        }
        if !muted { return ["调音台至少要有一条开局静音的音轨"] }
        let answer = text(mixer["answer"])
        if !(adopted && answer.isEmpty) && !ids.contains(answer) { return ["调音台答案必须是其中一条音轨"] }
        if text(mixer["wrongReply"]).utf16.count > 60 { return ["调音台答错回复不能超过 60 字"] }
        if text(mixer["captionBefore"]).utf16.count > 40 { return ["复原前说明不能超过 40 字"] }
        if text(mixer["captionAfter"]).utf16.count > 40 { return ["复原后说明不能超过 40 字"] }
        for (field, name) in [("audioBefore", "复原前"), ("audioAfter", "复原后")] {
            let url = text(mixer[field])
            if url.isEmpty { continue }
            if url.utf16.count > 512 { return ["\(name)音频地址不能超过 512 字"] }
            if !isMediaURL(url) { return ["\(name)音频地址必须是 https 链接或站内路径"] }
        }
        guard let tries = integer(mixer["maxTries"]), (0...10).contains(tries) else { return ["调音台可以试几次须为 0 至 10，0 表示不限"] }
        guard let xp = integer(mixer["xp"]), (0...1000).contains(xp) else { return ["调音台奖励分须为 0 至 1000"] }
        return []
    }

    private static func item(_ id: String) -> TemplateAuthoringJSON {
        .object(["id": .string(id), "name": .string(""), "icon": .string("")])
    }
    private static func text(_ value: TemplateAuthoringJSON?) -> String {
        (value?.string ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }
    private static func integer(_ value: TemplateAuthoringJSON?) -> Int? { value?.integer }
    /// `lang.js` `isMediaUrl` with `mediaAsset: true`.
    static func isMediaURL(_ value: String) -> Bool {
        if value.hasPrefix("https://") { return true }
        if value.hasPrefix("/") && !value.hasPrefix("//") && !value.contains("\\") { return true }
        return value.range(of: "^media-asset:[1-9][0-9]{0,18}$", options: .regularExpression) != nil
    }
}
