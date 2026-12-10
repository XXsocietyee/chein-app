import SwiftUI
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// cloud-1209 content-gaps: the chapter sheet rows the mini-program editor has and the app lacked
/// (MP `pages/publish/fabu/index.wxml:1189-1280, 1330`): 章节奖励, 章末配给, 章末消耗, 互斥选项, 背包, 途中彩蛋.
/// Values live in Core `ProjectEditChapterRuntime`; nothing is sent until the topic save, which already carries
/// `themeRuntimeConfig` and the chapter's `rewardText`.
@MainActor struct ProjectEditChapterRuntimeSection: View {
    @ObservedObject var model: ProjectEditModel
    @Binding var chapter: ProjectEditChapter

    private var index: Int? { model.draft.chapters.firstIndex { $0.id == chapter.id } }

    var body: some View {
        if ProjectEditChapterRuntime.showsReward(chapter) {
            Section {
                TextField("contentGaps.reward.title", text: Binding(
                    get: { ProjectEditChapterRuntime.rewardText(chapter) },
                    set: { chapter = ProjectEditChapterRuntime.settingRewardText($0, on: chapter) }
                ), prompt: Text("contentGaps.reward.placeholder"))
                .disabled(!model.fullEdit)
                .accessibilityIdentifier("projectEdit.chapter.reward")
            } header: {
                Text("contentGaps.reward.title")
            } footer: {
                Text("contentGaps.reward.footer")
            }
        }
        if let index {
            Section {
                let ration = ProjectEditChapterRuntime.ration(in: model.draft, chapterIndex: index)
                row("contentGaps.ration.title", systemImage: "takeoutbag.and.cup.and.straw",
                    value: Text(LocalizedStringKey(ration.ration.enabled ? "contentGaps.ration.on" : "contentGaps.ration.off")),
                    id: "projectEdit.chapter.ration") {
                    ProjectEditChapterRationEditor(model: model, chapterID: chapter.id)
                }
                let costs = ProjectEditChapterRuntime.costs(in: model.draft, chapterIndex: index)
                if !costs.isEmpty || !ProjectEditChapterRuntime.costOptions(in: model.draft, chapterIndex: index).isEmpty {
                    row("contentGaps.cost.title", systemImage: "minus.circle",
                        value: costs.isEmpty ? Text("contentGaps.common.notSet") : Text("contentGaps.common.count \(costs.count)"),
                        id: "projectEdit.chapter.costs") {
                        ProjectEditChapterCostsEditor(model: model, chapterID: chapter.id)
                    }
                }
                let groups = ProjectEditChapterRuntime.exclusiveGroups(in: model.draft, chapterIndex: index)
                row("contentGaps.exclusive.title", systemImage: "arrow.triangle.branch",
                    value: groups.isEmpty ? Text("contentGaps.common.notSet") : Text("contentGaps.exclusive.groups \(groups.count)"),
                    id: "projectEdit.chapter.exclusive") {
                    ProjectEditChapterExclusiveEditor(model: model, chapterID: chapter.id)
                }
                row("contentGaps.bag.title", systemImage: "bag",
                    value: Text("contentGaps.common.configure"),
                    id: "projectEdit.chapter.backpack") {
                    ProjectEditChapterBackpackEditor(model: model, chapterID: chapter.id)
                }
                let eggs = ProjectEditChapterRuntime.eggs(in: model.draft, chapterIndex: index)
                row("contentGaps.eggs.title", systemImage: "gift",
                    value: eggs.isEmpty ? Text("contentGaps.common.configure") : Text("contentGaps.common.count \(eggs.count)"),
                    id: "projectEdit.chapter.eggs") {
                    ProjectEditChapterEggsEditor(model: model, chapterID: chapter.id)
                }
            } header: {
                Text("contentGaps.chapterRules.title")
            }
        }
    }

