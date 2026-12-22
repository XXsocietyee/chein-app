#if DEBUG
import SwiftUI
import CheinDesign

/// This panel manages a member's publishing permission only. It never lists a work.
@MainActor struct StudioPublisherGrantView: View {
    @ObservedObject var session: AppSession
    let api: StudioRemoteAPI
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @State private var operation: Task<Void, Never>?
    @State private var prior: StudioPublisherGrant?
    @State private var verified = false
    @State private var identityOnFile = false
    @State private var accepted = false
    @State private var confirming: StudioPublisherGrantRoute?
    @State private var retry: StudioPublisherGrantRoute?
    @State private var message = ""

    private var current: Bool {
        session === api.session && api.current && (session.account?.id ?? 0) > 0
    }

    var body: some View {
        Form {
            if current && phase == .active {
                Section {
                    Button("刷新本人资格") { perform(.status) }
                        .accessibilityIdentifier("studio.publisher.grant.refresh")
                    if operation != nil { ProgressView() }
                    if !message.isEmpty { Text(verbatim: message) }
                    if let retry, operation == nil {
                        Button("重试已确认的申请操作") { perform(retry) }
                            .accessibilityIdentifier("studio.publisher.grant.retry")
                    }
                } header: { Text("TEST 功能测试 · 待 UI 设计") }
                footer: { Text("仅限个人在 TEST 公开发布免费作品。资格通过后仍需逐个作品审核和发布。") }
                if verified, let prior {
                    TimelineView(.periodic(from: .now, by: 1)) { tick in
                        result(prior, now: tick.date)
                    }
                    if prior.status == .none && !prior.identityRegistered {
                        if identityOnFile {
                            Text("本账号已有实名登记，尚未确认有效同意。请先刷新，仍未生效请联系平台核查，无需再次填写证件。")
                                .accessibilityIdentifier("studio.publisher.identity.review")
                        } else {
                            StudioIdentityFields { name, card, consent in
                                register(name, card, consent: consent, prior: prior)
                            }
                        }
                    }
                    if prior.canApply {
                        Section("申请个人资格") {
                            Toggle("我同意仅在 TEST 免费公开发布，并承担作品原创与内容安全责任。", isOn: $accepted).toggleStyle(.chein)
                                .accessibilityIdentifier("studio.publisher.grant.accept")
                            Button(prior.status == .none ? "申请发布资格" : "重新申请发布资格") {
                                confirming = .apply(.init(requestId: UUID(), accepted: accepted,
                                                         expectedGrantId: prior.grantId))
                            }
                            .disabled(!accepted)
                            .accessibilityIdentifier("studio.publisher.grant.apply")
                        }
                    }
                }
            }
        }.cheinListSkin()
        .privacySensitive()
        .disabled(operation != nil)
        .navigationTitle("个人公开发布资格")
        .alert(confirmationTitle, isPresented: Binding(
            get: { confirming != nil && current && phase == .active },
            set: { if !$0 { confirming = nil } }
        ), presenting: confirming) { action in
            Button("确认", role: action.isWithdrawal ? .destructive : nil) {
                guard verified else { return }
                if case .apply = action, !accepted { return }
                perform(action)
            }
            Button("取消", role: .cancel) {}
        } message: { action in
            switch action {
            case .withdraw(let input):
                Text(input.expectedStatus == .active
                     ? "放弃后，此资格不再支持公开发布。重新申请通过也不会自动恢复原授权作品。"
                     : "本次待审核申请将撤回。若审核已完成，请先刷新状态。")
            default:
                Text("使用本人已登记的发布者身份申请。通过后资格有效期为 30 天。此操作不会发布作品。")
            }
        }
        .task(id: phase) {
            guard current else { clear(); dismiss(); return }
            if phase == .active && operation == nil { perform(.status) }
            if phase == .background { clear() }
        }
        .onChange(of: current) { _, valid in if !valid { clear(); dismiss() } }
        .onDisappear { clear() }
    }

    private var confirmationTitle: String {
        if case .withdraw(let input)? = confirming {
            return input.expectedStatus == .active ? "放弃生效中的资格？" : "撤回待审核申请？"
        }
        return "确认提交申请？"
    }

    @ViewBuilder private func result(_ status: StudioPublisherGrant, now: Date) -> some View {
        let pastDeadline = status.expiresAt.map { StudioPublisherGrant.date($0) <= now } ?? false
        VStack(alignment: .leading, spacing: 10) {
            Text(status.description(at: now)).accessibilityIdentifier("studio.publisher.grant.status")
            if !status.identityRegistered && status.status != .none {
                Text("未确认发布者身份登记。请先通过已有登记流程办理，完成后刷新本人资格。")
            }
            if let applied = status.appliedAt {
                Text("申请时间 · \(StudioPublisherGrant.date(applied).formatted())")
            }
            if let expires = status.expiresAt {
                Text("原定到期 · \(StudioPublisherGrant.date(expires).formatted())")
            }
            if !status.reason.isEmpty { Text(verbatim: "审核说明 · \(status.reason)") }
            if status.status == .pending || (status.status == .active && !pastDeadline) {
                Button(status.status == .pending ? "撤回申请" : "主动放弃资格", role: .destructive) {
                    confirming = .withdraw(.init(requestId: UUID(), grantId: status.grantId,
                                                 expectedStatus: status.status))
                }
                .accessibilityIdentifier("studio.publisher.grant.withdraw")
            }
        }
    }

    private func clear() {
        operation?.cancel()
        operation = nil
        prior = nil
        identityOnFile = false
        accepted = false
        confirming = nil
        verified = false
        retry = nil
        message = ""
    }

