import CheinDesign
import CheinRoute
import Foundation

// MARK: - Shared-run control and the default ending for `club-director` (活动导演台)
//
// A second seam beside `L09DirectorData`, so a provider without these writes still builds: the app's director provider
// (App/CheinDataL09ClubOfficeDirectorLive.swift) adds them around the existing shared-run request code
// (`PlayerGapService.sharedControl`, `PlayExperienceService.submitSharedRunAction` / `planFallbackStatus` /
// `submitPlanFallback`). The page sees only the value types below: no wire value, no status word, no request id.
// An operation is listed only when the server's shared control offers it (`PlaySharedRunOps.offered`) and, for the
// default ending, when `PlayPlanFallbackStatus.available` is true for the revision the console shows.

/// The shared-run operations the console offers (the MP 通用玩法现场运营 actions without the manual ledger).
public enum L09DirRunAction: String, Sendable, CaseIterable, Identifiable {
    /// RUN_PAUSE
    case pause
    /// RUN_RESUME
    case resume
    /// RUN_INTERRUPT
    case stop
    /// RUN_CANCEL
    case cancel
    /// ARRIVAL_CONFIRM
    case arrival
    /// QUEST_GUIDE (工作人员指导完成)
    case guide
    /// LOCATION_REBIND (改到备用站点)
    case backup

    public var id: String { rawValue }

    /// The command action the existing request code sends.
    public var wire: String {
        switch self {
        case .pause: "RUN_PAUSE"
        case .resume: "RUN_RESUME"
        case .stop: "RUN_INTERRUPT"
        case .cancel: "RUN_CANCEL"
        case .arrival: "ARRIVAL_CONFIRM"
        case .guide: "QUEST_GUIDE"
        case .backup: "LOCATION_REBIND"
        }
    }

    /// The offered actions in the console's order; anything else the server lists is left out.
    public static func offered(_ wires: [String]) -> [L09DirRunAction] {
        let set = Set(wires)
        return allCases.filter { (action: L09DirRunAction) -> Bool in set.contains(action.wire) }
    }
}

public enum L09DirRunStatus: String, Sendable, Equatable {
    case running, paused, stopped, cancelled
}

/// One option of a picker field. `label` is server text (a station or team name, a guide option); nil when the page
/// names it itself (a team without a name, 设施 / 方案).
public struct L09DirRunChoice: Sendable, Equatable, Identifiable {
    public let id: String
    public let label: String?

    public init(id: String, label: String?) {
        self.id = id
        self.label = label
    }
}

/// What a guide answer field asks for (MP `guideFields` label parts).
public enum L09DirGuideDetail: Sendable, Equatable {
    case typed
    case picked
    case item(String)
    case position(Int)
}

/// One field of an operation's form. `id` is the draft key the provider reads back.
public struct L09DirRunField: Sendable, Equatable, Identifiable {
    public enum Kind: Sendable, Equatable {
        case text(multiline: Bool)
        case choice([L09DirRunChoice])
        case toggle
    }

    public enum Prompt: Sendable, Equatable {
        /// A plain field, named by its key (reason, teamId, questKey, nodeId, nonce, operationKind, operationKey).
        case key(String)
        /// A guide answer: basic / qa / sort / match / classify, the server's title, what to enter.
        case guide(kind: String, title: String?, detail: L09DirGuideDetail)
    }

    public let id: String
    public let kind: Kind
    public let limit: Int
    public let prompt: Prompt

    public init(id: String, kind: Kind, limit: Int, prompt: Prompt) {
        self.id = id
        self.kind = kind
        self.limit = limit
        self.prompt = prompt
    }
}

/// The shared run as the server last confirmed it.
public struct L09DirRunDesk: Sendable, Equatable {
    public let status: L09DirRunStatus?
    public let actions: [L09DirRunAction]
    /// 默认结局收尾 may be sent for the revision the console shows.
    public let fallback: Bool

    public init(status: L09DirRunStatus?, actions: [L09DirRunAction], fallback: Bool) {
        self.status = status
        self.actions = actions
        self.fallback = fallback
    }

    public var isEmpty: Bool { actions.isEmpty && !fallback }
}

public enum L09DirRunRead: Sendable, Equatable {
    case ready(L09DirRunDesk)
    /// This build, this person or this session has no shared-run control: the section is hidden.
    case unavailable
    /// The read failed: the section says so with 重新读取.
    case failed
}

