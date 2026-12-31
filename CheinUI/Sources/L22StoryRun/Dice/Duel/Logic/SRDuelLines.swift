import Foundation

/// 宠物在这一场说的短句。发布者填了就用发布者的，没填用这里的草稿。不含剧情和地点；名字写 {pet}。
struct SRDuelLines: Equatable, Sendable {
    /// 开局那两行大字，一行一句。只有开局有。
    var lead: [String]
    /// 该你扔了。
    var say: String
    var edge = "别停那儿！", wait = "等等……", ask = "认输？", again = "还来？"
    var give = "……拿去吧。", keep = "先不给，路上再问我。", none = "没事，路上还有机会。"

    func fooled(_ natural: Int) -> String { "才 \(natural)？" }
    func share(_ points: Int) -> String { "我分你 \(points) 点。" }

    static func make(kind: DGRollKind, pet: DGPet, need: Int, lead: String? = nil, say: String? = nil) -> SRDuelLines {
        let filled = say.flatMap { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : $0 }
        var line = filled ?? { switch kind { case .first: "掷到 \(need)，我给你看样东西。"; case .mid: "要不要跟我掷一把？"; case .end: "这回，我可不让你。" } }()
        // 发布者把门槛写进了句子：以服务器的门槛为准。
        if kind == .first, let digits = line.range(of: "[0-9]+", options: .regularExpression) { line.replaceSubrange(digits, with: "\(need)") }
        let title = lead ?? "跟我摇骰子\n决定你的点数"
        return SRDuelLines(lead: kind == .first ? title.split(separator: "\n").map { pet.fill(String($0)) } : [], say: pet.fill(line))
    }

    /// 落定以后念给旁白听的那一句。
    static func spoken(_ receipt: DGReceipt) -> String {
        if receipt.critical { return "掷出 20，过了" }
        if receipt.lucky { return "掷出 \(receipt.natural)，落在幸运面，过了" }
        return "掷出 \(receipt.natural)，加成 \(receipt.total - receipt.natural)，共 \(receipt.total)，\(receipt.passed ? "过了" : "没过")"
    }
    static func spoken(_ stats: DGStats) -> String { "生命 \(stats.hp)，体力 \(stats.stamina)，幸运 \(stats.luck)" }
}
