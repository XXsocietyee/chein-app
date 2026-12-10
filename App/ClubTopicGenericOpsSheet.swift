import SwiftUI

/// CLB-G13a (MP topic-detail index.wxml:212-236, director.js openGenericOps / inputGenericOps / confirmGenericOps,
/// utils/generic-director-ops.js): one 通用玩法 action in a half sheet. The fields come from `PlaySharedRunOps.fields`,
/// the footer says 时间为北京时间 and lists the manual ledger rows (MANUAL_* / STAFF_MANUAL_SIGN read `shared/export`
/// first, and fill the hashes or the next sequence), the toolbar is 取消 / 确认并提交, and the confirm alert copy is
/// MP `showDirectorModal` (此操作不可撤销 or 将按本局规则核验并应用本次操作。 + 原因). Submit goes through
/// `popupCloseActions.submitSharedRunAction` (`POST /api/game/session/command`). QUEST_GUIDE (and a signed QUEST_GUIDE)
/// adds the MP `guideFields` answer rows over `control.guideTasks`; questKey becomes a picker of the task keys.
struct ClubTopicGenericOpsSelection: Identifiable, Equatable {
    let action: String
    var id: String { action }
}

@MainActor struct ClubTopicGenericOpsSheet: View {
    let activityID: Int
    let action: String
    /// The `shared/control` snapshot the action row was offered from.
    let control: PlayWireValue
    let writeLocked: Bool
    let onSubmitted: () -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.playerGapService) private var service
    @Environment(\.popupCloseActions) private var actions
    @State private var draft: [String: String] = [:]
    @State private var failure: PlaySharedRunOps.Failure?
    @State private var notice: LocalizedStringKey?
    @State private var serverMessage: String?
    @State private var ledger: [PlaySharedRunOps.LedgerRow] = []
    @State private var pendingPayload: [String: PlayWireValue]?
    @State private var confirming = false
    @State private var busy = false
    @Environment(\.locale) private var locale

    private static let beijing = TimeZone(identifier: "Asia/Shanghai") ?? .current
    private var revision: Int? { control["revision"].integer }
    private var epoch: Int? { control["run"]["authorityEpoch"].integer }
    private var fields: [PlaySharedRunOps.Field] { PlaySharedRunOps.fields(action: action, draft: draft, control: control) }
    private var title: LocalizedStringKey { LocalizedStringKey("club.topic.genericOps.action." + action) }

    var body: some View {
        NavigationStack {
            form
                .socialLiquidCanvas()
                .navigationTitle(Text(title))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { toolbar }
        }
        .presentationDetents([.medium, .large])
        .task(id: action) { await readLedger() }
        .cyDialogSheet(Text(title), isPresented: $confirming, presenting: pendingPayload) { payload in
            Button("common.cancel", role: .cancel) {}
            Button("club.topic.genericOps.confirmSubmit") { Task { await submit(payload) } }
        } message: { payload in
            confirmMessage(payload)
        }
    }

    /// Liquid Dark (std-refs §6): the fields sit in one grouped card on the canvas (spacing, no dividers), the notes
    /// and errors under it, instead of a default Form.
    private var form: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                CYGroupedCard {
                    VStack(alignment: .leading, spacing: CYDS.Liquid.fieldGap) {
                        ForEach(fields) { field in
                            fieldRow(field)
                        }
                    }
                    .padding(.horizontal, CYDS.Liquid.cardPadding)
                    .padding(.vertical, CYDS.Space.x3)
                }
                footer
                    .font(.footnote)
                    .foregroundStyle(CYDS.Tone.text2)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, CYDS.Space.x4)
            }
            .padding(.horizontal, CYDS.Liquid.margin)
            .padding(.vertical, CYDS.Space.x4)
        }
        .scrollDismissesKeyboard(.interactively)
        .disabled(writeLocked || busy)
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("common.cancel") { dismiss() }
                .accessibilityIdentifier("club.topic.genericOps.cancel")
        }
        ToolbarItem(placement: .confirmationAction) {
            CYTextPill("club.topic.genericOps.submit") { prepare() }
                .disabled(writeLocked || busy)
                .accessibilityIdentifier("club.topic.genericOps.submit")
        }
    }

    @ViewBuilder private var footer: some View {
        VStack(alignment: .leading, spacing: 4) {
            // MP wxml:214-215: 时间为北京时间, then the guide note when the action records a team answer.
            Text("club.topic.genericOps.beijingTime")
            if PlaySharedRunOps.isGuide(action, draft: draft) {
                Text(verbatim: locale.pick("录入队伍答案，提交后核验", "Enter the team's answer. It is checked after you submit."))
            }
            ForEach(ledger, id: \.self) { row in
                ledgerText(row).textSelection(.enabled)
            }
            if let failure { failureText(failure).foregroundStyle(CYColor.dangerText) }
            if let serverMessage { Text(verbatim: serverMessage).foregroundStyle(CYColor.dangerText) }
            if let notice { Text(notice).foregroundStyle(CYColor.dangerText) }
        }
    }

    @ViewBuilder private func fieldRow(_ field: PlaySharedRunOps.Field) -> some View {
        if !field.options.isEmpty {
            // Outside a Form a menu picker shows only its value, so the label sits on the row's leading edge.
            HStack(spacing: CYDS.Space.x3) {
                Self.label(field)
                    .foregroundStyle(CYDS.Tone.text)
                    .accessibilityHidden(true)
                Spacer(minLength: CYDS.Space.x2)
                Picker(selection: binding(field.key)) {
                    Text("club.topic.genericOps.choose").tag("")
                    ForEach(Array(field.options.enumerated()), id: \.offset) { index, option in
                        optionText(field, index: index, option: option).tag(option)
                    }
                } label: {
                    Self.label(field)
                }
                .labelsHidden()
                .accessibilityIdentifier("club.topic.genericOps.field." + field.key)
            }
            .frame(minHeight: 44)
        } else if field.boolean {
            Toggle(isOn: boolBinding(field.key)) { Self.label(field) }
                .frame(minHeight: 44)
                .accessibilityIdentifier("club.topic.genericOps.field." + field.key)
        } else if field.timestamp {
            DatePicker(selection: dateBinding(field.key), displayedComponents: [.date, .hourAndMinute]) {
                Text(Self.fieldKey(field.key))
            }
            .environment(\.timeZone, Self.beijing)
            .frame(minHeight: 44)
            .accessibilityIdentifier("club.topic.genericOps.field." + field.key)
        } else {
            // Liquid field: 13 pt label on top, a raised capsule (a rounded card when multi-line) under it.
            VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                Self.label(field)
                    .cyText(.label)
                    .foregroundStyle(CYDS.Tone.text2)
                    .accessibilityHidden(true)
                TextField(text: limitedBinding(field.key, max: field.maxLength), axis: field.multiline ? .vertical : .horizontal) {
                    Self.label(field)
                }
                .lineLimit(field.multiline ? 3 : 1, reservesSpace: false)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .padding(.horizontal, CYDS.Space.x4)
                .padding(.vertical, CYDS.Space.x3)
                .frame(minHeight: 48)
                .background(
                    CYDS.Liquid.iconCircle,
                    in: RoundedRectangle(cornerRadius: field.multiline ? CYDS.Liquid.codeCellRadius : 24, style: .continuous)
                )
                .accessibilityIdentifier("club.topic.genericOps.field." + field.key)
            }
        }
    }

    // MARK: bindings

    private func binding(_ key: String) -> Binding<String> {
        Binding(get: { draft[key] ?? "" }, set: { draft[key] = $0; failure = nil; notice = nil; serverMessage = nil })
    }

    private func limitedBinding(_ key: String, max: Int) -> Binding<String> {
        Binding(get: { draft[key] ?? "" }, set: { draft[key] = String($0.prefix(max)); failure = nil; notice = nil; serverMessage = nil })
    }

    private func boolBinding(_ key: String) -> Binding<Bool> {
        Binding(get: { draft[key] == "true" }, set: { draft[key] = $0 ? "true" : ""; failure = nil })
    }

    /// MP `toTimestamp`: the draft keeps epoch milliseconds; an empty draft shows now and stays empty until changed.
    private func dateBinding(_ key: String) -> Binding<Date> {
        Binding(get: {
            guard let ms = Int(draft[key] ?? "") else { return Date() }
            return Date(timeIntervalSince1970: TimeInterval(ms) / 1000)
        }, set: { draft[key] = String(Int(($0.timeIntervalSince1970 * 1000).rounded())); failure = nil })
    }

    // MARK: labels

    static func fieldKey(_ key: String) -> LocalizedStringKey { LocalizedStringKey("club.topic.genericOps.field." + key) }

    /// MP `guideFields` labels: `(title || 基本题…) · 队伍填写的答案 / 队伍选择的选项 / 第 n 项 / item`; other fields use the catalog.
    static func label(_ field: PlaySharedRunOps.Field) -> Text {
        guard let guide = field.guide else { return Text(fieldKey(field.key)) }
        let head = guide.title.map { Text(verbatim: $0) } ?? Text(LocalizedStringKey("club.topic.genericOps.guide.kind." + guide.kind))
        let detail: Text
        switch guide.detail {
        case .typed: detail = Text("club.topic.genericOps.guide.typed")
        case .picked: detail = Text("club.topic.genericOps.guide.picked")
        case .item(let label): detail = Text(verbatim: label)
        case .position(let n): detail = Text("club.topic.genericOps.guide.position \(n)")
        }
        return head + Text(verbatim: " · ") + detail
    }

    private func optionText(_ field: PlaySharedRunOps.Field, index: Int, option: String) -> Text {
        if field.optionLabels.indices.contains(index) { return Text(verbatim: field.optionLabels[index]) }
        return Text(Self.optionKey(field.key, option))
    }

    static func optionKey(_ field: String, _ option: String) -> LocalizedStringKey {
        field == "reviewKind" ? LocalizedStringKey("club.topic.genericOps.review." + option)
            : LocalizedStringKey("club.topic.genericOps.action." + option)
    }

    private func failureText(_ failure: PlaySharedRunOps.Failure) -> Text {
        switch failure {
        case .confirm(let key): return Text("club.topic.genericOps.error.confirm") + Text(Self.fieldKey(key))
        case .notOffered: return Text("club.topic.genericOps.error.notOffered")
        case .nonce: return Text("club.topic.genericOps.error.nonce")
        case .target: return Text("club.topic.genericOps.error.target")
        case .signedAction: return Text("club.topic.genericOps.error.signedAction")
        case .originalPair: return Text("club.topic.genericOps.error.originalPair")
        case .anchorStale: return Text("club.topic.genericOps.error.anchorStale")
        case .hashes: return Text("club.topic.genericOps.error.hashes")
        case .unknownFormat: return Text("club.topic.genericOps.error.unknownFormat")
        case .unknownItems: return Text("club.topic.genericOps.error.unknownItems")
        case .anchorFirst: return Text("club.topic.genericOps.error.anchorFirst")
        case .reviewKind: return Text("club.topic.genericOps.error.reviewKind")
        case .guideTask: return Text("club.topic.genericOps.error.guideTask")
        case .guideEmpty: return Text("club.topic.genericOps.error.guideEmpty")
        case .guideIncomplete: return Text("club.topic.genericOps.error.guideIncomplete")
        case .guideDuplicate: return Text("club.topic.genericOps.error.guideDuplicate")
        }
    }

    /// MP director.js openGenericOps ledger lines.
    private func ledgerText(_ row: PlaySharedRunOps.LedgerRow) -> Text {
        switch row {
        case let .signature(id, sequence, action, used):
            let state = used ? Text("club.topic.genericOps.ledger.used") : Text("club.topic.genericOps.ledger.pending")
            return Text("club.topic.genericOps.ledger.signature \(id) \(sequence.map(String.init) ?? "—") \(action)") + Text(verbatim: " · ") + state
        case let .request(memberID, requestID, outcome):
            return Text("club.topic.genericOps.ledger.request \(memberID.map(String.init) ?? "—") \(requestID) \(outcome)")
        }
    }

    private func confirmMessage(_ payload: [String: PlayWireValue]) -> Text {
        let lead = PlaySharedRunOps.isIrreversible(action) ? Text("club.topic.genericOps.irreversible") : Text("club.topic.genericOps.applyNotice")
        if let reason = payload["reason"]?.text { return lead + Text("club.topic.genericOps.reasonPrefix \(reason)") }
        return lead + Text("club.topic.genericOps.checkInput")
    }

    // MARK: actions

    /// MP openGenericOps: the MANUAL_* / STAFF_MANUAL_SIGN forms read `shared/export` for the same revision and epoch.
    private func readLedger() async {
        guard PlaySharedRunOps.ledgerActions.contains(action), let service else { return }
        guard case .ready(let snapshot) = await service.sharedExport(activityID: activityID) else {
            notice = "club.topic.genericOps.ledgerFailed"; return
        }
        guard snapshot["revision"].integer == revision, snapshot["authorityEpoch"].integer == epoch else {
            notice = "club.topic.genericOps.versionChanged"; return
        }
        if action == "MANUAL_BEGIN" {
            draft["highWaterHash"] = snapshot["highWaterHash"].text
            draft["configHash"] = snapshot["configHash"].text
        }
        if action == "STAFF_MANUAL_SIGN", let next = snapshot["manual"]["nextSequence"].integer { draft["sequence"] = String(next) }
        ledger = PlaySharedRunOps.ledgerRows(snapshot)
    }

    private func prepare() {
        guard !writeLocked, !busy else { return }
        do {
            pendingPayload = try PlaySharedRunOps.payload(action: action, draft: draft, control: control)
            failure = nil
            confirming = true
        } catch let error as PlaySharedRunOps.Failure {
            failure = error
        } catch {
            failure = .notOffered
        }
    }

    /// MP confirmGenericOps success: the revision, epoch and offer must be unchanged, then `executeAction`.
    private func submit(_ payload: [String: PlayWireValue]) async {
        guard !writeLocked, !busy, let revision, let send = actions.submitSharedRunAction, let service else {
            notice = "club.topic.genericOps.unavailable"; return
        }
        busy = true
        defer { busy = false }
        guard case .ready(let fresh) = await service.sharedControl(activityID: activityID),
              fresh["revision"].integer == revision, fresh["run"]["authorityEpoch"].integer == epoch,
              PlaySharedRunOps.offered(fresh).contains(action) else {
            notice = "club.topic.genericOps.versionChanged"; return
        }
        switch await send(activityID, revision, action, payload) {
        case .success:
            onSubmitted()
            dismiss()
        case .failure(let error):
            if case PlayExperienceError.rejected(_, let message) = error, let message, !message.isEmpty {
                serverMessage = message
            } else {
                notice = "club.topic.genericOps.failed"
            }
        }
    }
}
