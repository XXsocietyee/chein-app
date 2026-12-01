import SwiftUI

@MainActor final class CooperationScreenModel<Value>: ObservableObject {
    @Published private var revision: UInt64 = 0
    private let state = CooperationReadModel<Value>()
    private var task: Task<Void, Never>?
    /// MP coop/list wxml:24 `listRefreshing`: a reload keeps the loaded rows on screen under 正在刷新协作邀请….
    private var refreshingOwner: CooperationReadOwner?
    private var refreshingSnapshot: Value?
    var isLoading: Bool { state.isLoading }
    var loadedScope: UUID? { state.loadedScope }
    var loadedOwner: CooperationReadOwner? { state.loadedOwner }
    var presentation: CooperationReadPresentation? { state.presentation }
    func value(owner: CooperationReadOwner) -> Value? { state.visibleValue(owner: owner) }
    func issue(owner: CooperationReadOwner) -> CooperationIssue? { state.visibleIssue(owner: owner) }
    func invalidate() { clearRefreshing(); state.invalidate(); revision &+= 1 }
    /// The previous rows for this owner while a reload is in flight; nil once it lands, fails or the owner changes.
    func refreshingValue(owner: CooperationReadOwner) -> Value? {
        guard refreshingOwner == owner else { return nil }
        return refreshingSnapshot
    }
    private func clearRefreshing() { refreshingOwner = nil; refreshingSnapshot = nil }
    func beginPresentation(owner: CooperationReadOwner) -> CooperationReadPresentation? {
        task?.cancel(); task = nil
        let permit = state.beginPresentation(owner: owner); revision &+= 1
        return permit
    }
    func endPresentation(preservingValues: Bool = true) {
        task?.cancel(); task = nil
        if !preservingValues { clearRefreshing() }
        state.endPresentation(preservingValues: preservingValues); revision &+= 1
    }
    func accepts(_ permit: CooperationReadPresentation, currentOwner: CooperationReadOwner) -> Bool {
        state.accepts(permit, currentOwner: currentOwner)
    }
    @discardableResult func schedule(presentation: CooperationReadPresentation?, currentOwner: CooperationReadOwner,
                  operation: @escaping @MainActor (CooperationReadPresentation) async -> Void) -> Task<Void, Never>? {
        guard let presentation, accepts(presentation, currentOwner: currentOwner) else { return nil }
        task?.cancel()
        task = Task { @MainActor [weak self] in
            guard !Task.isCancelled, let self, self.accepts(presentation, currentOwner: currentOwner) else { return }
            await operation(presentation)
        }
        return task
    }
    func refresh(presentation: CooperationReadPresentation?, currentOwner: CooperationReadOwner,
                 operation: @escaping @MainActor (CooperationReadPresentation) async -> Void) async {
        guard let pending = schedule(presentation: presentation, currentOwner: currentOwner, operation: operation) else { return }
        await withTaskCancellationHandler { await pending.value } onCancel: { pending.cancel() }
    }
    func load(presentation: CooperationReadPresentation, currentOwner: () -> CooperationReadOwner,
              operation: () async throws -> Value) async {
        guard !Task.isCancelled, accepts(presentation, currentOwner: currentOwner()) else { return }
        let owner = currentOwner()
        if let current = state.visibleValue(owner: owner) { refreshingOwner = owner; refreshingSnapshot = current }
        revision &+= 1
        await state.load(presentation: presentation, currentOwner: currentOwner, operation: operation)
        clearRefreshing()
        revision &+= 1
    }
}

