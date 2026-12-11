import SwiftUI

/// Exact TemplateApi own-shelf. This is not the generic MyProjectApi manager.
@MainActor struct TemplateAuthoringMineView: View {
    let coordinator: TemplateAuthoringCoordinator
    let sessionRevision: UInt64
    var memberDetail: ((MemberPlayTemplateID) -> AnyView)? = nil
    var ownerConfiguration: ((MemberPlayTemplateID) -> AnyView)? = nil
    var creatorConsent: ((WorkshopCreatorConsentSelection) -> AnyView)? = nil
    var fixtureSignOut: (() -> Void)? = nil
    /// Query kept from `subpackageMember/mytemplate/mytemplate`. `scope=MERCHANT` is the merchant shelf.
    /// A player link omits it. `id` stays on this page and does not open another screen.
    var linkQuery: [String: String] = [:]
    /// R7-PC-D1-4: set when 我的项目's 模板 tab shows this shelf inline; the host's tab picker leads the list and the
    /// host keeps its own title and chrome.
    var embeddedHeader: AnyView? = nil
    /// mp-states r3: MP myproject cy-empty 还没有模板 · cta 做一个玩法 (`createTemplate` → `pages/publish/template-intro`).
    /// The argument is the shelf scope (`MERCHANT` or nil). Nil: the empty state shows no action.
    var createTemplate: ((String?) -> AnyView)? = nil
    @Environment(\.locale) private var creatorLocale
    @Environment(\.rootSignIn) private var rootSignIn
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    @State private var selectedCreatorConsent: WorkshopCreatorConsentSelection?
    @State private var selectedMember: MemberPlayTemplateID?
    @State private var selectedConfiguration: MemberPlayTemplateID?
    @State private var keyword = ""
    @State private var appliedKeyword: String?
    @State private var hasMore = false
    @State private var readMessageKey: String?
    @State private var viewRequest = UUID()
    @State private var rows: [DiscoveryPlayTemplate] = []
    @State private var rowStates: [Int: TemplateOwnShelfStateProjection] = [:]
    @State private var cardFacts: [Int: TemplateOwnShelfCardFacts] = [:]
    @State private var messageKey: String?
    @State private var review: TemplateOwnShelfReview?
    @State private var busy = false
    @State private var locked = true
    @State private var readSnapshot = false
    @State private var toastMessage: LocalizedStringKey?
    /// pp10 (12-10): MP 审核记录 sheet (`openAudit`) for one card.
    @State private var auditSelection: TemplateMineAudit?
    @Environment(\.themeDomain) private var themeDomain
    @Environment(\.roleTheme) private var roleTheme
    /// MP `mytemplate` writes `scope=MERCHANT` only for the merchant theme. A player page omits it.
    /// A kept link query with `scope=MERCHANT` selects the same shelf; any other value does not.
    private var shelfOperationScope: String? {
        // K12: the merchant template shelf is a merchant-center entry. Release always uses the player shelf.
        guard PlayerLaunch.merchantCenterEnabled else { return nil }
        if linkQuery["scope"] == "MERCHANT" { return "MERCHANT" }
        return (themeDomain == .merchant || roleTheme == .merchant) ? "MERCHANT" : nil
    }
    private var pageDomain: ThemeDomain { shelfOperationScope == "MERCHANT" ? .merchant : .player }
    var body: some View {
        // vf 12-11: the MP myproject 模板 tab is one scroll page of `mp-card`s on the flat page colour (`.mp-list`: 8 rpx
        // top, 32 rpx gutter, cards 24 rpx apart), not inset-grouped List sections.
        ScrollView {
            LazyVStack(alignment: .leading, spacing: VFTP.rpx(24)) {
            if let embeddedHeader { embeddedHeader }
            // PLY-26-3: the title is the bar's inline title. X12: no 刷新 pill next to pull-to-refresh.
            // PLY-26-2: the mini-program shelf search is gone. The page stays; the keyword field does not.
            readStateCopy
            // MP myproject template tab: 正在同步最新节点玩法… only while tplLoading && tplLoaded.
            // The rows stay in the list. A first load (no rows yet) stays the skeleton. A failure is not this line.
            if appliedKeyword == keyword, coordinator.canRead, readSnapshot, busy, !rows.isEmpty, readMessageKey == nil {
                // MP `.mp-refreshing`: caption pill on `--cy-color-bg-elevated`, padding 8 / 24 rpx.
                Text("templateOwnShelf.read.syncing")
                    .cyText(.caption).foregroundStyle(CYColor.textSecondary)
                    .padding(.vertical, VFTP.rpx(8)).padding(.horizontal, VFTP.rpx(24))
                    .background(CYColor.bgElevated, in: Capsule())
                    .frame(maxWidth: .infinity)
                    .accessibilityAddTraits(.updatesFrequently)
                    .accessibilityIdentifier("templateOwnShelf.read.syncing")
            }
            ForEach(appliedKeyword == keyword ? rows : []) { row in
                VStack(alignment: .leading, spacing: 0) {
                    // pp10 (12-10): MP myproject 模板 tab card (subpackageA/pages/myproject/index.wxml, tplList): cover | head
                    // (节点玩法 · 广场状态 · 个人审核状态) / title; then 次引用 · 分钟 and the review notes; then the `mp-ops`
                    // row (提交广场 / 上下架 · 审核记录 · 删除). Tapping the card opens the detail (`tplTap`).
                    // vf 12-11 (myproject/index.wxss): cover 176 rpx; head 40 rpx (gap 16 rpx): `.mp-type` pill caption
                    // `--cy-text-body` on `--cy-bg-subtle` (0 12 rpx, 34 rpx line), market word caption tertiary, personal
                    // word caption 600 coloured; title 16 rpx below, 36 rpx bold one line.
                    let state = rowStates[row.id] ?? .unknown
                    let cardMain = HStack(alignment: .top, spacing: VFTP.rpx(24)) {
                        // PLY-26-4: MP card cover (imgUrl, else the MP route cover), the card's left thumbnail.
                        TemplateMineCover(title: row.title, imageURL: QuestifyCardArtwork.safeURL(row.imgUrl))
                        VStack(alignment: .leading, spacing: 0) {
                            HStack(alignment: .center, spacing: VFTP.rpx(16)) {
                                Text("pp10.templateMine.type")
                                    .cyText(.caption).foregroundStyle(CYColor.textSecondary)
                                    .padding(.horizontal, VFTP.rpx(12))
                                    .frame(minHeight: VFTP.rpx(34))
                                    .background(CYColor.textPrimary.opacity(0.04), in: Capsule())
                                    .fixedSize()
                                Text(LocalizedStringKey(state.market.rawValue))
                                    .cyText(.caption).foregroundStyle(CYColor.textTertiary)
                                    .lineLimit(1)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .accessibilityIdentifier("templateShelfState.market.\(row.id)")
                                Text(LocalizedStringKey(state.personal.rawValue))
                                    .cyText(.caption, weight: .semibold)
                                    .foregroundStyle(templateMinePersonalStyle(state.personal))
                                    .fixedSize()
                                    .accessibilityIdentifier("templateShelfState.personal.\(row.id)")
                            }
                            .frame(minHeight: VFTP.rpx(40))
                            Text(verbatim: row.title)
                                .cyText(.sectionTitle, weight: .bold).foregroundStyle(CYColor.textPrimary)
                                .lineLimit(1).truncationMode(.tail)
                                .multilineTextAlignment(.leading)
                                .padding(.top, VFTP.rpx(16))
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    // Mini-program 我的节点玩法 card: the card itself opens the detail.
                    if let id = MemberPlayTemplateID(rawValue: row.id), memberDetail != nil {
                        Button { selectedMember = id } label: { cardMain.contentShape(Rectangle()) }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text(verbatim: row.title))
                        .accessibilityValue(Text(LocalizedStringKey(state.market.rawValue)) + Text(verbatim: ", ") + Text(LocalizedStringKey(state.personal.rawValue)))
                        .accessibilityAddTraits(.isHeader) // G6-a11y: card titles are rotor headings between cards.
                        .accessibilityIdentifier("memberTemplate.mine.\(row.id)")
                    } else {
                        cardMain.accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
                    }
                    // MP `mp-meta` / `mp-stats`: 次引用 · 分钟 and 个人审核：reason (caption tertiary, 12 rpx under the
                    // head block), then 广场：marketReason (`.mp-stat` 24 rpx `--cy-text-body`, 16 rpx above).
                    VStack(alignment: .leading, spacing: VFTP.rpx(8)) {
                        TemplateOwnShelfCardSection(facts: cardFacts[row.id], state: state, rowID: row.id)
                    }
                    .cyText(.caption)
                    .foregroundStyle(CYColor.textTertiary)
                    .padding(.top, VFTP.rpx(12))
                    if let reason = state.marketReason {
                        (Text("vfTP.templateMine.marketPrefix") + Text(verbatim: reason))
                            .cyText(.label, weight: .regular).foregroundStyle(CYColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .textSelection(.enabled)
                            .padding(.top, VFTP.rpx(16))
                            .accessibilityIdentifier("templateShelfState.feedback.\(row.id)")
                    }
                    // Native-only entries kept from the shelf (owner configuration, creator consent).
                    if let id = MemberPlayTemplateID(rawValue: row.id), ownerConfiguration != nil {
                        Button { selectedConfiguration = id } label: {
                            Label("templateOwnerConfig.open", systemImage: "slider.horizontal.3")
                                .modifier(TemplateMineLinkRow())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("templateOwnerConfig.open.\(row.id)")
                    }
                    if let id = MemberPlayTemplateID(rawValue: row.id), creatorConsent != nil {
                        Button { selectedCreatorConsent = WorkshopCreatorConsentSelection(source: id) } label: {
                            Label(workshopCreatorLocalized("workshopCreator.open", locale: creatorLocale), systemImage: "person.badge.shield.checkmark")
                                .modifier(TemplateMineLinkRow())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("workshopCreator.open.\(row.id)")
                    }
                    // PLY-26-1: the marketplace action comes from the mini-program marketView over the server's
                    // review and square columns, never from the personal publishStatus.
                    // pp10 (12-10): MP `mp-ops` — visible capsule actions under the card, right-aligned, 删除 last
                    // (no ⋯ menu). Market and delete still open their own review sheet before anything is sent.
                    // vf 12-11: `.mp-main` 24 rpx bottom pad, then a 2 rpx `--cy-border-card` line over the ops row
                    // (8 rpx vertical pad, 12 rpx gap); each `.mp-op` an outlined pill (88 rpx, caption, 0 24 rpx).
                    Divider().overlay(CYDS.Tone.hairline).padding(.top, VFTP.rpx(24))
                    TemplateMineOpsRow {
                        if let market = TemplateOwnShelfMarketPlan(state).action {
                            Button {
                                prepare(row.id, market.shelfAction, marketStatusTarget: market.statusTarget)
                            } label: { TemplateMineOpPill(title: LocalizedStringKey(market.labelKey)) }
                            .disabled(!coordinator.canSubmit || locked || busy || !coordinator.rows.contains(row)).accessibilityIdentifier("templateOwnShelf.market.\(row.id)")
                                .disabled(readSnapshot)
                                .buttonStyle(.plain)
                        }
                        // MP 审核记录 (`tplAudit`, audit-timeline.js templateTarget): personal review not approved → TEMPLATE.
                        // The 广场 (TEMPLATE_LIBRARY) record needs `marketTemplateId`, which the shelf projection does not expose.
                        if let audit = TemplateMineAudit(rowID: row.id, title: row.title, state: state) {
                            Button { auditSelection = audit } label: { TemplateMineOpPill(title: "modOwnedReport.receipt.reviewRecord") }
                                .buttonStyle(.plain)
                                .accessibilityLabel(Text("pp10.templateMine.auditLabel \(row.title)"))
                                .accessibilityIdentifier("templateOwnShelf.audit.\(row.id)")
                        }
                        Button(role: .destructive) { prepare(row.id, .remove) } label: { TemplateMineOpPill(title: "myProject.op.delete", danger: true) }
                            .disabled(!coordinator.canSubmit || locked || busy || !coordinator.rows.contains(row)).accessibilityIdentifier("templateAuthor.shelf.delete.\(row.id)")
                            .disabled(readSnapshot)
                            .buttonStyle(.plain)
                            .accessibilityLabel(Text("pp10.templateMine.deleteLabel \(row.title)"))
                    }
                    .padding(.vertical, VFTP.rpx(8))
                }
                // MP `.mp-card`: `--cy-bg-card` (`--cy-color-bg-surface`), radius `--cy-radius-xl` 40 rpx, padding 32 rpx
                // with 0 at the bottom (the ops row closes the card).
                .padding(.top, VFTP.rpx(32))
                .padding(.horizontal, VFTP.rpx(32))
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(CYColor.bgSurface, in: RoundedRectangle(cornerRadius: VFTP.rpx(40), style: .continuous))
            }
            if hasMore, appliedKeyword == keyword { loadMoreCopy }
            if appliedKeyword == keyword, let readMessageKey, !Self.replacesReadKey(readMessageKey) {
                Text(LocalizedStringKey(readMessageKey)).accessibilityIdentifier("templateAuthor.shelf.readStatus")
            }
            if appliedKeyword == keyword, let messageKey { Text(LocalizedStringKey(messageKey)).accessibilityIdentifier("templateAuthor.shelf.status") }
            }
            .padding(.horizontal, VFTP.rpx(32))
            .padding(.top, VFTP.rpx(8))
            .padding(.bottom, VFTP.rpx(32))
        // PLY-26-5: MP `mytemplate` uses theme-merchant for the merchant scope, theme-dark otherwise.
        }.modifier(TemplateMineLiquidSurface(domain: pageDomain)).themeDomain(pageDomain)
            .modifier(TemplateMineChrome(embedded: embeddedHeader != nil, domain: pageDomain))
            .refreshable { await refresh() }
            // Stable typed destination survives invalidation of its source list on push.
            .navigationDestination(item: $selectedMember) { id in
                if let memberDetail { memberDetail(id) }
            }
            .p04LifecycleSurface()
            .navigationDestination(item: $selectedConfiguration) { id in
                if let ownerConfiguration { ownerConfiguration(id) }
            }
            .navigationDestination(item: $selectedCreatorConsent) { selection in
                if let creatorConsent { creatorConsent(selection) }
            }
            .onChange(of: keyword) { _, newValue in
                review = nil
                coordinator.cancelShelfReview()
                // An empty field is a submitted clear. Non-empty drafts stay unapplied.
                guard newValue.isEmpty, appliedKeyword?.isEmpty == false else { return }
                let stamp = viewRequest
                Task { await refreshClearedKeyword(stamp: stamp) }
            }
            .onChange(of: sessionRevision) { _, _ in selectedCreatorConsent = nil }
            .onChange(of: sessionRevision) { _, _ in selectedConfiguration = nil }
            .onChange(of: sessionRevision) { _, _ in selectedMember = nil }
            .onChange(of: sessionRevision) { _, _ in auditSelection = nil }
            .onChange(of: selectedMember) { previous, next in
                guard previous != nil, next == nil else { return }
                Task { await refresh() }
            }
            .task(id: sessionRevision) { viewRequest = UUID(); busy = false; rows = []; cardFacts = [:]; review = nil; rowStates = [:]; await refresh() }
            .onDisappear { viewRequest = UUID(); coordinator.shelfReader.leave(); coordinator.leaveShelfScreen(); rows = []; review = nil; busy = false; rowStates = [:]; cardFacts = [:] }
            .cySheet(item: $review, onDismiss: { coordinator.cancelShelfReview() }) { value in
                NavigationStack {
                    DiscoverLiquidForm {
                        Section {
                            if value.action == .remove {
                                Text("templateOwnShelf.delete.title \(value.title)")
                                    .font(.headline)
                                    .accessibilityIdentifier("templateOwnShelf.delete.title")
                                Text("templateOwnShelf.delete.irreversible")
                            } else if let question = Self.marketQuestion(value) {
                                question
                                    .font(.headline)
                                    .accessibilityIdentifier("templateAuthor.shelf.question")
                            } else if value.desiredPublishStatus == 1 {
                                Text("templateAuthor.shelf.addQuestion \(value.title)")
                                    .font(.headline)
                                    .accessibilityIdentifier("templateAuthor.shelf.question")
                            } else {
                                Text("templateAuthor.shelf.removeQuestion \(value.title)")
                                    .font(.headline)
                                    .accessibilityIdentifier("templateAuthor.shelf.question")
                            }
                        }
                        if coordinator.canSimulate { Text("templateAuthor.fixtureNotice") }
                        if coordinator.canSubmit {
                            Section {
                                Button(LocalizedStringKey(coordinator.canSimulate ? "templateAuthor.confirmSimulation" : value.action == .remove ? "templateOwnShelf.delete.confirm" : Self.marketActionLabel(value) ?? (value.desiredPublishStatus == 1 ? "templateAuthor.shelf.addConfirm" : "templateAuthor.shelf.removeConfirm")), role: value.action == .remove || value.marketStatusTarget == 3 ? .destructive : nil) {
                                    busy = true; locked = true
                                    Task {
                                        let stamp = viewRequest
                                        await coordinator.confirmShelf(value)
                                        guard stamp == viewRequest, !Task.isCancelled else { return }
                                        if let done = Self.marketKey(value, "done") {
                                            // Mini-program toast says what happened and how to undo it; only after a verified write.
                                            if coordinator.shelfMessageKey == "templateAuthor.shelf.verified" { toastMessage = LocalizedStringKey(done) }
                                        } else {
                                            toastMessage = value.action == .remove ? "templateOwnShelf.delete.confirm" : (value.desiredPublishStatus == 1 ? "templateAuthor.shelf.addConfirm" : "templateAuthor.shelf.removeConfirm")
                                        }
                                        review = nil
                                        readMessageKey = nil
                                        readSnapshot = !rows.isEmpty
                                        await coordinator.shelfReader.refresh(keyword: keyword)
                                        guard stamp == viewRequest, !Task.isCancelled else { return }
                                        sync(); busy = false
                                    }
                                }.disabled(busy).accessibilityIdentifier("templateAuthor.shelf.confirm")
                            }
                        } else { Text("templateAuthor.unavailable").foregroundStyle(.secondary) }
                    }.navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                Button("templateAuthor.cancel") { coordinator.cancelShelfReview(); review = nil }
                                    .accessibilityIdentifier("templateAuthor.shelf.cancel")
                            }
                            #if DEBUG
                            ToolbarItem(placement: .topBarTrailing) {
                                if let fixtureSignOut {
                                    Button("templateAuthor.fixture.signOut", action: fixtureSignOut)
                                        .accessibilityIdentifier("fixtureTemplate.review.signOut")
                                }
                            }
                            #endif
                        }
                }
                .presentationDetents([.medium, .large]).presentationDragIndicator(.visible)
            }
            // MP `cy-sheet` 审核记录: the shared author audit record + appeal sheet (PlayCreatorTailViews).
            .cySheet(item: $auditSelection) { audit in
                Group { CreatorAuditSheet(target: audit.target, title: audit.title) }.cySheet(detents: [.large])
            }
            .cyToast(message: $toastMessage, tone: .success)
    }
    /// Marketplace review wording (mini-program `tplSubmitMarket` / `tplToggle`); nil for library and delete reviews.
    private static func marketSuffix(_ value: TemplateOwnShelfReview) -> String? {
        switch (value.action, value.marketStatusTarget) {
        case (.marketSubmit, _): return "submit"
        case (.marketStatus, 2?): return "withdraw"
        case (.marketStatus, 3?): return "delist"
        case (.marketStatus, 1?): return "list"
        default: return nil
        }
    }
    private static func marketKey(_ value: TemplateOwnShelfReview, _ kind: String) -> String? {
        marketSuffix(value).map { "templateOwnShelf.market.\(kind).\($0)" }
    }
    private static func marketActionLabel(_ value: TemplateOwnShelfReview) -> String? {
        marketSuffix(value).map { "templateOwnShelf.market.\($0)" }
    }
    private static func marketQuestion(_ value: TemplateOwnShelfReview) -> Text? {
        switch marketSuffix(value) {
        case "submit"?: return Text("templateOwnShelf.market.question.submit \(value.title)")
        case "withdraw"?: return Text("templateOwnShelf.market.question.withdraw \(value.title)")
        case "delist"?: return Text("templateOwnShelf.market.question.delist \(value.title)")
        case "list"?: return Text("templateOwnShelf.market.question.list \(value.title)")
        default: return nil
        }
    }
    private static func replacesReadKey(_ key: String) -> Bool {
        key == "templateAuthor.signIn" || key == "templateAuthor.listUnavailable" || key == "templateAuthor.shelf.empty" || key == "templateAuthor.shelf.moreFailed" || key == "templateOwnShelf.read.denied"
    }
    @ViewBuilder private var readStateCopy: some View {
        if readMessageKey == "templateAuthor.signIn" {
            // MP cy-empty no-permission · 登录: the sign-in sheet opens over this page; no host → no dead button.
            TemplateOwnShelfReadCopy(title: "templateOwnShelf.read.signIn", subtitle: "templateOwnShelf.read.signInHint", action: "templateOwnShelf.read.signInAction",
                                     identifier: "templateOwnShelf.read.signIn", systemImage: "person.crop.circle.badge.questionmark", prominent: true,
                                     perform: rootSignIn.signedOutAction(fallback: rootTabSwitch))
        } else if readMessageKey == "templateOwnShelf.read.denied" || !coordinator.canRead {
            // MP myproject.wxml:110 cy-empty no-permission has a title and no sub; pull to refresh stays.
            TemplateOwnShelfReadCopy(title: "templateOwnShelf.read.denied", systemImage: "lock")
        } else if appliedKeyword == keyword, busy, rows.isEmpty, readMessageKey == nil {
            CYSkeleton(variant: .card, label: "templateOwnShelf.read.loading").accessibilityIdentifier("templateOwnShelf.read.loading").listRowBackground(Color.clear)
        } else if appliedKeyword == keyword, readMessageKey == "templateAuthor.listUnavailable", rows.isEmpty {
            TemplateOwnShelfReadCopy(title: "templateOwnShelf.read.failed", action: "templateOwnShelf.read.retry", identifier: "templateOwnShelf.read.retry", systemImage: "exclamationmark.triangle") { Task { await refresh() } }
        } else if appliedKeyword == keyword, readMessageKey == "templateAuthor.shelf.empty" {
            TemplateOwnShelfEmptyState(destination: createTemplate.map { make in make(shelfOperationScope) })
        }
    }
    @ViewBuilder private var loadMoreCopy: some View {
        if busy {
            Text("templateOwnShelf.read.loadingMore").accessibilityIdentifier("templateOwnShelf.read.loadingMore")
        } else if readMessageKey == "templateAuthor.shelf.moreFailed" {
            TemplateOwnShelfReadCopy(title: "templateOwnShelf.read.moreFailed", subtitle: "templateOwnShelf.read.moreFailedHint", action: "templateOwnShelf.read.retry", identifier: "templateAuthor.shelf.loadMore", systemImage: "exclamationmark.triangle", inline: true) { Task { await loadMore() } }
        } else {
            CYLoadMoreRow("templateOwnShelf.read.loadMore", isLoading: busy) { Task { await loadMore() } }
                .accessibilityIdentifier("templateAuthor.shelf.loadMore")
                .accessibilityLabel(Text("templateOwnShelf.read.loadMoreLabel"))
        }
    }
    private func sync() {
        coordinator.synchronizeSession(); coordinator.shelfReader.synchronizeSession()
        rows = coordinator.shelfReader.rows; hasMore = coordinator.shelfReader.hasMore
        rowStates = coordinator.shelfReader.rowStates
        cardFacts = coordinator.shelfReader.cardFacts
        readSnapshot = coordinator.shelfReader.isShowingRefreshSnapshot
        readMessageKey = coordinator.shelfReader.messageKey; messageKey = coordinator.shelfMessageKey; locked = coordinator.shelfLocked
    }
    private func applyShelfScope() {
        let scope = shelfOperationScope
        coordinator.operationScope = scope
        coordinator.shelfReader.operationScope = scope
    }
    private func prepare(_ id: Int, _ action: TemplateOwnShelfAction, marketStatusTarget: Int? = nil) {
        guard !busy, appliedKeyword == keyword, !coordinator.shelfReader.isShowingRefreshSnapshot else { return }
        applyShelfScope()
        coordinator.prepareShelf(templateID: id, action: action, marketStatusTarget: marketStatusTarget); review = coordinator.shelfReview; sync()
    }
    private func loadMore() async {
        guard !busy, appliedKeyword == keyword else { return }
        applyShelfScope()
        let stamp = viewRequest; busy = true; review = nil; coordinator.cancelShelfReview()
        await coordinator.shelfReader.loadMore()
        guard stamp == viewRequest, !Task.isCancelled else { return }
        sync(); busy = false
    }
    private func refreshClearedKeyword(stamp: UUID, refreshUnfiltered: Bool = false) async {
        guard stamp == viewRequest, keyword.isEmpty, !Task.isCancelled else { return }
        // Explicit Clear still refreshes an already-unfiltered shelf. The first
        // refresh rotates viewRequest before suspension, retiring a duplicate listener task.
        guard refreshUnfiltered || appliedKeyword?.isEmpty == false else { return }
        await refresh()
    }
    private func refresh() async {
        guard !busy else { return }
        applyShelfScope()
        appliedKeyword = keyword
        let stamp = UUID(); viewRequest = stamp
        defer {
            if stamp == viewRequest, Task.isCancelled {
                rows = []; hasMore = false; readSnapshot = false; busy = false; rowStates = [:]; cardFacts = [:]
            }
        }
        busy = true; review = nil; hasMore = false; readMessageKey = nil; messageKey = nil
        coordinator.synchronizeSession(); coordinator.cancelShelfReview()
        rows = coordinator.shelfReader.refreshSnapshot(keyword: keyword)
        rowStates = rows.isEmpty ? [:] : coordinator.shelfReader.rowStates
        cardFacts = rows.isEmpty ? [:] : coordinator.shelfReader.cardFacts
        readSnapshot = !rows.isEmpty
        await coordinator.shelfReader.refresh(keyword: keyword)
        guard stamp == viewRequest, !Task.isCancelled else { return }
        // Preserve the independent, unfiltered first-100 write preflight and reconciliation.
        if coordinator.canSubmit { await coordinator.loadMine() }
        guard stamp == viewRequest, !Task.isCancelled else { return }
        sync(); busy = false
    }
}

/// Read-state wording for 我的节点玩法. The action closure is an existing read; login has none.
/// mp-states r3: one shelf state pattern. Full-list states are a system `ContentUnavailableView` (MP cy-empty /
/// cy-error: title, sub, one CTA); the load-more failure under the rows stays an inline row. An action without a
/// handler renders nothing (no dead 登录 text).
private struct TemplateOwnShelfReadCopy: View {
    let title: LocalizedStringKey
    var subtitle: LocalizedStringKey? = nil
    var action: LocalizedStringKey? = nil
    var identifier: String? = nil
    let systemImage: String
    var prominent: Bool = false
    var inline: Bool = false
    var perform: (() -> Void)? = nil
    var body: some View {
        if inline {
            VStack(alignment: .leading, spacing: CYSpacing.xs) {
                Text(title).font(.headline)
                if let subtitle { Text(subtitle).font(.subheadline).foregroundStyle(.secondary) }
                actionButton
            }
        } else {
            ContentUnavailableView {
                Label { Text(title) } icon: { Image(systemName: systemImage) }
            } description: {
                if let subtitle { Text(subtitle) }
            } actions: {
                actionButton
            }
            .frame(maxWidth: .infinity)
            .listRowBackground(Color.clear)
        }
    }
    @ViewBuilder private var actionButton: some View {
        if let action, let perform {
            if prominent {
                Button(action: perform) { Text(action) }
                    .buttonStyle(.cy(.primary, .l))
                    .accessibilityIdentifier(identifier ?? "templateOwnShelf.read.action")
            } else {
                Button(action: perform) { Text(action) }
                    .buttonStyle(.cy(.secondary, .l))
                    .accessibilityIdentifier(identifier ?? "templateOwnShelf.read.action")
            }
        }
    }
}

/// MP `subpackageA/pages/myproject/index.wxml:114` cy-empty 还没有模板 · cta 做一个玩法 → template intro.
private struct TemplateOwnShelfEmptyState: View {
    let destination: AnyView?
    var body: some View {
        // MP myproject template tab: title 还没有模板, no sub, cta 做一个玩法.
        ContentUnavailableView {
            Label { Text("templateOwnShelf.read.empty") } icon: { Image(systemName: "square.stack.3d.up") }
        } actions: { CYStateActions {
            if let destination {
                NavigationLink { destination } label: { Text("templateOwnShelf.read.create") }
                    .buttonStyle(.cy(.primary, .l))
                    .accessibilityIdentifier("templateOwnShelf.read.create")
            }
        } }
        .frame(maxWidth: .infinity)
        .listRowBackground(Color.clear)
        .accessibilityIdentifier("templateOwnShelf.read.empty")
    }
}

/// PLY-26-4 / pp10 (12-10): MP `mp-cover` — the card's left thumbnail. 次引用 moved to the card facts (`mp-meta`).
/// vf 12-11: 176 rpx square, radius `--cy-radius-md` (24 rpx) on `--cy-bg-card-2`; no cover → the MP default
/// `/images/route_city_cover.png` (myproject/index.wxml `item.imgUrl || …`), the https cover on top when it loads.
private struct TemplateMineCover: View {
    let title: String
    let imageURL: URL?
    var body: some View {
        ZStack {
            CYColor.bgSurfaceSubtle
            if let imageURL {
                CYAsyncImage(url: imageURL) { phase in
                    if let image = phase.image { image.resizable().scaledToFill() }
                    else { MPAsset.BannerCover.routeCityCover.resizable().scaledToFill() }
                }
            } else {
                MPAsset.BannerCover.routeCityCover.resizable().scaledToFill()
            }
        }
        .frame(width: VFTP.rpx(176), height: VFTP.rpx(176))
        .clipShape(RoundedRectangle(cornerRadius: VFTP.rpx(24), style: .continuous))
        .accessibilityHidden(true)
    }
}

/// vf 12-11: MP `.mp-op` — an outlined pill, min-height `--cy-btn-h` (88 rpx), caption, padding 0 24 rpx, 1 rpx
/// `--cy-border-line`; `.mp-op-toggle` in `--cy-text-body`, `.mp-op-del` in `--cy-danger` on a `--cy-danger-soft` rim.
private struct TemplateMineOpPill: View {
    let title: LocalizedStringKey
    var danger = false
    @Environment(\.isEnabled) private var isEnabled
    var body: some View {
        Text(title)
            .cyText(.caption)
            .foregroundStyle(danger ? CYColor.dangerText : CYColor.textSecondary)
            .padding(.horizontal, VFTP.rpx(24))
            .frame(minHeight: VFTP.rpx(88))
            .overlay {
                Capsule().strokeBorder(danger ? CYColor.dangerSoft : CYColor.borderStrong, lineWidth: max(VFTP.rpx(1), 0.5))
            }
            .contentShape(Capsule())
            .opacity(isEnabled ? 1 : 0.4)
    }
}

/// Native-only card links (owner configuration, creator consent): `.mp-stat` type (24 rpx `--cy-text-body`), 44 pt row.
private struct TemplateMineLinkRow: ViewModifier {
    func body(content: Content) -> some View {
        content
            .cyText(.label, weight: .regular)
            .foregroundStyle(CYColor.textSecondary)
            .frame(maxWidth: .infinity, minHeight: VFTP.rpx(88), alignment: .leading)
            .contentShape(Rectangle())
    }
}

/// vf 12-11: the personal review word's style — `--cy-text-secondary` (tertiary grey) for neutral, MP `--cy-gold`
/// (`--cy-color-rare`) for in review, else the status colour.
private func templateMinePersonalStyle(_ personal: TemplateOwnShelfStateProjection.Personal) -> AnyShapeStyle {
    switch templateMinePersonalTone(personal) {
    case .neutral: return AnyShapeStyle(CYColor.textTertiary)
    case .warning: return CYStatusChip.systemStyle(for: .rare)
    case let other: return CYStatusChip.systemStyle(for: other)
    }
}

/// MP `mp-st--{variant}` colour of the personal review word: approved green, rejected red, in review amber, else grey.
private func templateMinePersonalTone(_ personal: TemplateOwnShelfStateProjection.Personal) -> CYStatusTone {
    switch personal {
    case .approved: return .success
    case .rejected: return .danger
    case .reviewing: return .warning
    case .draft, .unknown: return .neutral
    }
}

/// MP `item._audit` (subpackageA/utils/audit-timeline.js templateTarget) for the personal review: a submitted
/// template whose review did not pass opens its TEMPLATE audit record. No other case is offered here.
private struct TemplateMineAudit: Identifiable {
    let id: Int
    let title: String
    let target: CreatorAuditTarget
    init?(rowID: Int, title: String, state: TemplateOwnShelfStateProjection) {
        guard state.personal == .rejected, let target = CreatorAuditTarget(bizType: "TEMPLATE", bizID: String(rowID)) else { return nil }
        self.id = rowID; self.title = title; self.target = target
    }
}

/// MP `mp-ops`: the card's actions in one right-aligned row; stacked when they do not fit (long English, large type).
private struct TemplateMineOpsRow<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: VFTP.rpx(12)) {
                Spacer(minLength: 0)
                content
            }
            VStack(alignment: .trailing, spacing: VFTP.rpx(12)) { content }
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }
}

/// Player shelf: cards on the page canvas (MP `--cy-bg-page`); the merchant shelf keeps its light grouped page.
private struct TemplateMineLiquidSurface: ViewModifier {
    let domain: ThemeDomain
    @ViewBuilder func body(content: Content) -> some View {
        if domain == .player { content.scrollContentBackground(.hidden).cyLiquidCanvas() }
        else { content.background(CYDS.Tone.bg.ignoresSafeArea()) }
    }
}

/// Standalone shelf: pushed chrome and its own title. Embedded in 我的项目: the host's chrome and title stay.
private struct TemplateMineChrome: ViewModifier {
    let embedded: Bool
    let domain: ThemeDomain
    @ViewBuilder func body(content: Content) -> some View {
        if embedded { content } else { content.cyPushedChrome(domain: domain).cyPageTitle("templateAuthor.mine") }
    }
}
