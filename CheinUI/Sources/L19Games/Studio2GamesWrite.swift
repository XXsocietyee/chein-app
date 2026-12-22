#if canImport(UIKit)
import CheinDesign
import SwiftUI
import UIKit

// studio2-games · 写内容 / 试一下. One form for all 42 games, built from the game's rows (Studio2GamesCatalog).
// The check mark validates; when the form is right the game goes back to the chapter.

struct Studio2GamesWritePage: View {
    let gameID: String
    let done: (Studio2GamesPick) -> Void
    @EnvironmentObject private var model: Studio2GamesModel
    @Environment(\.cheinLang) private var lang
    @State private var failTick = 0
    @State private var solvedTick = 0
    @State private var picked: Set<Int> = []
    @State private var missed: Set<Int> = []
    @State private var guess = ""
    @State private var guessResult: Bool?
    /// 试一下 for branch / profile: the result of the tapped choice.
    @State private var outcomeShown: String?
    /// 试一下 for barter: the tapped row on each side.
    @State private var barterTry = [-1, -1]

    private var game: Studio2GamesGame { Studio2GamesCatalog.game(gameID) ?? Studio2GamesCatalog.all[0] }
    private var content: Studio2GamesContent { model.content(gameID) }
    private var trying: Bool { model.mode == .tryIt }

