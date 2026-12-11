import SwiftUI

@MainActor
struct ProfileParticipantsView: View {
    let reader: any ProfileReading
    let coordinator: ParticipantMutationCoordinator?
    @State private var showsCreate = false
    @State private var refreshID = UUID()
    @State private var snapshotIdentity: ProfileReadIdentity?
    @State private var editing: ParticipantRowTarget?
    @State private var deleting: ParticipantRowTarget?
    @State private var recoveryRevision: UInt64 = 0
    @State private var recoveryIdentity: ProfileReadIdentity?
    @State private var recoveryVisible = false
    @State private var recoveryGeneration: UInt64 = 0
    @State private var recoveryIssue: ParticipantScreenIssue?
    @State private var deletedNotice: UUID?
    @Environment(\.locale) private var locale
    /// r8 A5-01: the pages/address "select" mode had no caller; 报名 keeps its one participant sheet
    /// (RegistrationSheetView 选择参与人信息), so this list only manages participants.
    /// r9 A6-01b: forwarded to the add/edit form (MP addressinfo.js:59-72 `loadBoundPhone`).
    let boundPhoneLoader: (() async -> String?)?
    init(reader: any ProfileReading, coordinator: ParticipantMutationCoordinator? = nil,
         boundPhoneLoader: (() async -> String?)? = nil) {
        self.reader = reader; self.coordinator = coordinator; self.boundPhoneLoader = boundPhoneLoader
    }

    /// pp1: MP address.wxml pins 新增参与人信息 in cy-footer-bar only while `loadState === 'ready'` (list or empty);
    /// loading and the first-load error show no footer.
    private var showsAddFooter: Bool {
        guard let coordinator, coordinator.canPrepare, reader.identity != nil else { return false }
        return snapshotIdentity != nil && snapshotIdentity == reader.identity
    }

