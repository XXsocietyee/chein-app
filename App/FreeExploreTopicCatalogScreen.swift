import SwiftUI

/// MKT-7-1 / flows-g1 `free-explore?topicId=`: `loadEntry` reads `GET /api/free-explore/bundle/catalog?topicId=`.
/// Native r2 still draws `NativeFreeExploreBundleDetailView`. With that flag off, this screen paints the live
/// `index.wxml` catalog: an inline error, 刷新 (处理中 while the read runs), the topic name (empty falls back to
/// 自由探索), 暂未开售 when sale is off, then one block per chapter. A catalog failure does not set `featureOff`
/// (only the order `reload` path does), so 刷新 stays. Signed out is the login gate: 登录后查看 and 登录.
/// Read only: the catalog never enables a reservation or a purchase here.
@MainActor struct FreeExploreTopicCatalogScreen: View {
    let topicID: Int
    @ObservedObject var session: AppSession
    var onSignIn: () -> Void = {}

    private enum Phase: Equatable {
        case loading, signedOut
        case failed(ledgerOff: Bool, message: String?)
        case ready(FreeExploreLaunchCatalog)
    }
    @State private var phase: Phase = .loading
    @State private var openingTopic = false
    @Environment(\.locale) private var locale

    var body: some View {
        Group {
            if NativeR2Flags.freeExplore {
                NativeFreeExploreBundleDetailView(state: nativeState, onSignIn: onSignIn,
                                                  onReload: { Task { await load() } },
                                                  onStart: { openingTopic = true })
            } else {
                content.cyPageTitle("bundle.receipt.title")
            }
        }
            .task(id: reloadKey) { await load() }
            .navigationDestination(isPresented: $openingTopic) {
                SessionTopicDetailView(id: topicID, session: session)
            }
    }

    /// A new account or session epoch re-reads, as MP `onShow` does after an identity change.
    private var reloadKey: String {
        guard let context = session.currentRuntimeDependencyContext else { return "signedOut" }
        return "\(context.session.accountID)|\(context.session.epoch)|\(topicID)"
    }

    /// Native r2: the same phase, drawn by `NativeFreeExploreBundleDetailView`.
    private var nativeState: NativeFreeExploreBundleState {
        switch phase {
        case .loading: return .loading
        case .signedOut: return .signedOut
        case .failed(let ledgerOff, let message): return .failed(ledgerOff: ledgerOff, message: message)
        case .ready(let catalog): return .ready(catalog)
        }
    }

    @ViewBuilder private var content: some View {
        switch phase {
        case .loading:
            catalogPage(serverMessage: nil, catalog: nil, loading: true, failed: false)
                .accessibilityIdentifier("freeBundle.topicCatalog.loading")
        case .signedOut:
            // Live `cy-access-gate kind="login"` covers the page: 登录后查看, CTA 登录.
            CYStateLayout(kind: .generic,
                          title: Text(verbatim: locale.pick("登录后查看", "Sign in to view")),
                          primary: (title: "mp.common.signIn", action: onSignIn),
                          primaryIdentifier: "freeBundle.topicCatalog.signIn")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .failed(_, let message):
            catalogPage(serverMessage: message, catalog: nil, loading: false, failed: true)
                .accessibilityIdentifier("freeBundle.topicCatalog.failed")
        case .ready(let catalog):
            catalogPage(serverMessage: nil, catalog: catalog, loading: false, failed: false)
                .accessibilityIdentifier("freeBundle.topicCatalog")
        }
    }

