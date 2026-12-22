import SwiftUI
import CheinDesign
import Foundation

enum StudioKitVisualMotif: String, CaseIterable, Equatable {
    case moon, sun, star, leaf, key, boat, bird, clock, door, bell

    var symbol: String {
        switch self {
        case .moon: return "moon.fill"
        case .sun: return "sun.max.fill"
        case .star: return "star.fill"
        case .leaf: return "leaf.fill"
        case .key: return "key.fill"
        case .boat: return "sailboat.fill"
        case .bird: return "bird.fill"
        case .clock: return "clock.fill"
        case .door: return "door.left.hand.closed"
        case .bell: return "bell.fill"
        }
    }

    var visualDescription: String {
        switch self {
        case .moon:
            return "一个弯曲的轮廓，外侧圆润，内侧向里凹，两端逐渐变尖。"
        case .sun:
            return "中央是一个圆，周围向不同方向伸出一圈短线。"
        case .star:
            return "轮廓有五个向外伸出的尖角，尖角之间向内凹陷。"
        case .leaf:
            return "两侧弧线在尖端相交，中间有一条斜向延伸的脉络。"
        case .key:
            return "一端有圆孔，另一端是一根带有小齿的长杆。"
        case .boat:
            return "下方是两端翘起的底座，上方立着杆和三角形的帆。"
        case .bird:
            return "一个侧身的小动物轮廓，有尖嘴、羽翼和向后伸出的尾部。"
        case .clock:
            return "圆形轮廓里面有两根从中心向不同方向伸出的指针。"
        case .door:
            return "一个竖长的矩形框，里面有一块面板，靠边处有小把手。"
        case .bell:
            return "顶部有小突起，主体从上向下变宽，底部中央还有一个小圆弧。"
        }
    }
}

enum StudioKitVisualKind: Equatable {
    case imageGuess(StudioKitVisualMotif)
    case jigsaw(StudioKitVisualMotif)
    case scratchCard
    case hiddenObject(Int)
    case bingo
    case hangman(Int)
}

private struct StudioKitVisualGenerator {
    private var state: UInt64

    init(challengeID: UUID) {
        var hash: UInt64 = 14_695_981_039_346_656_037
        for byte in challengeID.uuidString.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 1_099_511_628_211
        }
        state = hash
    }

    private mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var value = state
        value = (value ^ (value >> 30)) &* 0xBF58476D1CE4E5B9
        value = (value ^ (value >> 27)) &* 0x94D049BB133111EB
        return value ^ (value >> 31)
    }

    mutating func permutation(count: Int) -> [Int] {
        guard count > 1 else {
            return count == 1 ? [0] : []
        }

        let original = Array(0..<count)
        var result = original

        for index in stride(from: count - 1, through: 1, by: -1) {
            let other = Int(next() % UInt64(index + 1))
            result.swapAt(index, other)
        }

        if result == original {
            result.swapAt(0, count - 1)
        }
        return result
    }
}

// 每个采样单元代表遮罩面积的万分之一。
// 拖擦和逐格操作共用同一份覆盖记录，重复擦除不会重复计数。
struct StudioKitVisualScratch {
    static let resolution = 100
    static let gridSide = 5
    static let threshold = 60

    private static let brushRadius: CGFloat = 7
    private static let cellSide = resolution / gridSide
    private static let total = resolution * resolution

    private var cleared = [Bool](
        repeating: false,
        count: StudioKitVisualScratch.total
    )
    private var cellCounts = [Int](
        repeating: 0,
        count: StudioKitVisualScratch.gridSide * StudioKitVisualScratch.gridSide
    )

    private(set) var clearedCount = 0

    var percentage: Int {
        clearedCount * 100 / Self.total
    }

    var canSubmit: Bool {
        percentage >= Self.threshold
    }

    func isCleared(x: Int, y: Int) -> Bool {
        guard (0..<Self.resolution).contains(x),
              (0..<Self.resolution).contains(y) else {
            return false
        }
        return cleared[y * Self.resolution + x]
    }

    func cellPercentage(_ index: Int) -> Int {
        guard cellCounts.indices.contains(index) else { return 0 }
        return cellCounts[index] * 100 / (Self.cellSide * Self.cellSide)
    }

    func isCellCleared(_ index: Int) -> Bool {
        guard cellCounts.indices.contains(index) else { return false }
        return cellCounts[index] == Self.cellSide * Self.cellSide
    }

    private mutating func clearPixel(x: Int, y: Int) {
        let offset = y * Self.resolution + x
        guard !cleared[offset] else { return }

        cleared[offset] = true
        clearedCount += 1

        let cell = (y / Self.cellSide) * Self.gridSide + x / Self.cellSide
        cellCounts[cell] += 1
    }

    mutating func clearCell(_ index: Int) {
        guard cellCounts.indices.contains(index),
              !isCellCleared(index) else {
            return
        }

        let startX = (index % Self.gridSide) * Self.cellSide
        let startY = (index / Self.gridSide) * Self.cellSide

        for y in startY..<(startY + Self.cellSide) {
            for x in startX..<(startX + Self.cellSide) {
                clearPixel(x: x, y: y)
            }
        }
    }

