import Foundation

/// Contract-specific controls, rather than an untyped JSON editor. Identifiers and
/// enum values are wire values; labels are localization keys only.
public enum TemplateCreatorFamily: String, CaseIterable, Codable, Identifiable {
    case random, branch, leaderboard, multiplayer, timeWindow, blindTaste, silentOrder, diyName
    case musicCorner, steps, dailySign, slowTask, estimate, pricePair, hiddenObject, predict, qa, scan
    case album, profile, photoCheck, check, note, typeIn, compare
    public var id: String { rawValue }
    public var labelKey: String { "creator.family." + rawValue }
    public var providerKey: String {
        switch self {
        case .steps: return "creator.provider.wechatSteps"
        case .scan: return "creator.provider.scan"
        case .photoCheck: return "creator.provider.vision"
        case .timeWindow, .slowTask, .predict, .dailySign: return "creator.provider.serverClock"
        case .multiplayer, .leaderboard, .note, .profile, .check: return "creator.provider.serverState"
        case .musicCorner: return "creator.provider.music"
        default: return "creator.provider.local"
        }
    }
    public var fullscreenOnly: Bool { [.steps, .scan, .blindTaste, .hiddenObject].contains(self) }
}
public struct TemplateCreatorField: Identifiable {
    public indirect enum Kind {
        case text(max: Int, required: Bool, pattern: String?)
        case number(min: Double, max: Double, integer: Bool)
        case choice([String]), toggle, stateValue
        case object([TemplateCreatorField])
        case rows([TemplateCreatorField], min: Int, max: Int, identity: String?)
        case strings(min: Int, max: Int, length: Int), poems
    }
    public let id: String
    public let kind: Kind
    public let initial: TemplateAuthoringJSON
    private let customLabelKey: String?
    /// MP placeholder (`publish/temp/index.wxml` `placeholder=`), shown as the text field prompt; nil keeps the label as the prompt.
    public let promptKey: String?
    public var labelKey: String { customLabelKey ?? ("creator.field." + id) }
    public init(_ id: String, _ kind: Kind, _ initial: TemplateAuthoringJSON, labelKey: String? = nil, promptKey: String? = nil) { self.id = id; self.kind = kind; self.initial = initial; customLabelKey = labelKey; self.promptKey = promptKey }
    /// The same field with the MP card's own label and / or placeholder (mp-publish-b field-level audit).
    public func mp(label: String? = nil, prompt: String? = nil) -> TemplateCreatorField {
        TemplateCreatorField(id, kind, initial, labelKey: label ?? customLabelKey, promptKey: prompt ?? promptKey)
    }
}
public enum TemplateCreatorSchema {
    public typealias Field = TemplateCreatorField
    public static let keyPattern = "^[A-Za-z0-9_-]{1,64}$"
    static func t(_ key: String, _ max: Int, _ required: Bool = false, _ initial: String = "", pattern: String? = nil) -> Field {
        .init(key, .text(max: max, required: required, pattern: pattern), .string(initial))
    }
    static func n(_ key: String, _ min: Double, _ max: Double, _ initial: Double, integer: Bool = true) -> Field {
        .init(key, .number(min: min, max: max, integer: integer), .number(initial))
    }
    static func b(_ key: String, _ initial: Bool = false) -> Field { .init(key, .toggle, .bool(initial)) }
    static func c(_ key: String, _ choices: [String], _ initial: String) -> Field { .init(key, .choice(choices), .string(initial)) }
    static func o(_ key: String, _ fields: [Field]) -> Field { .init(key, .object(fields), .object(defaults(fields))) }
    static func a(_ key: String, _ fields: [Field], _ min: Int, _ max: Int, identity: String? = nil, count: Int = 0) -> Field {
        let rows: [TemplateAuthoringJSON] = (0..<count).map { index in
            var row = defaults(fields)
            if let identity { row[identity] = .string("\(key)_\(index + 1)") }
            return .object(row)
        }
        return .init(key, .rows(fields, min: min, max: max, identity: identity), .array(rows))
    }
    static func s(_ key: String, _ min: Int, _ max: Int, _ length: Int) -> Field { .init(key, .strings(min: min, max: max, length: length), .array([])) }
    static func id(_ key: String = "id") -> Field { t(key, 64, true, pattern: keyPattern) }
    static func xp(_ max: Double = 1000) -> Field { n("xp", 0, max, 0) }
    static func media(_ key: String, _ max: Int = 512, required: Bool = false) -> Field { t(key, max, required) }
    /// MP `QA_PLACEHOLDERS` (`publish/temp/editor-layout.js:60-64`): 问答 题干 / 前置说明 placeholders follow the 作答方式; other fields keep their own prompt.
    public static func prompt(_ field: Field, family: TemplateCreatorFamily, mode: String?) -> String? {
        guard let key = field.promptKey else { return nil }
        guard family == .qa, key.hasSuffix(".TYPE"), let mode = mode, ["PICK", "SHOT"].contains(mode) else { return key }
        return String(key.dropLast(4)) + mode
    }
    public static func defaults(_ fields: [Field]) -> [String: TemplateAuthoringJSON] { Dictionary(uniqueKeysWithValues: fields.filter { $0.initial != .null }.map { ($0.id, $0.initial) }) }
    public static var effects: [Field] { [c("op", ["SET", "INC", "ADD_TAG"], "INC"), t("var", 64), .init("value", .stateValue, .number(1))] }
    public static var condition: [Field] { [c("op", ["EQ", "NE", "GT", "GTE", "LT", "LTE", "HAS_TAG", "NODE_COMPLETED"], "GTE"), t("var", 64), .init("value", .stateValue, .number(1)), n("nodeId", 1, 9007199254740991, 1)] }
    static func effectList(_ key: String) -> Field { a(key, effects, 0, 16) }
    public static func fields(_ family: TemplateCreatorFamily) -> [Field] {
        switch family {
        case .compare:
            let item = [t("id", 32, true, pattern: "^[A-Za-z0-9_-]{1,32}$"), t("time", 16, true), t("text", 200, true)]
            let side = [t("label", 20, true), a("items", item, 2, 20, identity: "id", count: 2)]
            return [t("prompt", 200, true), o("left", side), o("right", side), .init("answer", .strings(min: 1, max: 40, length: 32), .array([]), labelKey: "creator.compare.answer"),
                .init("maxAttempts", .number(min: 1, max: 10, integer: true), .null), xp(),
                .init("effects", .strings(min: 0, max: 0, length: 32), .null)]
        case .random:
            // MP temp/index.wxml:136-147 (这副卡叫什么 · 每局抽取数量 · per card 唯一 ID / 玩家看到的名称 / 权重 / 抽中后展示的内容).
            let card = [id().mp(prompt: "creator.mp.random.id.prompt"), t("label", 40, true).mp(prompt: "creator.mp.random.label.prompt"),
                        n("weight", 1, 100000, 1).mp(label: "creator.mp.random.weight"), t("content", 500).mp(prompt: "creator.mp.random.content.prompt"), media("audioUrl", 500)]
            return [t("deckName", 20).mp(label: "creator.mp.random.deckName", prompt: "creator.mp.random.deckName.prompt"),
                    n("drawCount", 1, 50, 1).mp(label: "creator.mp.random.drawCount"), a("items", card, 1, 50, identity: "id", count: 1)]
        case .branch:
            return [t("startStepId", 64, true, "start", pattern: keyPattern), a("steps", [id(), t("title", 80), t("body", 1000), b("terminal", true), t("outcomeCode", 64, false, "COMPLETED", pattern: keyPattern), t("outcomeLabel", 80), a("options", [id(), t("label", 80, true), id("nextStepId"), n("score", -100000, 100000, 0), effectList("effects")], 0, 12, identity: "id")], 1, 50, identity: "id", count: 1)]
        case .leaderboard:
            return [c("metric", ["ELAPSED_TIME", "SCORE", "COMPLETED_UNITS"], "ELAPSED_TIME"), c("scope", ["ACTIVITY", "TOPIC"], "ACTIVITY"), n("limit", 1, 100, 50)]
        case .multiplayer:
            return [c("mode", ["SEQUENTIAL", "ROLE_BASED"], "SEQUENTIAL"), n("minPlayers", 2, 20, 2), n("maxPlayers", 2, 20, 4), c("assignment", ["AUTO", "LEADER"], "AUTO"), n("requiredTurns", 1, 1000, 1), n("unitScore", 0, 100000, 0), a("roles", [id(), t("label", 40, true), n("min", 0, 20, 1), n("max", 1, 20, 4)], 1, 20, identity: "id", count: 1), s("turnOrder", 1, 100, 64)]
        case .timeWindow:
            return [t("openFrom", 5, true, "20:00", pattern: "^([01][0-9]|2[0-3]):[0-5][0-9]$"), t("openTo", 5, true, "23:00", pattern: "^([01][0-9]|2[0-3]):[0-5][0-9]$"), t("eyebrow", 32), t("title", 32), t("subscribeTmplId", 64)]
        case .blindTaste:
            // MP temp/index.wxml:927-934 (标题 · 步骤说明 · 旁白 · 选项与正确答案, TemplateBlindOptionEditor).
            return [t("title", 64, true).mp(prompt: "creator.mp.blindTaste.title.prompt"), t("steps", 120).mp(label: "creator.mp.blindTaste.steps", prompt: "creator.mp.blindTaste.steps.prompt"),
                    t("hint", 60).mp(label: "creator.mp.blindTaste.hint", prompt: "creator.mp.blindTaste.hint.prompt"), xp(), id("answerKey"),
                    a("options", [id("key").mp(prompt: "creator.mp.blindTaste.key.prompt"), t("label", 32, true).mp(prompt: "creator.mp.qa.option.prompt")], 2, 6, identity: "key", count: 2)]
        case .silentOrder: return [t("title", 64, true), t("rule", 200), n("limitSeconds", 0, 3600, 0)]
        case .diyName: return [t("title", 64, true), n("maxLength", 2, 40, 16), s("suggestions", 0, 6, 40)]
        case .musicCorner: return [t("title", 64, true), t("trackName", 40), media("audioUrl"), n("durationSeconds", 0, 3600, 0)]
        // MP temp/index.wxml:150-156 (目标步数 · 小标题).
        case .steps: return [n("goal", 100, 100000, 6000), t("eyebrow", 32).mp(label: "creator.mp.steps.eyebrow", prompt: "creator.mp.steps.eyebrow.prompt"), xp()]
        // MP temp/index.wxml:958-972 (开场签 first, then 开场签落款; 印文 is not on the MP card and stays last).
        case .dailySign: return [Field("poems", .poems, .array([]), labelKey: "creator.mp.dailySign.poems"), t("signer", 16).mp(label: "creator.mp.dailySign.signer", prompt: "creator.mp.dailySign.signer.prompt"), t("sealText", 8)]
        case .slowTask: return [t("title", 64, true), t("startLabel", 24), t("waitHint", 60), t("unlockLabel", 24), t("unlockText", 200, true), n("waitDays", 1, 7, 1), xp()]
        // MP temp/index.wxml:158-174 (题干 · 单位 · 量程下限/上限 · 正确答案 · 容差 · 揭晓文字).
        case .estimate: return [t("title", 64, true).mp(label: "creator.mp.estimate.title", prompt: "creator.mp.estimate.title.prompt"), t("unit", 8).mp(prompt: "creator.mp.estimate.unit.prompt"),
            n("min", -Double.greatestFiniteMagnitude, Double.greatestFiniteMagnitude, 0, integer: false).mp(label: "creator.mp.estimate.min"),
            n("max", -Double.greatestFiniteMagnitude, Double.greatestFiniteMagnitude, 1000, integer: false).mp(label: "creator.mp.estimate.max"),
            n("answer", -Double.greatestFiniteMagnitude, Double.greatestFiniteMagnitude, 500, integer: false).mp(label: "creator.mp.estimate.answer"),
            n("tolerance", 0, 500000, 50, integer: false), t("reveal", 200).mp(label: "creator.mp.estimate.reveal", prompt: "creator.mp.estimate.reveal.prompt"), xp()]
        case .pricePair: return [t("title", 64, true).mp(label: "creator.mp.pricePair.title", prompt: "creator.mp.pricePair.title.prompt"), xp(200), n("maxTries", 0, 10, 0).mp(label: "creator.mp.tries"),
            a("items", [id(), t("name", 32, true).mp(prompt: "creator.mp.pricePair.name.prompt"), media("imageUrl").mp(prompt: "creator.mp.pricePair.imageUrl.prompt"), b("correct")], 3, 8, identity: "id", count: 3)]
        case .hiddenObject: return [t("title", 64, true).mp(prompt: "creator.mp.hiddenObject.title.prompt"), t("hint", 60).mp(prompt: "creator.mp.hiddenObject.hint.prompt"),
            media("imageUrl", required: true).mp(label: "creator.mp.hiddenObject.imageUrl", prompt: "creator.mp.hiddenObject.imageUrl.prompt"), xp(), n("maxTries", 0, 10, 0).mp(label: "creator.mp.tries"),
            a("hotspots", [id(), t("label", 24, true).mp(prompt: "creator.mp.hiddenObject.label.prompt"), n("x", 0, 1, 0.5, integer: false), n("y", 0, 1, 0.5, integer: false), n("r", 0.03, 0.15, 0.08, integer: false)], 3, 5, identity: "id", count: 3)]
        // MP temp/index.wxml:397-416 (问题 · 说明 · 选项 · 当天截止（点） · 第几天揭晓 · 揭晓时间（点）).
        case .predict: return [t("question", 120, true).mp(prompt: "creator.mp.predict.question.prompt"), t("hint", 60).mp(label: "creator.mp.predict.hint", prompt: "creator.mp.predict.hint.prompt"),
            a("options", [id("key"), t("label", 32, true).mp(prompt: "creator.mp.qa.option.prompt")], 2, 4, identity: "key", count: 2),
            n("closeAtHour", 0, 23, 20).mp(label: "creator.mp.predict.closeAtHour"), n("revealDays", 0, 30, 1).mp(label: "creator.mp.predict.revealDays"),
            n("revealHour", 0, 23, 20).mp(label: "creator.mp.predict.revealHour"), xp()]
        // MP editor-layout.js:17-45 (作答规则: 次数上限 · 次数用完后 · 奖励分) and temp/index.wxml:274-277 (选择方式 单选/多选, App/TemplateQAAnswerEditor.swift).
        case .qa: return [c("mode", ["TYPE", "PICK", "SHOT"], "TYPE"), t("title", 120, true).mp(label: "creator.mp.qa.title", prompt: "creator.mp.qa.title.prompt.TYPE"), t("lead", 60).mp(prompt: "creator.mp.qa.lead.prompt.TYPE"), media("imageUrl"), media("audioUrl"),
            t("answerText", 200).mp(label: "creator.mp.qa.answerText", prompt: "creator.mp.qa.answerText.prompt"), b("reveal").mp(label: "creator.mp.qa.reveal"), t("shotNote", 56).mp(label: "creator.mp.qa.shotNote", prompt: "creator.mp.qa.shotNote.prompt"), n("maxTries", 0, 10, 0).mp(label: "creator.mp.tries"), xp(200), b("multi"),
            a("options", [id(), t("label", 32, true).mp(prompt: "creator.mp.qa.option.prompt"), media("img"), t("alt", 120), t("fb", 120).mp(label: "creator.mp.qa.fb", prompt: "creator.mp.qa.fb.prompt"), b("correct"), effectList("effects")], 2, 4, identity: "id", count: 2)]
        case .scan: return [c("kind", ["TEXT", "VOICE", "IMAGE", "OVERLAY"], "TEXT"), t("reply", 200), media("audioUrl"), media("imageUrl"), media("overlayUrl"), n("overlayScale", 20, 100, 60), c("arMode", ["NONE", "PLANE", "MARKER"], "NONE"), media("markerUrl"), media("modelUrl"), xp(200)]
        // MP temp/index.wxml:870-882 (照片（1 至 6 张） · 这一张的配文).
        case .album: return [a("images", [media("url", 1024, required: true), t("line", 40).mp(prompt: "creator.mp.album.line.prompt")], 1, 6).mp(label: "creator.mp.album.images")]
        // MP temp/index.wxml:612-677 (标题 · 引导语 · 填写后添加头像 / 头像必填 · 问题 · 选项 · 最多几个字 · 咔哒).
        case .profile:
            let option = [id("key").mp(prompt: "creator.mp.profile.optionKey.prompt"), t("label", 32, true).mp(prompt: "creator.mp.profile.optionLabel.prompt"), effectList("effects")]
            let override = Field("override", .object([a("requires", condition, 1, 16), t("option", 64).mp(label: "creator.mp.profile.override.option"),
                t("voice", 120).mp(label: "creator.mp.profile.override.voice", prompt: "creator.mp.profile.override.voice.prompt")]), .null, labelKey: "creator.mp.profile.override")
            let avatar = o("avatar", [b("enabled", true).mp(label: "creator.mp.profile.avatar.enabled"), b("required").mp(label: "creator.mp.profile.avatar.required")])
            return [t("title", 64).mp(prompt: "creator.mp.profile.title.prompt"), t("lead", 200).mp(label: "creator.mp.profile.lead", prompt: "creator.mp.profile.lead.prompt"), avatar,
                a("questions", [t("key", 16, true, "name", pattern: "^[A-Za-z][A-Za-z0-9_]{0,15}$").mp(prompt: "creator.mp.profile.questionKey.prompt"), t("label", 40, true).mp(prompt: "creator.mp.profile.questionLabel.prompt"),
                    c("kind", ["text", "pick"], "text"), n("maxLength", 1, 40, 12).mp(label: "creator.mp.profile.maxLength"), b("required", true), a("options", option, 2, 6, identity: "key"), override], 1, 8, identity: "key", count: 1), xp()]
        // MP temp/index.wxml:680-728 (标题 · 默认卡名 · 提示词 · 要拍到什么才算过 · 取景轮廓 · 轮廓浓淡 · 识别通过分 · 次数上限 · 次数用尽还没过).
        case .photoCheck: return [t("title", 64, true).mp(prompt: "creator.mp.photoCheck.title.prompt"), c("mode", ["", "CARD"], ""), t("cardTitle", 64).mp(label: "creator.mp.photoCheck.cardTitle", prompt: "creator.mp.photoCheck.cardTitle.prompt"),
            c("cardStyle", ["", "foil", "plain"], "foil"), t("shotNote", 120).mp(label: "creator.mp.photoCheck.shotNote", prompt: "creator.mp.photoCheck.shotNote.prompt"),
            t("requirement", 60, true).mp(label: "creator.mp.photoCheck.requirement", prompt: "creator.mp.photoCheck.requirement.prompt"), media("frameUrl", 512).mp(label: "creator.mp.photoCheck.frameUrl"),
            n("frameOpacity", 0, 100, 40).mp(label: "creator.mp.photoCheck.frameOpacity"), n("minConfidence", 0, 100, 60).mp(label: "creator.mp.photoCheck.minConfidence"),
            n("maxTries", 1, 10, 3).mp(label: "creator.mp.photoCheck.maxTries"), c("fallback", ["retake", "pass"], "retake").mp(label: "creator.mp.photoCheck.fallback"), xp()]
        // MP temp/index.wxml:731-823 (技能 · 难度 简单/中等/困难 · 情境加值 · 过了说一句 · 没过说一句 · 判定通过后的效果 · 判定失败后的效果).
        case .check: return [id("checkId"), t("skill", 200).mp(label: "creator.mp.check.skill"), c("tier", ["easy", "medium", "hard"], "medium"),
            t("successText", 200).mp(label: "creator.mp.check.successText"), t("failText", 200).mp(label: "creator.mp.check.failText"),
            effectList("successEffects").mp(label: "creator.mp.check.successEffects"), effectList("failEffects").mp(label: "creator.mp.check.failEffects"), effectList("critEffects"), effectList("fumbleEffects"),
            a("advantageIf", condition, 0, 16), a("disadvantageIf", condition, 0, 16),
            a("mods", [o("when", condition), n("value", -99, 99, 1).mp(label: "creator.mp.check.mods.value"), t("label", 200)], 0, 16).mp(label: "creator.mp.check.mods"), t("failCostTag", 64)]
        // MP temp/index.wxml:884-901 (标题 · 提示词 · 最多几个字 · 展示条数（0–5） · 预设短句（最多 6 条）).
        case .note: return [t("title", 64, true).mp(prompt: "creator.mp.note.title.prompt"), t("prompt", 120, true).mp(prompt: "creator.mp.note.prompt.prompt"), n("maxLength", 1, 40, 40).mp(label: "creator.mp.note.maxLength"),
            n("showPrevious", 0, 5, 3).mp(label: "creator.mp.note.showPrevious"), s("presets", 0, 6, 40).mp(label: "creator.mp.note.presets"), xp()]
        // MP temp/index.wxml:903-914 (标题 · 要打的那行字（1 至 40 字） · 限时（3 至 120 秒） · 区分大小写 · 终端样式).
        case .typeIn: return [t("title", 64, true).mp(prompt: "creator.mp.typeIn.title.prompt"), t("target", 40, true).mp(label: "creator.mp.typeIn.target", prompt: "creator.mp.typeIn.target.prompt"),
            n("seconds", 3, 120, 10).mp(label: "creator.mp.typeIn.seconds"), b("caseSensitive"), n("tries", 0, 10, 0), xp(), b("terminalSkin").mp(label: "creator.mp.typeIn.terminalSkin")]
        }
    }
}

