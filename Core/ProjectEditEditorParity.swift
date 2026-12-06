import Foundation
import CryptoKit

/// `pages/publish/fabu/index.js` `reconcileClubPick` / `onClubChange`. The list is `POST api/club/my`.
public struct ProjectEditClubOption: Equatable, Identifiable, Sendable {
    public var id: Int
    public var name: String
    public init(id: Int, name: String) { self.id = id; self.name = name }
}

public enum ProjectEditClubChoice {
    /// A stored id that is still in the list stays. No id and exactly one club selects that club.
    /// Otherwise the row stays unselected (`clubIndex` -1).
    public static func resolvedID(current: Int?, clubs: [ProjectEditClubOption]) -> Int? {
        if let current, current > 0, clubs.contains(where: { $0.id == current }) { return current }
        if (current == nil || current == 0) && clubs.count == 1 { return clubs[0].id }
        if let current, current > 0, clubs.isEmpty { return current }
        return nil
    }

    /// City orienteering with a club list cannot publish until one is chosen (`index.js` before save).
    public static func publishIssue(product: ProjectEditProduct, clubID: Int?, clubs: [ProjectEditClubOption]) -> String? {
        guard product == .city, !clubs.isEmpty, resolvedID(current: clubID, clubs: clubs) == nil else { return nil }
        return "请选择路线归属的俱乐部"
    }
}

/// Node `imgUrl` is a comma-separated list, at most 9 (`fabu/index.wxml` photos 0/9).
public enum ProjectEditNodePhotos {
    public static let maximum = 9
    public static func list(_ imgUrl: String) -> [String] {
        imgUrl.split(separator: ",", omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
    }
    public static func joined(_ photos: [String]) -> String {
        photos.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }.prefix(maximum).joined(separator: ",")
    }
}

/// `pages/publish/utils/publish/template-author-fields.js` `copyPayload`.
public enum ProjectEditBoundTemplate {
    public static let copyFields = [
        "originalTemplateId", "categoryId", "title", "description", "imgUrl", "players",
        "usageLocation", "requiredMaterials", "duration", "difficulty", "isSync",
        "ruleInstructions", "merchantGuide", "rewardRulesJson", "validationMethod", "interactionType",
        "sensorType", "sensorConfig", "questionName", "questionAnswer", "feedbackText",
        "couponId", "medalImg", "medalName", "medalStyle", "questionA", "questionB",
        "questionC", "questionD", "correctAnswer", "questionImg", "questionAudio",
        "questionOptionMediaJson", "preferenceJson", "advancedConfigJson",
        "activityCategoryids", "storyText", "storyImg", "storyJson", "hint1", "hint2",
        "answerReveal", "photoRequireDesc", "photoReview", "audioUrl", "audioDuration"
    ]

    public enum Choice: String, Equatable, Sendable { case copyForThisNode, editOriginal }

    public static func sharedCount(_ draft: ProjectEditDraft, templateID: Int) -> Int {
        guard templateID > 0 else { return 0 }
        return draft.chapters.reduce(0) { count, chapter in
            count + chapter.nodes.filter { $0.templateID == templateID }.count
        }
    }

    public static func mustAsk(sharedCount: Int) -> Bool { sharedCount > 1 }

    /// Copy is a new draft: present `COPY_FIELDS` only, `isSync` forced to 0.
    public static func copyPayload(_ template: [String: ProjectEditJSON], scope: String) -> [String: ProjectEditJSON] {
        var payload: [String: ProjectEditJSON] = [:]
        for key in copyFields { if let value = template[key] { payload[key] = value } }
        payload["scope"] = .string(scope)
        payload["isSync"] = .number(0)
        return payload
    }

    public static func choice(on node: ProjectEditNode) -> Choice? {
        node.localMetadata["_boundTemplateEdit"]?.text.flatMap(Choice.init(rawValue:))
    }

    public static func setChoice(_ choice: Choice, on node: inout ProjectEditNode) {
        node.localMetadata["_boundTemplateEdit"] = .string(choice.rawValue)
    }
}

/// `template-binding.js` slots / bind, and `theme-ownership.js` plan endings.
public enum ProjectEditTemplateBinding {
    public struct Slot: Equatable, Identifiable, Sendable {
        public var key: String
        public var kind: String
        public var label: String
        public var id: String { key }
    }
    public struct Plan: Equatable, Identifiable, Sendable {
        public var planKey: String
        public var title: String
        public var id: String { planKey }
    }

