import SwiftUI

/// mp-publish-b: MP pages/publish/temp/index.wxml:1090-1132 结果反馈 (owner 2026-10-22), r5-editor.js
/// `feedbackSteps` / `feedbackRows` / `afterLabel` / `toggleOutcomeFeedback` / `inputOutcomeReply`.
/// Order as in the MP card: the three numbered steps → 成功反馈 (完成反馈 for one-shot games) and 失败反馈, each a
/// switch that reveals its text → 每个结果单独回复 (one row per option / card / coin side / die face).
/// Writes go through `TemplateR5Authoring.replacing`, the same `outcomeRules` contract the server validates.
/// The MP image grid and the 消耗与效果 half sheet are shown as read-only counts here (see the receipt).
@MainActor struct TemplateAuthoringOutcomeFeedbackSection: View {
    @ObservedObject var model: TemplateAuthoringModel
    @Environment(\.locale) private var locale
    @State private var openPass = false
    @State private var openFail = false
    @State private var clearKey: String?

    static let firstSteps: Set<String> = ["coinFlip", "check", "estimate", "pricePair", "hiddenObject", "random", "predict",
                                          "blindTaste", "sort", "match", "classify", "photoCheck", "steps", "reaction",
                                          "ballShake", "quietHold", "compass", "shout", "countdown", "stopwatch", "typeIn"]

    private var advanced: TemplateAdvancedDraft { model.draft.advanced }
    /// MP r5-editor.js:31: rows exist only for one selected main game; 猜预测 without a settling merchant and
    /// without saved `outcomeRules` gets no 结果反馈 (第十一轮 g4 第 5 项).
    private var mainSection: String? {
        let mains = TemplateR5Authoring.main(advanced)
        guard mains.count == 1, let key = mains.first else { return nil }
        if key == "predict" && advanced.value["outcomeRules"] == nil { return nil }
        return key
    }
    private var isOnce: Bool { TemplateR5Authoring.completionOnly(advanced) }
    private var allRows: [TemplateR5Authoring.Row] { TemplateR5Authoring.rows(advanced) }
    private var outcomeRows: [TemplateR5Authoring.Row] { allRows.filter { $0.address.id.hasPrefix("outcomeRules.") } }
    private var optionRows: [TemplateR5Authoring.Row] { allRows.filter { !$0.address.id.hasPrefix("outcomeRules.") } }

    private func firstStepKey(_ section: String) -> String {
        if section == "qa" {
            let mode = advanced.value["qa"]?.object?["mode"]?.string ?? ""
            if mode == "PICK" { return "qaPick" }
            if mode == "SHOT" { return "qaShot" }
            return "qaType"
        }
        if section == "diceRoll" { return advanced.diceMode == "d20" ? "check" : "diceRoll" }
        return Self.firstSteps.contains(section) ? section : "other"
    }
    private func outcomeKey(_ row: TemplateR5Authoring.Row) -> String {
        row.address.id == "outcomeRules.pass" ? "pass" : "fail"
    }
    /// MP feedbackRows label: 完成反馈 (one-shot) / 成功反馈 / 失败反馈.
    private func labelKey(_ key: String) -> String {
        if key == "fail" { return "templateAuthor.feedback.fail" }
        return isOnce ? "templateAuthor.feedback.passOnce" : "templateAuthor.feedback.pass"
    }
    private func isOpen(_ key: String) -> Bool { key == "pass" ? openPass : openFail }
    private func setOpen(_ key: String, _ on: Bool) {
        if key == "pass" { openPass = on } else { openFail = on }
    }
    private func value(for address: TemplateR5Authoring.Address) -> [String: TemplateAuthoringJSON] {
        allRows.first(where: { $0.address == address })?.value ?? [:]
    }
    static func hasContent(_ row: [String: TemplateAuthoringJSON]) -> Bool {
        if let reply = row["reply"]?.string, !reply.isEmpty { return true }
        if let images = row["images"]?.array, !images.isEmpty { return true }
        if let costs = row["costs"]?.array, !costs.isEmpty { return true }
        if let effects = row["effects"]?.array, !effects.isEmpty { return true }
        return row["nextStepId"] != nil
    }
    static func itemCount(_ row: [String: TemplateAuthoringJSON]) -> Int {
        (row["costs"]?.array?.count ?? 0) + (row["effects"]?.array?.count ?? 0)
    }
    static func imageCount(_ row: [String: TemplateAuthoringJSON]) -> Int { row["images"]?.array?.count ?? 0 }

