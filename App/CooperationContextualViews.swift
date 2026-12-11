import SwiftUI

@MainActor final class CoopInvitationReadModel: ObservableObject {
    struct Permit: Equatable { let id: UUID; let session: CoopFlowSession?; let kind: CoopFlowTargetKind }
    let reader: any CoopFlowReading
    let operationScope: String?
    @Published private(set) var kind: CoopFlowTargetKind = .merchant
    @Published private(set) var topics: [CoopFlowOwnedTopic] = []
    @Published private(set) var candidates: [CoopFlowTargetCandidate] = []
    /// Club member counts from CoopInviteIndexReadiness. Unknown is an em dash. Merchants are absent.
    @Published private(set) var memberCounts: [String: CoopInviteIndexReadiness.Count] = [:]
    @Published private(set) var topicID: Int?
    @Published private(set) var selected: Set<String> = []
    @Published private(set) var topicsFailed = false
    @Published private(set) var targetsFailed = false
    /// MP `topicsState/targetsState === 'permission'`: the failure was a refusal (当前身份不能…), not a load error.
    @Published private(set) var topicsRefused = false
    @Published private(set) var targetsRefused = false
    @Published private(set) var topicsBusy = false
    @Published private(set) var targetsBusy = false
    @Published private(set) var hasMore = true
    private var topicsReady = false, targetsReady = false
    private var page = 1, failedPage: Int?
    @Published private var visible = false
    @Published private var active = false
    private var generation = UUID(), topicRun: UUID?, targetRun: UUID?
    private var session: CoopFlowSession?
    /// MC8-31-1: route presets (`type` / `toId` / `topicId`). They survive reloads; the matching rows are chosen once loaded.
    private(set) var presetTopicID: Int?
    private(set) var presetTargetID: Int?
    private(set) var presetOriginApplyID: Int?
    init(reader: any CoopFlowReading, operationScope: String?) { self.reader = reader; self.operationScope = operationScope; session = reader.session }
    /// Call before the first appear. `kind` follows MP `type` (0 merchant, 1 club).
    func applyRoutePreset(kind: CoopFlowTargetKind?, targetID: Int?, topicID: Int?, originApplyID: Int? = nil) {
        if let kind { self.kind = kind }
        presetTargetID = targetID.flatMap { $0 > 0 ? $0 : nil }
        presetTopicID = topicID.flatMap { $0 > 0 ? $0 : nil }
        presetOriginApplyID = originApplyID.flatMap { $0 > 0 ? $0 : nil }
    }
    /// The route topic once it is among the loaded owned topics.
    var lockedTopic: CoopFlowOwnedTopic? { presetTopicID == nil ? nil : topic }
    /// The route target once it is in the loaded directory.
    var lockedTarget: CoopFlowTargetCandidate? {
        guard let presetTargetID, isCurrent else { return nil }
        return candidates.first { $0.recipient.id == presetTargetID }
    }
    /// MC8-31-3: topics loaded without error and none can be linked.
    var topicsLoadedEmpty: Bool { isCurrent && topicsReady && !topicsBusy && !topicsFailed && topics.isEmpty }
    var permit: Permit { .init(id: generation, session: session, kind: kind) }
    var isCurrent: Bool { visible && active && session != nil && session == reader.session }
    var busy: Bool { topicsBusy || targetsBusy }
    var topic: CoopFlowOwnedTopic? { isCurrent ? topics.first { $0.id == topicID } : nil }
    private func accepts(_ value: Permit) -> Bool { isCurrent && value == permit && !Task.isCancelled }
    func appear(active: Bool) -> Permit {
        if session != reader.session { reset() }
        visible = true; self.active = active; return permit
    }
    func disappear() { visible = false; invalidateRuns() }
    func sceneChanged(active: Bool) { self.active = active; if !active { invalidateRuns() } }
    func identityChanged() { reset() }
    private func invalidateRuns() { generation = UUID(); topicRun = nil; targetRun = nil; topicsBusy = false; targetsBusy = false }
    private func reset() {
        invalidateRuns(); session = reader.session; topics = []; candidates = []; memberCounts = [:]; topicID = nil; selected = []
        topicsReady = false; targetsReady = false; topicsFailed = false; targetsFailed = false; topicsRefused = false; targetsRefused = false; page = 1; failedPage = nil; hasMore = true
    }
    func changeKind(_ value: CoopFlowTargetKind, permit old: Permit) -> Permit? {
        guard accepts(old), !busy, value != kind else { return nil }
        kind = value; reset(); return permit
    }
    func chooseTopic(_ id: Int?, permit value: Permit) {
        guard accepts(value), !topicsBusy, id == nil || topics.contains(where: { $0.id == id }) else { return }
        topicID = id
    }
    func toggle(_ id: String, permit value: Permit) {
        guard accepts(value), targetsReady, !targetsBusy, candidates.contains(where: { $0.id == id }) else { return }
        if selected.contains(id) { selected.remove(id) } else { selected.insert(id) }
    }
    func contexts(permit value: Permit) -> [CoopFlowInvitationContext]? {
        guard accepts(value), topicsReady, targetsReady, !busy, let topic, topic.inviteWindowOpen == true, !selected.isEmpty else { return nil }
        let result = candidates.filter { selected.contains($0.id) }.compactMap {
            CoopFlowInvitationContext(candidate: $0, topic: topic, scope: operationScope, session: session, originApplyID: presetOriginApplyID)
        }
        return result.count == selected.count ? result : nil
    }
    func loadInitial(_ value: Permit) async {
        guard accepts(value) else { return }
        if !topicsReady { await readTopics(value, requested: 1, append: false) }
        guard accepts(value) else { return }
        if !targetsReady { await retryTargets(value) }
    }
    func retryTopics(_ value: Permit) async {
        let requested = failedPage ?? 1
        await readTopics(value, requested: requested, append: requested > 1)
    }
    func more(_ value: Permit) async {
        guard topicsReady, hasMore, !topicsFailed else { return }
        await readTopics(value, requested: page, append: true)
    }
    private func refuses(_ error: Error) -> Bool {
        if let e = error as? CoopFlowFailure {
            switch e { case .permission, .disabled, .stale: return true; case .server(let code, _): return code == 401 || code == 403; default: break }
        }
        if let e = error as? APIError {
            switch e { case .unauthorized, .notConfigured: return true; case .httpStatus(let code): return code == 401 || code == 403; default: break }
        }
        return false
    }
    private func readTopics(_ value: Permit, requested: Int, append: Bool) async {
        guard accepts(value), !topicsBusy, requested > 0 else { return }
        let run = UUID(); topicRun = run; topicsBusy = true; topicsFailed = false
        defer { if topicRun == run { topicRun = nil; topicsBusy = false } }
        do {
            let result = try await reader.read(.ownedTopics(kind: value.kind, scope: operationScope, page: requested), isCurrent: { [weak self] in
                guard let self else { return false }; return self.accepts(value) && self.topicRun == run
            })
            guard accepts(value), topicRun == run else { return }
            guard let rows = result["rows"].rows else { throw CoopFlowFailure.malformed }
            let parsed = rows.compactMap(CoopFlowOwnedTopic.init)
            guard parsed.count == rows.count, Set(parsed.map(\.id)).count == parsed.count else { throw CoopFlowFailure.malformed }
            var seen = Set((append ? topics : []).map(\.id))
            topics = (append ? topics : []) + parsed.filter { seen.insert($0.id).inserted }
            if let id = topicID, !topics.contains(where: { $0.id == id }) { topicID = nil }
            if topicID == nil, let preset = presetTopicID, topics.contains(where: { $0.id == preset }) { topicID = preset }
            topicsReady = true; failedPage = nil; hasMore = rows.count == 20; page = requested + 1
        } catch {
            guard accepts(value), topicRun == run else { return }
            topicsFailed = true; failedPage = requested; topicsRefused = refuses(error)
            if refuses(error) { topics = []; topicID = nil; topicsReady = false; hasMore = true; page = 1; failedPage = 1 }
        }
    }
    func retryTargets(_ value: Permit) async {
        guard accepts(value), !targetsBusy else { return }
        let run = UUID(); targetRun = run; targetsBusy = true; targetsFailed = false
        defer { if targetRun == run { targetRun = nil; targetsBusy = false } }
        do {
            let result = try await reader.read(value.kind == .merchant ? .merchants(name: nil) : .clubs(name: nil), isCurrent: { [weak self] in
                guard let self else { return false }; return self.accepts(value) && self.targetRun == run
            })
            guard accepts(value), targetRun == run else { return }
            guard let rows = result.rows else { throw CoopFlowFailure.malformed }
            let parsed = rows.compactMap { CoopFlowTargetCandidate(kind: value.kind, row: $0) }
            guard parsed.count == rows.count, Set(parsed.map(\.id)).count == parsed.count else { throw CoopFlowFailure.malformed }
            let directory = CoopInviteIndexReadiness.targets(kind: value.kind, loading: false, payload: result, failed: false)
            guard directory.phase == .ready || directory.phase == .empty else { throw CoopFlowFailure.malformed }
            candidates = parsed
            memberCounts = Dictionary(uniqueKeysWithValues: directory.rows.compactMap { row in row.memberCount.map { (row.id, $0) } })
            selected.formIntersection(Set(parsed.map(\.id))); targetsReady = true
            if let preset = presetTargetID, let target = parsed.first(where: { $0.recipient.id == preset }) { selected = [target.id] }
        } catch {
            guard accepts(value), targetRun == run else { return }
            targetsFailed = true; targetsRefused = refuses(error)
            if refuses(error) { candidates = []; memberCounts = [:]; selected = []; targetsReady = false }
        }
    }
}