    public static func nodeKey(_ node: ProjectEditNode) -> String {
        if let id = node.localMetadata["id"]?.integer, id > 0 { return String(id) }
        let local = (node.localMetadata["clientNodeKey"]?.text ?? node.id).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !local.isEmpty, local.utf16.count <= 64 else { return "" }
        return "client:" + local
    }

    public static func slots(in template: [String: ProjectEditJSON]) -> [Slot] {
        let advanced = object(template["advancedConfigJson"])
        let slots = advanced?["interactionRules"]?.object?["resourceSlots"]?.array ?? []
        return slots.compactMap { item in
            guard let row = item.object, let key = row["key"]?.text, let kind = row["kind"]?.text else { return nil }
            return Slot(key: key, kind: kind, label: row["label"]?.text ?? key)
        }
    }

    public static func plans(in template: [String: ProjectEditJSON]) -> [Plan] {
        let tools = object(template["advancedConfigJson"])?["interactionTools"]?.object
        guard tools?["decidesEnding"] == .bool(true) else { return [] }
        return (tools?["plans"]?.array ?? []).enumerated().compactMap { index, item in
            guard let row = item.object else { return nil }
            let key = row["planKey"]?.text ?? String(index + 1)
            return Plan(planKey: key, title: row["title"]?.text ?? "")
        }
    }

    public static func endingChapters(_ draft: ProjectEditDraft) -> [(id: String, title: String)] {
        draft.chapters.compactMap { chapter in
            guard isEnding(chapter), let id = chapter.preserved["id"]?.integer, id > 0 else { return nil }
            return (String(id), chapter.name.isEmpty ? "结局" : chapter.name)
        }
    }

    public static func binding(in draft: ProjectEditDraft, node: ProjectEditNode) -> [String: ProjectEditJSON] {
        let key = nodeKey(node)
        guard !key.isEmpty else { return [:] }
        return ProjectEditChapterAuthoring.read(draft)["templateBindings"]?.object?[key]?.object ?? [:]
    }

    public static func target(in binding: [String: ProjectEditJSON], slot: Slot) -> String {
        let field = slot.kind == "VALUE" ? "values" : "items"
        return binding[field]?.object?[slot.key]?.text ?? ""
    }

    /// Refuses the three mini-program bind errors. A successful write keeps every other key on the binding.
    public static func bind(_ slot: Slot, target: String, node: ProjectEditNode, slots: [Slot], in draft: inout ProjectEditDraft) -> String? {
        guard slots.contains(where: { $0.key == slot.key && $0.kind == slot.kind }) else { return "资源槽不存在" }
        guard !target.isEmpty else { return "请选择已启用的主题资源" }
        let key = nodeKey(node)
        guard !key.isEmpty else { return "资源槽不存在" }
        var theme = ProjectEditChapterAuthoring.read(draft)
        var bindings = theme["templateBindings"]?.object ?? [:]
        var row = bindings[key]?.object ?? ["templateId": node.templateID.map { .number(Decimal($0)) } ?? .null]
        let field = slot.kind == "VALUE" ? "values" : "items"
        var map = row[field]?.object ?? [:]
        if map.contains(where: { $0.key != slot.key && $0.value == .string(target) }) { return "两个资源槽不能对应同一主题资源" }
        map[slot.key] = .string(target)
        row[field] = .object(map)
        row["slotDigest"] = .string(slotDigest(slots))
        if let id = node.templateID { row["templateId"] = .number(Decimal(id)) }
        bindings[key] = .object(row)
        theme["templateBindings"] = .object(bindings)
        draft = ProjectEditChapterAuthoring.write(theme, into: draft)
        return nil
    }

    public static func planEnding(in binding: [String: ProjectEditJSON], planKey: String) -> String {
        binding["planEndings"]?.object?[planKey]?.text ?? ""
    }

