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
        .environment(\.editMode, .constant(reorderable ? .active : .inactive))
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle(game.name.text(lang))
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Picker(s2g("模式", "Mode").text(lang), selection: $model.mode) {
                    Text(s2g("写内容", "Write").text(lang)).tag(Studio2GamesMode.write)
                    Text(s2g("试一下", "Try").text(lang)).tag(Studio2GamesMode.tryIt)
                }
                .pickerStyle(.segmented)
                .fixedSize()
            }
            ToolbarItem(placement: .confirmationAction) {
                Button(action: finish) {
                    Label(s2g("完成", "Done").text(lang), systemImage: "checkmark")
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.circle)
            }
        }
        .onChange(of: model.mode) { _, mode in
            picked = []
            missed = []
            guess = ""
            guessResult = nil
            if mode == .tryIt { model.startTry(gameID) }
        }
        .sensoryFeedback(.error, trigger: failTick)
        .sensoryFeedback(.success, trigger: solvedTick)
    }

    /// Edit mode shows the system reorder handles (order rows) and remove controls (list rows over their minimum).
    private var reorderable: Bool {
        if trying { return game.main.kind == .order }
        return [.order, .options, .pairs, .groups].contains(game.main.kind)
    }

    private var lead: String {
        let main = game.main
        if trying {
            switch main.kind {
            case .order: return (model.trySolved(gameID) ? s2g("排对了。", "That’s the order.") : s2g("拖到你认为对的顺序。", "Drag into the right order.")).text(lang)
            case .options where main.correct > 0:
                return (picked.count >= main.correct ? s2g("答对了。", "Right.") : missed.isEmpty ? s2g("点你认为对的一项。", "Tap the right one.") : s2g("不对，再试试", "Not that one")).text(lang)
            default: return game.hint.text(lang)
            }
        }
        switch main.kind {
        case .order: return s2g("按正确的顺序写，玩家看到时会打乱。", "Write it in the right order; players see it shuffled.").text(lang)
        case .options where main.correct == 1: return s2g("点圆圈标出对的一项。", "Mark the right one.").text(lang)
        case .options where main.correct == 2: return s2g("点圆圈标出对的两项。", "Mark the two right ones.").text(lang)
        case .options: return s2g("每行写一项。", "One item per row.").text(lang)
        case .answer where game.id == "typeIn": return s2g("玩家要打出一样的字。", "Players type the same words.").text(lang)
        case .number: return s2g("写准确的数和允许的误差。", "Write the number and how close counts.").text(lang)
        default: return game.hint.text(lang)
        }
    }

    // MARK: write

    @ViewBuilder private var writeRows: some View {
        ForEach(Array(game.rows.enumerated()), id: \.offset) { _, row in
            switch row.kind {
            case .question: questionSection(row)
            case .answer: answerSection(row)
            case .options: optionsSection(row)
            case .order: orderSection(row)
            case .pairs: pairsSection(row)
            case .groups: groupsSection(row)
            case .number: numberSection(row)
            case .count: countSection(row)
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
                        TextField(s2g("第 \(i + 1) 项", "Item \(i + 1)").text(lang), text: item(\.options, i))
                            .font(.chein(.body, weight: .semibold))
                            .submitLabel(.next)
                            .onSubmit { if model.content(gameID).options.count < row.range.upperBound { model.update(gameID) { $0.options.append("") } } }
                    } else {
                        Text(c.options.indices.contains(i) ? c.options[i] : "").font(.chein(.body, weight: .semibold))
                    }
                }
                .deleteDisabled(!row.fixed.isEmpty || c.options.count <= row.range.lowerBound)
            }
            .onDelete { offsets in offsets.sorted(by: >).forEach { model.removeOption(gameID, at: $0) } }
            if row.fixed.isEmpty, c.options.count < row.range.upperBound {
                Button { model.update(gameID) { $0.options.append("") } } label: {
                    Label(s2g("加一项", "Add item").text(lang), systemImage: "plus").font(.chein(.body, weight: .semibold))
                }
            }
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
                        Picker(
                            s2g("位置", "Level").text(lang),
                            selection: Binding(get: { pair(i).level }, set: { v in model.update(gameID) { if $0.pairs.indices.contains(i) { $0.pairs[i].level = v } } })
                        ) {
                            ForEach(Array(levels), id: \.self) { Text("\($0)").tag($0) }
                        }
                        .pickerStyle(.segmented)
                    }
                }
                .deleteDisabled(c.pairs.count <= row.range.lowerBound)
            }
            .onDelete { offsets in model.update(gameID) { $0.pairs.remove(atOffsets: offsets) } }
            if c.pairs.count < row.range.upperBound {
                Button { model.update(gameID) { $0.pairs.append(Studio2GamesPair(level: row.levels?.lowerBound ?? 0)) } } label: {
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
                TextField("0", text: text(\.number)).keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                    .accessibilityLabel(s2g("准确的数", "Number").text(lang))
            }
            LabeledContent(s2g("误差 ±", "Tolerance ±").text(lang)) {
                TextField("0", text: text(\.tolerance)).keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                    .accessibilityLabel(s2g("误差", "Tolerance").text(lang))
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

    @ViewBuilder private var tryRows: some View {
        let main = game.main
        if !model.question(gameID).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            Section { Text(model.question(gameID)).font(.chein(.title3, weight: .bold)) }
        }
        switch main.kind {
        case .order: tryOrder
        case .options where main.correct > 0: tryOptions(main)
        case .answer where game.id != "scratchCard" && game.id != "scan": tryGuess(number: false)
        case .number: tryGuess(number: true)
        default:
            Section {
                Studio2GamesStage(game: game, scratchText: game.id == "scratchCard" ? content.answer : nil)
                    .frame(minHeight: 230)
                    .listRowBackground(Color.black)
                    .environment(\.colorScheme, .dark)
            }
        }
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
        }
    }

    private func tryGuess(number: Bool) -> some View {
        Section {
            HStack(spacing: 10) {
                TextField(number ? "0" : s2g("打出答案", "Type the answer").text(lang), text: $guess)
                    .keyboardType(number ? .decimalPad : .default)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .font(.chein(.title3, weight: .semibold))
                    .onSubmit { check(number) }
                    .accessibilityLabel(s2g("答案", "Answer").text(lang))
                Button(s2g("试试", "Check").text(lang)) { check(number) }
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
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
        let ok = number ? Studio2GamesValidator.guessCounts(guess, content: c) : Studio2GamesValidator.answerMatches(guess, content: c)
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
