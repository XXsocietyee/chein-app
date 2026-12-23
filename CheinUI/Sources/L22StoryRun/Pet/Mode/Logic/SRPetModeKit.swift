import Foundation

/// 五个通用动手模块的规则：手指轨迹进，进度出。画面、材质、震动都不在这里。
/// 拧 Unpack、按 Trim、对 Overlay、拨 Dial、拼 Join。坐标是模块自己那一块里的点，左上角是 0。
public enum SRPetModeKit {
    static let width = 306.0

    /// 拧：绕着圈松开每一颗，再把盖子掀开。来回拧都算数，所以手抖只会往前。
    public struct Unpack: Equatable, Sendable {
        public static let height = 300.0, loose = 330.0, lift = 70.0
        public private(set) var turned: [Double], angle: [Double]
        public private(set) var lid = 0.0, isOpen = false
        private var held: Int?, last: Double?, isLifting = false
        public let places: [SRPetModePoint]

        public init(screws: Int) {
            let n = min(5, max(1, screws)), w = SRPetModeKit.width, h = Self.height
            let layout: [[(Double, Double)]] = [[(50, 50)], [(16, 50), (84, 50)], [(16, 18), (84, 18), (50, 84)], [(16, 18), (84, 18), (16, 82), (84, 82)], [(16, 18), (84, 18), (50, 50), (16, 82), (84, 82)]]
            places = layout[n - 1].map { SRPetModePoint($0.0 / 100 * w, $0.1 / 100 * h) }
            turned = Array(repeating: 0, count: n); angle = turned
        }
        public func isOff(_ i: Int) -> Bool { turned[i] > Self.loose }
        public var left: Int { turned.indices.filter { !isOff($0) }.count }
        public var isSolved: Bool { isOpen }
        public var progress: Double {
            if isOpen { return 1 }
            let screws = turned.reduce(0) { $0 + min(1, $1 / Self.loose) } / Double(turned.count)
            return screws * 0.85 + min(1, -lid / Self.lift) * 0.15
        }
        /// 返回 false：扣件没松完就去掀盖，掀不动，该晃一下。
        @discardableResult public mutating func down(_ x: Double, _ y: Double) -> Bool {
            guard !isOpen else { return true }
            held = nil; last = nil; isLifting = false
            if let i = places.indices.first(where: { !isOff($0) && hypot(places[$0].x - x, places[$0].y - y) < 32 }) { held = i; return true }
            guard left == 0 else { return false }
            isLifting = true; last = y
            return true
        }
        public mutating func move(_ x: Double, _ y: Double) {
            guard !isOpen, x.isFinite, y.isFinite else { return }
            if let i = held {
                let dx = x - places[i].x, dy = y - places[i].y
                // 压在正中心时角度乱跳，不算。
                guard hypot(dx, dy) >= 7 else { return }
                let a = atan2(dy, dx) * 180 / .pi
                if let last { var d = a - last; if d > 180 { d -= 360 }; if d < -180 { d += 360 }; turn(i, d) }
                last = a
            } else if isLifting, let from = last {
                lid = min(0, lid + y - from); last = y
                if lid < -Self.lift { isOpen = true }
            }
        }
        public mutating func up() { held = nil; last = nil; isLifting = false; if !isOpen { lid = 0 } }
        /// 点一下拧 140 度；全松了，再点就掀开。
        public mutating func assist() { if let i = turned.indices.first(where: { !isOff($0) }) { turn(i, 140) } else { isOpen = true } }
        /// 旁白点某一颗。
        public mutating func assist(screw i: Int) { if turned.indices.contains(i) { turn(i, 140) } }
        private mutating func turn(_ i: Int, _ degrees: Double) { guard !isOff(i) else { return }; angle[i] += degrees; turned[i] += abs(degrees) }
    }