    static func write(_ model: TemplateAuthoringModel, at address: TemplateR5Authoring.Address,
                      _ edit: (inout [String: TemplateAuthoringJSON]) -> Void) {
        guard model.canEdit else { return }
        var draft = model.draft
        var row = TemplateR5Authoring.rows(draft.advanced).first(where: { $0.address == address })?.value ?? [:]
        edit(&row)
        guard let next = try? TemplateR5Authoring.replacing(row, at: address, in: draft.advanced) else { return }
        draft.advanced = next
        model.draft = draft
        model.changed()
    }
    static func replyBinding(_ model: TemplateAuthoringModel, at address: TemplateR5Authoring.Address) -> Binding<String> {
        Binding(get: {
            TemplateR5Authoring.rows(model.draft.advanced).first(where: { $0.address == address })?.value["reply"]?.string ?? ""
        }, set: { text in
            // MP maxlength="2000" on the reply textarea.
            let trimmed = String(text.prefix(2000))
            write(model, at: address) { row in
                if trimmed.isEmpty { row["reply"] = nil } else { row["reply"] = .string(trimmed) }
            }
        })
    }
    private func toggleBinding(_ row: TemplateR5Authoring.Row) -> Binding<Bool> {
        let key = outcomeKey(row)
        let address = row.address
        return Binding(get: {
            Self.hasContent(value(for: address)) || isOpen(key)
        }, set: { on in
            if on { setOpen(key, true); return }
            // MP toggleOutcomeFeedback: switching off a row with content asks first, then clears every field.
            if Self.hasContent(value(for: address)) { clearKey = key } else { setOpen(key, false) }
        })
    }
    private var clearPresented: Binding<Bool> {
        Binding(get: { clearKey != nil }, set: { if !$0 { clearKey = nil } })
    }
    private func clear(_ key: String) {
        Self.write(model, at: .outcome(key)) { row in row = [:] }
        setOpen(key, false)
        clearKey = nil
    }