/// Why a form could not be sent (nothing was sent).
public enum L09DirRunInvalid: Sendable, Equatable {
    /// The field with this key is missing or too long.
    case field(String)
    case nonce, target, guideTask, guideEmpty, guideIncomplete, guideDuplicate
}

/// The answer to one operation.
public enum L09DirRunOutcome: Sendable, Equatable {
    /// The server applied it; the page reads again.
    case applied
    /// The server took it and is still carrying it out.
    case pending
    /// The server refused it. `message` is the server's short Chinese sentence, nil when it sent none fit to show.
    case refused(message: String?)
    /// The answer got lost: it may or may not have been applied. The page reads again before a second try.
    case unclear
    /// The run changed since the form opened (another revision, epoch or offer): nothing was sent.
    case changed
    /// The check before sending could not reach the server: nothing was sent.
    case offline
    case invalid(L09DirRunInvalid)
    /// Not available any more (signed out, the build or the server closed it): nothing was sent.
    case unavailable
}

@MainActor public protocol L09DirectorRunOps: AnyObject {
    /// Reads the shared-run control (and whether the default ending may be sent) for the session.
    func l09RunRead(activityID: Int) async -> L09DirRunRead
    /// The form of `action` for the last control read; the guide answer fields follow the picked task.
    func l09RunFields(activityID: Int, action: L09DirRunAction, draft: [String: String]) -> [L09DirRunField]
    /// Sends one operation (one request) after checking the control is unchanged.
    func l09RunSend(activityID: Int, action: L09DirRunAction, draft: [String: String]) async -> L09DirRunOutcome
    /// 默认结局收尾 with the host's reason (1–500 characters).
    func l09FallbackSend(activityID: Int, reason: String) async -> L09DirRunOutcome
}

/// The run section's rules, without drawing (tested in `DirectorRunPlanTests`).
enum L09DirRunPlan {
    static let fallbackLimit = 500
    static let reasonLimit = 200

    /// The shared-run control exists only while the session runs or is paused.
    static func reads(_ stage: L09DirStage?) -> Bool {
        stage == .running || stage == .paused
    }

    static func title(_ action: L09DirRunAction) -> CheinCopy {
        switch action {
        case .pause: CheinCopy(zh: "暂停本局", en: "Pause run")
        case .resume: CheinCopy(zh: "恢复本局", en: "Resume run")
        case .stop: CheinCopy(zh: "中止本局", en: "Stop run")
        case .cancel: CheinCopy(zh: "取消本局", en: "Cancel run")
        case .arrival: CheinCopy(zh: "确认到达", en: "Confirm arrival")
        case .guide: CheinCopy(zh: "工作人员指导完成", en: "Staff-guided finish")
        case .backup: CheinCopy(zh: "改到备用站点", en: "Move to backup station")
        }
    }

    /// MP `irreversible` (RUN_INTERRUPT, RUN_CANCEL, QUEST_GUIDE): the confirm says 此操作不可撤销.
    static func irreversible(_ action: L09DirRunAction) -> Bool {
        action == .stop || action == .cancel || action == .guide
    }

    /// Ends or cancels the run: the confirm button is red.
    static func destructive(_ action: L09DirRunAction) -> Bool {
        action == .stop || action == .cancel
    }

    static func confirmTitle(_ action: L09DirRunAction) -> CheinCopy {
        switch action {
        case .pause: CheinCopy(zh: "暂停本局？", en: "Pause the run?")
        case .resume: CheinCopy(zh: "恢复本局？", en: "Resume the run?")
        case .stop: CheinCopy(zh: "中止本局？", en: "Stop the run?")
        case .cancel: CheinCopy(zh: "取消本局？", en: "Cancel the run?")
        case .arrival: CheinCopy(zh: "确认该队已到达？", en: "Confirm this team arrived?")
        case .guide: CheinCopy(zh: "按录入答案完成任务？", en: "Finish the task with these answers?")
        case .backup: CheinCopy(zh: "改到备用站点？", en: "Move to the backup station?")
        }
    }

