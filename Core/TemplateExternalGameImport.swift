import Foundation

// 外部游戏 as a gameplay of the play-template editor (编辑玩法模板).
// Design source: chein-design/import/import.html v5 (owner-approved 2026-12-05).
// Pure state only; the view lives in App/TemplateExternalGameImportSheet.swift.

/// The imported game a template points at. Local-only: no server contract links a template to an external game
/// yet, so the draft keeps it beside the wire fields (like `sensorDraft`) and publishing it goes to review.
public struct TemplateExternalGameDraft: Codable, Equatable, Sendable {
    public struct Game: Codable, Equatable, Sendable {
        public var name: String
        public var version: String
        public var packageBytes: Int
        /// Where it was read from (the link, the scanned text, or the file name).
        public var origin: String
        public init(name: String, version: String, packageBytes: Int, origin: String) {
            self.name = name; self.version = version; self.packageBytes = packageBytes; self.origin = origin
        }
    }

    public var game: Game?
    public var passScore: Int
    /// 游戏能用的: 存档, 震动.
    public var allowsSave: Bool
    public var allowsHaptics: Bool
    /// 适合年龄.
    public var ageRating: ExternalGameContentRating
    /// 成功反馈 / 失败反馈: nil is the switch off, a string (possibly empty) is the switch on with its text.
    /// Optional so drafts saved before these fields decode unchanged.
    public var successFeedback: String?
    public var failureFeedback: String?

    public init(game: Game? = nil, passScore: Int = TemplateExternalGamePassScore.defaultScore,
                allowsSave: Bool = true, allowsHaptics: Bool = true, ageRating: ExternalGameContentRating = .fourPlus,
                successFeedback: String? = nil, failureFeedback: String? = nil) {
        self.game = game; self.passScore = passScore
        self.allowsSave = allowsSave; self.allowsHaptics = allowsHaptics; self.ageRating = ageRating
        self.successFeedback = successFeedback; self.failureFeedback = failureFeedback
    }

    /// The feedback text for an outcome, nil when its switch is off.
    public func feedback(for outcome: TemplateExternalGamePassScore.Outcome) -> String? {
        outcome == .success ? successFeedback : failureFeedback
    }

    /// Turns an outcome's feedback on (keeping any earlier text) or off.
    public mutating func setFeedback(_ outcome: TemplateExternalGamePassScore.Outcome, on: Bool) {
        let value: String? = on ? (feedback(for: outcome) ?? "") : nil
        if outcome == .success { successFeedback = value } else { failureFeedback = value }
    }

    /// Edits an outcome's feedback text; ignored while its switch is off.
    public mutating func setFeedbackText(_ outcome: TemplateExternalGamePassScore.Outcome, _ text: String) {
        guard feedback(for: outcome) != nil else { return }
        if outcome == .success { successFeedback = text } else { failureFeedback = text }
    }

    /// Issue key the editor shows (and jumps to) while no game is imported.
    public static let missingGameIssue = "templateExternalGame.issue.game"

    public var issues: [String] {
        var result: [String] = []
        if game == nil { result.append(Self.missingGameIssue) }
        if !TemplateExternalGamePassScore.options.contains(passScore) { result.append("templateExternalGame.issue.passScore") }
        return result
    }
}

/// 过关分数: the score a round needs for 成功.
public enum TemplateExternalGamePassScore {
    public static let options = [3, 5, 6, 8, 10]
    public static let defaultScore = 6

    public enum Outcome: String, Equatable, Sendable { case success, failure }

    /// 得分够过关分数是成功，不够是失败.
    public static func outcome(score: Int, passScore: Int) -> Outcome {
        score >= passScore ? .success : .failure
    }
}

/// What 发布玩法 / 保存草稿 do for a template whose gameplay is 外部游戏.
public enum TemplateExternalGamePublishRoute: Equatable, Sendable {
    /// Not an external-game template: the editor's own publish.
    case regular
    /// Something is missing; jump to the first issue.
    case blocked(firstIssue: String)
    /// Ready: an external game always goes to review before players see it.
    case submitForReview

    public static func route(for draft: TemplateAuthoringDraft) -> Self {
        guard let external = draft.externalGame else { return .regular }
        let issues = external.issues + draft.externalGamePublishIssues
        if let first = issues.first { return .blocked(firstIssue: first) }
        return .submitForReview
    }
}

extension TemplateAuthoringDraft {
    /// The editor's own publish issues that still apply when the gameplay is an external game (the game itself
    /// is the gameplay, so the built-in gameplay sections are not checked).
    public var externalGamePublishIssues: [String] {
        publishIssues.filter { !$0.hasPrefix("templateAuthor.validation.advanced") }
    }

