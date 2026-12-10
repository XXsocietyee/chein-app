import SwiftUI

@MainActor struct PlaySharedPlanR5HostEntry: View {
    let flow: PlaySharedPlanLifecycle
    let ticket: PlaySharedPlanOperationTicket
    @EnvironmentObject private var session: AppSession
    @Environment(\.scenePhase) private var scenePhase
    @State private var visit = UUID()
    @State private var active = false
    @State private var host: PlaySharedPlanR5Host?
    var body: some View {
        Group {
            if let host { PlaySharedPlanR5HostView(host: host) }
            else { RouteUnavailableState(identifier: "sharedPlan.r5.unavailable", title: Text("原题组暂不可用")) }
        }
        .onAppear { activate() }
        .onChange(of: session.sessionRevision) { _, _ in retire(); activate() }
        .onChange(of: scenePhase) { _, value in retire(); if value == .active { activate() } }
        .onDisappear { retire() }
    }
    private func activate() {
        guard scenePhase == .active, !active, flow.operationIsCurrent(ticket) else { return }
        active = true; visit = UUID(); let issued = visit
        host = session.sharedPlanR5Host(flow: flow, ticket: ticket,
            presentationCurrent: { active && visit == issued && scenePhase == .active })
    }
    private func retire() { active = false; visit = UUID(); host?.suspend(); host = nil }
}

@MainActor struct PlaySharedPlanR5HostView: View {
    @Bindable var host: PlaySharedPlanR5Host
    @State private var startConfirmation = false
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.section) {
                if host.approvalMissing {
                    CYGroupedCard { Label("等待原始回执合同与写权限批准", systemImage: "lock") }
                }
                if let recovery = host.recovery {
                    CYGroupedCard {
                        VStack(alignment: .leading, spacing: CYDS.Space.x3) { PlaySharedPlanR5CheckSection(model: recovery) }
                    }
                }
                else {
                    CYGroupedCard {
                        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                            if host.busy, host.phase == "idle" {
                                CYSkeleton(variant: .row, label: "sharedPlan.loading")
                                    .accessibilityIdentifier("sharedPlan.r5.loading")
                            } else {
                                if host.busy { ProgressView() }
                                switch host.phase {
                                case "unknownStart": Text("原启动结果尚未确认。保留原日志，不会重新启动或猜测场次。")
                                case "otherOriginalPending": Text("此节点另有原请求待确认，请返回原入口恢复。")
                                case "awaitingOriginalContract": Text("已保留真实场次，原始身份与回执合同尚未确认。")
                                case "blocked", "stale": Text("账号、方案或授权已变化，请返回后重新核对。")
                                default: Text("开始当前方案的原高级题组")
                                }
                                Button("开始原题组") { startConfirmation = true }
                                    .buttonStyle(CYDSButtonStyle(kind: .primary))
                                    .disabled(!host.canStart)
                            }
                        }
                    }
                }
                Button("核对原记录") { Task { await host.load() } }
                    .buttonStyle(CYDSButtonStyle(kind: .secondary))
                    .disabled(host.busy)
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.vertical, CYDS.Space.x4)
        }
        .cyLiquidCanvas()
        .cyPageTitle("原题组")
        .task { await host.load() }
        .cyModalConfirm(
            isPresented: startConfirmation,
            title: appLocalized("开始当前原题组？", locale: .current),
            message: appLocalized("只使用当前方案的真实节点与场次。启动响应丢失时会保留原记录，不自动重做。", locale: .current),
            cancelTitle: appLocalized("取消", locale: .current),
            confirmTitle: appLocalized("确认开始", locale: .current),
            onCancel: { startConfirmation = false },
            onConfirm: {
                startConfirmation = false
                Task { await host.startConfirmed() }
            }
        )
    }
}