    static func confirmMessage(_ action: L09DirRunAction) -> CheinCopy {
        irreversible(action)
            ? CheinCopy(zh: "此操作不可撤销", en: "This can't be undone")
            : CheinCopy(zh: "将按本局规则核验后生效", en: "Applies after the run's rules are checked")
    }

    static func statusLine(_ status: L09DirRunStatus?) -> CheinCopy? {
        switch status {
        case .running?: CheinCopy(zh: "本局进行中", en: "Run in progress")
        case .paused?: CheinCopy(zh: "本局已暂停", en: "Run paused")
        case .stopped?: CheinCopy(zh: "本局已中止", en: "Run stopped")
        case .cancelled?: CheinCopy(zh: "本局已取消", en: "Run canceled")
        case nil: nil
        }
    }

    static func fieldTitle(_ prompt: L09DirRunField.Prompt) -> CheinCopy {
        switch prompt {
        case .key(let key):
            switch key {
            case "reason": return CheinCopy(zh: "原因", en: "Reason")
            case "teamId": return CheinCopy(zh: "队伍", en: "Team")
            case "questKey": return CheinCopy(zh: "任务", en: "Task")
            case "nodeId": return CheinCopy(zh: "备用站点", en: "Backup station")
            case "nonce": return CheinCopy(zh: "到达码", en: "Arrival code")
            case "operationKind": return CheinCopy(zh: "确认对象", en: "Confirm for")
            case "operationKey": return CheinCopy(zh: "对象编号", en: "Item key")
            default: return CheinCopy(zh: "填写内容", en: "Entry")
            }
        case .guide(let kind, let title, let detail):
            let base: CheinCopy
            if let title, !title.isEmpty {
                base = CheinCopy(zh: title, en: title)
            } else {
                switch kind {
                case "qa": base = CheinCopy(zh: "问答题", en: "Question")
                case "sort": base = CheinCopy(zh: "排序题", en: "Ordering")
                case "match": base = CheinCopy(zh: "连线题", en: "Matching")
                case "classify": base = CheinCopy(zh: "分类题", en: "Sorting into groups")
                default: base = CheinCopy(zh: "基本题", en: "Basic question")
                }
            }
            let part: CheinCopy
            switch detail {
            case .typed: part = CheinCopy(zh: "队伍填写的答案", en: "The team's answer")
            case .picked: part = CheinCopy(zh: "队伍选择的选项", en: "The team's choice")
            case .item(let label): part = CheinCopy(zh: label, en: label)
            case .position(let n): part = CheinCopy(zh: "第 \(n) 项", en: "Item \(n)")
            }
            return CheinCopy(zh: base.zh + " · " + part.zh, en: base.en + " · " + part.en)
        }
    }

    /// A choice the server did not name: a team by its number, 设施 / 方案.
    static func choiceTitle(_ choice: L09DirRunChoice, field: String) -> CheinCopy {
        if let label = choice.label, !label.isEmpty { return CheinCopy(zh: label, en: label) }
        switch (field, choice.id) {
        case ("operationKind", "FACILITY"): return CheinCopy(zh: "设施", en: "Facility")
        case ("operationKind", "PLAN"): return CheinCopy(zh: "方案", en: "Plan")
        case ("teamId", _): return CheinCopy(zh: "队伍 \(choice.id)", en: "Team \(choice.id)")
        default: return CheinCopy(zh: choice.id, en: choice.id)
        }
    }

    /// 默认结局收尾: 1–500 characters after trimming.
    static func fallbackReasonValid(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return !trimmed.isEmpty && trimmed.count <= fallbackLimit
    }