    /// Choosing 外部游戏 keeps an earlier import; choosing anything else drops it.
    public mutating func selectExternalGameplay() {
        if externalGame == nil { externalGame = TemplateExternalGameDraft() }
        for game in TemplateAdvancedGame.allCases where advanced.enabled(game.section) { advanced.setGameEnabled(game, false) }
        for family in advanced.enabledCreatorFamilies where family != .scan { advanced.setCreatorEnabled(family, false) }
        if validationMethod != .gps && validationMethod != .scan { validationMethod = .manual }
    }
}

/// 一张浮卡: 选择玩法 → 导入游戏 → 结果, its pinned button, and what a swipe may do.
public struct TemplateExternalGameImportMachine: Equatable, Sendable {
    public enum Page: Int, CaseIterable, Sendable { case picker, importGame, result }
    public enum Source: String, CaseIterable, Sendable { case link, scan, file }
    public enum Phase: Equatable, Sendable {
        case idle
        /// 正在读取, 0…1 fills the button.
        case reading(Double)
        /// 正在检查.
        case checking
        /// Green ✓ 可以用 for a moment, then `ready`.
        case accepted
        /// 完成.
        case ready
        /// 游戏里有收款代码，不能用 → 重新读取.
        case rejected
    }
    /// The pinned button, one control that morphs.
    public enum Button: Equatable, Sendable {
        case hidden
        case read, openScanner, chooseFile
        case reading(Double)
        case checking
        case accepted
        case done
        case retry
    }
    public enum Effect: Equatable, Sendable {
        /// Start reading `origin` from `source`.
        case read(Source, origin: String)
        /// Open the camera / Files picker; its result comes back through `received(origin:)`.
        case pick(Source)
        /// The import is done: land the game in 玩法设置 and close.
        case finish
    }
    public enum LinkProblem: Equatable, Sendable { case notHTTPS }

    public static let externalItemID = "externalGame"

    public private(set) var page: Page
    /// The sheet was opened on the picker (so the import page has a back button and can be swiped back).
    public private(set) var openedFromPicker: Bool
    public var pickerSelection: String?
    public private(set) var source: Source = .link
    public private(set) var link: String = ""
    public private(set) var origin: String = ""
    public private(set) var phase: Phase = .idle
    public private(set) var linkProblem: LinkProblem?

    /// Opens on 选择玩法.
    public static func picker(selection: String?) -> Self {
        .init(page: .picker, openedFromPicker: true, pickerSelection: selection)
    }

    /// Opens straight on 导入游戏 (the 游戏 row's 导入 / 更换).
    public static func importing() -> Self {
        .init(page: .importGame, openedFromPicker: false, pickerSelection: externalItemID)
    }

    public var isBusy: Bool {
        switch phase { case .reading, .checking: return true; default: return false }
    }

    // MARK: Picker

    public enum PickerOutcome: Equatable, Sendable { case close, importGame, nothing }

    /// 完成 on the picker. The external game without an imported game slides on to 导入游戏 in the same card.
    public mutating func confirmPicker(hasImportedGame: Bool) -> PickerOutcome {
        guard page == .picker, let selection = pickerSelection else { return .nothing }
        if selection == Self.externalItemID, !hasImportedGame {
            goToImport()
            return .importGame
        }
        return .close
    }

    /// Back arrow on 导入游戏.
    @discardableResult public mutating func back() -> Bool {
        guard canMove(to: .picker) else { return false }
        page = .picker
        clearProblems()
        return true
    }

    /// Swipes are an extra to the buttons: only picker ⇄ import, only for 外部游戏, never while reading.
    public func canMove(to target: Page) -> Bool {
        switch (page, target) {
        case (.picker, .importGame): return pickerSelection == Self.externalItemID
        case (.importGame, .picker): return openedFromPicker && !isBusy && phase != .accepted && phase != .ready
        default: return false
        }
    }

    /// A swipe from the picker that lands on 导入游戏.
    public mutating func swipe(to target: Page) {
        guard canMove(to: target) else { return }
        if target == .importGame { goToImport() } else { _ = back() }
    }

    private mutating func goToImport() {
        page = .importGame
        openedFromPicker = true
    }

    // MARK: Import page

    public mutating func selectSource(_ next: Source) {
        guard !isBusy, page == .importGame else { return }
        source = next
        clearProblems()
    }

    public mutating func editLink(_ text: String) {
        link = text
        clearProblems()
    }

    private mutating func clearProblems() {
        linkProblem = nil
        if phase == .rejected { phase = .idle }
    }

    public var button: Button {
        switch page {
        case .picker: return .hidden
        case .importGame, .result:
            switch phase {
            case .reading(let progress): return .reading(progress)
            case .checking: return .checking
            case .accepted: return .accepted
            case .ready: return .done
            case .rejected: return .retry
            case .idle:
                switch source {
                case .link: return .read
                case .scan: return .openScanner
                case .file: return .chooseFile
                }
            }
        }
    }

