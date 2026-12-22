import Foundation
import SwiftUI
import CheinDesign

struct StudioKitReasoningRound: Equatable {
    enum Kind: String, CaseIterable {
        case sort
        case silentOrder
        case match
        case classify
        case compare
        case pricePair
        case barter
    }

    enum Bin: Int, CaseIterable, Codable {
        case a = 0
        case b = 1

        var title: String {
            switch self {
            case .a: return "甲"
            case .b: return "乙"
            }
        }
    }

    enum Action {
        case select(Int)
        case moveUp(Int)
        case moveDown(Int)
        case assign(Int, Bin)
        case undo
        case reset
        case review
        case edit
    }

    enum Review: Equatable {
        case sentence(String)
        case comparison(String, String)
        case exchange(String, String)
    }

    struct Selection: Equatable, Codable {
        var items: [Int] = []
        var pairs: [Int: Int] = [:]
        var bins: [Int: Bin] = [:]
        var owned: Int?
        var wanted: Int?
    }

    let board: StudioKitBoard
    let kind: Kind

    private(set) var selection = Selection()
    private(set) var pendingLeft: Int?
    private(set) var review: Review?

    private var history: [Selection] = []
    private static let historyLimit = 64

    init?(board: StudioKitBoard) {
        guard let kind = Kind(rawValue: board.kind),
              (2...8).contains(board.cards.count),
              board.cards.allSatisfy({
                  !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                      && $0.rangeOfCharacter(from: .newlines) == nil
              })
        else {
            return nil
        }

        switch kind {
        case .match, .barter:
            guard board.cards.count >= 4,
                  board.cards.count.isMultiple(of: 2)
            else {
                return nil
            }
        default:
            break
        }

        self.board = board
        self.kind = kind
    }

    var checkpoint: StudioKitSelection? {
        selection == Selection() && pendingLeft == nil ? nil : .reasoning(selection, pendingLeft)
    }

    /// Rebuild only legal editing actions. A review screen must always be confirmed again.
    init?(board: StudioKitBoard, restoring saved: StudioKitSelection) {
        self.init(board: board)
        guard case .reasoning(let value, let pending) = saved,
              value.items.count <= cards.count, value.pairs.count <= half, value.bins.count <= cards.count
        else { return nil }
        switch kind {
        case .sort, .silentOrder, .compare, .pricePair:
            for index in value.items { apply(.select(index)) }
        case .match:
            for left in value.pairs.keys.sorted() {
                if let right = value.pairs[left] { apply(.select(left)); apply(.select(right)) }
            }
            if let pending { apply(.select(pending)) }
        case .classify:
            for (i, bin) in value.bins.sorted(by: { $0.key < $1.key }) { apply(.assign(i, bin)) }
        case .barter:
            if let i = value.owned { apply(.select(i)) }
            if let i = value.wanted { apply(.select(i)) }
        }
        guard checkpoint == saved else { return nil }
    }

    var cards: [String] {
        board.cards
    }

    var half: Int {
        cards.count / 2
    }

    var leftIndices: Range<Int> {
        0..<half
    }

    var rightIndices: Range<Int> {
        half..<cards.count
    }

    var remaining: [Int] {
        cards.indices.filter { !selection.items.contains($0) }
    }

    var unmatchedLeft: [Int] {
        leftIndices.filter { selection.pairs[$0] == nil }
    }

    var unmatchedRight: [Int] {
        rightIndices.filter { !selection.pairs.values.contains($0) }
    }

    var canUndo: Bool {
        review == nil && (pendingLeft != nil || !history.isEmpty)
    }

    var canReset: Bool {
        selection != Selection() || pendingLeft != nil || review != nil
    }

    var requiresReview: Bool {
        switch kind {
        case .silentOrder, .compare, .barter:
            return true
        default:
            return false
        }
    }

    var canReview: Bool {
        requiresReview && review == nil && encodedValues != nil
    }