    // 输入使用相对于画面的归一化坐标。
    // 按线段与采样点的距离计算圆头笔刷扫过的真实区域。
    mutating func rub(from start: CGPoint, to end: CGPoint) {
        guard Self.isValid(start), Self.isValid(end),
              clearedCount < Self.total else {
            return
        }

        let scale = CGFloat(Self.resolution)
        let ax = start.x * scale
        let ay = start.y * scale
        let bx = end.x * scale
        let by = end.y * scale
        let dx = bx - ax
        let dy = by - ay
        let lengthSquared = dx * dx + dy * dy
        let radius = Self.brushRadius
        let radiusSquared = radius * radius

        let minX = max(0, Int(floor(min(ax, bx) - radius)))
        let maxX = min(Self.resolution - 1, Int(ceil(max(ax, bx) + radius)))
        let minY = max(0, Int(floor(min(ay, by) - radius)))
        let maxY = min(Self.resolution - 1, Int(ceil(max(ay, by) + radius)))

        guard minX <= maxX, minY <= maxY else { return }

        for y in minY...maxY {
            let py = CGFloat(y) + 0.5
            for x in minX...maxX {
                let px = CGFloat(x) + 0.5
                let projection: CGFloat

                if lengthSquared > 0 {
                    let dot = (px - ax) * dx + (py - ay) * dy
                    projection = min(1, max(0, dot / lengthSquared))
                } else {
                    projection = 0
                }

                let distanceX = px - (ax + projection * dx)
                let distanceY = py - (ay + projection * dy)

                if distanceX * distanceX + distanceY * distanceY <= radiusSquared {
                    clearPixel(x: x, y: y)
                }
            }
        }
    }

    private static func isValid(_ point: CGPoint) -> Bool {
        point.x.isFinite && point.y.isFinite &&
        (0...1).contains(point.x) && (0...1).contains(point.y)
    }

    // 合并同一行连续的未擦除区域，避免为每个采样点创建视图。
    func coveredPath(in size: CGSize) -> Path {
        var path = Path()
        guard size.width.isFinite, size.height.isFinite,
              size.width > 0, size.height > 0 else {
            return path
        }

        if clearedCount == 0 {
            path.addRect(CGRect(origin: .zero, size: size))
            return path
        }

        guard clearedCount < Self.total else { return path }

        let width = size.width / CGFloat(Self.resolution)
        let height = size.height / CGFloat(Self.resolution)

        for row in 0..<Self.resolution {
            let offset = row * Self.resolution
            var column = 0

            while column < Self.resolution {
                if cleared[offset + column] {
                    column += 1
                    continue
                }

                let start = column
                while column < Self.resolution && !cleared[offset + column] {
                    column += 1
                }

                path.addRect(
                    CGRect(
                        x: CGFloat(start) * width,
                        y: CGFloat(row) * height,
                        width: CGFloat(column - start) * width,
                        height: height
                    )
                )
            }
        }

        return path
    }
}

struct StudioKitVisualGame {
    let kind: StudioKitVisualKind
    let cards: [String]

    private(set) var order: [Int]
    private(set) var revealed: Set<Int> = []
    private(set) var choice: Int?
    private(set) var selectedPiece: Int?
    private(set) var marked: Set<Int> = []
    private(set) var letters: [Int] = []
    var scratch = StudioKitVisualScratch()

    private static let bingoLines: [[Int]] = [
        [0, 1, 2], [3, 4, 5], [6, 7, 8],
        [0, 3, 6], [1, 4, 7], [2, 5, 8],
        [0, 4, 8], [2, 4, 6]
    ]

    // 依次使用分散在画面各处的区域，中央保留给地图装饰。
    private static let searchSlots = [0, 2, 7, 3, 5, 1, 6, 8]

    init?(board: StudioKitBoard) {
        let input = board.cards
        guard !input.isEmpty, input.count <= 16,
              input.allSatisfy({
                  !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
                  $0.rangeOfCharacter(from: .newlines) == nil
              }) else {
            return nil
        }

        var generator = StudioKitVisualGenerator(challengeID: board.challengeId)
        let mode: StudioKitVisualKind
        let initialOrder: [Int]

        switch board.kind {
        case "imageGuess":
            guard (3...7).contains(input.count),
                  let motif = StudioKitVisualMotif(rawValue: input[0]),
                  Set(input.dropFirst()).count == input.count - 1 else {
                return nil
            }
            mode = .imageGuess(motif)
            initialOrder = Array(1..<input.count)

        case "jigsaw":
            guard input.count == 1,
                  let motif = StudioKitVisualMotif(rawValue: input[0]) else {
                return nil
            }
            mode = .jigsaw(motif)
            initialOrder = generator.permutation(count: 9)

        case "scratchCard":
            guard input.count == 1 else { return nil }
            mode = .scratchCard
            initialOrder = []

        case "hiddenObject":
            guard (3...8).contains(input.count),
                  input.indices.contains(board.number),
                  Set(input).count == input.count else {
                return nil
            }
            mode = .hiddenObject(board.number)
            initialOrder = generator.permutation(count: input.count)

        case "bingo":
            guard input.count == 9, Set(input).count == 9 else {
                return nil
            }
            mode = .bingo
            initialOrder = Array(input.indices)

        case "hangman":
            guard (5...16).contains(input.count),
                  (2...8).contains(board.number),
                  input.allSatisfy({
                      $0.unicodeScalars.count == 1 && $0 != "|"
                          && $0.rangeOfCharacter(from: .controlCharacters) == nil
                  }),
                  Set(input).count == input.count else {
                return nil
            }
            mode = .hangman(board.number)
            initialOrder = generator.permutation(count: input.count)

        default:
            return nil
        }

        kind = mode
        cards = input
        order = initialOrder
    }

