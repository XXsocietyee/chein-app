import Foundation

/// Only the player's moves. A tile is identified by its pool index, including duplicate letters.
/// No verdict, cooldown, hint or request can be restored from this record.
public struct QZArrangement: Codable, Equatable, Sendable {
    public private(set) var selection = Set<String>()
    public private(set) var crossed = Set<String>()
    public private(set) var tiles = [Int: Int]()
    public private(set) var order = [String]()
    public private(set) var pairs = [QZPair]()
    public private(set) var placement = [String: String]()
    public private(set) var activeLeft: String?
    public private(set) var activeSlot: Int?

    public init(_ question: QZQuestion, showing payload: QZPayload? = nil) {
        if case let .order(items, _) = question.body { order = items.map(\.id) }
        var restored = payload ?? question.confirmed
        if restored == nil, case let .spell(slots, _) = question.body {
            var given = [Int: String]()
            for slot in slots where slot.kind == .filled { given[slot.index] = slot.char }
            restored = .slots(given)
        }
        switch restored {
        case let .pick(_, id), let .branch(_, id): selection = [id]
        case let .picks(ids): selection = Set(ids)
        case let .order(ids): order = ids
        case let .pairs(list): pairs = list
        case let .placement(map): placement = map
        case let .slots(map):
            if case let .spell(slots, pool) = question.body {
                for slot in slots where slot.isFillable {
                    guard let c = map[slot.index], let i = pool.indices.first(where: { pool[$0] == c && !tiles.values.contains($0) }) else { continue }
                    tiles[slot.index] = i
                }
            }
        default: break
        }
    }

    public mutating func select(_ id: String, multi: Bool) {
        crossed.remove(id)
        if selection.remove(id) == nil {
            if multi { selection.insert(id) } else { selection = [id] }
        }
    }

    public mutating func cross(_ id: String) {
        selection.remove(id)
        if crossed.remove(id) == nil { crossed.insert(id) }
    }

    public mutating func clear(_ slot: Int) {
        tiles[slot] = nil
        activeSlot = slot
    }

    public mutating func fill(_ tile: Int, in question: QZQuestion) {
        guard case let .spell(slots, pool) = question.body, pool.indices.contains(tile), !tiles.values.contains(tile) else { return }
        let empty = slots.filter { $0.isFillable && tiles[$0.index] == nil }
        guard let slot = empty.first(where: { $0.index == activeSlot }) ?? empty.first else { return }
        tiles[slot.index] = tile
        activeSlot = nil
    }

    public mutating func move(_ index: Int, by delta: Int) {
        guard order.indices.contains(index), order.indices.contains(index + delta) else { return }
        order.swapAt(index, index + delta)
    }

    public mutating func chooseLeft(_ id: String) {
        activeLeft = activeLeft == id ? nil : id
    }

    public mutating func link(_ right: String) {
        guard let left = activeLeft else { return }
        let same = pairs.contains(QZPair(left: left, right: right))
        pairs.removeAll { $0.left == left || $0.right == right }
        if !same { pairs.append(QZPair(left: left, right: right)) }
        activeLeft = nil
    }

    public mutating func place(_ item: String, in bin: String?) { placement[item] = bin }

