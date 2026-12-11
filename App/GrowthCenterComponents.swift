import SwiftUI

@MainActor final class GrowthCenterScreenModel<Value>: ObservableObject {
    @Published private var revision: UInt64 = 0
    private let state = GrowthCenterReadModel<Value>()
    let overviewReads = GrowthNormalReadTask()
    var isLoading: Bool { state.isLoading }
    var loadedKey: GrowthCenterLoadKey? { state.loadedKey }
    func value(key: GrowthCenterLoadKey) -> Value? { state.visibleValue(key: key) }
    func issue(key: GrowthCenterLoadKey) -> GrowthCenterIssue? { state.visibleIssue(key: key) }
    func invalidate() { state.invalidate(); revision &+= 1 }
    func cancelPending() { overviewReads.cancel(); state.cancelPending(); revision &+= 1 }
    func load(key: GrowthCenterLoadKey, currentKey: () -> GrowthCenterLoadKey, operation: () async throws -> Value) async {
        revision &+= 1
        await state.load(key: key, currentKey: currentKey, operation: operation)
        revision &+= 1
    }
}
struct GrowthCenterIssueView: View {
    let issue: GrowthCenterIssue
    var retry: (() -> Void)? = nil
    /// MP copy per slot: the failure / denied title the MP shows where this issue sits (nil keeps the shared key).
    var failedTitle: LocalizedStringKey? = nil
    var deniedTitle: LocalizedStringKey? = nil
    /// G8-C: the MP button copy where it differs from 重新加载 (growthcenter wxml:71 徽章 failure reads 重试).
    var retryTitle: LocalizedStringKey? = nil
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    @Environment(\.rootSignIn) private var rootSignIn
    var body: some View {
        Group {
            if issue == .network, !usesSlotTitle {
                CYEmptyState(systemImage: "wifi.slash", LocalizedStringKey(issue.localizationKey),
                             messageIdentifier: "growth.issue",
                             actionTitle: retry == nil ? nil : "growth.retry",
                             actionIdentifier: "growth.retry",
                             kind: .offline,
                             action: retry)
            } else if issue == .login, !usesSlotTitle, let signIn = rootSignIn.signedOutAction(fallback: rootTabSwitch) {
                // GROWTH-3: MP access gate — 登录 instead of a dead-end line (mp-states r3: the sign-in sheet over this page).
                CYEmptyState(systemImage: "lock", issueTitle,
                             messageIdentifier: "growth.issue",
                             actionTitle: "auth.signIn", actionIdentifier: "growthCenter.signIn",
                             action: signIn)
            } else if (issue == .login && !usesSlotTitle) || issue == .notConfigured {
                Label {
                    Text(issue == .login ? issueTitle : LocalizedStringKey(issue.localizationKey))
                } icon: { Image(systemName: issue == .login ? "lock" : "info.circle").accessibilityHidden(true) }
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("growth.issue")
            } else {
                CYEmptyState(systemImage: "exclamationmark.triangle",
                             issueTitle,
                             detailVerbatim: serverDetail,
                             messageIdentifier: "growth.issue",
                             // G1-collect: MP growthcenter wxml:12 — the page-level 当前身份不能查看成长记录 CTA reads 刷新.
                             // A slot that names its own failure (leaderboard 401) keeps 重新加载, not the sign-in button.
                             actionTitle: retry == nil ? nil : (issue == .denied && deniedTitle == nil ? "growth.refresh" : (retryTitle ?? "growth.retry")),
                             actionIdentifier: "growth.retry",
                             kind: .failure,
                             action: retry)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Badge and leaderboard slots pass retryTitle or deniedTitle with their own sentence.
    /// The profile card passes only failedTitle, so its network and sign-in lines stay shared.
    private var usesSlotTitle: Bool { failedTitle != nil && (deniedTitle != nil || retryTitle != nil) }
    /// MP copy: 登录后查看成长记录 / 当前身份不能查看成长记录 (growthcenter wxml:10-11).
    /// 成长数据没有加载出来 and 排行榜加载失败 win on that slot for HTTP, network, and leaderboard 401.
    private var issueTitle: LocalizedStringKey {
        switch issue {
        case .login:
            if usesSlotTitle, let failedTitle { return failedTitle }
            return "mp.growth.signInRequired"
        case .denied: return deniedTitle ?? "mp.growth.denied"
        case .failed, .server:
            if let failedTitle { return failedTitle }
        case .unavailable, .network:
            if usesSlotTitle, let failedTitle { return failedTitle }
        default: break
        }
        return LocalizedStringKey(issue.localizationKey)
    }
    private var serverDetail: String? {
        if case .server(let message) = issue { return message }
        return nil
    }
}
struct GrowthCenterName: View {
    let name: String?
    let fallback: LocalizedStringKey
    var body: some View {
        if let name = GrowthCenterFormatting.nonempty(name) { Text(verbatim: name) }
        else { Text(fallback) }
    }
}
struct GrowthCenterInteger: View {
    let value: Int?
    var body: some View {
        if let value = GrowthCenterFormatting.nonnegative(value) { Text(value, format: .number).monospacedDigit() }
        else { Text("growth.unknown").accessibilityLabel(Text("growth.unknownValue")) }
    }
}
struct GrowthCenterReadLifecycle: ViewModifier {
    let key: GrowthCenterLoadKey
    let refresh: () async -> Void
    let cancel: () -> Void
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var visible = false
    @State private var needsRefresh = false
    @State private var foregroundRefresh: Task<Void, Never>?
    func body(content: Content) -> some View {
        content
            .transaction { if reduceMotion { $0.animation = nil } }
            .task(id: key) { await refreshWhenActive() }
            .refreshable {
                guard visible else { return }
                await refreshWhenActive()
            }
            .onAppear { visible = true }
            .onDisappear {
                visible = false
                foregroundRefresh?.cancel(); foregroundRefresh = nil
                cancel()
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .background {
                    needsRefresh = true; cancel()
                    foregroundRefresh?.cancel(); foregroundRefresh = nil
                }
                else if phase == .active, visible, needsRefresh {
                    foregroundRefresh?.cancel()
                    foregroundRefresh = Task { @MainActor in
                        // A foreground notification can be queued just before leaving.
                        guard !Task.isCancelled, visible, scenePhase == .active else { return }
                        // Consume pending work only when this presentation can start it.
                        needsRefresh = false
                        await refresh()
                    }
                }
            }
    }
    private func refreshWhenActive() async {
        guard !Task.isCancelled else { return }
        // Identity/scope changes also restart .task while the app is backgrounded.
        // Defer that read instead of undoing the background cancellation.
        guard scenePhase == .active else { needsRefresh = true; return }
        needsRefresh = false
        await refresh()
    }
}

/// Keeps the original labels/values and their source semantics while avoiding
/// truncated two-column metrics at accessibility text sizes.
struct GrowthCenterMetricRow<Value: View>: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.cyPalette) private var palette
    let title: LocalizedStringKey
    let value: () -> Value
    /// vf 12-11: the growth-center 我的足迹 rows take the MP .gc-metric-label 14px secondary /
    /// .gc-metric-value 20px / 600 tabular type. Other hosts keep the inherited fonts.
    let mp: Bool
    init(_ title: LocalizedStringKey, mp: Bool = false, @ViewBuilder value: @escaping () -> Value) {
        self.title = title; self.mp = mp; self.value = value
    }
    @ViewBuilder private var titleText: some View {
        if mp { Text(title).cyText(.bodyCompact).foregroundStyle(palette.textSecondary) }
        else { Text(title).foregroundStyle(palette.textSecondary) }
    }
    @ViewBuilder private var valueView: some View {
        if mp { value().cyText(.numericTitle).foregroundStyle(palette.textPrimary) }
        else { value().foregroundStyle(palette.textPrimary) }
    }
    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 4) {
                    titleText
                    valueView
                }.frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityElement(children: .combine)
            } else {
                LabeledContent { valueView } label: { titleText }
            }
        }.fixedSize(horizontal: false, vertical: true)
    }
}

/// Keeps a held anonymous producer distinct from the available personal records.
/// No legacy leaderboard, participant identity, synthetic rank or fallback is offered.
struct GrowthNormalLeaderboardHoldView: View {
    var body: some View {
        Label {
            Text("growthNormalEntry.leaderboard.hold", tableName: "GrowthNormalEntry")
        } icon: { Image(systemName: "lock").accessibilityHidden(true) }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, 8)
            .accessibilityIdentifier("growth.normal.leaderboard.hold")
    }
}