    var checkpoint: StudioKitSelection? {
        switch kind {
        case .imageGuess: return revealed.isEmpty ? nil : .reviewed(revealed, choice)
        case .hiddenObject: return choice.map(StudioKitSelection.choice)
        case .jigsaw: return .tiles(order)
        case .bingo: return marked.isEmpty ? nil : .marked(marked)
        case .hangman: return letters.isEmpty ? nil : .letters(letters)
        case .scratchCard: return nil
        }
    }

    mutating func restore(_ saved: StudioKitSelection) {
        switch (kind, saved) {
        case (.imageGuess, .reviewed(let seen, let index)):
            for slot in seen { reveal(slot) }
            if let index { choose(index) }
        case (.hiddenObject, .choice(let index)): choose(index)
        case (.jigsaw, .tiles(let pieces)) where pieces.count == 9 && Set(pieces) == Set(0..<9):
            order = pieces
        case (.bingo, .marked(let values)):
            for index in values { toggleBingo(index) }
        case (.hangman, .letters(let values)):
            for index in values { appendLetter(index) }
        default: break
        }
    }

    var isAssembled: Bool {
        guard case .jigsaw = kind, order.count == 9 else { return false }
        return order.enumerated().allSatisfy { $0.offset == $0.element }
    }

    var hasBingoLine: Bool {
        guard case .bingo = kind, marked.count == 3 else { return false }
        return Self.bingoLines.contains(marked.sorted())
    }

    var spelling: String {
        letters.compactMap { index in
            cards.indices.contains(index) ? cards[index] : nil
        }.joined()
    }

    var answer: [String]? {
        switch kind {
        case .imageGuess:
            guard !revealed.isEmpty, let choice,
                  choice > 0, cards.indices.contains(choice) else {
                return nil
            }
            return [String(choice)]

        case .jigsaw:
            guard isAssembled, selectedPiece == nil else { return nil }
            return order.map { String($0) }

        case .scratchCard:
            guard scratch.canSubmit else { return nil }
            return ["scratch", String(scratch.percentage)]

        case .hiddenObject:
            guard let choice, cards.indices.contains(choice) else { return nil }
            return [String(choice)]

        case .bingo:
            guard hasBingoLine else { return nil }
            return marked.sorted().map { String($0) }

        case .hangman(let length):
            guard letters.count == length,
                  letters.allSatisfy({ cards.indices.contains($0) }) else {
                return nil
            }
            let word = spelling
            guard word.unicodeScalars.count == length else { return nil }
            return [word]
        }
    }

    mutating func reveal(_ index: Int) {
        guard case .imageGuess = kind, (0..<9).contains(index) else { return }
        revealed.insert(index)
    }

    mutating func choose(_ index: Int) {
        guard cards.indices.contains(index) else { return }

        switch kind {
        case .imageGuess:
            guard index > 0, !revealed.isEmpty else { return }
        case .hiddenObject:
            break
        default:
            return
        }

        choice = choice == index ? nil : index
    }

    mutating func tapPiece(at position: Int) {
        guard case .jigsaw = kind,
              order.indices.contains(position),
              !isAssembled else {
            return
        }

        if let first = selectedPiece {
            selectedPiece = nil
            if first != position, order.indices.contains(first) {
                order.swapAt(first, position)
            }
        } else {
            selectedPiece = position
        }
    }

    func searchCard(at slot: Int) -> Int? {
        guard case .hiddenObject = kind,
              let position = Self.searchSlots.firstIndex(of: slot),
              order.indices.contains(position) else {
            return nil
        }
        let index = order[position]
        return cards.indices.contains(index) ? index : nil
    }

    mutating func toggleBingo(_ index: Int) {
        guard case .bingo = kind, cards.indices.contains(index) else { return }

        if marked.contains(index) {
            marked.remove(index)
        } else if marked.count < 3 {
            marked.insert(index)
        }
    }

    mutating func appendLetter(_ index: Int) {
        guard case .hangman(let length) = kind,
              letters.count < length,
              cards.indices.contains(index) else {
            return
        }
        letters.append(index)
    }

    mutating func undoLetter() {
        guard case .hangman = kind, !letters.isEmpty else { return }
        letters.removeLast()
    }
}

@MainActor
struct StudioKitVisual: View {
    let board: StudioKitBoard
    let submit: (([String]) -> Void)?

