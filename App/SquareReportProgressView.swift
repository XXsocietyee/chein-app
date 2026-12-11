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
            // vf 12-11: MP index.wxss:3 `.rp__body` flex column, gap space-3.
            LazyVStack(alignment: .leading, spacing: CYDS.Space.x3) {
            // PLY-28-1/2: inline bar title; no developer boundary line and no 刷新 pill next to pull-to-refresh.
            if let flow, flow.isCurrent {
                // mp-mine r3: MP report-mine shows the chips only once there are records; loading, error and
                // 「还没有举报记录」 (全部) stand alone. A filtered-empty list keeps the chips so the filter can change back.
                if flow.filter != .all || !flow.records.isEmpty {
                    // vf 12-11: MP `cy-tabs variant="chip"` — one pill per filter, not a segmented control.
                    filterChips(selected: flow.filter) { value in
                        guard let (original, intent) = rendered else { return }; original.changeFilter(value, intent: intent)
                    }
                    .disabled(flow.busy)
                }
                if !flow.records.isEmpty {
                // vf 12-11: MP `.rp-row` rows sit straight on the page with a bottom hairline each (no card).
                VStack(spacing: 0) {
                ForEach(flow.records) { record in
                    Button {
                        guard let (original, intent) = rendered, let selected = original.select(record, intent: intent) else { return }
                        selection = selected
                    } label: {
                        // report-mine row: one line 「对象 · 原因」 (nowrap, tail ellipsis) with the stage at the end.
                        // MP index.wxss:4 `.rp-row` gap space-3; :6 `.rp-row__main` gap 4rpx.
                        HStack(spacing: CYDS.Space.x3) {
                        VStack(alignment: .leading, spacing: MemberVF.rpx(4)) {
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
                                // MP index.wxss:9 `.rp-row__title` body, text primary.
                                .cyText(.body, weight: .regular)
                                .foregroundStyle(CYDS.Tone.text)
                                .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
                                // pp10: MP `cy-tag variant={{stageTone}}` — the stage is a status word in its tone.
                                CYStatusChip(LocalizedStringKey("report.stage." + record.stageKey),
                                             tone: Self.stageTone(record.stageKey), tableName: "MemberReportProgress")
                                    .singleLine()
                                    .layoutPriority(1)
                            }
                            // index.wxml shows createText only when timeText returned a string. A missing time is omitted.
                            if let created = record.createTime?.display(), !created.isEmpty {
                                // MP index.wxss:10 `.rp-row__sub` label, text secondary.
                                Text(verbatim: created)
                                    .cyText(.label, weight: .regular)
                                    .foregroundStyle(CYDS.Tone.text2)
                            }
                            // PLY-28-3: mini-program ETA line 「预计 … 前给出结论」 while the report is still open.
                            if !["RESOLVED", "CLOSED"].contains(record.stageKey), let eta = record.estimatedResolveAt?.display() {
                                Text("report.eta \(eta)", tableName: "MemberReportProgress")
                                    .cyText(.label, weight: .regular)
                                    .foregroundStyle(CYDS.Tone.text2)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        // PLY-28-6: disclosure chevron, as the MP row.
                        Image(systemName: "chevron.right").font(.footnote.weight(.semibold))
                            .foregroundStyle(CYDS.Tone.text3).accessibilityHidden(true)
                        }
                        // MP index.wxss:4 `.rp-row` min-height 88rpx, padding space-3 0, 1rpx border-subtle bottom.
                        .padding(.vertical, CYDS.Space.x3)
                        .frame(minHeight: CYDS.Size.touch)
                        .overlay(alignment: .bottom) {
                            Rectangle().fill(CYDS.Tone.hairline).frame(height: CYDS.Size.hairline)
                        }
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
                    // MP index.wxss:12 `.rp__more` min-height 88rpx, body, text secondary.
                    .cyText(.body, weight: .regular)
                    .foregroundStyle(CYDS.Tone.text2)
                    .accessibilityIdentifier("report.progress.more")
                }
                if flow.loaded && !flow.records.isEmpty && !flow.hasMore && !flow.busy {
                    // Source list footer: 已经到底了.
                    Text("u9cde.report.end").cyText(.body, weight: .regular).foregroundStyle(CYDS.Tone.text2)
                        .frame(maxWidth: .infinity, minHeight: CYDS.Size.touch)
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
            // MP index.wxss:3 `.rp__body` padding space-3 page-x calc(space-6 + safe-bottom).
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.top, CYDS.Space.x3)
            .padding(.bottom, CYDS.Space.x8)
        }
        // vf 12-11: MP index.wxss:1 flat `--cy-color-bg-page` (no ambient glow); cy-page-title 我的举报 large title.
        .background(CYDS.Tone.bg.ignoresSafeArea())
        .cyPushedChrome(domain: .player)
        .cyLargeTitle("vfMember.reportMine.title")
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
    /// MP `cy-tabs variant="chip"` (components/cy/tabs/index.wxss:156-206): pills 14rpx × space-3-5, gap space-2,
    /// unselected bg-elevated / label regular, selected action-primary / medium; row padding 14rpx vertical.
    private func filterChips(selected: MemberReportProgressFilter,
                             change: @escaping (MemberReportProgressFilter) -> Void) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: CYDS.Space.x2) {
                ForEach(MemberReportProgressFilter.allCases) { filter in
                    let on = filter == selected
                    Button { if !on { change(filter) } } label: {
                        memberReportProgressText("report.filter.\(filter.rawValue)")
                            .cyText(.label, weight: on ? .medium : .regular)
                            .foregroundStyle(on ? CYDS.Tone.onAccent : CYDS.Tone.text)
                            .padding(.vertical, MemberVF.rpx(14))
                            .padding(.horizontal, MemberVF.rpx(28))
                            .background(on ? CYDS.Tone.accent : CYDS.Tone.card, in: Capsule())
                            .frame(minHeight: CYDS.Size.touch)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(memberReportProgressText("report.filter.title"))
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
