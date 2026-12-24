import Foundation

/// 宠物在这一场说的短句。发布者填了就用发布者的，没填用它自己那句（SRDuelWords）。不含剧情和地点；名字写 {pet}。
struct SRDuelLines: Equatable, Sendable {
    /// 开局那两行大字，一行一句。只有开局有。
    var lead: [String]
    /// 该你扔了。
    var say: String
    /// 输了马上接的一句；结尾没有，是空的。
    var lost = ""
    /// 分点那一屏说的。
    var deal = ""
    var edge = "别停那儿！", wait = "等等……", ask = "认输？", again = "还来？"
    var give = "……拿去吧。", keep = "先不给，路上再问我。", none = "没事，路上还有机会。"

    func fooled(_ natural: Int) -> String { "才 \(natural)？" }
    func share(_ points: Int) -> String { "我分你 \(points) 点。" }

    /// 作者没写时服务器给的那句（合同第 8 节）。一字不差才当成没写。
    static func stock(_ kind: DGRollKind, need: Int) -> String {
        switch kind { case .first: "掷到 \(need)，我给你看样东西。"; case .mid: "那边好像有东西，要不要看看？"; case .end: "最后一次，我陪你掷。" }
    }

    /// prize：赢了真会拿到东西才许诺，不知道就只说门槛，路上照服务器那句。won：开局赢过它。
    static func make(kind: DGRollKind, pet: DGPet, need: Int, lead: String? = nil, say: String? = nil, prize: Bool = false, won: Bool = false) -> SRDuelLines {
        let given = say?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "", isOwn = !given.isEmpty && given != stock(kind, need: need)
        var line = say ?? ""
        if !isOwn {
            line = switch kind {
            case .first: (prize ? SRDuelWords.startPrize : .startPlain).line(pet, need: need)
            case .mid: prize ? (won ? SRDuelWords.midAgain : .midFirst).line(pet) : stock(.mid, need: need)
            case .end: "这回，我可不让你。"
            }
        } else if kind == .first, let digits = line.range(of: "[0-9]+", options: .regularExpression) {
            // 发布者把门槛写进了句子：以服务器的门槛为准。
            line.replaceSubrange(digits, with: "\(need)")
        }
        let title = lead ?? "跟我摇骰子\n决定你的点数"
        return SRDuelLines(lead: kind == .first ? title.split(separator: "\n").map { pet.fill(String($0)) } : [], say: pet.fill(line),
                           lost: kind == .first ? SRDuelWords.startLost.line(pet) : kind == .mid ? SRDuelWords.midLost.line(pet) : "",
                           deal: kind == .first ? SRDuelWords.deal.line(pet) : "")
    }

    /// 落定以后念给旁白听的那一句。
    static func spoken(_ receipt: DGReceipt) -> String {
        if receipt.critical { return "掷出 20，过了" }
        if receipt.lucky { return "掷出 \(receipt.natural)，落在幸运面，过了" }
        return "掷出 \(receipt.natural)，加成 \(receipt.total - receipt.natural)，共 \(receipt.total)，\(receipt.passed ? "过了" : "没过")"
    }
    static func spoken(_ stats: DGStats) -> String { "HP \(stats.hp)，体力 \(stats.stamina)，幸运 \(stats.luck)" }
}
