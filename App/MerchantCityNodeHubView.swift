import SwiftUI

enum MerchantCityNodeCopy {
    static let table = "MerchantCityNode"
    static func text(_ key: String) -> Text { Text(LocalizedStringKey(key), tableName: table) }
    static func string(_ key: String) -> String { String(localized: String.LocalizationValue(key), table: table) }
    static func format(_ key: String, _ arguments: CVarArg...) -> String { String(format: string(key), arguments: arguments) }
    /// Business messages stay verbatim; transport failures use the mini client's network copy.
    @MainActor static func failure(_ c: MerchantContentCoordinator, fallback: String) -> String {
        if let message = c.serverMessage?.trimmingCharacters(in: .whitespacesAndNewlines), !message.isEmpty { return message }
        switch c.issue {
        case "merchant.content.loadFailed"?: return string("merchantCityNode.error.network")
        case "merchant.content.unknown"?: return string("merchantCityNode.write.unknown")
        case "merchant.content.denied"?: return string("merchantCityNode.permission.manage")
        case "merchant.content.disabled"?: return string("merchantCityNode.write.disabled")
        case "merchant.content.signedOut"?: return string("merchantCityNode.error.signedOut")
        default: return fallback
        }
    }
}

struct MerchantCityNodeBadge: View {
    let key: String
    let tone: Color
    var body: some View {
        MerchantCityNodeCopy.text(key).cyText(.meta, weight: .semibold).padding(.horizontal, 8).padding(.vertical, 3)
            .foregroundStyle(tone).background(tone.opacity(0.14), in: Capsule())
    }
}

struct MerchantCityNodeInlineError: View {
    let titleKey: String
    let message: String
    let actionKey: String
    let identifier: String
    let action: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label { MerchantCityNodeCopy.text(titleKey).cyText(.bodyMedium) } icon: { Image(systemName: "exclamationmark.circle") }
            Text(verbatim: message).cyText(.bodyCompact).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Button(action: action) { MerchantCityNodeCopy.text(actionKey) }.cyText(.bodyMedium)
                .accessibilityIdentifier(identifier)
        }.padding(10).frame(maxWidth: .infinity, alignment: .leading)
            .background(CYColor.dangerSoft, in: RoundedRectangle(cornerRadius: CYRadius.card, style: .continuous))
            .accessibilityElement(children: .contain)
    }
}

/// MP no-permission CTA (`merchant-no-permission.followDenyCta`): 申请入驻 for an inactive merchant identity,
/// 返回 for an active member without the role. The apply action keeps its own probe and gate.
struct MerchantCityNodeDenyAction: View {
    let identifier: String
    @Environment(\.merchantIdentityInactive) private var probe
    @Environment(\.dismiss) private var dismiss
    @State private var inactive: Bool?
    var body: some View {
        VStack(spacing: 12) {
            MerchantInactiveApplyAction(identifier: identifier)
            if inactive == false {
                Button { dismiss() } label: { Text("merchant.gate.back").frame(minHeight: CYSpacing.minTouchTarget) }
                    .buttonStyle(.cy(.secondary, .l))
                    .accessibilityIdentifier(identifier + ".back")
            }
        }
        .task { inactive = await probe?() ?? false }
    }
}

