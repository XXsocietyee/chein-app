import Foundation
import SRCore
import XCTest
@testable import SRQuestions

/// 验收二：真的 Swift 排版函数，在四种真机的尺寸上逐页查。
/// 数字和 node/AcceptLayout 的镜像对；规矩查出来的毛病只许是 `known` 里已经报过的，多一种就不过，修好了少一种不算错。
final class AcceptLayoutTests: XCTestCase {
    private struct Case { var kind: String, isLong: Bool, look: Look, width: Double, height: Double, top: Double, bottom: Double, want: [Double] }
    private struct Box { var name: String, x: Double, y: Double, width: Double, height: Double }
    /// 一种题翻成同一种样子：能点的、看得见的字、和 node 对的几个数、答错时宠物站哪。
    private struct Page {
        var key: [Double] = [], taps: [Box] = [], texts: [Box] = [], cut: [String] = [], font: Double?, pet: QZPetSpot?, isRound = false
        /// 点按区是各自露出来时的位置，互相不比叠不叠。
        var isLoose = false
        /// 要让位的那几种题：这一块在哪；连线自己先让了多少、绕哪条线缩。都看那句话多高。
        var box: ((Double) -> QZShellYield.Box)?, own: ((Double) -> QZMatchYield)?, base = 0.0
    }

    // MARK: 考题

