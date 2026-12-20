import CheinDesign
import SwiftUI

/// Original shared sheet. Each occurrence owns its review; host identity gates remain in force.
@MainActor struct OfficialActionSheet: View {
    let coordinator: OfficialActionCoordinator
    let command: OfficialActionCommand
    /// Optional source confirmation copy (official-inbox modal title/content).
    var noticeTitleKey: String? = nil
    var noticeBodyKey: String? = nil
    /// R7-PC-C5-2: tells the inbox card while the write runs (MP official-inbox/index.js:177-193 `busyId`).
    var onBusyChange: ((Bool) -> Void)? = nil
    /// Inbox write applied. The card toasts 已接受 or 已更新 and this sheet closes.
    var onAcknowledged: (() -> Void)? = nil
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var model: OfficialActionPresentationModel
    init(coordinator: OfficialActionCoordinator, command: OfficialActionCommand,
         noticeTitleKey: String? = nil, noticeBodyKey: String? = nil, onBusyChange: ((Bool) -> Void)? = nil,
         onAcknowledged: (() -> Void)? = nil) {
        self.coordinator = coordinator; self.command = command
        self.noticeTitleKey = noticeTitleKey; self.noticeBodyKey = noticeBodyKey
        self.onBusyChange = onBusyChange; self.onAcknowledged = onAcknowledged
        _model = StateObject(wrappedValue: OfficialActionPresentationModel(coordinator: coordinator, command: command))
    }
    private var inboxConfirmation: Bool { noticeTitleKey != nil }
    private var inboxAccepts: Bool {
        if case .respond(_, _, .accept, _) = command { return true }
        return false
    }
    var body: some View {
        NavigationStack {
            Group {
                if model.isBound(to: coordinator, command: command) {
                    form
                } else { ContentUnavailableView("officialAction.stale", systemImage: "arrow.clockwise") }
            }
            .modifier(OfficialActionPageTitle(noticeTitleKey: noticeTitleKey))
            .toolbar { ToolbarItem(placement: .cancellationAction) {
                Button("officialAction.close") { model.disappear(); dismiss() }.disabled(model.busy)
            } }
            .interactiveDismissDisabled(model.busy)
            .onChange(of: model.busy) { _, busy in onBusyChange?(busy) }
            .onChange(of: model.outcome) { _, outcome in
                guard inboxConfirmation, outcome == .applied else { return }
                onAcknowledged?()
                dismiss()
            }
            .onAppear { model.appear(isActive: scenePhase == .active) }
            .onChange(of: scenePhase) { _, phase in model.sceneChanged(isActive: phase == .active) }
            .onChange(of: coordinator.identity) { _, _ in model.synchronizeIdentity() }
            .onChange(of: ObjectIdentifier(coordinator)) { _, _ in model.disappear() }
            .onChange(of: command) { _, _ in model.disappear() }
            .onDisappear { model.disappear() }
        }
    }
    private var form: some View {
        Form {
            if inboxConfirmation {
                Section {
                    if let noticeBodyKey { Text(LocalizedStringKey(noticeBodyKey)) }
                }.accessibilityIdentifier("official.inbox.confirmation.\(command.scope)")
            } else {
                Section {
                    Label("officialAction.reviewNotice", systemImage: "lock.shield")
                    Text(LocalizedStringKey(command.titleKey)).font(.headline).accessibilityAddTraits(.isHeader)
                    Text("officialAction.noOutcomePromise").foregroundStyle(.secondary)
                }
            }
            if let review = model.review {
                if !inboxConfirmation {
                    Section("officialAction.target") {
                        Text(review.command.scope).textSelection(.enabled)
                        if let event = review.snapshot.event { Text(event.title) }
                        if let invite = review.snapshot.invite { Text(invite.title) }
                        // Exact immutable payload, including explicit audience/channel and location details.
                        if let body = review.body, let object = try? JSONSerialization.jsonObject(with: body),
                           let pretty = try? JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys]) {
                            Text(String(decoding: pretty, as: UTF8.self)).font(.body.monospaced())
                                .textSelection(.enabled).accessibilityIdentifier("officialAction.reviewPayload")
                        }
                    }
                }
                Section {
                    Button { model.submit(review) } label: { confirmLabel.frame(maxWidth: .infinity) }
                        .buttonStyle(.cy(.primary, isLoading: model.busy))
                        .disabled(!model.canConfirm)
                        .accessibilityIdentifier("officialAction.confirm").e1ActionRow()
                    if !coordinator.enabled { Text("officialAction.disabled").foregroundStyle(.secondary) }
                }
            }
            if model.busy {
                ProgressView { Text("officialAction.working") }.frame(maxWidth: .infinity).listRowBackground(Color.clear)
                // R7-PC-C5-2 (MP official-inbox/index.wxml:32): the inbox card's polite busy line while the write runs.
                if noticeTitleKey != nil {
                    Text("official.inbox.submitting").font(.caption).foregroundStyle(.secondary)
                        .accessibilityAddTraits(.updatesFrequently).accessibilityIdentifier("official.inbox.submitting")
                }
            }
            if let message = model.message {
                Text(LocalizedStringKey(message)).accessibilityIdentifier("officialAction.message")
                if model.canReview {
                    Button { model.readAgain() } label: { Text("officialAction.review").frame(maxWidth: .infinity) }
                        .buttonStyle(.cy(.secondary))
                        .accessibilityIdentifier("officialAction.review").e1ActionRow()
                }
            }
            if let rejectionReason = model.rejectionReason { Text(rejectionReason).accessibilityIdentifier("officialAction.rejectionReason") }
            if let receipt = model.receipt, !inboxConfirmation { receiptView(receipt) }
        }
        .formStyle(.grouped)
        // Liquid Dark (std-refs): the review sheet sits on the black canvas with the warm ambient glow.
        .scrollContentBackground(.hidden)
        .cyLiquidCanvas()
        .modifier(OfficialActionSheetHaptics(outcome: model.outcome))
    }
    @ViewBuilder private var confirmLabel: some View {
        if inboxConfirmation {
            Text(verbatim: inboxAccepts ? locale.pick("确认接受", "Confirm acceptance") : locale.pick("确认", "Confirm"))
        } else {
            Text("officialAction.confirm")
        }
    }
    @ViewBuilder private func receiptView(_ receipt: OfficialActionReceipt) -> some View {
        Section("officialAction.result") {
            switch receipt {
            case .published(let id): Text("officialAction.published"); Text(String(id))
            case .broadcastSubmitted(let id): Text("officialAction.broadcastSubmitted"); Text(String(id))
            case .invitesIssued(let ids): Text("officialAction.invitesIssued"); Text(ids.map(String.init).joined(separator: ", "))
            case .arrival(let accepted, let completed, let reason):
                // MP pages/roam `verifyEventArrival` / `_arrivalReason`: success line, else the server reason in MP words.
                Text(LocalizedStringKey(accepted ? "roamG1.arrival.accepted" : OfficialArrivalReasonCopy.key(reason)))
                    .accessibilityIdentifier("officialAction.arrivalReason")
                Text(completed ? "officialAction.serverCompleted" : "officialAction.serverNotCompleted")
            case .acknowledged: Text("officialAction.acknowledged")
            }
            Text("officialAction.refreshFacts").foregroundStyle(.secondary)
        }
    }
}