    public static func setPlanEnding(_ chapterID: String, plan: Plan, plans: [Plan], node: ProjectEditNode, in draft: inout ProjectEditDraft) -> String? {
        let options = Set(endingChapters(draft).map(\.id))
        guard options.contains(chapterID) else { return "请为「\(plan.title.isEmpty ? "表决方案" : plan.title)」选择已保存的结局章" }
        let key = nodeKey(node)
        guard !key.isEmpty else { return "请为「\(plan.title.isEmpty ? "表决方案" : plan.title)」选择已保存的结局章" }
        var theme = ProjectEditChapterAuthoring.read(draft)
        var bindings = theme["templateBindings"]?.object ?? [:]
        var row = bindings[key]?.object ?? [:]
        var endings = row["planEndings"]?.object ?? [:]
        endings[plan.planKey] = .string(chapterID)
        row["planEndings"] = .object(endings)
        row["planDigest"] = .string(planDigest(plans))
        bindings[key] = .object(row)
        theme["templateBindings"] = .object(bindings)
        draft = ProjectEditChapterAuthoring.write(theme, into: draft)
        return nil
    }

    /// `theme-ownership.js` `planIssue` when the stored digest no longer matches the template plans.
    public static func planIssue(binding: [String: ProjectEditJSON], plans: [Plan], chapterIndex: Int?, finalChapterIndex: Int) -> String? {
        guard !plans.isEmpty else { return nil }
        if binding["planEndings"] != nil, binding["planDigest"]?.text != planDigest(plans) {
            return "表决方案已修改，请重新选择各方案的结局章"
        }
        return nil
    }

    public static func finalChapterIndex(_ draft: ProjectEditDraft) -> Int {
        for index in draft.chapters.indices.reversed() where !isEnding(draft.chapters[index]) { return index }
        return -1
    }

    public static func slotDigest(_ slots: [Slot]) -> String {
        let rows = slots.sorted { $0.key < $1.key }.map { slot in
            "{\"key\":\(json(slot.key)),\"kind\":\(json(slot.kind)),\"label\":\(json(slot.label)),\"required\":true}"
        }
        return sha256("[" + rows.joined(separator: ",") + "]")
    }

    public static func planDigest(_ plans: [Plan]) -> String {
        let rows = plans.map { "{\"planKey\":\(json($0.planKey)),\"title\":\(json($0.title))}" }
        return sha256("{\"count\":\(plans.count),\"plans\":[" + rows.joined(separator: ",") + "]}")
    }

    private static func isEnding(_ chapter: ProjectEditChapter) -> Bool {
        let ending = chapter.preserved["ending"]
        return ending != nil && ending != .null && ending != .bool(false)
    }

    private static func object(_ value: ProjectEditJSON?) -> [String: ProjectEditJSON]? {
        if let object = value?.object { return object }
        guard let text = value?.text, let data = text.data(using: .utf8) else { return nil }
        return (try? ApprovedTopicReleaseWire.envelope(Data(data)))
    }

    private static func json(_ text: String) -> String {
        let escaped = text.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
        return "\"\(escaped)\""
    }

    private static func sha256(_ text: String) -> String {
        SHA256.hash(data: Data(text.utf8)).map { String(format: "%02x", $0) }.joined()
    }
}

/// Pending-material state lines from `fabu/index.wxml`.
public enum ProjectEditPendingPlaceState {
    public static func configured(_ node: ProjectEditNode) -> Bool {
        !node.address.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || node.hasUsableCoordinates
    }
    public static func label(configured: Bool) -> String {
        configured ? "地点已配置 · 待归章" : "待选地点 · 不能发布"
    }
}

enum ProjectEditEditorParity {
    static func isServerNodeKey(_ key: String) -> Bool {
        !key.isEmpty && key.unicodeScalars.allSatisfy(CharacterSet.decimalDigits.contains)
    }
}

