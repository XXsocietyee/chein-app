import Foundation

// MP `pages/playkit/utils/barter-plan.js` + `components/playkit-barter` (以物换物) and
// `components/playkit-mixer` (调音台). Pure projections: the server replays and judges both.

/// 以物换物: tapping an offer only rehearses it on the phone (the bag and goals update locally, 撤回上一步 steps
/// back); 就这样换 sends the whole order (`SUBMIT_BARTER {order}`) and the server replays it from the start bag.
public struct PlayKitBarterPlan: Equatable {
    /// The twelve icon names in the contract; anything else falls back to the name's first character.
    public static let icons: Set<String> = ["clip", "coaster", "labels", "strap", "parcel", "tape", "book", "key", "ticket", "bag", "cup", "letter"]

    public struct Item: Equatable { public let id: String; public let name: String; public let icon: String }
    public struct Offer: Equatable { public let id: String; public let key: String; public let give: String; public let get: String }
    public struct Goal: Equatable { public let id: String; public let label: String; public let need: String; public let keep: String }

    public let title: String
    public let items: [Item]
    public let start: [String]
    public let goals: [Goal]
    public let offers: [Offer]

    public init(_ segment: PlayWireValue) {
        title = segment["title"].text ?? ""
        items = (segment["items"].array ?? []).compactMap { row in
            guard let id = row["id"].text, !id.isEmpty else { return nil }
            let icon = row["icon"].text ?? ""
            return Item(id: id, name: row["name"].text ?? "", icon: Self.icons.contains(icon) ? icon : "")
        }
        start = (segment["start"].array ?? []).compactMap(\.text)
        goals = (segment["goals"].array ?? []).compactMap { row in
            guard let id = row["id"].text, !id.isEmpty else { return nil }
            return Goal(id: id, label: row["label"].text ?? "", need: row["need"].text ?? "", keep: row["keep"].text ?? "")
        }
        offers = (segment["offers"].array ?? []).compactMap { row in
            guard let id = row["id"].text, !id.isEmpty else { return nil }
            return Offer(id: id, key: row["key"].text ?? "", give: row["give"].text ?? "", get: row["get"].text ?? "")
        }
    }

