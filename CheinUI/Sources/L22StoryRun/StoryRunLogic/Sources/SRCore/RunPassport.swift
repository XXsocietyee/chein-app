import Foundation

/// The completed book in pages/playrun/components/run-passport/model.js.
/// An unfinished run has no ending to reveal.
public struct RunPassport: Equatable, Sendable {
    public let serial: String, date: String, said: String, dice: [Int], ending: String

    public init?(_ run: RunState?, sessionID: String?, ending: String) {
        guard let run, let card = run.card, sessionID == nil || sessionID == run.sessionId else { return nil }
        serial = card.serial.trimmingCharacters(in: .whitespacesAndNewlines)
        date = String(card.completedAt.split(separator: " ").first ?? "").replacingOccurrences(of: "-", with: ".")
        said = (run.echo.last { $0.stop != 0 } ?? run.echo.last)?.text.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        dice = [run.start?.n, run.mid?.total, run.end?.total].compactMap { $0 }
        self.ending = Self.whole(ending)
    }

    public static func place(_ name: String) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let plain = trimmed.replacingOccurrences(of: #"^[0-9]+\s*[·.、－—:：-]\s*"#, with: "", options: .regularExpression)
        return plain.isEmpty ? trimmed : plain
    }

    static func whole(_ text: String) -> String {
        let lines = text.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }
        var line = ""
        for part in lines where !part.isEmpty {
            if let last = line.last, !"。！？!?…；;，,：:、」』”".contains(last) { line += "。" }
            line += part
        }
        guard line.unicodeScalars.count > 60 else { return line }
        let head = String(line.unicodeScalars.prefix(60))
        if let stop = head.lastIndex(where: { "。！？!?…".contains($0) }) {
            var end = head.index(after: stop)
            if end != head.endIndex, "」』”".contains(head[end]) { end = head.index(after: end) }
            return String(head[..<end])
        }
        var prefix = String(head.unicodeScalars.prefix(59))
        if let last = prefix.last, "，,、；;：:".contains(last) { prefix.removeLast() }
        return prefix + "…"
    }
}