    /// A full arrangement is required even when the wire accepts only one pair or category.
    public func next(_ q: QZQuestion) -> QZPayload? {
        let payload: QZPayload
        switch q.body {
        case let .choice(items), let .image(items):
            if q.isMulti { payload = .picks(items.map(\.id).filter(selection.contains)) }
            else {
                guard selection.count == 1, let i = items.firstIndex(where: { selection.contains($0.id) }) else { return nil }
                payload = .pick(index: i, optionID: items[i].id)
            }
        case let .story(step):
            guard selection.count == 1, let i = step.options.firstIndex(where: { selection.contains($0.id) }) else { return nil }
            payload = .branch(index: i, optionID: step.options[i].id)
        case let .spell(slots, pool):
            guard Set(tiles.keys) == Set(slots.filter(\.isFillable).map(\.index)),
                  Set(tiles.values).count == tiles.count, tiles.values.allSatisfy(pool.indices.contains) else { return nil }
            payload = .slots(tiles.mapValues { pool[$0] })
        case .order: payload = .order(order)
        case let .match(left, _):
            guard pairs.count == left.count, QZSession.fits(.pairs(pairs), q) else { return nil }
            if !q.checkSteps { return .pairs(pairs) }
            var done = [QZPair]()
            if case let .pairs(list)? = q.confirmed { done = list }
            guard done.allSatisfy(pairs.contains),
                  let pair = left.compactMap({ row in pairs.first { $0.left == row.id && !done.contains($0) } }).first else { return nil }
            payload = .pairs([pair])
        case let .sorting(bins, items):
            guard placement.count == items.count, QZSession.fits(.placement(placement), q) else { return nil }
            if !q.checkSteps { return .placement(placement) }
            guard q.rounds >= 0, q.rounds < bins.count - 1 else { return nil }
            var done = [String: String]()
            if case let .placement(map)? = q.confirmed { done = map }
            guard done.allSatisfy({ placement[$0.key] == $0.value }) else { return nil }
            let rows = items.map(\.id).filter { done[$0] == nil }, bin = bins[q.rounds].id
            payload = .round(bin: bin, rows: rows, inside: rows.filter { placement[$0] == bin })
        }
        return QZSession.fits(payload, q) ? payload : nil
    }

    /// Only a receipt for this exact step can advance the confirmed batch.
    public func continuation(after sent: QZSession.Request, result: QZSubmitResult, shell: QZShell) -> QZPayload? {
        guard case let .verdict(v) = result, v.outcome == .step, let seq = sent.seq,
              v.seq == seq + 1, shell.session.seq == v.seq, shell.phase == .playing,
              let next = next(shell.question), next != sent.payload else { return nil }
        return next
    }

    public func firstError(_ q: QZQuestion, verdict: QZVerdict?) -> String? {
        guard let verdict, verdict.outcome == .wrong || verdict.outcome == .ended else { return nil }
        let bad = verdict.wrongIDs ?? []
        switch q.body {
        case .choice, .image: return q.isMulti ? nil : selection.first
        case .match, .spell, .order, .sorting: return bad.first
        case .story: return nil
        }
    }
}

/// One draft per account, run and question. A changed option pool or story step invalidates it.
public struct QZDraft: Codable, Equatable, Sendable {
    let scope: String, questionID: String, revision: String, seq: Int
    let board: QZArrangement

    public init(_ board: QZArrangement, scope: String, question: QZQuestion, seq: Int) {
        self.scope = scope
        questionID = question.id
        self.seq = seq
        self.board = board
        var keys = [question.body.kind.rawValue, question.revision, String(question.isMulti), String(question.checkSteps)]
        switch question.body {
        case let .choice(items), let .image(items), let .order(items, _): keys += items.map(\.id)
        case let .story(step): keys += [step.id] + step.options.map(\.id)
        case let .spell(slots, pool): keys += slots.map { "\($0.index):\($0.kind.rawValue)" } + pool
        case let .sorting(a, b), let .match(a, b): keys += [String(a.count)] + a.map(\.id) + b.map(\.id)
        }
        revision = QZFileOutbox.name(scope: scope, questionID: keys.map { "\($0.utf8.count):\($0)" }.joined())
    }

    public func restore(scope: String, question: QZQuestion, seq: Int) -> QZArrangement? {
        guard self == QZDraft(board, scope: scope, question: question, seq: seq) else { return nil }
        return board
    }
}

public extension QZFileOutbox {
    private func draftURL(_ scope: String, _ id: String) -> URL {
        folder.appendingPathComponent("draft-" + Self.name(scope: scope, questionID: id))
    }

    func draft(scope: String, question: QZQuestion, seq: Int) -> QZArrangement? {
        guard let data = try? Data(contentsOf: draftURL(scope, question.id)),
              let value = try? JSONDecoder().decode(QZDraft.self, from: data) else { return nil }
        return value.restore(scope: scope, question: question, seq: seq)
    }

    func storeDraft(_ value: QZDraft) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try JSONEncoder().encode(value).write(to: draftURL(value.scope, value.questionID), options: .atomic)
    }

    func clearDraft(scope: String, id: String) {
        try? FileManager.default.removeItem(at: draftURL(scope, id))
    }
}