/// Inbox confirmations use the live modal title. Other actions keep the review title.
private struct OfficialActionPageTitle: ViewModifier {
    let noticeTitleKey: String?
    @Environment(\.locale) private var locale
    func body(content: Content) -> some View {
        if let noticeTitleKey {
            content.cyPageTitle(verbatim: appLocalized(String.LocalizationValue(stringLiteral: noticeTitleKey), locale: locale))
        } else {
            content.cyPageTitle("officialAction.review")
        }
    }
}

@MainActor struct OfficialPublishEditor: View {
    let coordinator: OfficialActionCoordinator
    @State private var draft = OfficialEventDraft()
    @State private var includeDates = false
    @State private var start = Date()
    @State private var end = Date().addingTimeInterval(86400)
    @State private var reviewed: OfficialActionCommand?
    var body: some View {
        Form {
            Section("officialAction.draft") {
                TextField("officialAction.title", text: $draft.title).accessibilityIdentifier("officialAction.title")
                TextField("officialAction.subtitle", text: $draft.subtitle, axis: .vertical)
                TextField("officialAction.city", text: $draft.city)
                Picker("officialAction.category", selection: $draft.category) {
                    ForEach(["city_light", "custom", "festival", "brand", "challenge"], id: \.self) { Text(LocalizedStringKey("officialAction.category." + $0)).tag($0) }
                }
                Toggle("officialAction.dates", isOn: $includeDates).toggleStyle(.chein)
                if includeDates {
                    DatePicker("officialAction.start", selection: $start)
                    DatePicker("officialAction.end", selection: $end)
                }
            }
            Section("officialAction.rewards") {
                Toggle("officialAction.collective", isOn: $draft.collective).toggleStyle(.chein)
                if draft.collective {
                    Picker("officialAction.metric", selection: $draft.metric) {
                        ForEach(["light_count", "complete_count", "signup_count"], id: \.self) { Text(LocalizedStringKey("officialAction.metric." + $0)).tag($0) }
                    }
                    TextField("officialAction.threshold", value: $draft.threshold, format: .number).keyboardType(.decimalPad)
                }
                TextField("officialAction.xp", value: $draft.experience, format: .number).keyboardType(.decimalPad)
                Toggle("officialAction.badge", isOn: $draft.badge).toggleStyle(.chein)
                Text("officialAction.rewardWarning").foregroundStyle(.secondary)
            }
            Section {
                Button {
                    var copy = draft; copy.start = includeDates ? start : nil; copy.end = includeDates ? end : nil
                    reviewed = .publish(copy)
                } label: { Text("officialAction.review").frame(maxWidth: .infinity) }
                .buttonStyle(.cy(.primary))
                .disabled(draft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .accessibilityIdentifier("officialAction.reviewPublish").e1ActionRow()
                Text("officialAction.editGap").foregroundStyle(.secondary)
            }
        }.formStyle(.grouped).scrollContentBackground(.hidden).cyGroupedBackground().cyPageTitle("officialAction.publish")
            .cySheet(isPresented: Binding(get: { reviewed != nil }, set: { if !$0 { reviewed = nil } })) { Group {
                if let reviewed { OfficialActionSheet(coordinator: coordinator, command: reviewed) }
            }.cySheet() }
    }
}

@MainActor struct OfficialBroadcastEditor: View {
    let coordinator: OfficialActionCoordinator
    @State private var draft = OfficialBroadcastDraft()
    @State private var reviewed: OfficialActionCommand?
    var body: some View {
        Form {
            Section("officialAction.audience") {
                ForEach(OfficialAudience.allCases, id: \.self) { role in
                    Toggle(LocalizedStringKey("officialAction.role." + role.rawValue), isOn: Binding(
                        get: { draft.audience.contains(role) }, set: { if $0 { draft.audience.insert(role) } else { draft.audience.remove(role) } }))
                        .toggleStyle(.chein)
                }
                TextField("officialAction.city", text: $draft.city)
                Text("officialAction.cityWarning").foregroundStyle(.secondary)
            }
            Section("officialAction.channels") {
                ForEach(OfficialChannel.allCases, id: \.self) { channel in
                    Toggle(LocalizedStringKey("officialAction.channel." + channel.rawValue), isOn: Binding(
                        get: { draft.channels.contains(channel) }, set: { if $0 { draft.channels.insert(channel) } else { draft.channels.remove(channel) } }))
                        .toggleStyle(.chein)
                }
            }
            Section("officialAction.copy") {
                Toggle("officialAction.split", isOn: $draft.split).toggleStyle(.chein)
                if draft.split {
                    ForEach(OfficialAudience.allCases.filter { draft.audience.contains($0) }, id: \.self) { role in
                        Text(LocalizedStringKey("officialAction.role." + role.rawValue)).font(.headline).accessibilityAddTraits(.isHeader)
                        TextField("officialAction.title", text: roleBinding(role, title: true))
                        TextField("officialAction.subtitle", text: roleBinding(role, title: false), axis: .vertical)
                    }
                } else {
                    TextField("officialAction.title", text: $draft.unified.title)
                    TextField("officialAction.subtitle", text: $draft.unified.sub, axis: .vertical)
                }
            }
            Button { reviewed = .broadcast(draft) } label: { Text("officialAction.review").frame(maxWidth: .infinity) }
                .buttonStyle(.cy(.primary))
                .disabled((try? draft.payload()) == nil)
                .accessibilityIdentifier("officialAction.reviewBroadcast").e1ActionRow()
        }.formStyle(.grouped).scrollContentBackground(.hidden).cyGroupedBackground().cyPageTitle("officialAction.broadcast")
            .cySheet(isPresented: Binding(get: { reviewed != nil }, set: { if !$0 { reviewed = nil } })) { Group {
                if let reviewed { OfficialActionSheet(coordinator: coordinator, command: reviewed) }
            }.cySheet() }
    }
    private func roleBinding(_ role: OfficialAudience, title: Bool) -> Binding<String> {
        Binding(get: { let copy = draft.copies[role] ?? OfficialCopy(); return title ? copy.title : copy.sub },
                set: { var copy = draft.copies[role] ?? OfficialCopy(); if title { copy.title = $0 } else { copy.sub = $0 }; draft.copies[role] = copy })
    }
}

/// A caller must fetch the current account's inbox and permission before exposing controls.
/// Source official-inbox eligibility and fixed audit reasons; no free-text reason is sent.
/// Visibility is not authority: the coordinator re-reads the server row (and publisher
/// permission for OFFICIAL rows), and every write stays behind the dormant approval gate.
@MainActor struct OfficialInviteResponseActions: View {
    let coordinator: OfficialActionCoordinator
    let invite: OfficialPartyInvite
    /// Kept for callers; the source shows organizer controls without a client-side publisher check.
    let publisher: Bool
    /// Callers may still pass the service window. The live card paints it in the scope line, not as 场次时间 here.
    var window: OfficialServiceWindow? = nil
    /// R7-PC-C5-3: inside the invite's own card (no second 回应 section).
    var embedded = false
    @Environment(\.locale) private var locale
    @State private var reviewed: OfficialActionCommand?
    @State private var reviewedAction: OfficialResponseAction?
    /// R7-PC-C5-2: the last reviewed action, kept so a failed or unconfirmed write can be retried from the card.
    @State private var lastReviewed: (command: OfficialActionCommand, action: OfficialResponseAction)?
    @State private var actionFailed = false
    @State private var transferHint = false
    @State private var toastMessage: String?
    /// R7-PC-C5-2: MP official-inbox/index.wxml:20-32 — 正在提交，请稍候 on the card and its buttons disabled while the write runs.
    @State private var writing = false
    private var actions: [OfficialResponseAction] { OfficialInboxPresentation.actions(for: invite) }
    /// official-inbox/index.wxml: the pressed button reads 正在拒绝… / 正在接受… / 正在退出… while that write runs.
    @ViewBuilder private func buttonTitle(_ action: OfficialResponseAction) -> some View {
        if writing, reviewedAction == action {
            switch action {
            case .decline: Text(verbatim: locale.pick("正在拒绝…", "Declining…"))
            case .accept: Text(verbatim: locale.pick("正在接受…", "Accepting…"))
            case .withdraw: Text(verbatim: locale.pick("正在退出…", "Withdrawing…"))
            }
        } else {
            Text(LocalizedStringKey(OfficialInboxPresentation.buttonKey(action)))
        }
    }
    /// official-inbox/index.wxml aria-label. Accept stays 接受本场职责 even when the confirm title is 接受主办邀约.
    private func spokenLabel(_ action: OfficialResponseAction) -> LocalizedStringKey {
        switch action {
        case .decline: return "official.privateParity.inbox.confirm.declineTitle"
        case .accept: return "official.privateParity.inbox.confirm.acceptTitle"
        case .withdraw: return "official.privateParity.inbox.confirm.withdrawTitle"
        }
    }
    var body: some View {
        Group {
            // Embedded: one row, so the sheet and toast below attach to a single view.
            if embedded { VStack(alignment: .leading, spacing: 8) { content } } else { Section("officialAction.respond") { content } }
        }
        .cyToast(verbatimMessage: $toastMessage)
        .cySheet(isPresented: Binding(get: { reviewed != nil }, set: { if !$0 { reviewed = nil; reviewedAction = nil } }), onDismiss: {
            // R7-PC-C5-2 (MP `cy-inline-error` 这次操作没有完成 + 重试): a rejected or unknown write stays visible on the card.
            actionFailed = lastReviewed != nil && [.rejected, .unknown].contains(coordinator.state)
            writing = false
        }) {
            if let reviewed {
                OfficialActionSheet(coordinator: coordinator, command: reviewed,
                                    noticeTitleKey: reviewedAction.map { OfficialInboxPresentation.confirmationTitleKey(invite, action: $0) },
                                    noticeBodyKey: reviewedAction.map { OfficialInboxPresentation.confirmationBodyKey(invite, action: $0) },
                                    onBusyChange: { busy in writing = busy },
                                    onAcknowledged: {
                                        let accepted = reviewedAction == .accept
                                        toastMessage = accepted ? locale.pick("已接受", "Accepted") : locale.pick("已更新", "Updated")
                                    })
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.visible)
            }
        }
    }
    @ViewBuilder private var content: some View {
            if actionFailed, let last = lastReviewed {
                VStack(alignment: .leading, spacing: 4) {
                    Label("official.inbox.actionFailed", systemImage: "exclamationmark.circle")
                        .font(.subheadline.weight(.semibold)).foregroundStyle(CYColor.dangerText)
                    Button {
                        actionFailed = false
                        reviewedAction = last.action
                        reviewed = last.command
                    } label: {
                        Text("action.retry").frame(minHeight: 44, alignment: .leading).contentShape(Rectangle())
                    }
                    .buttonStyle(.borderless)
                    .accessibilityIdentifier("official.inbox.retry.\(invite.id)")
                }
                .accessibilityElement(children: .contain)
            }
            if OfficialInboxPresentation.showsOrganizerTransferNotice(invite) {
                // K50-P03 lane-layout: the MP oi-summary is one line (official-inbox/index.wxml:28).
                Text("official.inbox.organizerHandover").font(.subheadline).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("official.inbox.organizerTransfer.\(invite.id)")
            }
            ForEach(actions, id: \.self) { action in
                // PC-C-5-2: 接受职责 is the likely action (MP primary); decline / withdraw stay secondary.
                Button {
                    if OfficialInboxPresentation.requiresOrganizerTransfer(invite, action: action) {
                        transferHint = true
                        toastMessage = appLocalized("official.privateParity.inbox.organizerTransferHint", locale: locale)
                        return
                    }
                    transferHint = false
                    // PC-C-5-1: one confirmation. The review sheet already carries the action's MP title and body
                    // (接受本场职责 / 拒绝本场邀约 / 退出本场职责), so the generic modal step is gone.
                    reviewedAction = action
                    let command = OfficialActionCommand.sourceInboxResponse(to: invite, action: action)
                    reviewed = command
                    lastReviewed = (command, action)
                    actionFailed = false
                } label: {
                    buttonTitle(action).frame(maxWidth: .infinity)
                }
                    .modifier(OfficialInboxActionButtonStyle(prominent: action == .accept))
                    .disabled(writing)
                    .accessibilityLabel(Text(spokenLabel(action)))
                    .accessibilityIdentifier("official.inbox.\(action.rawValue.lowercased()).\(invite.id)").e1ActionRow()
            }
            if writing {
                Text("official.inbox.submitting").font(.caption).foregroundStyle(.secondary)
                    .accessibilityAddTraits(.updatesFrequently)
                    .accessibilityIdentifier("official.inbox.submitting.\(invite.id)")
            }
            if transferHint {
                Text("official.privateParity.inbox.organizerTransferHint").font(.subheadline).foregroundStyle(.secondary)
                    .accessibilityIdentifier("official.inbox.transferHint.\(invite.id)")
            }
    }
}