    private func row<Destination: View>(_ title: LocalizedStringKey, systemImage: String, value: Text, id: String,
                                        @ViewBuilder destination: @escaping () -> Destination) -> some View {
        NavigationLink {
            destination()
        } label: {
            LabeledContent {
                value
            } label: {
                Label(title, systemImage: systemImage)
            }
            .frame(minHeight: 44)
        }
        .accessibilityIdentifier(id)
    }
}

// MARK: - Shared pieces

/// The stat a cost or ration fallback takes from: the theme's own name, else 生命值 / 幸运值, else the custom key.
@MainActor private func chapterRuntimeStatLabel(_ key: String, draft: ProjectEditDraft) -> Text {
    let stat: ProjectEditRuntimeStats.Stat? = key == "HP" ? .hp : key == "LUCK" ? .luck : nil
    guard let stat else { return Text(verbatim: key) }
    let name = ProjectEditRuntimeStats.name(stat, in: draft)
    return name.isEmpty ? Text(LocalizedStringKey(stat.labelKey)) : Text(verbatim: name)
}

private func chapterRuntimeItemLabel(_ item: ProjectEditChapterRuntime.Item) -> Text {
    item.name.isEmpty ? Text("contentGaps.item.unnamed") : Text(verbatim: item.name)
}

private struct ChapterRuntimeErrorFooter: View {
    let key: String?
    var body: some View {
        if let key {
            Label(LocalizedStringKey(key), systemImage: "exclamationmark.circle")
                .foregroundStyle(CYColor.dangerText)
        }
    }
}

// MARK: - 章末配给

@MainActor private struct ProjectEditChapterRationEditor: View {
    @ObservedObject var model: ProjectEditModel
    let chapterID: String
    @State private var errorKey: String?

    private var index: Int? { model.draft.chapters.firstIndex { $0.id == chapterID } }