    var body: some View {
        if let initial = StudioKitVisualGame(board: board) {
            StudioKitVisualSession(initial: initial, submit: submit)
        } else {
            VStack(alignment: .leading, spacing: 8) {
                Label("无法打开这道题", systemImage: "exclamationmark.triangle")
                    .font(.headline)
                Text("题目数据不完整或格式有误，请返回后重新打开题目。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
            .background(
                Color.secondary.opacity(0.10),
                in: RoundedRectangle(cornerRadius: 16)
            )
        }
    }
}

@MainActor
private struct StudioKitVisualSession: View {
    private let initial: StudioKitVisualGame
    private let submit: (([String]) -> Void)?

    @State private var game: StudioKitVisualGame
    @State private var showReference = false
    @State private var showNumbers = false
    @State private var showDescription = false
    @State private var useScratchGrid = false

    init(initial: StudioKitVisualGame, submit: (([String]) -> Void)?) {
        self.initial = initial
        self.submit = submit
        _game = State(initialValue: initial)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            switch game.kind {
            case .imageGuess(let motif):
                imageGuess(motif)

            case .jigsaw(let motif):
                jigsaw(motif)

            case .scratchCard:
                scratchCard

            case .hiddenObject(let target):
                hiddenObject(target: target)

            case .bingo:
                bingo

            case .hangman(let length):
                hangman(length: length)
            }

            Divider()

            if let submit {
                Button {
                    guard let answer = game.answer else { return }
                    submit(answer)
                } label: {
                    Label(submitTitle, systemImage: "checkmark.circle.fill")
                        .frame(maxWidth: .infinity, minHeight: 36)
                }
                .buttonStyle(.cheinPrimary)
                .disabled(game.answer == nil)
            }

            Button {
                game = initial
                showReference = false
                showDescription = false
            } label: {
                Label("重新开始", systemImage: "arrow.counterclockwise")
                    .frame(maxWidth: .infinity, minHeight: 32)
            }
            .buttonStyle(.cheinSecondary)
            .accessibilityHint("清除本次操作，恢复这道题的初始状态")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .studioKitSelection(game.checkpoint == initial.checkpoint ? nil : game.checkpoint) { saved in
            game = initial
            game.restore(saved)
        }
    }

    private var submitTitle: String {
        switch game.kind {
        case .imageGuess: return "确认猜测"
        case .jigsaw: return "提交拼图"
        case .scratchCard: return "提交刮卡进度"
        case .hiddenObject: return "确认找到的物品"
        case .bingo: return "确认观察记录"
        case .hangman: return "提交拼词"
        }
    }

    private func squareGrid<Cell: View>(
        side: Int,
        spacing: CGFloat,
        @ViewBuilder cell: @escaping (Int) -> Cell
    ) -> some View {
        VStack(spacing: spacing) {
            ForEach(0..<side, id: \.self) { row in
                HStack(spacing: spacing) {
                    ForEach(0..<side, id: \.self) { column in
                        cell(row * side + column)
                            .frame(minWidth: 0, maxWidth: .infinity)
                    }
                }
            }
        }
    }

    private func positionName(_ index: Int) -> String {
        let names = [
            "左上方", "正上方", "右上方",
            "左侧", "中央", "右侧",
            "左下方", "正下方", "右下方"
        ]
        guard names.indices.contains(index) else { return "未知位置" }
        return names[index]
    }

    @ViewBuilder
    private func imageGuess(_ motif: StudioKitVisualMotif) -> some View {
        Text("点开遮挡的小格观察图案，再选择你的猜测。")
            .font(.subheadline)

        StudioKitVisualArtwork(motif: motif)
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                squareGrid(side: 3, spacing: 0) { index in
                    if game.revealed.contains(index) {
                        Color.clear
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    } else {
                        Button {
                            game.reveal(index)
                        } label: {
                            Rectangle()
                                .fill(Color(red: 0.15, green: 0.26, blue: 0.34)) // native-ok: fixed scene palette of the game art (city-play port)
                                .overlay {
                                    Rectangle()
                                        .strokeBorder(Color.white.opacity(0.32), lineWidth: 1)
                                }
                                .overlay {
                                    VStack(spacing: 4) {
                                        Image(systemName: "plus.circle")
                                        Text("\(index + 1)")
                                            .font(.caption.bold())
                                    }
                                    .foregroundStyle(.white)
                                    .accessibilityHidden(true)
                                }
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("揭开第 \(index + 1) 格，\(positionName(index))")
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 18))
            .frame(maxWidth: 360)
            .frame(maxWidth: .infinity)

        Text("已揭开 \(game.revealed.count) / 9 格")
            .font(.subheadline.monospacedDigit())
            .foregroundStyle(.secondary)

        if !game.revealed.isEmpty {
            DisclosureGroup(isExpanded: $showDescription) {
                Text(motif.visualDescription)
                    .font(.body)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 6)
            } label: {
                Label("文字观察（替代方式）", systemImage: "text.alignleft")
            }
        }

        VStack(spacing: 8) {
            ForEach(game.order, id: \.self) { index in
                let selected = game.choice == index

                Button {
                    game.choose(index)
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(CheinColor.accent)
                            .accessibilityHidden(true)

                        Text(verbatim: game.cards[index])
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)

                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .studioKitVisualSurface(selected: selected)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
                .disabled(game.revealed.isEmpty)
            }
        }
    }

    @ViewBuilder
    private func jigsaw(_ motif: StudioKitVisualMotif) -> some View {
        Text("点选一块拼图，再点另一块交换位置。再次点选同一块可取消。")
            .font(.subheadline)

        Toggle("对照原图", isOn: $showReference).toggleStyle(.chein)
        Toggle("显示图块编号", isOn: $showNumbers).toggleStyle(.chein)

        if showNumbers {
            Text("编号按原图从左到右、从上到下排列，依次为 1 至 9。")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }

        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                if showReference {
                    StudioKitVisualArtwork(motif: motif)
                        .overlay {
                            if showNumbers {
                                squareGrid(side: 3, spacing: 0) { index in
                                    Rectangle()
                                        .strokeBorder(Color.white.opacity(0.8), lineWidth: 1)
                                        .overlay(alignment: .topLeading) {
                                            pieceNumber(index)
                                        }
                                }
                                .accessibilityHidden(true)
                            }
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("原图。\(motif.visualDescription)")
                        .accessibilityHint("关闭对照原图后继续交换图块")
                } else {
                    squareGrid(side: 3, spacing: 3) { position in
                        let source = game.order[position]
                        let selected = game.selectedPiece == position

                        Button {
                            game.tapPiece(at: position)
                        } label: {
                            StudioKitVisualArtwork(motif: motif, piece: source)
                                .overlay(alignment: .topLeading) {
                                    if showNumbers {
                                        pieceNumber(source)
                                    }
                                }
                                .overlay {
                                    if selected {
                                        Rectangle()
                                            .strokeBorder(.white, lineWidth: 5)
                                            .overlay {
                                                Rectangle()
                                                    .strokeBorder(CheinColor.accent, lineWidth: 3)
                                            }
                                    }
                                }
                                .overlay(alignment: .bottomTrailing) {
                                    if selected {
                                        Image(systemName: "checkmark.circle.fill")
                                            .foregroundStyle(.white, CheinColor.accent)
                                            .padding(5)
                                    }
                                }
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("位置 \(position + 1)，图块 \(source + 1)")
                        .accessibilityAddTraits(selected ? .isSelected : [])
                        .accessibilityHint(pieceHint(selected: selected))
                        .disabled(game.isAssembled)
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .frame(maxWidth: 360)
            .frame(maxWidth: .infinity)

        if game.isAssembled {
            Label("图块已全部归位，可以提交。", systemImage: "checkmark.circle")
                .font(.subheadline.bold())
        } else if showReference {
            Text("关闭原图对照后继续拼图，当前排列会保留。")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        } else if let selected = game.selectedPiece {
            Text("已选位置 \(selected + 1)，请点另一块交换。")
                .font(.subheadline)
        } else {
            Text("选择任意两块交换，直到图案完整。")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private func pieceNumber(_ number: Int) -> some View {
        Text("\(number + 1)")
            .font(.caption.bold().monospacedDigit())
            .foregroundStyle(.white)
            .padding(5)
            .background(Color.black.opacity(0.76), in: RoundedRectangle(cornerRadius: 5))
            .padding(4)
            .accessibilityHidden(true)
    }

    private func pieceHint(selected: Bool) -> String {
        if game.isAssembled {
            return "拼图已完成"
        }
        if selected {
            return "再次点按取消选择"
        }
        if let first = game.selectedPiece {
            return "与位置 \(first + 1) 的图块交换"
        }
        return "选中这块拼图"
    }

    @ViewBuilder
    private var scratchCard: some View {
        Text("在遮罩上拖动手指，擦开至少 60% 的面积。")
            .font(.subheadline)

        Toggle("逐格擦除（替代方式）", isOn: $useScratchGrid).toggleStyle(.chein)

        if useScratchGrid {
            Text("点按各格擦除该区域。每个完整格占总面积的 4%，可以与拖擦交替使用。")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }

        Color(red: 0.99, green: 0.94, blue: 0.79) // native-ok: fixed scene palette of the game art (city-play port)
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                Text(verbatim: game.cards[0])
                    .font(.title3.bold())
                    .multilineTextAlignment(.center)
                    .foregroundStyle(Color(red: 0.12, green: 0.20, blue: 0.23)) // native-ok: fixed scene palette of the game art (city-play port)
                    .minimumScaleFactor(0.45)
                    .padding(22)
                    .accessibilityHidden(true)
            }
            .overlay {
                StudioKitVisualScratchMask(scratch: game.scratch)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            .overlay {
                if useScratchGrid {
                    scratchGrid
                } else {
                    StudioKitVisualRubSurface { start, end in
                        game.scratch.rub(from: start, to: end)
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 18))
            .overlay {
                RoundedRectangle(cornerRadius: 18)
                    .strokeBorder(Color.secondary.opacity(0.4), lineWidth: 1)
                    .allowsHitTesting(false)
            }
            .frame(maxWidth: 360)
            .frame(maxWidth: .infinity)

        ProgressView(value: Double(game.scratch.percentage), total: 100) {
            Text("已擦除 \(game.scratch.percentage)%")
                .font(.subheadline.monospacedDigit())
        }
        .accessibilityLabel("已擦除面积")
        .accessibilityValue("\(game.scratch.percentage)%")

        if game.scratch.canSubmit {
            VStack(alignment: .leading, spacing: 6) {
                Label("已达到提交要求", systemImage: "checkmark.circle")
                    .font(.subheadline.bold())
                Text("暗格文字")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(verbatim: game.cards[0])
                    .font(.body)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(
                CheinColor.accent.opacity(0.09),
                in: RoundedRectangle(cornerRadius: 12)
            )
        } else {
            Text("还需擦除至少 \(60 - game.scratch.percentage)% 的面积。")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private var scratchGrid: some View {
        squareGrid(side: StudioKitVisualScratch.gridSide, spacing: 0) { index in
            let row = index / StudioKitVisualScratch.gridSide
            let column = index % StudioKitVisualScratch.gridSide
            let cleared = game.scratch.isCellCleared(index)
            let percentage = game.scratch.cellPercentage(index)

            Button {
                game.scratch.clearCell(index)
            } label: {
                Rectangle()
                    .fill(Color.clear)
                    .overlay {
                        Rectangle()
                            .strokeBorder(Color.white.opacity(0.8), lineWidth: 1)
                    }
                    .overlay {
                        if !cleared {
                            Image(systemName: "eraser.fill")
                                .font(.body)
                                .foregroundStyle(.white)
                                .padding(5)
                                .background(Color.black.opacity(0.48), in: Circle())
                                .accessibilityHidden(true)
                        }
                    }
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(cleared)
            .accessibilityLabel("第 \(row + 1) 行，第 \(column + 1) 列")
            .accessibilityValue(cleared ? "已擦除" : "已擦除 \(percentage)%")
            .accessibilityHint(cleared ? "" : "擦除这一格剩余的遮罩")
        }
    }

    @ViewBuilder
    private func hiddenObject(target: Int) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("请在场景中找到")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text(verbatim: game.cards[target])
                .font(.title3.bold())
                .fixedSize(horizontal: false, vertical: true)
        }

        Text("观察不同方位，点选一个物品后确认。")
            .font(.subheadline)

        squareGrid(side: 3, spacing: 8) { slot in
            if let index = game.searchCard(at: slot) {
                let selected = game.choice == index

                Button {
                    game.choose(index)
                } label: {
                    VStack(spacing: 7) {
                        Image(systemName: selected ? "checkmark.circle.fill" : "mappin.circle")
                            .font(.title3)
                            .foregroundStyle(CheinColor.accent)
                            .accessibilityHidden(true)

                        Text(verbatim: game.cards[index])
                            .font(.body.weight(.medium))
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity, minHeight: 80)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
                    .studioKitVisualSurface(selected: selected)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(positionName(slot))，\(game.cards[index])")
                .accessibilityAddTraits(selected ? .isSelected : [])
            } else {
                Image(systemName: slot == 4 ? "safari" : "tree.fill")
                    .font(.title2)
                    .foregroundStyle(Color.secondary.opacity(0.65))
                    .frame(maxWidth: .infinity, minHeight: 80)
                    .accessibilityHidden(true)
            }
        }
        .padding(12)
        .background {
            StudioKitVisualSearchBackground()
                .accessibilityHidden(true)
        }
        .clipShape(RoundedRectangle(cornerRadius: 18))

        if let choice = game.choice,
           let slot = (0..<9).first(where: { game.searchCard(at: $0) == choice }) {
            Text("已选\(positionName(slot))的「\(game.cards[choice])」")
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
        } else {
            Text("尚未选择物品")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var bingo: some View {
        Text("点选三个观察词，使它们横向、纵向或斜向连成一条线。")
            .font(.subheadline)

        squareGrid(side: 3, spacing: 8) { index in
            let selected = game.marked.contains(index)

            Button {
                game.toggleBingo(index)
            } label: {
                VStack(spacing: 8) {
                    Image(systemName: selected ? "checkmark.square.fill" : "square")
                        .foregroundStyle(CheinColor.accent)
                        .accessibilityHidden(true)
                    Text(verbatim: game.cards[index])
                        .font(.body.weight(.medium))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 5)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, minHeight: 84)
                .studioKitVisualSurface(selected: selected)
            }
            .buttonStyle(.plain)
            .disabled(!selected && game.marked.count >= 3)
            .accessibilityLabel("第 \(index / 3 + 1) 行，第 \(index % 3 + 1) 列，\(game.cards[index])")
            .accessibilityAddTraits(selected ? .isSelected : [])
            .accessibilityHint(selected ? "取消选择" : "选择这个观察词")
        }

        if game.hasBingoLine {
            Label("三个观察词已连成一线，请确认记录。", systemImage: "checkmark.circle")
                .font(.subheadline.bold())
        } else if game.marked.count == 3 {
            Label("这三格没有连成线。点已选格取消后再选。", systemImage: "exclamationmark.circle")
                .font(.subheadline)
        } else {
            Text("已选 \(game.marked.count) / 3 格")
                .font(.subheadline.monospacedDigit())
        }

        Text("仅记录你选择的观察词，不核实实地观察情况。")
            .font(.footnote)
            .foregroundStyle(.secondary)
    }

    @ViewBuilder
    private func hangman(length: Int) -> some View {
        Text("根据题面依次点字，拼出 \(length) 个字的词。每个字可以重复使用。")
            .font(.subheadline)

        VStack(alignment: .leading, spacing: 10) {
            Text("已拼 \(game.letters.count) / \(length) 字")
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(.secondary)

            Text(verbatim: game.spelling + String(repeating: "＿", count: length - game.letters.count))
                .font(.title.bold())
                .tracking(3)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                .accessibilityLabel(game.letters.isEmpty ? "尚未拼字" : "当前拼词，\(game.spelling)")

            Button {
                game.undoLetter()
            } label: {
                Label("撤销最后一个字", systemImage: "delete.left")
                    .frame(minHeight: 32)
            }
            .buttonStyle(.cheinSecondary)
            .disabled(game.letters.isEmpty)
        }
        .padding(14)
        .background(
            Color.secondary.opacity(0.09),
            in: RoundedRectangle(cornerRadius: 16)
        )

        LazyVGrid(
            columns: [GridItem(.adaptive(minimum: 56), spacing: 8)],
            spacing: 8
        ) {
            ForEach(game.order, id: \.self) { index in
                Button {
                    game.appendLetter(index)
                } label: {
                    Text(verbatim: game.cards[index])
                        .font(.title2.bold())
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .studioKitVisualSurface(selected: false)
                }
                .buttonStyle(.plain)
                .disabled(game.letters.count >= length)
                .accessibilityLabel("添加\(game.cards[index])")
            }
        }

        if game.letters.count == length {
            if game.answer != nil {
                Text("已拼满 \(length) 个字。可以提交，也可以撤销修改。")
                    .font(.subheadline)
            } else {
                Text("所选字符组合后长度不符，请撤销后重新选择。")
                    .font(.subheadline)
            }
        }
    }
}

private extension View {
    func studioKitVisualSurface(selected: Bool) -> some View {
        self
            .background(
                selected ? CheinColor.accent.opacity(0.15) : Color.secondary.opacity(0.09),
                in: RoundedRectangle(cornerRadius: 12)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(
                        selected ? CheinColor.accent : Color.secondary.opacity(0.32),
                        lineWidth: selected ? 2 : 1
                    )
                    .allowsHitTesting(false)
            }
            .contentShape(Rectangle())
    }
}

private struct StudioKitVisualArtwork: View {
    let motif: StudioKitVisualMotif
    var piece: Int? = nil

    var body: some View {
        Canvas { context, size in
            guard size.width > 0, size.height > 0,
                  size.width.isFinite, size.height.isFinite else {
                return
            }

            let unit: CGFloat = piece == nil ? 300 : 100
            context.scaleBy(x: size.width / unit, y: size.height / unit)

            if let piece {
                guard (0..<9).contains(piece) else { return }
                context.translateBy(
                    x: -CGFloat(piece % 3) * 100,
                    y: -CGFloat(piece / 3) * 100
                )
            }

            let bounds = CGRect(x: 0, y: 0, width: 300, height: 300)

            context.fill(
                Path(bounds),
                with: .linearGradient(
                    Gradient(colors: [
                        Color(red: 0.08, green: 0.24, blue: 0.35), // native-ok: fixed scene palette of the game art (city-play port)
                        Color(red: 0.12, green: 0.48, blue: 0.50), // native-ok: fixed scene palette of the game art (city-play port)
                        Color(red: 0.46, green: 0.70, blue: 0.63) // native-ok: fixed scene palette of the game art (city-play port)
                    ]),
                    startPoint: .zero,
                    endPoint: CGPoint(x: 300, y: 300)
                )
            )

            // 曲线贯穿多个切片，让没有主体轮廓的边角也能辨认方向。
            for row in 0..<6 {
                let y = CGFloat(row) * 59 - 6
                var ribbon = Path()
                ribbon.move(to: CGPoint(x: -12, y: y + 32))
                ribbon.addCurve(
                    to: CGPoint(x: 312, y: y - 9),
                    control1: CGPoint(x: 82, y: y - 57),
                    control2: CGPoint(x: 174, y: y + 79)
                )

                context.stroke(
                    ribbon,
                    with: .color(.white.opacity(row.isMultiple(of: 2) ? 0.20 : 0.12)),
                    lineWidth: row.isMultiple(of: 2) ? 3 : 8
                )
            }

            let dots: [(CGFloat, CGFloat, CGFloat)] = [
                (25, 28, 5), (71, 61, 2.5), (166, 21, 4),
                (252, 42, 8), (283, 81, 3), (31, 135, 7),
                (275, 157, 4), (47, 249, 9), (79, 277, 3),
                (149, 263, 5), (213, 283, 3), (265, 235, 7)
            ]

            for (x, y, radius) in dots {
                let rect = CGRect(
                    x: x - radius,
                    y: y - radius,
                    width: radius * 2,
                    height: radius * 2
                )
                context.fill(
                    Path(ellipseIn: rect),
                    with: .color(Color.white.opacity(0.43))
                )
            }

            let halo = Path(ellipseIn: CGRect(x: 43, y: 43, width: 214, height: 214))
            context.fill(halo, with: .color(Color.black.opacity(0.12)))
            context.stroke(halo, with: .color(Color.white.opacity(0.32)), lineWidth: 2)

            var symbol = context.resolve(
                Image(systemName: motif.symbol).renderingMode(.template)
            )
            let sourceSize = symbol.size
            guard sourceSize.width > 0, sourceSize.height > 0 else { return }

            let scale = min(174 / sourceSize.width, 174 / sourceSize.height)
            let symbolWidth = sourceSize.width * scale
            let symbolHeight = sourceSize.height * scale
            let rect = CGRect(
                x: (300 - symbolWidth) / 2,
                y: (300 - symbolHeight) / 2,
                width: symbolWidth,
                height: symbolHeight
            )

            symbol.shading = .color(Color.black.opacity(0.22))
            context.draw(symbol, in: rect.offsetBy(dx: 2, dy: 5))

            symbol.shading = .color(Color(red: 1, green: 0.91, blue: 0.62)) // native-ok: fixed scene palette of the game art (city-play port)
            context.draw(symbol, in: rect)
        }
        .clipped()
        .accessibilityHidden(true)
    }
}

private struct StudioKitVisualSearchBackground: View {
    var body: some View {
        Canvas { context, size in
            guard size.width > 0, size.height > 0 else { return }

            let bounds = CGRect(origin: .zero, size: size)
            context.fill(
                Path(bounds),
                with: .linearGradient(
                    Gradient(colors: [
                        Color.teal.opacity(0.18),
                        Color.green.opacity(0.12),
                        Color.orange.opacity(0.16)
                    ]),
                    startPoint: .zero,
                    endPoint: CGPoint(x: size.width, y: size.height)
                )
            )

            func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                CGPoint(x: x * size.width, y: y * size.height)
            }

            var river = Path()
            river.move(to: point(-0.05, 0.74))
            river.addCurve(
                to: point(1.05, 0.22),
                control1: point(0.24, 0.17),
                control2: point(0.77, 0.87)
            )

            context.stroke(
                river,
                with: .color(Color.cyan.opacity(0.22)),
                style: StrokeStyle(lineWidth: 22, lineCap: .round)
            )

            var trail = Path()
            trail.move(to: point(0.08, 0.06))
            trail.addCurve(
                to: point(0.87, 0.93),
                control1: point(0.98, 0.12),
                control2: point(0.04, 0.83)
            )

            context.stroke(
                trail,
                with: .color(Color.secondary.opacity(0.42)),
                style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: [5, 7])
            )
        }
    }
}

private struct StudioKitVisualScratchMask: View {
    let scratch: StudioKitVisualScratch

    var body: some View {
        Canvas { context, size in
            let path = scratch.coveredPath(in: size)
            context.fill(
                path,
                with: .linearGradient(
                    Gradient(colors: [
                        Color(red: 0.28, green: 0.37, blue: 0.44), // native-ok: fixed scene palette of the game art (city-play port)
                        Color(red: 0.55, green: 0.64, blue: 0.69), // native-ok: fixed scene palette of the game art (city-play port)
                        Color(red: 0.29, green: 0.40, blue: 0.48) // native-ok: fixed scene palette of the game art (city-play port)
                    ]),
                    startPoint: .zero,
                    endPoint: CGPoint(x: size.width, y: size.height)
                ),
                style: FillStyle(antialiased: false)
            )
        }
    }
}

@MainActor
private struct StudioKitVisualRubSurface: View {
    let rub: (CGPoint, CGPoint) -> Void

    @Environment(\.isEnabled) private var isEnabled
    @GestureState private var dragging = false
    @State private var previousPoint: CGPoint? = nil

    var body: some View {
        GeometryReader { proxy in // native-ok: game canvas sized to its frame (city-play port)
            Color.clear
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0, coordinateSpace: .local)
                        .updating($dragging) { _, state, _ in
                            state = true
                        }
                        .onChanged { value in
                            apply(value.location, size: proxy.size)
                        }
                        .onEnded { value in
                            apply(value.location, size: proxy.size)
                            previousPoint = nil
                        }
                )
                .onChange(of: dragging) { _, active in
                    if !active {
                        previousPoint = nil
                    }
                }
                .onChange(of: isEnabled) { _, enabled in
                    if !enabled {
                        previousPoint = nil
                    }
                }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("拖擦区域")
        .accessibilityHint("可开启上方的逐格擦除，使用按钮完成相同操作")
    }

    private func apply(_ location: CGPoint, size: CGSize) {
        guard isEnabled,
              size.width.isFinite, size.height.isFinite,
              size.width > 0, size.height > 0,
              location.x.isFinite, location.y.isFinite,
              location.x >= 0, location.x <= size.width,
              location.y >= 0, location.y <= size.height else {
            previousPoint = nil
            return
        }

        let point = CGPoint(
            x: location.x / size.width,
            y: location.y / size.height
        )
        rub(previousPoint ?? point, point)
        previousPoint = point
    }
}