/// Original send receipts for `pages/coop/invite`. The 核销据点 card is `CoopInviteSupplyStationSection` (after ③).
@MainActor struct CoopInviteReceiptSections: View {
    let reader: any CoopFlowReading
    /// MC7-31-2: MP `unknownTargets` — the 原请求 block shows only after a send whose outcome is unknown.
    var showsRequests = false
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @QuestifyReduceMotion private var reduceMotion
    @State private var requests = Load.loading
    @State private var requestRows: [CoopFlowJSON] = []
    @State private var requestCursor: String?
    @State private var requestsHaveMore = false
    @State private var loadingMoreRequests = false
    /// MC8-31-6: 查看已发出邀请 → 协作列表 · 我发出的 when the list pushed this page (MP `checkUnknownInvites`).
    @Environment(\.coopInviteSent) private var showSentInvites
    private enum Load: Equatable { case idle, loading, empty, failed, ready }
    private struct RequestKey: Hashable { let session: Bool; let shows: Bool }
    var body: some View {
        Group {
            if showsRequests {
                Section {
                    sectionTitle(appLocalized("coop.inviteRequests.title", locale: locale))
                    Text("coop.inviteRequests.warning")
                        .cyText(.meta).foregroundStyle(CYColor.warningText).fixedSize(horizontal: false, vertical: true)
                    requestBody
                }
                .accessibilityIdentifier("cooperation.invite.unknownOutcome")
            }
        }
        .task(id: RequestKey(session: reader.session != nil, shows: showsRequests)) { if showsRequests { await loadRequests() } }
    }
    private func sectionTitle(_ title: String) -> some View {
        Text(verbatim: title)
            .cyText(.sectionTitle)
            .foregroundStyle(CYColor.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }
    private var rowGap: CGFloat { dynamicTypeSize.isAccessibilitySize ? CYSpacing.sm : CYSpacing.xxs }
    @ViewBuilder private var requestBody: some View {
        if reader.session == nil { Text("cooperation.login").cyText(.body).foregroundStyle(CYColor.textSecondary).fixedSize(horizontal: false, vertical: true) }
        else {
            switch requests {
            case .idle, .loading:
                CYSkeleton(variant: .row, label: "coop.inviteRequests.loading")
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            case .empty:
                Text("coop.inviteRequests.empty")
                    .cyText(.body).foregroundStyle(CYColor.textSecondary).fixedSize(horizontal: false, vertical: true)
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            case .failed:
                // MP wxml:24 cy-empty kind=error: title 邀请结果仍待确认 over the reason.
                VStack(alignment: .leading, spacing: rowGap) {
                    Label("mpr3.coop.invite.receiptPending", systemImage: "exclamationmark.triangle")
                        .cyText(.bodyMedium).foregroundStyle(CYColor.warningText)
                    Text("coop.inviteRequests.failed")
                        .cyText(.body).foregroundStyle(CYColor.textSecondary)
                }
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("cooperation.invite.receiptPending")
                CYPillButton(verbatim: appLocalized("action.retry", locale: locale), style: .secondary, fullWidth: dynamicTypeSize.isAccessibilitySize) { Task { await loadRequests() } }
            case .ready:
                // MP coop/invite/index.wxml:24: human copy per row; raw state / requestId stay hidden.
                ForEach(Array(requestRows.enumerated()), id: \.offset) { _, row in
                    valueLine(stateLine(row["state"].text), style: .bodyMedium, color: CYColor.textPrimary)
                }
                if requestsHaveMore {
                    Button { Task { await loadMoreRequests() } } label: {
                        HStack { Text("merchantCoop.invite.requests.more"); if loadingMoreRequests { Spacer(); ProgressView() } }
                            .frame(minHeight: CYSpacing.minTouchTarget)
                    }
                    .disabled(loadingMoreRequests)
                    .accessibilityIdentifier("cooperation.invite.requests.more")
                }
            }
            if let showSentInvites {
                Button { showSentInvites() } label: {
                    Text("merchantCoop.invite.viewSent").frame(minHeight: CYSpacing.minTouchTarget)
                }
                .accessibilityIdentifier("cooperation.invite.viewSent")
            }
        }
    }
    private func stateLine(_ state: String?) -> String {
        state == "CREATED" ? appLocalized("coop.inviteRequests.created", locale: locale)
                           : appLocalized("coop.inviteRequests.unconfirmed", locale: locale)
    }
    private func valueLine(_ text: String?, style: CYTextStyle, color: Color) -> some View {
        Text(verbatim: text ?? "—").accessibilityLabel(PageTemplateVoiceOver.spoken(optional: text))
            .cyText(style)
            .foregroundStyle(color)
            .fixedSize(horizontal: false, vertical: true)
    }
    private func loadRequests() async {
        guard reader.session != nil else { requests = .idle; return }
        requests = .loading; requestCursor = nil; requestsHaveMore = false
        do {
            let page = try await reader.read(.inviteRequests(before: nil, limit: 20))
            let rows = page["rows"].rows ?? []
            requestRows = rows
            acceptCursor(page, before: nil)
            requests = rows.isEmpty ? .empty : .ready
        } catch { requests = .failed }
    }
    /// MC8-31-6 (coop-invite-request.js:66-73): `nextCursor` pages older requests; an inconsistent cursor stops paging.
    private func acceptCursor(_ page: CoopFlowJSON, before: String?) {
        let next = page["nextCursor"].text ?? page["nextCursor"].integer.map(String.init)
        let more = page["hasMore"].flag == true
        if more, let next, CoopFlowRead.validInviteCursor(next), before.map({ next.count < $0.count || (next.count == $0.count && next < $0) }) ?? true {
            requestCursor = next; requestsHaveMore = true
        } else { requestCursor = nil; requestsHaveMore = false }
    }
    private func loadMoreRequests() async {
        guard reader.session != nil, requestsHaveMore, !loadingMoreRequests, let before = requestCursor else { return }
        loadingMoreRequests = true
        defer { loadingMoreRequests = false }
        do {
            let page = try await reader.read(.inviteRequests(before: before, limit: 20))
            let rows = page["rows"].rows ?? []
            requestRows += rows
            acceptCursor(page, before: before)
        } catch { requestsHaveMore = false; requests = .failed }
    }
}

@MainActor struct CoopFlowNewInvitationView: View {
    let reader: any CoopFlowReading
    let operationScope: String?
    /// MC8-31-1: MP `type` (0 merchant, 1 club). Nil keeps the page default.
    var initialType: Int? = nil
    /// MC8-31-4: a fixed recipient (coop/list 回邀约 / 发邀约, or `toId`). The picker is skipped.
    var lockedTarget: CoopInviteLockedTarget? = nil
    /// MC8-31-2: a fixed topic (`topicId`).
    var initialTopicID: Int? = nil
    /// MP `originApplyId` on the new-invitation page.
    var originApplyID: Int? = nil
    private struct Identity: Hashable { let reader: ObjectIdentifier; let scope: String? }
    var body: some View {
        if reader.session == nil {
            // MC7-31-1: one signed-out state (MP coop/invite/index.wxml:11 登录后发起协作邀请 + 去登录), not per-section text.
            Form {
                MerchantCoopSignInState(title: "merchantCoop.invite.signIn", identifier: "cooperation.invite.signIn")
                    .listRowBackground(Color.clear)
            }.scrollContentBackground(.hidden).cyGroupedBackground()
            .cyMiniListScreen().navigationTitle("context.coop.new").navigationBarTitleDisplayMode(.inline)
        } else {
            CoopInvitationReadContent(reader: reader, operationScope: operationScope, initialType: lockedTarget?.type ?? initialType,
                                      lockedTarget: lockedTarget, initialTopicID: initialTopicID, originApplyID: originApplyID)
                .id(Identity(reader: ObjectIdentifier(reader), scope: operationScope))
        }
    }
}
@MainActor private struct CoopInvitationReadContent: View {
    @Environment(\.dismiss) private var dismiss
    let reader: any CoopFlowReading
    let operationScope: String?
    @StateObject private var model: CoopInvitationReadModel
    @State private var search = ""
    @State private var editing: [CoopFlowInvitationContext] = []
    @State private var showEditor = false
    @State private var sendOutcomeUnknown = false
    @Environment(\.coopInviteSent) private var inviteSent
    @Environment(\.cooperationNearbyDestination) private var nearbyDestination
    @Environment(\.cooperationTopicNearbyDestination) private var topicNearbyDestination
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.coopTopicPublishDestination) private var topicPublishDestination
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @QuestifyReduceMotion private var reduceMotion
    @State private var publishingTopic = false
    /// MP coop/invite wxml:51-66 ② 合作条款 lives on the page between ① and ③ (shareMode 0 / 2 + fee).
    @State private var fixedTerms = false
    @State private var fee = ""
    @FocusState private var feeFocused: Bool
    /// MP wxml:114-131 核销据点: per merchant memberId, the confirmed stations and the chosen one.
    @State private var stationsRequired = false
    @State private var stationLists: [Int: [CoopInviteStationOption]] = [:]
    @State private var stationPicks: [Int: CoopInviteStationOption] = [:]
    private var stationMerchants: [CoopInviteStationMerchant] {
        guard model.isCurrent, model.kind == .merchant else { return [] }
        return model.candidates.filter { model.selected.contains($0.id) && $0.kind == .merchant }
            .map { CoopInviteStationMerchant(id: $0.recipient.id, name: $0.name) }
    }
    private var stationsReady: Bool {
        CoopInviteSupplyStations.ready(required: stationsRequired, merchantIDs: stationMerchants.map(\.id),
                                       stations: stationLists, picks: stationPicks)
    }
    private var termsReady: Bool {
        !fixedTerms || Double(fee.trimmingCharacters(in: .whitespacesAndNewlines)).map { $0 > 0 } == true
    }
    private let lockedTargetPreset: CoopInviteLockedTarget?
    private let initialTopicID: Int?
    init(reader: any CoopFlowReading, operationScope: String?, initialType: Int? = nil,
         lockedTarget: CoopInviteLockedTarget? = nil, initialTopicID: Int? = nil, originApplyID: Int? = nil) {
        self.reader = reader; self.operationScope = operationScope
        self.lockedTargetPreset = lockedTarget; self.initialTopicID = initialTopicID
        let model = CoopInvitationReadModel(reader: reader, operationScope: operationScope)
        model.applyRoutePreset(kind: initialType.flatMap(CoopFlowTargetKind.init(rawValue:)),
                               targetID: lockedTarget?.toID, topicID: initialTopicID, originApplyID: originApplyID)
        _model = StateObject(wrappedValue: model)
    }
    /// MP fallback names when the route target is not in the loaded directory (该俱乐部 / 该商家).
    private var lockedTargetTitle: String? {
        guard let preset = lockedTargetPreset else { return nil }
        if let found = model.lockedTarget { return found.name }
        if !preset.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return preset.name }
        return appLocalized(preset.type == CoopFlowTargetKind.club.rawValue ? "merchantCoop.invite.lockedClub" : "merchantCoop.invite.lockedMerchant", locale: locale)
    }
    private var filtered: [CoopFlowTargetCandidate] {
        guard model.isCurrent else { return [] }
        return search.isEmpty ? model.candidates : model.candidates.filter { $0.name.localizedCaseInsensitiveContains(search) }
    }
    /// MP `.card-tit`: `--cy-font-body` 700 in title colour; `*` in the danger colour for a required card.
    private func inviteCardTitle(_ key: LocalizedStringKey, required: Bool = false) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: CYSpacing.xs) {
            Text(key).cyText(.bodyCompact, weight: .bold).foregroundStyle(CYColor.textPrimary)
            if required { Text(verbatim: "*").cyText(.bodyCompact, weight: .bold).foregroundStyle(CYColor.dangerText).accessibilityHidden(true) }
        }
        .accessibilityAddTraits(.isHeader)
        .listRowSeparator(.hidden)
    }
    /// MP `.terms-option`: 44 pt, 10 pt side padding, radius `--cy-radius-md`, `--cy-bg-card-2`, label 12; selected = title
    /// colour + 1 pt solid-action ring + check (`.terms-option-mark`).
    private func inviteTermsOption(_ title: LocalizedStringKey, selected: Bool, identifier: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: CYSpacing.sm) {
                Text(title).cyText(.caption).foregroundStyle(selected ? CYColor.textPrimary : CYColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: CYSpacing.sm)
                Image(systemName: "checkmark").imageScale(.medium).foregroundStyle(CYColor.actionPrimaryBg)
                    .opacity(selected ? 1 : 0).accessibilityHidden(true)
            }
            .padding(.horizontal, CoopInvMetric.inlinePaddingX)
            .frame(maxWidth: .infinity, minHeight: CYSpacing.minTouchTarget, alignment: .leading)
            .background(CYColor.bgSurfaceSubtle, in: RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous)
                    .strokeBorder(CYColor.actionPrimaryBg, lineWidth: 1).opacity(selected ? 1 : 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.cyPressable)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier(identifier)
    }
    /// MP `.target-action`: min 56×30 pill, 1 pt `--cy-border-card` outline, label 12 600; 已选 on `--cy-bg-card-2`.
    private func inviteTargetAction(_ chosen: Bool) -> some View {
        Text(LocalizedStringKey(chosen ? "vfo.coop.invite.target.selected" : "mp.seats.invite"))
            .cyText(.caption, weight: .semibold)
            .foregroundStyle(chosen ? CYColor.textTertiary : CYColor.textPrimary)
            .padding(.horizontal, CYSpacing.sm)
            .frame(minWidth: CoopInviteMetric.actionMinWidth, minHeight: CoopInviteMetric.actionHeight)
            .background(chosen ? CYColor.bgSurfaceSubtle : Color.clear, in: Capsule())
            .overlay { Capsule().strokeBorder(CYColor.borderSubtle, lineWidth: 1) }
    }
    var body: some View {
        let permit = model.permit
        Form {
            // MP coop/invite wxml:13-27: send receipts and the unknown-result lookup sit above ① 关联主题.
            CoopInviteReceiptSections(reader: reader, showsRequests: sendOutcomeUnknown)
            Section {
                // vf 12-11: MP `.card-tit` sits inside the white card (body 700) with the required mark.
                inviteCardTitle("mpr3.coop.invite.topicTitle", required: true)
                // MP wxml:31-34, 43: 正在刷新主题… while a loaded list re-reads; 主题加载失败 + 重试 on failure.
                if model.topicsBusy, !model.topics.isEmpty {
                    Text("mpr3.coop.invite.topicsRefreshing").cyText(.meta).foregroundStyle(CYColor.textTertiary)
                        .cyShimmer(active: true)
                }
                if model.topicsFailed {
                    // fix/1130-ui-b B14 (coop/invite wxml:41): no permission / not found offers 返回, not 重试.
                    CYInlineError(model.topicsRefused ? "mpr3.coop.invite.topicsForbidden" : "mpr3.coop.invite.topicsFailed", retryTitle: model.topicsRefused ? "action.back" : "action.retry") {
                        if model.topicsRefused { dismiss() } else { Task { await model.retryTopics(permit) } }
                    }
                        .disabled(model.topicsBusy)
                }
                if let locked = model.lockedTopic {
                    CoopInviteLockedRow(title: locked.name, detail: "merchantCoop.invite.lockedTopicScope", identifier: "cooperation.invite.lockedTopic")
                } else if model.topicsLoadedEmpty {
                    // MC8-31-3 (wxml:46): 还没有可关联的主题 + 先发布主题.
                    CYEmptyState("merchantCoop.invite.noTopics",
                                 actionTitle: topicPublishDestination == nil ? nil : "merchantCoop.invite.publishTopic",
                                 actionIdentifier: "cooperation.invite.publishTopic",
                                 action: { publishingTopic = true })
                } else {
                Picker("context.coop.topic", selection: Binding(get: { model.isCurrent ? model.topicID : nil }, set: { model.chooseTopic($0, permit: permit) })) {
                    Text("mpr3.coop.invite.chooseTopic").tag(Optional<Int>.none)
                    ForEach(model.isCurrent ? model.topics : []) { row in
                        Text(verbatim: [row.name, row.startDate, row.address].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")).tag(Optional(row.id))
                    }
                }.disabled(model.topicsBusy)
                }
                // Mini `.card-hint--warn`: topic not in its recruiting window.
                if model.topic != nil, model.topic?.inviteWindowOpen != true {
                    Text("mpr3.coop.invite.closed").cyText(.caption).foregroundStyle(CYColor.warningText).listRowSeparator(.hidden)
                }
                if model.lockedTopic == nil, model.hasMore, !model.topics.isEmpty { Button("context.picker.more") { Task { await model.more(permit) } }.disabled(model.topicsBusy || model.topicsFailed) }
            }
            // MP wxml:51-66: ② 合作条款 — 引流合作（不产生现金结算） or the per-kind fee, with ¥ amount + unit.
            Section {
                inviteCardTitle("mpr3.coop.invite.termsTitle")
                // MP `.terms-options`: two 44 pt option rows on `--cy-bg-card-2`, radius `--cy-radius-md`, gap 8; the chosen one
                // has the 1 pt solid-action ring, primary text and a check.
                VStack(spacing: CYSpacing.sm) {
                    inviteTermsOption("cooperation.invite.terms.traffic", selected: !fixedTerms, identifier: "cooperation.invite.terms.traffic") { fixedTerms = false }
                    inviteTermsOption(LocalizedStringKey(model.kind == .club ? "cooperation.invite.fee.club" : "cooperation.invite.fee.merchant"),
                                      selected: fixedTerms, identifier: "cooperation.invite.terms.fee") { fixedTerms = true }
                }
                .cyHaptic(.selection, trigger: fixedTerms)
                .accessibilityElement(children: .contain)
                .accessibilityLabel(Text("cooperation.invite.terms"))
                .accessibilityIdentifier("cooperation.invite.terms")
                .listRowSeparator(.hidden)
                if fixedTerms {
                    // MP `.fee-row`: label left; ¥ + 60 pt input on `--cy-bg-card-2` (radius 8, 44 tall) + unit right.
                    HStack(spacing: CYSpacing.sm) {
                        Text(LocalizedStringKey(model.kind == .club ? "cooperation.invite.fee.club" : "cooperation.invite.fee.merchant"))
                            .cyText(.caption).foregroundStyle(CYColor.textSecondary)
                        Spacer(minLength: CYSpacing.sm)
                        Text(verbatim: LocaleDisplay.currencySymbol(locale: locale)).cyText(.bodyCompact).foregroundStyle(CYColor.textTertiary)
                        TextField(text: $fee, prompt: Text(verbatim: "0")) { Text("coopflow.field.fixedFee") }
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.center)
                            .cyText(.sectionTitle, weight: .heavy)
                            .monospacedDigit()
                            .focused($feeFocused)
                            .frame(minWidth: CoopInviteMetric.feeWidth, minHeight: CYSpacing.minTouchTarget)
                            .fixedSize(horizontal: true, vertical: false)
                            .background(CYColor.bgSurfaceSubtle, in: RoundedRectangle(cornerRadius: CYRadius.sm, style: .continuous))
                        Text(LocalizedStringKey(model.kind == .club ? "cooperation.invite.feeUnit.club" : "cooperation.invite.feeUnit.merchant"))
                            .cyText(.caption).foregroundStyle(CYColor.textSecondary)
                    }
                    .listRowSeparator(.hidden)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("cooperation.invite.fee")
                }
            }
            // MP order: ① 关联主题 → ② 合作条款 → ③ 邀请对象.
            Section {
              // MP `.card--targets`: no card fill, no side padding — the title and target rows sit on the page ground.
              HStack(alignment: .firstTextBaseline, spacing: CYSpacing.md) {
                  inviteCardTitle("mpr3.coop.invite.targetsTitle")
                  if !model.selected.isEmpty {
                      Text("mpr3.coop.invite.selectedCount \(model.selected.count)")
                          .cyText(.caption).foregroundStyle(CYColor.textTertiary)
                          .cyNumericRoll(Double(model.selected.count))
                  }
              }
              .listRowBackground(Color.clear)
              .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
              .listRowSeparator(.hidden)
              if let lockedTargetTitle {
                // MC8-31-4: 已选定，发送前不可更换.
                CoopInviteLockedRow(title: lockedTargetTitle, detail: "merchantCoop.invite.lockedTargetHint", identifier: "cooperation.invite.lockedTarget")
                // MP wxml:74: 正在刷新合作对象… while a loaded directory re-reads; the skeleton only before the first rows.
                if model.targetsBusy, !model.candidates.isEmpty {
                    Text("mpr3.coop.invite.targetsRefreshing").cyText(.meta).foregroundStyle(CYColor.textTertiary)
                        .cyShimmer(active: true)
                } else if model.busy {
                    CYSkeleton(label: "cooperation.loading")
                        .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                }
                if model.targetsFailed {
                    // MP wxml:79-81: 合作对象加载失败 + 重试.
                    CYInlineError(model.targetsRefused ? "mpr3.coop.invite.targetsForbidden" : "mpr3.coop.invite.targetsFailed", retryTitle: model.targetsRefused ? "action.back" : "action.retry") {
                        if model.targetsRefused { dismiss() } else { Task { await model.retryTargets(permit) } }
                    }
                        .disabled(model.targetsBusy)
                }
                if !model.busy, !model.targetsFailed, model.lockedTarget == nil {
                    Text("merchantCoop.invite.lockedTargetMissing").cyText(.meta).foregroundStyle(CYColor.warningText)
                }
              } else {
                Picker("context.coop.kind", selection: Binding(get: { model.kind }, set: { value in
                    guard let next = model.changeKind(value, permit: permit) else { return }
                    editing = []; showEditor = false; search = ""; fixedTerms = false; fee = ""
                    Task { await model.loadInitial(next) }
                })) {
                    Text("coopflow.invite.club").tag(CoopFlowTargetKind.club)
                    Text("context.coop.merchant").tag(CoopFlowTargetKind.merchant)
                }
                .cyAdaptiveSegmented()
                .cyHaptic(.selection, trigger: model.kind)
                .disabled(model.busy)
                CYFormSearchRow(prompt: Text("context.coop.search"), text: $search, identifier: "context.coop.search")
                // MP wxml:74: 正在刷新合作对象… while a loaded directory re-reads; the skeleton only before the first rows.
                if model.targetsBusy, !model.candidates.isEmpty {
                    Text("mpr3.coop.invite.targetsRefreshing").cyText(.meta).foregroundStyle(CYColor.textTertiary)
                        .cyShimmer(active: true)
                } else if model.busy {
                    CYSkeleton(label: "cooperation.loading")
                        .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                }
                if model.targetsFailed {
                    // MP wxml:79-81: 合作对象加载失败 + 重试.
                    CYInlineError(model.targetsRefused ? "mpr3.coop.invite.targetsForbidden" : "mpr3.coop.invite.targetsFailed", retryTitle: model.targetsRefused ? "action.back" : "action.retry") {
                        if model.targetsRefused { dismiss() } else { Task { await model.retryTargets(permit) } }
                    }
                        .disabled(model.targetsBusy)
                }
                if !model.busy, !model.targetsFailed, filtered.isEmpty {
                    CYEmptyState(LocalizedStringKey(model.kind == .club ? "mpr3.coop.invite.noClubs" : "mpr3.coop.invite.noMerchants"))
                    // MC7-31-5: MP coop/invite/index.wxml:100,110 刷新合作对象.
                    Button { Task { await model.retryTargets(permit) } } label: {
                        Label("merchantCoop.invite.refreshTargets", systemImage: "arrow.clockwise").frame(minHeight: CYSpacing.minTouchTarget)
                    }
                    .disabled(model.targetsBusy)
                    .accessibilityIdentifier("cooperation.invite.refreshTargets")
                }
                ForEach(filtered) { candidate in
                    let chosen = model.selected.contains(candidate.id)
                    Button { model.toggle(candidate.id, permit: permit) } label: {
                        HStack(spacing: CoopInviteMetric.targetGap) {
                            // MP coop/invite/index.wxml:93,106 `.target-logo` (`item.logo || /images/d_logo.png`, 40 pt circle). The
                            // candidate has no decoded logo yet (Core request in the receipt), so the MP default shows.
                            MerchantCoopMPThumb(urlString: nil, fallback: .logo).clipShape(Circle())
                            VStack(alignment: .leading, spacing: CYSpacing.xs) {
                                Text(verbatim: candidate.name).cyText(.bodyCompact, weight: .semibold).foregroundStyle(CYColor.textPrimary)
                                CoopInviteTargetMeta(candidate: candidate, memberCount: model.memberCounts[candidate.id]).cyText(.caption).foregroundStyle(CYColor.textTertiary)
                                // AX sizes: the pill goes under the name instead of squeezing it into a narrow column.
                                if dynamicTypeSize.isAccessibilitySize { inviteTargetAction(chosen) }
                            }
                            Spacer(minLength: 0)
                            // MP `.target-action`: 邀请 outline pill, 已选 on `--cy-bg-card-2` once chosen.
                            if !dynamicTypeSize.isAccessibilitySize { inviteTargetAction(chosen) }
                        }
                        .frame(minHeight: CoopInviteMetric.targetHeight)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.cyPressable)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: CYSpacing.sm, leading: 0, bottom: CYSpacing.sm, trailing: 0))
                    .disabled(model.targetsBusy || !model.isCurrent)
                        .accessibilityAddTraits(model.selected.contains(candidate.id) ? .isSelected : [])
                        .accessibilityIdentifier("context.coop.target.\(candidate.id)")
                }
                // MP wxml:132-134: 附近商家 · 含未入驻商家可电话联系 closes the targets card and keeps the chosen topic.
                if model.kind == .merchant {
                    if let topic = model.topic, let topicNearbyDestination {
                        NavigationLink { topicNearbyDestination(CoopNearbyTopicContext(topicID: topic.id, topicName: topic.name, merchantScope: operationScope == "MERCHANT")) } label: {
                            Text("cooperation.invite.nearby").cyText(.caption).foregroundStyle(CYColor.textTertiary)
                        }
                            .listRowBackground(Color.clear)
                            .accessibilityIdentifier("cooperation.invite.nearby")
                    } else if nearbyDestination != nil {
                        NavigationLink { CoopFlowNearbyGate(reader: reader) } label: {
                            Text("cooperation.invite.nearby").cyText(.caption).foregroundStyle(CYColor.textTertiary)
                        }
                            .listRowBackground(Color.clear)
                            .accessibilityIdentifier("cooperation.invite.nearby")
                    }
                }
              }
            }
            CoopInviteSupplyStationSection(reader: reader, topicID: model.topic?.id, merchants: stationMerchants,
                                           required: $stationsRequired, lists: $stationLists, picks: $stationPicks)
            CoopFlowSafetyNotice()
        }.cyMiniListScreen()
            // vf 12-11: MP coop/invite is flat `--cy-bg-page` (merchant ground) with white cards 12 pt apart.
            .scrollContentBackground(.hidden)
            .listSectionSpacing(.compact)
            .safeAreaInset(edge: .top, spacing: 0) {
                // MP `cy-page-title 发起协作邀请` under the plain nav bar.
                CYHeroHeader("context.coop.new")
                    .padding(.horizontal, CYSpacing.pageHorizontal)
                    .padding(.top, CYSpacing.sm)
                    .padding(.bottom, CYSpacing.md)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(CYColor.bgPage)
            }
            .cyHeroScreen()
            .cyDomainScreen(.merchant).scrollDismissesKeyboard(.interactively)
            .cyBottomCTA {
                // Mini `.cta-bar` (wxml:137-140): pinned at the bottom once a recipient is chosen — the 请先选择主题 hint,
                // then the screen's one solid action, 发送邀约(N).
                if !model.selected.isEmpty, model.isCurrent {
                    if model.topic == nil {
                        Text("mpr3.coop.invite.needTopic").cyText(.meta).foregroundStyle(CYColor.textSecondary)
                            .frame(maxWidth: .infinity)
                    }
                    CYPillButton("mpr3.coop.invite.send \(model.selected.count)") {
                        guard stationsReady, let contexts = model.contexts(permit: permit),
                              let withStations = CoopInviteSupplyStations.attach(contexts, required: stationsRequired, picks: stationPicks) else { return }
                        editing = withStations; showEditor = true
                    }
                    .disabled(model.contexts(permit: permit) == nil || !termsReady || !stationsReady)
                }
            }
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) { Spacer(); Button("action.done") { feeFocused = false } }
            }
            .onAppear {
                let value = model.appear(active: scenePhase == .active)
                Task { await model.loadInitial(value) }
            }
            .onChange(of: reader.session) { _, _ in
                model.identityChanged(); editing = []; showEditor = false; search = ""; fixedTerms = false; fee = ""
                let value = model.permit; Task { await model.loadInitial(value) }
            }
            .onChange(of: scenePhase) { _, phase in
                model.sceneChanged(active: phase == .active)
                if phase == .active { let value = model.permit; Task { await model.loadInitial(value) } }
            }
            .onDisappear { model.disappear() }
            .navigationDestination(isPresented: $publishingTopic) {
                if let topicPublishDestination { topicPublishDestination(operationScope) }
            }
            .cySheet(isPresented: $showEditor) {
                NavigationStack { CoopFlowBatchInviteEditor(reader: reader, contexts: editing, fixed: fixedTerms, fee: fee, topicName: model.topic?.name) }
                    .environment(\.coopInviteOutcomeUnknown, { sendOutcomeUnknown = true })
                    // flows-g2 108: only a one-target send leaves the page; with several drafts the others stay sendable.
                    // MC8-31-7: a several-target batch ends on one summary, whose 完成 does the same (the editor sends each
                    // draft through its own reviewed preview and only calls this once every draft is sent).
                    .environment(\.coopInviteSent, inviteSent.map { sent in { showEditor = false; sent() } })
                    .cyDomainSheet(detents: [.half, .full])
            }
    }
}