    /// 按：一句话删到限定字数，意思得留住。按住划过去连着删；从划掉的字起手就是恢复。
    public struct Trim: Equatable, Sendable {
        public enum Verdict: Equatable, Sendable { case notReady, missing(String), ok(String) }
        public static let columns = 6, rowHeight = 54.0
        public let letters: [String], keep: Int, need: [SRPetModeNeed]
        public private(set) var cut: Set<Int> = [], isSolved = false
        private var cutting: Bool?

        public init(text: String, keep: Int, need: [SRPetModeNeed]) {
            letters = text.filter { !$0.isWhitespace }.map { String($0) }
            self.keep = min(max(1, keep), max(1, letters.count)); self.need = need
        }
        public var kept: [Int] { letters.indices.filter { !cut.contains($0) } }
        public var sentence: String { kept.map { letters[$0] }.joined() }
        public var isReady: Bool { kept.count == keep }
        public var progress: Double {
            if isSolved { return 1 }
            let extra = letters.count - keep
            return extra <= 0 ? 0.9 : min(0.9, 0.9 * Double(min(cut.count, extra)) / Double(extra))
        }
        public func index(_ x: Double, _ y: Double) -> Int? {
            guard x >= 0, y >= 0, x < SRPetModeKit.width else { return nil }
            let i = Int(y / Self.rowHeight) * Self.columns + Int(x / (SRPetModeKit.width / Double(Self.columns)))
            return letters.indices.contains(i) ? i : nil
        }
        /// 返回 true：这一下真的改了一个字。
        @discardableResult public mutating func down(_ x: Double, _ y: Double) -> Bool { cutting = nil; return hit(x, y) }
        @discardableResult public mutating func move(_ x: Double, _ y: Double) -> Bool { hit(x, y) }
        public mutating func up() { cutting = nil }
        public mutating func toggle(_ i: Int) { guard !isSolved, letters.indices.contains(i) else { return }; if cut.contains(i) { cut.remove(i) } else { cut.insert(i) } }
        private mutating func hit(_ x: Double, _ y: Double) -> Bool {
            guard !isSolved, let i = index(x, y) else { return false }
            let has = cut.contains(i), on = cutting ?? !has
            cutting = on
            guard has != on else { return false }
            if on { cut.insert(i) } else { cut.remove(i) }
            return true
        }
        public mutating func submit() -> Verdict {
            guard isReady else { return .notReady }
            let text = sentence
            if let miss = need.first(where: { !$0.has.allSatisfy { $0.split(separator: "/").contains { text.contains($0) } } }) { return .missing(miss.say) }
            isSolved = true
            return .ok(text)
        }
        /// 点一下：先把误删的要紧字放回来，再删一个不要紧的。
        public mutating func assist() {
            guard !isSolved else { return }
            let wanted = keepers
            if let back = cut.sorted().first(where: { wanted.contains($0) }) { cut.remove(back); return }
            if kept.count > keep, let i = kept.last(where: { !wanted.contains($0) }) ?? kept.last { cut.insert(i); return }
            if kept.count < keep, let back = cut.min() { cut.remove(back); return }
            _ = submit()
        }
        /// 每个意思各留一处。
        private var keepers: Set<Int> {
            var out: Set<Int> = []
            for choice in need.flatMap(\.has) {
                let words = choice.split(separator: "/").map { $0.map { String($0) } }.filter { !$0.isEmpty && $0.count <= letters.count }
                search: for word in words {
                    for start in 0...(letters.count - word.count) where Array(letters[start..<start + word.count]) == word {
                        out.formUnion(start..<start + word.count); break search
                    }
                }
            }
            return out
        }
    }