/// PC-C-5-2: 接受职责 is the one prominent button; decline / withdraw are bordered.
private struct OfficialInboxActionButtonStyle: ViewModifier {
    let prominent: Bool
    @ViewBuilder func body(content: Content) -> some View {
        if prominent { content.buttonStyle(.cy(.primary)) }
        else { content.buttonStyle(.cy(.secondary)) }
    }
}

/// One sheet occurrence stays occupied until its matching dismissal finishes.
struct OfficialParticipationPresentation {
    struct Entry {
        let id = UUID()
        let command: OfficialActionCommand
        let onReturn: (() -> Void)?
    }
    private(set) var entry: Entry?
    private(set) var isPresented = false
    mutating func open(command: OfficialActionCommand, onReturn: (() -> Void)?) {
        guard entry == nil else { return }
        entry = Entry(command: command, onReturn: onReturn)
        isPresented = true
    }
    mutating func beginDismiss(id: UUID) {
        guard entry?.id == id else { return }
        isPresented = false
    }
    mutating func finishDismiss(id: UUID) -> (() -> Void)? {
        guard let current = entry, current.id == id else { return nil }
        entry = nil
        isPresented = false
        return current.onReturn
    }
}

@MainActor struct OfficialParticipationActions: View {
    let coordinator: OfficialActionCoordinator
    let event: OfficialEvent
    var arrival: OfficialArrivalEvidence? = nil
    var onReturn: (() -> Void)? = nil
    /// K50-P03: the detail page's signup flow; its recovery card sits at the top of the page.
    var signupFlow: OfficialSignupCommandFlow? = nil
    @State private var presentation = OfficialParticipationPresentation()
    @State private var safetyConsented = false
    @Environment(\.playerGapService) private var gapService
    /// PC-C-4-1: a signup with a 安全须知 needs the explicit check first.
    private var needsSafetyConsent: Bool {
        if case .signup? = command, event.safetyNoticeTitle != nil { return true }
        return false
    }
    private var command: OfficialActionCommand? {
        guard !event.paused else { return nil }
        if event.signed == false && [2, 3].contains(event.status ?? -1) { return .signup(event.id) }
        if event.signed == true && event.status == 3 {
            if !event.isV2 && !event.roamEnabled { return .complete(event.id) }
            if event.isV2, let arrival, arrival.eventID == event.id,
               event.missions.contains(where: { $0.code == arrival.missionCode && $0.complete == false && $0.canVerifyArrival == true }) { return .arrival(arrival) }
        }
        return nil
    }
    var body: some View {
        let presentationID = presentation.entry?.id
        Group { if command != nil || needsSafetyConsent {
        Section("officialAction.participation") {
            if needsSafetyConsent, let title = event.safetyNoticeTitle {
                // MP cy-consent-check (a checkbox, never pre-checked): the Apple control is a Toggle, off by default.
                Toggle(isOn: $safetyConsented) {
                    Text("official.safetyNotice.agree \(title)")
                        .fixedSize(horizontal: false, vertical: true)
                }
                .toggleStyle(.chein)
                .accessibilityIdentifier("officialAction.safetyNotice.consent")
            }
            // The mini-program signs up through the SIGNUP command with a kept request id.
            if case .signup(let eventID)? = command, gapService != nil {
                OfficialSignupCommandSection(eventID: eventID, onSettled: { onReturn?() },
                                             consented: !needsSafetyConsent || safetyConsented,
                                             part: signupFlow == nil ? .all : .action,
                                             sharedFlow: signupFlow)
            } else if let command {
                Button {
                    // Capture the detail visit at presentation time. A late dismissal
                    // must not use a callback supplied by a newer account or page.
                    presentation.open(command: command, onReturn: onReturn)
                } label: { Text(LocalizedStringKey(command.titleKey)).frame(maxWidth: .infinity) }
                    .buttonStyle(.cy(.primary))
                    .disabled(presentation.entry != nil || (needsSafetyConsent && !safetyConsented))
                    .accessibilityIdentifier("officialAction.participationReview").e1ActionRow()
            }
            // R7-PC-C4-2: no 暂时没有需要你操作的事项 row; the page's CTA bar already states the event's state.
        }
        } }.cySheet(isPresented: Binding(get: { presentation.isPresented }, set: { if !$0, let presentationID { presentation.beginDismiss(id: presentationID) } }), onDismiss: {
            guard let presentationID else { return }
            let callback = presentation.finishDismiss(id: presentationID)
            callback?()
        }) { Group {
            if let entry = presentation.entry { OfficialActionSheet(coordinator: coordinator, command: entry.command) }
        }.cySheet(detents: [.large]) }
    }
}
@MainActor struct OfficialMerchantInviteEditor: View {
    struct Merchant: Identifiable { let id: Int; let name: String }
    let coordinator: OfficialActionCoordinator
    /// Host supplies verified candidates. This screen never searches contacts or sends suggestions.
    let candidates: [Merchant]
    @State private var selected: Set<Int> = []
    @State private var reviewed: OfficialActionCommand?
    var body: some View {
        Form {
            Section("officialAction.merchants") {
                ForEach(candidates) { merchant in
                    Toggle(merchant.name, isOn: Binding(get: { selected.contains(merchant.id) }, set: {
                        if $0 { selected.insert(merchant.id) } else { selected.remove(merchant.id) }
                    }))
                        .toggleStyle(.chein)
                }
            }
            Text("officialAction.inviteWarning")
            Button { reviewed = .inviteMerchants(selected.sorted()) } label: { Text("officialAction.review").frame(maxWidth: .infinity) }
                .buttonStyle(.cy(.primary))
                .disabled(selected.isEmpty).e1ActionRow()
        }.formStyle(.grouped).scrollContentBackground(.hidden).cyGroupedBackground().cyPageTitle("officialAction.invite")
            .cySheet(isPresented: Binding(get: { reviewed != nil }, set: { if !$0 { reviewed = nil } })) { Group {
                if let reviewed { OfficialActionSheet(coordinator: coordinator, command: reviewed) }
            }.cySheet() }
    }
}

/// MP pages/roam `_arrivalReason(reason)`: one sentence per `/api/official/events/{id}/arrivals` refusal code;
/// unknown or missing codes fall back to 这次到达还没有确认成功，请稍后重试。
enum OfficialArrivalReasonCopy {
    static let codes: Set<String> = [
        "NOT_SIGNED", "ACTIVITY_NOT_LIVE", "LOCATION_INVALID", "LOCATION_ACCURACY_TOO_LOW", "DISTANCE_TOO_FAR",
        "MOVE_TOO_FAST", "ROAM_CONTEXT_REQUIRED", "SESSION_NOT_OWNED", "SESSION_NOT_ACTIVE", "ARRIVAL_TOO_FREQUENT",
        "MISSION_ALREADY_COMPLETED", "ROAM_POI_ADAPTER_DISABLED", "POI_UNAVAILABLE", "EVENT_POINT_ADAPTER_DISABLED",
        "EVENT_POINT_CONFIG_INVALID",
    ]
    static func key(_ reason: String?) -> String {
        guard let reason, codes.contains(reason) else { return "roamG1.arrival.reason.unknown" }
        return "roamG1.arrival.reason." + reason
    }
}