@MainActor struct CoopPeerCreditView: View {
    let reader: any CoopFlowReading
    let peer: CoopPeerMember
    @State private var credit: CoopFlowJSON?
    @State private var summary: CoopFlowJSON?
    @State private var creditFailed = false
    @State private var summaryFailed = false
    @State private var busy = false
    @State private var generation = 0
    @QuestifyReduceMotion private var reduceMotion
    var body: some View {
        List {
            if busy {
                CYSkeleton(variant: .row, label: "cooperation.loading")
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            }
            Section("coopflow.credit") {
                if creditFailed { Text("coopflow.read.failed"); Button("action.retry") { Task { await load() } } }
                else if let credit {
                    if credit == .null || credit == .object([:]) { Text("context.coop.noReputation") }
                    else { CoopFlowFields(value: credit, keys: ["fulfillmentRate", "violationCount"]) }
                }
            }
            Section("coopflow.reviews") {
                if summaryFailed { Text("coopflow.read.failed"); Button("action.retry") { Task { await load() } } }
                else if let summary {
                    if summary == .null || summary == .object([:]) { Text("context.coop.noReputation") }
                    if let count = summary["count"].integer { LabeledContent("context.coop.reviewCount", value: String(count)) }
                    if let avg = summary["avg"].text { LabeledContent("context.coop.reviewAverage", value: avg) }
                    if summary["count"].integer == 0 { Text("coopflow.reviews.empty") }
                }
            }
        }.navigationTitle("context.coop.peerCredit").navigationBarTitleDisplayMode(.inline)
            .task(id: "\(reader.session?.accountID ?? 0):\(reader.session?.epoch ?? 0)") { await load() }
            .onChange(of: reader.session) { _, _ in generation += 1; credit = nil; summary = nil; busy = false }
            .onDisappear { generation += 1; busy = false }
        .cyDomainScreen(.merchant)
    }
    private func load() async {
        generation += 1; let request = generation, session = reader.session
        credit = nil; summary = nil; creditFailed = false; summaryFailed = false; busy = true
        guard session != nil else { busy = false; return }
        async let a: Void = readCredit(request: request, session: session)
        async let b: Void = readSummary(request: request, session: session)
        _ = await (a, b)
        if request == generation { busy = false }
    }
    private func readCredit(request: Int, session: CoopFlowSession?) async {
        do {
            let value = try await reader.read(.credit(memberID: peer.memberID))
            guard request == generation, session == reader.session, !Task.isCancelled else { return }
            credit = value["credit"] == .null ? value : value["credit"]
        } catch { if request == generation, session == reader.session { creditFailed = true } }
    }
    private func readSummary(request: Int, session: CoopFlowSession?) async {
        do {
            let value = try await reader.read(.reviewSummary(memberID: peer.memberID))
            guard request == generation, session == reader.session, !Task.isCancelled else { return }
            summary = value["summary"]
        } catch { if request == generation, session == reader.session { summaryFailed = true } }
    }
}

