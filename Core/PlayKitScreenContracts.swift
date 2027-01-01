import Foundation

/// Presentation is chosen by the task, not by Flutter's historical fullscreen route.
/// Forms and progress readbacks remain ordinary native navigation destinations.
public enum PlayKitScreenKind: String, CaseIterable, Identifiable {
    case coinFlip, diceRoll, reaction, ballShake, quietHold, countdown, stopwatch
    case qa, branch, estimate, pricePair, hiddenObject, predict, random, scan, walk, bingo
    case trueFalse, imageGuess, jigsaw, scratchCard
    case profile, photoCheck, note, typeIn, dailySign, steps
    case sort, match, classify, compare, compass, shout
    case blindTaste, diyName, silentOrder, slowTask, musicCorner, timeWindow
    /// MP 以物换物 and 调音台 (playkit-view.js KIT_PRIORITY: barter after classify, mixer after compare).
    case barter, mixer
    /// Source priority, preserving main tasks before ambient topic progress.
    public static let priority: [Self] = [.qa, .trueFalse, .imageGuess, .jigsaw, .scratchCard, .branch, .predict, .random, .estimate, .pricePair, .sort, .match, .classify, .barter, .compare, .mixer, .hiddenObject, .scan, .profile, .photoCheck, .note, .typeIn, .coinFlip, .diceRoll, .reaction, .ballShake, .quietHold, .compass, .shout, .countdown, .stopwatch, .blindTaste, .diyName, .silentOrder, .steps, .walk, .slowTask, .musicCorner, .dailySign, .timeWindow, .bingo]
    public static func present(in state: PlayAdvancedState) -> [Self] {
        priority.filter { state.playKit[$0.rawValue].object != nil || ($0 == .branch && state.config["branch"]["enabled"].bool == true) || ($0 == .random && state.config["random"]["enabled"].bool == true) }
    }
    public var id: String { rawValue }
    public var isChallenge: Bool { [.reaction, .ballShake, .quietHold, .countdown, .stopwatch, .typeIn, .shout].contains(self) }
    public var isFocusedStage: Bool { isChallenge || self == .hiddenObject || self == .compass }
    public var isProgress: Bool { [.bingo, .steps, .walk].contains(self) }
}

public struct PlayKitOption: Identifiable, Equatable, Sendable {
    public let id: String; public let label: String; public let raw: PlayWireValue
    public static func read(_ values: PlayWireValue, idKey: String = "id", labelKey: String = "label") -> [Self] {
        var seen = Set<String>()
        return (values.array ?? []).compactMap { row in
            guard let id = row[idKey].text, !id.isEmpty, seen.insert(id).inserted else { return nil }
            return .init(id: id, label: row[labelKey].text ?? row["t"].text ?? id, raw: row)
        }
    }
}

