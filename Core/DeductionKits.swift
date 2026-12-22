import Foundation

/// r17 #18 deduction kit family — casebook, testimony, street sequence. Same contract as the
/// mini program (`pages/playkit/components/playkit-casebook|testimony|streetseq`) and the
/// server (`DeductionKits.java`): the server judges, answers never reach the client, and the
/// state lives in the advanced session. This file only reads the server view and shapes payloads.
public enum DeductionKitKind: String, CaseIterable, Identifiable, Sendable {
    case casebook, testimony, streetSeq
    public var id: String { rawValue }
    public var submitAction: String {
        switch self {
        case .casebook: return "SUBMIT_CASEBOOK"
        case .testimony: return "SUBMIT_TESTIMONY"
        case .streetSeq: return "SUBMIT_STREET_SEQ"
        }
    }
    public static let pressAction = "PRESS_TESTIMONY"
    public var actions: Set<String> { self == .testimony ? [Self.pressAction, submitAction] : [submitAction] }
    public static func present(in playKit: PlayWireValue) -> [Self] { allCases.filter { playKit[$0.rawValue].object != nil } }
}

/// Server verdict fields shared by the three kits. Copy comes from the server (`lastFeedback`);
/// the client never decides right or wrong.
public struct DeductionVerdict: Equatable, Sendable {
    public let attempts: Int; public let finished: Bool; public let passed: Bool; public let lastCorrect: Bool
    public let lastClose: Bool; public let lastFeedback: String?; public let remainingTries: Int?; public let cooldownSeconds: Int
    public init(_ s: PlayWireValue) {
        attempts = s["attempts"].integer ?? 0; finished = s["finished"].bool == true; passed = s["passed"].bool == true
        lastCorrect = s["lastCorrect"].bool == true; lastClose = s["lastClose"].bool == true
        lastFeedback = s["lastFeedback"].text.flatMap { $0.isEmpty ? nil : $0 }
        remainingTries = s["remainingTries"].integer; cooldownSeconds = max(0, min(15, s["mistakeCooldownSec"].integer ?? 0))
    }
    /// Testimony never fails: it ends when `passed`, or when the server closes it unsolved (`finished`, witness withdrew:
    /// no reachable answer after repeated restarts — the stop is settled without a failure). Casebook and street sequence end when finished.
    public func done(_ kind: DeductionKitKind) -> Bool { kind == .testimony ? (passed || finished) : finished }
}

/// A word chip or an evidence item. Not owned = a "?" card: kind and the author's rumour only, no label.
public struct DeductionCard: Identifiable, Equatable, Sendable {
    public let id: String; public let label: String?; public let kind: String?; public let owned: Bool; public let rumor: String?
    static func read(_ rows: PlayWireValue) -> [Self] {
        var seen = Set<String>()
        return (rows.array ?? []).compactMap { row in
            guard let id = row["id"].text, !id.isEmpty, seen.insert(id).inserted else { return nil }
            let owned = row["owned"].bool == true
            return .init(id: id, label: owned ? row["label"].text : nil, kind: row["kind"].text, owned: owned, rumor: row["rumor"].text)
        }
    }
}

