import SwiftUI

func memberReportProgressText(_ key: String) -> Text { Text(LocalizedStringKey(key), tableName: "MemberReportProgress") }
struct MemberReportProgressTimeView: View {
    let value: MemberReportProgressTime?
    var body: some View {
        if let text = value?.display() { Text(verbatim: text) }
        else { memberReportProgressText("report.time.unknown") }
    }
}
@MainActor struct SquareReportProgressView: View {
    @ObservedObject var session: AppSession
    @Environment(\.scenePhase) private var scene
    @State private var flow: MemberReportProgressCoordinator?
    @State private var owner: MemberReportProgressPresentation?
    @State private var visible = false
    @State private var selection: MemberReportProgressSelection?
    @State private var showsSignIn = false
    @State private var refreshToast: LocalizedStringKey?
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize
    /// MP `rp-row__head`: stage at the end of the line; under the target · reason at accessibility sizes.
    private var headLayout: AnyLayout {
        typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2)) : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 8))
    }
    var body: some View {
        let rendered = readIntent()
        // pp10 (12-10): MP report-mine is a dark page of chips + one list of rows; Liquid Dark draws it as a scroll of
        // grouped cards on the canvas instead of an inset-grouped list (no row dividers).
        ScrollView {
            LazyVStack(alignment: .leading, spacing: CYDS.Space.x4) {
            // PLY-28-1/2: inline bar title; no developer boundary line and no 刷新 pill next to pull-to-refresh.
            if let flow, flow.isCurrent {
                // mp-mine r3: MP report-mine shows the chips only once there are records; loading, error and
                // 「还没有举报记录」 (全部) stand alone. A filtered-empty list keeps the chips so the filter can change back.
                if flow.filter != .all || !flow.records.isEmpty {
                Picker(selection: Binding(get: { flow.filter }, set: { value in
                    guard let (original, intent) = rendered else { return }; original.changeFilter(value, intent: intent)
                })) {
                    ForEach(MemberReportProgressFilter.allCases) { memberReportProgressText("report.filter.\($0.rawValue)").tag($0) }
                } label: { memberReportProgressText("report.filter.title") }.cyAdaptiveSegmented().disabled(flow.busy)
                }
                if !flow.records.isEmpty {
                CYGroupedCard {
                ForEach(flow.records) { record in
                    Button {
                        guard let (original, intent) = rendered, let selected = original.select(record, intent: intent) else { return }
                        selection = selected
                    } label: {
                        // report-mine row: one line 「对象 · 原因」 (nowrap, tail ellipsis) with the stage at the end.
                        HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            // mp-mine r3: MP `rp-row__head`. Accessibility sizes move the stage under the title.
                            headLayout {
                                HStack(alignment: .firstTextBaseline, spacing: 4) {
                                    memberReportProgressText("report.target.\(record.targetKey)")
                                        .layoutPriority(1)
                                    Text(verbatim: "·").accessibilityHidden(true)
                                    Group {
                                        if let label = flow.reasonLabel(for: record) { Text(verbatim: label) }
                                        else { memberReportProgressText("report.reason.fallback") }
                                    }
                                    .lineLimit(typeSize.isAccessibilitySize ? 4 : 1)
                                }
                                .font(.body)
                                .foregroundStyle(.primary)
                                .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
                                // pp10: MP `cy-tag variant={{stageTone}}` — the stage is a status word in its tone.
                                CYStatusChip(LocalizedStringKey("report.stage." + record.stageKey),
                                             tone: Self.stageTone(record.stageKey), tableName: "MemberReportProgress")
                                    .singleLine()
                                    .layoutPriority(1)
                            }
                            // index.wxml shows createText only when timeText returned a string. A missing time is omitted.
                            if let created = record.createTime?.display(), !created.isEmpty {
                                Text(verbatim: created)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            // PLY-28-3: mini-program ETA line 「预计 … 前给出结论」 while the report is still open.
                            if !["RESOLVED", "CLOSED"].contains(record.stageKey), let eta = record.estimatedResolveAt?.display() {
                                Text("report.eta \(eta)", tableName: "MemberReportProgress")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        // PLY-28-6: disclosure chevron, as the MP row.
                        Image(systemName: "chevron.right").font(.footnote.weight(.semibold))
                            .foregroundStyle(.tertiary).accessibilityHidden(true)
                        }
                        .padding(.horizontal, CYDS.Space.x4)
                        .padding(.vertical, CYDS.Space.x3)
                        .frame(minHeight: CYLiquid.rowHeight)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(CYPressScaleStyle())
                    // PLY-28-6: one VoiceOver element: 对象，原因，阶段 … then the 查看进度 hint.
                    .accessibilityElement(children: .combine)
                    .accessibilityHint(Text("report.progress.viewHint"))
                    .disabled(flow.busy || !flow.reader.allows(.detail))
                    .accessibilityIdentifier("report.progress.row.\(record.id)")
                }
                }
                }
                if flow.loaded && flow.records.isEmpty {
                    // PLY-28-3: one empty line per filter, as the mini-program.
                    CYEmptyState(systemImage: "tray", LocalizedStringKey("report.history.empty." + flow.filter.rawValue),
                                 tableName: "MemberReportProgress")
                }
                if flow.hasMore {
                    // MP rp__more 加载更多 + onReachBottom: the shared paging row (shows the next 20 when it scrolls in).
                    CYLoadMoreRow("wallet.loadMore", isLoading: flow.busy) {
                        guard let (original, intent) = rendered else { return }; original.showMore(intent: intent)
                    }
                    .accessibilityIdentifier("report.progress.more")
                }
                if flow.loaded && !flow.records.isEmpty && !flow.hasMore && !flow.busy {
                    // Source list footer: 已经到底了.
                    Text("u9cde.report.end").font(.footnote).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .accessibilityIdentifier("report.progress.end")
                }
                // R7-MEM-28-1: the skeleton is for the first load only; a refresh over kept rows stays quiet.
                if flow.busy && flow.records.isEmpty { CYSkeleton(variant: .row, label: "cy.state.loading").accessibilityIdentifier("report.progress.loading") }
                if flow.failure != nil, flow.records.isEmpty {
                    // cy-state-shell kind=data: title 举报记录加载失败, no subtitle, retry painted with action-primary-bg.
                    ContentUnavailableView {
                        Label { memberReportProgressText("report.error.title") } icon: { Image(systemName: "exclamationmark.triangle") }
                    } actions: { CYStateActions {
                        statePrimary("report.retry", identifier: "report.progress.retry") { load(rendered) }
                    } }
                    .accessibilityIdentifier("report.progress.error")
                }
            } else if session.account == nil {
                // cy-access-gate kind=login: cy-empty no-permission, title 登录后查看, cta 登录.
                ContentUnavailableView {
                    Label { memberReportProgressText("report.signIn.title").accessibilityIdentifier("report.progress.signIn") } icon: { Image(systemName: "lock") }
                } actions: { CYStateActions {
                    statePrimary("report.signIn.action", identifier: "report.progress.signIn.action") { showsSignIn = true }
                } }
            } else {
                // mp-states r3: reader unavailable while signed in — one state view, not a bare list line.
                ContentUnavailableView {
                    Label { memberReportProgressText("report.unavailable.title") } icon: { Image(systemName: "lock") }
                } description: {
                    memberReportProgressText("report.error.disabled")
                }
                .accessibilityIdentifier("report.progress.unavailable")
            }
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.vertical, CYDS.Space.x3)
        }
        .socialLiquidCanvas()
        .cyPushedChrome(domain: .player)
        .navigationTitle(memberReportProgressText("report.history.title")).navigationBarTitleDisplayMode(.inline)
        .privacySensitive()
        .cySheet(isPresented: $showsSignIn, onDismiss: { retire(); start() }) { Group { LoginView(intent: .player).environmentObject(session) }.cySheet(detents: [.large]) }
        .accessibilityIdentifier("report.progress.history")
        .navigationDestination(item: $selection) { MemberReportProgressDetailView(selection: $0, session: session, returnsToList: true) }
        // MP report-mine/index.js:20-23 onShow: back from a report's detail it re-reads quietly (load(false, true)),
        // keeping the rows and the filter instead of a fresh skeleton.
        .onAppear {
            visible = true
            if flow?.isCurrent == true, let read = readIntent() { load(read) } else { start() }
        }
        .onDisappear { visible = false; if selection == nil { retire() } }
        .onChange(of: scene) { _, phase in retire(); if phase == .active { start() } }
        .onChange(of: session.memberReportProgressIdentity) { _, _ in selection = nil; retire(); start() }
        .cyRefreshable { guard let (original, intent) = rendered else { return }; await original.loadHistory(intent: intent) }
        .cyHaptic(.selection, trigger: flow?.filter)
        // R7-MEM-28-1: MP report-mine keeps the rows on a failed refresh and only toasts.
        .onChange(of: flow?.failure.map { String(describing: $0) }) { _, failure in
            if failure != nil, flow?.records.isEmpty == false { refreshToast = "profile.refreshFailed" }
        }
        .cyToast(message: $refreshToast, tone: .warning)
        .cyDomainScreen(.player)
        .cyPlainPlayer()
    }
    /// MP report-common `STAGES[].tone` → cy-tag: SUBMITTED / TRIAGED blue (info), INVESTIGATING / APPEALED warning,
    /// RESOLVED / CLOSED done (neutral), anything else mono (neutral).
    static func stageTone(_ stageKey: String) -> CYStatusTone {
        switch stageKey {
        case "SUBMITTED", "TRIAGED": return .info
        case "INVESTIGATING", "APPEALED": return .warning
        default: return .neutral
        }
    }
    /// The one white primary of a state shell (§5): retry on a failed first load, or sign in. The states are exclusive.
    private func statePrimary(_ key: String, identifier: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { memberReportProgressText(key) }
            .buttonStyle(.cy(.primary, fullWidth: false))
            .accessibilityIdentifier(identifier)
    }
    private func start() {
        guard visible, scene == .active else { return }; retire()
        guard let reader = session.makeMemberReportProgressReader() else { return }
        let value = reader.makeCoordinator(); flow = value; owner = value.beginHistory(); load(readIntent())
    }
    private func readIntent() -> (MemberReportProgressCoordinator, MemberReportProgressIntent)? {
        guard visible, scene == .active, let flow, let owner, let intent = flow.capture(owner) else { return nil }
        return (flow, intent)
    }
    private func load(_ read: (MemberReportProgressCoordinator, MemberReportProgressIntent)?) {
        guard let (original, intent) = read, original.accepts(intent) else { return }
        Task { await original.loadHistory(intent: intent) }
    }
    private func retire() { if let owner { flow?.end(owner) }; flow = nil; owner = nil }
}