@MainActor struct CoopFlowBatchInviteEditor: View {
    @Environment(\.dismiss) private var dismiss
    let reader: any CoopFlowReading
    let contexts: [CoopFlowInvitationContext]
    /// ② 合作条款 chosen on the invite page (MP wxml:51-66); the sheet shows them read-only (拟议条款).
    var fixed: Bool = false
    var fee: String = ""
    /// MP `.iv-topic`: 关联主题 · {topicName}, or 整主题合作邀请 without a name.
    var topicName: String? = nil
    @State private var message = ""
    @State private var discard = false
    /// MC8-31-7 (coop/invite index.js:952-959): with several recipients each draft keeps its own reviewed submit,
    /// and the page shows one result summary after the last one is sent, then ends on 我发出的.
    @Environment(\.coopInviteSent) private var finishSend
    @State private var presentedDraft: Int?
    @State private var sentDrafts: Set<Int> = []
    private var drafts: [CoopFlowInvitation]? {
        CoopFlowBatchInvite.drafts(contexts: contexts, message: message, defaultMessage: defaultMessage,
                                   fixed: fixed, fee: fee, currentSession: reader.session)
    }
    private var dirty: Bool { !message.isEmpty }
    private var topicLine: Text {
        let name = topicName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if name.isEmpty { return Text("mpr3.coop.invite.wholeTopic") }
        return Text("mpr3.coop.invite.topicLine \(name)")
    }
    private var isClub: Bool { contexts.first?.kind == .club }
    @Environment(\.locale) private var locale
    private var defaultMessage: String {
        appLocalized(isClub ? "cooperation.invite.defaultMessage.club" : "cooperation.invite.defaultMessage.merchant", locale: locale)
    }
    var body: some View {
        Form {
            // MP sheet `编辑邀约语` order: 邀请对象 · 已锁定 → 拟议条款 → 协作邀请 + 关联主题 → 收到的 hint → 邀请语 → send.
            // vf 12-11: the MP sheet is one flat white panel (merchant sheet), so every row sits on the sheet, not in cards.
            Section {
                // MP `.iv-locked-label` (caption, secondary) over `.iv-locked-row`s: 40 pt logo, name 700, 已锁定 pill.
                Text("mpr3.coop.invite.lockedTargets").cyText(.caption).foregroundStyle(CYColor.textTertiary)
                    .coopSheetRow()
                ForEach(contexts) { context in
                    let name = context.recipientName.trimmingCharacters(in: .whitespacesAndNewlines)
                    HStack(spacing: CYSpacing.sm) {
                        MerchantCoopMPThumb(urlString: nil, fallback: .logo).clipShape(Circle())
                        Text(verbatim: name.isEmpty ? "—" : name).cyText(.bodyCompact, weight: .bold).foregroundStyle(CYColor.textPrimary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text("mpr3.coop.invite.locked").cyText(.caption, weight: .medium).foregroundStyle(CYColor.textTertiary)
                            .padding(.horizontal, CYSpacing.sm)
                            .frame(minWidth: CoopInviteMetric.actionMinWidth, minHeight: CoopInviteMetric.actionHeight)
                            .background(CYColor.bgSurfaceSubtle, in: Capsule())
                    }
                    .frame(minHeight: CoopInviteMetric.lockedRowHeight)
                    .accessibilityElement(children: .combine)
                    .coopSheetRow()
                }
            }
            Section {
                // MP sheet `.iv-terms`: 拟议条款 · 对方接受并成单后锁定 over the page's ② 合作条款, on `--cy-bg-card-2`, radius 12, check.
                HStack(spacing: CYSpacing.sm) {
                    VStack(alignment: .leading, spacing: CYSpacing.xs) {
                        Text("mpr3.coop.invite.proposedTerms").cyText(.caption).foregroundStyle(CYColor.textTertiary)
                        Group {
                            if fixed {
                                Text(verbatim: "\(LocaleDisplay.currencySymbol(locale: locale))\(fee) ") + Text(LocalizedStringKey(isClub ? "cooperation.invite.feeUnit.club" : "cooperation.invite.feeUnit.merchant"))
                            } else {
                                Text("cooperation.invite.terms.traffic")
                            }
                        }
                        .cyText(.bodyCompact, weight: .semibold).foregroundStyle(CYColor.textPrimary).monospacedDigit()
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "checkmark").imageScale(.medium).foregroundStyle(CYColor.textPrimary).accessibilityHidden(true)
                }
                .padding(CoopInvMetric.inlinePaddingX)
                .background(CYColor.bgSurfaceSubtle, in: RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous))
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("cooperation.invite.proposedTerms")
                .coopSheetRow()
                // MP sheet wxml:151: {商家} · 接受后冻结 / 核销据点：{据点}.
                ForEach(contexts.filter { $0.supplyStationName != nil }) { context in
                    CoopInviteFrozenStationRow(merchant: context.recipientName, station: context.supplyStationName ?? "")
                        .padding(CoopInvMetric.inlinePaddingX)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(CYColor.bgSurfaceSubtle, in: RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous))
                        .coopSheetRow()
                }
            }
            Section {
                // MP `.iv-hero` (centred: 协作邀请 at page-title size, 关联主题 line) + `.iv-copy` (centred body).
                VStack(spacing: CYSpacing.sm) {
                    Text("mpr3.coop.invite.heroType").cyText(.pageTitle, weight: .regular).foregroundStyle(CYColor.textPrimary)
                    topicLine.cyText(.caption).foregroundStyle(CYColor.textTertiary)
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .combine)
                .coopSheetRow()
                Text("mpr3.coop.invite.receivedHint").cyText(.bodyCompact).foregroundStyle(CYColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .coopSheetRow()
            }
            Section {
                // MP `.iv-message`: 邀请语 title over the 100-character textarea (写下想对对方说的话).
                CYField(label: appLocalized("mpr3.coop.invite.messageTitle", locale: locale),
                        placeholder: appLocalized("cooperation.invite.messagePlaceholder", locale: locale),
                        text: $message, maxLength: 100, multiline: true)
                    .accessibilityIdentifier("cooperation.invite.message")
                    .coopSheetRow()
                Text(verbatim: "\(message.count) / 100").cyText(.caption).monospacedDigit().foregroundStyle(CYColor.textTertiary).accessibilityLabel(Text("a11y.value.characters \(Int(message.count)) \(Int(100))"))
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .coopSheetRow()
            }
            if let drafts {
                NavigationLink {
                    List {
                        if drafts.count > 1, sentDrafts.count == drafts.count {
                            Section {
                                Label("merchantCoop.invite.batchSent \(drafts.count)", systemImage: "checkmark.circle.fill")
                                    .foregroundStyle(CYColor.successText)
                                    .accessibilityIdentifier("cooperation.invite.batchSent")
                                Button("coopflow.submit.done") { if let finishSend { finishSend() } else { dismiss() } }
                                    .frame(minHeight: CYSpacing.minTouchTarget)
                                    .accessibilityIdentifier("cooperation.invite.batchDone")
                            }
                        }
                        Text("context.coop.individualReviews")
                        ForEach(Array(drafts.enumerated()), id: \.offset) { index, draft in
                            let name = contexts[index].recipientName.trimmingCharacters(in: .whitespacesAndNewlines)
                            if drafts.count == 1 {
                                NavigationLink { CoopFlowRequestPreview(operation: .invite(draft)) } label: {
                                    Text(verbatim: name.isEmpty ? "—" : name)
                                }
                            } else {
                                Button { presentedDraft = index } label: {
                                    HStack {
                                        Text(verbatim: name.isEmpty ? "—" : name).foregroundStyle(CYColor.textPrimary)
                                        Spacer()
                                        if sentDrafts.contains(index) {
                                            CYStatusChip("coopflow.submit.sent", tone: .neutral, systemImage: "checkmark")
                                                .cyTextSwap(value: sentDrafts.contains(index))
                                        }
                                    }
                                    .frame(minHeight: CYSpacing.minTouchTarget)
                                }
                                .disabled(sentDrafts.contains(index))
                            }
                        }
                        CoopFlowSafetyNotice()
                    }.navigationTitle("coopflow.reviewAction").navigationBarTitleDisplayMode(.inline)
                    .navigationDestination(item: $presentedDraft) { index in
                        if index < drafts.count {
                            CoopFlowRequestPreview(operation: .invite(drafts[index]))
                                .environment(\.coopInviteSent, { sentDrafts.insert(index); presentedDraft = nil })
                        }
                    }
                } label: {
                    Text("coopflow.reviewAction").frame(maxWidth: .infinity)
                }
                .buttonStyle(.cy(.primary))
                .listRowBackground(Color.clear)
            } else {
                CYListRow("coopflow.reviewAction", trailing: .value("—"))
            }
            CoopFlowSafetyNotice()
        }.scrollContentBackground(.hidden).background(CYColor.bgElevated.ignoresSafeArea()).cyMiniListScreen().listSectionSpacing(.compact).navigationTitle("mpr3.coop.invite.editorTitle").navigationBarTitleDisplayMode(.inline).scrollDismissesKeyboard(.interactively)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("action.cancel") { if dirty { discard = true } else { dismiss() } } }
            }
            .interactiveDismissDisabled(dirty)
            .cySheet(isPresented: $discard) {
                MemberCoopInviteDiscardConfirmSheet {
                    discard = false
                    dismiss()
                }
                .cyDomainSheet(detents: [.half])
            }
            .onChange(of: reader.session) { _, _ in message = ""; dismiss() }
    }
}