    public var buttonEnabled: Bool {
        switch button {
        case .hidden, .reading, .checking, .accepted: return false
        case .read: return !link.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .openScanner, .chooseFile, .done, .retry: return true
        }
    }

    /// The pinned button was tapped.
    public mutating func tapButton() -> Effect? {
        guard buttonEnabled else { return nil }
        switch button {
        case .done: return .finish
        case .openScanner: return .pick(.scan)
        case .chooseFile: return .pick(.file)
        case .read, .retry:
            if source != .link, !origin.isEmpty { return startReading(origin) }
            if source != .link { return .pick(source) }
            let trimmed = link.trimmingCharacters(in: .whitespacesAndNewlines)
            guard Self.isReadableLink(trimmed) else { linkProblem = .notHTTPS; return nil }
            return startReading(trimmed)
        default: return nil
        }
    }

    /// The camera or Files picker returned something to read.
    public mutating func received(origin value: String) -> Effect? {
        guard page == .importGame, !isBusy, !value.isEmpty else { return nil }
        return startReading(value)
    }

    private mutating func startReading(_ value: String) -> Effect {
        origin = value
        linkProblem = nil
        phase = .reading(0)
        return .read(source, origin: value)
    }

    public mutating func readProgress(_ progress: Double) {
        guard case .reading = phase else { return }
        phase = .reading(min(max(progress, 0), 1))
    }

    public mutating func readFinished() {
        guard case .reading = phase else { return }
        phase = .checking
    }

    /// Check result: accepted slides to the result page in green; rejected stays with one red line.
    public mutating func checkFinished(accepted: Bool) {
        guard phase == .checking else { return }
        if accepted {
            phase = .accepted
            page = .result
        } else {
            phase = .rejected
        }
    }

    /// After the green moment the button becomes 完成.
    public mutating func settle() {
        if phase == .accepted { phase = .ready }
    }

    /// 链接 accepts https only.
    public static func isReadableLink(_ raw: String) -> Bool {
        guard let url = URL(string: raw), url.scheme?.lowercased() == "https", let host = url.host, !host.isEmpty,
              !raw.contains(where: \.isWhitespace) else { return false }
        return (try? ExternalGameValidator.validateImportURL(url)) != nil
    }
}

/// Size text for the 游戏 row ("3.2 MB").
public enum TemplateExternalGameSizeText {
    public static func megabytes(_ bytes: Int) -> String {
        let value = Double(max(bytes, 0)) / 1_000_000
        return String(format: "%.1f MB", locale: Locale(identifier: "en_US_POSIX"), value)
    }
}

// MARK: - LOCAL STUB: reading and checking a game

/// LOCAL STUB, not a real import. There is no server endpoint that downloads and checks an external game for a
/// template yet, so the sheet uses this to show the flow: a fixed reading time, then a check that rejects any
/// origin containing "pay" (standing in for 游戏里有收款代码) and accepts everything else. Replace it with the real
/// reader once the server contract exists; the sheet only needs `read(origin:)`'s result.
public enum TemplateExternalGameStubReader {
    /// Reading ticks: progress values the button fills through, one per `tickNanoseconds`.
    public static let progressTicks: [Double] = [0.18, 0.42, 0.66, 0.85, 1]
    public static let tickNanoseconds: UInt64 = 220_000_000
    /// How long 正在检查 shows.
    public static let checkNanoseconds: UInt64 = 700_000_000

    public enum Result: Equatable, Sendable {
        case accepted(TemplateExternalGameDraft.Game)
        /// 游戏里有收款代码.
        case rejectedPaymentCode
    }

    public static func read(origin: String) -> Result {
        if origin.lowercased().contains("pay") { return .rejectedPaymentCode }
        return .accepted(.init(name: displayName(origin), version: "1.0.0", packageBytes: packageBytes(origin), origin: origin))
    }

    /// A readable name from a link's last path part or host, a scanned text, or a file name, without extension.
    static func displayName(_ origin: String) -> String {
        let trimmed = origin.trimmingCharacters(in: .whitespacesAndNewlines)
        var candidate = trimmed
        if let url = URL(string: trimmed), url.scheme != nil {
            let last = url.deletingPathExtension().lastPathComponent
            candidate = (last.isEmpty || last == "/") ? (url.host ?? trimmed) : last
        } else {
            candidate = (trimmed as NSString).deletingPathExtension
        }
        let words = candidate.replacingOccurrences(of: "-", with: " ").replacingOccurrences(of: "_", with: " ")
            .split(separator: " ").map { $0.prefix(1).uppercased() + $0.dropFirst() }
        let name = words.joined(separator: " ")
        return name.isEmpty ? "Game" : String(name.prefix(24))
    }

    /// A stable made-up size between 1.2 MB and 8.9 MB, so the same origin always shows the same size.
    static func packageBytes(_ origin: String) -> Int {
        let sum = origin.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) & 0xFFFF }
        return 1_200_000 + (sum % 77) * 100_000
    }
}