/// Native List/NavigationStack transitions respect the system Reduce Motion setting.
/// No per-row timer, custom spring, animation package or invented success feedback.
@MainActor struct CooperationReadScreen<Value, Content: View>: View {
    let reader: any CooperationReading
    let resource: String
    let operation: () async throws -> Value
    @ViewBuilder let content: (Value) -> Content
    @StateObject private var model = CooperationScreenModel<Value>()
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.cooperationMissingInvite) private var detailScreen
    @Environment(\.cooperationListIssues) private var listScreen
    @State private var isVisible = false
    private var key: CooperationReadOwner { CooperationReadOwner(reader: reader, resource: resource) }
    var body: some View {
        let owner = key
        let permit = model.presentation
        List {
            if !reader.isAuthenticated { CooperationIssueView(issue: .login) }
            else if !reader.isConfigured { CooperationIssueView(issue: .unconfigured) }
            else if let issue = model.issue(owner: owner) {
                CooperationIssueView(issue: issue, retry: issue.canRetry ? { schedule(permit) } : nil)
            } else if listScreen, let previous = model.refreshingValue(owner: owner) {
                // MP coop/list wxml:24: a reload keeps the rows and says 正在刷新协作邀请….
                Text("mpr3.coop.list.refreshing")
                    .cyText(.meta)
                    .foregroundStyle(CYColor.textSecondary)
                    .accessibilityIdentifier("cooperation.list.refreshing")
                content(previous)
            } else if let value = model.value(owner: owner) {
                if reader.isOfflineExample { Label("cooperation.offline", systemImage: "network.slash").cyText(.meta).foregroundStyle(CYColor.textSecondary) }
                content(value)
            } else {
                // Mini `cy-skeleton type="list"` (P42): row shapes until rows arrive; detail uses the detail shape.
                // MP invite-detail wxml:26 loading-label 正在加载协作详情.
                CYSkeleton(variant: detailScreen ? .detail : .row, label: LocalizedStringKey(detailScreen ? "mpr3.coop.detail.loading" : "cooperation.loading"))
                    .accessibilityIdentifier("cooperation.loading").listRowBackground(Color.clear)
            }
        }
        .cyGroupedSurface()
        .listStyle(.insetGrouped)
        .cyMiniListScreen()
        .toolbar {
            if reader.isAuthenticated && reader.isConfigured && model.value(owner: owner) != nil {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { schedule(permit) } label: { Label("cooperation.refresh", systemImage: "arrow.clockwise") }
                        .accessibilityIdentifier("cooperation.refresh").disabled(model.isLoading)
                }
            }
        }
        .refreshable {
            await model.refresh(presentation: permit, currentOwner: key) { await load($0) }
        }
        .onAppear { isVisible = true; replacePresentation() }
        .onDisappear { isVisible = false; model.endPresentation() }
        .onChange(of: key) { _, _ in replacePresentation() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { model.endPresentation(preservingValues: false) }
            else if phase == .active && isVisible && model.presentation == nil { replacePresentation() }
        }
    }
    private func replacePresentation() {
        guard isVisible, scenePhase == .active else { model.endPresentation(preservingValues: false); return }
        schedule(model.beginPresentation(owner: key))
    }
    private func schedule(_ permit: CooperationReadPresentation?) {
        model.schedule(presentation: permit, currentOwner: key) { await load($0) }
    }
    private func load(_ permit: CooperationReadPresentation) async {
        guard isVisible, scenePhase == .active, !Task.isCancelled,
              model.accepts(permit, currentOwner: key) else { return }
        await model.load(presentation: permit, currentOwner: { key }, operation: operation)
    }

}
struct CooperationIssueView: View {
    let issue: CooperationIssue
    var retry: (() -> Void)? = nil
    /// MC7-30-1 / MC7-31-1: the signed-out issue offers 去登录 (injected hook, else the 我的 tab).
    @Environment(\.merchantOpenSignIn) private var openSignIn
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    @Environment(\.cooperationMissingInvite) private var missingInvite
    @Environment(\.cooperationListIssues) private var listIssues
    @Environment(\.dismiss) private var dismiss
    /// MP coop/list wxml:46-47: the invitation list says 当前身份不能查看协作邀请 / 协作邀请加载失败, not the directory copy.
    private var titleKey: String {
        if missingInvite {
            // MP invite-detail wxml:32 协作详情加载失败.
            switch issue {
            case .failure, .server, .malformed: return "mpr3.coop.detail.failed"
            default: return issue.key
            }
        }
        guard listIssues else { return issue.key }
        switch issue {
        case .forbidden: return "mpr3.coop.list.forbidden"
        case .failure, .server, .malformed: return "mpr3.coop.list.failed"
        default: return issue.key
        }
    }
    private var signIn: (() -> Void)? {
        guard issue == .login else { return nil }
        if let openSignIn { return openSignIn }
        guard rootTabSwitch.isAvailable else { return nil }
        let tabSwitch = rootTabSwitch
        return { tabSwitch(.mine) }
    }
    var body: some View {
        if missingInvite, issue == .unavailable {
            // MC7-32-1: MP invite-detail index.wxml:29-31 这条邀约不在当前列表里了 + 回协作邀请.
            MerchantCoopActionState(systemImage: "tray", title: "merchantCoop.invite.missing",
                                    actionTitle: "merchantCoop.invite.backToList", action: { dismiss() },
                                    identifier: "cooperation.invite.missing")
        } else {
            standard
        }
    }
    private var standard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(LocalizedStringKey(titleKey), systemImage: issue == .login ? "lock" : symbol)
                .cyText(.cardTitle).foregroundStyle(CYColor.textPrimary).accessibilityIdentifier("cooperation.issue")
            if let signIn {
                Button(action: signIn) { Text("merchantCoop.coop.signIn").frame(minHeight: CYSpacing.minTouchTarget) }
                    .buttonStyle(.cy(.primary, .m, fullWidth: false))
                    .accessibilityIdentifier("cooperation.signIn")
            }
            if case .server(let text) = issue { Text(verbatim: text).cyText(.meta).foregroundStyle(CYColor.textSecondary).textSelection(.enabled) }
            if case .forbidden(let message) = issue, let message, !message.isEmpty {
                Text(verbatim: message).cyText(.meta).foregroundStyle(CYColor.textSecondary).textSelection(.enabled)
            }
            if let retry { Button("cooperation.retry", action: retry).accessibilityIdentifier("cooperation.retry") }
        }.padding(.vertical, 8)
    }
    private var symbol: String {
        if case .forbidden = issue { return "lock" }
        if case .unavailable = issue { return "tray" }
        return "exclamationmark.triangle"
    }
}
/// Formerly a standing "handling isn't available here yet" footnote. Screens show the actions they
/// support and hide the rest, so this renders nothing.
struct CooperationReadOnlyNotice: View {
    var body: some View { EmptyView() }
}
struct CooperationName: View {
    let name: String?
    var fallback = "cooperation.unnamed"
    var body: some View {
        if let name, !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { Text(verbatim: name) }
        else { Text(LocalizedStringKey(fallback)) }
    }
}
struct CooperationStatus: View {
    let key: String
    var symbol = "circle"
    /// Mini `.inv-badge--pending/accepted/muted`: tone follows the status glyph the caller already passes.
    private var tone: CYMiniBadgeTone {
        switch symbol {
        case "clock": return .pending
        case "checkmark.circle": return .accepted
        case "xmark.circle": return .rejected
        default: return .muted
        }
    }
    var body: some View {
        CYMiniBadge(Text(LocalizedStringKey(key)), tone: tone, systemImage: symbol)
    }
}
struct CooperationField: View {
    let key: String
    let value: String?
    @Environment(\.locale) private var locale
    var body: some View {
        if let value, !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            RevolutInsetRow(title: appLocalized(String.LocalizationValue(stringLiteral: key), locale: locale), value: value)
                .textSelection(.enabled)
                .accessibilityElement(children: .combine)
        }
    }
}
struct CooperationTimeField: View {
    let key: String
    let value: CooperationSourceTime?
    @Environment(\.locale) private var locale
    var body: some View {
        if let value {
            switch value {
            case .text(let text): CooperationField(key: key, value: text)
            case .milliseconds:
                if let date = value.date {
                    RevolutInsetRow(title: appLocalized(String.LocalizationValue(stringLiteral: key), locale: locale),
                                    value: date.formatted(.dateTime.year().month().day().hour().minute().locale(locale)))
                        .accessibilityElement(children: .combine)
                }
            }
        }
    }
}
struct CooperationTopicReference: View {
    let id: Int
    var body: some View { CooperationField(key: "cooperation.topic", value: "#\(id)") }
}
struct CooperationCandidateLink: View {
    let topicID: Int
    let reader: any CooperationReading
    var body: some View {
        if topicID > 0 {
            NavigationLink {
                CooperationCandidatesView(topicID: topicID, reader: reader)
            } label: { Label("cooperation.candidates.title", systemImage: "person.2") }
                .accessibilityIdentifier("cooperation.candidates.\(topicID)")
        }
    }
}

/// MC7-32-1: set on invite-detail so a missing invite reads 这条邀约不在当前列表里了 instead of the generic issue.
private struct CooperationMissingInviteKey: EnvironmentKey { static let defaultValue = false }
/// Set on coop/list so whole-page issues use the MP list copy.
private struct CooperationListIssuesKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    var cooperationListIssues: Bool {
        get { self[CooperationListIssuesKey.self] }
        set { self[CooperationListIssuesKey.self] = newValue }
    }
    var cooperationMissingInvite: Bool {
        get { self[CooperationMissingInviteKey.self] }
        set { self[CooperationMissingInviteKey.self] = newValue }
    }
}