    /// 对：把旧的拖到新的上，叠准了就吸住，再左右滑着看。x、y 是还差多少，按图的宽高算。
    public struct Overlay: Equatable, Sendable {
        public static let snap = 0.035, near = 0.075, enough = 0.75
        public private(set) var x = -0.16, y = 0.24, isFit = false, wipe = 1.0, wiped = 0.0
        public let height: Double
        private var last: SRPetModePoint?
        public init(height: Double) { self.height = max(1, height) }
        public var isSolved: Bool { isFit && wiped > Self.enough }
        /// 叠得多近，0…1；旧图的大小、歪多少、多透都看它。
        public var closeness: Double { isFit ? 1 : min(1, max(0, 1 - hypot(x, y) / 0.34)) }
        /// 手抖开一点会退一点，但吸住以后只进不退。
        public var progress: Double { isFit ? 0.6 + 0.4 * min(1, wiped / Self.enough) : 0.6 * closeness }
        public mutating func down(_ px: Double, _ py: Double) { last = SRPetModePoint(px, py); if isFit { slide(px / SRPetModeKit.width) } }
        public mutating func move(_ px: Double, _ py: Double) {
            guard px.isFinite, py.isFinite else { return }
            if isFit { slide(px / SRPetModeKit.width); return }
            guard let from = last else { return }
            x += (px - from.x) / SRPetModeKit.width; y += (py - from.y) / height; last = SRPetModePoint(px, py)
            if hypot(x, y) < Self.snap { fit() }
        }
        public mutating func up() { last = nil; if !isFit, hypot(x, y) < Self.near { fit() } }
        /// 点一下近一半；吸住以后点一下滑半幅。
        public mutating func assist() {
            if isFit { slide(wipe > 0.5 ? 0 : 1); return }
            x /= 2; y /= 2
            if hypot(x, y) < Self.near { fit() }
        }
        /// 吸住以后自己滑半幅给他看，也算在里面。
        public mutating func slide(_ to: Double) { guard isFit, to.isFinite else { return }; let v = min(1, max(0, to)); wiped += abs(v - wipe); wipe = v }
        private mutating func fit() { isFit = true; x = 0; y = 0; last = nil }
    }

    /// 拨：每样数一个数，上下拨成密码。松手停在最近的数上，轻点加一。
    public struct Dial: Equatable, Sendable {
        public static let step = 42.0
        public let answers: [Int]
        public private(set) var values: [Int], offset: [Double], isSolved = false
        private var held: Int?, last = 0.0, moved = 0.0
        public init(answers: [Int]) {
            self.answers = Array(answers.prefix(4)).map { min(9, max(0, $0)) }
            values = Array(repeating: 0, count: self.answers.count); offset = Array(repeating: 0, count: self.answers.count)
        }
        /// 不告诉他哪一位对了，只说拨过几位。
        public private(set) var touched: Set<Int> = []
        public var progress: Double { isSolved ? 1 : answers.isEmpty ? 0 : 0.9 * Double(touched.count) / Double(answers.count) }
        public mutating func down(_ wheel: Int, _ y: Double) { guard !isSolved, values.indices.contains(wheel) else { return }; held = wheel; last = y; moved = 0; offset[wheel] = 0 }
        /// 返回 true：过了一格。
        @discardableResult public mutating func move(_ y: Double) -> Bool {
            guard let i = held, y.isFinite else { return false }
            let before = offset[i].rounded()
            // 转轮一共三十格，拨到头就停，和网页一样。
            offset[i] = min(18 - Double(values[i]), max(-9 - Double(values[i]), offset[i] - (y - last) / Self.step)); moved += abs(y - last); last = y
            return offset[i].rounded() != before
        }
        public mutating func up() {
            guard let i = held else { return }
            held = nil
            let by = moved < 6 ? 1 : Int(offset[i].rounded())
            offset[i] = 0; nudge(i, by)
        }
        /// 旁白上下滑一格。
        public mutating func nudge(_ wheel: Int, _ by: Int) { guard !isSolved, values.indices.contains(wheel) else { return }; values[wheel] = ((values[wheel] + by) % 10 + 10) % 10; touched.insert(wheel) }
        /// 第一位数错的；全对就开了。
        public mutating func submit() -> Int? {
            if let i = answers.indices.first(where: { values[$0] != answers[$0] }) { return i }
            isSolved = !answers.isEmpty
            return nil
        }
    }

