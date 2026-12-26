import SwiftUI

/// What `FreeExploreTopicCatalogScreen` has read so far (`GET /api/free-explore/bundle/catalog?topicId=`).
/// The screen still owns the read; this file only draws it.
enum NativeFreeExploreBundleState: Equatable {
    case loading
    case signedOut
    case failed(ledgerOff: Bool, message: String?)
    case ready(FreeExploreLaunchCatalog)
}

/// Native r2 catalog for `subpackageMember/free-explore` when `catalog` is set
/// (live `free-explore/index.wxml`). The navigation title is always 自由探索权益.
/// The body is the topic name, a 暂未开售 note when sale is off, one card per chapter
/// (`名称 · 每人N次` or `名称 · 每人次数待确认`), and one store line
/// (`商家名 · 可用` or `商家名 · 暂不可用`). 刷新 reloads. Read only.
@MainActor struct NativeFreeExploreBundleDetailView: View {
    let state: NativeFreeExploreBundleState
    /// The host may still pass a price. The live catalog page does not draw one.
    var priceText: String? = nil
    /// The host may still pass a cover. The live catalog page does not draw one.
    var topicCover: String? = nil
    let onSignIn: () -> Void
    let onReload: () -> Void
    /// Kept so the host still compiles. The live catalog page has no start button and does not call this.
    let onStart: () -> Void
    @Environment(\.locale) private var locale

    var body: some View {
        content
            .navigationTitle(Text("bundle.receipt.title"))
            .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder private var content: some View {
        switch state {
        case .loading:
            // mp-journey r3 (k60-states row 254, P42): the page skeleton with the loading words.
            CYSkeleton(variant: .detail, label: "cy.state.loading")
                .padding(.horizontal)
                .frame(maxHeight: .infinity, alignment: .top)
                .accessibilityIdentifier("freeBundle.topicCatalog.loading")
        case .signedOut:
            ContentUnavailableView {
                Label("freeBundle.catalog.signIn", systemImage: "person.crop.circle")
            } actions: { CYStateActions {
                Button("mp.common.signIn", action: onSignIn)
                    .buttonStyle(.cy(.primary, .l, fullWidth: false))
                    .accessibilityIdentifier("freeBundle.topicCatalog.signIn")
            } }
        case .failed(let ledgerOff, let message):
            ContentUnavailableView {
                if let message = FreeExploreServerReason.text(message, locale: locale) {
                    Label { Text(verbatim: message) } icon: { Image(systemName: "exclamationmark.triangle") }
                } else {
                    Label("freeBundle.catalog.loadFailed", systemImage: "exclamationmark.triangle")
                }
            } actions: { CYStateActions {
                // R11 F-7: 刷新 is hidden when the server says BUNDLE_LEDGER_OFF.
                if !ledgerOff {
                    Button("刷新", action: onReload)
                        .buttonStyle(.cy(.secondary, .l, fullWidth: false))
                        .accessibilityIdentifier("freeBundle.topicCatalog.reload")
                }
            } }
            .accessibilityIdentifier("freeBundle.topicCatalog.failed")
        case .ready(let catalog):
            catalogList(catalog)
                .refreshable { onReload() }
                .accessibilityIdentifier("freeBundle.topicCatalog")
        }
    }

    /// Live order: 刷新, then the topic name, the sale note, then one card per chapter.
    private func catalogList(_ catalog: FreeExploreLaunchCatalog) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYSpacing.md) {
                Button("刷新", action: onReload)
                    .buttonStyle(.cy(.secondary, .l, fullWidth: false))
                    .accessibilityIdentifier("freeBundle.topicCatalog.reload")
                if let name = catalog.topicName, !name.isEmpty {
                    Text(verbatim: name)
                        .cyText(.cardTitle)
                        .foregroundStyle(CYColor.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                }
                if !catalog.saleEnabled {
                    Text("freeBundle.catalog.notOnSale")
                        .cyText(.meta)
                        .foregroundStyle(CYColor.textSecondary)
                        .accessibilityIdentifier("freeBundle.catalog.notOnSale")
                }
                if catalog.items.isEmpty {
                    CYEmptyState(systemImage: "ticket", "club.story.noChapters", messageIdentifier: "freeBundle.topicCatalog.empty")
                }
                ForEach(Array(catalog.items.enumerated()), id: \.offset) { _, item in
                    CYCard {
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
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CYSpacing.pageHorizontal)
            .padding(.vertical, CYSpacing.sm)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CYColor.bgPage)
    }

    /// Live `{{name}} · 每人{{unitsText}}`. Empty name falls back to 章节.
    /// `unitsPerHolder` already reads 每人N次. `unitsUnknown` is only 次数待确认, so 每人 is prefixed.
    private func chapterLine(_ item: FreeExploreLaunchCatalog.Item) -> String {
        let name = item.name.flatMap { $0.isEmpty ? nil : $0 }
            ?? appLocalized("freeBundle.catalog.chapterFallback", locale: locale)
        let units: String
        if item.unitsPerHolder > 0 {
            units = appLocalized("freeBundle.catalog.unitsPerHolder \(item.unitsPerHolder)", locale: locale)
        } else {
            units = appLocalized("freeBundle.catalog.unitsUnknownPerPerson", locale: locale)
        }
        return name + " · " + units
    }

    /// Live `{{merchantName}} · 可用` / `{{merchantName}} · 暂不可用`. A missing name reads 商家.
    private func storeLine(_ store: FreeExploreLaunchCatalog.Item.Store) -> String {
        let name = store.merchantName.flatMap { $0.isEmpty ? nil : $0 } ?? appLocalized("account.role.merchant", locale: locale)
        let availability = appLocalized(
            store.available
                ? "nativeR2.freeExplore.bundle.store.available"
                : "freeBundle.catalog.storeUnavailable",
            locale: locale)
        return name + " · " + availability
    }
}
