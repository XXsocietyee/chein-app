import SwiftUI

@MainActor struct JourneyNarrativeView: View {
    /// a11y-dt r3: the found-count ring grows with Dynamic Type (capped so the n / total column keeps room beside it).
    @ScaledMetric(relativeTo: .title) private var progressRing: CGFloat = 88
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Bindable var model: JourneyNarrativeCoordinator
    var imageReader: (any RetainedPublicImageReading)? = nil
    var makeAudio: (@MainActor () -> PlatformAudioPlayback)? = nil
    var mediaScope = UUID()
    var onChanged: (() async -> Void)? = nil
    /// MP play-topbar.js `openJourneyRewards`: station names for the 各站奖励 rows (`names[nodeId]`).
    var nodeNames: [Int: String] = [:]
    var body: some View {
        List {
            CYCoverHeaderSection(LocalizedStringKey(model.query.titleKey), symbol: "book.closed.fill", seed: model.query.key)
            if model.busy { CYSkeleton(label: "journey.working").listRowBackground(Color.clear) }
            if let issue = model.issue, model.document == nil, !model.busy {
                failureState(issue)
            } else if let issue = model.issue {
                inlineIssue(LocalizedStringKey(issue), identifier: "journey.record.error", retry: Self.refreshable(issue))
            }
            if !model.pending.isEmpty { inlineIssue("journey.record.unknown", identifier: "journey.record.pending", retry: true) }
            if let receipt = model.receipt {
                Section("journey.record.answer") { Text(verbatim: receipt.question); Text(verbatim: receipt.answer) }
            }
            if let dialogueReceipt = model.dialogueReceipt {
                Section("journey.record.dialogue") {
                    Text(verbatim: dialogueReceipt.reply)
                    if let relation = dialogueReceipt.relation { relationRow(relation) }
                    effectRows(dialogueReceipt.effects)
                }
            }
            if let document = model.document { content(document) }
        }.cyGroupedSurface()
        .navigationTitle(LocalizedStringKey(model.query.titleKey)).navigationBarTitleDisplayMode(.inline).privacySensitive()
        .accessibilityIdentifier("journey.record." + model.query.key)
        .task(id: model.identity) { await model.load() }
        .refreshable { await model.load() }
        .onDisappear { model.dismiss() }
        .onChange(of: model.acknowledgedRevision) { _, _ in Task { await onChanged?() } }
        .cySheet(item: Binding(get: { model.review }, set: { if $0 == nil && model.review != nil { model.cancelReview() } })) { review in
            NavigationStack {
                Form {
                    Text(verbatim: review.question.question)
                    Text("journey.record.askImpact")
                    Button("journey.confirm") { Task { await model.confirm(review) } }.disabled(model.busy)
                        .accessibilityIdentifier("journey.record.confirm")
                }.cyGroupedSurface().navigationTitle("journey.record.questions").navigationBarTitleDisplayMode(.inline)
                    .toolbar { ToolbarItem(placement: .cancellationAction) { Button("journey.cancel") { model.cancelReview() }.disabled(model.busy) } }
            }.interactiveDismissDisabled(model.busy)
        }
        .cyDomainScreen(.player)
    }
    /// mp-states r3: issues that the server record can answer get their own 刷新记录 (MP cy-inline-error 确认重试).
    static func refreshable(_ issue: String) -> Bool {
        issue != "journey.record.disabled" && issue != "journey.record.unavailableAction"
    }
    /// mp-states r3: MP theme-backpack cy-inline-error 确认重试 when the record can't be read: one state with its own action
    /// (no loose refresh row); turned off → one state with no action.
    @ViewBuilder private func failureState(_ issue: String) -> some View {
        if Self.refreshable(issue) {
            ContentUnavailableView {
                Label("mp.common.loadFailed", systemImage: "exclamationmark.triangle")
                    .accessibilityIdentifier("journey.record.error")
            } description: {
                Text(LocalizedStringKey(issue))
            } actions: { CYStateActions {
                Button("action.retry") { Task { await model.load() } }
                    .buttonStyle(.borderedProminent)
                    .disabled(!model.available)
                    .accessibilityIdentifier("journey.record.refresh")
            } }
            .listRowBackground(Color.clear)
        } else {
            ContentUnavailableView {
                Label(LocalizedStringKey(issue), systemImage: "book.closed")
                    .accessibilityIdentifier("journey.record.error")
            }
            .listRowBackground(Color.clear)
        }
    }
    /// An action result that needs the server record again, with 刷新记录 beside its sentence.
    @ViewBuilder private func inlineIssue(_ key: LocalizedStringKey, identifier: String, retry: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label { Text(key) } icon: { Image(systemName: "exclamationmark.circle").foregroundStyle(CYColor.warningText) }
                .accessibilityIdentifier(identifier)
            if retry {
                Button("journey.record.refresh") { Task { await model.load() } }
                    .buttonStyle(.bordered)
                    .disabled(model.busy || !model.available)
            }
        }
    }
    @ViewBuilder private func content(_ document: JourneyNarrativeDocument) -> some View {
        switch document {
        case .casebook(let value):
            // MP play-topbar.wxml 案件册: 发现 found / total (only when total > 0); 事实 / 人物 / 代价 / 日志, each only when it
            // has rows; all empty → one line 还没有记下什么.
            if value.total > 0 { progress(found: value.found, total: value.total, label: "journey.casebook.found") }
            if !value.facts.isEmpty {
                Section("journey.casebook.facts") { ForEach(Array(value.facts.enumerated()), id: \.offset) { _, text in Text(verbatim: text) } }
            }
            if !value.relations.isEmpty {
                Section("journey.casebook.relations") {
                    ForEach(Array(value.relations.enumerated()), id: \.offset) { _, item in
                        LabeledContent {
                            Text(LocalizedStringKey("journey.casebook.rel." + item.state))
                        } label: {
                            Text(verbatim: item.name ?? "")
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
            if !value.costs.isEmpty {
                Section("journey.casebook.costs") { ForEach(Array(value.costs.enumerated()), id: \.offset) { _, text in Text(verbatim: text) } }
            }
            if !value.log.isEmpty {
                Section("journey.casebook.log") {
                    ForEach(Array(value.log.enumerated()), id: \.offset) { _, item in
                        LabeledContent {
                            if let at = item.at { Text(Date(timeIntervalSince1970: Double(at) / 1000), format: .dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits)).monospacedDigit() }
                        } label: {
                            Text(verbatim: item.text)
                            if let delta = logDelta(item) { Text(verbatim: delta) }
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
            if value.facts.isEmpty && value.relations.isEmpty && value.costs.isEmpty && value.log.isEmpty {
                Text("journey.casebook.empty").foregroundStyle(.secondary).accessibilityIdentifier("journey.casebook.empty")
            }
        case .backpack(let items):
            // MP play-topbar.wxml 各站奖励: rows with a reward and status != none — station name (else the reward), the
            // reward under it, state 已领 / 待领取 / 完成后可领; none → 这个主题没有站点奖励.
            let rows = items.filter { ($0.reward?.isEmpty == false) && $0.status != "none" }
            if rows.isEmpty { Text("journey.rewards.empty").foregroundStyle(.secondary).accessibilityIdentifier("journey.rewards.empty") }
            ForEach(rows) { item in
                LabeledContent {
                    Text(LocalizedStringKey(item.status == "claimed" ? "journey.rewards.claimed" : (item.claimableAt != nil ? "journey.rewards.claimable" : "journey.rewards.afterDone")))
                } label: {
                    if let name = nodeNames[item.id], !name.isEmpty {
                        Text(verbatim: name)
                        Text(verbatim: item.reward ?? "")
                    } else {
                        Text(verbatim: item.reward ?? "")
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("journey.record.reward.\(item.id)")
            }
        case .stage(let value):
            lines("journey.record.changed", value.changed)
            if let open = value.open { Section("journey.record.next") { Text(verbatim: open) } }
            lines("journey.record.costs", value.costs)
            Section { if let hp = value.hp { LabeledContent("journey.hp", value: String(hp)) }; if let luck = value.luck { LabeledContent("journey.luck", value: String(luck)) } }
        case .ending(let value): ending(value)
        case .questions(let value):
            if let opener = value.opener { Text(verbatim: opener) }
            if let aside = value.aside { Text(verbatim: aside).foregroundStyle(.secondary) }
            if value.questions.isEmpty { Text("journey.record.empty") }
            ForEach(value.questions) { question in
                Section {
                    Text(verbatim: question.question).cyText(.cardTitle)
                    if question.asked {
                        if let answer = question.answer { Text(verbatim: answer) }
                    } else {
                        Button("journey.record.ask") { model.prepare(question.id) }
                            .buttonStyle(.bordered).controlSize(.large).disabled(!model.canAsk || model.pending.contains(question.id)).accessibilityIdentifier("journey.record.ask." + question.id)
                    }
                }
            }
            if !model.canAsk { Text("journey.record.actionGate").cyText(.bodyCompact) }
        }
    }
    /// MP play-topbar.js `delta`: 生命 +N · 运气 -N, zero parts left out.
    private func logDelta(_ item: JourneyRecordLog) -> String? {
        var parts: [String] = []
        if item.hpDelta != 0 { parts.append(appLocalized("journey.casebook.hp", locale: .current) + " " + (item.hpDelta > 0 ? "+" : "") + String(item.hpDelta)) }
        if item.luckDelta != 0 { parts.append(appLocalized("journey.casebook.luck", locale: .current) + " " + (item.luckDelta > 0 ? "+" : "") + String(item.luckDelta)) }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
    private func progress(found: Int, total: Int, label: LocalizedStringKey = "journey.record.discoveries") -> some View {
        // At accessibility sizes the count goes under the ring, so "12 / 20" keeps its size instead of shrinking.
        let layout: AnyLayout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYSpacing.sm))
            : AnyLayout(HStackLayout(spacing: CYSpacing.lg))
        return layout {
            CYProgressRing(progress: total > 0 ? Double(found) / Double(total) : nil, lineWidth: 9) {
                Text(verbatim: "\(found)").cyText(.dataXL).foregroundStyle(CYColor.textPrimary)
                    .minimumScaleFactor(0.5).lineLimit(1).padding(.horizontal, CYSpacing.xs)
            }.frame(width: min(progressRing, 132), height: min(progressRing, 132))
            VStack(alignment: .leading, spacing: CYSpacing.xs) {
                Text(verbatim: "\(found) / \(total)").accessibilityLabel(Text("a11y.value.ofTotal \(Int(found)) \(Int(total))")).cyText(.data2XL).foregroundStyle(CYColor.textPrimary)
                    .minimumScaleFactor(0.6).lineLimit(1)
                Text(label).cyText(.meta).foregroundStyle(CYColor.textTertiary)
            }
        }.accessibilityElement(children: .combine)
            .sensoryFeedback(.success, trigger: total > 0 && found == total)
    }
    private func lines(_ key: LocalizedStringKey, _ values: [String]) -> some View {
        Section(key) { if values.isEmpty { Text("journey.record.empty") }; ForEach(Array(values.enumerated()), id: \.offset) { _, text in Text(verbatim: text) } }
    }
    private func relations(_ values: [JourneyRecordRelation]) -> some View {
        Section("journey.record.relations") {
            if values.isEmpty { Text("journey.record.empty") }
            ForEach(Array(values.enumerated()), id: \.offset) { _, item in
                relationRow(item)
            }
        }
    }
    private func relationRow(_ item: JourneyRecordRelation) -> some View {
        VStack(alignment: .leading, spacing: CYSpacing.xs) {
            HStack(spacing: CYSpacing.sm) {
                if let name = item.name { Text(verbatim: name).cyText(.cardTitle) }
                Spacer(minLength: CYSpacing.xs)
                CYStatusChip(
                    LocalizedStringKey("journey.record.relation." + item.state),
                    tone: relationTone(item.state),
                    systemImage: relationSymbol(item.state)
                )
                .accessibilityIdentifier("journeyRelationBadge.\(item.state)")
            }
            if let line = item.line { Text(verbatim: line) }
        }
    }
    @ViewBuilder private func effectRows(_ effects: [JourneyDialogueEffect]) -> some View {
        ForEach(effects) { effect in
            HStack(spacing: CYSpacing.sm) {
                CYStatusChip(
                    verbatim: effectChipText(effect),
                    tone: effectTone(effect),
                    systemImage: effectSymbol(effect)
                )
                .accessibilityIdentifier("journeyEffectReceipt.\(effect.key)")
                if let label = effect.label, !label.isEmpty {
                    Text(verbatim: label).cyText(.meta).foregroundStyle(CYColor.textSecondary)
                }
            }
        }
    }
    private func relationTone(_ state: String) -> CYStatusTone {
        switch state { case "ally": return .success; case "guarded": return .warning; default: return .info }
    }
    private func relationSymbol(_ state: String) -> String {
        switch state { case "ally": return "heart.fill"; case "guarded": return "shield.fill"; default: return "person.2" }
    }
    private func effectChipText(_ effect: JourneyDialogueEffect) -> String {
        switch effect.type {
        case .inc:
            let delta = effect.delta ?? 0
            return delta > 0 ? "\(effect.key) +\(delta)" : "\(effect.key) \(delta)"
        case .addTag:
            return effect.key
        }
    }
    private func effectTone(_ effect: JourneyDialogueEffect) -> CYStatusTone {
        switch effect.type {
        case .inc: return (effect.delta ?? 0) >= 0 ? .success : .warning
        case .addTag: return .info
        }
    }
    private func effectSymbol(_ effect: JourneyDialogueEffect) -> String {
        switch effect.type {
        case .inc: return (effect.delta ?? 0) >= 0 ? "arrow.up.right.circle.fill" : "arrow.down.right.circle.fill"
        case .addTag: return "tag.fill"
        }
    }
    @ViewBuilder private func ending(_ value: JourneyEndingDocument) -> some View {
        if let title = value.title { CYHeroHeader(verbatim: title) }
        if let summary = value.summary { Text(verbatim: summary).cyText(.body).foregroundStyle(CYColor.textSecondary) }
        if let badge = value.badgeTitle { Section("journey.record.badge") { Text(verbatim: badge) } }
        progress(found: value.found, total: value.total)
        relations(value.epilogues); lines("journey.record.exhibits", value.exhibits); lines("journey.record.costs", value.costs)
        Section("journey.record.archive") {
            ForEach(Array(value.identity.enumerated()), id: \.offset) { _, item in LabeledContent { Text(verbatim: item.text ?? "") } label: { Text(verbatim: item.title) } }
            ForEach(Array(value.notes.enumerated()), id: \.offset) { _, item in VStack(alignment: .leading) { Text(verbatim: item.title).cyText(.cardTitle); Text(verbatim: item.text ?? "") } }
            ForEach(Array(value.photos.enumerated()), id: \.offset) { _, item in
                if let url = item.text { photo(url, title: item.title) }
            }
        }
        if value.chapter.object != nil { JourneyEndingChapterView(raw: value.chapter, imageReader: imageReader, makeAudio: makeAudio, mediaScope: mediaScope) }
    }
    @ViewBuilder private func photo(_ url: String, title: String) -> some View {
        if !title.isEmpty { Text(verbatim: title) }
        if let imageReader { RetainedPublicReviewImages(urls: [url], reader: imageReader) }
        else { Label("journey.record.mediaGate", systemImage: "photo") }
    }
}

/// Only server-projected ending blocks are accepted here. Never evaluate creator
/// conditions or expose internal variables/tags in a player ending.
@MainActor private struct JourneyEndingChapterView: View {
    let raw: PlayWireValue
    let imageReader: (any RetainedPublicImageReading)?
    let makeAudio: (@MainActor () -> PlatformAudioPlayback)?
    let mediaScope: UUID
    @State private var audioURL: String?
    var body: some View {
        Section("journey.record.endingChapter") {
            if let title = raw["name"].text { Text(verbatim: title).cyText(.cardTitle) }
            ForEach(Array((raw["blocks"].array ?? []).enumerated()), id: \.offset) { _, block in
                switch block["type"].text {
                case "text" where block["optional"].bool == true:
                    let paragraphs = (block["content"].text ?? "").components(separatedBy: .newlines).compactMap { line -> String? in
                        let line = line.trimmingCharacters(in: .whitespacesAndNewlines)
                        return line.isEmpty ? nil : line
                    }
                    if !paragraphs.isEmpty {
                        ChapterOptionalReadingCard(subtitle: block["who"].text, paragraphs: paragraphs)
                    }
                case "text", "voice", "reveal":
                    if let who = block["who"].text { Text(verbatim: who).cyText(.meta) }
                    if let content = block["content"].text { Text(verbatim: content) }
                case "image": if let url = block["url"].text { image(url) }
                case "audio": if let url = block["url"].text { Button("chapterStory.listen") { audioURL = url } }
                case "dream":
                    if let title = block["title"].text { Text(verbatim: title).cyText(.cardTitle) }
                    ForEach(Array((block["images"].array ?? []).enumerated()), id: \.offset) { _, item in
                        if let url = item["url"].text { image(url) }; if let line = item["line"].text { Text(verbatim: line) }
                    }
                default: EmptyView()
                }
            }
            if audioURL != nil { PlatformAudioHost(rawURL: audioURL, scope: mediaScope, makeModel: makeAudio) }
        }.onDisappear { audioURL = nil }
    }
    @ViewBuilder private func image(_ url: String) -> some View {
        if let imageReader { RetainedPublicReviewImages(urls: [url], reader: imageReader) }
        else { Label("journey.record.mediaGate", systemImage: "photo") }
    }
}
