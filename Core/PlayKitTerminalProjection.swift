import Foundation

/// MP `components/playkit` `terminal-result` (data from `pages/play/utils/playkit-view.js`): shown instead of
/// the kit when the session ended FAILED / EXPIRED, or a COMPLETED challenge the server lets you run again.
/// Every value is the server's; nothing here judges the run.
public struct PlayKitTerminalProjection: Equatable {
    public static let retryAction = "RETRY"
    /// 本次玩法已超时 vs 本次玩法未通过.
    public let expired: Bool
    /// The qa answer text once that question is finished.
    public let detail: String
    /// 得分 N only when above 0.
    public let score: Int?
    /// 已完成 N 项 only when above 0.
    public let completedUnits: Int?
    /// `outcomeFeedback.reply`, falling back to nothing.
    public let feedback: String
    public let images: [String]
    public let canRetry: Bool
    /// 再次挑战 (challenge) vs 重新开始本次玩法; `leader` adds 队长 (team-owned, `ownerType == 2`).
    public let challenge: Bool
    public let leader: Bool

    public init?(state: PlayAdvancedState) {
        let r5 = state.config["outcomeRulesVersion"].integer == 1
        let ended = ["FAILED", "EXPIRED"].contains(state.status)
            || (state.status == "COMPLETED" && state.challenge.object != nil && state.canRetry)
        guard ended, !r5 || state.challenge.object != nil || state.plainOutcome else { return nil }
        expired = state.status == "EXPIRED"
        let qa = state.playKit["qa"]
        detail = qa["finished"].bool == true ? PlayKitTerminalProjection.tidy(qa["answerText"].text ?? "") : ""
        score = state.score.flatMap { $0 > 0 ? $0 : nil }
        completedUnits = state.completedUnits.flatMap { $0 > 0 ? $0 : nil }
        feedback = PlayKitTerminalProjection.tidy(state.outcomeFeedback["reply"].text ?? "")
        images = (state.outcomeFeedback["images"].array ?? []).compactMap(\.text).filter { !$0.isEmpty }
        canRetry = state.canRetry
        challenge = state.challenge.object != nil
        leader = state.ownerType == 2
    }

    /// MP `utils/keep-numerals.js` `tidyText`: no space after CJK punctuation, runs of spaces collapse, and a run of
    /// Chinese numerals is joined with U+2060 so it never breaks across lines.
    public static func tidy(_ text: String) -> String {
        var out = text.replacingOccurrences(of: "([。！？；，、：」』\"'）》】])[ \t]+", with: "$1", options: .regularExpression)
        out = out.replacingOccurrences(of: "[ \t]{2,}", with: " ", options: .regularExpression)
        guard let numerals = try? NSRegularExpression(pattern: "[〇零一二三四五六七八九十百千万亿两]{2,}") else { return out }
        let source = out as NSString
        var result = ""
        var cursor = 0
        for match in numerals.matches(in: out, range: NSRange(location: 0, length: source.length)) {
            result += source.substring(with: NSRange(location: cursor, length: match.range.location - cursor))
            result += source.substring(with: match.range).map(String.init).joined(separator: "\u{2060}")
            cursor = match.range.location + match.range.length
        }
        result += source.substring(from: cursor)
        return result
    }
}