    var body: some View {
        List {
            Section {
                EmptyView()
            } header: {
                Text(lead)
                    .font(.chein(.subhead))
                    .foregroundStyle(.secondary)
                    .textCase(nil)
                    .accessibilityAddTraits(.updatesFrequently)
            }
            if trying { tryRows } else { writeRows }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
        .environment(\.editMode, .constant(reorderable ? .active : .inactive))
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle(game.name.text(lang))
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .principal) {
                CheinSegmentedChoice(
                    s2g("模式", "Mode").text(lang),
                    selection: $model.mode,
                    options: [(Studio2GamesMode.write, s2g("写内容", "Write").text(lang)), (Studio2GamesMode.tryIt, s2g("试一下", "Try").text(lang))]
                )
                .fixedSize()
            }
            ToolbarItem(placement: .confirmationAction) {
                Button(action: finish) {
                    Image(systemName: "checkmark")
                }
                .buttonStyle(.cheinPrimary)
                .accessibilityLabel(s2g("完成", "Done").text(lang))
            }
        }
        .onChange(of: model.mode) { _, mode in
            picked = []
            missed = []
            guess = ""
            guessResult = nil
            outcomeShown = nil
            barterTry = [-1, -1]
            if mode == .tryIt { model.startTry(gameID) }
        }
        .sensoryFeedback(.error, trigger: failTick)
        .sensoryFeedback(.success, trigger: solvedTick)
    }

    /// Edit mode shows the system reorder handles (order rows) and remove controls (list rows over their minimum).
    private var reorderable: Bool {
        if trying { return game.main.kind == .order }
        return game.rows.contains { [.order, .options, .pairs, .groups].contains($0.kind) && !$0.offsite }
    }

    private var lead: String {
        let main = game.main
        if trying {
            switch main.kind {
            case .order: return (model.trySolved(gameID) ? s2g("排对了。", "That’s the order.") : s2g("拖到你认为对的顺序。", "Drag into the right order.")).text(lang)
            case .options where main.outcomes:
                return outcomeShown ?? s2g("点一项，看它的结果。", "Tap one to see its result.").text(lang)
            case .pairs where main.pick:
                return s2g("两边各点一个。", "Tap one on each side.").text(lang)
            case .options where main.correct > 0:
                return (picked.count >= main.correct ? s2g("答对了。", "Right.") : missed.isEmpty ? s2g("点你认为对的一项。", "Tap the right one.") : s2g("不对，再试试", "Not that one")).text(lang)
            default: return game.hint.text(lang)
            }
        }
        switch main.kind {
        case .order: return s2g("按正确的顺序写，玩家看到时会打乱。", "Write it in the right order; players see it shuffled.").text(lang)
        case .options where main.correct == 1: return s2g("点圆圈标出对的一项。", "Mark the right one.").text(lang)
        case .options where main.correct == 2: return s2g("点圆圈标出对的两项。", "Mark the two right ones.").text(lang)
        case .options where main.outcomes: return s2g("每个选择写一句选了之后的结果。", "Write what happens after each choice.").text(lang)
        case .options: return s2g("每行写一项。", "One item per row.").text(lang)
        case .pairs where main.pick: return s2g("两边各标一个对的。", "Mark one right item on each side.").text(lang)
        case .answer where main.code != nil: return s2g("写贴在现场的码。", "Write the code posted on site.").text(lang)
        case .answer where game.id == "typeIn": return s2g("玩家要打出一样的字。", "Players type the same words.").text(lang)
        case .number: return s2g("写准确的数、允许的误差和单位。", "Write the number, how close counts, and the unit.").text(lang)
        default: return game.hint.text(lang)
        }
    }

    // MARK: write

    @ViewBuilder private var writeRows: some View {
        ForEach(Array(game.rows.enumerated()), id: \.offset) { _, row in
            switch row.kind {
            case .question: questionSection(row)
            case .answer: if row.code != nil { codeSection(row) } else { answerSection(row) }
            case .options: optionsSection(row)
            case .order: orderSection(row)
            case .pairs: if row.pick { barterSection(row) } else { pairsSection(row) }
            case .picture: pictureSection(row)
            case .groups: groupsSection(row)
            case .number: numberSection(row)
            case .count: if row.choices.isEmpty { countSection(row) } else { choiceSection(row) }
            case .window: windowSection(row)
            case .none:
                Section {
                    Text(s2g("这个游戏不用写内容", "Nothing to write for this game").text(lang))
                        .font(.chein(.body))
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    @ViewBuilder private func issueFooter(_ kind: Studio2GamesRow.Kind) -> some View {
        if let issue = model.issue(gameID, kind) {
            Label(issue.copy.text(lang), systemImage: "exclamationmark.triangle")
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(.primary)
        }
    }

    private func text(_ path: WritableKeyPath<Studio2GamesContent, String>) -> Binding<String> {
        Binding(get: { model.content(gameID)[keyPath: path] }, set: { value in model.update(gameID) { $0[keyPath: path] = value } })
    }

    private func item(_ path: WritableKeyPath<Studio2GamesContent, [String]>, _ index: Int) -> Binding<String> {
        Binding(
            get: { let list = model.content(gameID)[keyPath: path]; return list.indices.contains(index) ? list[index] : "" },
            set: { value in model.update(gameID) { if $0[keyPath: path].indices.contains(index) { $0[keyPath: path][index] = value } } }
        )
    }

    private func questionSection(_ row: Studio2GamesRow) -> some View {
        Section {
            TextField(
                (row.required ? s2g("写下问题", "Write the question") : s2g("说明（可不写）", "Note (optional)")).text(lang),
                text: Binding(get: { model.question(gameID) }, set: { model.setQuestion(gameID, $0) }),
                axis: .vertical
            )
            .font(row.required ? .chein(.title3, weight: .bold) : .chein(.body, weight: .semibold))
            .accessibilityLabel(s2g("问题", "Question").text(lang))
        } footer: { issueFooter(.question) }
    }

    private func answerSection(_ row: Studio2GamesRow) -> some View {
        Section {
            TextField(s2g("写答案", "Write the answer").text(lang), text: text(\.answer))
                .font(.chein(.title3, weight: .semibold))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .accessibilityLabel((row.label ?? s2g("答案", "Answer")).text(lang))
            if let pool = row.pool {
                TextField(s2g("备选字 · \(pool.lowerBound)–\(pool.upperBound) 个，不重复", "Letters · \(pool.lowerBound)–\(pool.upperBound), no repeats").text(lang), text: text(\.pool))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .accessibilityLabel(s2g("备选字", "Letters").text(lang))
            }
        } header: {
            Text("\((row.label ?? s2g("答案", "Answer")).text(lang)) · \(row.range.lowerBound)–\(row.range.upperBound)")
        } footer: { issueFooter(.answer) }
    }

    private func optionsSection(_ row: Studio2GamesRow) -> some View {
        let c = content
        return Section {
            ForEach(Array(c.options.indices), id: \.self) { i in
                VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 12) {
                    if row.correct > 0 {
                        let on = c.correct.contains(i)
                        Button { model.toggleCorrect(gameID, i) } label: {
                            Image(systemName: on ? "checkmark.circle.fill" : "circle")
                                .font(.chein(.title3))
                                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(s2g("第 \(i + 1) 项是对的", "Right answer, item \(i + 1)").text(lang))
                        .accessibilityAddTraits(on ? .isSelected : [])
                    } else {
                        Text("\(i + 1)").font(.chein(.footnote, weight: .semibold)).monospacedDigit().foregroundStyle(.secondary)
                            .frame(minWidth: 28)
                            .accessibilityHidden(true)
                    }
                    if row.fixed.isEmpty {
                        TextField((row.outcomes ? s2g("选择 \(i + 1)", "Choice \(i + 1)") : s2g("第 \(i + 1) 项", "Item \(i + 1)")).text(lang), text: item(\.options, i))
                            .font(.chein(.body, weight: .semibold))
                            .submitLabel(.next)
                            .onSubmit { model.addOption(gameID) }
                    } else {
                        Text(c.options.indices.contains(i) ? c.options[i] : "").font(.chein(.body, weight: .semibold))
                    }
                }
                if row.outcomes {
                    TextField(s2g("选了之后 · 必填", "What happens then · required").text(lang), text: item(\.outcomes, i))
                        .font(.chein(.subhead))
                        .foregroundStyle(.secondary)
                        .padding(.leading, 40)
                        .accessibilityLabel(s2g("第 \(i + 1) 项选了之后", "What happens after choice \(i + 1)").text(lang))
                }
                }
                .deleteDisabled(!row.fixed.isEmpty || c.options.count <= row.range.lowerBound)
            }
            .onDelete { offsets in offsets.sorted(by: >).forEach { model.removeOption(gameID, at: $0) } }
            if row.fixed.isEmpty, c.options.count < row.range.upperBound {
                Button { model.addOption(gameID) } label: {
                    Label(s2g("加一项", "Add item").text(lang), systemImage: "plus").font(.chein(.body, weight: .semibold))
                }
            }
        } header: {
            if let label = row.label { Text(label.text(lang)) }
        } footer: { issueFooter(.options) }
    }

    private func orderSection(_ row: Studio2GamesRow) -> some View {
        let c = content
        return Section {
            ForEach(Array(c.order.indices), id: \.self) { i in
                HStack(spacing: 12) {
                    Text("\(i + 1)")
                        .font(.chein(.footnote, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(Color(uiColor: .systemBackground))
                        .frame(minWidth: 26, minHeight: 26)
                        .background(Color.primary, in: Circle())
                        .accessibilityHidden(true)
                    TextField(s2g("第 \(i + 1) 项", "Item \(i + 1)").text(lang), text: item(\.order, i))
                        .font(.chein(.body, weight: .semibold))
                        .submitLabel(.next)
                        .onSubmit { model.addOrderRow(gameID) }
                }
                .accessibilityElement(children: .contain)
                .accessibilityAction(named: Text(s2g("上移", "Move up").text(lang))) {
                    if i > 0 { model.moveOrder(gameID, from: IndexSet(integer: i), to: i - 1) }
                }
                .accessibilityAction(named: Text(s2g("下移", "Move down").text(lang))) {
                    if i < c.order.count - 1 { model.moveOrder(gameID, from: IndexSet(integer: i), to: i + 2) }
                }
                .deleteDisabled(c.order.count <= 1)
            }
            .onMove { model.moveOrder(gameID, from: $0, to: $1) }
            .onDelete { offsets in offsets.sorted(by: >).forEach { model.removeOrderRow(gameID, at: $0) } }
            if c.order.count < row.range.upperBound {
                Button { model.addOrderRow(gameID) } label: {
                    Label(s2g("加一项", "Add item").text(lang), systemImage: "plus").font(.chein(.body, weight: .semibold))
                }
            }
        } footer: { issueFooter(.order) }
    }

    private func pairsSection(_ row: Studio2GamesRow) -> some View {
        let c = content
        return Section {
            ForEach(Array(c.pairs.indices), id: \.self) { i in
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        TextField(
                            (row.levels == nil ? s2g("左边", "Left") : s2g("音轨", "Track")).text(lang),
                            text: Binding(get: { pair(i).left }, set: { v in model.update(gameID) { if $0.pairs.indices.contains(i) { $0.pairs[i].left = v } } })
                        )
                        .font(.chein(.body, weight: .semibold))
                        Image(systemName: "arrow.left.arrow.right").foregroundStyle(.tertiary).accessibilityHidden(true)
                        if row.levels == nil {
                            TextField(
                                s2g("右边", "Right").text(lang),
                                text: Binding(get: { pair(i).right }, set: { v in model.update(gameID) { if $0.pairs.indices.contains(i) { $0.pairs[i].right = v } } })
                            )
                            .font(.chein(.body, weight: .semibold))
                        }
                    }
                    if let levels = row.levels {
                        CheinSegmentedChoice(
                            s2g("位置", "Level").text(lang),
                            selection: Binding(get: { pair(i).level }, set: { v in model.update(gameID) { if $0.pairs.indices.contains(i) { $0.pairs[i].level = v } } }),
                            options: levels.map { ($0, "\($0)") }
                        )
                    }
                }
                .deleteDisabled(c.pairs.count <= row.range.lowerBound)
            }
            .onDelete { model.removePairs(gameID, at: $0) }
            if c.pairs.count < row.range.upperBound {
                Button { model.addPair(gameID) } label: {
                    Label(s2g("加一对", "Add pair").text(lang), systemImage: "plus").font(.chein(.body, weight: .semibold))
                }
            }
        } footer: { issueFooter(.pairs) }
    }

    private func pair(_ i: Int) -> Studio2GamesPair {
        let pairs = model.content(gameID).pairs
        return pairs.indices.contains(i) ? pairs[i] : Studio2GamesPair()
    }

    @ViewBuilder private func groupsSection(_ row: Studio2GamesRow) -> some View {
        let c = content
        let total = c.bins.reduce(0) { $0 + $1.items.count }
        ForEach(Array(c.bins.indices), id: \.self) { k in
            Section {
                TextField(
                    (k == 0 ? s2g("第一组 · 组名", "Group 1 name") : s2g("第二组 · 组名", "Group 2 name")).text(lang),
                    text: Binding(get: { bin(k).name }, set: { v in model.update(gameID) { if $0.bins.indices.contains(k) { $0.bins[k].name = v } } })
                )
                .font(.chein(.body, weight: .bold))
                ForEach(Array(bin(k).items.indices), id: \.self) { i in
                    TextField(
                        s2g("放进这组的东西", "Something for this group").text(lang),
                        text: Binding(
                            get: { let items = bin(k).items; return items.indices.contains(i) ? items[i] : "" },
                            set: { v in model.update(gameID) { if $0.bins.indices.contains(k), $0.bins[k].items.indices.contains(i) { $0.bins[k].items[i] = v } } }
                        )
                    )
                    .deleteDisabled(bin(k).items.count <= 1)
                }
                .onDelete { offsets in model.update(gameID) { if $0.bins.indices.contains(k) { $0.bins[k].items.remove(atOffsets: offsets) } } }
                if total < row.range.upperBound {
                    Button { model.update(gameID) { if $0.bins.indices.contains(k) { $0.bins[k].items.append("") } } } label: {
                        Label((k == 0 ? s2g("加到第一组", "Add to group 1") : s2g("加到第二组", "Add to group 2")).text(lang), systemImage: "plus")
                            .font(.chein(.body, weight: .semibold))
                    }
                }
            } footer: {
                if k == c.bins.count - 1 { issueFooter(.groups) }
            }
        }
    }

    private func bin(_ k: Int) -> Studio2GamesBin {
        let bins = model.content(gameID).bins
        return bins.indices.contains(k) ? bins[k] : Studio2GamesBin()
    }

    private func numberSection(_ row: Studio2GamesRow) -> some View {
        Section {
            LabeledContent(s2g("准确的数", "Number").text(lang)) {
                TextField("0", text: text(\.number)).keyboardType(.numberPad).multilineTextAlignment(.trailing)
                    .accessibilityLabel(s2g("准确的数", "Number").text(lang))
            }
            LabeledContent(s2g("误差 ±", "Tolerance ±").text(lang)) {
                TextField("0", text: text(\.tolerance)).keyboardType(.numberPad).multilineTextAlignment(.trailing)
                    .accessibilityLabel(s2g("误差", "Tolerance").text(lang))
            }
            LabeledContent(s2g("单位", "Unit").text(lang)) {
                TextField(s2g("比如：分钟", "e.g. minutes").text(lang), text: text(\.unit)).multilineTextAlignment(.trailing)
                    .accessibilityLabel(s2g("单位", "Unit").text(lang))
            }
        } header: {
            Text("\(row.range.lowerBound)–\(row.range.upperBound)")
        } footer: { issueFooter(.number) }
    }

    private func countSection(_ row: Studio2GamesRow) -> some View {
        let unit = row.unit?.text(lang) ?? ""
        let step = row.range.upperBound - row.range.lowerBound > 1_000 ? 100 : 1
        let value = Binding(get: { model.content(gameID).count }, set: { v in model.update(gameID) { $0.count = v } })
        return Section {
            Stepper(value: value, in: row.range, step: step) {
                Text("\(value.wrappedValue) \(unit)")
                    .font(.chein(.title2, weight: .bold))
                    .monospacedDigit()
            }
            Slider(
                value: Binding(get: { Double(value.wrappedValue) }, set: { value.wrappedValue = Int(($0 / Double(step)).rounded()) * step }),
                in: Double(row.range.lowerBound)...Double(row.range.upperBound),
                step: Double(step)
            ) {
                Text(unit)
            } minimumValueLabel: {
                Text("\(row.range.lowerBound)").font(.chein(.caption)).monospacedDigit()
            } maximumValueLabel: {
                Text("\(row.range.upperBound)").font(.chein(.caption)).monospacedDigit()
            }
        } footer: { issueFooter(.count) }
    }

    private func codeSection(_ row: Studio2GamesRow) -> some View {
        Section {
            HStack(spacing: 2) {
                Text(row.code ?? "")
                    .font(.chein(.title3, weight: .semibold))
                    .fontDesign(.monospaced)
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                TextField("ABC123", text: text(\.answer))
                    .font(.chein(.title3, weight: .semibold))
                    .fontDesign(.monospaced)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .accessibilityLabel(s2g("码的结尾，前面是 \(row.code ?? "")", "End of the code after \(row.code ?? "")").text(lang))
            }
        } header: {
            Text(s2g("码 · \(row.range.lowerBound)–\(row.range.upperBound) 个字母或数字", "Code · \(row.range.lowerBound)–\(row.range.upperBound) letters or digits").text(lang))
        } footer: { issueFooter(.answer) }
    }

    private func choiceSection(_ row: Studio2GamesRow) -> some View {
        Section {
            CheinSegmentedChoice(
                s2g("照片里要有", "The photo shows").text(lang),
                selection: Binding(get: { model.content(gameID).count }, set: { v in model.update(gameID) { $0.count = v } }),
                options: row.choices.enumerated().map { ($0.offset, $0.element.text(lang)) }
            )
        } header: {
            Text(s2g("照片里要有", "The photo shows").text(lang))
        } footer: { issueFooter(.count) }
    }

    private func pictureButton(_ picture: Studio2GamesPicture) -> some View {
        let on = content.picture == picture.id
        return Button {
            model.update(gameID) { $0.picture = $0.picture == picture.id ? "" : picture.id }
        } label: {
            Image(systemName: picture.symbol)
                .font(.chein(.title3))
                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                .foregroundStyle(on ? Color(uiColor: .systemBackground) : Color.primary)
                .background(on ? Color.primary : Color(uiColor: .tertiarySystemFill), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(picture.name.text(lang))
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    /// One row of the ten pictures where it fits; two rows of five on a phone, so every target stays 44 pt.
    private func pictureSection(_ row: Studio2GamesRow) -> some View {
        let pictures = Studio2GamesCatalog.pictures
        return Section {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 6) { ForEach(pictures) { pictureButton($0) } }
                Grid(horizontalSpacing: 6, verticalSpacing: 6) {
                    GridRow { ForEach(pictures.prefix(5)) { pictureButton($0) } }
                    GridRow { ForEach(pictures.suffix(5)) { pictureButton($0) } }
                }
            }
            .frame(maxWidth: .infinity)
        } header: {
            Text(s2g("选一张图", "Choose a picture").text(lang))
        } footer: { issueFooter(.picture) }
    }

    private func barterMark(_ side: Int, _ i: Int) -> some View {
        let marks = content.correct
        let on = marks.count == 2 && marks[side] == i
        return Button { model.markBarter(gameID, side: side, index: i) } label: {
            Image(systemName: on ? "checkmark.circle.fill" : "circle")
                .font(.chein(.title3))
                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityLabel((side == 0 ? s2g("你有的第 \(i + 1) 项是对的", "You have: item \(i + 1) is right") : s2g("能换的第 \(i + 1) 项是对的", "You can get: item \(i + 1) is right")).text(lang))
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    /// barter: 你有的 and 能换的, the same number of rows, one right item marked on each side.
    private func barterSection(_ row: Studio2GamesRow) -> some View {
        let c = content
        return Section {
            ForEach(Array(c.pairs.indices), id: \.self) { i in
                HStack(spacing: 4) {
                    barterMark(0, i)
                    TextField(
                        s2g("你有的", "You have").text(lang),
                        text: Binding(get: { pair(i).left }, set: { v in model.update(gameID) { if $0.pairs.indices.contains(i) { $0.pairs[i].left = v } } })
                    )
                    .font(.chein(.body, weight: .semibold))
                    Image(systemName: "arrow.left.arrow.right").foregroundStyle(.tertiary).accessibilityHidden(true)
                    TextField(
                        s2g("能换的", "You can get").text(lang),
                        text: Binding(get: { pair(i).right }, set: { v in model.update(gameID) { if $0.pairs.indices.contains(i) { $0.pairs[i].right = v } } })
                    )
                    .font(.chein(.body, weight: .semibold))
                    barterMark(1, i)
                }
                .deleteDisabled(c.pairs.count <= row.range.lowerBound)
            }
            .onDelete { model.removePairs(gameID, at: $0) }
            if c.pairs.count < row.range.upperBound {
                Button { model.addPair(gameID) } label: {
                    Label(s2g("加一行", "Add row").text(lang), systemImage: "plus").font(.chein(.body, weight: .semibold))
                }
            }
        } header: {
            HStack {
                Text(s2g("你有的", "You have").text(lang))
                Spacer()
                Text(s2g("能换的", "You can get").text(lang))
            }
        } footer: { issueFooter(.pairs) }
    }

    private func windowSection(_ row: Studio2GamesRow) -> some View {
        Section {
            DatePicker(s2g("开始", "Starts").text(lang), selection: time(\.windowStart), displayedComponents: .hourAndMinute)
            DatePicker(s2g("结束", "Ends").text(lang), selection: time(\.windowEnd), displayedComponents: .hourAndMinute)
        } footer: { issueFooter(.window) }
    }

    /// Minutes after midnight shown as a time of day.
    private func time(_ path: WritableKeyPath<Studio2GamesContent, Int>) -> Binding<Date> {
        let calendar = Calendar.current
        let midnight = calendar.startOfDay(for: Date())
        return Binding(
            get: { midnight.addingTimeInterval(TimeInterval(model.content(gameID)[keyPath: path] * 60)) },
            set: { date in
                let parts = calendar.dateComponents([.hour, .minute], from: date)
                model.update(gameID) { $0[keyPath: path] = (parts.hour ?? 0) * 60 + (parts.minute ?? 0) }
            }
        )
    }

    // MARK: try

    /// The main row can be tried in the form itself; otherwise 试一下 shows the game's stage.
    private var mainTryable: Bool {
        let main = game.main
        switch main.kind {
        case .order, .number, .picture: return true
        case .options: return !main.offsite && (main.correct > 0 || main.outcomes)
        case .pairs: return main.pick
        case .answer: return game.id != "scratchCard"
        default: return false
        }
    }

    @ViewBuilder private var tryRows: some View {
        let main = game.main
        if !model.question(gameID).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            Section { Text(model.question(gameID)).font(.chein(.title3, weight: .bold)) }
        }
        if mainTryable {
            switch main.kind {
            case .order: tryOrder
            case .options: tryOptions(main)
            case .picture:
                picturePreview
                if let options = game.row(.options) { tryOptions(options) }
            case .pairs: tryBarter
            case .answer: tryGuess(number: false, code: main.code)
            case .number: tryGuess(number: true, code: nil)
            default: EmptyView()
            }
        } else {
            Section {
                Studio2GamesStage(game: game, scratchText: game.id == "scratchCard" ? content.answer : nil)
                    .frame(minHeight: 230)
                    .listRowBackground(Color.black)
                    .environment(\.colorScheme, .dark)
            }
        }
        // 到不了现场也能过关: the same two options a player off site gets.
        if let offsite = game.rows.first(where: \.offsite) { tryOptions(offsite) }
    }

    private var picturePreview: some View {
        let picture = Studio2GamesCatalog.picture(content.picture)
        return Section {
            VStack(spacing: 12) {
                Image(systemName: picture?.symbol ?? game.symbol)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 72, height: 72)
                    .accessibilityHidden(true)
                Text((picture?.name ?? s2g("还没选图", "No picture yet")).text(lang)).font(.chein(.subhead))
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 200)
            .listRowBackground(Color.black)
        }
    }

    private var tryBarter: some View {
        let c = content
        let marks = c.correct
        let done = barterTry[0] >= 0 && barterTry[1] >= 0
        let right = done && marks.count == 2 && barterTry == marks
        return Section {
            ForEach(Array(c.pairs.enumerated()), id: \.offset) { index, pair in
                HStack(spacing: 8) {
                    barterTryButton(0, index, pair.left)
                    Image(systemName: "arrow.left.arrow.right").foregroundStyle(.tertiary).accessibilityHidden(true)
                    barterTryButton(1, index, pair.right)
                }
            }
        } header: {
            HStack {
                Text(s2g("你有的", "You have").text(lang))
                Spacer()
                Text(s2g("能换的", "You can get").text(lang))
            }
        } footer: {
            if done {
                Text((right ? s2g("换对了。", "That’s the swap.") : s2g("不对，再试试", "Not that one")).text(lang))
                    .font(.chein(.footnote, weight: .semibold))
            }
        }
    }

    private func barterTryButton(_ side: Int, _ index: Int, _ text: String) -> some View {
        let on = barterTry[side] == index
        return Button {
            barterTry[side] = index
            if barterTry[0] >= 0, barterTry[1] >= 0 {
                if barterTry == content.correct { solvedTick += 1 } else { failTick += 1 }
            }
        } label: {
            Text(text.isEmpty ? "—" : text)
                .font(.chein(.body, weight: .semibold))
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                .padding(.horizontal, 8)
                .foregroundStyle(on ? Color(uiColor: .systemBackground) : Color.primary)
                .background(on ? Color.primary : Color.clear, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private var tryOrder: some View {
        let solved = model.trySolved(gameID)
        let rows = model.tryOrder
        return Section {
            ForEach(Array(rows.enumerated()), id: \.offset) { index, text in
                HStack(spacing: 12) {
                    Text("\(index + 1)")
                        .font(.chein(.footnote, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(solved ? Color(uiColor: .systemBackground) : Color.primary)
                        .frame(minWidth: 26, minHeight: 26)
                        .background {
                            if solved { Circle().fill(Color.primary) } else { Circle().strokeBorder(Color(uiColor: .separator), lineWidth: 1.5) }
                        }
                        .accessibilityHidden(true)
                    Text(text).font(.chein(.body, weight: .semibold))
                }
                .accessibilityElement(children: .combine)
                .accessibilityValue(s2g("第 \(index + 1) 项，共 \(rows.count) 项", "\(index + 1) of \(rows.count)").text(lang))
                .accessibilityAction(named: Text(s2g("上移", "Move up").text(lang))) { if index > 0 { moveTry(IndexSet(integer: index), index - 1) } }
                .accessibilityAction(named: Text(s2g("下移", "Move down").text(lang))) { if index < rows.count - 1 { moveTry(IndexSet(integer: index), index + 2) } }
            }
            .onMove { moveTry($0, $1) }
        }
    }

    private func moveTry(_ from: IndexSet, _ to: Int) {
        let was = model.trySolved(gameID)
        model.moveTry(from: from, to: to)
        if !was, model.trySolved(gameID) {
            solvedTick += 1
            AccessibilityNotification.Announcement(s2g("排对了", "That’s the order").text(lang)).post()
        }
    }

    private func tryOptions(_ row: Studio2GamesRow) -> some View {
        let c = content
        return Section {
            ForEach(Array(c.options.enumerated()), id: \.offset) { index, option in
                Button {
                    if row.outcomes {
                        picked = [index]
                        outcomeShown = c.outcomes.indices.contains(index) ? c.outcomes[index] : nil
                        return
                    }
                    guard picked.count < row.correct else { return }
                    if c.correct.contains(index) {
                        picked.insert(index)
                        if picked.count >= row.correct { solvedTick += 1 }
                    } else {
                        missed.insert(index)
                        failTick += 1
                    }
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: picked.contains(index) ? "checkmark.circle.fill" : missed.contains(index) ? "xmark.circle" : "circle")
                            .font(.chein(.title3))
                            .accessibilityHidden(true)
                        Text(option).font(.chein(.body, weight: .semibold))
                    }
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .opacity(missed.contains(index) ? 0.45 : 1)
                .accessibilityAddTraits(picked.contains(index) ? .isSelected : [])
            }
        } header: {
            if let label = row.label { Text(label.text(lang)) }
        } footer: {
            if row.offsite, !picked.isEmpty || !missed.isEmpty {
                Text((picked.count >= row.correct ? s2g("答对了。", "Right.") : s2g("不对，再试试", "Not that one")).text(lang))
                    .font(.chein(.footnote, weight: .semibold))
            } else if row.outcomes, let outcome = outcomeShown {
                Text(outcome).font(.chein(.footnote))
            }
        }
    }

    private func tryGuess(number: Bool, code: String?) -> some View {
        Section {
            HStack(spacing: 10) {
                if let code {
                    Text(code).font(.chein(.title3, weight: .semibold)).fontDesign(.monospaced).foregroundStyle(.secondary).accessibilityHidden(true)
                }
                TextField(number ? "0" : s2g("打出答案", "Type the answer").text(lang), text: $guess)
                    .keyboardType(number ? .numberPad : .default)
                    .textInputAutocapitalization(code == nil ? .never : .characters)
                    .autocorrectionDisabled()
                    .font(.chein(.title3, weight: .semibold))
                    .onSubmit { check(number) }
                    .accessibilityLabel(s2g("答案", "Answer").text(lang))
                if number, !content.unit.isEmpty {
                    Text(content.unit).font(.chein(.body)).foregroundStyle(.secondary)
                }
                Button(s2g("试试", "Check").text(lang)) { check(number) }
                    .buttonStyle(.cheinPrimary)
            }
        } footer: {
            if let ok = guessResult {
                Text((ok ? (number ? s2g("在误差里，算对。", "Close enough.") : s2g("答对了。", "Right.")) : s2g("不对，再试试", "Not that one")).text(lang))
                    .font(.chein(.footnote, weight: .semibold))
            }
        }
    }

    private func check(_ number: Bool) {
        let c = model.content(gameID)
        let ok: Bool
        if number {
            ok = Studio2GamesValidator.guessCounts(guess, content: c)
        } else if game.row(.answer)?.code != nil {
            let g = guess.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
            ok = !g.isEmpty && g == c.answer.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        } else {
            ok = Studio2GamesValidator.answerMatches(guess, content: c)
        }
        guessResult = ok
        if ok { solvedTick += 1 } else { failTick += 1 }
    }

    // MARK: finish

    private func finish() {
        if let pick = model.finish(gameID) {
            done(pick)
        } else {
            failTick += 1
            if let first = Studio2GamesValidator.issues(game, question: model.question(gameID), content: model.content(gameID)).first {
                AccessibilityNotification.Announcement(first.issue.copy.text(lang)).post()
            }
        }
    }
}
#endif