public struct PlayKitScreenProjection: Equatable {
    public let kind: PlayKitScreenKind; public let segment: PlayWireValue
    public init(kind: PlayKitScreenKind, segment: PlayWireValue) { self.kind = kind; self.segment = segment }
    public var title: String { segment["title"].text ?? segment["question"].text ?? segment["kicker"].text ?? "" }
    public var complete: Bool {
        switch kind {
        case .qa, .pricePair, .sort, .compare, .trueFalse, .imageGuess: return segment["finished"].bool == true
        case .jigsaw: return segment["solved"].bool == true || segment["finished"].bool == true
        case .scratchCard: return segment["revealed"].bool == true || segment["finished"].bool == true
        case .branch: return segment["currentStep"]["terminal"].bool == true || segment["ended"].bool == true
        case .estimate: return segment["submitted"].bool == true
        case .predict: return !(segment["myOptionKey"].text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || segment["skipped"].bool == true
        case .scan: return segment["scanned"].bool == true
        case .blindTaste: return segment["solved"].bool == true
        case .diyName: return !(segment["name"].text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .slowTask: return segment["claimed"].bool == true
        case .musicCorner, .silentOrder, .timeWindow: return false
        case .barter, .mixer: return segment["finished"].bool == true // MP playkit-view.js isDone
        case .profile, .note: return segment["done"].bool == true
        case .compass: return segment["done"].bool == true || segment["skipped"].bool == true // MP: a skipped station is finished.
        // MP `isDone` / playkit-photocheck R11 g1 F3: only the server's `passed` ends the station; `flagged` is a trace for the merchant.
        case .photoCheck: return segment["passed"].bool == true
        case .typeIn:
            let cap = segment["tries"].integer ?? 0
            return segment["passed"].bool == true || (cap > 0 && (segment["attempts"].integer ?? 0) >= cap)
        case .hiddenObject:
            let total = segment["total"].integer ?? 0
            return total > 0 && Set((segment["foundIds"].array ?? []).compactMap(\.text)).count >= total
        case .random:
            let total = segment["drawCount"].integer ?? 0
            return total > 0 && (segment["drawn"].array ?? []).count >= total
        case .dailySign: return !(segment["claimedDate"].text ?? "").isEmpty
        case .coinFlip: return segment["flipped"].bool == true
        case .diceRoll: return segment["rolled"].bool == true
        case .walk: return segment["reached"].bool == true
        case .steps: return segment["reached"].bool == true || segment["skipped"].bool == true // MP `isDone`: a skipped walk station is finished.
        case .bingo: return PlayKitBingoBoard(segment).filled.count == 9
        case .match, .classify: return segment["passed"].bool == true
        case .reaction, .countdown, .stopwatch, .ballShake, .quietHold, .shout: return segment["submitted"].bool == true || segment["skipped"].bool == true
        }
    }
    /// An attempt cap is configuration, not proof an attempt occurred. In
    /// particular stopwatch exposes tries before it has an attempts field.
    public var reportedPass: Bool? {
        if kind == .photoCheck {
            if segment["degraded"].bool == true { return nil }
            if segment["passed"].bool == true { return true }
            if segment["flagged"].bool == true { return nil } // Explicit fallback readback has its own wording.
            return (segment["tries"].integer ?? 0) > 0 ? segment["passed"].bool : nil
        }
        let hasAttempt = (segment["attempts"].integer ?? 0) > 0
        guard complete || segment["submitted"].bool == true || segment["finished"].bool == true || hasAttempt else { return nil }
        return segment["passed"].bool
    }
    /// d6 and d20 use different authoritative wire fields. Never derive a
    /// missing total from pips, borrow the other mode's field, or reveal a
    /// configured/unacknowledged value before the server reports a roll.
    public var diceTotal: Int? {
        guard kind == .diceRoll, segment["rolled"].bool == true else { return nil }
        let mode = segment["mode"].text ?? "d6"
        if mode == "d20" { return segment["total"].integer }
        guard mode == "d6", let count = segment["diceCount"].integer, (1...2).contains(count),
              let sum = segment["sum"].integer, (count...(count * 6)).contains(sum) else { return nil }
        return sum
    }
    /// Only an authoritative attempt/result can select retry or terminal copy.
    /// Attempt limits alone never end a round; finished remains server-owned.
    public var reasoningResultKey: String? {
        guard [.sort, .match, .classify].contains(kind),
              let attempts = segment["attempts"].integer, attempts > 0,
              let passed = segment["passed"].bool else { return nil }
        if kind == .sort {
            guard let finished = segment["finished"].bool else { return nil }
            if passed { return finished ? "playkit.result.passed" : nil }
            if finished { return "playkit.reasoning.finishedNotPassed" }
        }
        if passed { return "playkit.result.passed" }
        return "playkit.reasoning.tryAgain"
    }
    /// Type-in verdict copy follows the server's submission flag, never the
    /// configured attempt cap or the locally measured text/time.
    public var typeInResultKey: String? {
        guard kind == .typeIn,
              let attempts = segment["attempts"].integer, attempts > 0,
              let submitted = segment["submitted"].bool,
              let passed = segment["passed"].bool else { return nil }
        if passed { return submitted ? "playkit.result.passed" : nil }
        return submitted ? "playkit.type.finishedNotPassed" : "playkit.type.retry"
    }
    /// The server's estimate tier is a readback, not a pass/fail or reward rule.
    /// Never infer a tier from a local guess, attempts, score or completion.
    public var estimateResultKey: String? {
        guard kind == .estimate, segment["submitted"].bool == true else { return nil }
        switch segment["tier"].text {
        case "HIT": return "playkit.estimate.result.hit"
        case "CLOSE": return "playkit.estimate.result.close"
        case "MISS": return "playkit.estimate.result.miss"
        default: return nil
        }
    }
    /// MP `playkit-estimate` `resultLine`: after the server tier, its receipt also carries the guess, the true value
    /// and the author's reveal. Only read once `estimateResultKey` exists; nil numbers hide the detail line.
    public var estimateReadback: PlayKitEstimateReadback? {
        guard estimateResultKey != nil else { return nil }
        let guess = segment["guess"].double
        let answer = segment["answer"].double
        let reveal = segment["reveal"].text?.trimmingCharacters(in: .whitespacesAndNewlines)
        return PlayKitEstimateReadback(guess: guess, answer: answer, reveal: reveal?.isEmpty == false ? reveal : nil,
                                       exact: segment["tier"].text == "HIT" && guess != nil && guess == answer)
    }
    /// G5: MP `stripLeadingHandMark` — a leading `[手写]` marker is never shown in kit feedback.
    public var feedback: String? { PlayKitHandMark.strip(segment["lastFeedback"].text ?? segment["feedback"].text) }
    /// r17 #12: "N or fewer wrong" after a wrong sort / match / classify / hangman answer; nil once passed.
    public var closeHint: Int? {
        guard [.sort, .match, .classify].contains(kind), segment["passed"].bool != true else { return nil }
        return PlayKitCloseHint.read(segment["closeHint"])
    }
    public var options: [PlayKitOption] {
        if kind == .predict || kind == .blindTaste { return PlayKitOption.read(segment["options"], idKey: "key") }
        if kind == .branch { return PlayKitOption.read(segment["currentStep"]["options"]) }
        if kind == .pricePair { return PlayKitOption.read(segment["items"], labelKey: "name") }
        return PlayKitOption.read(segment["options"])
    }
}

/// MP `utils/sensor-contract.js` (C1): each START_CHALLENGE makes the server issue a single-use `attemptId`; the
/// device-reported submit carries it only when it is new since the run began (`freshAttempt`), never an old one.
public enum PlayKitChallengeAttempt {
    public static let key = "attemptId"
    /// The device-reported kits that carry it (MP `playkit-view.js:1220-1229`). G5: compass too — MP
    /// `playkit-compass` submits `withAttempt({bearing}, {attemptId: freshAttempt(attemptId, attemptAtRun)})`.
    public static let kinds: Set<PlayKitScreenKind> = [.reaction, .quietHold, .shout, .stopwatch, .compass, .ballShake]
    /// MP `attemptOf`: a positive safe integer (or all-digit string); anything else is no id.
    public static func id(_ value: PlayWireValue) -> Int? {
        if let number = value.integer, number > 0, number <= 9_007_199_254_740_991 { return number }
        if let text = value.text?.trimmingCharacters(in: .whitespaces), !text.isEmpty, text.allSatisfy(\.isASCII),
           text.allSatisfy(\.isNumber), let number = Int(text), number > 0, number <= 9_007_199_254_740_991 { return number }
        return nil
    }
    /// MP `freshAttempt(current, atRunStart)`.
    public static func fresh(current: PlayWireValue, atRunStart: Int?) -> Int? {
        guard let id = id(current), id != atRunStart else { return nil }
        return id
    }
    /// MP `withAttempt(payload, detail)`.
    public static func attach(_ payload: [String: PlayWireValue], detail: [String: PlayWireValue]) -> [String: PlayWireValue] {
        guard let raw = detail[key], let id = id(raw) else { return payload }
        var next = payload; next[key] = .integer(Int64(id)); return next
    }
}

/// A retry verdict belongs to the submitted draft. Once that draft changes,
/// keep the old verdict hidden until a later server attempt or terminal result.
/// This only controls presentation; it never alters completion or submit gates.
public struct PlayKitReasoningFeedbackState: Equatable {
    private var editedKind: PlayKitScreenKind?
    private var editedAttempt: Int?
    public init() {}

    public mutating func markEdited(_ projection: PlayKitScreenProjection) {
        guard [.sort, .match, .classify].contains(projection.kind), !projection.complete else { return }
        editedKind = projection.kind
        editedAttempt = projection.segment["attempts"].integer
    }

    public func showsResult(for projection: PlayKitScreenProjection) -> Bool {
        guard editedKind == projection.kind else { return true }
        // An authoritative terminal result always remains visible, including
        // sort's finished-without-passing outcome. No attempt cap is consulted.
        if projection.complete { return true }
        guard let attempts = projection.segment["attempts"].integer else { return false }
        return attempts > max(0, editedAttempt ?? 0)
    }
}

/// A bounded picker over the public estimate range, matching mini's unit / ten /
/// power-of-ten ticks and inclusive upper endpoint. It never reads an answer,
/// tolerance, score or verdict. Numerically unsafe ranges have no picker.
public struct PlayKitEstimateReadback: Equatable {
    public let guess: Double?
    public let answer: Double?
    public let reveal: String?
    public let exact: Bool
    public var difference: Double? {
        guard let guess, let answer, guess.isFinite, answer.isFinite else { return nil }
        return abs(guess - answer)
    }
}

public struct PlayKitEstimateWheel: Equatable {
    public static let maximumTicks = 2002
    public let minimum: Double
    public let maximum: Double
    public let ticks: [Double]
    public var initialIndex: Int { ticks.count / 2 }
    public init?(segment: PlayWireValue) {
        guard let lo = segment["min"].double, let hi = segment["max"].double,
              lo.isFinite, hi.isFinite, hi >= lo else { return nil }
        let span = hi - lo
        // Mini's decimal digit rule switches to exponent text at 1e21 and
        // would generate an unbounded list there. Reject that unsupported range.
        guard span.isFinite, span < 1e21 else { return nil }
        let step: Double
        if span <= 2000 { step = 1 }
        else if span <= 20000 { step = 10 }
        else {
            // Decimal powers up to 1e21 are exactly representable here. Using
            // log10 can round a just-below-power span into the next digit count.
            var scale = 1.0
            var decimalThreshold = 1000.0
            let roundedSpan = span.rounded()
            while roundedSpan >= decimalThreshold {
                scale *= 10; decimalThreshold *= 10
            }
            step = scale
        }
        guard step.isFinite, step > 0 else { return nil }
        let intervals = floor(span / step)
        // Check before converting or allocating, including for enormous ranges.
        guard intervals.isFinite, intervals >= 0, intervals <= Double(Self.maximumTicks - 2) else { return nil }
        var values: [Double] = []
        var value = lo
        while value <= hi {
            guard values.count < Self.maximumTicks - 1 else { return nil }
            values.append(value)
            if value == hi { break }
            // Match mini's repeated addition, including fractional lower bounds.
            let next = value + step
            guard next.isFinite, next > value else { return nil }
            value = next
        }
        if values.last != hi { values.append(hi) }
        guard values.count <= Self.maximumTicks else { return nil }
        minimum = lo; maximum = hi; ticks = values
    }
    public func value(at index: Int) -> Double? {
        guard ticks.indices.contains(index) else { return nil }
        return ticks[index]
    }
}

/// The board is a server-projected topic-progress readback. Tapping a tile cannot
/// mark it complete, award a line, redeem a reward or fabricate a backend action.
public struct PlayKitBingoBoard: Equatable {
    public static let lines = [[0,1,2], [3,4,5], [6,7,8], [0,3,6], [1,4,7], [2,5,8], [0,4,8], [2,4,6]]
    public let filled: Set<Int>
    public let segment: PlayWireValue
    public init(_ segment: PlayWireValue) {
        self.segment = segment
        filled = Set((segment["filledPositions"].array ?? []).compactMap(\.integer).filter { (0..<9).contains($0) })
    }
    public var completedLines: [[Int]] { Self.lines.filter { Set($0).isSubset(of: filled) } }
    public var linePositions: Set<Int> { Set(completedLines.flatMap { $0 }) }
    public func title(at index: Int) -> String {
        let specs = segment["cellSpecs"].array ?? [], labels = segment["labels"].array ?? []
        return specs.indices.contains(index) ? (specs[index]["t"].text ?? "") : labels.indices.contains(index) ? (labels[index].text ?? "") : ""
    }
    public func instruction(at index: Int) -> String {
        let specs = segment["cellSpecs"].array ?? []
        return specs.indices.contains(index) ? (specs[index]["how"].text ?? "") : ""
    }
}

/// Immutable review identity: it cannot silently acquire a new server version while
/// a confirmation sheet, keyboard or camera is on screen. No answer data is persisted.
public struct PlayKitActionReview: Equatable, Identifiable {
    public let id: UUID
    public let sessionID: Int; public let version: Int
    public let kind: String; public let action: String
    public let payload: [String: PlayWireValue]
    public let compareQuestion: PlayCompareQuestion?
    let owner: PlayExperienceSession
    init(state: PlayAdvancedState, owner: PlayExperienceSession, kind: String, action: String, payload: [String: PlayWireValue]) {
        id = UUID(); sessionID = state.sessionID; version = state.version
        self.owner = owner; self.kind = kind; self.action = action; self.payload = payload
        compareQuestion = kind == "compare" ? (try? PlayCompareQuestion(state.playKit["compare"])) : nil
    }
}

public enum PlayKitInputContract {
    /// Photo-record write on the existing `photoCheck` segment. Not `SUBMIT_PHOTO_CHECK`.
    /// MP `photoSubmitAction` / `photocheck:textconfirm` and the server's AdvancedActionJudgement use `SUBMIT_PHOTO_RECORD`.
    public static let recordAction = "SUBMIT_PHOTO_RECORD"
    /// Body `PlayPhotoRecordSubmission` already accepted for mode `RECORD`.
    public static func recordBody(_ submission: PlayPhotoRecordSubmission) -> [String: PlayWireValue] {
        switch submission {
        case .textConfirmed: return ["textConfirmed": .bool(true)]
        case .image(let url): return ["imageUrl": .string(url)]
        }
    }
    /// Posts that body on `api/play/advanced/action` through the kit session. No new route.
    @MainActor public static func postRecord(_ submission: PlayPhotoRecordSubmission, through model: PlayAdvancedCoordinator) async {
        await model.submit(kind: "photoCheck", action: recordAction, detail: recordBody(submission))
    }
    public static func validate(kind: String, action: String, payload: [String: PlayWireValue], segment: PlayWireValue) throws {
        if kind == PlayKitPublishedWrites.hangmanKind {
            try validateHangman(action: action, payload: payload, segment: segment)
            return
        }
        if kind == PlayKitPublishedWrites.albumKind {
            try validateAlbum(action: action, payload: payload, segment: segment)
            return
        }
        if let deduction = DeductionKitKind(rawValue: kind) {
            try DeductionKitContract.validate(kind: deduction, action: action, payload: payload, segment: segment)
            return
        }
        guard let kind = PlayKitScreenKind(rawValue: kind) else { return } // Other existing kits keep their established boundary.
        guard segment.object != nil, !PlayKitScreenProjection(kind: kind, segment: segment).complete else { throw PlayExperienceError.invalidAction }
        func require(_ condition: Bool) throws { if !condition { throw PlayExperienceError.invalidAction } }
        // MP sensor-contract `withAttempt`: a device-reported submit may carry the server's challenge id. Never on a start.
        if let attempt = payload[PlayKitChallengeAttempt.key] {
            try require(PlayKitChallengeAttempt.kinds.contains(kind) && action != "START_CHALLENGE" && PlayKitChallengeAttempt.id(attempt) != nil)
        }
        let keys = Set(payload.keys).subtracting([PlayKitChallengeAttempt.key])
        func text(_ key: String, max: Int = 4096) -> Bool {
            guard let value = payload[key]?.text else { return false }
            return !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && value.utf16.count <= max
        }
        func finite(_ key: String, range: ClosedRange<Double>) -> Bool {
            guard let value = payload[key]?.double else { return false }; return value.isFinite && range.contains(value)
        }
        if action == "START_CHALLENGE" {
            // MP `compass:start` also opens a server attempt (playkit-view.js START_CHALLENGE {game:'compass'}).
            try require((kind.isChallenge || kind == .compass) && keys == ["game"] && payload["game"]?.text == kind.rawValue); return
        }
        if action == PlayKitSensorStation.reportAction || action == PlayKitSensorStation.skipAction {
            try require(PlayKitSensorStation.kinds.contains(kind.rawValue) && payload["game"]?.text == kind.rawValue)
            try require(segment["skipped"].bool != true)
            if action == PlayKitSensorStation.skipAction { try require(keys == ["game"] && PlayKitSensorStation.offersSkip(segment)); return }
            try require(keys == ["game"] || (keys == ["game", "denied"] && payload["denied"]?.bool == true)); return
        }
        let projection = PlayKitScreenProjection(kind: kind, segment: segment)
        let attemptOK = payload["attemptId"].map { ($0.integer ?? 0) > 0 } ?? true
        switch kind {
        case .qa:
            let mode = (segment["mode"].text ?? "TYPE").uppercased()
            if action == PlayKitPublishedWrites.accusationSlotsAction {
                // r17 #12 multi-slot accusation: the suspect is one of the qa options; every slot value is a
                // non-empty id. Which slot options exist and which are right is judged by the server only.
                let slots = payload["slots"]?.object ?? [:]
                try require(mode == "PICK" && keys == ["suspectId", "slots"] && projection.options.contains { $0.id == payload["suspectId"]?.text }
                            && !slots.isEmpty && slots.count <= 3 && slots.values.allSatisfy { !($0.text ?? "").isEmpty })
                return
            }
            if mode == "SHOT" { try require(keys == ["imageUrl"] && PlayExperienceService.validHTTPS(payload["imageUrl"]?.text ?? "")) }
            else if mode == "PICK", segment["multi"].bool == true {
                let ids = (payload["optionIds"]?.array ?? []).compactMap(\.text)
                try require(keys == ["optionIds"] && !ids.isEmpty && ids.count == payload["optionIds"]?.array?.count && Set(ids).count == ids.count && Set(ids).isSubset(of: Set(projection.options.map(\.id))))
            } else if mode == "PICK" { try require(keys == ["optionId"] && projection.options.contains { $0.id == payload["optionId"]?.text }) }
            else {
                try require(keys == ["input"] && text("input"))
                if segment["letterPool"] != .null, let pool = try PlayQuestionLetterPool(question: segment) {
                    let picked = (payload["input"]?.text ?? "").map { String($0) }
                    try require(picked.count == pool.answerLength && LetterPoolState.fits(picked, in: pool.chars))
                }
            }
        case .branch: try require(keys == ["optionId"] && projection.options.contains { $0.id == payload["optionId"]?.text })
        case .pricePair: try require(keys == ["pickId"] && projection.options.contains { $0.id == payload["pickId"]?.text })
        case .predict:
            // MP `predict:skip` (不选，继续) only for a closed round the player never picked in.
            if action == "SKIP_CLOSED_PREDICT" { try require(keys.isEmpty && segment["closed"].bool == true); return }
            try require(keys == ["optionKey"] && projection.options.contains { $0.id == payload["optionKey"]?.text })
        case .estimate:
            guard let lo = segment["min"].double, let hi = segment["max"].double, lo.isFinite, hi.isFinite, hi >= lo else { throw PlayExperienceError.malformed }
            try require(keys == ["value"] && finite("value", range: lo...hi))
        case .hiddenObject: try require(keys == ["x", "y"] && finite("x", range: 0...1) && finite("y", range: 0...1))
        case .scan: try require(keys == ["code"] && text("code", max: 4096))
        case .photoCheck:
            if segment["mode"].text == "RECORD" {
                try require(action == recordAction)
                if payload["textConfirmed"]?.bool == true {
                    try require(keys == ["textConfirmed"])
                    guard case .success(.textConfirmed) = PlayPhotoRecordSubmission.validate(mode: "RECORD", imageURL: nil, textConfirmed: true, submitPhotoCheck: false) else { throw PlayExperienceError.invalidAction }
                } else {
                    try require(keys == ["imageUrl"])
                    guard case .success = PlayPhotoRecordSubmission.validate(mode: "RECORD", imageURL: payload["imageUrl"]?.text, textConfirmed: false, submitPhotoCheck: false) else { throw PlayExperienceError.invalidAction }
                }
            } else if action == recordAction {
                // QA-412 C: a checked stop goes on without a photo only as `textConfirmed` true, never with an image.
                try require(keys == ["textConfirmed"] && payload["textConfirmed"]?.bool == true)
                guard case .success(.textConfirmed) = PlayPhotoRecordSubmission.validateCheckedStopWithoutPhoto(mode: segment["mode"].text, imageURL: nil, textConfirmed: true) else { throw PlayExperienceError.invalidAction }
            } else {
                try require(keys == ["imageUrl"] && PlayExperienceService.validHTTPS(payload["imageUrl"]?.text ?? ""))
            }
        case .profile:
            guard keys == ["answers", "avatarUrl"], let answers = payload["answers"]?.object else { throw PlayExperienceError.invalidAction }
            let questions = segment["questions"].array ?? [], questionKeys = Set(questions.compactMap { $0["key"].text })
            try require(Set(answers.keys).isSubset(of: questionKeys))
            for question in questions {
                guard let key = question["key"].text, !key.isEmpty else { throw PlayExperienceError.malformed }
                let answer = answers[key]?.text ?? ""
                // Current mini-program projection marks every profile question required.
                try require(!answer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                let limit = question["maxLength"].integer ?? 0
                try require(answer.utf16.count <= (limit > 0 ? limit : 4096))
                if question["kind"].text == "pick" { try require(PlayKitOption.read(question["options"], idKey: "key").contains { $0.id == answer }) }
            }
            let avatar = payload["avatarUrl"]?.text ?? ""
            try require(avatar.isEmpty || PlayExperienceService.validHTTPS(avatar))
            if segment["avatar"]["required"].bool == true { try require(!avatar.isEmpty) }
        case .note:
            let limit = segment["maxLength"].integer ?? 40
            try require(keys == ["text"] && text("text", max: limit > 0 ? limit : 40))
        case .typeIn: try require(keys == ["text", "elapsedMs"] && text("text") && finite("elapsedMs", range: 0...3_600_000))
        case .reaction:
            let times = payload["roundsMs"]?.array ?? [], expected = segment["rounds"].integer ?? 3
            try require(keys == ["roundsMs"] && times.count == (expected > 0 ? expected : 3) && times.allSatisfy { ($0.integer ?? -1) >= 120 && ($0.integer ?? Int.max) <= 60_000 })
        // MP `withAttempt`: a fresh server attemptId may ride along with the result.
        case .ballShake:
            try require(keys == ["hits"] && finite("hits", range: 0...100_000) && attemptOK)
            if let id = payload["attemptId"] {
                try require(PlayKitChallengeAttempt.id(segment["attemptId"]) == id.integer)
            }
        case .quietHold, .shout: try require(keys == ["heldMs"] && finite("heldMs", range: 0...3_600_000))
        case .countdown, .coinFlip, .diceRoll, .random: try require(payload.isEmpty)
        case .stopwatch: try require(keys == ["stoppedMs"] && finite("stoppedMs", range: 0...3_600_000))
        case .dailySign:
            // MP `dailysign:accept` sends {}: the claim itself, no message or photo.
            if payload.isEmpty { break }
            let limit = segment["textMax"].integer ?? 40
            try require(keys == ["text", "photoUrl"] && text("text", max: limit > 0 ? limit : 40))
            let photo = payload["photoUrl"]?.text ?? ""; try require(photo.isEmpty || PlayExperienceService.validHTTPS(photo))
        case .sort:
            let ids = PlayKitOption.read(segment["items"]).map(\.id), order = (payload["order"]?.array ?? []).compactMap(\.text)
            try require(keys == ["order"] && !ids.isEmpty && order.count == ids.count && order.count == payload["order"]?.array?.count && Set(order) == Set(ids))
        case .match:
            let left = Set(PlayKitOption.read(segment["left"]).map(\.id)), right = Set(PlayKitOption.read(segment["right"]).map(\.id))
            let pairs = payload["pairs"]?.array ?? []
            let rows = pairs.compactMap { $0.array?.compactMap(\.text) }
            try require(keys == ["pairs"] && !left.isEmpty && rows.count == left.count && rows.count == pairs.count && pairs.allSatisfy { $0.array?.count == 2 } && rows.allSatisfy { $0.count == 2 })
            try require(Set(rows.map { $0[0] }) == left && Set(rows.map { $0[1] }) == right)
        case .classify:
            let items = Set(PlayKitOption.read(segment["items"]).map(\.id)), bins = Set(PlayKitOption.read(segment["bins"]).map(\.id))
            let placement = payload["placement"]?.object ?? [:]
            try require(keys == ["placement"] && !items.isEmpty && Set(placement.keys) == items && placement.values.allSatisfy { bins.contains($0.text ?? "") })
        case .compare:
            try require(action == "SUBMIT_COMPARE")
            try PlayCompareQuestion(segment).validate(payload)
        case .compass: try require((keys == ["bearing"] || keys == ["attemptId", "bearing"]) && finite("bearing", range: 0...359) && attemptOK)
        case .blindTaste: try require(keys == ["key"] && projection.options.contains { $0.id == payload["key"]?.text })
        case .diyName: try require(keys == ["name"] && text("name", max: max(1, segment["maxLength"].integer ?? 16)))
        case .slowTask:
            try require(payload.isEmpty)
            if action == "START_SLOW_TASK" { try require(segment["started"].bool != true) }
            else if action == "CLAIM_SLOW_TASK" { try require(segment["started"].bool == true && segment["daysLeft"].integer == 0) }
            else { throw PlayExperienceError.unsupported }
        case .trueFalse:
            try require(action == "SUBMIT_TRUE_FALSE" && keys == ["answer"] && payload["answer"]?.bool != nil)
        case .imageGuess:
            try require(action == "SUBMIT_IMAGE_GUESS")
            if keys == ["action"] && payload["action"]?.text == "REVEAL_STEP" {
                let level = segment["revealLevel"].integer ?? 0
                let total = segment["totalClues"].integer ?? 0
                try require(level < total)
            } else {
                try require(keys == ["guess"] && text("guess", max: 200))
            }
        case .jigsaw:
            let rows = max(2, min(4, segment["rows"].integer ?? 2))
            let cols = max(2, min(4, segment["cols"].integer ?? 2))
            let count = rows * cols
            let order = (payload["order"]?.array ?? []).compactMap(\.integer)
            try require(action == "SUBMIT_JIGSAW" && keys == ["order"] && order.count == count && order.count == payload["order"]?.array?.count && Set(order) == Set(0..<count))
        case .scratchCard:
            let progress = payload["progress"]?.double ?? 0
            try require(action == "SUBMIT_SCRATCH_CARD" && keys == ["progress"] && progress.isFinite && progress > 0 && progress <= 1.0)
        case .barter:
            // MP SUBMIT_BARTER {order}: a non-empty sequence of distinct offer ids; the server replays it.
            let offers = Set(PlayKitBarterPlan(segment).offers.map(\.id))
            let order = (payload["order"]?.array ?? []).compactMap(\.text)
            try require(action == "SUBMIT_BARTER" && keys == ["order"] && !order.isEmpty && order.count == payload["order"]?.array?.count
                        && Set(order).count == order.count && Set(order).isSubset(of: offers))
        case .mixer:
            // MP SUBMIT_MIXER {trackId, unmuted}: a known track, and only tracks that started muted.
            let mixer = PlayKitMixer(segment)
            let ids = Set(mixer.tracks.map(\.id)), muted = Set(mixer.tracks.filter(\.startMuted).map(\.id))
            let unmuted = (payload["unmuted"]?.array ?? []).compactMap(\.text)
            try require(action == "SUBMIT_MIXER" && keys == ["trackId", "unmuted"] && ids.contains(payload["trackId"]?.text ?? "")
                        && unmuted.count == payload["unmuted"]?.array?.count && Set(unmuted).isSubset(of: muted))
        case .silentOrder, .musicCorner, .timeWindow: throw PlayExperienceError.unsupported
        case .bingo, .walk, .steps: throw PlayExperienceError.unsupported // WeChat encrypted step proof has no approved native replacement.
        }
    }

    /// SUBMIT_HANGMAN `{slots: {"i": ch}}` (every editable cell, one code point) or the whole word `{input}`
    /// (non-blank, bounded; the server rebuilds the answer). Never once solved.
    private static func validateHangman(action: String, payload: [String: PlayWireValue], segment: PlayWireValue) throws {
        guard segment.object != nil, segment["solved"].bool != true else { throw PlayExperienceError.invalidAction }
        if action == PlayKitPublishedWrites.hangmanAction, Set(payload.keys) == ["input"] {
            if segment["inputMode"].text == "pool" { throw PlayExperienceError.invalidAction }
            guard let input = payload["input"]?.text, PlayKitHangmanProjection.wholeWordPayload(input)?["input"] == .string(input)
            else { throw PlayExperienceError.invalidAction }
            return
        }
        if segment["inputMode"].text == "pool" {
            guard action == PlayKitPublishedWrites.hangmanAction else { throw PlayExperienceError.invalidAction }
            try PlayKitHangmanProjection(validated: segment).validate(payload)
            return
        }
        guard action == PlayKitPublishedWrites.hangmanAction, Set(payload.keys) == ["slots"],
              let slots = payload["slots"]?.object, !slots.isEmpty else { throw PlayExperienceError.invalidAction }
        var editable = Set<String>()
        for (offset, row) in (segment["slots"].array ?? []).enumerated() {
            let rawKind = row["kind"].text ?? ""
            let kind = ["SEPARATOR", "PREFILLED", "FILLED", "BLANK"].contains(rawKind) ? rawKind : "BLANK"
            guard kind == "FILLED" || kind == "BLANK" else { continue }
            let index = row["i"].integer ?? offset
            guard index >= 0 else { throw PlayExperienceError.invalidAction }
            editable.insert(String(index))
        }
        guard !editable.isEmpty, Set(slots.keys) == editable else { throw PlayExperienceError.invalidAction }
        for (key, value) in slots {
            guard let index = Int(key), index >= 0, String(index) == key, let text = value.text else { throw PlayExperienceError.invalidAction }
            let scalars = Array(text.unicodeScalars)
            guard scalars.count == 1, text == String(scalars[0]),
                  text.trimmingCharacters(in: .whitespacesAndNewlines) == text else { throw PlayExperienceError.invalidAction }
        }
    }

    /// SUBMIT_ALBUM `{imageUrls: [https URL]}`. One photo. Done albums and payment fields are refused.
    private static func validateAlbum(action: String, payload: [String: PlayWireValue], segment: PlayWireValue) throws {
        guard segment.object != nil, segment["done"].bool != true else { throw PlayExperienceError.invalidAction }
        guard action == PlayKitPublishedWrites.albumAction, Set(payload.keys) == ["imageUrls"],
              let urls = payload["imageUrls"]?.array, urls.count == 1, urls.count == payload["imageUrls"]?.array?.count,
              let url = urls[0].text, PlayExperienceService.validHTTPS(url) else { throw PlayExperienceError.invalidAction }
    }
    /// Match the backend's UTF-16 limits without splitting a visible grapheme.
    public static func limitText(_ text: String, toUTF16 limit: Int) -> String {
        var result = "", used = 0
        for character in text {
            let value = String(character), units = value.utf16.count
            guard used + units <= max(0, limit) else { break }
            result += value; used += units
        }
        return result
    }
    /// Aspect-fit image hit testing. Letterboxing and out-of-image taps are rejected,
    /// not clamped into a valid-looking corner hit.
}

/// CG-09 / CG-10: an optional reference picture attached to a puzzle. Absent means no entry.
public enum PlayKitReferenceImage {
    public static let keys = ["referenceImage", "referenceImageUrl", "remoteFallbackImage"]
    public static func source(in segment: PlayWireValue) -> String? {
        for key in keys {
            if let value = segment[key].text?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty { return value }
        }
        return nil
    }
    public static func alt(in segment: PlayWireValue) -> String? {
        let value = segment["referenceImageAlt"].text?.trimmingCharacters(in: .whitespacesAndNewlines)
        return value?.isEmpty == false ? value : nil
    }
}

/// r17-L19: where the answer comes from, set per station by the author (root `answerSource` of the kit config).
/// The server sends only `onsite`, `knowledge` or `story`, on the run view's `playKit` (and the template projection).
/// It is a label, not part of judging. Missing or unknown values show nothing, like the mini program's stage.
public enum PlayKitAnswerSource: String, Equatable, CaseIterable {
    case onsite, knowledge, story

    /// Reads the kit segment first, then the run's `playKit` root, the same order as the mini program's `pickPlayKit`.
    public static func resolve(segment: PlayWireValue, playKit: PlayWireValue) -> PlayKitAnswerSource? {
        for value in [segment["answerSource"], playKit["answerSource"]] {
            if let raw = value.text, let source = PlayKitAnswerSource(rawValue: raw) { return source }
        }
        return nil
    }

    /// Same words as the mini program: 现场观察 / 知识题 / 线索推理.
    public var title: String {
        switch self {
        case .onsite: return W8Text.t("现场观察", "Look on site")
        case .knowledge: return W8Text.t("知识题", "General knowledge")
        case .story: return W8Text.t("线索推理", "From the clues")
        }
    }

    /// One line for VoiceOver that says what the label means for the player.
    public var accessibilityHint: String {
        switch self {
        case .onsite: return W8Text.t("答案要在现场看", "The answer is something you can see here")
        case .knowledge: return W8Text.t("不在现场也能答", "You can answer this without being here")
        case .story: return W8Text.t("答案在故事线索里", "The answer is in the story's clues")
        }
    }

    public var systemImage: String {
        switch self {
        case .onsite: return "eye"
        case .knowledge: return "book"
        case .story: return "magnifyingglass"
        }
    }
}

extension PlayKitInputContract {
    public static func imagePoint(x: Double, y: Double, viewWidth: Double, viewHeight: Double, imageWidth: Double, imageHeight: Double) -> (Double, Double)? {
        guard [x,y,viewWidth,viewHeight,imageWidth,imageHeight].allSatisfy(\.isFinite), viewWidth > 0, viewHeight > 0, imageWidth > 0, imageHeight > 0 else { return nil }
        let scale = min(viewWidth / imageWidth, viewHeight / imageHeight)
        let width = imageWidth * scale, height = imageHeight * scale
        let localX = x - (viewWidth - width) / 2, localY = y - (viewHeight - height) / 2
        guard (0...width).contains(localX), (0...height).contains(localY) else { return nil }
        return ((localX / width * 10_000).rounded() / 10_000, (localY / height * 10_000).rounded() / 10_000)
    }
}

/// Read-only receipt for the current server segment. This does not select a
/// local card, determine completion, or retain results across revisions.
public struct PlayKitPricePairResult: Equatable {
    public let lastPickID: String
    public let passed: Bool
    public let finished: Bool
    public let answerID: String?
    public init?(segment: PlayWireValue) {
        guard let rows = segment["items"].array, !rows.isEmpty,
              let attempts = segment["attempts"].integer, attempts > 0,
              let finished = segment["finished"].bool,
              let passed = segment["passed"].bool,
              let lastPick = segment["lastPickId"].text, !lastPick.isEmpty else { return nil }
        let ids = rows.compactMap { $0["id"].text }
        guard ids.count == rows.count, ids.allSatisfy({ !$0.isEmpty }),
              Set(ids).count == ids.count, ids.contains(lastPick),
              !passed || finished else { return nil }
        var answer: String?
        if finished {
            // Both successful and exhausted rounds publish the answer. Missing,
            // unknown or contradictory receipts must never highlight a card.
            guard let reported = segment["answerId"].text, ids.contains(reported),
                  passed ? reported == lastPick : reported != lastPick else { return nil }
            answer = reported
        }
        lastPickID = lastPick; self.passed = passed; self.finished = finished; answerID = answer
    }
}
