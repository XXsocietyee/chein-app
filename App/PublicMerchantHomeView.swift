import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Hosts supply a session/region-scoped reader. Default construction cannot access the backend or media.
@MainActor struct PublicMerchantHomeContext {
    var reader: any PublicMerchantHomeReading = DisabledPublicMerchantHomeReader()
    var publicReviews: ((PublicMerchantReviewTarget) -> AnyView)?
    var featured: PublicMerchantFeaturedContext?
    var ownerProfile: PublicMerchantOwnerProfileContext?
    var gamePlayerDestination: ((PublicMerchantRowID, AnyView?) -> AnyView)?
    var gameFactsDestination: ((PublicMerchantRowID) -> AnyView)?
    var shopNpcChat = false
    // Correct future consumer: MerchantNpcApi /api/ai/npc/merchant-chat with merchant row ID.
    // Never route this public merchant card into play-node ShopNpc /shop-chat.
    var npcDestination: ((PublicMerchantRowID, PublicMerchantHome.NPC) -> AnyView)?
    // Optional approved renderer; nil always produces an accessible local placeholder.
    var image: ((String) -> AnyView)?
}

@MainActor struct PublicMerchantHomeView: View {
    @Environment(\.locale) private var locale
    @Environment(\.dismiss) private var dismiss
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    @Environment(\.memberPopupActions) private var popupActions
    let target: PublicMerchantHomeTarget?
    var context = PublicMerchantHomeContext()
    @State private var home: PublicMerchantHome?
    @State private var failure: PublicMerchantHomeFailure?
    @State private var loading = false
    @State private var generation = 0
    @State private var loadedKey: Key?
    @State private var snapshotID = UUID()
    @State private var featuredSelection: PublicMerchantFeaturedSelection?
    @State private var ownerSelection: PublicMerchantOwnerProfileSelection?
    @State private var gameFactsSelection: MerchantGameFactsSelection?
    @State private var showsNPCChatSheet = false
    @State private var showsCoopInviteSheet = false
    @State private var toastMessage: LocalizedStringKey?
    @State private var toastTone: CYToastTone = .info
    /// Live `canBack`: the page stack has a screen underneath. Unknown until the navigation controller reports it.
    @State private var canPop = false
    private var gameFactsBinding: Binding<MerchantGameFactsSelection?> {
        let captured = gameFactsSelection?.id
        return Binding(get: { gameFactsSelection }, set: { next in
            guard next == nil, let captured, gameFactsSelection?.id == captured else { return }
            gameFactsSelection = nil
        })
    }
    private var ownerBinding: Binding<PublicMerchantOwnerProfileSelection?> {
        let captured = ownerSelection?.id
        return Binding(get: { ownerSelection }, set: { next in
            guard next == nil, let captured, ownerSelection?.id == captured else { return }
            ownerSelection = nil
        })
    }
    private struct Key: Hashable { let target: PublicMerchantHomeTarget?; let scope: UUID; let configured: Bool }
    private var key: Key { .init(target: target, scope: context.reader.scope, configured: context.reader.isConfigured) }
    var body: some View {
        List {
            if target == nil { issue(.invalid) }
            else if !context.reader.isConfigured { issue(.notConfigured) }
            else if loading || loadedKey != key {
                // vf 12-11 · MP profile/index.wxml:10 cy-skeleton type="card" count=3 (skeletonItems [1,2,3]):
                // three card placeholders straight on the page, 24rpx apart, 32rpx page edge.
                VStack(spacing: MerchantMP.Metric.cardGap) {
                    ForEach(0..<3, id: \.self) { _ in CYSkeleton(variant: .card).accessibilityHidden(true) }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityIdentifier("merchant.publicHome.loading")
                .accessibilityLabel(Text("merchant.publicHome.loading"))
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets(top: MerchantMP.rpx(24), leading: MerchantMP.Metric.pageX,
                                          bottom: MerchantMP.rpx(24), trailing: MerchantMP.Metric.pageX))
            }
            else if let failure { issue(failure) }
            else if let home { profile(home) }
        }
        .navigationTitle("merchant.publicHome.title")
        .navigationBarTitleDisplayMode(.inline)
        .cyTransparentEdgeNav()
        #if canImport(UIKit)
        .background {
            MerchantProfileCanPopProbe(canPop: $canPop)
                .frame(width: 0, height: 0)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        #endif
        .toolbar {
            // MC8-03-2: share the canonical public home once it is loaded (real name, memberId).
            if let home, loadedKey == key, failure == nil {
                ToolbarItem(placement: .topBarTrailing) {
                    MerchantPublicHomeShareButton(memberID: home.memberId, storeName: home.name)
                }
            }
        }
        .cyDomainScreen(.player)
        .task(id: key) { await load() }
        .navigationDestination(item: $featuredSelection) { selection in
            if canOpen(selection), let destination = context.featured {
                destination.destination(selection.route)
            } else { Text("merchant.publicHome.unavailable") }
        }
        .navigationDestination(item: ownerBinding) { selection in
            if let destination = context.ownerProfile, isCurrentOwner(selection) {
                PublicMerchantOwnerProfileDestination(selection: selection, context: destination,
                    isCurrent: { isCurrentOwner(selection) })
                    .id(selection.id)
            } else { Text("merchant.publicHome.unavailable") }
        }
        .navigationDestination(item: gameFactsBinding) { selection in
            if isCurrentGameFacts(selection), let destination = context.gameFactsDestination {
                destination(selection.row).id(selection.id)
            } else { Text("merchant.publicHome.unavailable") }
        }
        .onChange(of: key) { _, _ in featuredSelection = nil; ownerSelection = nil; gameFactsSelection = nil }
        .onChange(of: key) { _, _ in showsNPCChatSheet = false; showsCoopInviteSheet = false }
        .onChange(of: context.featured?.scope) { _, _ in featuredSelection = nil }
        // Preserve the link backing a pushed reviews screen; key fencing still hides stale data.
        .onDisappear { generation += 1; loading = false }
        .cyToast(message: $toastMessage, tone: toastTone)
        .cySheet(isPresented: $showsNPCChatSheet) {
            if let home, let npc = home.npc,
               let raw = home.id, let row = PublicMerchantRowID(raw),
               let destination = context.npcDestination {
                MemberMerchantNPCChatSheet(
                    title: npc.name ?? MemberPopupCopy.text("店铺形象", "Merchant AI", locale: locale),
                    onExport: popupActions.exportNPCChatTranscript.map { action in
                        {
                            if let transcript = await action(), !transcript.isEmpty {
                                LocalPasteboard.copy(transcript)
                                toastTone = .success
                                toastMessage = LocalizedStringKey(MemberPopupCopy.text("对话记录已复制", "Chat records copied", locale: locale))
                            } else {
                                toastTone = .info
                                toastMessage = LocalizedStringKey(MemberPopupCopy.text("暂无可导出的对话记录", "No chat records to export", locale: locale))
                            }
                        }
                    },
                    onClear: popupActions.clearNPCChatLogs.map { action in
                        {
                            switch await action() {
                            case .deleted:
                                toastTone = .success
                                toastMessage = LocalizedStringKey(MemberPopupCopy.text("已清除对话记录", "Chat records cleared", locale: locale))
                            case .unknown:
                                toastTone = .warning
                                toastMessage = LocalizedStringKey(MemberPopupCopy.text("清除结果待确认，请刷新查看", "Clear outcome unknown", locale: locale))
                            case nil:
                                toastTone = .info
                                toastMessage = LocalizedStringKey(MemberPopupCopy.text("请在设置 -> AI 对话记录中清除", "Manage deletion in Settings -> AI Chat Records", locale: locale))
                            }
                        }
                    },
                    onClose: { showsNPCChatSheet = false }
                ) {
                    destination(row, npc)
                }
                .cyDomainSheet(detents: [.full])
            }
        }
        .cySheet(isPresented: $showsCoopInviteSheet) {
            if PlayerLaunch.merchantCenterEnabled, let home,
               let loadTopics = popupActions.loadCoopInviteTopics,
               let loadChapters = popupActions.loadCoopInviteChapters {
                MemberCoopInviteSheet(
                    targetName: home.name ?? "",
                    merchantMemberID: home.memberId,
                    loadTopics: loadTopics,
                    loadChapters: loadChapters,
                    onOpenFullCoopFlow: nil,
                    onClose: { showsCoopInviteSheet = false }
                )
                .cyDomainSheet(detents: [.half, .full])
            }
        }
    }
    /// `pages/merchant/profile` shell (index.wxml:10-26, index.js `onBack` / `canBack`).
    /// Invalid is one line, 链接已失效, and one 返回: pop when a screen is underneath, otherwise home.
    /// A closed store is 商家不存在或未开放 · 回首页. A failed read is 资料加载失败 · 重试 · 回首页,
    /// with no invented subtitle (`PublicMerchantHomeFailure` carries no request message).
    /// 返回上一页 is the separate exit, and only while this screen can pop.
    @ViewBuilder private func issue(_ failure: PublicMerchantHomeFailure) -> some View {
        switch failure {
        case .notConfigured:
            Text(LocalizedStringKey(failure.localizationKey)).accessibilityIdentifier(failure.localizationKey)
        case .invalid:
            // pp5: MP cy-empty kind="missing-param" (链接已失效) · 返回, then 返回上一页 while the page can pop.
            PP5MerchantShellState(title: "userinfo.missing.title", titleID: "merchant.publicHome.invalid",
                                  primaryTitle: "userinfo.missing.back", primaryID: .back,
                                  primaryAction: onBack,
                                  showsPreviousExit: canPop, onPrevious: { dismiss() })
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
        case .unavailable:
            PP5MerchantShellState(title: "merchant.publicHome.unavailable", titleID: "merchant.publicHome.unavailable",
                                  primaryTitle: "merchant.publicHome.goHome", primaryID: .home,
                                  primaryAction: goHome,
                                  showsPreviousExit: canPop, onPrevious: { dismiss() })
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
        case .retryable:
            PP5MerchantShellState(title: "merchant.publicHome.failedTitle", titleID: "merchant.publicHome.failed",
                                  primaryTitle: "merchant.publicHome.retry", primaryID: .retry,
                                  primaryIsRetry: true, primaryAction: { Task { await load() } },
                                  showsHomeExit: true, onHome: goHome,
                                  showsPreviousExit: canPop, onPrevious: { dismiss() })
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
        }
    }

    /// Live `onBack`: pop when `canBack`, otherwise the home tab.
    private func onBack() {
        if canPop { dismiss() } else { goHome() }
    }

    private func goHome() {
        if rootTabSwitch.isAvailable { rootTabSwitch(.home) } else { dismiss() }
    }
    @ViewBuilder private func profile(_ value: PublicMerchantHome) -> some View {
        if context.reader.isOfflineExample {
            Text("merchant.publicHome.synthetic")
                .cyText(.caption)
                .foregroundStyle(CYColor.textSecondary)
        }
        Section {
            media(value.coverImage, label: "merchant.publicHome.cover")
            media(value.logo, label: "merchant.publicHome.logo")
            CYHeroHeader(verbatim: value.name?.isEmpty == false ? value.name! : String(localized: LocalizedStringResource("merchant.publicHome.merchant", locale: locale)))
            PublicMerchantHomeBusinessStatusLabel(state: value.businessState)
            field(value.slogan); field(value.cityRole)
            if let categories = value.sysCategoryList {
                ForEach(Array(categories.enumerated()), id: \.offset) { _, category in field(category.categoryName) }
            }
            field(value.address); field(value.businessTime)
        }
        if context.ownerProfile != nil, let target,
           let selection = PublicMerchantOwnerProfileSelection(home: value, target: target,
               scope: context.reader.scope, snapshot: snapshotID), canOpenOwner(selection) {
            Section {
                Button {
                    guard ownerSelection == nil, canOpenOwner(selection) else { return }
                    ownerSelection = selection
                } label: {
                    CYListRow("social.profile", card: true) { CYRowIcon(systemImage: "person.crop.rectangle") }
                }
                .buttonStyle(.plain)
                    .accessibilityIdentifier("merchant.publicHome.ownerProfile")
            }
        }
        featuredCard(value)
        if !context.reader.isOfflineExample { PublicMerchantTrustSection(merchantID: value.id) }
        if let review = value.reviewTarget, let destination = context.publicReviews {
            NavigationLink { destination(review) } label: {
                CYListRow("merchant.publicHome.reviews", trailing: .none, card: true) { CYRowIcon(systemImage: "star.bubble") }
            }.buttonStyle(.plain)
                .accessibilityIdentifier("merchant.publicHome.reviews")
        }
        // Original receipts remain reachable even if the current NPC card was removed.
        if context.gameFactsDestination != nil, let target,
           let selection = MerchantGameFactsSelection(home: value, target: target,
               scope: context.reader.scope, snapshot: snapshotID), canOpenGameFacts(selection) {
            Section {
                Button {
                    guard gameFactsSelection == nil, canOpenGameFacts(selection) else { return }
                    gameFactsSelection = selection
                } label: {
                    CYListRow(verbatim: appLocalized("merchant.publicHome.gameFacts", locale: locale), card: true) {
                        CYRowIcon(systemImage: "doc.text.magnifyingglass")
                    }
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("merchant.publicHome.gameFacts")
            }
        }
        if value.hasNPCIdentity, let npc = value.npc {
            Section("merchant.publicHome.npc") {
                media(npc.avatar, label: "merchant.publicHome.npc")
                field(npc.name); field(npc.greeting)
                if value.canOfferNPCChat(shopNpcChat: context.shopNpcChat), value.id != nil,
                   context.npcDestination != nil {
                    Button {
                        showsNPCChatSheet = true
                    } label: {
                        CYListRow("merchant.publicHome.chat", card: true) { CYRowIcon(systemImage: "bubble.left") }
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("merchant.publicHome.chat")
                }
            }
        }
        if let merchantID = value.id, merchantID > 0 {
            // BL-69: the merchant's city node and its favorite toggle; no node hides the row.
            Section { MerchantCityNodeFavoriteRow(merchantID: merchantID) }
        }
        if !(value.storyTitle ?? "").isEmpty || !(value.description ?? "").isEmpty {
            Section("merchant.publicHome.about") { field(value.storyTitle); field(value.description) }
        }
        if !value.galleryItems.isEmpty {
            Section("merchant.publicHome.gallery") {
                ForEach(Array(value.galleryItems.enumerated()), id: \.offset) { _, item in media(item, label: "merchant.publicHome.photo") }
            }.accessibilityIdentifier("merchant.publicHome.gallery")
        }
        if !value.tagItems.isEmpty { Section("merchant.publicHome.tags") { Text(value.tagItems.joined(separator: " · ")).fixedSize(horizontal: false, vertical: true) } }
        if value.hasCooperation {
            Section("merchant.publicHome.cooperation") {
                if let capacity = value.capacity, capacity > 0 {
                    CYListRow("merchant.publicHome.capacity", trailing: .value(String(capacity)), card: true)
                }
                labeled(value.availableTime, label: "merchant.publicHome.availableTime")
                labeled(value.suitActivityTypes, label: "merchant.publicHome.activityTypes")
                labeled(value.demand, label: "merchant.publicHome.demand")
                // K12: 发送邀约 is a coop entry on the public store page. Hidden in Release.
                if PlayerLaunch.merchantCenterEnabled, popupActions.loadCoopInviteTopics != nil {
                    CYPillButton(
                        verbatim: MemberPopupCopy.text("发送邀约", "Send Invitation", locale: locale),
                        style: .secondary
                    ) {
                        showsCoopInviteSheet = true
                    }
                    .accessibilityIdentifier("merchant.publicHome.coopInvite")
                }
            }.accessibilityIdentifier("merchant.publicHome.cooperation")
        }
    }
    @ViewBuilder private func featuredCard(_ value: PublicMerchantHome) -> some View {
        if let target, let featured = value.publicFeatured(for: target), let route = featured.route {
            Section("merchant.publicHome.featured.title") {
                PublicMerchantFeaturedCard(featured: featured, image: context.image)
                if let destination = context.featured,
                   let selection = PublicMerchantFeaturedSelection(home: value, target: target,
                       homeScope: context.reader.scope, destinationScope: destination.scope, snapshotID: snapshotID),
                   canOpen(selection) {
                    CYPillButton(LocalizedStringKey(route == .couponWallet ? "merchant.publicHome.featured.openWallet" : "merchant.publicHome.featured.openActivity")) {
                        guard canOpen(selection) else { return }
                        featuredSelection = selection
                    }.accessibilityIdentifier("merchant.publicHome.featured.open")
                }
            }
        }
    }
    private func canOpen(_ selection: PublicMerchantFeaturedSelection) -> Bool {
        guard !loading, failure == nil, loadedKey == key, context.reader.isConfigured,
              let home, let target, let destination = context.featured, destination.isCurrent() else { return false }
        return selection.isCurrent(home: home, target: target, homeScope: context.reader.scope,
                                   destinationScope: destination.scope, snapshotID: snapshotID)
    }
    private func isCurrentGameFacts(_ selection: MerchantGameFactsSelection) -> Bool {
        gameFactsSelection?.id == selection.id && canOpenGameFacts(selection)
    }
    private func canOpenGameFacts(_ selection: MerchantGameFactsSelection) -> Bool {
        guard !loading, failure == nil, loadedKey == key, context.reader.isConfigured,
              context.gameFactsDestination != nil, let home, let target else { return false }
        return selection.matches(home: home, target: target, scope: context.reader.scope, snapshot: snapshotID)
    }
    private func isCurrentOwner(_ selection: PublicMerchantOwnerProfileSelection) -> Bool {
        ownerSelection?.id == selection.id && canOpenOwner(selection)
    }
    private func canOpenOwner(_ selection: PublicMerchantOwnerProfileSelection) -> Bool {
        guard !loading, failure == nil, loadedKey == key, context.reader.isConfigured,
              context.ownerProfile != nil, let home, let target else { return false }
        return selection.matches(home: home, target: target, scope: context.reader.scope, snapshot: snapshotID)
    }
    @ViewBuilder private func field(_ value: String?) -> some View { if let value, !value.isEmpty { Text(verbatim: value).textSelection(.enabled).fixedSize(horizontal: false, vertical: true) } }
    @ViewBuilder private func labeled(_ value: String?, label: LocalizedStringKey) -> some View {
        if let value, !value.isEmpty { LabeledContent(label, value: value) }
    }
    @ViewBuilder private func media(_ value: String?, label: LocalizedStringKey) -> some View {
        if let value, !value.isEmpty {
            if let image = context.image { image(value).accessibilityLabel(Text(label)) }
            else { Label(label, systemImage: "photo").cyText(.meta).foregroundStyle(CYColor.textSecondary) }
        }
    }
    private func load() async {
        generation += 1
        let ticket = generation; let snapshot = key
        home = nil; failure = nil; loadedKey = nil; loading = true
        snapshotID = UUID(); featuredSelection = nil; ownerSelection = nil; gameFactsSelection = nil
        guard let target else { loading = false; failure = .invalid; loadedKey = snapshot; return }
        guard context.reader.isConfigured else { loading = false; failure = .notConfigured; loadedKey = snapshot; return }
        do {
            let result = try await context.reader.home(target)
            guard ticket == generation, snapshot == key, !Task.isCancelled else { return }
            home = result
        } catch {
            guard ticket == generation, snapshot == key, !Task.isCancelled else { return }
            failure = (error as? PublicMerchantHomeFailure) ?? .retryable
        }
        guard ticket == generation, snapshot == key, !Task.isCancelled else { return }
        loadedKey = snapshot; loading = false
    }
}

struct PublicMerchantHomeBusinessStatusLabel: View {
    let state: PublicMerchantBusinessState
    var localizationKey: String {
        switch state {
        case .open: "merchant.publicHome.open"
        case .closed: "merchant.publicHome.closed"
        case .unknown: "merchant.publicHome.businessUnknown"
        }
    }
    var symbol: String {
        switch state {
        case .open: "storefront"
        case .closed: "moon.zzz"
        case .unknown: "questionmark.circle"
        }
    }
    var body: some View {
        CYStatusChip(LocalizedStringKey(localizationKey), tone: tone, systemImage: symbol)
            .accessibilityIdentifier("merchant.publicHome.businessStatus")
    }
    private var tone: CYStatusTone {
        switch state {
        case .open: return .success
        case .closed: return .neutral
        case .unknown: return .warning
        }
    }
}

/// The merchant response supplies the owner identity. A merchant row is never a user ID.
struct PublicMerchantOwnerProfileSelection: Hashable, Identifiable {
    let id = UUID()
    let owner: PublicMerchantOwnerID
    let target: PublicMerchantHomeTarget
    let scope: UUID
    let snapshot: UUID
    init?(home: PublicMerchantHome, target: PublicMerchantHomeTarget, scope: UUID, snapshot: UUID) {
        guard let raw = home.memberId, let owner = PublicMerchantOwnerID(raw) else { return nil }
        switch target {
        case .ownerMemberID(let requested): guard requested == owner else { return nil }
        case .legacyMerchantRowID(let row): guard home.id == row.rawValue else { return nil }
        }
        self.owner = owner; self.target = target; self.scope = scope; self.snapshot = snapshot
    }
    func matches(home: PublicMerchantHome, target: PublicMerchantHomeTarget, scope: UUID, snapshot: UUID) -> Bool {
        guard self.target == target, self.scope == scope, self.snapshot == snapshot,
              let current = Self(home: home, target: target, scope: scope, snapshot: snapshot) else { return false }
        return current.owner == owner
    }
}

@MainActor struct PublicMerchantOwnerProfileContext {
    let makeReader: (Int) -> ProfilePublicInfoReader?
    let squareReader: any SquareReading
}

/// Reader creation happens only in the opened destination. No social action or
/// owner-private capability is inherited from the merchant surface.
@MainActor private struct PublicMerchantOwnerProfileDestination: View {
    let selection: PublicMerchantOwnerProfileSelection
    let context: PublicMerchantOwnerProfileContext
    let isCurrent: () -> Bool
    @State private var reader: ProfilePublicInfoReader?
    @State private var prepared = false
    var body: some View {
        Group {
            if !isCurrent() { Text("merchant.publicHome.unavailable") }
            else if prepared {
                ProfilePublicInfoHost(reader: reader) { scoped in
                    SocialPublicProfileView(memberID: selection.owner.rawValue, reader: scoped,
                        squareReader: context.squareReader, actions: nil,
                        isCurrent: { isCurrent() && scoped.isCurrent })
                }
            } else { ProgressView("social.loading") }
        }
        .onAppear {
            guard !prepared, isCurrent() else { return }
            reader = context.makeReader(selection.owner.rawValue); prepared = true
        }
    }
}

#if canImport(UIKit)
/// Live `getCurrentPages().length > 1`. Reports whether this screen's navigation stack can pop.
private struct MerchantProfileCanPopProbe: UIViewControllerRepresentable {
    @Binding var canPop: Bool

    func makeUIViewController(context: Context) -> Probe {
        let probe = Probe()
        probe.onChange = { [binding = $canPop] value in
            if binding.wrappedValue != value { binding.wrappedValue = value }
        }
        return probe
    }

    func updateUIViewController(_ probe: Probe, context: Context) {
        probe.onChange = { [binding = $canPop] value in
            if binding.wrappedValue != value { binding.wrappedValue = value }
        }
        probe.publish()
    }

    final class Probe: UIViewController {
        var onChange: ((Bool) -> Void)?

        override func didMove(toParent parent: UIViewController?) {
            super.didMove(toParent: parent)
            publish()
        }

        override func viewWillAppear(_ animated: Bool) {
            super.viewWillAppear(animated)
            publish()
        }

        func publish() {
            let canPop = (navigationController?.viewControllers.count ?? 0) > 1
            onChange?(canPop)
        }
    }
}
#endif