/// `fabu/index.js` `_buildCopiedDraft`: server node ids become `client:<key>` inside the copied runtime.
public extension ProjectDraftModeCopy {
    static func remapRuntimeReferences(_ theme: [String: ProjectEditJSON], nodeKeys: [String: String]) -> (theme: [String: ProjectEditJSON], notices: [String]) {
        var theme = theme
        var notices: [String] = []
        if var chapters = theme["chapters"]?.array?.compactMap(\.object) {
            for index in chapters.indices {
                var lost: [String] = []
                if let groups = chapters[index]["exclusiveGroups"]?.array {
                    let next = groups.compactMap { group -> ProjectEditJSON? in
                        let ids = (group.array ?? []).compactMap { item -> String? in
                            guard let raw = item.text ?? item.integer.map(String.init) else { return nil }
                            return nodeKeys[raw]
                        }
                        let ok = ids.count >= 2 && ids.count == (group.array ?? []).count
                        if !ok { lost.append("互斥选项") }
                        return ok ? .array(ids.map { .string($0) }) : nil
                    }
                    if next.isEmpty { chapters[index].removeValue(forKey: "exclusiveGroups") }
                    else { chapters[index]["exclusiveGroups"] = .array(next) }
                }
                if let extra = chapters[index]["extraNodes"]?.array {
                    let next = extra.compactMap { item -> ProjectEditJSON? in
                        guard var row = item.object else { return nil }
                        let raw = row["nodeId"]?.text ?? row["nodeId"]?.integer.map(String.init) ?? ""
                        guard let mapped = nodeKeys[raw] else { lost.append("额外节点"); return nil }
                        row["nodeId"] = .string(mapped)
                        return .object(row)
                    }
                    if next.isEmpty { chapters[index].removeValue(forKey: "extraNodes") }
                    else { chapters[index]["extraNodes"] = .array(next) }
                }
                if !lost.isEmpty, let chapterIndex = chapters[index]["index"]?.integer {
                    notices.append("第\(chapterIndex + 1)章" + Array(Set(lost)).sorted().joined(separator: "/"))
                }
            }
            theme["chapters"] = .array(chapters.map { .object($0) })
        }
        if var scenes = theme["scenes"]?.array?.compactMap(\.object) {
            for index in scenes.indices {
                guard let configs = scenes[index]["nodeConfigs"]?.object else { continue }
                var next: [String: ProjectEditJSON] = [:]
                for (key, value) in configs {
                    let target = ProjectEditEditorParity.isServerNodeKey(key) ? nodeKeys[key] : key
                    if let target { next[target] = value }
                    else if !notices.contains("场景节点玩法") { notices.append("场景节点玩法") }
                }
                scenes[index]["nodeConfigs"] = .object(next)
            }
            theme["scenes"] = .array(scenes.map { .object($0) })
        }
        if var game = theme["gameplayRuntime"]?.object {
                if var survival = game["survival"]?.object {
                let challenged = survival["zeroChallenge"] != nil || survival["zeroHpPolicy"] == .string("CHALLENGE")
                if challenged {
                    notices.append("归零挑战需重新选择挑战节点")
                    survival.removeValue(forKey: "zeroChallenge")
                    if survival["zeroHpPolicy"] == .string("CHALLENGE") { survival.removeValue(forKey: "zeroHpPolicy") }
                }
                if survival.isEmpty { game.removeValue(forKey: "survival") } else { game["survival"] = .object(survival) }
            }
            if var facilities = game["facilities"]?.array?.compactMap(\.object) {
                for index in facilities.indices {
                    var changed = false
                    if facilities[index]["operationNodeId"] != nil { facilities[index].removeValue(forKey: "operationNodeId"); changed = true }
                    if let when = facilities[index]["when"]?.array {
                        let kept = when.filter { $0.object?["op"] != .string("NODE_COMPLETED") }
                        if kept.count != when.count { facilities[index]["when"] = .array(kept); changed = true }
                    }
                    if changed { notices.append("设施\(index + 1)操作与前置节点") }
                }
                game["facilities"] = .array(facilities.map { .object($0) })
            }
            if (game["quests"]?.array ?? []).isEmpty == false {
                notices.append("通用玩法结构需在副本中重新配置（到达地点、工作人员引导和备用节点）")
                game["quests"] = .array([])
                if var acts = game["acts"]?.array?.compactMap(\.object) {
                    for index in acts.indices { acts[index]["questKeys"] = .array([]) }
                    game["acts"] = .array(acts.map { .object($0) })
                }
            }
            if game.isEmpty { theme.removeValue(forKey: "gameplayRuntime") } else { theme["gameplayRuntime"] = .object(game) }
        }
        if let bindings = theme["templateBindings"]?.object {
            var next: [String: ProjectEditJSON] = [:]
            for (key, value) in bindings {
                let target = ProjectEditEditorParity.isServerNodeKey(key) ? nodeKeys[key] : key
                if let target {
                    var row = value.object ?? [:]
                    if row["planEndings"] != nil {
                        row.removeValue(forKey: "planEndings")
                        row.removeValue(forKey: "planDigest")
                        if !notices.contains("终局表决的结局章") { notices.append("终局表决的结局章") }
                    }
                    next[target] = .object(row)
                } else if !notices.contains("节点玩法资源绑定") { notices.append("节点玩法资源绑定") }
            }
            theme["templateBindings"] = .object(next)
        }
        return (theme, notices)
    }
}