    /// The form can be sent: every text field filled within its limit and every picker chosen (toggles are optional;
    /// the provider checks the rest and answers `.invalid` without sending).
    /// A target form (确认到达) names a task or an item with its key, never both: those three are checked together.
    static func complete(_ fields: [L09DirRunField], draft: [String: String]) -> Bool {
        let targetForm: Bool = fields.contains { (field: L09DirRunField) -> Bool in field.id == "operationKind" }
        func filled(_ key: String) -> Bool {
            !(draft[key] ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        if targetForm {
            let quest: Bool = filled("questKey")
            let item: Bool = filled("operationKind") && filled("operationKey")
            let clean: Bool = quest ? !filled("operationKind") && !filled("operationKey") : item
            guard clean else { return false }
        }
        return fields.allSatisfy { (field: L09DirRunField) -> Bool in
            let value = (draft[field.id] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if targetForm, ["questKey", "operationKind", "operationKey"].contains(field.id) {
                return value.count <= field.limit
            }
            switch field.kind {
            case .toggle: return true
            case .text: return !value.isEmpty && value.count <= field.limit
            case .choice(let options): return options.contains { $0.id == value }
            }
        }
    }

    /// The page stays locked after a lost answer until a read of the run came back.
    static func locks(_ outcome: L09DirRunOutcome) -> Bool {
        outcome == .unclear
    }

    /// The form closes once the server took the operation; it stays open (with the text) on anything else.
    static func closesForm(_ outcome: L09DirRunOutcome) -> Bool {
        outcome == .applied || outcome == .pending
    }

    /// The line the page says after an answer. A refusal shows the server's sentence on the Chinese page and our own
    /// line in English; a lost answer says so.
    static func report(_ outcome: L09DirRunOutcome, fallback: Bool) -> (CheinCopy, CheinHaptic)? {
        switch outcome {
        case .applied:
            return fallback
                ? (CheinCopy(zh: "已按默认结局收尾", en: "Ended with the default ending"), .success)
                : (CheinCopy(zh: "已生效", en: "Applied"), .success)
        case .pending:
            return (CheinCopy(zh: "已提交，正在处理", en: "Submitted. Still processing"), .success)
        case .refused(let message):
            let zh: String = refusalSentence(message) ?? "操作未生效"
            return (CheinCopy(zh: zh, en: "Not applied"), .warning)
        case .unclear:
            return (CheinCopy(zh: "结果未确认，已重新读取", en: "Outcome unknown. Read again before retrying"), .warning)
        case .changed:
            return (CheinCopy(zh: "场次已更新，请重试", en: "The session changed. Try again"), .warning)
        case .offline:
            return (CheinCopy(zh: "网络连接失败，未发送", en: "Network error. Nothing was sent"), .warning)
        case .invalid:
            return nil
        case .unavailable:
            return (CheinCopy(zh: "当前不能操作", en: "Not available now"), .warning)
        }
    }

    /// The server's sentence when it is a short Chinese one (at most 80 characters); never a code or a raw error.
    static func refusalSentence(_ message: String?) -> String? {
        let text: String = (message ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let chinese: Bool = text.unicodeScalars.contains { (scalar: Unicode.Scalar) -> Bool in (0x4E00...0x9FFF).contains(scalar.value) }
        return chinese && text.count <= 80 ? text : nil
    }

    /// The line after a lost answer, once the read of the run came back: 已重新读取 only when that read succeeded.
    /// `nil` read: none ran (another one was under way), so no read is claimed.
    static func reread(_ read: L09DirRunRead?) -> (CheinCopy, CheinHaptic) {
        switch read {
        case nil: return (CheinCopy(zh: "结果未确认", en: "Outcome unknown"), .warning)
        case .ready?, .unavailable?: return (CheinCopy(zh: "结果未确认，已重新读取", en: "Outcome unknown. Read again before retrying"), .warning)
        case .failed?: return (CheinCopy(zh: "结果未确认，重新读取失败", en: "Outcome unknown. Couldn't read the run again"), .warning)
        }
    }

    /// The form's own line for a draft the provider could not send.
    static func invalidLine(_ invalid: L09DirRunInvalid) -> CheinCopy {
        switch invalid {
        case .field(let key): return CheinCopy(zh: "请确认" + fieldTitle(.key(key)).zh, en: "Check " + fieldTitle(.key(key)).en.lowercased())
        case .nonce: return CheinCopy(zh: "到达码格式不对", en: "The arrival code isn't valid")
        case .target: return CheinCopy(zh: "请选任务，或选确认对象并填对象编号", en: "Choose a task, or an item and its key")
        case .guideTask: return CheinCopy(zh: "请先选择指导任务", en: "Choose the task to guide first")
        case .guideEmpty: return CheinCopy(zh: "本任务没有可指导的题型", en: "This task has nothing to guide")
        case .guideIncomplete: return CheinCopy(zh: "请完整录入队伍实际作答", en: "Enter all of the team's answers")
        case .guideDuplicate: return CheinCopy(zh: "排序或连线不能重复选择同一项", en: "Each item can be used only once")
        }
    }
}
