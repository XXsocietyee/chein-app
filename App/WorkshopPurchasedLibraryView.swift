import SwiftUI

struct WorkshopPurchasedAccountLink: View {
    let browser: WorkshopPurchasedBrowser?
    let makeProfessional: WorkshopPaidProfessionalControllerFactory
    let makeText: WorkshopPaidInstalledTextControllerFactory
    let makeInstall: WorkshopPaidInstallControllerFactory
    let makeUpgrade: WorkshopPurchasedUpgradeFactory
    init(browser: WorkshopPurchasedBrowser?, makeInstall: @escaping WorkshopPaidInstallControllerFactory = { _ in nil }, makeText: @escaping WorkshopPaidInstalledTextControllerFactory = { _ in nil }, makeProfessional: @escaping WorkshopPaidProfessionalControllerFactory = { _ in nil }, makeUpgrade: @escaping WorkshopPurchasedUpgradeFactory = { nil }) { self.browser = browser; self.makeInstall = makeInstall; self.makeText = makeText; self.makeProfessional = makeProfessional; self.makeUpgrade = makeUpgrade }
    var body: some View {
        NavigationLink {
            if let browser { WorkshopPurchasedLibraryView(browser: browser, makeInstall: makeInstall, makeText: makeText, makeProfessional: makeProfessional, makeUpgrade: makeUpgrade).id(browser.identity) }
            else { PurchasedUnavailableView().modifier(PurchasedTitle("title")) }
        } label: { Label { purchasedText("title") } icon: { Image(systemName: "checkmark.seal") } }
            .accessibilityIdentifier("account.workshopPurchased")
    }
}
@MainActor struct WorkshopPurchasedLibraryView: View {
    @State private var routeVisibility = WorkshopVisibleRouteReturn()
    @EnvironmentObject private var session: AppSession
    @Environment(\.locale) private var locale
    let browser: WorkshopPurchasedBrowser
    @State private var navigation: WorkshopPurchasedNavigationState
    let makeProfessional: WorkshopPaidProfessionalControllerFactory
    let makeText: WorkshopPaidInstalledTextControllerFactory
    let makeInstall: WorkshopPaidInstallControllerFactory
    let makeUpgrade: WorkshopPurchasedUpgradeFactory
    init(browser: WorkshopPurchasedBrowser, navigation: WorkshopPurchasedNavigationState? = nil, makeInstall: @escaping WorkshopPaidInstallControllerFactory = { _ in nil }, makeText: @escaping WorkshopPaidInstalledTextControllerFactory = { _ in nil }, makeProfessional: @escaping WorkshopPaidProfessionalControllerFactory = { _ in nil }, makeUpgrade: @escaping WorkshopPurchasedUpgradeFactory = { nil }) {
        self.browser = browser; self.makeInstall = makeInstall; self.makeText = makeText; self.makeProfessional = makeProfessional; self.makeUpgrade = makeUpgrade;         _navigation = State(initialValue: navigation ?? WorkshopPurchasedNavigationState(browser: browser))
    }
    /// Owner 2026-12-01 (v1 without IAP): owned purchases stay readable; this follows an installed host, not payment.
    private var paymentsOpen: Bool { ReviewedAreaSwitch.ownedPurchaseReads(apiHost: session.regionalConfiguration?.apiConfiguration?.baseURL.host) }
    private var closedCopy: String {
        locale.language.languageCode?.identifier == "zh"
            ? "已购记录暂时无法刷新，请稍后再来看看。" : "Purchased records can’t be refreshed right now. Check back later."
    }
    var body: some View {
        @Bindable var navigation = navigation
        let displayed = navigation.listAppearance
        let rendered = displayed.permit
        List {
            switch browser.phase {
            case .idle, .loading: CYSkeleton(variant: .row, labelText: purchasedText("loading")).accessibilityIdentifier("workshopPurchased.loading").listRowBackground(Color.clear)
            case .notEnabled: PurchasedUnavailableView()
            case .empty: ContentUnavailableView { Label { purchasedText("empty") } icon: { Image(systemName: "bag") } }.listRowBackground(Color.clear)
            case .failed:
                ContentUnavailableView {
                    Label { purchasedText("failed") } icon: { Image(systemName: "exclamationmark.triangle") }
                } actions: { CYStateActions {
                    Button { if paymentsOpen { navigation.scheduleList(rendered) } } label: { purchasedText("retry") }
                        .buttonStyle(.cy(.secondary, fullWidth: false))
                        .accessibilityIdentifier("workshopPurchased.retry")
                } }
                .listRowBackground(Color.clear)
            case .invalidated:
                ContentUnavailableView { Label { purchasedText("sessionChanged") } icon: { Image(systemName: "person.crop.circle.badge.exclamationmark") } }
                    .listRowBackground(Color.clear)
            case .ready:
                if browser.issue == .unavailable { purchasedText("failed") }
                ForEach(browser.rows) { item in
                    Button { navigation.select(licenseId: item.id, presentation: rendered) } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(verbatim: item.moduleId).font(.headline).foregroundStyle(.primary)
                            Text(verbatim: item.purchasedVersionId).font(.subheadline).foregroundStyle(.secondary)
                            purchasedText("status." + item.status.rawValue).foregroundStyle(.primary)
                            purchasedText("perpetual").font(.footnote).foregroundStyle(.secondary)
                        }
                    }.accessibilityIdentifier("workshopPurchased.row." + item.id)
                }
                if let cursor = browser.nextCursor {
                    Button { if paymentsOpen { navigation.scheduleList(rendered, before: cursor) } } label: { purchasedText(browser.issue == .unavailable ? "retry" : "next") }
                }
            }
            if !paymentsOpen { Section { Label(closedCopy, systemImage: "info.circle").foregroundStyle(.secondary) } }
            if let checkedAt = browser.checkedAt { Section { Text(verbatim: checkedAt) } header: { purchasedText("checkedAt") } }
        }
        .modifier(PurchasedTitle("title"))
        .privacySensitive()
        .onAppear { routeVisibility.appear(); if paymentsOpen { navigation.scheduleList(navigation.listViewAppeared(displayed)) } }
        .onDisappear { routeVisibility.disappear(); navigation.listViewDisappeared(displayed) }
        .onChange(of: navigation.selection == nil) { wasEligible, isEligible in
            routeVisibility.returned(wasEligible: wasEligible, isEligible: isEligible) {
                guard navigation.selection == nil, displayed.permit == nil else { return }
                if paymentsOpen { navigation.scheduleList(navigation.listViewAppeared(displayed)) }
            }
        }
        .refreshable { if paymentsOpen, let action = navigation.offerList(rendered) { await action() } }
        .toolbar { ToolbarItem(placement: .topBarTrailing) {
            Button { if paymentsOpen { navigation.scheduleList(rendered) } } label: { Label { purchasedText("refresh") } icon: { Image(systemName: "arrow.clockwise") } }
                .disabled(browser.phase == .loading || browser.phase == .invalidated)
        } }
        .navigationDestination(item: $navigation.selection) { selection in
            WorkshopPurchasedDetailView(browser: browser, licenseId: selection.id, navigation: navigation, makeInstall: makeInstall, makeText: makeText, makeProfessional: makeProfessional, makeUpgrade: makeUpgrade).id(selection.id)
        }
    }
}
@MainActor struct WorkshopPurchasedDetailView: View {
    let browser: WorkshopPurchasedBrowser
    let licenseId: String
    let navigation: WorkshopPurchasedNavigationState
    let makeProfessional: WorkshopPaidProfessionalControllerFactory
    let makeText: WorkshopPaidInstalledTextControllerFactory
    let makeInstall: WorkshopPaidInstallControllerFactory
    let makeUpgrade: WorkshopPurchasedUpgradeFactory
    @EnvironmentObject private var session: AppSession
    init(browser: WorkshopPurchasedBrowser, licenseId: String, navigation: WorkshopPurchasedNavigationState, makeInstall: @escaping WorkshopPaidInstallControllerFactory = { _ in nil }, makeText: @escaping WorkshopPaidInstalledTextControllerFactory = { _ in nil }, makeProfessional: @escaping WorkshopPaidProfessionalControllerFactory = { _ in nil }, makeUpgrade: @escaping WorkshopPurchasedUpgradeFactory = { nil }) {
        self.browser = browser; self.licenseId = licenseId; self.navigation = navigation; self.makeInstall = makeInstall; self.makeText = makeText; self.makeProfessional = makeProfessional;         self.makeUpgrade = makeUpgrade
    }
    /// Owner 2026-12-01 (v1 without IAP): owned purchases stay readable; this follows an installed host, not payment.
    private var paymentsOpen: Bool { ReviewedAreaSwitch.ownedPurchaseReads(apiHost: session.regionalConfiguration?.apiConfiguration?.baseURL.host) }
    var body: some View {
        let displayed = navigation.detailAppearance
        let rendered = displayed.permit
        Form {
            if browser.detailLoading { CYSkeleton(variant: .detail, labelText: purchasedText("loading")).accessibilityIdentifier("workshopPurchased.detailLoading").listRowBackground(Color.clear) }
            else if let detail = browser.detail, detail.item.id == licenseId {
                let item = detail.item
                Section {
                    PurchasedFact("license", item.licenseId); PurchasedFact("module", item.moduleId)
                    PurchasedFact("version", item.purchasedVersionId)
                    purchasedText("status." + item.status.rawValue).accessibilityIdentifier("workshopPurchased.status")
                    PurchasedFact("acquiredAt", item.acquiredAt); PurchasedFact("checkedAt", detail.checkedAt)
                    purchasedText("perpetual").font(.headline)
                    purchasedText("durationScope").fixedSize(horizontal: false, vertical: true)
                } header: { purchasedText("record") }
                Section {
                    PurchasedFact("termsVersion", item.termsVersion)
                    PurchasedPolicy("commercialUse", item.commercialUse.rawValue)
                    PurchasedPolicy("adaptation", item.adaptation.rawValue)
                    PurchasedPolicy("translation", item.translation.rawValue)
                    purchasedText("exactVersion"); purchasedText("redistributionProhibited")
                    ForEach(item.allowedRegions, id: \.self) { Text(verbatim: $0) }
                    PurchasedLimit("themeLimit", item.themeLimit); PurchasedLimit("merchantLimit", item.merchantLimit); PurchasedLimit("runLimit", item.runLimit)
                } header: { purchasedText("frozenTerms") }
                Section {
                    purchasedText("purchaseUnavailable").fixedSize(horizontal: false, vertical: true)
                } header: { purchasedText("currentBoundary") }
                WorkshopPaidInstallEntry(item: item, makeController: makeInstall, makeProfessional: makeProfessional, makeText: makeText)
                if let handlers = makeUpgrade() { WorkshopPurchasedUpgradeEntry(item: item, handlers: handlers) }
            } else if let issue = browser.detailIssue {
                ContentUnavailableView {
                    Label { purchasedText(issue == .staleSession ? "sessionChanged" : issue == .notFound ? "notFound" : "failed") } icon: { Image(systemName: issue == .staleSession ? "person.crop.circle.badge.exclamationmark" : "exclamationmark.triangle") }
                } actions: { CYStateActions {
                    if issue != .staleSession {
                        Button { if paymentsOpen { navigation.scheduleDetail(rendered, licenseId: licenseId) } } label: { purchasedText("retry") }
                            .buttonStyle(.cy(.secondary, fullWidth: false))
                            .accessibilityIdentifier("workshopPurchased.detailRetry")
                    }
                } }
                .listRowBackground(Color.clear)
            }
        }
        .scrollContentBackground(.hidden)
        .cyLiquidCanvas()
        .modifier(PurchasedTitle("detail"))
        .toolbar {
            if let detail = browser.detail, detail.item.id == licenseId {
                ToolbarItem(placement: .topBarTrailing) {
                    UGCSafetyMenuButton(
                        presentation: UGCReportPresentationTarget(
                            target: .mod(modID: max(1, Int(detail.item.moduleId) ?? 1)),
                            subjectTitle: detail.item.moduleId
                        )
                    )
                    .accessibilityIdentifier("workshopPurchased.safetyMenu")
                }
            }
        }
        .privacySensitive()
        .onAppear { if paymentsOpen { navigation.scheduleDetail(navigation.detailViewAppeared(displayed, licenseId: licenseId), licenseId: licenseId) } }
        .onDisappear { navigation.detailViewDisappeared(displayed) }
        .refreshable { if paymentsOpen, let action = navigation.offerDetail(rendered, licenseId: licenseId) { await action() } }
    }
}
private struct PurchasedFact: View {
    let key: String, value: String
    @Environment(\.locale) private var locale
    init(_ key: String, _ value: String) { self.key = key; self.value = value }
    var body: some View {
        // Vertical, full-width fact: long verbatim values wrap instead of being squeezed beside the label.
        VStack(alignment: .leading, spacing: RevolutContentStyle.spacing) {
            Text(verbatim: purchasedLabel(key, locale: locale))
                .font(RevolutContentStyle.quiet).foregroundStyle(RevolutContentStyle.secondary)
            Text(verbatim: value)
                .font(RevolutContentStyle.row).foregroundStyle(RevolutContentStyle.primary)
                .fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, RevolutContentStyle.spacing)
        .accessibilityElement(children: .combine)
    }
}
private struct PurchasedPolicy: View {
    let key: String, policy: String
    @Environment(\.locale) private var locale
    init(_ key: String, _ policy: String) { self.key = key; self.policy = policy }
    var body: some View {
        // Vertical, full-width fact: long verbatim values wrap instead of being squeezed beside the label.
        VStack(alignment: .leading, spacing: RevolutContentStyle.spacing) {
            Text(verbatim: purchasedLabel(key, locale: locale))
                .font(RevolutContentStyle.quiet).foregroundStyle(RevolutContentStyle.secondary)
            Text(verbatim: purchasedLabel("policy." + policy, locale: locale))
                .font(RevolutContentStyle.row).foregroundStyle(RevolutContentStyle.primary)
                .fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, RevolutContentStyle.spacing)
        .accessibilityElement(children: .combine)
    }
}
private struct PurchasedLimit: View {
    let key: String, value: WorkshopPurchasedItem.Limit
    @Environment(\.locale) private var locale
    init(_ key: String, _ value: WorkshopPurchasedItem.Limit) { self.key = key; self.value = value }
    var body: some View {
        // Vertical, full-width fact: long verbatim values wrap instead of being squeezed beside the label.
        VStack(alignment: .leading, spacing: RevolutContentStyle.spacing) {
            Text(verbatim: purchasedLabel(key, locale: locale))
                .font(RevolutContentStyle.quiet).foregroundStyle(RevolutContentStyle.secondary)
            Text(verbatim: value.unlimited ? purchasedLabel("explicitUnlimited", locale: locale) : String(value.maximum))
                .font(RevolutContentStyle.row).foregroundStyle(RevolutContentStyle.primary)
                .fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, RevolutContentStyle.spacing)
        .accessibilityElement(children: .combine)
    }
}
private struct PurchasedUnavailableView: View {
    var body: some View {
        ContentUnavailableView {
            Label { purchasedText("unavailable") } icon: { Image(systemName: "icloud.slash") }
        } description: { purchasedText("unavailableDetail") } actions: {
            WorkshopUnavailableBackAction(identifier: "workshopPurchased.unavailable.back")
        }
        .accessibilityIdentifier("workshopPurchased.unavailable")
    }
}
private struct PurchasedTitle: ViewModifier {
    let key: String
    @Environment(\.locale) private var locale
    init(_ key: String) { self.key = key }
    func body(content: Content) -> some View { content.navigationTitle(String(localized: LocalizedStringResource(String.LocalizationValue(stringLiteral: "workshopPurchased." + key), table: "WorkshopPurchased", locale: locale))).navigationBarTitleDisplayMode(.inline) }
}
private func purchasedLabel(_ key: String, locale: Locale) -> String {
    String(localized: LocalizedStringResource(String.LocalizationValue(stringLiteral: "workshopPurchased." + key), table: "WorkshopPurchased", locale: locale))
}
private func purchasedText(_ key: String) -> Text { Text(LocalizedStringKey("workshopPurchased." + key), tableName: "WorkshopPurchased") }