    private func load() throws -> (cases: [Case], known: Set<String>) {
        let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(AcceptLayoutCases.json.utf8)) as? [String: Any])
        let rows = try XCTUnwrap(root["cases"] as? [[Any]]), known = try XCTUnwrap(root["known"] as? [String])
        let cases: [Case] = try rows.map { row in
            let numbers: [Double] = row.dropFirst(3).compactMap { ($0 as? NSNumber)?.doubleValue }
            let kind = try XCTUnwrap(row[0] as? String), size = try XCTUnwrap(row[1] as? String), name = try XCTUnwrap(row[2] as? String)
            let look = try XCTUnwrap(Look(rawValue: name))
            XCTAssertEqual(numbers.count, 8, "\(kind) \(size) \(name)")
            return Case(kind: kind, isLong: size == "long", look: look, width: numbers[0], height: numbers[1], top: numbers[2], bottom: numbers[3], want: Array(numbers.dropFirst(4)))
        }
        return (cases, Set(known))
    }
    private static func wide(_ text: String, _ size: Double) -> Double {
        var sum = 0.0
        for c in text { sum += (c.isASCII ? 0.55 : 1.0) * size }
        return sum
    }
    private let kinds: [String: QZKind] = ["bamboo": .choice, "dot": .choice, "image": .image, "spell": .spell, "order": .order, "match": .match, "sorting": .sorting]
    private func question(_ c: Case) -> QZQuestion {
        let kind = kinds[c.kind] ?? .choice
        return c.isLong ? QZSamples.longest(kind) : QZSamples.short(kind)
    }

    // MARK: 接头

    private func page(_ c: Case) -> Page {
        let context = QZContext(look: c.look, width: c.width, top: c.top, bottom: c.bottom), q = question(c)
        switch q.body {
        case let .choice(items): return c.kind == "dot" ? dot(q.title, items.map(\.text), context) : bamboo(items.map(\.text), context)
        case let .image(items): return image(items.count, context, c.height)
        case let .spell(slots, pool): return spell(slots, pool, context, c.height)
        case let .order(items, word): return order(items.map(\.text), word, context, c.height)
        case let .match(left, right): return match(left.map(\.text), right.map(\.text), context, c.height)
        case let .sorting(bins, items): return sorting(bins, items, context, c.height)
        case .story: return Page()
        }
    }
    private func bamboo(_ texts: [String], _ context: QZContext) -> Page {
        let l = QZChoiceBambooLayout(texts: texts, context: context, measure: { text, font in Self.wide(text, font.size) })
        var p = Page()
        for (i, s) in l.slats.enumerated() {
            p.taps.append(Box(name: "第 \(i + 1) 句", x: 12, y: s.top, width: context.width - 24, height: s.extent))
            p.texts.append(Box(name: "第 \(i + 1) 句", x: l.centered ? (context.width - s.width) / 2 : 44, y: s.top + (s.extent - s.height) / 2, width: s.width, height: s.height))
            if s.lines.map(\.text).joined() != texts[i] { p.cut.append("第 \(i + 1) 句") }
        }
        p.key = [l.slats[0].lines[0].font.size, l.slats[0].top, l.slats[l.slats.count - 1].top, l.slats[l.slats.count - 1].extent]
        p.font = l.slats.flatMap(\.lines).map(\.font.size).min()
        p.pet = QZChoiceBambooPet.spot
        return p
    }
    private func dot(_ title: String, _ options: [String], _ context: QZContext) -> Page {
        let l = QZChoiceDotLayout(title: title, options: options, context: context, measure: { text, size in Self.wide(text, size) })
        let all = Array(options.indices), ring = l.ring(all), head = l.head(ring)
        var p = Page()
        p.isRound = true
        for i in all {
            let a = ring.angles[i] ?? 0, x = context.width / 2 + cos(a) * ring.reach, y = ring.centerY + sin(a) * ring.reach
            p.taps.append(Box(name: "第 \(i + 1) 个圆", x: x - ring.r, y: y - ring.r, width: ring.r * 2, height: ring.r * 2))
        }
        if head.title.y + head.title.height > ring.headBottom + 0.5 { p.cut.append("题目压到圆上") }
        p.key = [ring.r, ring.centerY, ring.headBottom, head.title.size]
        p.font = ring.labels.values.map(\.size).min()
        return p
    }
    private func image(_ count: Int, _ context: QZContext, _ height: Double) -> Page {
        let l = QZImageLayout(ratios: Array(repeating: 4.0 / 3, count: count), context: context), last = l.photos[count - 1]
        var p = Page()
        for (i, photo) in l.photos.enumerated() { let b = photo.bounds; p.taps.append(Box(name: "第 \(i + 1) 张", x: b.x, y: b.y, width: b.width, height: b.height)) }
        p.texts = p.taps
        p.key = [l.photos[0].x, l.photos[0].y, l.photos[0].halfWidth, last.y]
        p.pet = QZImagePet.petSpot(l, screen: height)
        p.box = { _ in QZShellYield.Box(l) }
        return p
    }
    private func spell(_ slots: [QZSlot], _ pool: [String], _ context: QZContext, _ height: Double) -> Page {
        let l = QZSpellLayout(slots: slots, pool: pool, context: context)
        var p = Page()
        for (i, t) in l.tiles.enumerated() { p.taps.append(Box(name: "字块 \(i + 1)", x: t.x, y: t.y, width: t.width, height: t.height)) }
        p.texts = p.taps
        for cell in l.cells where cell.isGap { p.taps.append(Box(name: "缺口 \(cell.index)", x: cell.frame.x, y: cell.frame.y, width: cell.frame.width, height: cell.frame.height)) }
        p.texts.append(Box(name: "匾", x: l.board.x, y: l.board.y, width: l.board.width, height: l.board.height))
        p.key = [l.cells[0].frame.width, l.board.y, l.tiles[0].width, l.tiles[0].y]
        p.pet = QZSpellPet.petSpot(l, width: context.width, height: height)
        p.box = { _ in QZShellYield.Box(l) }
        return p
    }
    private func order(_ texts: [String], _ word: String?, _ context: QZContext, _ height: Double) -> Page {
        let l = QZOrderLayout(texts: texts, word: word, context: context, measure: { text, size in Self.wide(text, size) })
        var p = Page()
        for (i, lines) in l.lines.enumerated() {
            let y = l.top + Double(i) * l.row, tall = Double(lines.count) * l.lineHeight, wide = lines.map { Self.wide($0, l.fontSize) }.max() ?? 0
            p.taps.append(Box(name: "第 \(i + 1) 条", x: l.left, y: y, width: l.width, height: l.row))
            p.texts.append(Box(name: "第 \(i + 1) 条", x: l.left + l.textX, y: y + (l.row - tall) / 2, width: wide, height: tall))
            if tall > l.row || lines.joined() != texts[i] { p.cut.append("第 \(i + 1) 条") }
        }
        p.key = [l.fontSize, l.row, l.top, l.column]
        p.font = l.fontSize
        let spot = QZOrderPet.spot(layout: l, sag: 7 * Double(texts.count - 1), screen: height, reduced: false)
        p.pet = QZPetSpot(right: spot.right, bottom: spot.bottom)
        p.box = { _ in QZShellYield.Box(l, sag: 7 * Double(texts.count - 1)) }
        return p
    }
    private func match(_ left: [String], _ right: [String], _ context: QZContext, _ height: Double) -> Page {
        let l = QZMatchLayout(left: left, right: right, context: context, measure: { text, size in Self.wide(text, size) })
        var p = Page()
        func add(_ cells: [QZMatchLayout.Cell], _ texts: [String], _ name: String, _ x: Double, _ width: Double) {
            for (i, cell) in cells.enumerated() {
                let y = l.top + Double(i) * l.row, tall = Double(cell.lines.count) * l.lineHeight
                p.taps.append(Box(name: "\(name) \(i + 1)", x: x, y: y, width: width, height: l.row))
                p.texts.append(Box(name: "\(name) \(i + 1)", x: x + 17, y: y + (l.row - tall) / 2, width: cell.width, height: tall))
                if tall > l.row || cell.lines.joined() != texts[i] { p.cut.append("\(name) \(i + 1)") }
            }
        }
        add(l.leftCells, left, "左", l.left, l.seam - l.left)
        add(l.rightCells, right, "右", l.seam, l.left + l.sheet + QZMatchLayout.loose - l.seam)
        p.key = [l.fontSize, l.row, l.top, l.seam]
        p.font = l.fontSize
        p.pet = QZMatchPet.petSpot(l, height: height)
        let own: (Double) -> QZMatchYield = { QZMatchYield.target(l, message: min(QZShellLayout.messageHeight, $0).rounded(), screen: height) }
        p.own = own; p.base = l.top
        p.box = { QZShellYield.Box(l, own: own($0)) }
        return p
    }
    private func sorting(_ bins: [QZItem], _ items: [QZItem], _ context: QZContext, _ height: Double) -> Page {
        let heads = [bins[0].text, bins.dropFirst().map(\.text).joined(separator: "\n")]
        // 长纸：每一句走到它自己露出来的那个位置查一遍；让位、宠物照纸走到底时露着的那几句查
        let all = QZSortingLayout(heads: heads, items: items, context: context.sortingDesk, measure: { text, size, _ in Self.wide(text, size) }), l = all.seated, roll = QZSortingRoll(all), isLong = all.over > 0
        var p = Page()
        p.isLoose = isLong
        for (i, row) in l.rows.enumerated() {
            // 上下各收 8，矮的收到 44，两句都够得着时归近的（QZSortingBoard.row(at:)）
            let reach = max(8, (44 - (row.bottom - row.top)) / 2)
            let above = i > 0 ? min(reach, (row.top - l.rows[i - 1].bottom) / 2) : reach, below = i + 1 < l.rows.count ? min(reach, (l.rows[i + 1].top - row.bottom) / 2) : reach
            let lift = isLong ? all.over - roll.showing(all.rows[i]) : 0
            if isLong, row.top + lift < all.top - 0.5 || row.bottom + lift > all.view + 0.5 { p.cut.append("第 \(i + 1) 句走到了也露不全") }
            if i > 0, row.top < l.rows[i - 1].bottom { p.cut.append("第 \(i + 1) 句和上一句叠了") }
            p.taps.append(Box(name: "第 \(i + 1) 句", x: l.left, y: row.top - above + lift, width: l.right - l.left, height: row.bottom - row.top + above + below))
            if !isLong || row.top >= l.top { p.texts.append(Box(name: "第 \(i + 1) 句", x: l.middle - row.width / 2, y: row.top, width: row.width, height: row.bottom - row.top)) }
            if row.lines.joined() != items[i].text { p.cut.append("第 \(i + 1) 句") }
        }
        if l.bottom > context.bottom + 0.5 { p.cut.append("纸的下沿") }
        p.key = [l.fontSize, l.top, all.rows[0].top, all.rows[all.rows.count - 1].bottom]
        p.font = l.fontSize
        p.pet = QZSortingPet.spot(bottom: l.bottom, screen: height)
        p.box = { _ in QZShellYield.Box(l) }
        return p
    }

    // MARK: 规矩，和 node/AcceptLayout/pages.mjs 的 inspect 一样

    private func overlap(_ a: Box, _ b: Box) -> Double {
        let w = min(a.x + a.width, b.x + b.width) - max(a.x, b.x), h = min(a.y + a.height, b.y + b.height) - max(a.y, b.y)
        return min(w, h)
    }
    /// 宠物看得见的那一块，数从原型 pet/sad.webp 量来。
    private func petBox(_ spot: QZPetSpot, _ c: Case) -> Box {
        let s = spot.scale, axis = c.width - spot.right - 18
        return Box(name: "宠物", x: axis - 135.8 * s, y: spot.headTop(screen: c.height), width: 105.9 * s, height: 95 * s)
    }
    private func faults(_ p: Page, _ c: Case) -> [String: String] {
        var out: [String: String] = [:]
        let top = p.isRound ? c.top - 10 : c.top, limit = p.isRound ? c.height : c.bottom + (c.kind == "image" ? 2.5 : 0)
        for t in p.taps + p.texts {
            if !p.isRound, t.x < -0.5 || t.x + t.width > c.width + 0.5 { out["出界"] = t.name }
            if t.y < top - 0.5 || t.y + t.height > limit + 0.5 { out["出界"] = t.name }
        }
        for t in p.taps where min(t.width, t.height) < 43.95 { out["点按"] = "\(t.name) \(min(t.width, t.height))" }
        for list in p.isLoose ? [p.texts] : [p.taps, p.texts] {
            for i in list.indices {
                for j in list.indices where j > i {
                    let a = list[i], b = list[j]
                    let deep = p.isRound ? (a.width + b.width) / 2 - hypot(a.x - b.x, a.y - b.y) : overlap(a, b)
                    if deep > 0.5 { out["重叠"] = "\(a.name) \(b.name)" }
                }
            }
        }
        if !p.cut.isEmpty { out["切字"] = p.cut.joined(separator: "、") }
        if let font = p.font, font < 11 { out["字小"] = "\(font)" }
        guard let make = p.box else {
            if let spot = p.pet { for t in p.texts where overlap(petBox(spot, c), t) > 4 { out["宠物"] = t.name } }
            return out
        }
        // 题面底下那句话一行到四行，题让开以后再查：叠不叠、掉没掉出去、宠物盖没盖字
        for rows in 1...4 {
            let words = Double(rows) * QZShellType.message.line(), box = make(words), own = p.own?(words) ?? QZMatchYield()
            let shift = QZShellYield.target(box, asked: c.top, message: words, screen: c.height)
            func put(_ y: Double) -> Double { shift.place(p.own == nil ? y : p.base + own.y + (y - p.base) * own.scale, in: box) }
            let said = Box(name: "回应", x: 28, y: c.top + QZShellLayout.messageGap, width: c.width - 56, height: words)
            var spot: QZPetSpot?
            if let pet = p.pet, let kind = kinds[c.kind] { spot = QZShellPet.placed(pet, kind, box: box, shift: shift, screen: c.height) }
            for (i, t) in p.texts.enumerated() {
                var now = t
                now.y = put(t.y); now.height = put(t.y + t.height) - now.y
                if overlap(said, now) > 2 { out["回应压字"] = "\(t.name)（话 \(rows) 行）" }
                if shift.y + own.y > 0, now.y + now.height > c.height - 17.5 { out["出界"] = "\(t.name)（话 \(rows) 行）" }
                if c.kind == "order" { now.y += 7 * Double(i) }
                if let spot, overlap(petBox(spot, c), now) > 4 { out["宠物"] = "\(t.name)（话 \(rows) 行）" }
            }
        }
        return out
    }

    // MARK: 测试

    func testSwiftLayoutsMatchTheNodeMirror() throws {
        let all = try load().cases
        XCTAssertGreaterThan(all.count, 100)
        for c in all {
            let got = page(c).key, name = "\(c.kind) \(c.isLong ? "最长" : "短") \(c.look) \(c.width)x\(c.height)"
            XCTAssertEqual(got.count, c.want.count, name)
            for (a, b) in zip(got, c.want) { XCTAssertEqual(a, b, accuracy: 0.01, name) }
        }
    }
    func testNothingNewIsBroken() throws {
        let (all, known) = try load()
        for c in all {
            for (rule, what) in faults(page(c), c) where !known.contains("\(c.kind) \(rule)") {
                XCTFail("\(c.kind) \(rule)：\(what)，\(c.isLong ? "最长" : "短") \(c.look) \(c.width)x\(c.height)")
            }
        }
    }
    func testTheRulesCatchABadPage() throws {
        let c = try XCTUnwrap(try load().cases.first { $0.kind == "match" && !$0.isLong && $0.height == 852 })
        XCTAssertTrue(faults(page(c), c).isEmpty)
        var low = page(c); low.taps[0].y = 900; XCTAssertNotNil(faults(low, c)["出界"])
        var twice = page(c); twice.taps[1].y = twice.taps[0].y; XCTAssertNotNil(faults(twice, c)["重叠"])
        var small = page(c); small.taps[0].height = 40; XCTAssertNotNil(faults(small, c)["点按"])
    }
    /// 剧情选择的断词靠系统，不和 node 对数，只查规矩。
    func testStoryFitsEveryPhone() {
        for long in [false, true] {
            let q = long ? QZSamples.longest(.story) : QZSamples.short(.story)
            guard case let .story(step) = q.body else { return XCTFail("不是剧情选择") }
            for (width, height, safeTop, safeBottom) in [(375.0, 667.0, 20.0, 0.0), (375, 812, 50, 34), (393, 852, 59, 34), (440, 956, 62, 34)] {
                let shell = QZShellLayout(width: width, height: height, safeTop: safeTop, safeBottom: safeBottom)
                let context = QZContext(look: .paper, width: width, top: shell.questionTop, bottom: shell.bodyBottom)
                let layout = QZStoryLayout(context: context, measure: { text, size in Self.wide(text, size) })
                let board = QZStoryBoard(step: step, layout: layout, look: .paper, reduced: true)
                var last = 0.0
                for i in step.options.indices {
                    guard let run = board.option(i) else { XCTFail("少了第 \(i + 1) 句"); continue }
                    XCTAssertGreaterThanOrEqual(run.y, last, "\(width)x\(height) 第 \(i + 1) 句压到上一句"); last = run.y + run.height
                    XCTAssertGreaterThanOrEqual(board.frame(i).height, 44)
                    for line in run.lines { XCTAssertLessThanOrEqual(run.x + line.width, width - 26, "\(width)x\(height)") }
                }
                XCTAssertLessThanOrEqual(last, context.bottom + 0.5, "\(width)x\(height)")
            }
        }
    }
}