    var body: some View {
        let _ = recoveryRevision
        Group {
        if reader.identity == nil {
            ProfileParticipantsSignInState(identifier: "profile.participants.signedOut")
        } else if let coordinator, reader.identity == coordinator.identity,
                  case .outcomeUnknown = coordinator.state {
            Form {
                ParticipantOperationSections(state: coordinator.state, readback: coordinator.readbackState,
                    canReadAgain: reader.isConfigured, actionIssue: recoveryIssue) {
                    guard recoveryVisible, reader.isConfigured, let identity = reader.identity else { return }
                    recoveryIdentity = identity
                    let generation = recoveryGeneration
                    Task {
                        guard recoveryVisible, recoveryGeneration == generation, reader.identity == identity else { return }
                        recoveryIssue = nil; recoveryRevision &+= 1
                        let result = await coordinator.readBackUncertainOutcome()
                        guard recoveryVisible, recoveryGeneration == generation, reader.identity == identity else { return }
                        recoveryIssue = ParticipantScreenIssue.feedback(for: result)
                        recoveryRevision &+= 1
                    }
                }
                .listRowBackground(CYDS.Tone.card)
            }
            .scrollContentBackground(.hidden)
        } else {
        ProfileParticipantListBody(reader: reader, refreshID: refreshID, onSnapshot: { snapshotIdentity = $0 }) { page in
            List {
                if let deletedNotice {
                    // Source danger-confirm step three: the result card, not a passing toast.
                    Section {
                        VStack(alignment: .leading, spacing: 4) {
                            Label {
                                Text("participant.list.deletedTitle").cyText(.bodyMedium)
                            } icon: {
                                Image(systemName: "checkmark.circle.fill").foregroundStyle(CYColor.successText)
                            }
                            Text("participant.list.deletedDetail").cyText(.label).foregroundStyle(CYDS.Tone.text2)
                        }
                        .padding(.vertical, CYDS.Space.x2)
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("participant.list.deleted")
                        .id(deletedNotice)
                    }
                    .listRowBackground(CYDS.Tone.card)
                }
                // MP pages/address `.dz_li`: one row per participant — name + phone, then 编辑 and the × delete.
                // vf 12-11: no card — rows sit on the page (--cy-page-x), name and phone on one line (body, 700,
                // --cy-text-body, 16 pt apart), a 1rpx --cy-border-line under each row.
                Section {
                    ForEach(page.cards) { card in
                        let rowLabel = HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x4) {
                            if card.fullName.isEmpty { Text("profile.participants.unnamed").cyText(.bodyCompact, weight: .bold).foregroundStyle(CYDS.Tone.text2) }
                            else { Text(verbatim: card.fullName).cyText(.bodyCompact, weight: .bold).foregroundStyle(CYDS.Tone.text2) }
                            // Blank phone shows the model's em dash, never an empty line.
                            Text(verbatim: card.phoneText).cyText(.bodyCompact, weight: .bold).monospacedDigit().foregroundStyle(CYDS.Tone.text2)
                                .accessibilityLabel(PageTemplateVoiceOver.spoken(card.phoneText, locale: locale))
                        }
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, CYDS.Space.x1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityElement(children: .combine)
                        .accessibilityAddTraits(.isButton)
                        HStack(alignment: .top, spacing: CYDS.Space.x2) {
                            NavigationLink { ProfileParticipantDetailView(id: card.id, reader: reader, coordinator: coordinator) } label: { rowLabel }
                                .accessibilityIdentifier("profile.participant.\(card.id)")
                            // Mini-program pages/address row: 编辑 and × stay visible beside each participant.
                            if let coordinator, coordinator.canPrepare, reader.identity != nil {
                                // `.dz_li_edit`: 88rpx square, label size, --cy-text-body, underlined.
                                Button { editing = ParticipantRowTarget(id: card.id) } label: {
                                    Text("participant.list.editShort")
                                        .cyText(.label, weight: .regular)
                                        .underline()
                                        .foregroundStyle(CYDS.Tone.text2)
                                        .frame(minWidth: CYDS.Size.touch, minHeight: CYDS.Size.touch)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .pageTemplateControl(label: Text("participant.list.editShort"), traits: .isButton)
                                .accessibilityValue(card.fullName.isEmpty ? Text("profile.participants.unnamed") : Text(verbatim: card.fullName))
                                .accessibilityIdentifier("participant.list.editInline.\(card.id)")
                                // `.dz_li_right`: the thin d_close.png ×, 48rpx glyph in an 88rpx hit area.
                                Button { deleting = ParticipantRowTarget(id: card.id) } label: {
                                    Image(systemName: "xmark").font(.title3.weight(.light)).foregroundStyle(CYDS.Tone.text2)
                                        .frame(minWidth: CYDS.Size.touch, minHeight: CYDS.Size.touch)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .pageTemplateControl(label: Text("participant.form.delete"), traits: .isButton)
                                .accessibilityValue(card.fullName.isEmpty ? Text("profile.participants.unnamed") : Text(verbatim: card.fullName))
                                .accessibilityIdentifier("participant.list.deleteInline.\(card.id)")
                            }
                        }
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets(top: CYDS.Space.x3, leading: CYDS.Space.x2, bottom: CYDS.Space.x2, trailing: CYDS.Space.x2))
                        .listRowSeparator(.visible)
                        .listRowSeparatorTint(CYDS.Tone.hairline)
                        .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            if let coordinator, coordinator.canPrepare, reader.identity != nil {
                                // Direct list entry only opens the existing review/confirm flows; nothing is written here.
                                Button("participant.list.deleteShort", role: .destructive) { deleting = ParticipantRowTarget(id: card.id) } // MP address.wxml 删除
                                    .accessibilityIdentifier("participant.list.delete.\(card.id)")
                                Button("participant.list.editShort") { editing = ParticipantRowTarget(id: card.id) } // MP address.wxml 编辑
                                    .tint(CYDS.Tone.link).accessibilityIdentifier("participant.list.edit.\(card.id)")
                            }
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .environment(\.defaultMinListRowHeight, CYLiquid.rowHeight)
        }
        }
        }
        // MP address.wxml: cy-page-title 参与人信息 — the large left title (Liquid Dark), not an inline bar title.
        .cyLargeTitle("profile.participants.title")
        // Mini-program pages/address pins 新增参与人信息 as the page's primary action (cy-footer-bar, ready only).
        .cyBottomCTA {
            if showsAddFooter {
                Button { showsCreate = true } label: { Text("mpr3.baoming.addParticipant").frame(maxWidth: .infinity) } // MP address.wxml:44 新增参与人信息
                    .buttonStyle(.cy(.primary))
                    .accessibilityIdentifier("participant.list.add")
            }
        }
        .cyLiquidCanvas()
        .onAppear { recoveryGeneration &+= 1; recoveryVisible = true }
        .onDisappear {
            recoveryGeneration &+= 1; recoveryIssue = nil
            recoveryVisible = false; snapshotIdentity = nil
            if let recoveryIdentity { coordinator?.discardReadback(expectedIdentity: recoveryIdentity) }
            recoveryIdentity = nil
        }
        .onChange(of: reader.identity) { _, _ in
            recoveryGeneration &+= 1; recoveryIssue = nil
            if let recoveryIdentity { coordinator?.discardReadback(expectedIdentity: recoveryIdentity) }
            recoveryIdentity = nil; snapshotIdentity = nil
        }
        .cySheet(isPresented: $showsCreate, onDismiss: { deletedNotice = nil; refreshID = UUID() }) { Group {
            if let coordinator {
                NavigationStack { ParticipantFormView(reader: reader, coordinator: coordinator, boundPhoneLoader: boundPhoneLoader) }
            }
        }
        .cySheet(detents: [.large])
        }
        .cySheet(item: $editing, onDismiss: { deletedNotice = nil; refreshID = UUID() }) { target in Group {
            if let coordinator {
                NavigationStack { ParticipantFormView(id: target.id, reader: reader, coordinator: coordinator, boundPhoneLoader: boundPhoneLoader) }
            }
        }
        .cySheet(detents: [.large])
        }
        // pp1: MP × opens cy-danger-confirm straight away (one pop-up): the delete sheet IS that confirmation.
        .cySheet(item: $deleting, onDismiss: { refreshID = UUID() }) { target in Group {
            if let coordinator {
                ParticipantListDeleteView(id: target.id, reader: reader, coordinator: coordinator) { deletedNotice = UUID() }
            }
        }
        .cySheet(detents: [.medium, .large])
        }
        .themeDomain(.player)
    }
}

private struct ParticipantRowTarget: Identifiable { let id: Int }

/// Blank participant text is unknown (em dash, U+2014), never "Not provided" or an empty line.
enum ProfileParticipantDisplay {
    static func text(_ raw: String) -> String {
        raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? ProfileParticipantListPage.unknownMark : raw
    }
}

/// Signed out on pages/address: cy-access-gate kind="login" paints 登录后查看 and 登录, with no subtitle.
@MainActor struct ProfileParticipantsSignInState: View {
    let identifier: String
    @Environment(\.rootSignIn) private var rootSignIn
    var body: some View {
        // pages/address includes cy-access-gate kind="login": title 登录后查看, empty sub, cta 登录.
        ContentUnavailableView {
            Label("nearby.mine.signInTitle", systemImage: "person.crop.circle.badge.exclamationmark")
        } actions: { CYStateActions {
            if rootSignIn.isAvailable {
                Button("mp.common.signIn") { rootSignIn() }
                    .buttonStyle(.cy(.primary))
                    .accessibilityIdentifier(identifier + ".action")
            }
        } }
        .accessibilityIdentifier(identifier)
    }
}

/// pages/address list body. Reads `ProfileParticipantListCoordinator` so a refresh keeps the retained list
/// (source `refreshing` float), a first-load failure is an error (not an empty list), and malformed is unknown.
@MainActor private struct ProfileParticipantListBody<Ready: View>: View {
    let reader: any ProfileReading
    let refreshID: UUID
    let onSnapshot: (ProfileReadIdentity?) -> Void
    let ready: (ProfileParticipantListPage) -> Ready
    @State private var result: Result<ProfileParticipantListFacts, Error>?
    @State private var retained: ProfileParticipantListFacts?
    @State private var retainedIdentity: ProfileReadIdentity?
    @State private var generation: UInt64 = 0
    @State private var loadOwner = ManualMapReadTaskOwner()

    init(reader: any ProfileReading, refreshID: UUID, onSnapshot: @escaping (ProfileReadIdentity?) -> Void,
         @ViewBuilder ready: @escaping (ProfileParticipantListPage) -> Ready) {
        self.reader = reader; self.refreshID = refreshID; self.onSnapshot = onSnapshot; self.ready = ready
    }

    private var page: ProfileParticipantListPage {
        ProfileParticipantListCoordinator.project(list: result, retained: retainedIdentity == reader.identity ? retained : nil)
    }

    var body: some View {
        let page = page
        Group {
            if reader.isConfigured && page.phase == .loading {
                List {
                    CYSkeleton(variant: .row, label: "participant.form.loadingFirst") // k60 #95, P42; label says what loads (参与人信息)
                        .listRowBackground(Color.clear)
                }
                .scrollContentBackground(.hidden)
                .accessibilityIdentifier("profile.participants.loading")
            } else {
            VStack(spacing: 0) {
                if page.isRefreshing {
                    // Source: 正在更新参与人信息… shows above the kept list while a newer read runs.
                    // vf 12-11 `.dz-refreshing.cy-refresh-float`: a label-size pill on bg-elevated, no spinner.
                    Text("profile.participants.refreshing")
                        .cyText(.label, weight: .regular)
                        .foregroundStyle(CYDS.Tone.text2)
                        .padding(.vertical, CYDS.Space.x1)
                        .padding(.horizontal, CYDS.Space.x3)
                        .background(CYDS.Tone.card, in: Capsule())
                        .padding(.vertical, CYDS.Space.x2)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("profile.participants.refreshing")
                }
                switch page.phase {
                case .loading:
                    Color.clear
                case .empty:
                    ProfileEmptyState(title: "profile.participants.empty", hint: "profile.participants.emptyHint", symbol: "person.2", identifier: "profile.participants.empty")
                case .error:
                    failure
                case .unknown:
                    ContentUnavailableView {
                        Label("profile.participants.unknown", systemImage: "questionmark.circle")
                    } description: {
                        Text("profile.retryHint")
                    } actions: { CYStateActions {
                        Button("action.retry") { loadOwner.start { await reload() } }
                            .buttonStyle(.cy(.secondary))
                            .accessibilityIdentifier("profile.participants.retry")
                    } }
                    .accessibilityIdentifier("profile.participants.unknown")
                case .ready:
                    ready(page)
                }
            }
            }
        }
        .overlay {
            if !reader.isConfigured {
                ContentUnavailableView("profile.unavailable", systemImage: "network.slash", description: Text("auth.notConfigured"))
                    .accessibilityIdentifier("profile.participants.unavailable")
            }
        }
        // A5-04 (native spec §3.1): pull to refresh is the one refresh; no duplicate toolbar button.
        .refreshable { await loadOwner.run { await reload() } }
        .task(id: ProfileParticipantListLoadKey(identity: reader.identity, refreshID: refreshID)) {
            loadOwner.activate(); await loadOwner.run { await reload() }
        }
        .onDisappear { loadOwner.deactivate(); generation &+= 1 }
    }

    @ViewBuilder private var failure: some View {
        if case .failure(let error)? = result, Self.isSignIn(error) {
            ProfileParticipantsSignInState(identifier: "profile.participants.signIn")
        } else {
            ContentUnavailableView {
                Label("profile.participants.loadFailed", systemImage: "exclamationmark.triangle")
            } description: {
                Text(LocalizedStringKey(Self.failureDetailKey(result)))
            } actions: { CYStateActions {
                Button("action.retry") { loadOwner.start { await reload() } }
                    .buttonStyle(.cy(.secondary))
                    .accessibilityIdentifier("profile.participants.retry")
            } }
            .accessibilityIdentifier("profile.participants.error")
        }
    }

    private static func isSignIn(_ error: Error) -> Bool {
        error as? APIError == .unauthorized || (error as? ProfileReadFailure)?.isUnauthorized == true
    }

    /// Source fallbacks: network 网络异常，请重试; abnormal status 服务暂不可用，请稍后重试; otherwise 参与人信息加载失败.
    private static func failureDetailKey(_ result: Result<ProfileParticipantListFacts, Error>?) -> String {
        guard case .failure(let error)? = result else { return "profile.retryHint" }
        if error is URLError { return "profile.participants.network" }
        if let api = error as? APIError, case .httpStatus = api { return "profile.participants.serviceUnavailable" }
        return "profile.retryHint"
    }

    private func reload() async {
        generation &+= 1
        let request = generation, identity = reader.identity
        if case .success(let facts)? = result { retained = facts; retainedIdentity = identity }
        if retainedIdentity != identity { retained = nil; retainedIdentity = nil }
        result = nil
        onSnapshot(retained == nil ? nil : identity)
        guard reader.isConfigured, identity != nil else { return }
        do {
            let facts: ProfileParticipantListFacts
            if let factsReader = reader as? any ProfileParticipantListFactsReading {
                facts = try await factsReader.profileParticipantListFacts()
            } else {
                facts = ProfileParticipantListFacts(rows: try await reader.profileParticipants(), total: nil)
            }
            guard generation == request, !Task.isCancelled, reader.identity == identity else { return }
            result = .success(facts); retained = facts; retainedIdentity = identity
            onSnapshot(identity)
        } catch {
            guard generation == request, !Task.isCancelled, reader.identity == identity else { return }
            result = .failure(error)
            if retained == nil { onSnapshot(nil) }
        }
    }
}

private struct ProfileParticipantListLoadKey: Hashable {
    let identity: ProfileReadIdentity?
    let refreshID: UUID
}

/// List-initiated delete (MP pages/address × → cy-danger-confirm `address.delete`): loads the row, then the sheet
/// itself is the one danger confirmation (what, why, irreversible, what stays). Cancel writes nothing; a rejected
/// delete keeps the confirmation open with the reason above it; an unknown outcome offers readback only (no resend).
@MainActor
struct ParticipantListDeleteView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var model: ParticipantFormModel
    private let onDeleted: (() -> Void)?
    init(id: Int, reader: any ProfileReading, coordinator: ParticipantMutationCoordinator, onDeleted: (() -> Void)? = nil) {
        _model = StateObject(wrappedValue: ParticipantFormModel(id: id, reader: reader, coordinator: coordinator))
        self.onDeleted = onDeleted
    }

    /// The row being deleted, as the confirmation's first lines (blank values are the em dash).
    private var deleteSummary: String {
        ProfileParticipantDisplay.text(model.draft.fullName) + "\n" + ProfileParticipantDisplay.text(model.draft.mobilePhone)
    }

    var body: some View {
        Group {
            if model.showsOwnedUnknown {
                Form {
                    ParticipantOperationSections(state: model.coordinator.state, readback: model.coordinator.readbackState, canReadAgain: model.canReadBack, actionIssue: model.issue) { Task { await model.readBack() } }
                        .listRowBackground(CYDS.Tone.card)
                }
                .scrollContentBackground(.hidden)
                .cyLiquidCanvas()
            } else if model.loading || (model.loaded && !model.hasCurrentProjection) {
                Form {
                    CYSkeleton(variant: .formSection, label: "cy.state.loading") // k60 #95 detail, P42
                        .listRowBackground(Color.clear)
                }
                .scrollContentBackground(.hidden)
                .cyLiquidCanvas()
            } else if !model.loaded {
                ParticipantLoadFailureView(issue: model.issue) { Task { await model.load() } }
                    .cyLiquidCanvas()
            } else {
                // Mini-program cy-danger-confirm (utils/danger-actions.js): what, why, irreversible, what stays.
                MemberParticipantDeleteConfirmSheet(
                    summary: deleteSummary,
                    onCancel: { model.cancelConfirmation() }
                ) {
                    guard !model.busy, model.canMutate else { return }
                    model.prepareDelete()
                    Task { if await model.confirmMutation() { onDeleted?(); dismiss() } }
                }
                // MP dc.busyOn / dc.failed: progress and the refusal reason stay inside the same confirmation.
                .safeAreaInset(edge: .top, spacing: 0) { deleteFeedback }
            }
        }
        .interactiveDismissDisabled(model.busy)
        .task(id: model.reader.identity) { await model.load() }
        .onDisappear { model.disappear() }
        .themeDomain(.player)
    }

    private var deleteFeedback: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            if let issue = model.issue { ParticipantIssueText(issue: issue) }
            ParticipantOperationSections(state: model.coordinator.state, readback: model.coordinator.readbackState, canReadAgain: model.canReadBack, actionIssue: model.issue) { Task { await model.readBack() } }
        }
        .cyText(.label)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, CYDS.Space.pageX)
        .padding(.top, CYDS.Space.x4)
    }
}

