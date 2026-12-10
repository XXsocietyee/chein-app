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

    public static let detailMissing = "玩法详情未加载，请重试"
    /// `onCopyBoundTemplate` when the draft body is 200 but `data` is not a positive integer id.
    public static let uncertainSaved = "保存结果未确认，请到我的玩法确认"
    /// `onCopyBoundTemplate` `fail` of `/api/template/draft`.
    public static let uncertainTransport = "保存结果未确认，请先到我的玩法确认，避免重复创建"
    public static let uncertainMoved = "副本已保存，请到我的玩法确认后重新绑定"
    public static let draftFailed = "另存副本失败"

    public struct Site: Equatable, Identifiable, Sendable {
        public var key: String
        public var label: String
        public var id: String
    }

    /// One visit to the node sheet. Uncertain blocks another draft until `leave` (the author leaves and comes back).
    public struct CopySession: Equatable, Sendable {
        public var busy = false
        public var uncertain = false
        public var error: String?
        public private(set) var draftPosts = 0
        public init() {}

        /// `onCopyBoundTemplate` guards: already copying, uncertain, no template id, or fewer than two sites.
        public mutating func claim(templateID: Int?, siteCount: Int) -> Bool {
            guard !busy, !uncertain, (templateID ?? 0) > 0, siteCount >= 2 else { return false }
            busy = true
            error = nil
            return true
        }

        public mutating func markDraftPosted() { draftPosts += 1 }

        public mutating func finish(_ reply: DraftReply) {
            busy = false
            switch reply {
            case .created:
                error = nil
            case .refused(let message):
                error = message
                uncertain = false
            case .uncertain(let message):
                error = message
                uncertain = true
            }
        }

        public mutating func noteDetailMissing() {
            busy = false
            uncertain = false
            error = detailMissing
        }

        /// The node sheet changed during the author-detail read. Stop, and do not show an error.
        public mutating func noteSheetChanged() {
            busy = false
        }

        public mutating func noteNodeMoved() {
            busy = false
            uncertain = true
            error = uncertainMoved
        }

        public mutating func leave() {
            busy = false
            uncertain = false
            error = nil
        }
    }

    public enum DraftReply: Equatable, Sendable {
        case created(Int)
        case refused(String)
        case uncertain(String)
    }

    public static func sharedCount(_ draft: ProjectEditDraft, templateID: Int) -> Int {
        guard templateID > 0 else { return 0 }
        return draft.chapters.reduce(0) { count, chapter in
            count + chapter.nodes.filter { $0.templateID == templateID }.count
        }
    }

    public static func mustAsk(sharedCount: Int) -> Bool { sharedCount > 1 }

    /// `template-binding.js` `sharedSites`.
    public static func sites(_ draft: ProjectEditDraft, templateID: Int, node: ProjectEditNode) -> [Site] {
        guard templateID > 0 else { return [] }
        var sites: [Site] = []
        for chapter in draft.chapters {
            let chapterName = chapter.name.trimmingCharacters(in: .whitespacesAndNewlines)
            for item in chapter.nodes where item.templateID == templateID {
                let name = item.name.trimmingCharacters(in: .whitespacesAndNewlines)
                let nodeLabel = name.isEmpty ? "未命名节点" : name
                let label = chapterName.isEmpty ? nodeLabel : chapterName + " · " + nodeLabel
                let key = ProjectEditTemplateBinding.nodeKey(item)
                sites.append(Site(key: key, label: label, id: "\(sites.count):\(key)"))
            }
        }
        let currentKey = ProjectEditTemplateBinding.nodeKey(node)
        if node.templateID == templateID, !sites.contains(where: { !$0.key.isEmpty && $0.key == currentKey }) {
            let name = node.name.trimmingCharacters(in: .whitespacesAndNewlines)
            sites.append(Site(key: currentKey, label: name.isEmpty ? "当前节点" : name, id: "\(sites.count):\(currentKey)"))
        }
        return sites
    }

    /// Copy is a new draft: `COPY_FIELDS` that exist on the source, then `scope` and `isSync` 0. No `id`.
    public static func copyPayload(_ template: [String: ProjectEditJSON], scope: String) -> [String: ProjectEditJSON] {
        var payload: [String: ProjectEditJSON] = [:]
        for key in copyFields { if let value = template[key] { payload[key] = value } }
        payload["scope"] = .string(scope)
        payload["isSync"] = .number(0)
        return payload
    }

    /// `author-myinfo` is usable only when `data.id` is the requested id, `title` is a string, and `advancedConfigJson` is present.
    public static func acceptedAuthorDetail(_ data: [String: ProjectEditJSON], sourceID: Int) -> Bool {
        guard sourceID > 0, templateID(data["id"]) == sourceID else { return false }
        guard case .string = data["title"] else { return false }
        return data.keys.contains("advancedConfigJson")
    }

    /// `Number(saved.data)` then `Number.isSafeInteger && > 0`. A 200 body that fails that is uncertain; any other code is a retryable refusal.
    public static func interpretDraft(httpFailed: Bool, code: Int?, data: ProjectEditJSON?, message: String?) -> DraftReply {
        if httpFailed { return .uncertain(uncertainTransport) }
        if code == 200 {
            if let data, let id = templateID(data) { return .created(id) }
            return .uncertain(uncertainSaved)
        }
        let text = message?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return .refused(text.isEmpty ? draftFailed : text)
    }

    public static func templateID(_ value: ProjectEditJSON?) -> Int? {
        if let number = value?.integer, number > 0, number <= 9_007_199_254_740_991 { return number }
        if let text = value?.text, let first = text.first, first != "0", text.count <= 16,
           text.allSatisfy({ $0.isASCII && $0.isNumber }), let number = Int(text), number > 0 {
            return number
        }
        return nil
    }

    public static func storedTemplate(_ node: ProjectEditNode) -> [String: ProjectEditJSON] {
        let value = node.localMetadata["templateInfo"]
        if let object = value?.object { return object }
        if let text = value?.text, let data = text.data(using: .utf8),
           let parsed = try? JSONDecoder().decode(ProjectEditJSON.self, from: data), let object = parsed.object {
            return object
        }
        return [:]
    }

    /// Rebind only `nodeID` to `newID` (status 0) and recompute that node's resource binding. Other nodes stay on the old id.
    /// Returns false, and writes nothing, when this node no longer has `sourceID` or its node key changed.
    @discardableResult
    public static func rebind(_ draft: inout ProjectEditDraft, nodeID: String, sourceID: Int, source: [String: ProjectEditJSON], newID: Int, nodeKeyAtStart: String) -> Bool {
        guard newID > 0, sourceID > 0,
              let chapterIndex = draft.chapters.firstIndex(where: { $0.nodes.contains { $0.id == nodeID } }),
              let nodeIndex = draft.chapters[chapterIndex].nodes.firstIndex(where: { $0.id == nodeID }) else { return false }
        var node = draft.chapters[chapterIndex].nodes[nodeIndex]
        guard node.templateID == sourceID, ProjectEditTemplateBinding.nodeKey(node) == nodeKeyAtStart else { return false }
        let previous = ProjectEditTemplateBinding.binding(in: draft, node: node)
        let info = storedTemplate(node)
        let prior: [ProjectEditTemplateBinding.PriorSlot]
        if info.keys.contains("advancedConfigJson") {
            prior = ProjectEditTemplateBinding.slots(in: info).map { .init(key: $0.key, kind: $0.kind, label: $0.label) }
        } else {
            let values = previous["values"]?.object?.keys.map { ProjectEditTemplateBinding.PriorSlot(key: $0, kind: "VALUE", label: nil) } ?? []
            let items = previous["items"]?.object?.keys.map { ProjectEditTemplateBinding.PriorSlot(key: $0, kind: "ITEM", label: nil) } ?? []
            prior = values + items
        }
        let slots = ProjectEditTemplateBinding.slots(in: source)
        let journey = jsonObject(draft.preserved["journeyRules"])
        let runtime = ProjectEditChapterAuthoring.read(draft)
        var infoNext = source
        infoNext["id"] = .number(Decimal(newID))
        infoNext["status"] = .number(0)
        node.templateID = newID
        node.localMetadata["templateInfo"] = .object(infoNext)
        if node.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, let title = source["title"]?.text {
            node.name = title
        }
        draft.chapters[chapterIndex].nodes[nodeIndex] = node
        let row = ProjectEditTemplateBinding.reconcileCopy(slots: slots, templateID: newID, previous: previous, previousSlots: prior, journey: journey, runtime: runtime, template: source)
        var theme = runtime
        var bindings = theme["templateBindings"]?.object ?? [:]
        bindings[nodeKeyAtStart] = .object(row)
        theme["templateBindings"] = .object(bindings)
        draft = ProjectEditChapterAuthoring.write(theme, into: draft)
        return true
    }

    public static func governance(_ value: ProjectEditJSON) -> SquareGovernanceJSON {
        switch value {
        case .null: return .null
        case .bool(let flag): return .bool(flag)
        case .string(let text): return .string(text)
        case .number(let decimal):
            if let whole = wholeNumber(decimal) { return .integer(whole) }
            return .decimal(NSDecimalNumber(decimal: decimal).doubleValue)
        case .array(let rows): return .array(rows.map(governance))
        case .object(let fields):
            var object: [String: SquareGovernanceJSON] = [:]
            for (key, item) in fields { object[key] = governance(item) }
            return .object(object)
        }
    }

    public static func project(_ value: SquareGovernanceJSON) -> ProjectEditJSON {
        switch value {
        case .null: return .null
        case .bool(let flag): return .bool(flag)
        case .string(let text): return .string(text)
        case .integer(let number): return .number(Decimal(number))
        case .decimal(let number): return .number(Decimal(number))
        case .array(let rows): return .array(rows.map(project))
        case .object(let fields):
            var object: [String: ProjectEditJSON] = [:]
            for (key, item) in fields { object[key] = project(item) }
            return .object(object)
        }
    }

    private static func wholeNumber(_ decimal: Decimal) -> Int? {
        guard decimal >= Decimal(Int.min), decimal <= Decimal(Int.max) else { return nil }
        let number = NSDecimalNumber(decimal: decimal).intValue
        return Decimal(number) == decimal ? number : nil
    }

    private static func jsonObject(_ value: ProjectEditJSON?) -> [String: ProjectEditJSON] {
        if let object = value?.object { return object }
        guard let text = value?.text, let data = text.data(using: .utf8),
              let parsed = try? JSONDecoder().decode(ProjectEditJSON.self, from: data) else { return [:] }
        return parsed.object ?? [:]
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
    /// A slot the previous binding was checked against. A nil label does not reject a renamed slot.
    public struct PriorSlot: Equatable, Sendable {
        public var key: String
        public var kind: String
        public var label: String?
        public init(key: String, kind: String, label: String?) {
            self.key = key; self.kind = kind; self.label = label
        }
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

    /// `template-binding.js` `reconcile`. Keeps a mapping only when the old slot has the same key, kind, and label
    /// and the target is still a valid option that no other slot of that kind already uses.
    public static func reconcileCopy(slots: [Slot], templateID: Int, previous: [String: ProjectEditJSON], previousSlots: [PriorSlot], journey: [String: ProjectEditJSON], runtime: [String: ProjectEditJSON], template: [String: ProjectEditJSON]) -> [String: ProjectEditJSON] {
        var values: [String: ProjectEditJSON] = [:]
        var items: [String: ProjectEditJSON] = [:]
        var usedValue: Set<String> = []
        var usedItem: Set<String> = []
        let prior = Dictionary(previousSlots.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
        for slot in slots {
            guard let before = prior[slot.key], before.kind == slot.kind else { continue }
            if let label = before.label, label != slot.label { continue }
            let field = slot.kind == "VALUE" ? previous["values"] : previous["items"]
            guard let target = field?.object?[slot.key]?.text, !target.isEmpty else { continue }
            let options = slot.kind == "VALUE" ? valueOptions(journey: journey, runtime: runtime) : itemOptions(runtime: runtime, template: template, slotKey: slot.key)
            if slot.kind == "VALUE" {
                guard options.contains(target), !usedValue.contains(target) else { continue }
                values[slot.key] = .string(target)
                usedValue.insert(target)
            } else {
                guard options.contains(target), !usedItem.contains(target) else { continue }
                items[slot.key] = .string(target)
                usedItem.insert(target)
            }
        }
        var row: [String: ProjectEditJSON] = [
            "templateId": .number(Decimal(templateID)),
            "values": .object(values),
            "items": .object(items),
            "slotDigest": .string(slotDigest(slots))
        ]
        if let endings = previous["planEndings"] { row["planEndings"] = endings }
        if let digest = previous["planDigest"] { row["planDigest"] = digest }
        return row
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

    private static func valueOptions(journey: [String: ProjectEditJSON], runtime: [String: ProjectEditJSON]) -> Set<String> {
        var options: Set<String> = []
        if journey["stateEnabled"] == .bool(true) {
            if journey["hp"]?.object?["enabled"] == .bool(true) { options.insert("sys.hp") }
            if journey["luck"]?.object?["enabled"] == .bool(true) { options.insert("sys.luck") }
            for attribute in journey["attributes"]?.array ?? [] {
                guard let key = attribute.object?["key"]?.text, isCounter(key) else { continue }
                options.insert(key)
            }
        }
        if let limit = runtime["actionLimit"], limit != .null { options.insert("sys.actions") }
        return options
    }

    private static func itemOptions(runtime: [String: ProjectEditJSON], template: [String: ProjectEditJSON], slotKey: String) -> Set<String> {
        let usage = itemUsage(template, slotKey)
        var options: Set<String> = []
        for item in runtime["items"]?.array ?? [] {
            guard let row = item.object else { continue }
            let id = row["id"]?.text ?? row["id"]?.integer.map(String.init)
            guard let id, !id.isEmpty else { continue }
            if usage.cost, row["kind"]?.text != "ITEM" { continue }
            if usage.material, row["wear"] == .bool(true) { continue }
            options.insert(id)
        }
        return options
    }

    private static func itemUsage(_ template: [String: ProjectEditJSON], _ slotKey: String) -> (cost: Bool, material: Bool) {
        var usage = (cost: false, material: false)
        func walk(_ value: ProjectEditJSON) {
            switch value {
            case .array(let rows): rows.forEach(walk)
            case .object(let fields):
                for field in ["resourceCosts", "materialCost"] {
                    let rows = fields[field]?.array ?? []
                    if rows.contains(where: { $0.object?["itemId"]?.text == slotKey }) {
                        usage.cost = true
                        if field == "materialCost" { usage.material = true }
                    }
                }
                fields.values.forEach(walk)
            default: break
            }
        }
        walk(parsedAdvanced(template))
        return usage
    }

    private static func parsedAdvanced(_ template: [String: ProjectEditJSON]) -> ProjectEditJSON {
        let value = template["advancedConfigJson"] ?? .null
        if let text = value.text, let data = text.data(using: .utf8),
           let parsed = try? JSONDecoder().decode(ProjectEditJSON.self, from: data) {
            return parsed
        }
        return value
    }

    private static func isCounter(_ key: String) -> Bool {
        let prefix = "counter."
        guard key.hasPrefix(prefix) else { return false }
        let rest = key.dropFirst(prefix.count)
        guard let first = rest.first, first.isASCII, first.isLowercase else { return false }
        let tail = rest.dropFirst()
        guard tail.count <= 47 else { return false }
        return tail.allSatisfy { $0.isASCII && ($0.isNumber || $0.isLowercase || $0 == "_") }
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