@MainActor private struct PlaySharedPlanR5CheckSection: View {
    @Bindable var model: PlaySharedPlanR5Recovery
    @Environment(\.offlineWriteSession) private var offlineWriteSession
    @State private var offered: PlaySharedPlanR5Recovery.Review?
    @State private var actionConfirmation = false
    @State private var retryConfirmation = false
    private let actions = ["ROLL_CHECK", "REROLL_CHECK", "SUBMIT_CHECK"]
    var body: some View {
        Section("原检定") {
            if let projection = model.projection {
                if !projection.dice.isEmpty { Text(projection.dice.map(String.init).joined(separator: " · ")).accessibilityLabel("原服务器骰点") }
                if projection.submitted { Text("检定已提交") }
                ForEach(actions, id: \.self) { action in
                    Button(title(action)) {
                        offered = try? model.review(action); actionConfirmation = offered != nil
                    }.disabled(!model.canReview(action))
                }
            } else { Text("原身份或回执合同尚未确认，不能提交检定。") }
            if let original = model.pending {
                LabeledContent("原请求", value: original.key).textSelection(.enabled)
                Text(model.acknowledged ? "sharedPlanR5.acknowledged" : "sharedPlanR5.pendingResult")
                Button("重试同一原请求") { retryConfirmation = true }.disabled(!model.canRetryOriginal)
            }
            if let outcome = model.outcome, let result = outcome.outcome {
                Text(result == "PASS" ? "sharedPlanR5.result.pass" : "sharedPlanR5.result.fail")
                if let reply = outcome.reply, !reply.isEmpty { Text(reply) }
            } else if model.outcome?.status == "BLOCKED_COST" { Text("原结算费用尚未满足") } // MP r5-player-runtime.js:22 费用不足，待判定
            else if model.outcome != nil { Text("sharedPlanR5.result.undecided") } // MP r5-player-runtime.js:22 待判定
            CYScreenOfflineWriteBanner(
                routes: ["/api/play/advanced/action"],
                session: offlineWriteSession.session
            )
            if model.busy { ProgressView() }
        }
        .cyModalConfirm(
            isPresented: actionConfirmation,
            title: appLocalized("确认原检定动作", locale: .current),
            message: appLocalized("使用当前服务器检定和原版本，不在设备上生成骰点或通过结果。", locale: .current),
            cancelTitle: appLocalized("取消", locale: .current),
            confirmTitle: offered.map { appLocalized("sharedPlanR5.confirm \(title($0.action))", locale: .current) } ?? appLocalized("确认", locale: .current),
            onCancel: { actionConfirmation = false; offered = nil },
            onConfirm: {
                actionConfirmation = false
                if let offered {
                    Task {
                        await SessionOfflineSyncModel.shared.performWriteOptIn(
                            environmentSession: offlineWriteSession.session,
                            routes: ["/api/play/advanced/action"]
                        ) {
                            await model.commit(offered)
                        }
                        self.offered = nil
                    }
                }
            }
        )
        .cyModalConfirm(
            isPresented: retryConfirmation,
            title: appLocalized("重试同一原请求？", locale: .current),
            message: appLocalized("只重放已保存的原请求与原编号，不创建新的检定。", locale: .current),
            cancelTitle: appLocalized("取消", locale: .current),
            confirmTitle: appLocalized("确认原请求重试", locale: .current),
            onCancel: { retryConfirmation = false },
            onConfirm: {
                retryConfirmation = false
                Task {
                    await SessionOfflineSyncModel.shared.performWriteOptIn(
                        environmentSession: offlineWriteSession.session,
                        routes: ["/api/play/advanced/action"]
                    ) {
                        await model.retryOriginal()
                    }
                }
            }
        )
    }
    private func title(_ action: String) -> String {
        switch action {
        case "ROLL_CHECK": return appLocalized("sharedPlanR5.action.roll", locale: .current)
        case "REROLL_CHECK": return appLocalized("sharedPlanR5.action.reroll", locale: .current)
        default: return appLocalized("sharedPlanR5.action.submit", locale: .current)
        }
    }
}
