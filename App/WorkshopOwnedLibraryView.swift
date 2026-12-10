import SwiftUI

/// A retained navigation parent may stay appeared across a quick push and Back.
/// Route return supplements a real appearance; it never manufactures visibility.
@MainActor struct WorkshopVisibleRouteReturn {
    private(set) var isVisible = false
    mutating func appear() { isVisible = true }
    mutating func disappear() { isVisible = false }
    func returned(wasEligible: Bool, isEligible: Bool, resume: () -> Void) {
        guard isVisible, !wasEligible, isEligible else { return }
        resume()
    }
}

struct WorkshopOwnedAccountLink: View {
    let browser: WorkshopOwnedBrowser?
    var body: some View {
        NavigationLink { WorkshopOwnedDestination(browser: browser) } label: {
            Label { workshopText("title") } icon: { Image(systemName: "square.stack.3d.up") }
        }.accessibilityIdentifier("account.workshopOwned")
    }
}
struct WorkshopOwnedDestination: View {
    let browser: WorkshopOwnedBrowser?
    var body: some View {
        Group {
            if let browser { WorkshopOwnedLibraryView(browser: browser).id(browser.identity) }
            else { WorkshopOwnedUnavailableView() }
        }.modifier(WorkshopOwnedNavigationTitle(key: "title"))
    }
}
private struct WorkshopOwnedUnavailableView: View {
    var body: some View {
        ContentUnavailableView {
            Label { workshopText("unavailable.title") } icon: { Image(systemName: "icloud.slash") }
        } description: { workshopText("unavailable.detail") } actions: {
            WorkshopUnavailableBackAction(identifier: "workshopOwned.unavailable.back")
        }
        .accessibilityIdentifier("workshopOwned.unavailable")
    }
}
/// k60-states rows 160–162 (F11): a workshop page whose service isn't set up keeps one way out. When the page was
/// pushed or presented it offers 返回 / Back (`action.back`); a root shows the sentence alone.
struct WorkshopUnavailableBackAction: View {
    let identifier: String
    @Environment(\.dismiss) private var dismiss
    @Environment(\.isPresented) private var isPresented
    var body: some View {
        if isPresented {
            CYStateActionButton(style: .primary, action: { dismiss() }) { Text("action.back") }
                .accessibilityIdentifier(identifier)
        }
    }
}
@MainActor struct WorkshopOwnedLibraryView: View {
    @State private var routeVisibility = WorkshopVisibleRouteReturn()
    let browser: WorkshopOwnedBrowser
    @State private var navigation: WorkshopOwnedNavigationState
    init(browser: WorkshopOwnedBrowser, navigation: WorkshopOwnedNavigationState? = nil) {
        self.browser = browser; _navigation = State(initialValue: navigation ?? WorkshopOwnedNavigationState(browser: browser))
    }
    var body: some View {
        @Bindable var navigation = navigation
        let displayed = navigation.listAppearance
        let presentation = displayed.permit
        List {
            WorkshopOwnedScopeSection()
            switch browser.phase {
            case .idle, .loading:
                CYSkeleton(variant: .row, labelText: workshopText("loading")).accessibilityIdentifier("workshopOwned.loading").listRowBackground(Color.clear)
            case .notEnabled: WorkshopOwnedUnavailableView()
            case .empty:
                ContentUnavailableView {
                    Label { workshopText("empty") } icon: { Image(systemName: "square.stack.3d.up") }
                }.accessibilityIdentifier("workshopOwned.empty").listRowBackground(Color.clear)
            case .failed, .invalidated:
                WorkshopOwnedFailureView(issue: browser.issue, retryIdentifier: "workshopOwned.retry",
                                         retry: browser.phase == .invalidated ? nil : { navigation.scheduleList(presentation) })
            case .ready:
                if browser.hasMore { workshopText("hasMore").font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
                ForEach(browser.rows) { item in
                    Button { navigation.select(claimId: item.id, presentation: presentation) } label: {
                        VStack(alignment: .leading) {
                            workshopText("freeClaim").font(.headline)
                            Text(verbatim: item.claimId).font(.footnote).foregroundStyle(.secondary)
                            workshopText("status." + item.status.rawValue).font(.subheadline).foregroundStyle(.secondary)
                        }.frame(maxWidth: .infinity, alignment: .leading)
                    }.foregroundStyle(.primary).accessibilityIdentifier("workshopOwned.row.\(item.id)")
                }
            }
            if let time = browser.checkedAt {
                Section { Text(verbatim: time) } header: { workshopText("checkedAt") }
            }
        }
        .modifier(WorkshopOwnedNavigationTitle(key: "title"))
        // A permit box is not a view identity: retiring it must not remount the list.
        .onAppear { routeVisibility.appear(); navigation.scheduleList(navigation.listViewAppeared(displayed)) }
        .onDisappear { routeVisibility.disappear(); navigation.listViewDisappeared(displayed) }
        .onChange(of: navigation.selection == nil) { wasEligible, isEligible in
            routeVisibility.returned(wasEligible: wasEligible, isEligible: isEligible) {
                guard navigation.selection == nil, displayed.permit == nil else { return }
                navigation.scheduleList(navigation.listViewAppeared(displayed))
            }
        }
        .refreshable { [permit = presentation] in if let action = navigation.offerList(permit) { await action() } }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { navigation.scheduleList(presentation) } label: {
                    Label { workshopText("refresh") } icon: { Image(systemName: "arrow.clockwise") }
                }.disabled(browser.phase == .loading || browser.phase == .invalidated)
                    .accessibilityIdentifier("workshopOwned.refresh")
            }
        }
        .navigationDestination(item: navigation.selectionBinding) { selection in
            if navigation.selection?.routeID == selection.routeID {
                WorkshopOwnedDetailView(browser: browser, claimId: selection.id, navigation: navigation,
                    routeID: selection.routeID, visitID: navigation.detailVisitID, appearance: navigation.detailAppearance)
                    .id(navigation.detailVisitID)
            }
        }
    }
}
@MainActor struct WorkshopOwnedDetailView: View {
    @State private var routeVisibility = WorkshopVisibleRouteReturn()
    let navigation: WorkshopOwnedNavigationState
    let browser: WorkshopOwnedBrowser
    let claimId: String
    let routeID: UUID
    let visitID: UUID
    @State private var mount: WorkshopOwnedMountedAppearance
    init(browser: WorkshopOwnedBrowser, claimId: String, navigation: WorkshopOwnedNavigationState,
         routeID: UUID, visitID: UUID, appearance: WorkshopOwnedViewAppearance) {
        self.browser = browser; self.claimId = claimId; self.navigation = navigation
        self.routeID = routeID; self.visitID = visitID
        _mount = State(initialValue: WorkshopOwnedMountedAppearance(appearance: appearance))
    }
    var body: some View {
        @Bindable var navigation = navigation
        // A redraw captures the same cycle; only real hide/appear can adopt the next box.
        let callbacks = mount.callbacks()
        let displayed = mount.cycle.appearance
        let presentation = displayed.permit
        Form {
          if navigation.isCurrentDetailVisit(routeID: routeID, visitID: visitID) {
            WorkshopOwnedScopeSection()
            if browser.detailLoading {
                CYSkeleton(variant: .detail, labelText: workshopText("loading")).accessibilityIdentifier("workshopOwned.detailLoading").listRowBackground(Color.clear)
            } else if let response = browser.detail {
                if response.metadata.availability == .notEnabled { WorkshopOwnedUnavailableView() }
                else if let item = response.item, item.claimId == claimId {
                    Section {
                        WorkshopOwnedValueRow(key: "claimId", value: item.claimId)
                        WorkshopLibraryState(label: workshopText("status." + item.status.rawValue), raw: item.status.rawValue).accessibilityIdentifier("workshopOwned.status")
                        WorkshopOwnedValueRow(key: "acquiredAt", value: item.acquiredAt)
                        WorkshopOwnedValueRow(key: "validUntil", value: item.validUntil)
                        WorkshopOwnedValueRow(key: "checkedAt", value: response.metadata.checkedAt)
                    } header: { workshopText("metadata") }
                    Section {
                        WorkshopLibraryNotice(text: workshopText("publication." + item.publicationStatus.rawValue), systemImage: "square.and.arrow.up")
                    } header: { workshopText("publication") }
                    if browser.packageBrowser != nil {
                        Section {
                            Button { navigation.openPackage(presentation: presentation) } label: { Text("workshopOwned.package.open", tableName: "WorkshopOwned") }
                                .accessibilityIdentifier("workshopOwned.package.open")
                        }
                    }
                    Section { WorkshopLibraryNotice(text: workshopText("contentUnavailable"), systemImage: "lock") }
                }
            } else if let issue = browser.detailIssue {
                WorkshopOwnedFailureView(issue: issue, retryIdentifier: "workshopOwned.detailRetry",
                                         retry: { navigation.scheduleDetail(presentation, claimId: claimId) })
            }
        }
        }
        .scrollContentBackground(.hidden)
        .cyLiquidCanvas()
        .modifier(WorkshopOwnedNavigationTitle(key: "detail"))
        .privacySensitive()
        // Only a real navigation visit changes identity; manual permit retirement does not.
        .onAppear {
            guard navigation.isCurrentDetailVisit(routeID: routeID, visitID: visitID) else { return }
            guard let appearing = callbacks.appear(current: navigation.detailAppearance) else { return }
            routeVisibility.appear(); navigation.scheduleDetail(navigation.detailViewAppeared(appearing.appearance, claimId: claimId), claimId: claimId)
        }
        .onDisappear {
            guard let departing = callbacks.disappear() else { return }
            routeVisibility.disappear()
            navigation.detailViewDisappeared(departing.appearance)
        }
        .onChange(of: navigation.selection?.id == claimId && !navigation.showsPackage) { wasEligible, isEligible in
            routeVisibility.returned(wasEligible: wasEligible, isEligible: isEligible) {
                guard navigation.isCurrentDetailVisit(routeID: routeID, visitID: visitID),
                      navigation.selection?.id == claimId && !navigation.showsPackage, displayed.permit == nil else { return }
                navigation.scheduleDetail(navigation.detailViewAppeared(displayed, claimId: claimId), claimId: claimId)
            }
        }
        .refreshable { [permit = presentation] in if let action = navigation.offerDetail(permit, claimId: claimId) { await action() } }
        .navigationDestination(item: navigation.packageBinding(detailRouteID: routeID, visitID: visitID)) { route in
            if navigation.isCurrentPackageVisit(route), let packageBrowser = browser.packageBrowser {
                WorkshopOwnedPackageView(browser: packageBrowser, claimId: route.claimId, navigation: navigation,
                    route: route, appearance: navigation.packageAppearance).id(route.id)
            }
        }
    }
}
/// Placeholder notices are hidden by the UI rules; the slot stays so both list states keep their layout.
private struct WorkshopOwnedScopeSection: View {
    var body: some View { EmptyView() }
}
private struct WorkshopOwnedValueRow: View {
    let key: String
    let value: String
    @Environment(\.locale) private var locale
    var body: some View {
        // Vertical, full-width fact: long verbatim values wrap instead of being squeezed beside the label.
        VStack(alignment: .leading, spacing: RevolutContentStyle.spacing) {
            Text(verbatim: workshopLabel(key, locale: locale))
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
private struct WorkshopOwnedFailureView: View {
    let issue: WorkshopOwnedIssue?
    var retryIdentifier = "workshopOwned.retry"
    var retry: (() -> Void)? = nil
    private var key: String {
        switch issue {
        case .unauthorized, .staleSession: return "error.session"
        case .disabled: return "unavailable.detail"
        case .forbidden: return "error.forbidden"
        case .notFound: return "error.notFound"
        case .invalid, .malformed: return "error.malformed"
        default: return "error.unavailable"
        }
    }
    @Environment(\.rootSignIn) private var rootSignIn
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    /// k60-states #760 (F30 pattern): a 401 or a changed account offers 登录 (sheet over the page, else the 我的 tab)
    /// instead of only telling the player to sign in; no button when neither host exists.
    static func needsSignIn(_ issue: WorkshopOwnedIssue?) -> Bool { issue == .unauthorized || issue == .staleSession }
    /// mp-states r3: MP global cy-error 加载失败 · 重试 — one `ContentUnavailableView` (title, the reason as its
    /// description, one action inside) instead of a bare sentence row with a loose 重试 row under it.
    var body: some View {
        ContentUnavailableView {
            Label { Text("mp.common.loadFailed") } icon: {
                Image(systemName: Self.needsSignIn(issue) ? "person.crop.circle.badge.exclamationmark" : "exclamationmark.triangle")
            }
        } description: {
            workshopText(key).accessibilityIdentifier("workshopOwned.error")
        } actions: {
            CYStateActions {
                if Self.needsSignIn(issue) {
                    if let signIn = rootSignIn.signedOutAction(fallback: rootTabSwitch) {
                        Button(action: signIn) { Text("auth.signIn") }
                            .buttonStyle(.cy(.primary, fullWidth: false))
                            .accessibilityIdentifier("workshopOwned.signIn")
                    }
                } else if let retry {
                    Button(action: retry) { Text("action.retry") }
                        .buttonStyle(.cy(.secondary, fullWidth: false))
                        .accessibilityIdentifier(retryIdentifier)
                }
            }
        }
        .listRowBackground(Color.clear)
    }
}
private func workshopLabel(_ key: String, locale: Locale) -> String {
    String(localized: LocalizedStringResource(String.LocalizationValue(stringLiteral: "workshopOwned." + key), table: "WorkshopOwned", locale: locale))
}
private func workshopText(_ key: String) -> Text { Text(LocalizedStringKey("workshopOwned." + key), tableName: "WorkshopOwned") }
private struct WorkshopOwnedNavigationTitle: ViewModifier {
    let key: String
    @Environment(\.locale) private var locale
    func body(content: Content) -> some View {
        content.navigationTitle(String(localized: LocalizedStringResource(
            String.LocalizationValue(stringLiteral: "workshopOwned." + key), table: "WorkshopOwned", locale: locale))).navigationBarTitleDisplayMode(.inline)
    }
}