@MainActor
struct ProfileParticipantDetailView: View {
    let id: Int
    let reader: any ProfileReading
    let coordinator: ParticipantMutationCoordinator?
    init(id: Int, reader: any ProfileReading, coordinator: ParticipantMutationCoordinator? = nil) {
        self.id = id; self.reader = reader; self.coordinator = coordinator
    }
    private var usesManagement: Bool {
        guard let coordinator else { return false }
        if coordinator.isConfigured { return true }
        guard reader.identity != nil, reader.identity == coordinator.identity else { return false }
        if case .outcomeUnknown = coordinator.state { return true }; return false
    }
    var body: some View {
        Group {
            if let coordinator, usesManagement {
                ParticipantManagementDetailView(id: id, reader: reader, coordinator: coordinator)
            } else {
                ProfileReadScreen(reader: reader, accessibilityPrefix: "profile.participant.detail", load: { try await reader.profileParticipant(id: id) }) { participant in
                    List {
                        Section("profile.participants.contact") {
                            // Blank name or phone is unknown: em dash, never an invented value.
                            LabeledContent("profile.participants.name") {
                                Text(verbatim: ProfileParticipantDisplay.text(participant.fullName)).textSelection(.enabled)
                            }
                            LabeledContent("profile.participants.phone") {
                                Text(verbatim: ProfileParticipantDisplay.text(participant.mobilePhone)).monospacedDigit().textSelection(.enabled)
                            }
                        }
                        if !participant.oneLineAddress.isEmpty {
                            Section("profile.participants.savedAddress") {
                                Text(verbatim: participant.oneLineAddress).textSelection(.enabled)
                            }
                        }
                    }
                }
                .appNavigationTitle("profile.participants.detail")
                .navigationBarTitleDisplayMode(.inline)
            }
        }
        .themeDomain(.player)
    }
}