/// Source invite target meta: "{n} 位成员 · {city}" / "成员数待确认", or merchant "{types|address|开放承接}".
struct CoopInviteTargetMeta: View {
    let candidate: CoopFlowTargetCandidate
    /// Page-model count. Nil on a club row is an em dash, not the older "members unknown" sentence.
    var memberCount: CoopInviteIndexReadiness.Count? = nil
    var body: some View {
        if candidate.kind == .club {
            let members: Text = {
                if let value = memberCount?.value { return Text("cooperation.invite.members \(value)") }
                return Text(verbatim: memberCount?.display ?? CoopInviteIndexReadiness.unknownDisplay)
            }()
            if let city = candidate.city { members + Text(verbatim: " · " + city) } else { members }
        } else if let meta = candidate.merchantMeta { Text(verbatim: meta) }
        else { Text("cooperation.invite.openToHost") }
    }
}

/// vf 12-11 — MP coop/invite metrics (rpx ÷ 2): `.target` min height 112rpx, row gap 20rpx, `.target-action` min 112×60rpx,
/// `.fee-input` 120rpx wide.
enum CoopInviteMetric {
    static let targetHeight: CGFloat = 56
    static let targetGap: CGFloat = 10
    static let actionMinWidth: CGFloat = 56
    static let actionHeight: CGFloat = 30
    static let feeWidth: CGFloat = 60
    /// Sheet `.iv-locked-row` min height 96rpx.
    static let lockedRowHeight: CGFloat = 48
}

private extension View {
    /// A row of the MP invite sheet: on the white sheet itself, no card, no separator.
    func coopSheetRow() -> some View {
        listRowBackground(Color.clear).listRowSeparator(.hidden)
    }
}
