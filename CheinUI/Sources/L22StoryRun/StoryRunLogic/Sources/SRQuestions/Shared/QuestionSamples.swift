import Foundation

/// 预览和测试用的样例，全部出自虚构主题《最后一件失物》和原型表单里的默认值。不含真实路线内容。
public enum QZSamples {
    private static func items(_ texts: [String], _ prefix: String) -> [QZItem] {
        texts.enumerated().map { QZItem(id: "\(prefix)\($0.offset + 1)", text: $0.element) }
    }
    private static func question(_ kind: QZKind, _ title: String, _ body: QZBody, long: Bool = false) -> QZQuestion {
        QZQuestion(id: "\(kind.rawValue)\(long ? "-long" : "")", title: title, body: body, canHint: true)
    }

    public static func short(_ kind: QZKind) -> QZQuestion {
        switch kind {
        case .choice: question(kind, "灯是谁关的？", .choice(items(["守门人", "送信的孩子", "住在楼上的画家"], "o")))
        case .image: question(kind, "哪一张里，猫不止一只？", .image(items(["门口", "窗台", "楼梯"], "o")))
        case .spell: question(kind, "抬头看这块匾，把缺的字补回去。", .spell(
            slots: ["振", "威", "", "军", "第"].enumerated().map { QZSlot(index: $0.offset, kind: $0.element.isEmpty ? .blank : .prefilled, char: $0.element) },
            pool: ["将", "奖", "酱", "浆"]))
        case .order: question(kind, "这几件事，哪件在前？", .order(items(["灯又亮了", "她把灯关上", "门铃响了", "楼下有人喊她的名字"], "s"), word: "开门"))
        case .match: question(kind, "这几样东西，原来各是谁的？", .match(
            left: items(["铜钥匙", "断了弦的琴", "半张车票"], "l"), right: items(["没回来的人", "看门的老周", "送报的小孩", "二楼的林老师"], "r")))
        case .sorting: question(kind, "哪几句是亲眼看见的，哪几句是听来的？", .sorting(
            bins: items(["亲眼看见", "听人说的"], "b"),
            items: items(["门口蹲着一对石狮", "夜里石狮会换位置", "左边那只缺了半个耳朵", "摸过耳朵的人会发财"], "i")))
        case .story: question(kind, "", .story(QZStoryStep(
            id: "s1", text: "前两样是一把椅子，一盏灯。第三样叫墨点盖住了，墨点是脚印的形状",
            options: items(["在墨点旁边写上一个名字", "蹲下来，问它想不想留下"], "o"))))
        }
    }

    /// 最长：数量和字数都顶到现有编辑器允许的上限，排版必须放得下。
    public static func longest(_ kind: QZKind) -> QZQuestion {
        let line = "这一句写得很长很长，长到要在很窄的手机上折成好几行，也一个字都不能被切掉，更不能压到旁边去"
        let title = String(repeating: "这道题的题目写到了允许的最长", count: 6)
        func many(_ n: Int, _ prefix: String, _ length: Int) -> [QZItem] { items((1...n).map { "\($0)" + String(line.prefix(length - 1)) }, prefix) }
        switch kind {
        case .choice: return question(kind, String(title.prefix(80)), .choice(many(6, "o", 42)), long: true)
        case .image: return question(kind, String(title.prefix(60)), .image(many(6, "o", 8)), long: true)
        case .spell: return question(kind, String(title.prefix(60)), .spell(
            slots: (0..<6).map { QZSlot(index: $0, kind: .blank) }, pool: Array("甲乙丙丁戊己庚辛壬癸子丑寅卯").map(String.init)), long: true)
        case .order: return question(kind, String(title.prefix(80)), .order(many(6, "s", 42), word: "一路平安"), long: true)
        case .match: return question(kind, String(title.prefix(60)), .match(left: many(6, "l", 26), right: many(8, "r", 26)), long: true)
        case .sorting: return question(kind, String(title.prefix(60)), .sorting(bins: many(4, "b", 12), items: many(8, "i", 38)), long: true)
        case .story: return question(kind, "", .story(QZStoryStep(id: "s1", text: String(repeating: line, count: 4), options: many(4, "o", 42))), long: true)
        }
    }

    /// 一份交得出去的答案（不代表对）。
    public static func answer(_ body: QZBody) -> QZPayload {
        switch body {
        case let .choice(o), let .image(o): .pick(index: 0, optionID: o[0].id)
        case let .spell(slots, pool): .slots(Dictionary(uniqueKeysWithValues: slots.filter(\.isFillable).enumerated().map { ($0.element.index, pool[$0.offset]) }))
        case let .order(o, _): .order(o.map(\.id))
        case let .match(l, r): .pairs(zip(l, r).map { QZPair(left: $0.id, right: $1.id) })
        case let .sorting(b, o): .placement(Dictionary(uniqueKeysWithValues: o.enumerated().map { ($0.element.id, b[$0.offset % b.count].id) }))
        case let .story(step): .branch(index: 0, optionID: step.options[0].id)
        }
    }
}