    var submission: [String]? {
        guard !requiresReview || review != nil,
              let values = encodedValues
        else {
            return nil
        }
        return values.map { String($0) }
    }

    func count(in bin: Bin) -> Int {
        selection.bins.values.filter { $0 == bin }.count
    }

    func canSelect(_ index: Int) -> Bool {
        guard review == nil, cards.indices.contains(index) else {
            return false
        }

        switch kind {
        case .sort, .silentOrder:
            return !selection.items.contains(index)

        case .match:
            if leftIndices.contains(index) {
                return selection.pairs[index] == nil
            }
            return pendingLeft != nil
                && !selection.pairs.values.contains(index)

        case .classify:
            return false

        case .compare, .pricePair:
            return selection.items.contains(index)
                || selection.items.count < 2

        case .barter:
            return true
        }
    }

    mutating func apply(_ action: Action) {
        switch action {
        case .reset:
            selection = Selection()
            pendingLeft = nil
            review = nil
            history.removeAll(keepingCapacity: true)
            return

        case .edit:
            review = nil
            return

        default:
            break
        }

        guard review == nil else { return }

        let previous = selection

        switch action {
        case .select(let index):
            guard canSelect(index) else { return }

            switch kind {
            case .sort, .silentOrder:
                selection.items.append(index)

            case .match:
                if leftIndices.contains(index) {
                    pendingLeft = pendingLeft == index ? nil : index
                } else if let left = pendingLeft,
                          leftIndices.contains(left),
                          selection.pairs[left] == nil {
                    selection.pairs[left] = index
                    pendingLeft = nil
                }

            case .classify:
                return

            case .compare, .pricePair:
                if let position = selection.items.firstIndex(of: index) {
                    selection.items.remove(at: position)
                } else {
                    selection.items.append(index)
                }

            case .barter:
                if leftIndices.contains(index) {
                    selection.owned = selection.owned == index ? nil : index
                } else {
                    selection.wanted = selection.wanted == index ? nil : index
                }
            }

        case .moveUp(let index):
            guard kind == .sort,
                  let position = selection.items.firstIndex(of: index),
                  position > 0
            else {
                return
            }
            selection.items.swapAt(position, position - 1)

        case .moveDown(let index):
            guard kind == .sort,
                  let position = selection.items.firstIndex(of: index),
                  position + 1 < selection.items.count
            else {
                return
            }
            selection.items.swapAt(position, position + 1)

        case .assign(let index, let bin):
            guard kind == .classify, cards.indices.contains(index) else {
                return
            }
            selection.bins[index] = bin

        case .undo:
            if pendingLeft != nil {
                pendingLeft = nil
            } else if let previousSelection = history.popLast() {
                selection = previousSelection
            }
            return

        case .review:
            guard canReview, let values = encodedValues else { return }

            switch kind {
            case .silentOrder:
                review = .sentence(
                    values.map { cards[$0] }.joined(separator: " ")
                )

            case .compare:
                guard let first = selection.items.first,
                      let second = selection.items.last
                else {
                    return
                }
                review = .comparison(cards[first], cards[second])

            case .barter:
                guard let owned = selection.owned,
                      let wanted = selection.wanted
                else {
                    return
                }
                review = .exchange(cards[owned], cards[wanted])

            default:
                return
            }
            return

        case .reset, .edit:
            return
        }

        if selection != previous {
            if history.count >= Self.historyLimit {
                history.removeFirst()
            }
            history.append(previous)
        }
    }