    /// 拼：切开的几块拖回原位，离得近就吸住；吸住的不会再掉。
    public struct Join: Equatable, Sendable {
        public static let snap = 26.0
        public struct Piece: Equatable, Sendable { public var index: Int, x: Double, y: Double, tilt: Double, isIn: Bool, homeX: Double, homeY: Double }
        public let columns: Int, rows: Int, width: Double, height: Double
        /// 从下往上叠，正拿着的在最上面。
        public private(set) var pieces: [Piece] = []
        public private(set) var held: Int?
        private var last = SRPetModePoint(0, 0)
        public var pieceWidth: Double { width / Double(columns) }
        public var pieceHeight: Double { height / Double(rows) }
        /// 图下面还要留一排放碎块。
        public var boardHeight: Double { height + pieceHeight + 34 }

        public init(columns: Int, rows: Int, ratio: Double) {
            self.columns = min(4, max(1, columns)); self.rows = min(4, max(1, rows)); width = SRPetModeKit.width
            height = (width * min(1.4, max(0.3, ratio))).rounded()
            let n = self.columns * self.rows, pw = width / Double(self.columns), ph = height / Double(self.rows)
            // 打乱的办法和网页一样，每次都一样乱。同分的按原来的先后。
            let order = (0..<n).sorted { a, b in let p = (a * 7 + 3) % (n + 1), q = (b * 7 + 3) % (n + 1); return p == q ? a < b : p < q }
            for (k, i) in order.enumerated() {
                pieces.append(Piece(index: i, x: (width - pw) * (n > 1 ? Double(k) / Double(n - 1) : 0), y: height + 20 + Double(k % 2) * 8, tilt: (k % 2 == 1 ? 1 : -1) * Double(3 + k % 3), isIn: false,
                                    homeX: Double(i % self.columns) * pw, homeY: Double(i / self.columns) * ph))
            }
        }
        public var left: Int { pieces.filter { !$0.isIn }.count }
        public var isSolved: Bool { left == 0 }
        public var progress: Double { Double(pieces.count - left) / Double(pieces.count) }
        /// 返回 true：抓起了一块。
        @discardableResult public mutating func down(_ x: Double, _ y: Double) -> Bool {
            guard let k = pieces.lastIndex(where: { !$0.isIn && x >= $0.x && x <= $0.x + pieceWidth && y >= $0.y && y <= $0.y + pieceHeight }) else { return false }
            var p = pieces.remove(at: k); p.tilt = 0; pieces.append(p)
            held = p.index; last = SRPetModePoint(x, y)
            return true
        }
        public mutating func move(_ x: Double, _ y: Double) {
            guard held != nil, x.isFinite, y.isFinite else { return }
            pieces[pieces.count - 1].x += x - last.x; pieces[pieces.count - 1].y += y - last.y; last = SRPetModePoint(x, y)
        }
        /// 返回 true：放对了。
        @discardableResult public mutating func up() -> Bool {
            guard held != nil else { return false }
            held = nil
            var p = pieces.removeLast()
            if hypot(p.x - p.homeX, p.y - p.homeY) < Self.snap { settle(p); return true }
            p.x = min(width - pieceWidth + 20, max(-20, p.x)); p.y = min(height + 30, max(-8, p.y)); pieces.append(p)
            return false
        }
        /// 点一下：替他放好一块。
        public mutating func assist() {
            held = nil
            guard let k = pieces.firstIndex(where: { !$0.isIn }) else { return }
            settle(pieces.remove(at: k))
        }
        private mutating func settle(_ piece: Piece) { var p = piece; p.x = p.homeX; p.y = p.homeY; p.tilt = 0; p.isIn = true; pieces.insert(p, at: 0) }
    }
}