/// Native counterpart of mini `pages/merchant/citynode/index` (成为节点).
@MainActor struct MerchantCityNodeHubView: View {
    private struct Poster: Identifiable, Equatable {
        enum Phase: Equatable { case loading, ready(MerchantCityNodePosterCode), codeText(String, name: String?), failed(String) }
        let id = UUID()
        let poiID: Int
        var phase: Phase
    }
    let service: any MerchantContentServing
    let businessReader: (any MerchantBusinessReading)?
    let businessJournal: (any MerchantBusinessIntentStore)?
    let placeSearch: (any PublishingPlaceSearching)?
    let isOfflineFixture: Bool
    private let templateSeed: Int?
    @StateObject private var model: MerchantContentViewModel
    @StateObject private var claimModel: MerchantContentViewModel
    @State private var canVerify = false
    /// MC7-24-2: MP `canManageProjects` (`merchant:project:manage`). Nil = no access reader here (fixture) → unchanged.
    @State private var canManageProjects: Bool?
    private var showsProjectActions: Bool { canManageProjects != false && writesOpen }
    /// MC7-24-1 (until the endpoint review approves the city-node writes): when no write path is open, the
    /// 投放 / 认领 / 撤回 / 上下线 affordances are hidden and one notice says so, instead of buttons that only toast.
    private var writesOpen: Bool {
        MerchantCityNodeWriteGate.paths.contains { MerchantCityNodeWriteGate.enabled(permitsWrites: service.permitsWrites, isOfflineExample: isOfflineFixture, path: $0) }
    }
    @State private var showsClaim = false
    @State private var showsCreate = false
    @State private var showsInfo = false
    @State private var confirming = false
    @State private var target: String?
    @State private var claimTarget: String?
    @State private var toast: String?
    @State private var poster: Poster?
    @State private var posterReads = MerchantCityPosterReadLifetime<MerchantContentSnapshot>()
    @State private var posterVisible = false
    @Environment(\.scenePhase) private var posterScene
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.locale) private var locale
    @State private var everLoaded = false
    @State private var listEverLoaded = false

    init(service: any MerchantContentServing, businessReader: (any MerchantBusinessReading)? = nil,
         businessJournal: (any MerchantBusinessIntentStore)? = nil, placeSearch: (any PublishingPlaceSearching)? = nil,
         isOfflineFixture: Bool = false, templateSeed: Int? = nil) {
        self.service = service; self.businessReader = businessReader; self.businessJournal = businessJournal
        self.placeSearch = placeSearch; self.isOfflineFixture = isOfflineFixture; self.templateSeed = templateSeed
        _model = StateObject(wrappedValue: MerchantContentViewModel(service: service, query: .city))
        _claimModel = StateObject(wrappedValue: MerchantContentViewModel(service: service, query: .claimable(keyword: "")))
    }
    private var c: MerchantContentCoordinator { model.coordinator }
    private var idle: Bool { !c.busy && !c.locked && c.review == nil && !confirming }

    var body: some View {
        ScrollView {
            // vf 12-11: MP `.cn-page` — flat page canvas, 32 rpx side margins, 16 rpx between blocks.
            LazyVStack(alignment: .leading, spacing: MerchantMP.rpx(16)) { content }
                .padding(.horizontal, MerchantMP.Metric.pageX)
                .padding(.top, MerchantMP.rpx(8))
                .padding(.bottom, MerchantMP.rpx(48))
        }
        .navigationTitle(MerchantCityNodeCopy.string("merchantCityNode.title")).navigationBarTitleDisplayMode(.inline)
        .merchantMPPage()
        .cyDomainScreen(.merchant)
        .task(id: service.scope) { await reload(); everLoaded = true }
        .refreshable { if idle { await reload() } }
        .onAppear { posterVisible = true; if everLoaded, idle { Task { await reload() } } }
        .onDisappear { posterVisible = false; retirePoster(); model.suspend() }
        .onChange(of: posterScene) { _, phase in if phase != .active { retirePoster() } }
        .onChange(of: service.scope) { _, _ in retirePoster() }
        .onChange(of: ObjectIdentifier(service)) { _, _ in retirePoster() }
        .onChange(of: c.snapshot) { _, _ in retirePoster() }
        .onChange(of: c.isCurrent) { _, current in if !current { retirePoster() } }
        .onChange(of: canVerify) { _, allowed in if !allowed { retirePoster() } }
        .cyToast(verbatimMessage: $toast, tone: .info, duration: CYMotion.Duration.toastUndo)
        // MP cy-info-pop 节点是什么: a compact "Got it" explainer (tier-2 inset sheet), not a confirm dialog.
        .cyRevolutBottomInfoCard(
            isPresented: $showsInfo,
            title: MerchantCityNodeCopy.string("merchantCityNode.info.title"),
            message: MerchantCityNodeCopy.string("merchantCityNode.info.body"),
            confirmTitle: MerchantCityNodeCopy.string("merchantCityNode.action.ok")
        )
        .cyModalConfirm(
            isPresented: c.isCurrent && c.review != nil && !showsClaim,
            title: dialogTitle(c.review?.command),
            message: dialogMessageText(c.review?.command),
            cancelTitle: MerchantCityNodeCopy.string("merchantCityNode.action.cancel"),
            confirmTitle: confirmLabel(c.review?.command),
            isDestructive: isDestructive(c.review?.command),
            isConfirmLoading: confirming,
            confirmIdentifier: "cityNodeHub.confirm",
            onCancel: { if !confirming { model.cancel() } },
            onConfirm: {
                if let review = c.review {
                    confirming = true
                    Task { await confirm(review) }
                }
            }
        )
        .cySheet(isPresented: $showsClaim, onDismiss: { claimModel.cancel() }) {
            claimSheet
                .cyDomainSheet(detents: [.half, .full])
                .themeDomain(.merchant)
        }
        .cySheet(item: $poster, onDismiss: { posterReads.retire() }) { shown in
            if posterReadAllowed(poiID: shown.poiID) {
                posterSheet(shown)
                    .cyDomainSheet(detents: [.half, .full])
                    .themeDomain(.merchant)
            }
        }
        .navigationDestination(isPresented: $showsCreate) {
            MerchantCityNodeCreateView(service: service, placeSearch: placeSearch, isOfflineFixture: isOfflineFixture, templateSeed: templateSeed)
                .cyPushedChrome(domain: .merchant)
        }
    }

    @ViewBuilder private var content: some View {
        if c.isCurrent, c.snapshot != nil, canManageProjects == false, !canVerify {
            // MP: an active member with neither 节点管理 nor 核销 lands on the no-permission state.
            state(title: "merchantCityNode.permission.title", sub: MerchantCityNodeCopy.string("merchantCityNode.permission.sub"), identifier: "cityNodeHub.noPermission", retry: false)
        } else if c.isCurrent, let snapshot = c.snapshot { ready(snapshot) }
        else if c.busy || c.loadedScope != service.scope {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(0..<2, id: \.self) { _ in RoundedRectangle(cornerRadius: MerchantMP.Metric.cardRadius, style: .continuous).fill(MerchantMP.Palette.surface).frame(height: MerchantMP.rpx(176)) }
            }.redacted(reason: .placeholder).accessibilityIdentifier("cityNodeHub.loading")
        } else if c.issue == "merchant.content.denied" {
            state(title: "merchantCityNode.permission.title", sub: MerchantCityNodeCopy.string("merchantCityNode.permission.sub"), identifier: "cityNodeHub.noPermission", retry: false)
        } else {
            state(title: "merchantCityNode.load.title", sub: MerchantCityNodeCopy.string(c.issue == "merchant.content.signedOut" ? "merchantCityNode.error.signedOut" : "merchantCityNode.load.sub"),
                  identifier: "cityNodeHub.loadError", retry: true)
        }
    }

    private func state(title: String, sub: String, identifier: String, retry: Bool) -> some View {
        VStack(spacing: 10) {
            Image(systemName: retry ? "wifi.exclamationmark" : "lock").accessibilityHidden(true).font(.largeTitle).foregroundStyle(.secondary)
            MerchantCityNodeCopy.text(title).cyText(.cardTitle)
            Text(verbatim: sub).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
            if retry {
                Button { Task { await reload() } } label: { MerchantCityNodeCopy.text("merchantCityNode.action.retry") }
                    .buttonStyle(.cy(.primary, .l)).accessibilityIdentifier("cityNodeHub.retry")
            } else {
                // MC8-24-7: MP 申请入驻 when the merchant identity is not active yet; 返回 for an active member.
                MerchantCityNodeDenyAction(identifier: "cityNodeHub.apply")
            }
        }.frame(maxWidth: .infinity).padding(.vertical, 40).accessibilityElement(children: .contain).accessibilityIdentifier(identifier)
    }

    @ViewBuilder private func ready(_ s: MerchantContentSnapshot) -> some View {
        let p = MerchantCityNodeHubProjection(list: s.value)
        // MP: the intro card, 我的节点 header and list only render with 节点管理; a verifier sees 扫码核销 alone.
        let manages = canManageProjects != false
        if manages { intro(p.quota) }
        if !writesOpen, canManageProjects != false {
            Label { Text("merchantCoop.cityNode.writesClosed") } icon: { Image(systemName: "info.circle") }
                .cyText(.meta).foregroundStyle(CYColor.textSecondary)
                .accessibilityIdentifier("cityNodeHub.writesClosed")
        }
        // Source 投放节点: the screen's one primary action. A full or empty quota is explained on tap.
        if showsProjectActions {
            // MP `.cn-primary-action`: black 88 rpx pill, 32 rpx inset, 28 rpx bold label left + arrow right.
            Button { goCreate(p.quota) } label: {
                HStack(spacing: MerchantMP.rpx(8)) {
                    MerchantCityNodeCopy.text("merchantCityNode.place.action").cyText(.bodyCompact, weight: .bold)
                    Spacer(minLength: MerchantMP.rpx(8))
                    Image(systemName: "arrow.right").cyText(.bodyCompact, weight: .semibold).accessibilityHidden(true)
                }
                .foregroundStyle(MerchantMP.Palette.onPrimary)
                .padding(.horizontal, MerchantMP.rpx(32))
                .frame(maxWidth: .infinity, minHeight: MerchantMP.Metric.buttonHeight)
                .background(MerchantMP.Palette.primary, in: Capsule())
                .contentShape(Capsule())
            }
            .buttonStyle(.cyPressable)
            .opacity(p.quota.state == .full || p.quota.state == .none ? 0.5 : 1)
            .accessibilityIdentifier("cityNodeHub.place")
        }
        // MP `.cn-ops`: equal white 88 rpx tiles (24 rpx radius), icon + 24 rpx semibold label, 16 rpx apart.
        adaptiveRow(spacing: MerchantMP.rpx(16)).callAsFunction {
            if showsProjectActions {
                Button { openClaim() } label: { opTile("merchantCityNode.claim.open", systemImage: "plus") }
                    .buttonStyle(.cyPressable).accessibilityIdentifier("cityNodeHub.claim")
            }
            if canVerify, let businessReader, let businessJournal {
                NavigationLink { CityNodeRedeemView(reader: businessReader, journal: businessJournal) } label: {
                    opTile("merchantCityNode.scan.open", systemImage: "qrcode.viewfinder")
                }.buttonStyle(.cyPressable).accessibilityIdentifier("cityNodeHub.scan")
            }
        }
        .padding(.bottom, MerchantMP.rpx(8))
        if manages {
            // MP `.cn-sec-hd`: 28 rpx semibold title, 22 rpx tertiary count.
            HStack(alignment: .firstTextBaseline) {
                MerchantCityNodeCopy.text("merchantCityNode.section.title").cyText(.bodyCompact, weight: .semibold)
                    .foregroundStyle(MerchantMP.Palette.text)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Text(verbatim: MerchantCityNodeCopy.format("merchantCityNode.section.count", p.itemCount)).cyText(.caption).foregroundStyle(MerchantMP.Palette.text3)
                    .accessibilityIdentifier("cityNodeHub.count")
            }
            .padding(.top, MerchantMP.rpx(8))
        }
        if c.locked {
            VStack(alignment: .leading, spacing: 6) {
                MerchantCityNodeCopy.text("merchantCityNode.write.lockedTitle").cyText(.bodyMedium)
                MerchantCityNodeCopy.text("merchantCityNode.write.lockedBody").cyText(.bodyCompact).foregroundStyle(.secondary)
                Button { Task { await reload() } } label: { MerchantCityNodeCopy.text("merchantCityNode.write.readback") }
                    .cyText(.bodyMedium).disabled(c.busy).accessibilityIdentifier("cityNodeHub.readback")
            }.padding(10).background(CYColor.warningSoft, in: RoundedRectangle(cornerRadius: CYRadius.card, style: .continuous)).accessibilityIdentifier("cityNodeHub.locked")
        }
        if manages {
            ForEach(p.applications) { applicationRow($0) }
            if p.isEmpty {
                // MP cy-empty kind="empty" (还没有节点 + 投放节点 CTA): the shared empty state with the MP empty art ("tray").
                // Its CTA stays secondary: 投放节点 above is the screen's one primary.
                if p.showsEmptyPlacementAction && showsProjectActions {
                    CYEmptyState(systemImage: "tray", LocalizedStringKey("merchantCityNode.empty.title"), tableName: MerchantCityNodeCopy.table,
                                 detail: LocalizedStringKey("merchantCityNode.empty.sub"), messageIdentifier: "cityNodeHub.empty",
                                 actionTitle: LocalizedStringKey("merchantCityNode.place.action"), actionIdentifier: "cityNodeHub.empty.place",
                                 action: { goCreate(p.quota) })
                } else {
                    CYEmptyState(systemImage: "tray", LocalizedStringKey("merchantCityNode.empty.title"), tableName: MerchantCityNodeCopy.table,
                                 detail: LocalizedStringKey("merchantCityNode.empty.sub"), messageIdentifier: "cityNodeHub.empty")
                }
            }
            ForEach(p.nodes) { nodeRow($0) }
        }
    }

    @ViewBuilder private func intro(_ quota: MerchantCityQuota) -> some View {
        VStack(alignment: .leading, spacing: MerchantMP.rpx(8)) {
            // MP `.cn-intro-row`: only the cy-info-pop ⓘ trigger (text-tertiary, 88 rpx hit area); the old intro line is gone.
            HStack(alignment: .center) {
                Button { showsInfo = true } label: {
                    Image(systemName: "info.circle")
                        .cyText(.bodyCompact)
                        .foregroundStyle(MerchantMP.Palette.text3)
                        .frame(minWidth: CYSpacing.minTouchTarget, minHeight: CYSpacing.minTouchTarget)
                        .contentShape(Rectangle())
                }
                    .accessibilityLabel(MerchantCityNodeCopy.text("merchantCityNode.info.title"))
                    // The MP dropped the visible intro line; VoiceOver still hears it as the ⓘ hint.
                    .accessibilityHint(MerchantCityNodeCopy.text("merchantCityNode.intro"))
                    .accessibilityIdentifier("cityNodeHub.info")
            }
            switch quota.state {
            case .unknown:
                if c.busy { MerchantCityNodeCopy.text("merchantCityNode.quota.loading").cyText(.meta).foregroundStyle(MerchantMP.Palette.text3) }
                else {
                    MerchantCityNodeInlineError(titleKey: "merchantCityNode.quota.unknownTitle", message: MerchantCityNodeCopy.string("merchantCityNode.quota.unknownSub"),
                        actionKey: "merchantCityNode.action.retry", identifier: "cityNodeHub.quota.retry") { if idle { Task { await reload() } } }
                }
            default:
                Text(verbatim: quotaLine(quota)).cyText(.meta).foregroundStyle(MerchantMP.Palette.text3).accessibilityIdentifier("cityNodeHub.quota")
            }
        }
        // MP .cn-intro: the ⓘ + quota sit in one white card (20/24 rpx padding, 32 rpx radius) above 投放节点.
        .padding(.vertical, MerchantMP.rpx(20)).padding(.horizontal, MerchantMP.rpx(24))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(MerchantMP.Palette.surface, in: RoundedRectangle(cornerRadius: MerchantMP.rpx(32), style: .continuous))
    }

    private func quotaLine(_ quota: MerchantCityQuota) -> String {
        let base = MerchantCityNodeCopy.format("merchantCityNode.quota.line", quota.used ?? 0, quota.maximum ?? 0)
        switch quota.state {
        case .none: return base + MerchantCityNodeCopy.string("merchantCityNode.quota.noneSuffix")
        case .full: return base + MerchantCityNodeCopy.string("merchantCityNode.quota.fullSuffix")
        default: return base
        }
    }

    private func rowKey(_ command: MerchantContentCommand) -> String { command.key + ":" + command.scopeKey }
    private func rowFailure(_ key: String) -> Bool {
        target == key && !c.busy && c.review == nil && c.receipt == nil && c.issue != nil && !confirming
    }

    @ViewBuilder private func applicationRow(_ row: MerchantCityNodeApplicationRow) -> some View {
        let cancel = MerchantContentCommand.cancelClaim(poiID: row.id)
        let key = rowKey(cancel), working = target == key && (c.busy || confirming)
        // MP `.cn-node.cn-node--application`: white 32 rpx card, name + status badge, red-ruled reject reason,
        // 撤回申请 as a plain right-hand text action; the row error sits under the card.
        VStack(alignment: .leading, spacing: MerchantMP.rpx(16)) {
            adaptiveRow(alignment: .center, spacing: MerchantMP.rpx(16)).callAsFunction {
                VStack(alignment: .leading, spacing: MerchantMP.rpx(8)) {
                    adaptiveRow(alignment: .center, spacing: MerchantMP.rpx(12)).callAsFunction {
                        Text(verbatim: MerchantCityNodeCopy.format("merchantCityNode.application.title",
                            MerchantCityNodeCopy.string(row.kind == .claim ? "merchantCityNode.application.claim" : "merchantCityNode.application.placement"),
                            row.name ?? MerchantCityNodeCopy.string("merchantCityNode.application.fallbackName")))
                            .cyText(.bodyCompact, weight: .semibold).foregroundStyle(MerchantMP.Palette.text)
                        switch row.audit {
                        case .reviewing: statusChip("merchantCityNode.audit.reviewing", tone: .neutral)
                        case .approved: statusChip("merchantCityNode.audit.approved", tone: .success)
                        case .rejected: statusChip("merchantCityNode.audit.rejected", tone: .warning)
                        }
                    }
                    if row.audit == .rejected, let reason = row.auditReason {
                        VStack(alignment: .leading, spacing: MerchantMP.rpx(8)) {
                            MerchantCityNodeCopy.text("merchantCityNode.audit.reason").cyText(.caption, weight: .bold).foregroundStyle(MerchantMP.Palette.danger)
                            Text(verbatim: reason).cyText(.caption).foregroundStyle(MerchantMP.Palette.text2)
                        }
                        .padding(.vertical, MerchantMP.rpx(16)).padding(.leading, MerchantMP.rpx(24)).padding(.trailing, MerchantMP.rpx(16))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(MerchantMP.Palette.danger.opacity(0.10))
                        .overlay(alignment: .leading) { MerchantMP.Palette.danger.frame(width: MerchantMP.rpx(6)).accessibilityHidden(true) }
                        .clipShape(RoundedRectangle(cornerRadius: MerchantMP.Metric.smallRadius, style: .continuous))
                        .padding(.top, MerchantMP.rpx(8))
                        .accessibilityElement(children: .combine).accessibilityIdentifier("cityNodeHub.reason.\(row.id)")
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if row.withdrawable && writesOpen {
                    Button { prepare(cancel) } label: {
                        textAction(working ? "merchantCityNode.withdraw.working" : "merchantCityNode.withdraw.action")
                    }.buttonStyle(.cyPressable).disabled(!idle).accessibilityIdentifier("cityNodeHub.withdraw.\(row.id)")
                }
            }
            .padding(.vertical, MerchantMP.rpx(20)).padding(.horizontal, MerchantMP.rpx(24))
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(MerchantMP.Palette.surface, in: RoundedRectangle(cornerRadius: MerchantMP.rpx(32), style: .continuous))
            if rowFailure(key) {
                MerchantCityNodeInlineError(titleKey: "merchantCityNode.withdraw.failed", message: MerchantCityNodeCopy.failure(c, fallback: MerchantCityNodeCopy.string("merchantCityNode.withdraw.fallback")),
                    actionKey: "merchantCityNode.action.retry", identifier: "cityNodeHub.withdraw.retry.\(row.id)") { prepare(cancel) }
            }
        }
        .accessibilityElement(children: .contain).accessibilityIdentifier("cityNodeHub.application.\(row.id)")
    }

    @ViewBuilder private func nodeRow(_ row: MerchantCityNodeRow) -> some View {
        let toggle = MerchantContentCommand.cityStatus(poiID: row.id, online: !row.isOnline)
        let key = rowKey(toggle), working = target == key && (c.busy || confirming)
        // MP `.cn-node`: name + 在架/下线 badge, 24 rpx tertiary template · tags line, 取打卡码 › link,
        // 下线 / 上架 as a plain right-hand text action; the row error sits under the card.
        VStack(alignment: .leading, spacing: MerchantMP.rpx(16)) {
            adaptiveRow(alignment: .center, spacing: MerchantMP.rpx(16)).callAsFunction {
                VStack(alignment: .leading, spacing: MerchantMP.rpx(8)) {
                    adaptiveRow(alignment: .center, spacing: MerchantMP.rpx(12)).callAsFunction {
                        Text(verbatim: row.name).cyText(.bodyCompact, weight: .semibold).foregroundStyle(MerchantMP.Palette.text)
                        statusChip(row.isOnline ? "merchantCityNode.node.online" : "merchantCityNode.node.offline", tone: row.isOnline ? .success : .neutral)
                    }
                    Text(verbatim: [row.templateTitle ?? MerchantCityNodeCopy.string("merchantCityNode.node.noTemplate"), row.tags].compactMap { $0 }.joined(separator: " · "))
                        .cyText(.meta).foregroundStyle(MerchantMP.Palette.text3).accessibilityIdentifier("cityNodeHub.node.sub.\(row.id)")
                    if row.usesPosterCode && canVerify && service is any MerchantCityNodePosterReading {
                        Button { loadPoster(row.id) } label: {
                            HStack(spacing: MerchantMP.rpx(8)) {
                                MerchantCityNodeCopy.text("merchantCityNode.poster.open").cyText(.caption)
                                Image(systemName: "chevron.right").cyText(.caption, weight: .semibold).accessibilityHidden(true)
                            }
                            .foregroundStyle(MerchantMP.Palette.text)
                            .frame(minHeight: CYSpacing.minTouchTarget)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.cyPressable)
                        .accessibilityIdentifier("cityNodeHub.poster.\(row.id)")
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if showsProjectActions {
                    Button { prepare(toggle) } label: {
                        textAction(working ? "merchantCityNode.node.working" : row.isOnline ? "merchantCityNode.node.takeOffline" : "merchantCityNode.node.putOnline")
                    }.buttonStyle(.cyPressable).disabled(!idle).accessibilityIdentifier("cityNodeHub.toggle.\(row.id)")
                }
            }
            .padding(.vertical, MerchantMP.rpx(20)).padding(.horizontal, MerchantMP.rpx(24))
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(MerchantMP.Palette.surface, in: RoundedRectangle(cornerRadius: MerchantMP.rpx(32), style: .continuous))
            if rowFailure(key) {
                MerchantCityNodeInlineError(titleKey: row.isOnline ? "merchantCityNode.node.offlineFailed" : "merchantCityNode.node.onlineFailed",
                    message: MerchantCityNodeCopy.failure(c, fallback: MerchantCityNodeCopy.string(row.isOnline ? "merchantCityNode.node.offlineFallback" : "merchantCityNode.node.onlineFallback")),
                    actionKey: "merchantCityNode.action.retry", identifier: "cityNodeHub.toggle.retry.\(row.id)") { prepare(toggle) }
            }
        }
        .accessibilityElement(children: .contain).accessibilityIdentifier("cityNodeHub.node.\(row.id)")
    }

    /// MP `cy-badge type="status"`: the shared status word (5-colour `CYStatusTone`), copy from the city-node table.
    private func statusChip(_ key: String, tone: CYStatusTone) -> some View {
        CYStatusChip(LocalizedStringKey(key), tone: tone, tableName: MerchantCityNodeCopy.table)
    }

    /// MP `.cn-node-btn`: a plain 24 rpx semibold text action, 88 rpx tall hit area, no fill.
    private func textAction(_ key: String) -> some View {
        MerchantCityNodeCopy.text(key)
            .cyText(.meta, weight: .semibold)
            .foregroundStyle(MerchantMP.Palette.text)
            .frame(minHeight: MerchantMP.Metric.buttonHeight)
            .padding(.leading, MerchantMP.rpx(16))
            .contentShape(Rectangle())
    }

    /// MP `.cn-op`: one equal-width white tile, icon + 24 rpx semibold label.
    private func opTile(_ key: String, systemImage: String) -> some View {
        HStack(spacing: MerchantMP.rpx(8)) {
            Image(systemName: systemImage).cyText(.meta, weight: .semibold).accessibilityHidden(true)
            MerchantCityNodeCopy.text(key).cyText(.meta, weight: .semibold)
        }
        .foregroundStyle(MerchantMP.Palette.text)
        .frame(maxWidth: .infinity, minHeight: MerchantMP.Metric.buttonHeight)
        .background(MerchantMP.Palette.surface, in: RoundedRectangle(cornerRadius: MerchantMP.Metric.innerRadius, style: .continuous))
        .contentShape(Rectangle())
    }

    /// Side by side at standard sizes; stacked at accessibility text sizes so names and buttons are not squeezed.
    private func adaptiveRow(alignment: VerticalAlignment = .center, spacing: CGFloat? = nil) -> AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: spacing))
            : AnyLayout(HStackLayout(alignment: alignment, spacing: spacing))
    }

    // MARK: Actions

    private func reload() async {
        await model.load()
        if c.isCurrent, c.snapshot != nil { listEverLoaded = true }
        await refreshVerify()
    }
    private func refreshVerify() async {
        guard let businessReader, let merchantID = c.snapshot?.access.merchantID else { canVerify = false; canManageProjects = nil; return }
        let scope = service.scope
        let access = try? await businessReader.access()
        guard scope == service.scope else { return }
        canVerify = access.map { MerchantCityNodeVerifyGrant.allows(permissions: $0.permissions, accessMerchantID: $0.merchantID, contentMerchantID: merchantID) } ?? false
        // MC7-24-2: same merchant + `merchant:project:manage`, like canVerify.
        canManageProjects = access.map { $0.merchantID == merchantID && $0.permissions.contains("merchant:project:manage") }
    }
    private func writable(_ command: MerchantContentCommand) -> Bool {
        guard let path = try? command.request().path else { return false }
        return MerchantCityNodeWriteGate.enabled(permitsWrites: service.permitsWrites, isOfflineExample: isOfflineFixture, path: path)
    }
    private func goCreate(_ quota: MerchantCityQuota) {
        guard idle else { return }
        switch quota.state {
        case .unknown: toast = MerchantCityNodeCopy.string("merchantCityNode.place.quotaRetry"); Task { await reload() }
        case .none: toast = MerchantCityNodeCopy.string("merchantCityNode.place.noQuota")
        case .full: toast = MerchantCityNodeCopy.string("merchantCityNode.place.full")
        case .available: showsCreate = true
        }
    }
    private func prepare(_ command: MerchantContentCommand) {
        guard idle else { return }
        guard writable(command) else { toast = MerchantCityNodeCopy.string("merchantCityNode.write.disabled"); return }
        target = rowKey(command); model.prepare(command)
    }
    private func confirm(_ review: MerchantContentReview) async {
        await model.confirm(review); confirming = false
        guard let receipt = c.receipt else { return }
        switch review.command {
        case .cancelClaim:
            toast = MerchantCityNodeCopy.string("merchantCityNode.withdraw.success"); claimModel.invalidate()
        case .cityStatus:
            toast = receipt.data.text.flatMap { $0.isEmpty ? nil : $0 } ?? MerchantCityNodeCopy.string("merchantCityNode.node.updated")
        default: break
        }
        target = nil
        await reload()
    }

    // MARK: Claim sheet

    private func openClaim() {
        guard idle else { return }
        showsClaim = true
    }
    private var claimSheet: some View {
        NavigationStack {
            ScrollView { LazyVStack(alignment: .leading, spacing: MerchantMP.rpx(16)) { claimContent }.padding(.horizontal, MerchantMP.Metric.pageX).padding(.bottom, MerchantMP.rpx(24)) }
                .navigationTitle(MerchantCityNodeCopy.string("merchantCityNode.claim.title"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .cancellationAction) {
                    Button { showsClaim = false } label: { MerchantCityNodeCopy.text("merchantCityNode.action.close") }.accessibilityIdentifier("cityNodeHub.claim.close")
                } }
                .task { if claimModel.coordinator.snapshot == nil && !claimModel.coordinator.busy { await claimModel.load() } }
                .cyModalConfirm(
                    isPresented: claimModel.coordinator.isCurrent && claimModel.coordinator.review != nil,
                    title: dialogTitle(claimModel.coordinator.review?.command),
                    message: dialogMessageText(claimModel.coordinator.review?.command),
                    cancelTitle: MerchantCityNodeCopy.string("merchantCityNode.action.cancel"),
                    confirmTitle: confirmLabel(claimModel.coordinator.review?.command),
                    isConfirmLoading: confirming,
                    confirmIdentifier: "cityNodeHub.claim.confirm",
                    onCancel: { if !confirming { claimModel.cancel() } },
                    onConfirm: {
                        if let review = claimModel.coordinator.review {
                            confirming = true
                            Task { await confirmClaim(review) }
                        }
                    }
                )
        }
    }
    @ViewBuilder private var claimContent: some View {
        let cc = claimModel.coordinator
        if cc.isCurrent, let snapshot = cc.snapshot {
            if let rows = MerchantCityClaimableProjection.rows(snapshot.value["rows"]) {
                if rows.isEmpty {
                    // MP cy-empty 还没有可认领的节点 (no CTA).
                    CYEmptyState(systemImage: "tray", LocalizedStringKey("merchantCityNode.claim.empty"), tableName: MerchantCityNodeCopy.table,
                                 messageIdentifier: "cityNodeHub.claim.empty")
                }
                ForEach(rows) { claimRow($0) }
            } else {
                claimLoadError(MerchantCityNodeCopy.string("merchantCityNode.claim.malformed"))
            }
        } else if cc.busy || cc.loadedScope != service.scope {
            ProgressView().frame(maxWidth: .infinity).padding(.vertical, 32).accessibilityIdentifier("cityNodeHub.claim.loading")
        } else {
            claimLoadError(MerchantCityNodeCopy.failure(cc, fallback: MerchantCityNodeCopy.string("merchantCityNode.claim.loadFailed")))
        }
    }
    private func claimLoadError(_ message: String) -> some View {
        VStack(spacing: 10) {
            MerchantCityNodeCopy.text("merchantCityNode.claim.loadFailed").cyText(.cardTitle)
            Text(verbatim: message).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
            Button { Task { await claimModel.load() } } label: { MerchantCityNodeCopy.text("merchantCityNode.action.retry") }
                .buttonStyle(.cy(.primary, .l)).disabled(claimModel.coordinator.busy).accessibilityIdentifier("cityNodeHub.claim.retry")
        }.frame(maxWidth: .infinity).padding(.vertical, 28).accessibilityElement(children: .contain).accessibilityIdentifier("cityNodeHub.claim.error")
    }
    @ViewBuilder private func claimRow(_ row: MerchantCityClaimableRow) -> some View {
        let cc = claimModel.coordinator
        let command = MerchantContentCommand.claim(poiID: row.id)
        let key = rowKey(command), working = claimTarget == key && (cc.busy || confirming)
        let failed = claimTarget == key && !cc.busy && cc.review == nil && cc.receipt == nil && cc.issue != nil && !confirming
        // MP `.cn-node.cn-node--sheet`: the same white row card inside the sheet, 申请认领 as a right-hand text action.
        VStack(alignment: .leading, spacing: MerchantMP.rpx(16)) {
            adaptiveRow(alignment: .center, spacing: MerchantMP.rpx(16)).callAsFunction {
                VStack(alignment: .leading, spacing: MerchantMP.rpx(8)) {
                    Text(verbatim: row.name).cyText(.bodyCompact, weight: .semibold).foregroundStyle(MerchantMP.Palette.text)
                    Text(verbatim: row.detail ?? MerchantCityNodeCopy.string("merchantCityNode.claim.platformNode")).cyText(.meta).foregroundStyle(MerchantMP.Palette.text3)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Button { prepareClaim(command) } label: {
                    textAction(working ? "merchantCityNode.claim.working" : "merchantCityNode.claim.action")
                }.buttonStyle(.cyPressable).disabled(cc.busy || cc.locked || cc.review != nil || confirming).accessibilityIdentifier("cityNodeHub.claim.apply.\(row.id)")
            }
            .padding(.vertical, MerchantMP.rpx(20)).padding(.horizontal, MerchantMP.rpx(24))
            .background(MerchantMP.Palette.surface, in: RoundedRectangle(cornerRadius: MerchantMP.rpx(32), style: .continuous))
            if failed {
                MerchantCityNodeInlineError(titleKey: "merchantCityNode.claim.failed", message: MerchantCityNodeCopy.failure(cc, fallback: MerchantCityNodeCopy.string("merchantCityNode.claim.fallback")),
                    actionKey: "merchantCityNode.action.retry", identifier: "cityNodeHub.claim.retry.\(row.id)") { prepareClaim(command) }
            }
        }
        .accessibilityElement(children: .contain).accessibilityIdentifier("cityNodeHub.claim.row.\(row.id)")
    }
    private func prepareClaim(_ command: MerchantContentCommand) {
        let cc = claimModel.coordinator
        guard !cc.busy, !cc.locked, cc.review == nil, !confirming else { return }
        guard writable(command) else { toast = MerchantCityNodeCopy.string("merchantCityNode.write.disabled"); return }
        claimTarget = rowKey(command); claimModel.prepare(command)
    }
    private func confirmClaim(_ review: MerchantContentReview) async {
        await claimModel.confirm(review); confirming = false
        guard claimModel.coordinator.receipt != nil else { return }
        claimTarget = nil; showsClaim = false; claimModel.invalidate()
        toast = MerchantCityNodeCopy.string("merchantCityNode.claim.success")
        await reload()
    }

    // MARK: Poster

    private func loadPoster(_ poiID: Int) {
        guard canVerify else { toast = MerchantCityNodeCopy.string("merchantCityNode.permission.verify"); return }
        guard let reader = service as? any MerchantCityNodePosterReading else { return }
        guard let source = c.snapshot, let ticket = posterReads.begin(owner: ObjectIdentifier(service),
            scope: service.scope, source: source, poiID: poiID,
            active: posterVisible && posterScene == .active, authorized: canVerify && c.isCurrent) else { return }
        if poster?.poiID == poiID { poster?.phase = .loading } else { poster = Poster(poiID: poiID, phase: .loading) }
        Task {
            guard !Task.isCancelled, posterReadAllowed(poiID: poiID, ticket: ticket) else { return }
            let phase: Poster.Phase
            do {
                let data = try await reader.cityPosterCode(poiID: poiID)
                if let code = try? MerchantCityNodePosterCode(data) { phase = .ready(code) }
                // MC7-24-6: MP code-text.js `pickCode` — no usable image but a server `code` is still 出码成功, shown as text.
                else if let text = Self.posterCodeText(data) { phase = .codeText(text, name: MerchantCityNodeScalar.text(data["nodeName"])) }
                else { throw MerchantContentFailure.malformed }
            }
            catch is URLError { phase = .failed(MerchantCityNodeCopy.string("merchantCityNode.poster.network")) }
            catch { phase = .failed(MerchantCityNodeCopy.string("merchantCityNode.poster.failedSub")) }
            guard !Task.isCancelled, poster?.poiID == poiID, posterReadAllowed(poiID: poiID, ticket: ticket) else { return }
            poster?.phase = phase
        }
    }
    private func retirePoster() { posterReads.retire(); poster = nil }
    private static func posterCodeText(_ data: MerchantContentValue) -> String? {
        if let number = data["code"].integer { return String(number) }
        let text = (data["code"].text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }
    private func posterReadAllowed(poiID: Int, ticket: UUID? = nil) -> Bool {
        guard let source = c.snapshot else { return false }
        return posterReads.allows(ticket ?? posterReads.ticket, owner: ObjectIdentifier(service),
            scope: service.scope, source: source, poiID: poiID,
            active: posterVisible && posterScene == .active, authorized: canVerify && c.isCurrent)
    }
    private func posterSheet(_ shown: Poster) -> some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: MerchantMP.rpx(16)) {
                    switch shown.phase {
                    case .loading:
                        ProgressView().frame(maxWidth: .infinity, minHeight: 240).accessibilityIdentifier("cityNodeHub.poster.loading")
                    case .ready(let code):
                        CYAsyncImage(url: code.imageURL) { phase in
                            if let image = phase.image { image.resizable().scaledToFit() }
                            else if phase.error != nil { Image(systemName: "qrcode").resizable().scaledToFit().foregroundStyle(.secondary).padding(40) }
                            else { ProgressView() }
                        }
                        // MP `.cn-poster-img`: 420 rpx square on the subtle fill, 24 rpx radius.
                        .frame(width: MerchantMP.rpx(420), height: MerchantMP.rpx(420))
                        .background(MerchantMP.Palette.subtle)
                        .clipShape(RoundedRectangle(cornerRadius: MerchantMP.Metric.innerRadius, style: .continuous))
                        .accessibilityLabel(MerchantCityNodeCopy.text("merchantCityNode.poster.title"))
                            .accessibilityIdentifier("cityNodeHub.poster.image")
                        if let name = code.nodeName { Text(verbatim: name).cyText(.bodyCompact, weight: .semibold).foregroundStyle(MerchantMP.Palette.text).padding(.top, MerchantMP.rpx(8)).accessibilityIdentifier("cityNodeHub.poster.name") }
                        // MC7-24-3: a real save / share action instead of the MP long-press hint.
                        // MC8-24-9: share the picture itself (存储图像), not only its URL.
                        MerchantPosterImageShareButton(url: code.imageURL, title: code.nodeName ?? MerchantCityNodeCopy.string("merchantCityNode.poster.title"))
                        MerchantCityNodeCopy.text("merchantCityNode.poster.hintPrint").cyText(.caption).foregroundStyle(MerchantMP.Palette.text3).multilineTextAlignment(.center)
                    case .codeText(let text, let name):
                        // MP cy-code-text: monospaced, selectable code + 二维码暂时不可用，可长按复制验证码.
                        Text(verbatim: text).font(.system(.title, design: .monospaced).weight(.semibold)).textSelection(.enabled)
                            .frame(maxWidth: .infinity, minHeight: 120)
                            .accessibilityLabel(Text("merchantCoop.cityNode.poster.codeText.a11y \(text)"))
                            .accessibilityIdentifier("cityNodeHub.poster.codeText")
                        if let name { Text(verbatim: name).cyText(.cardTitle) }
                        Button {
                            LocalPasteboard.copy(text)
                            AccessibilityNotification.Announcement(appLocalized("localCopy.copied", locale: locale)).post()
                        } label: {
                            Label("merchantCoop.cityNode.poster.copyCode", systemImage: "doc.on.doc").frame(maxWidth: .infinity, minHeight: CYSpacing.minTouchTarget)
                        }
                        .buttonStyle(.cy(.primary, .l)).accessibilityIdentifier("cityNodeHub.poster.copyCode")
                        Text("merchantCoop.cityNode.poster.codeText.hint").cyText(.bodyCompact).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    case .failed(let message):
                        VStack(spacing: 10) {
                            MerchantCityNodeCopy.text("merchantCityNode.poster.failedTitle").cyText(.cardTitle)
                            Text(verbatim: message).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
                            Button { loadPoster(shown.poiID) } label: { MerchantCityNodeCopy.text("merchantCityNode.poster.retry") }
                                .buttonStyle(.cy(.primary, .l)).accessibilityIdentifier("cityNodeHub.poster.retry")
                        }.padding(.vertical, 28).accessibilityElement(children: .contain).accessibilityIdentifier("cityNodeHub.poster.error")
                    }
                }.padding(MerchantMP.rpx(24))
            }
            .navigationTitle(MerchantCityNodeCopy.string("merchantCityNode.poster.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) {
                Button { retirePoster() } label: { MerchantCityNodeCopy.text("merchantCityNode.action.close") }.accessibilityIdentifier("cityNodeHub.poster.close")
            } }
        }
    }

    // MARK: Confirmation copy

    private func dialogTitle(_ command: MerchantContentCommand?) -> String {
        switch command {
        case .claim?: return MerchantCityNodeCopy.string("merchantCityNode.confirm.claimTitle")
        case .cancelClaim?: return MerchantCityNodeCopy.string("merchantCityNode.confirm.withdrawTitle")
        case .cityStatus(_, let online)?: return MerchantCityNodeCopy.string(online ? "merchantCityNode.confirm.onlineTitle" : "merchantCityNode.confirm.offlineTitle")
        default: return ""
        }
    }
    private func dialogMessageText(_ command: MerchantContentCommand?) -> String {
        switch command {
        case .claim?: return MerchantCityNodeCopy.string("merchantCityNode.confirm.claimBody")
        case .cancelClaim?: return MerchantCityNodeCopy.string("merchantCityNode.confirm.withdrawBody")
        case .cityStatus(_, let online)?: return MerchantCityNodeCopy.string(online ? "merchantCityNode.confirm.onlineBody" : "merchantCityNode.confirm.offlineBody")
        default: return ""
        }
    }
    private func confirmLabel(_ command: MerchantContentCommand?) -> String {
        guard let command else { return MerchantCityNodeCopy.string("merchantCityNode.action.ok") }
        switch command {
        case .claim: return MerchantCityNodeCopy.string("merchantCityNode.claim.action")
        case .cancelClaim: return MerchantCityNodeCopy.string("merchantCityNode.withdraw.action")
        case .cityStatus(_, let online): return MerchantCityNodeCopy.string(online ? "merchantCityNode.node.putOnline" : "merchantCityNode.node.takeOffline")
        default: return MerchantCityNodeCopy.string("merchantCityNode.action.ok")
        }
    }
    private func isDestructive(_ command: MerchantContentCommand?) -> Bool {
        guard let command else { return false }
        switch command { case .cancelClaim: return true; case .cityStatus(_, let online): return !online; default: return false }
    }
}