    private var encodedValues: [Int]? {
        switch kind {
        case .sort, .silentOrder:
            guard selection.items.count == cards.count,
                  Set(selection.items) == Set(cards.indices)
            else {
                return nil
            }
            return selection.items

        case .match:
            guard pendingLeft == nil,
                  selection.pairs.count == half,
                  Set(selection.pairs.keys) == Set(leftIndices),
                  Set(selection.pairs.values) == Set(rightIndices)
            else {
                return nil
            }
            return leftIndices.compactMap { selection.pairs[$0] }

        case .classify:
            guard selection.bins.count == cards.count,
                  Set(selection.bins.keys) == Set(cards.indices),
                  selection.bins.values.contains(.a),
                  selection.bins.values.contains(.b)
            else {
                return nil
            }
            return cards.indices.compactMap {
                selection.bins[$0]?.rawValue
            }

        case .compare, .pricePair:
            guard selection.items.count == 2,
                  Set(selection.items).count == 2,
                  selection.items.allSatisfy({ cards.indices.contains($0) })
            else {
                return nil
            }
            return selection.items.sorted()

        case .barter:
            guard let owned = selection.owned,
                  let wanted = selection.wanted,
                  leftIndices.contains(owned),
                  rightIndices.contains(wanted)
            else {
                return nil
            }
            return [owned, wanted]
        }
    }
}

@MainActor
struct StudioKitReasoning: View {
    let board: StudioKitBoard
    let submit: ([String]) -> Void

    @State private var storedRound: StudioKitReasoningRound? = nil
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private typealias Round = StudioKitReasoningRound

    private var currentRound: Round? {
        if let storedRound, storedRound.board == board {
            return storedRound
        }
        return Round(board: board)
    }

    private var columns: AnyLayout {
        if dynamicTypeSize.isAccessibilitySize {
            return AnyLayout(
                VStackLayout(alignment: .leading, spacing: 16)
            )
        }
        return AnyLayout(
            HStackLayout(alignment: .top, spacing: 12)
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let round = currentRound {
                if let review = round.review {
                    reviewContent(review)
                    reviewControls(round)
                } else {
                    editor(round)
                    editingControls(round)
                }
            } else {
                Label(
                    "题卡数据异常，无法作答。请返回后重试。",
                    systemImage: "exclamationmark.triangle"
                )
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .studioKitSelection(currentRound?.checkpoint) { saved in
            if storedRound == nil { storedRound = Round(board: board, restoring: saved) }
        }
    }

    private func send(_ action: Round.Action) {
        guard var round = currentRound else { return }
        round.apply(action)
        storedRound = round
    }

    private func confirm() {
        guard let values = currentRound?.submission else { return }
        submit(values)
    }

    @ViewBuilder
    private func editor(_ round: Round) -> some View {
        switch round.kind {
        case .sort:
            sortingEditor(round)
        case .silentOrder:
            silentEditor(round)
        case .match:
            matchingEditor(round)
        case .classify:
            classificationEditor(round)
        case .compare:
            comparisonEditor(round)
        case .pricePair:
            pricePairEditor(round)
        case .barter:
            barterEditor(round)
        }
    }

    // MARK: - 排序

    private func sortingEditor(_ round: Round) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle(
                "已排列 \(round.selection.items.count)/\(round.cards.count)"
            )

            if round.selection.items.isEmpty {
                guidance("依次点选下方卡片，组成你认为合适的顺序。")
            } else {
                ForEach(round.selection.items.indices, id: \.self) { position in
                    let index = round.selection.items[position]

                    HStack(alignment: .center, spacing: 8) {
                        Text("\(position + 1)")
                            .font(.headline.monospacedDigit())
                            .foregroundStyle(.secondary)
                            .frame(minWidth: 24)

                        Text(verbatim: round.cards[index])
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)

                        HStack(spacing: 0) {
                            iconButton(
                                "上移\(round.cards[index])",
                                symbol: "arrow.up"
                            ) {
                                send(.moveUp(index))
                            }
                            .disabled(position == 0)

                            iconButton(
                                "下移\(round.cards[index])",
                                symbol: "arrow.down"
                            ) {
                                send(.moveDown(index))
                            }
                            .disabled(position + 1 == round.selection.items.count)
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(
                        Color.secondary.opacity(0.08),
                        in: RoundedRectangle(cornerRadius: 12)
                    )
                }
            }

            if !round.remaining.isEmpty {
                Divider()
                sectionTitle("待排列")
                ForEach(round.remaining, id: \.self) { index in
                    cardButton(
                        round,
                        index: index,
                        symbol: "plus.circle",
                        hint: "添加到当前顺序的末尾"
                    )
                }
            }
        }
    }

    // MARK: - 静默拼句

    private func silentEditor(_ round: Round) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                ForEach(round.cards.indices, id: \.self) { position in
                    let filled = position < round.selection.items.count
                    let next = position == round.selection.items.count

                    HStack(spacing: 10) {
                        Image(
                            systemName: filled
                                ? "checkmark.circle.fill"
                                : next ? "arrow.right.circle" : "circle.dashed"
                        )
                        .foregroundStyle(
                            filled || next ? CheinColor.accent : Color.secondary
                        )
                        .accessibilityHidden(true)

                        if filled {
                            let index = round.selection.items[position]
                            Text(verbatim: round.cards[index])
                                .fixedSize(horizontal: false, vertical: true)
                        } else {
                            Image(systemName: "ellipsis")
                                .foregroundStyle(.secondary)
                                .accessibilityHidden(true)
                        }

                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 12)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .background(
                        next
                            ? CheinColor.accent.opacity(0.10)
                            : Color.secondary.opacity(0.07),
                        in: RoundedRectangle(cornerRadius: 10)
                    )
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(
                        Text(verbatim: silentSlotLabel(round, position: position))
                    )
                }
            }