    /// MP `replay`: walk the order from the start bag; a step whose `give` is not in the bag stops the walk.
    public func replay(_ order: [String]) -> (bag: [String: Int], broken: Int) {
        var bag: [String: Int] = [:]
        for id in start { bag[id, default: 0] += 1 }
        let byID = Dictionary(offers.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        for (index, offerID) in order.enumerated() {
            guard let offer = byID[offerID], (bag[offer.give] ?? 0) > 0 else { return (bag, index) }
            bag[offer.give, default: 0] -= 1
            if bag[offer.give] == 0 { bag[offer.give] = nil }
            bag[offer.get, default: 0] += 1
        }
        return (bag, -1)
    }

    /// MP `pick`: append only an unused offer whose `give` is in the rehearsed bag; otherwise the same order.
    public func pick(_ order: [String], _ offerID: String) -> [String] {
        guard !order.contains(offerID), let offer = offers.first(where: { $0.id == offerID }),
              (replay(order).bag[offer.give] ?? 0) > 0 else { return order }
        return order + [offerID]
    }
    public static func undo(_ order: [String]) -> [String] { order.isEmpty ? order : Array(order.dropLast()) }

    public enum GoalState: String { case met, failed, open }
    public struct GoalRow: Equatable, Identifiable { public let id: String; public let label: String; public let met: Bool; public let state: GoalState }
    public struct Thing: Equatable, Identifiable { public let id: String; public let itemID: String; public let name: String; public let icon: String; public let glyph: String }
    public enum OfferState: String { case used, ready, off }
    public struct OfferRow: Equatable, Identifiable {
        public let id: String; public let key: String
        public let giveName: String; public let getName: String; public let giveIcon: String; public let getIcon: String
        /// 1-based step when used, else 0.
        public let step: Int
        public let state: OfferState
        public var used: Bool { state == .used }
    }
    public struct View: Equatable {
        public let goals: [GoalRow]
        public let bag: [Thing]
        public let offers: [OfferRow]
        /// Name of a keep item the rehearsal lost (MP 「X就不在背包里了」); empty when none.
        public let lostKeep: String
        public let allMet: Bool
        /// Server `lastFeedback` for the judged plan still on screen.
        public let wrongFeedback: String
        /// When the server sent no feedback: the first failed goal's label (MP 「还没换到X」).
        public let wrongGoal: String
        public let canUndo: Bool
        public var canSubmit: Bool { canUndo }
    }

    /// MP `view`: a goal is red only while the plan on screen is the one the server judged.
    public func view(order: [String], receipt: PlayWireValue) -> View {
        let names = Dictionary(items.map { ($0.id, $0.name) }, uniquingKeysWith: { first, _ in first })
        let iconOf = Dictionary(items.map { ($0.id, $0.icon) }, uniquingKeysWith: { first, _ in first })
        let bag = replay(order).bag, startBag = replay([]).bag
        let lastOrder = (receipt["lastOrder"].array ?? []).compactMap(\.text)
        let failedIDs = receipt["failedGoals"].array?.compactMap(\.text)
        let confirmedWrong = receipt["passed"].bool != true && !order.isEmpty && lastOrder == order && failedIDs != nil
        let failed = Set(confirmedWrong ? (failedIDs ?? []) : [])
        let goalRows = goals.map { goal -> GoalRow in
            let target = goal.need.isEmpty ? goal.keep : goal.need
            let met = !target.isEmpty && (bag[target] ?? 0) > 0
            return GoalRow(id: goal.id, label: goal.label, met: met, state: met ? .met : (failed.contains(goal.id) ? .failed : .open))
        }
        let offerRows = offers.map { offer -> OfferRow in
            let step = order.firstIndex(of: offer.id)
            let usable = step == nil && (bag[offer.give] ?? 0) > 0
            return OfferRow(id: offer.id, key: offer.key, giveName: names[offer.give] ?? "", getName: names[offer.get] ?? "",
                            giveIcon: iconOf[offer.give] ?? "", getIcon: iconOf[offer.get] ?? "",
                            step: step.map { $0 + 1 } ?? 0, state: step != nil ? .used : usable ? .ready : .off)
        }
        let lost = goals.first { !$0.keep.isEmpty && (startBag[$0.keep] ?? 0) > 0 && (bag[$0.keep] ?? 0) == 0 }
        var wrongFeedback = "", wrongGoal = ""
        if confirmedWrong {
            let feedback = receipt["lastFeedback"].text ?? ""
            if !feedback.isEmpty { wrongFeedback = feedback }
            else { wrongGoal = goalRows.first { $0.state == .failed }?.label ?? "" }
        }
        return View(goals: goalRows, bag: Self.row(bag, items: items), offers: offerRows,
                    lostKeep: lost.flatMap { names[$0.keep] } ?? "",
                    allMet: !goalRows.isEmpty && goalRows.allSatisfy(\.met),
                    wrongFeedback: wrongFeedback, wrongGoal: wrongGoal, canUndo: !order.isEmpty)
    }

    /// MP `bagRow`: items in config order, one cell per copy; unknown ids after.
    static func row(_ bag: [String: Int], items: [Item]) -> [Thing] {
        var out: [Thing] = []
        var seen = Set<String>()
        for item in items {
            seen.insert(item.id)
            for index in 0..<(bag[item.id] ?? 0) {
                out.append(Thing(id: "\(item.id)-\(index)", itemID: item.id, name: item.name, icon: item.icon, glyph: String(item.name.prefix(1))))
            }
        }
        for id in bag.keys.sorted() where !seen.contains(id) {
            for index in 0..<(bag[id] ?? 0) {
                out.append(Thing(id: "\(id)-\(index)", itemID: id, name: id, icon: "", glyph: String(id.prefix(1))))
            }
        }
        return out
    }
}

/// 调音台: rows from the server tracks; the player picks one track and toggles mutes. `SUBMIT_MIXER
/// {trackId, unmuted}` — which track is right and the wrong-answer reply stay on the server.
public struct PlayKitMixer: Equatable {
    public struct Track: Equatable, Identifiable {
        public let id: String; public let label: String; public let startMuted: Bool
        public var on: Bool
        public let bars: [Int]
    }
    public let title: String
    public var tracks: [Track]
    public let audioBefore: String, audioAfter: String, captionBefore: String, captionAfter: String

    public init(_ segment: PlayWireValue) {
        title = segment["title"].text ?? ""
        tracks = (segment["tracks"].array ?? []).compactMap { row in
            guard let id = row["id"].text, !id.isEmpty else { return nil }
            let muted = row["muted"].bool == true
            return Track(id: id, label: row["label"].text ?? "", startMuted: muted, on: !muted, bars: Self.wave(id))
        }
        audioBefore = segment["audioBefore"].text ?? ""; audioAfter = segment["audioAfter"].text ?? ""
        captionBefore = segment["captionBefore"].text ?? ""; captionAfter = segment["captionAfter"].text ?? ""
    }
    /// MP `unmutedIds`: tracks the player turned on (muted at the start, on now).
    public var unmuted: [String] { tracks.filter { $0.startMuted && $0.on }.map(\.id) }
    /// MP `canConfirm`: the picked track must be on.
    public func canConfirm(_ selected: String) -> Bool { tracks.first { $0.id == selected }?.on == true }
    public mutating func toggle(_ id: String) {
        guard let index = tracks.firstIndex(where: { $0.id == id }) else { return }
        tracks[index].on.toggle()
    }

    /// MP `waveOf`: a decorative waveform fixed by the id (FNV-1a seed, xorshift32), heights 20–100.
    public static func wave(_ id: String, count: Int = 24) -> [Int] {
        var hash: UInt32 = 0x811c9dc5
        for unit in id.utf16 { hash ^= UInt32(unit); hash = hash &* 0x01000193 }
        var x: UInt32 = hash == 0 ? 1 : hash
        return (0..<count).map { index in
            x ^= x << 13; x ^= x >> 17; x ^= x << 5
            let envelope = 0.55 + 0.45 * sin(Double(index) / Double(count) * Double.pi)
            return Int((20 + 80 * envelope * Double(x % 1000) / 1000).rounded())
        }
    }
}