    private func register(_ name: String, _ card: String, consent: Bool, prior: StudioPublisherGrant) {
        guard current, verified, !identityOnFile, prior == self.prior, phase == .active, operation == nil, consent else { return }
        verified = false
        message = ""
        operation = Task {
            defer { if !Task.isCancelled { operation = nil } }
            do {
                let fresh = try await api.registerPublisher(name: name, card: card, consent: consent, prior: prior)
                guard current, !Task.isCancelled else { return }
                self.prior = fresh
                verified = true
                message = "已回读登记状态。请单独申请个人发布资格。"
            } catch {
                guard current, !Task.isCancelled else { return }
                message = "登记结果未确认，请刷新本人资格。不会自动重发。"
            }
        }
    }

    private func perform(_ route: StudioPublisherGrantRoute) {
        guard current, phase == .active, operation == nil, route.allowed(after: prior) else { return }
        accepted = false
        verified = false
        message = ""
        retry = nil
        operation = Task {
            defer { if !Task.isCancelled { operation = nil } }
            var awaitingWrite = route != .status
            do {
                if awaitingWrite {
                    let receipt = try await api.sendPublisher(route)
                    guard current, !Task.isCancelled else { return }
                    guard route.accepts(receipt, after: prior) else { throw APIError.malformedResponse }
                    prior = receipt
                    awaitingWrite = false
                }
                // Only a separate authenticated read can enable the controls again.
                let fresh = try await api.sendPublisher(.status)
                guard current, !Task.isCancelled else { return }
                guard fresh.follows(prior) else { throw APIError.malformedResponse }
                if fresh.status == .none && !fresh.identityRegistered {
                    let registered = try await api.publisherIdentityOnFile()
                    guard current, !Task.isCancelled else { return }
                    identityOnFile = registered
                }
                prior = fresh
                verified = true
                if route != .status { message = "已回读最新资格状态。" }
            } catch {
                guard !Task.isCancelled else { return }
                guard current else { clear(); dismiss(); return }
                switch error {
                case APIError.unauthorized:
                    clear()
                    dismiss()
                case APIError.businessCode(409), APIError.httpStatus(409):
                    message = "审核状态已变化，请刷新后重新确认。"
                case APIError.businessCode(403), APIError.httpStatus(403),
                     APIError.businessCode(404), APIError.httpStatus(404):
                    prior = nil
                    message = "无法确认当前账号的申请或登记资格，请刷新本人资格。"
                case APIError.businessCode(400), APIError.httpStatus(400):
                    message = "未能办理，请刷新后核对申请条件。"
                case APIError.businessCode(429), APIError.httpStatus(429):
                    if awaitingWrite { retry = route }
                    message = "操作频繁，请稍后再试。"
                default:
                    if awaitingWrite { retry = route }
                    message = awaitingWrite ? "结果待确认，请刷新或重试原请求。" : "状态未能核实，请重新刷新。"
                }
            }
        }
    }
}

@MainActor private struct StudioIdentityFields: View {
    let submit: (String, String, Bool) -> Void
    @State private var name = ""
    @State private var card = ""
    @State private var consent = false
    @State private var confirm = false

    private var ready: Bool {
        consent && (try? PublishingIdentity.registration(name: name, idCard: card, consent: consent,
            source: "topic_publish", region: .china, registered: false,
            currentYear: Calendar(identifier: .gregorian).component(.year, from: Date()))) != nil
    }

    var body: some View {
        Section {
            SecureField("测试姓名", text: $name)
                .accessibilityIdentifier("studio.identity.name")
            SecureField("测试证件号码", text: $card)
                .textInputAutocapitalization(.characters)
                .accessibilityIdentifier("studio.identity.card")
            Toggle("我单独同意将姓名和证件号码提交给 TEST 后端用于发布者身份登记。", isOn: $consent).toggleStyle(.chein)
                .accessibilityIdentifier("studio.identity.consent")
            Button("登记测试身份") { confirm = true }
                .disabled(!ready)
                .accessibilityIdentifier("studio.identity.submit")
                .alert("确认提交测试资料？", isPresented: $confirm) {
                    Button("确认登记") {
                        guard ready else { return }
                        submit(name, card, consent)
                        reset()
                    }
                    Button("取消", role: .cancel) {}
                } message: {
                    Text("登记资料将保存在测试后端。请勿输入真实个人信息。此操作不会申请资格或发布作品。")
                }
        } header: { Text("仅限合成测试资料，严禁填写真实身份") }
        .autocorrectionDisabled()
        .privacySensitive()
        .onDisappear { reset() }
    }

    private func reset() {
        name = ""
        card = ""
        consent = false
        confirm = false
    }
}

private extension StudioPublisherGrantRoute {
    var isWithdrawal: Bool {
        if case .withdraw = self { return true }
        return false
    }
}

extension StudioPublisherGrant {
    func description(at now: Date) -> String {
        switch status {
        case .none: return "尚未申请"
        case .pending: return "审核中"
        case .rejected: return "申请未通过，请查看审核说明后重新申请。"
        case .withdrawn: return "已撤回申请"
        case .revoked: return "资格已撤销或主动放弃。重新申请不会自动恢复原授权作品。"
        case .expired: return "资格已到期。需重新申请，新资格不会自动恢复原授权作品。"
        case .active:
            if active(at: now) { return "个人免费公开发布资格已生效" }
            if !identityRegistered { return "发布者登记未确认，当前资格暂不可用。" }
            return "已到原定期限，请刷新服务器状态后再申请。"
        }
    }
}
#endif