/// MP `publish/temp/editor-layout.js` `answerRuleRows` (owner 2026-11-19): the optional 作答规则 rows (奖励分 · 次数上限 ·
/// 次数用完后) live in the folded 高级设置 group, not on the gameplay's own card. Required limits (拍照审核 次数上限) stay
/// on the card. The order is the MP row order.
public enum TemplateCreatorAnswerRules {
    public static func fieldIDs(_ family: TemplateCreatorFamily, advanced: TemplateAdvancedDraft) -> [String] {
        switch family {
        case .steps, .estimate, .predict, .profile, .photoCheck, .note: return ["xp"]
        case .blindTaste: return ["xp"]
        case .pricePair: return ["xp", "maxTries"]
        case .hiddenObject: return ["maxTries", "xp"]
        case .typeIn: return ["tries", "xp"]
        case .qa:
            guard advanced.text("qa", "mode") == "PICK" else { return ["maxTries", "xp"] }
            if advanced.value["qa"]?.object?["judge"]?.bool == false { return ["xp"] }
            return ["maxTries", "reveal", "xp"]
        default: return []
        }
    }
    /// Schema fields for the 高级设置 · 作答规则 block, in MP order.
    public static func fields(_ family: TemplateCreatorFamily, advanced: TemplateAdvancedDraft) -> [TemplateCreatorField] {
        let all = TemplateCreatorSchema.fields(family)
        return fieldIDs(family, advanced: advanced).compactMap { id in all.first { $0.id == id } }
    }
    /// Families whose 作答规则 rows show in 高级设置 right now (enabled, with at least one row).
    public static func families(_ advanced: TemplateAdvancedDraft) -> [TemplateCreatorFamily] {
        advanced.enabledCreatorFamilies.filter { !fieldIDs($0, advanced: advanced).isEmpty }
    }
    /// MP `RULES_BY_SECTION` for the sensor / timer games: compass, shout → 奖励分; stopwatch → 次数上限 (`tries`).
    public static func gameFieldIDs(_ game: TemplateAdvancedGame) -> [String] {
        switch game {
        case .compass, .shout: return ["xp"]
        case .stopwatch: return ["tries"]
        default: return []
        }
    }
    /// Enabled games whose 作答规则 rows show in 高级设置, in MP section order.
    public static func games(_ advanced: TemplateAdvancedDraft) -> [TemplateAdvancedGame] {
        [TemplateAdvancedGame.compass, .shout, .stopwatch].filter { advanced.enabled($0.section) }
    }
}