public struct DeductionCasebook: Equatable, Sendable {
    public struct Blank: Equatable, Sendable { public let id: String; public let accepts: [String] }
    public enum Piece: Equatable, Sendable { case text(String), blank(String) }
    public struct Panel: Identifiable, Equatable, Sendable {
        public let id: String; public let pieces: [Piece]; public let blanks: [Blank]; public let locked: Bool; public let fill: [String: String]
    }
    public let title: String; public let chips: [DeductionCard]; public let panels: [Panel]
    public let confirmInSets: Int; public let maxTries: Int; public let verdict: DeductionVerdict
    public init(segment s: PlayWireValue) {
        title = s["title"].text ?? ""; chips = DeductionCard.read(s["chips"])
        confirmInSets = s["confirmInSets"].integer ?? 0; maxTries = s["maxTries"].integer ?? 0; verdict = DeductionVerdict(s)
        panels = (s["panels"].array ?? []).compactMap { p in
            guard let id = p["id"].text, !id.isEmpty else { return nil }
            let blanks = (p["blanks"].array ?? []).compactMap { b in b["id"].text.map { Blank(id: $0, accepts: (b["accepts"].array ?? []).compactMap(\.text)) } }
            let fill = (p["fill"].object ?? [:]).compactMapValues(\.text)
            return Panel(id: id, pieces: Self.pieces(p["text"].text ?? "", blanks: Set(blanks.map(\.id))), blanks: blanks, locked: p["locked"].bool == true, fill: fill)
        }
    }
    /// "{b1}在{b2}…" → text and blank pieces. Unknown braces stay text.
    public static func pieces(_ text: String, blanks: Set<String>) -> [Piece] {
        var out: [Piece] = []; var rest = Substring(text)
        while let open = rest.firstIndex(of: "{"), let close = rest[open...].firstIndex(of: "}") {
            let name = String(rest[rest.index(after: open)..<close])
            if blanks.contains(name) {
                if open > rest.startIndex { out.append(.text(String(rest[..<open]))) }
                out.append(.blank(name))
            } else { out.append(.text(String(rest[...close]))) }
            rest = rest[rest.index(after: close)...]
        }
        if !rest.isEmpty { out.append(.text(String(rest))) }
        return out
    }
    /// Local placement rule mirrored from the server: owned chips only, kind must fit, one chip once per sentence.
    public func canPlace(_ chipID: String, in blankID: String, panel: Panel) -> Bool {
        guard !panel.locked, let chip = chips.first(where: { $0.id == chipID }), chip.owned,
              let blank = panel.blanks.first(where: { $0.id == blankID }) else { return false }
        return blank.accepts.isEmpty || blank.accepts.contains(chip.kind ?? "")
    }
    public func complete(_ panel: Panel, fill: [String: String]) -> Bool { panel.blanks.allSatisfy { fill[$0.id] != nil } }
    /// Per sentence `{panelId, fill}`; with confirm-in-sets every filled open sentence goes together as `{fills}`.
    public func payload(current: Panel, fills: [String: [String: String]]) -> [String: PlayWireValue] {
        func wire(_ f: [String: String]) -> PlayWireValue { .object(f.mapValues { .string($0) }) }
        guard confirmInSets > 0 else { return ["panelId": .string(current.id), "fill": wire(fills[current.id] ?? [:])] }
        var all: [String: PlayWireValue] = [:]
        for p in panels where !p.locked && complete(p, fill: fills[p.id] ?? [:]) { all[p.id] = wire(fills[p.id] ?? [:]) }
        return ["fills": .object(all)]
    }
}

public struct DeductionTestimony: Equatable, Sendable {
    public struct Statement: Identifiable, Equatable, Sendable { public let id: String; public let text: String; public let pressed: Bool; public let press: String? }
    public let speakerName: String; public let avatar: String?; public let statements: [Statement]; public let evidence: [DeductionCard]
    public let credibility: Int; public let credibilityMax: Int; public let restarts: Int; public let lastRestart: Bool; public let verdict: DeductionVerdict
    public init(segment s: PlayWireValue) {
        speakerName = s["speaker"]["name"].text ?? ""; avatar = s["speaker"]["avatar"].text
        statements = (s["statements"].array ?? []).compactMap { r in
            guard let id = r["id"].text, let text = r["text"].text else { return nil }
            return .init(id: id, text: text, pressed: r["pressed"].bool == true, press: r["press"].text)
        }
        evidence = DeductionCard.read(s["evidence"])
        credibilityMax = max(1, s["credibilityMax"].integer ?? 3); credibility = max(0, min(credibilityMax, s["credibility"].integer ?? credibilityMax))
        restarts = s["restarts"].integer ?? 0; lastRestart = s["lastRestart"].bool == true; verdict = DeductionVerdict(s)
    }
}