    var body: some View {
        if let section = mainSection {
            let cardShape = RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
            VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                Text("templateAuthor.feedback.title")
                    .cyText(.cardTitle)
                    .foregroundStyle(CYDS.Tone.text)
                    .accessibilityAddTraits(.isHeader)
                stepRow(1, Text(LocalizedStringKey("templateAuthor.feedback.first." + firstStepKey(section))))
                stepRow(2, Text(isOnce ? "templateAuthor.feedback.step2.once" : "templateAuthor.feedback.step2"))
                stepRow(3, Text(isOnce ? "templateAuthor.feedback.step3.once" : "templateAuthor.feedback.step3"))
                ForEach(outcomeRows) { row in
                    feedbackRow(row)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(CYDS.Space.x4)
            .background(CYDS.Tone.card, in: cardShape)
            .overlay(cardShape.strokeBorder(CYDS.Tone.hairline.opacity(0.35), lineWidth: CYDS.Size.hairline))
            .cyRevolutConfirmModal(
                isPresented: clearPresented,
                title: appLocalized(String.LocalizationValue(stringLiteral: labelKey(clearKey ?? "pass") + ".clearTitle"), locale: locale),
                message: appLocalized("templateAuthor.feedback.clear.message", locale: locale),
                primaryTitle: appLocalized("templateAuthor.feedback.clear.confirm", locale: locale),
                secondaryTitle: appLocalized("templateAuthor.cancel", locale: locale),
                onPrimary: {
                    if let key = clearKey { clear(key) }
                },
                onSecondary: {
                    clearKey = nil
                }
            )
            .disabled(!model.canEdit)
            .accessibilityIdentifier("templateAuthor.feedback")
            if !optionRows.isEmpty {
                VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                    Text("templateAuthor.feedback.perOption")
                        .cyText(.cardTitle)
                        .foregroundStyle(CYDS.Tone.text)
                        .accessibilityAddTraits(.isHeader)
                    ForEach(optionRows) { row in
                        optionRow(row)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(CYDS.Space.x4)
                .background(CYDS.Tone.card, in: cardShape)
                .overlay(cardShape.strokeBorder(CYDS.Tone.hairline.opacity(0.35), lineWidth: CYDS.Size.hairline))
                .disabled(!model.canEdit)
            }
        }
    }

    private func stepRow(_ number: Int, _ text: Text) -> some View {
        Label {
            text
                .cyText(.bodyCompact)
                .foregroundStyle(CYDS.Tone.text)
        } icon: {
            Image(systemName: "\(number).circle.fill")
                .foregroundStyle(CYDS.Tone.text)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func feedbackRow(_ row: TemplateR5Authoring.Row) -> some View {
        let key = outcomeKey(row)
        let label = labelKey(key)
        Toggle(LocalizedStringKey(label), isOn: toggleBinding(row))
            .cyText(.body)
            .foregroundStyle(CYDS.Tone.text)
            .disabled(row.issue != nil)
            .accessibilityIdentifier("templateAuthor.feedback." + key)
        if row.issue == nil && (Self.hasContent(row.value) || isOpen(key)) {
            TextField(text: Self.replyBinding(model, at: row.address), prompt: Text(LocalizedStringKey(label + ".prompt")), axis: .vertical) {
                Text(LocalizedStringKey(label))
            }
            .cyText(.body)
            .foregroundStyle(CYDS.Tone.text)
            .lineLimit(2...8)
            .padding(.horizontal, CYDS.Space.x3)
            .padding(.vertical, CYDS.Space.x2)
            .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
            .accessibilityIdentifier("templateAuthor.feedback." + key + ".reply")
            TemplateOutcomeFeedbackCounts(value: row.value)
        }
    }

    /// MP afterLabel: 选「…」之后 / 抽到「…」之后 / 正面之后 · 反面之后 / 掷到 N 之后.
    static func optionTitle(_ row: TemplateR5Authoring.Row) -> Text {
        switch row.address {
        case .option(let section, _, _, _):
            if section == "random" { return Text("templateAuthor.feedback.after.drew \(row.title)") }
            return Text("templateAuthor.feedback.after.picked \(row.title)")
        case .coin(let side):
            return Text(side == "heads" ? "templateAuthor.feedback.after.heads" : "templateAuthor.feedback.after.tails")
        case .face(let index):
            return Text("templateAuthor.feedback.after.face \(index + 1)")
        case .outcome:
            return Text(verbatim: row.title)
        }
    }
    /// MP outcome-after.js `localReason`.
    private func reasonKey(_ row: TemplateR5Authoring.Row) -> String? {
        guard let issue = row.issue else { return nil }
        if issue == "identity" { return "templateAuthor.feedback.reason.identity" }
        switch row.address {
        case .option(let section, _, _, _):
            return section == "random" ? "templateAuthor.feedback.reason.multiDraw" : "templateAuthor.feedback.reason.multiPick"
        default:
            return "templateAuthor.feedback.reason.diceForm"
        }
    }

    @ViewBuilder private func optionRow(_ row: TemplateR5Authoring.Row) -> some View {
        if let reason = reasonKey(row) {
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                Self.optionTitle(row)
                    .cyText(.body)
                    .foregroundStyle(CYDS.Tone.text2)
                Text(LocalizedStringKey(reason))
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text2)
            }
            .accessibilityElement(children: .combine)
        } else {
            NavigationLink {
                TemplateOutcomeOptionReplyPage(model: model, address: row.address, title: Self.optionTitle(row))
            } label: {
                HStack(spacing: CYDS.Space.x2) {
                    VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                        Self.optionTitle(row)
                            .cyText(.body)
                            .foregroundStyle(CYDS.Tone.text)
                        optionSummary(row.value)
                            .cyText(.caption)
                            .foregroundStyle(CYDS.Tone.text2)
                            .lineLimit(2)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .cyText(.caption, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.text3)
                        .accessibilityHidden(true)
                }
                .padding(.vertical, CYDS.Space.x1)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("templateAuthor.feedback.option." + row.id)
        }
    }
    /// MP r5-editor.js `summary`: the reply, or 无额外处理.
    private func optionSummary(_ value: [String: TemplateAuthoringJSON]) -> Text {
        if let reply = value["reply"]?.string, !reply.isEmpty { return Text(verbatim: reply) }
        let count = Self.itemCount(value)
        if count > 0 { return Text("templateAuthor.feedback.items \(count)") }
        return Text("templateAuthor.feedback.none")
    }
}

/// MP pgrid (配图, at most 3) and 消耗与效果 row: shown as counts; editing them stays in the MP for now.
@MainActor struct TemplateOutcomeFeedbackCounts: View {
    let value: [String: TemplateAuthoringJSON]
    private var images: Int { TemplateAuthoringOutcomeFeedbackSection.imageCount(value) }
    private var items: Int { TemplateAuthoringOutcomeFeedbackSection.itemCount(value) }
    var body: some View {
        if images > 0 {
            LabeledContent("templateAuthor.feedback.images") {
                Text(verbatim: "\(images)/3")
            }
        }
        LabeledContent("templateAuthor.feedback.costsEffects") {
            Text("templateAuthor.feedback.items \(items)")
        }
    }
}

/// MP 每个结果单独回复 row → `openAfterSheet`: one pushed page per option with its reply.
@MainActor struct TemplateOutcomeOptionReplyPage: View {
    @ObservedObject var model: TemplateAuthoringModel
    let address: TemplateR5Authoring.Address
    let title: Text
    private var value: [String: TemplateAuthoringJSON] {
        TemplateR5Authoring.rows(model.draft.advanced).first(where: { $0.address == address })?.value ?? [:]
    }
    var body: some View {
        Form {
            Section {
                TextField(text: TemplateAuthoringOutcomeFeedbackSection.replyBinding(model, at: address),
                          prompt: Text("templateAuthor.feedback.option.prompt"), axis: .vertical) {
                    Text("templateAuthor.feedback.option.reply")
                }
                .lineLimit(3...10)
                .accessibilityIdentifier("templateAuthor.feedback.option.reply")
                TemplateOutcomeFeedbackCounts(value: value)
            } header: {
                title
            }
            .listRowBackground(CYDS.Tone.card)
        }
        .scrollContentBackground(.hidden)
        .background(CYDS.Tone.bg)
        .cyTransparentEdgeNav()
        .disabled(!model.canEdit)
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