            if !round.remaining.isEmpty {
                Divider()

                ForEach(round.remaining, id: \.self) { index in
                    cardButton(
                        round,
                        index: index,
                        symbol: "arrow.up.to.line",
                        hint: "放入下一个空槽"
                    )
                }
            }
        }
    }

    private func silentSlotLabel(_ round: Round, position: Int) -> String {
        if round.selection.items.indices.contains(position) {
            let index = round.selection.items[position]
            return "第\(position + 1)槽，\(round.cards[index])"
        }
        if position == round.selection.items.count {
            return "第\(position + 1)槽，等待放入"
        }
        return "第\(position + 1)槽，空"
    }

    // MARK: - 配对

    private func matchingEditor(_ round: Round) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("已配对 \(round.selection.pairs.count)/\(round.half)")

            if !round.unmatchedLeft.isEmpty {
                if let pending = round.pendingLeft {
                    guidance("已选「\(round.cards[pending])」，请选择右列对应项。")
                } else {
                    guidance("先选左列的一项，再选右列的一项。")
                }

                columns {
                    VStack(alignment: .leading, spacing: 8) {
                        sectionTitle("左列")
                        ForEach(round.unmatchedLeft, id: \.self) { index in
                            let selected = round.pendingLeft == index
                            cardButton(
                                round,
                                index: index,
                                symbol: selected
                                    ? "checkmark.circle.fill"
                                    : "circle",
                                selected: selected,
                                hint: selected ? "取消当前选择" : "选择左列卡片"
                            )
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    VStack(alignment: .leading, spacing: 8) {
                        sectionTitle("右列")
                        ForEach(round.unmatchedRight, id: \.self) { index in
                            cardButton(
                                round,
                                index: index,
                                symbol: "link",
                                hint: "与已选的左列卡片配对"
                            )
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }

            if !round.selection.pairs.isEmpty {
                Divider()
                sectionTitle("已组成的配对")

                ForEach(round.leftIndices, id: \.self) { left in
                    if let right = round.selection.pairs[left] {
                        HStack(alignment: .center, spacing: 10) {
                            Text(verbatim: round.cards[left])
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(
                                    minWidth: 0,
                                    maxWidth: .infinity,
                                    alignment: .leading
                                )

                            Image(systemName: "link")
                                .foregroundStyle(.secondary)
                                .accessibilityHidden(true)

                            Text(verbatim: round.cards[right])
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(
                                    minWidth: 0,
                                    maxWidth: .infinity,
                                    alignment: .leading
                                )
                        }
                        .padding(12)
                        .background(
                            Color.secondary.opacity(0.08),
                            in: RoundedRectangle(cornerRadius: 12)
                        )
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(
                            Text(
                                verbatim: "\(round.cards[left])，配对，\(round.cards[right])"
                            )
                        )
                    }
                }
            }
        }
    }

    // MARK: - 分类

    private func classificationEditor(_ round: Round) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("甲箱 \(round.count(in: .a)) · 乙箱 \(round.count(in: .b))")

            let unassigned = round.cards.count - round.selection.bins.count

            if unassigned > 0 {
                guidance("还有 \(unassigned) 张卡片待分类。每张卡片都可以重新选择箱子。")
            } else if round.count(in: .a) == 0 || round.count(in: .b) == 0 {
                guidance("两个箱子都需要至少一张卡片，请调整分类。")
            } else {
                guidance("全部卡片已分类，可以继续调整。")
            }

            ForEach(round.cards.indices, id: \.self) { index in
                VStack(alignment: .leading, spacing: 10) {
                    Text(verbatim: round.cards[index])
                        .font(.body.weight(.medium))
                        .fixedSize(horizontal: false, vertical: true)

                    HStack(spacing: 10) {
                        ForEach(Round.Bin.allCases, id: \.rawValue) { bin in
                            let selected = round.selection.bins[index] == bin

                            Button {
                                send(.assign(index, bin))
                            } label: {
                                HStack(spacing: 6) {
                                    Image(
                                        systemName: selected
                                            ? "checkmark.circle.fill"
                                            : "circle"
                                    )
                                    .accessibilityHidden(true)

                                    Text(verbatim: "\(bin.title)箱")
                                }
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .background(
                                    selected
                                        ? CheinColor.accent.opacity(0.15)
                                        : Color.secondary.opacity(0.08),
                                    in: RoundedRectangle(cornerRadius: 10)
                                )
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(
                                Text(
                                    verbatim: "\(round.cards[index])，分至\(bin.title)箱"
                                )
                            )
                            .accessibilityAddTraits(
                                selected ? .isSelected : []
                            )
                        }
                    }
                }
                .padding(12)
                .background(
                    Color.secondary.opacity(0.06),
                    in: RoundedRectangle(cornerRadius: 14)
                )
            }
        }
    }

    // MARK: - 对照

    private func comparisonEditor(_ round: Round) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("选择对照项 \(round.selection.items.count)/2")

            if round.selection.items.count == 2 {
                guidance("可以取消已选项重新选择，或进入放大对照。")
            } else {
                guidance("请选择两项不同的内容进行对照。")
            }

            ForEach(round.cards.indices, id: \.self) { index in
                let selected = round.selection.items.contains(index)

                cardButton(
                    round,
                    index: index,
                    symbol: selected ? "checkmark.square.fill" : "square",
                    selected: selected,
                    hint: selected ? "取消选择" : "加入对照"
                )
            }
        }
    }

    // MARK: - 物件搭配

    private func pricePairEditor(_ round: Round) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("我的搭配 \(round.selection.items.count)/2")
            guidance("按题面条件搭配两件虚拟物件。点按已加入的物件可以取下。")

            VStack(spacing: 8) {
                ForEach(0..<2, id: \.self) { position in
                    if position == 1 {
                        Image(systemName: "plus")
                            .font(.headline)
                            .foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                    }

                    if round.selection.items.indices.contains(position) {
                        let index = round.selection.items[position]
                        cardButton(
                            round,
                            index: index,
                            symbol: "minus.circle.fill",
                            selected: true,
                            hint: "从搭配中取下"
                        )
                    } else {
                        Label("待加入物件", systemImage: "square.dashed")
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, minHeight: 48)
                            .background(
                                Color.secondary.opacity(0.06),
                                in: RoundedRectangle(cornerRadius: 12)
                            )
                    }
                }
            }
            .padding(12)
            .background(
                CheinColor.accent.opacity(0.06),
                in: RoundedRectangle(cornerRadius: 16)
            )

            if !round.remaining.isEmpty {
                Divider()
                sectionTitle("可选物件")

                ForEach(round.remaining, id: \.self) { index in
                    cardButton(
                        round,
                        index: index,
                        symbol: "plus.circle",
                        hint: "加入搭配"
                    )
                }
            }
        }
    }

    // MARK: - 物物交换

    private func barterEditor(_ round: Round) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            guidance("从持有和可换物件中各选一件。这里只进行虚构物件交换。")

            columns {
                VStack(alignment: .leading, spacing: 8) {
                    sectionTitle("持有物件")

                    ForEach(round.leftIndices, id: \.self) { index in
                        let selected = round.selection.owned == index

                        cardButton(
                            round,
                            index: index,
                            symbol: selected
                                ? "checkmark.circle.fill"
                                : "circle",
                            selected: selected,
                            hint: selected ? "取消换出" : "选择要换出的物件"
                        )
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                VStack(alignment: .leading, spacing: 8) {
                    sectionTitle("可换物件")

                    ForEach(round.rightIndices, id: \.self) { index in
                        let selected = round.selection.wanted == index

                        cardButton(
                            round,
                            index: index,
                            symbol: selected
                                ? "checkmark.circle.fill"
                                : "circle",
                            selected: selected,
                            hint: selected ? "取消换取" : "选择要换取的物件"
                        )
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            if round.selection.owned == nil && round.selection.wanted == nil {
                guidance("请选择换出物件和换取物件。")
            } else if round.selection.owned == nil {
                guidance("还需要选择一件持有物件。")
            } else if round.selection.wanted == nil {
                guidance("还需要选择一件可换物件。")
            }
        }
    }

    // MARK: - 确认界面

    @ViewBuilder
    private func reviewContent(_ review: Round.Review) -> some View {
        switch review {
        case .sentence(let sentence):
            Text(verbatim: sentence)
                .font(.title2.weight(.medium))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
                .padding(20)
                .background(
                    Color.secondary.opacity(0.08),
                    in: RoundedRectangle(cornerRadius: 16)
                )

        case .comparison(let first, let second):
            VStack(alignment: .leading, spacing: 12) {
                sectionTitle("放大对照")

                columns {
                    reviewPanel(title: "第一项", content: first)
                    reviewPanel(title: "第二项", content: second)
                }

                guidance("核对两项内容后确认，或返回修改选择。")
            }

        case .exchange(let owned, let wanted):
            VStack(alignment: .leading, spacing: 12) {
                sectionTitle("确认交换")

                columns {
                    reviewPanel(title: "交换前持有", content: owned)
                    reviewPanel(title: "交换后持有", content: wanted)
                }

                Label(
                    "其余持有物件保持不变。本次交换仅用于本题。",
                    systemImage: "arrow.left.arrow.right"
                )
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func reviewPanel(title: String, content: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(verbatim: title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)

            Text(verbatim: content)
                .font(.title2.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14)
        .frame(minWidth: 0, maxWidth: .infinity, alignment: .topLeading)
        .background(
            CheinColor.accent.opacity(0.08),
            in: RoundedRectangle(cornerRadius: 14)
        )
        .accessibilityElement(children: .combine)
    }

    // MARK: - 操作区

    private func editingControls(_ round: Round) -> some View {
        let silent = round.kind == .silentOrder

        return VStack(spacing: 12) {
            Divider()

            HStack(spacing: 12) {
                commandButton(
                    "撤销",
                    symbol: "arrow.uturn.backward",
                    silent: silent
                ) {
                    send(.undo)
                }
                .buttonStyle(.cheinSecondary)
                .disabled(!round.canUndo)

                commandButton(
                    "重新开始",
                    symbol: "arrow.counterclockwise",
                    silent: silent
                ) {
                    send(.reset)
                }
                .buttonStyle(.cheinSecondary)
                .disabled(!round.canReset)
            }

            if round.requiresReview {
                commandButton(
                    reviewTitle(for: round.kind),
                    symbol: round.kind == .compare
                        ? "magnifyingglass"
                        : "arrow.right.circle",
                    silent: silent
                ) {
                    send(.review)
                }
                .buttonStyle(.cheinPrimary)
                .disabled(!round.canReview)
            } else {
                commandButton(
                    submissionTitle(for: round.kind),
                    symbol: "checkmark.circle",
                    silent: false
                ) {
                    confirm()
                }
                .buttonStyle(.cheinPrimary)
                .disabled(round.submission == nil)
            }
        }
    }

    private func reviewControls(_ round: Round) -> some View {
        let silent = round.kind == .silentOrder

        return VStack(spacing: 12) {
            Divider()

            commandButton(
                submissionTitle(for: round.kind),
                symbol: "checkmark.circle.fill",
                silent: silent
            ) {
                confirm()
            }
            .buttonStyle(.cheinPrimary)
            .disabled(round.submission == nil)

            commandButton(
                "返回修改",
                symbol: "arrow.left", // native-ok: "返回修改" command inside the puzzle, not navigation back (city-play port)
                silent: silent
            ) {
                send(.edit)
            }
            .buttonStyle(.cheinSecondary)
        }
    }

    private func reviewTitle(for kind: Round.Kind) -> String {
        switch kind {
        case .silentOrder: return "查看拼句"
        case .compare: return "放大对照"
        case .barter: return "查看交换前后"
        default: return "查看选择"
        }
    }

    private func submissionTitle(for kind: Round.Kind) -> String {
        switch kind {
        case .sort: return "确认排序"
        case .silentOrder: return "确认拼句"
        case .match: return "确认配对"
        case .classify: return "确认分类"
        case .compare: return "确认对照"
        case .pricePair: return "确认搭配"
        case .barter: return "确认交换"
        }
    }

    // MARK: - 共用控件

    private func sectionTitle(_ title: String) -> some View {
        Text(verbatim: title)
            .font(.headline)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }

    private func guidance(_ text: String) -> some View {
        Text(verbatim: text)
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func cardButton(
        _ round: Round,
        index: Int,
        symbol: String,
        selected: Bool = false,
        hint: String
    ) -> some View {
        let enabled = round.canSelect(index)

        return Button {
            send(.select(index))
        } label: {
            HStack(alignment: .center, spacing: 10) {
                Image(systemName: symbol)
                    .foregroundStyle(
                        selected ? CheinColor.accent : Color.secondary
                    )
                    .accessibilityHidden(true)

                Text(verbatim: round.cards[index])
                    .font(.body)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(
                        minWidth: 0,
                        maxWidth: .infinity,
                        alignment: .leading
                    )
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
            .background(
                selected
                    ? CheinColor.accent.opacity(0.12)
                    : Color.secondary.opacity(0.08),
                in: RoundedRectangle(cornerRadius: 12)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(
                        selected ? CheinColor.accent : Color.clear,
                        lineWidth: 2
                    )
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.55)
        .accessibilityLabel(Text(verbatim: round.cards[index]))
        .accessibilityHint(Text(verbatim: hint))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func iconButton(
        _ title: String,
        symbol: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.body.weight(.semibold))
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(Text(verbatim: title))
    }

    private func commandButton(
        _ title: String,
        symbol: String,
        silent: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: symbol)
                    .accessibilityHidden(true)

                if !silent {
                    Text(verbatim: title)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .font(.body.weight(.semibold))
            .frame(maxWidth: .infinity, minHeight: 44)
            .contentShape(Rectangle())
        }
        .accessibilityLabel(Text(verbatim: title))
    }
}