public struct DeductionStreet: Equatable, Sendable {
    public static let headings: [(id: String, degrees: Double)] = [("N", 0), ("NE", 45), ("E", 90), ("SE", 135), ("S", 180), ("SW", 225), ("W", 270), ("NW", 315)]
    public let heading: Bool; public let prompt: String; public let directions: Int; public let icons: [PlayKitOption]
    public let pictogram: String?; public let length: Int; public let holdSeconds: Int; public let tapFallback: Bool; public let verdict: DeductionVerdict
    public init(segment s: PlayWireValue) {
        heading = s["mode"].text != "tap"; prompt = s["prompt"].text ?? ""; directions = s["directions"].integer == 8 ? 8 : 4
        icons = PlayKitOption.read(s["icons"]); pictogram = s["pictogram"].text.flatMap { $0.isEmpty ? nil : $0 }
        length = max(0, s["length"].integer ?? 0); holdSeconds = max(0, min(3, s["holdSeconds"].integer ?? 1))
        tapFallback = s["sensorFallback"].text != "none"; verdict = DeductionVerdict(s)
    }
    /// Direction ids the rose offers (4 or 8 way).
    public var rose: [String] { directions == 8 ? Self.headings.map(\.id) : ["N", "E", "S", "W"] }
    /// Nearest direction id for a compass reading.
    public static func direction(for degrees: Double, ways: Int) -> String {
        let step = ways == 8 ? 45.0 : 90.0
        let value = (degrees.truncatingRemainder(dividingBy: 360) + 360).truncatingRemainder(dividingBy: 360)
        let index = Int((value / step).rounded()) % Int(360 / step)
        return headings[index * Int(step / 45)].id
    }
    /// Raw readings in heading mode (the server checks tolerance); ids for tap mode or the tap fallback.
    public static func payload(bearings: [Double]) -> [String: PlayWireValue] { ["bearings": .array(bearings.map { .integer(Int64($0.rounded())) })] }
    public static func payload(sequence: [String]) -> [String: PlayWireValue] { ["seq": .array(sequence.map { .string($0) })] }
}

/// Request-side checks mirrored from the server so a malformed write never leaves the device.
/// They never judge the answer.
public enum DeductionKitContract {
    public static func validate(kind: DeductionKitKind, action: String, payload: [String: PlayWireValue], segment: PlayWireValue) throws {
        func require(_ ok: Bool) throws { if !ok { throw PlayExperienceError.invalidAction } }
        try require(segment.object != nil && kind.actions.contains(action) && !DeductionVerdict(segment).done(kind))
        let keys = Set(payload.keys)
        switch (kind, action) {
        case (.casebook, _):
            let book = DeductionCasebook(segment: segment)
            var fills: [String: [String: String]] = [:]
            if keys == ["panelId", "fill"], let id = payload["panelId"]?.text { fills[id] = (payload["fill"]?.object ?? [:]).compactMapValues(\.text) }
            else if keys == ["fills"] { for (id, f) in payload["fills"]?.object ?? [:] { fills[id] = (f.object ?? [:]).compactMapValues(\.text) } }
            try require(!fills.isEmpty)
            for (id, fill) in fills {
                guard let panel = book.panels.first(where: { $0.id == id }) else { throw PlayExperienceError.invalidAction }
                try require(book.complete(panel, fill: fill) && fill.count == panel.blanks.count && Set(fill.values).count == fill.count)
                try require(fill.allSatisfy { book.canPlace($0.value, in: $0.key, panel: panel) })
            }
        case (.testimony, DeductionKitKind.pressAction):
            let t = DeductionTestimony(segment: segment)
            try require(keys == ["statementId"] && t.statements.contains { $0.id == payload["statementId"]?.text })
        case (.testimony, _):
            let t = DeductionTestimony(segment: segment)
            try require(keys == ["statementId", "evidenceId"] && t.statements.contains { $0.id == payload["statementId"]?.text }
                && t.evidence.contains { $0.id == payload["evidenceId"]?.text && $0.owned })
        case (.streetSeq, _):
            let st = DeductionStreet(segment: segment)
            if keys == ["bearings"] {
                let values = (payload["bearings"]?.array ?? []).compactMap(\.double)
                try require(st.heading && values.count == st.length && values.allSatisfy(\.isFinite))
            } else {
                let ids = (payload["seq"]?.array ?? []).compactMap(\.text)
                let allowed = Set(st.heading ? st.rose : st.icons.map(\.id))
                try require(keys == ["seq"] && (!st.heading || st.tapFallback) && ids.count == st.length && ids.allSatisfy(allowed.contains))
            }
        }
    }
}