    var body: some View {
        DiscoverLiquidForm {
            if let index {
                let state = ProjectEditChapterRuntime.ration(in: model.draft, chapterIndex: index)
                let ration = state.ration
                Section {
                    Toggle(isOn: Binding(get: { ration.enabled }, set: { on in
                        var next = ration
                        next.enabled = on
                        if on && next.itemID == nil { next.itemID = state.items.first?.id }
                        apply(next, index: index)
                    })) {
                        Text(LocalizedStringKey(ration.enabled ? "contentGaps.ration.on" : "contentGaps.ration.off"))
                    }
                    .disabled(!model.fullEdit || (state.reasonKey != nil && !ration.enabled))
                    .accessibilityIdentifier("projectEdit.chapter.ration.toggle")
                } footer: {
                    if let reason = state.reasonKey, !ration.enabled {
                        Text(LocalizedStringKey(reason))
                    } else {
                        Text("contentGaps.ration.footer")
                    }
                }
                if ration.enabled {
                    Section {
                        Picker(selection: Binding(get: { ration.itemID ?? "" }, set: { id in
                            var next = ration; next.itemID = id; apply(next, index: index)
                        })) {
                            ForEach(state.items) { item in chapterRuntimeItemLabel(item).tag(item.id) }
                        } label: {
                            Text("contentGaps.ration.item")
                        }
                        Stepper(value: Binding(get: { ration.quantity }, set: { value in
                            var next = ration; next.quantity = value; apply(next, index: index)
                        }), in: ProjectEditChapterRuntime.rationQuantityRange) {
                            LabeledContent {
                                Text(ration.quantity, format: .number).monospacedDigit()
                            } label: {
                                Text("contentGaps.ration.quantity")
                            }
                        }
                        LabeledContent {
                            chapterRuntimeStatLabel(ration.fallbackKey, draft: model.draft)
                        } label: {
                            Text("contentGaps.ration.fallbackStat")
                        }
                        Stepper(value: Binding(get: { ration.fallbackAmount }, set: { value in
                            var next = ration; next.fallbackAmount = value; apply(next, index: index)
                        }), in: ProjectEditChapterRuntime.amountRange) {
                            LabeledContent {
                                Text(ration.fallbackAmount, format: .number).monospacedDigit()
                            } label: {
                                Text("contentGaps.ration.fallbackAmount")
                            }
                        }
                    } footer: {
                        ChapterRuntimeErrorFooter(key: errorKey)
                    }
                    .disabled(!model.fullEdit)
                } else if errorKey != nil {
                    Section { EmptyView() } footer: { ChapterRuntimeErrorFooter(key: errorKey) }
                }
            }
        }
        .navigationTitle(Text("contentGaps.ration.title"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func apply(_ ration: ProjectEditChapterRuntime.Ration, index: Int) {
        do {
            model.draft = try ProjectEditChapterRuntime.settingRation(ration, chapterIndex: index, in: model.draft)
            errorKey = nil
        } catch ProjectEditChapterRuntimeError.refused(let key) {
            errorKey = key
        } catch {
            errorKey = ProjectEditChapterRuntime.Copy.unreadable
        }
    }
}

// MARK: - 章末消耗

@MainActor private struct ProjectEditChapterCostsEditor: View {
    @ObservedObject var model: ProjectEditModel
    let chapterID: String
    @State private var errorKey: String?

    private var index: Int? { model.draft.chapters.firstIndex { $0.id == chapterID } }

    var body: some View {
        DiscoverLiquidForm {
            if let index {
                let costs = ProjectEditChapterRuntime.costs(in: model.draft, chapterIndex: index)
                let options = ProjectEditChapterRuntime.costOptions(in: model.draft, chapterIndex: index)
                Section {
                    ForEach(Array(costs.enumerated()), id: \.element.id) { offset, cost in
                        Stepper(value: Binding(get: { cost.amount }, set: { value in
                            var next = costs; next[offset].amount = value; apply(next, index: index)
                        }), in: ProjectEditChapterRuntime.amountRange) {
                            LabeledContent {
                                Text(cost.amount, format: .number).monospacedDigit()
                            } label: {
                                chapterRuntimeStatLabel(cost.key, draft: model.draft)
                            }
                        }
                        .swipeActions {
                            Button(role: .destructive) {
                                var next = costs; next.remove(at: offset); apply(next, index: index)
                            } label: {
                                Text("contentGaps.common.remove")
                            }
                        }
                        .accessibilityIdentifier("projectEdit.chapter.cost.\(cost.key)")
                    }
                    if !options.isEmpty {
                        CYOptionMenu(items: options.map { key in
                            CYOptionSheetItem(id: key, title: key == "HP" ? statName(.hp) : statName(.luck))
                        }, onSelect: { key in
                            apply(costs + [ProjectEditChapterRuntime.Cost(key: key, amount: 1)], index: index)
                        }) {
                            Label("contentGaps.cost.add", systemImage: "plus")
                        }
                        .accessibilityIdentifier("projectEdit.chapter.cost.add")
                    }
                } footer: {
                    if let errorKey { ChapterRuntimeErrorFooter(key: errorKey) } else { Text("contentGaps.cost.footer") }
                }
                .disabled(!model.fullEdit)
            }
        }
        .navigationTitle(Text("contentGaps.cost.title"))
        .navigationBarTitleDisplayMode(.inline)
    }

    @Environment(\.locale) private var locale

    private func statName(_ stat: ProjectEditRuntimeStats.Stat) -> String {
        let name = ProjectEditRuntimeStats.name(stat, in: model.draft)
        return name.isEmpty ? appLocalized(String.LocalizationValue(stat.labelKey), locale: locale) : name
    }

    private func apply(_ costs: [ProjectEditChapterRuntime.Cost], index: Int) {
        do {
            model.draft = try ProjectEditChapterRuntime.settingCosts(costs, chapterIndex: index, in: model.draft)
            errorKey = nil
        } catch ProjectEditChapterRuntimeError.refused(let key) {
            errorKey = key
        } catch {
            errorKey = ProjectEditChapterRuntime.Copy.unreadable
        }
    }
}

// MARK: - 互斥选项

@MainActor private struct ProjectEditChapterExclusiveEditor: View {
    @ObservedObject var model: ProjectEditModel
    let chapterID: String
    /// Groups being built: a group needs 2 nodes before it can be saved (MP keeps the half-built group on screen too).
    @State private var groups: [[Int]] = []
    @State private var loaded = false
    @State private var errorKey: String?

    private var index: Int? { model.draft.chapters.firstIndex { $0.id == chapterID } }

    var body: some View {
        DiscoverLiquidForm {
            if let index {
                let nodes = ProjectEditChapterRuntime.savedNodes(in: model.draft, chapterIndex: index)
                ForEach(Array(groups.enumerated()), id: \.offset) { offset, group in
                    Section {
                        ForEach(nodes) { node in
                            Toggle(isOn: Binding(get: { group.contains(node.id) }, set: { on in
                                toggle(node.id, on: on, group: offset, index: index)
                            })) {
                                if node.name.isEmpty { Text("contentGaps.exclusive.unnamedNode \(node.id)") } else { Text(verbatim: node.name) }
                            }
                        }
                        Button(role: .destructive) {
                            groups.remove(at: offset); save(index: index)
                        } label: {
                            Text("contentGaps.common.remove")
                        }
                    } header: {
                        Text("contentGaps.exclusive.group \(offset + 1)")
                    }
                }
                Section {
                    Button {
                        if nodes.count < 2 { errorKey = ProjectEditChapterRuntime.Copy.groupTooSmall; return }
                        groups.append([])
                    } label: {
                        Label("contentGaps.exclusive.add", systemImage: "plus")
                    }
                    .accessibilityIdentifier("projectEdit.chapter.exclusive.add")
                } footer: {
                    if let errorKey { ChapterRuntimeErrorFooter(key: errorKey) } else { Text("contentGaps.exclusive.footer") }
                }
            }
        }
        .disabled(!model.fullEdit)
        .navigationTitle(Text("contentGaps.exclusive.title"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            guard !loaded, let index else { return }
            groups = ProjectEditChapterRuntime.exclusiveGroups(in: model.draft, chapterIndex: index)
            loaded = true
        }
    }

    private func toggle(_ id: Int, on: Bool, group: Int, index: Int) {
        guard groups.indices.contains(group) else { return }
        if on {
            if groups.enumerated().contains(where: { $0.offset != group && $0.element.contains(id) }) {
                errorKey = ProjectEditChapterRuntime.Copy.groupOverlap; return
            }
            groups[group].append(id)
        } else {
            groups[group].removeAll { $0 == id }
        }
        save(index: index)
    }

    /// Saves the complete groups; a group still below 2 nodes waits on screen with the reason under it.
    private func save(index: Int) {
        let complete = groups.filter { $0.count >= 2 }
        do {
            model.draft = try ProjectEditChapterRuntime.settingExclusiveGroups(complete, chapterIndex: index, in: model.draft)
            errorKey = complete.count == groups.count ? nil : ProjectEditChapterRuntime.Copy.groupTooSmall
        } catch ProjectEditChapterRuntimeError.refused(let key) {
            errorKey = key
        } catch {
            errorKey = ProjectEditChapterRuntime.Copy.unreadable
        }
    }
}

// MARK: - 背包

@MainActor private struct ProjectEditChapterBackpackEditor: View {
    @ObservedObject var model: ProjectEditModel
    let chapterID: String
    @State private var errorKey: String?

    private var index: Int? { model.draft.chapters.firstIndex { $0.id == chapterID } }

    var body: some View {
        DiscoverLiquidForm {
            let bag = ProjectEditChapterRuntime.backpack(in: model.draft)
            let items = ProjectEditChapterRuntime.items(in: model.draft)
            Section {
                Stepper(value: Binding(get: { bag.capacity }, set: { value in
                    var next = bag; next.capacity = value; applyBag(next)
                }), in: (items.isEmpty ? 0 : 1)...ProjectEditChapterRuntime.capacityRange.upperBound) {
                    LabeledContent {
                        Text(bag.capacity, format: .number).monospacedDigit()
                    } label: {
                        Text("contentGaps.bag.capacity")
                    }
                }
                Toggle("contentGaps.bag.allowDiscard", isOn: Binding(get: { bag.allowDiscard }, set: { value in
                    var next = bag; next.allowDiscard = value; applyBag(next)
                }))
            } header: {
                Text("contentGaps.bag.theme")
            } footer: {
                Text("contentGaps.bag.themeFooter")
            }
            if let index {
                if items.isEmpty {
                    Section { Text("contentGaps.bag.empty").foregroundStyle(CYDS.Tone.text2) }
                }
                ForEach(items) { item in
                    let grant = ProjectEditChapterRuntime.grant(itemID: item.id, in: model.draft, chapterIndex: index)
                    Section {
                        Picker(selection: Binding(get: { grant.timing }, set: { timing in
                            applyGrant(.init(timing: timing, quantity: grant.quantity), item: item.id, index: index)
                        })) {
                            Text("contentGaps.bag.timing.off").tag(ProjectEditChapterRuntime.GrantTiming.off)
                            Text("contentGaps.bag.timing.start").tag(ProjectEditChapterRuntime.GrantTiming.start)
                            Text("contentGaps.bag.timing.end").tag(ProjectEditChapterRuntime.GrantTiming.end)
                        } label: {
                            Text("contentGaps.bag.timing")
                        }
                        if grant.timing != .off {
                            Stepper(value: Binding(get: { grant.quantity }, set: { value in
                                applyGrant(.init(timing: grant.timing, quantity: value), item: item.id, index: index)
                            }), in: ProjectEditChapterRuntime.grantQuantityRange) {
                                LabeledContent {
                                    Text(grant.quantity, format: .number).monospacedDigit()
                                } label: {
                                    Text("contentGaps.bag.quantity")
                                }
                            }
                        }
                    } header: {
                        HStack(spacing: CYDS.Space.x1) {
                            chapterRuntimeItemLabel(item)
                            if item.kind == "MEDAL" { Text("contentGaps.bag.badge") }
                        }
                    }
                }
            }
            if errorKey != nil {
                Section { EmptyView() } footer: { ChapterRuntimeErrorFooter(key: errorKey) }
            }
        }
        .disabled(!model.fullEdit)
        .navigationTitle(Text("contentGaps.bag.title"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func applyBag(_ bag: ProjectEditChapterRuntime.Backpack) {
        run { try ProjectEditChapterRuntime.settingBackpack(bag, in: model.draft) }
    }

    private func applyGrant(_ grant: ProjectEditChapterRuntime.Grant, item: String, index: Int) {
        run { try ProjectEditChapterRuntime.settingGrant(grant, itemID: item, chapterIndex: index, in: model.draft) }
    }

    private func run(_ change: () throws -> ProjectEditDraft) {
        do {
            model.draft = try change()
            errorKey = nil
        } catch ProjectEditChapterRuntimeError.refused(let key) {
            errorKey = key
        } catch {
            errorKey = ProjectEditChapterRuntime.Copy.unreadable
        }
    }
}

// MARK: - 途中彩蛋

@MainActor private struct ProjectEditChapterEggsEditor: View {
    @ObservedObject var model: ProjectEditModel
    let chapterID: String
    @State private var errorKey: String?

    private var index: Int? { model.draft.chapters.firstIndex { $0.id == chapterID } }

    var body: some View {
        DiscoverLiquidForm {
            if let index {
                let eggs = ProjectEditChapterRuntime.eggs(in: model.draft, chapterIndex: index)
                let items = ProjectEditChapterRuntime.items(in: model.draft)
                ForEach(Array(eggs.enumerated()), id: \.element.id) { offset, egg in
                    Section {
                        TextField("contentGaps.eggs.name", text: Binding(get: { egg.name }, set: { value in
                            var next = eggs; next[offset].name = value; apply(next, index: index)
                        }))
                        TextField("contentGaps.eggs.content", text: Binding(get: { egg.content }, set: { value in
                            var next = eggs; next[offset].content = value; apply(next, index: index)
                        }), axis: .vertical)
                        .lineLimit(2...6)
                        Picker(selection: Binding(get: { egg.trigger }, set: { value in
                            var next = eggs; next[offset].trigger = value; apply(next, index: index)
                        })) {
                            Text("contentGaps.eggs.trigger.time").tag(ProjectEditChapterRuntime.EggTrigger.time)
                            Text("contentGaps.eggs.trigger.steps").tag(ProjectEditChapterRuntime.EggTrigger.steps)
                        } label: {
                            Text("contentGaps.eggs.trigger")
                        }
                        Stepper(value: Binding(get: { egg.threshold }, set: { value in
                            var next = eggs; next[offset].threshold = value; apply(next, index: index)
                        }), in: ProjectEditChapterRuntime.eggThresholdRange, step: egg.trigger == .steps ? 100 : 1) {
                            LabeledContent {
                                if egg.trigger == .steps {
                                    Text("contentGaps.eggs.threshold.steps \(egg.threshold)").monospacedDigit()
                                } else {
                                    Text("contentGaps.eggs.threshold.minutes \(egg.threshold)").monospacedDigit()
                                }
                            } label: {
                                Text("contentGaps.eggs.threshold")
                            }
                        }
                        ForEach(Array(egg.rewards.enumerated()), id: \.offset) { rewardOffset, reward in
                            Picker(selection: Binding(get: { reward.itemID }, set: { value in
                                var next = eggs; next[offset].rewards[rewardOffset].itemID = value; apply(next, index: index)
                            })) {
                                Text("contentGaps.eggs.pickReward").tag("")
                                ForEach(items) { item in chapterRuntimeItemLabel(item).tag(item.id) }
                            } label: {
                                Text("contentGaps.eggs.reward")
                            }
                            Stepper(value: Binding(get: { reward.quantity }, set: { value in
                                var next = eggs; next[offset].rewards[rewardOffset].quantity = value; apply(next, index: index)
                            }), in: ProjectEditChapterRuntime.grantQuantityRange) {
                                LabeledContent {
                                    Text(reward.quantity, format: .number).monospacedDigit()
                                } label: {
                                    Text("contentGaps.bag.quantity")
                                }
                            }
                            .swipeActions {
                                Button(role: .destructive) {
                                    var next = eggs; next[offset].rewards.remove(at: rewardOffset); apply(next, index: index)
                                } label: {
                                    Text("contentGaps.common.remove")
                                }
                            }
                        }
                        if !items.isEmpty {
                            Button {
                                var next = eggs; next[offset].rewards.append(.init()); apply(next, index: index)
                            } label: {
                                Label("contentGaps.eggs.addReward", systemImage: "plus")
                            }
                        }
                        Button(role: .destructive) {
                            var next = eggs; next.remove(at: offset); apply(next, index: index)
                        } label: {
                            Text("contentGaps.eggs.remove")
                        }
                    } header: {
                        Text("contentGaps.eggs.item \(offset + 1)")
                    }
                }
                Section {
                    Button {
                        apply(eggs + [ProjectEditChapterRuntime.Egg.new()], index: index)
                    } label: {
                        Label("contentGaps.eggs.add", systemImage: "plus")
                    }
                    .accessibilityIdentifier("projectEdit.chapter.eggs.add")
                } footer: {
                    if let key = errorKey ?? ProjectEditChapterRuntime.eggIssue(eggs, in: model.draft) {
                        ChapterRuntimeErrorFooter(key: key)
                    } else {
                        Text("contentGaps.eggs.footer")
                    }
                }
            }
        }
        .disabled(!model.fullEdit)
        .navigationTitle(Text("contentGaps.eggs.title"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func apply(_ eggs: [ProjectEditChapterRuntime.Egg], index: Int) {
        do {
            model.draft = try ProjectEditChapterRuntime.settingEggs(eggs, chapterIndex: index, in: model.draft)
            errorKey = nil
        } catch ProjectEditChapterRuntimeError.refused(let key) {
            errorKey = key
        } catch {
            errorKey = ProjectEditChapterRuntime.Copy.unreadable
        }
    }
}