    /// Live order under the page title: inline error, then 刷新, then the catalog block. No order, reserve, or purchase blocks.
    private func catalogPage(serverMessage: String?, catalog: FreeExploreLaunchCatalog?, loading: Bool, failed: Bool) -> some View {
        List {
            Section {
                if failed {
                    if let serverMessage, !serverMessage.isEmpty {
                        CYInlineError(verbatim: serverMessage)
                    } else {
                        CYInlineError("freeBundle.catalog.loadFailed")
                    }
                }
                reloadButton(loading: loading)
                if let catalog {
                    Text(verbatim: topicTitle(catalog))
                        .cyText(.cardTitle)
                        .foregroundStyle(CYColor.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    if !catalog.saleEnabled {
                        Text("freeBundle.catalog.notOnSale")
                            .cyText(.meta)
                            .foregroundStyle(CYColor.textSecondary)
                            .accessibilityIdentifier("freeBundle.catalog.notOnSale")
                    }
                    ForEach(Array(catalog.items.enumerated()), id: \.offset) { _, item in
                        VStack(alignment: .leading, spacing: CYSpacing.xs) {
                            Text(verbatim: chapterLine(item))
                                .cyText(.cardTitle)
                                .foregroundStyle(CYColor.textPrimary)
                                .accessibilityAddTraits(.isHeader)
                            ForEach(Array(item.stores.enumerated()), id: \.offset) { _, store in
                                Text(verbatim: storeLine(store))
                                    .cyText(.meta)
                                    .foregroundStyle(CYColor.textSecondary)
                            }
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
    }

    /// Live `cy-btn` 刷新. While `loading` the label is 处理中 and the tap is ignored, matching `reload` returning early.
    private func reloadButton(loading: Bool) -> some View {
        Button {
            Task { await load() }
        } label: {
            Text(verbatim: loading
                 ? locale.pick("处理中", "Processing")
                 : appLocalized("刷新", locale: locale))
        }
        .buttonStyle(.cy(.secondary, .l, fullWidth: false))
        .disabled(loading)
        .accessibilityIdentifier("freeBundle.topicCatalog.reload")
    }

    /// Live `catalog.topicName || '自由探索'`.
    private func topicTitle(_ catalog: FreeExploreLaunchCatalog) -> String {
        if let name = catalog.topicName, !name.isEmpty { return name }
        return locale.pick("自由探索", "Free exploration")
    }

    /// Live `{{name || '章节'}} · 每人{{unitsText}}`. `unitsText` is `N次` or `次数待确认`, and 每人 is always in front.
    private func chapterLine(_ item: FreeExploreLaunchCatalog.Item) -> String {
        let name = item.name.flatMap { $0.isEmpty ? nil : $0 }
            ?? appLocalized("freeBundle.catalog.chapterFallback", locale: locale)
        let units: String
        if item.unitsPerHolder > 0 {
            units = appLocalized("freeBundle.catalog.unitsPerHolder \(item.unitsPerHolder)", locale: locale)
        } else {
            units = locale.pick("每人次数待确认", "Uses per person to be confirmed")
        }
        return name + " · " + units
    }

    /// Live `{{merchantName || '商家'}} · 可用 / 暂不可用`.
    private func storeLine(_ store: FreeExploreLaunchCatalog.Item.Store) -> String {
        let raw = store.merchantName ?? ""
        let name = raw.isEmpty ? locale.pick("商家", "Merchant") : raw
        let availability = appLocalized(
            store.available ? "freeBundle.catalog.storeAvailable" : "freeBundle.catalog.storeUnavailable",
            locale: locale)
        return name + " · " + availability
    }

    private func load() async {
        guard let context = session.currentRuntimeDependencyContext else { phase = .signedOut; return }
        guard let topic = try? FreeExploreLaunchID(Int64(topicID)),
              let launch = try? FreeExploreLaunchSession(baseURL: context.baseURL, accountID: Int64(context.session.accountID),
                                                          market: context.market.rawValue, namespace: context.session.namespace,
                                                          role: context.role, epoch: context.session.epoch, token: context.session.token)
        else { phase = .failed(ledgerOff: false, message: nil); return }
        phase = .loading
        let owner = session
        let service = FreeExploreLaunchService(session: launch, transport: session.runtimeHTTPTransport,
            currentSession: { [weak owner] in
                guard let now = owner?.currentRuntimeDependencyContext, now.session.epoch == context.session.epoch,
                      now.session.accountID == context.session.accountID else { return nil }
                return launch
            })
        do {
            let catalog = try await service.catalog(topicID: topic)
            guard !Task.isCancelled else { return }
            phase = .ready(catalog)
        } catch FreeExploreLaunchFailure.response(_, _, _, let message) {
            guard !Task.isCancelled else { return }
            // `loadEntry` never sets `featureOff`. Hiding 刷新 is only the order `reload` path (`BUNDLE_LEDGER_OFF`).
            phase = .failed(ledgerOff: false, message: message)
        } catch {
            guard !Task.isCancelled else { return }
            phase = session.currentRuntimeDependencyContext == nil ? .signedOut : .failed(ledgerOff: false, message: nil)
        }
    }
}
