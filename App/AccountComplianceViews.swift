import SwiftUI

@MainActor final class ComplianceViewModel: ObservableObject {
    @Published var state: ComplianceState
    let coordinator: AccountComplianceCoordinator
    private let cancellationPresentation: AccountDeregistrationPresentation?
    private let marketingPresentation: AccountMarketingPresentation?
    private var ended = false
    init(_ coordinator: AccountComplianceCoordinator, isDeregistration: Bool = false, isMarketing: Bool = false) {
        self.coordinator = coordinator
        cancellationPresentation = isDeregistration ? coordinator.beginDeregistrationPresentation() : nil
        marketingPresentation = !isDeregistration && isMarketing ? coordinator.beginMarketingPresentation() : nil
        state = coordinator.state
        coordinator.onChange = { [weak self] value in
            guard let self else { return }
            if let lease = self.cancellationPresentation, !self.coordinator.ownsDeregistrationPresentation(lease) {
                self.state = .init()
            } else if let lease = self.marketingPresentation, !self.coordinator.ownsMarketingPresentation(lease) {
                self.state = .init()
            } else { self.state = value }
        }
    }
    func cancellationIntent(resume: Bool = false) -> AccountDeregistrationIntent? {
        guard !ended, !Task.isCancelled, let lease = cancellationPresentation else { return nil }
        if resume, !coordinator.resumeDeregistrationPresentation(lease) { state = .init(); state.error = "compliance.unavailable"; return nil }
        return coordinator.captureDeregistrationIntent(lease)
    }
    func pauseCancellation() {
        guard let lease = cancellationPresentation else { return }
        coordinator.pauseDeregistrationPresentation(lease); state = .init()
    }
    func marketingRead(resume: Bool = false) -> AccountMarketingReadIntent? {
        guard !ended, !Task.isCancelled, let lease = marketingPresentation else { return nil }
        if resume, !coordinator.resumeMarketingPresentation(lease) { state = .init(); state.error = "compliance.unavailable"; return nil }
        return coordinator.captureMarketingRead(lease)
    }
    func pauseMarketing() {
        guard let lease = marketingPresentation else { return }
        coordinator.pauseMarketingPresentation(lease); state = .init()
    }
    func endPresentation() {
        ended = true
        if cancellationPresentation != nil { pauseCancellation() }
        else if marketingPresentation != nil { pauseMarketing() }
        else { coordinator.invalidate() }
    }
    private var contractApplyRequestID = UUID().uuidString.lowercased()
    private var contractSMSSentAt: Date?
    /// MP wave2 3b68bd58 (deregister-flow.js): 重新发送 is disabled for 60 s after a send, on either lane.
    func smsResendLocked(at now: Date) -> Bool {
        if let sent = contractSMSSentAt, now.timeIntervalSince(sent) < 60 { return true }
        return coordinator.smsResendLocked(at: now)
    }
    private var contractSMSCode: String?

    func rememberContractCode(_ code: String) { contractSMSCode = code }

    /// r8 B-DR-04b (MP utils/deregister-flow.js:137-176): the notice step runs the read-only precheck on entry, so
    /// blockers show before 我已阅读并理解注销后果. Nothing is recorded; the agreed precheck still runs on 下一步.
    @Published private(set) var entryPrecheck: AccountPublishMPContract.DeregisterPrecheck?
    @Published private(set) var entryPrecheckLoading = false
    func entryPrecheckOnContract() async {
        guard AccountPublishContractLane.isInstalled, let baseURL = AccountPublishContractLane.baseURL, !entryPrecheckLoading else { return }
        entryPrecheckLoading = true
        defer { entryPrecheckLoading = false }
        guard let request = try? AccountPublishMPContract.deregisterPrecheckRequest(baseURL: baseURL, token: AccountPublishContractLane.token),
              let (data, _) = try? await AccountPublishContractLane.send(request) else { return }
        entryPrecheck = AccountPublishMPContract.deregisterPrecheck(from: data)
    }
    var entryBlockers: [String] { entryPrecheck?.blockers.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty } ?? [] }

    func precheckOnContract(documentRead: Bool, explicitAgreement: Bool, expectedConsentVersion: String?, intent: AccountDeregistrationIntent) async {
        guard AccountPublishContractLane.isInstalled else {
            await coordinator.precheckAndAgree(documentRead: documentRead, explicitAgreement: explicitAgreement, expectedConsentVersion: expectedConsentVersion, recordConsent: false, intent: intent)
            return
        }
        guard let baseURL = AccountPublishContractLane.baseURL, coordinator.beginContractWrite(intent: intent) else { return }
        defer { coordinator.endContractWrite() }
        do {
            let request = try AccountPublishMPContract.deregisterPrecheckRequest(baseURL: baseURL, token: AccountPublishContractLane.token)
            let (data, _) = try await AccountPublishContractLane.send(request)
            guard let precheck = AccountPublishMPContract.deregisterPrecheck(from: data) else { return }
            coordinator.adoptContractPrecheck(precheck, documentRead: documentRead, explicitAgreement: explicitAgreement, intent: intent)
        } catch {}
    }

    func sendBoundSMSOnContract(intent: AccountDeregistrationIntent) async {
        guard AccountPublishContractLane.isInstalled else {
            await coordinator.sendBoundPhoneSMS(explicitlyRequested: true, intent: intent)
            return
        }
        if smsResendLocked(at: Date()) { return }
        guard coordinator.beginContractWrite(intent: intent) else { return }
        defer { coordinator.endContractWrite() }
        do {
            let (data, _) = try await AccountPublishContractLane.userInfo()
            guard let phone = AccountPublishMPContract.deregisterPhone(from: data) else {
                coordinator.adoptContractBoundSMS(phone: nil, intent: intent)
                return
            }
            guard let baseURL = AccountPublishContractLane.baseURL else { return }
            let request = try AccountPublishMPContract.smsSendRequest(baseURL: baseURL, phone: phone, token: AccountPublishContractLane.token)
            _ = try await AccountPublishContractLane.send(request)
            contractSMSSentAt = Date()
            coordinator.adoptContractBoundSMS(phone: phone, now: contractSMSSentAt ?? Date(), intent: intent)
        } catch {}
    }

    func applyOnContract(recordNoticeConsent: Bool, expectedConsentVersion: String?, intent: AccountDeregistrationIntent) async {
        guard AccountPublishContractLane.isInstalled else {
            await coordinator.apply(explicitlyConfirmed: true, recordNoticeConsent: recordNoticeConsent, expectedConsentVersion: expectedConsentVersion, intent: intent)
            return
        }
        guard coordinator.beginContractWrite(intent: intent) else { return }
        defer { coordinator.endContractWrite() }
        // P0-6: an APPLE account sends its fresh Sign in with Apple proof (identityToken / authorizationCode), never an SMS code.
        let appleProof = coordinator.reviewedAppleProof
        let smsCode: String? = appleProof == nil ? contractSMSCode : nil
        let consented = await coordinator.prepareContractApplyConsent(recordNoticeConsent: recordNoticeConsent, expectedConsentVersion: expectedConsentVersion, intent: intent)
        guard consented, let baseURL = AccountPublishContractLane.baseURL else { return }
        do {
            let request = try AccountPublishMPContract.deregisterApplyRequest(baseURL: baseURL, requestID: contractApplyRequestID, smsCode: smsCode,
                appleProof: appleProof, token: AccountPublishContractLane.token)
            let (data, _) = try await AccountPublishContractLane.send(request)
            let outcome = AccountPublishMPContract.deregisterApply(from: data)
            let refusal = AccountPublishMPContract.deregisterApplyRefusal(from: data)
            if outcome == nil, refusal != nil { contractApplyRequestID = UUID().uuidString.lowercased() }
            await coordinator.adoptContractApply(outcome, refusal: refusal, intent: intent)
        } catch {
            await coordinator.adoptContractApply(nil, intent: intent)
        }
    }

    func cancelOnContract(intent: AccountDeregistrationIntent) async {
        guard AccountPublishContractLane.isInstalled else {
            await coordinator.cancel(explicitlyConfirmed: true, intent: intent)
            return
        }
        guard let baseURL = AccountPublishContractLane.baseURL, coordinator.beginContractWrite(intent: intent) else { return }
        defer { coordinator.endContractWrite() }
        do {
            let request = try AccountPublishMPContract.deregisterCancelRequest(baseURL: baseURL, token: AccountPublishContractLane.token)
            let (data, _) = try await AccountPublishContractLane.send(request)
            coordinator.adoptContractCancel(cancelled: AccountPublishMPContract.deregisterCancel(from: data) == "CANCELLED", intent: intent)
        } catch {
            coordinator.adoptContractCancel(cancelled: false, intent: intent)
        }
    }
}
/// Add to Settings Form with an injected coordinator; sheet dismissal never retries a write.
@MainActor struct AccountComplianceSettingsSection: View {
    let makeCoordinator: () -> AccountComplianceCoordinator
    let market: RegionalMarket?
    let legalReader: any SettingsLegalReading
    var showsNPCChatDataEntry = true
    /// r11 B-SZ-10: SettingsView shows 营销消息与优惠券 on its own, right after AI 对话记录 (MP shezhi.wxml:21-22).
    var showsMarketingEntry = true
    /// mp-settings r3: Settings opens 漫游定位 from 隐私与定位 (MP privacy-sheet), so the MP-ordered page hides this row.
    var showsRoamEntry = true
    @State private var selected: ComplianceDestination?
    private var listedDestinations: [ComplianceDestination] {
        ComplianceDestination.allCases.filter { $0 != .cancellation && (showsMarketingEntry || $0 != .marketing) && (showsRoamEntry || $0 != .roam) }
    }
    @State private var npcChatData: NPCChatDataPresentation?
    var body: some View {
        if !listedDestinations.isEmpty || showsNPCChatDataEntry {
        Section {
            ForEach(listedDestinations) { destination in
                if destination == .marketing {
                    NavigationLink {
                        AccountComplianceSheet(coordinator: makeCoordinator(), destination: destination,
                            market: market, legalReader: legalReader, showsCloseButton: false)
                    } label: {
                        // MP shezhi 营销消息与优惠券 = icon_lc_ticket.
                        Label { Text(LocalizedStringKey(destination.title)) } icon: { AccountPublishMPGlyph(MPAsset.FeatureIcon.iconLcTicket) }
                            .environment(\.settingsTileTint, SettingsTint.orange)
                    }
                    .accessibilityIdentifier("compliance.open.\(destination.rawValue)")
                } else {
                    Button { selected = destination } label: {
                        HStack { Label(LocalizedStringKey(destination.title), systemImage: "location.fill").environment(\.settingsTileTint, SettingsTint.green)
                            Spacer(minLength: 0); Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary).accessibilityHidden(true) }
                    }
                    .foregroundStyle(.primary)
                    .accessibilityIdentifier("compliance.open.\(destination.rawValue)")
                }
            }
            if showsNPCChatDataEntry {
                Button { npcChatData = .init(coordinator: makeCoordinator().makeNPCChatDataCoordinator()) } label: {
                    Label { Text("npcData.title") } icon: { AccountPublishMPGlyph(MPAsset.FeatureIcon.iconLcMessageSquareText) }
                        .environment(\.settingsTileTint, SettingsTint.indigo)
                }
                .foregroundStyle(.primary)
                .accessibilityIdentifier("npcData.open")
            }
        } header: { Text("compliance.title") } footer: { Text("settings.privacy.footer") }
        }
        // Destructive row: its own section, red, with the consequence stated underneath.
        Section {
            Button(role: .destructive) { selected = .cancellation } label: {
                Label { Text("settings.deregister.row").foregroundStyle(CYColor.dangerText) } // MP shezhi.wxml:34 账号注销
                    icon: { AccountPublishMPGlyph(MPAsset.FeatureIcon.iconLcUserRoundX) }
                    .environment(\.settingsTileTint, SettingsTint.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityIdentifier("compliance.open.\(ComplianceDestination.cancellation.rawValue)")
        } footer: { Text("settings.danger.footer") }
        .cySheet(item: $selected) { destination in Group {
            NavigationStack {
                AccountComplianceSheet(coordinator: makeCoordinator(), destination: destination, market: market, legalReader: legalReader)
            }
        }
        .cySheet(detents: [.large])
        }
        .cySheet(item: $npcChatData) { presentation in Group { NPCChatDataView(coordinator: presentation.coordinator) }.cySheet(detents: [.large]) }
    }
}
/// r11 B-SZ-10: the 营销消息与优惠券 row on its own, so Settings can place it where MP shezhi.wxml:21-22 does
/// (after AI 对话记录, before 帖文处置与申诉). Same destination and id as the row in `AccountComplianceSettingsSection`.
@MainActor struct AccountComplianceMarketingSettingsEntry: View {
    let coordinator: AccountComplianceCoordinator?
    let market: RegionalMarket?
    var legalReader: any SettingsLegalReading = SettingsBundledLegalReader()
    var body: some View {
        if let coordinator {
        SettingsEntrySection {
            NavigationLink {
                AccountComplianceSheet(coordinator: coordinator, destination: .marketing,
                    market: market, legalReader: legalReader, showsCloseButton: false)
            } label: {
                Label { Text(LocalizedStringKey(ComplianceDestination.marketing.title)) } icon: { AccountPublishMPGlyph(MPAsset.FeatureIcon.iconLcTicket) }
                    .environment(\.settingsTileTint, SettingsTint.orange)
            }
            .accessibilityIdentifier("compliance.open.\(ComplianceDestination.marketing.rawValue)")
        }
        }
    }
}
/// B-DR-07: the compliance sheet in its own navigation stack, shared by the Settings row and the Settings search result.
@MainActor struct AccountComplianceSheetStack: View {
    let coordinator: AccountComplianceCoordinator
    let destination: ComplianceDestination
    let market: RegionalMarket?
    let legalReader: any SettingsLegalReading
    var body: some View {
        NavigationStack {
            AccountComplianceSheet(coordinator: coordinator, destination: destination, market: market, legalReader: legalReader)
        }
    }
}
enum ComplianceDestination: String, CaseIterable, Identifiable {
    case roam, marketing, cancellation
    var id: String { rawValue }
    var title: String { "compliance.\(rawValue)" }
}
@MainActor struct AccountComplianceSheet: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.locale) private var locale
    @Environment(\.offlineWriteSession) private var offlineWriteSession
    @StateObject private var model: ComplianceViewModel
    let destination: ComplianceDestination
    let market: RegionalMarket?
    let legalReader: any SettingsLegalReading
    let showsCloseButton: Bool
    @Environment(\.dismiss) private var dismiss
    @State private var agreement = false
    /// a11y-dt r3: the initial grows with Dynamic Type. 44 pt is the live 88rpx circle.
    @ScaledMetric(relativeTo: .body) private var merchantMarkSide: CGFloat = 44
    @State private var document: SettingsLegalDocument?
    /// scene-settings-deregister opens 《账号注销须知》 in a sheet; the card itself stays the one-line consequence.
    @State private var showCancellationNotice = false
    @State private var code = ""
    /// The cancellation lease was paused by a trip to the background (not a brief `.inactive`).
    @State private var cancellationPaused = false
    @State private var cancelReview = false
    @State private var cancelIntent: AccountDeregistrationIntent?
    @State private var marketingChange: ComplianceMarketingReview?
    @State private var toastMessage: LocalizedStringKey?
    @State private var toastTone: CYToastTone = .info
    init(coordinator: AccountComplianceCoordinator, destination: ComplianceDestination, market: RegionalMarket?, legalReader: any SettingsLegalReading, showsCloseButton: Bool = true) {
        _model = StateObject(wrappedValue: ComplianceViewModel(coordinator, isDeregistration: destination == .cancellation, isMarketing: destination == .marketing)); self.destination = destination; self.market = market; self.legalReader = legalReader
        self.showsCloseButton = showsCloseButton
    }
#if DEBUG
    /// Design fixtures only: mounts this real view on a view model whose state was stubbed by the host.
    private(set) var designMode = false
    init(designModel: ComplianceViewModel, destination: ComplianceDestination, market: RegionalMarket?, legalReader: any SettingsLegalReading,
         document: SettingsLegalDocument? = nil) {
        _model = StateObject(wrappedValue: designModel); self.destination = destination; self.market = market; self.legalReader = legalReader
        showsCloseButton = false; designMode = true; _document = State(initialValue: document)
    }
#endif
    var body: some View {
        Form {
            Group {
                // pages/deregister/index and pages/shezhi/marketing/index are shells: a nav title and the scene.
                // The cancellation scene has no intro and no 1/3 progress. Roam still uses the header.
                if destination == .roam {
                    Section {
                        ComplianceHeader(destination: destination, step: model.state.step)
                    }
                    if model.state.busy {
                        CYSkeleton(variant: .formSection, label: "compliance.loading")
                            .accessibilityIdentifier("compliance.loading").listRowBackground(Color.clear)
                    }
                }
                if showsSceneSkeleton {
                    // First read only. marketing-consent replaces the list with 正在加载…; the cancellation scene
                    // uses cy-empty kind=loading 正在核验注销条件. A later save keeps the list (switches disabled).
                    CYSkeleton(variant: .formSection, label: destination == .cancellation ? "fixr3.deregister.loading" : destination == .marketing ? "g8.marketing.loading" : "compliance.loading")
                        .accessibilityIdentifier("compliance.loading").listRowBackground(Color.clear)
                } else {
                    if showsSceneLoader {
                        // A later cancellation read over a known status. SMS send names itself 发送中… on the button.
                        ProgressView { Text("compliance.loading") }
                            .frame(maxWidth: .infinity)
                            .accessibilityIdentifier("compliance.loading").listRowBackground(Color.clear)
                    }
                    // B-DR-03: the missing-bound-phone message shows inline under 获取验证码, not twice.
                    if let error = model.state.error, error != DeregistrationBoundPhone.missingMessage {
                        if destination == .cancellation {
                            // scene-settings-deregister cy-error: 注销条件核验失败 replaces the card when status
                            // never arrived; 验证码没有发送 / 注销申请没有提交 / 撤销没有完成 sit on the card.
                            cancellationIssue(error)
                        } else if destination == .marketing, !model.state.marketingLoaded {
                            // marketing-consent wx:elif state === 'error': 营销同意状态加载失败 · sub · 重试 replaces the list.
                            marketingIssue(error)
                        } else if destination != .marketing {
                            Text(LocalizedStringKey(error), tableName: error == "compliance.impactChanged" ? "AccountDeregistrationPresentation" : nil)
                                .foregroundStyle(CYColor.dangerText).accessibilityIdentifier("compliance.error")
                        }
                    }
                    if showsSceneBody {
                        switch destination {
                        case .cancellation: cancellation
                        case .roam: roam
                        case .marketing: marketing
                        }
                    }
                }
            }
            .listRowBackground(CYDS.Tone.card)
            // vf 12-11 scene-settings-deregister `.deregister-card`: one card, no row hairlines (spacing only).
            .listRowSeparator(destination == .cancellation ? .hidden : .automatic)
        }
        .scrollContentBackground(.hidden)
        .cyLiquidCanvas()
        .cyTransparentEdgeNav()
        .themeDomain(.player)
        // B-MK-03 / B-DR-05 (T&C §2): one inline system title, pushed or in its sheet's navigation stack;
        // the in-content 34 pt title is gone.
        .cyPageTitle(String.LocalizationValue(destination.title))
        .toolbar {
            if showsCloseButton {
                ToolbarItem(placement: .cancellationAction) {
                    Button("compliance.close") { code = ""; dismiss() }
                }
            }
        }
        .disabled(model.state.busy)
        .interactiveDismissDisabled(model.state.busy)
        .task {
            if destination == .marketing, scenePhase == .active,
               let intent = model.marketingRead(resume: true) { await model.coordinator.loadMarketing(intent: intent) }
            if destination == .cancellation, scenePhase == .active {
                if let intent = model.cancellationIntent(resume: true) { await loadCancellation(intent) }
                else { model.coordinator.noteSignedOut() }
            }
        }
        .onDisappear {
            code = ""; agreement = false; showCancellationNotice = false; cancelReview = false; cancelIntent = nil
            marketingChange = nil
            model.endPresentation()
        }
        .onChange(of: model.coordinator.deregistrationOriginalRevision) { _, _ in
            guard destination == .cancellation else { return }
            code = ""; agreement = false; showCancellationNotice = false; cancelReview = false; cancelIntent = nil
            model.pauseCancellation()
        }
        .onChange(of: model.coordinator.marketingOriginalRevision) { _, _ in
            guard destination == .marketing else { return }
            marketingChange = nil; model.pauseMarketing()
        }
        .onChange(of: scenePhase) { _, phase in
            if destination == .marketing {
                marketingChange = nil
                if phase != .active { model.pauseMarketing() }
                else if let intent = model.marketingRead(resume: true) { Task { await model.coordinator.loadMarketing(intent: intent) } }
                return
            }
            guard destination == .cancellation else { return }
            // MP wave2 9cedea3e: a brief interruption (notification banner, Control Center, the keyboard's one-time
            // code from Messages) keeps the typed code, the consent tick and the in-flight SMS. Only a real trip to the
            // background pauses the lease-bound flow (fail-closed) and re-reads on return.
            if phase == .inactive { return }
            if phase == .active, !cancellationPaused { return }
            code = ""; agreement = false; showCancellationNotice = false; cancelReview = false; cancelIntent = nil
            if phase == .background { cancellationPaused = true; model.pauseCancellation() }
            else if let intent = model.cancellationIntent(resume: true) { cancellationPaused = false; Task { await loadCancellation(intent) } }
            else { cancellationPaused = false; model.coordinator.noteSignedOut() }
        }
        .cySheet(isPresented: $cancelReview) {
            if let intent = cancelIntent {
                MemberDeregistrationCancelConfirmSheet {
                    cancelReview = false
                    cancelIntent = nil
                    Task { await model.cancelOnContract(intent: intent) }
                }
                .themeDomain(.player)
            }
        }
        .onChange(of: cancelReview) { _, visible in if !visible { cancelIntent = nil } }
        .cySheet(isPresented: $showCancellationNotice) {
            NavigationStack {
                Form {
                    Section { cancellationNoticeDocument }
                }
                .scrollContentBackground(.hidden)
                .cyLiquidCanvas()
                .cyPageTitle(verbatim: document?.title ?? "")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("compliance.close") { showCancellationNotice = false }
                    }
                }
            }
            .themeDomain(.player)
            .cySheet(detents: [.large])
        }
        .cyToast(message: $toastMessage, tone: toastTone)
    }
    /// The cancellation flow's one white primary (§5): 预检 (notice), 下一步 (verify) or 登录 (fresh login) — one per
    /// step, so only one is ever on screen. The key doubles as the accessibility identifier.
    private func stepPrimary(_ key: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { Text(LocalizedStringKey(key)) }
            .buttonStyle(.cy(.primary))
            .accessibilityIdentifier(key)
    }
    /// marketing-consent `state === 'loading'` and the cancellation scene's first 正在核验注销条件.
    /// A marketing save leaves `marketingLoaded` true, so the merchant groups stay on screen.
    private var showsSceneSkeleton: Bool {
        switch destination {
        case .marketing:
            return model.state.busy && !model.state.marketingLoaded
        case .cancellation:
            return model.state.busy && model.state.status == nil
        case .roam:
            return false
        }
    }
    /// A later cancellation read over a card that is already on screen. SMS send uses 发送中… on the button.
    private var showsSceneLoader: Bool {
        guard model.state.busy, !showsSceneSkeleton, destination == .cancellation else { return false }
        return model.state.step != .verify
    }
    /// Load-failure and signed-out empties replace the card (`wx:elif`), they do not sit above it.
    private var showsSceneBody: Bool {
        if destination == .cancellation, let error = model.state.error, error != DeregistrationBoundPhone.missingMessage, model.state.status == nil {
            return false
        }
        if destination == .marketing, model.state.error != nil, !model.state.marketingLoaded {
            return false
        }
        return true
    }
    private var designModeAllowsToggles: Bool {
#if DEBUG
        return designMode
#else
        return false
#endif
    }
    private func loadCancellation(_ intent: AccountDeregistrationIntent) async {
        guard model.coordinator.isCurrentDeregistrationIntent(intent) else { return }
        let availability = try? await legalReader.document(type: .cancellationNotice, market: market)
        guard model.coordinator.isCurrentDeregistrationIntent(intent), scenePhase == .active else { return }
        if case .sourceDocument(let value)? = availability { document = value } else { document = nil }
        await model.coordinator.load(intent: intent)
    }
    private var cancellationIssueTitle: LocalizedStringKey {
        if model.state.status == nil { return "fixr3.deregister.readFailed" }
        switch model.state.step {
        case .verify: return model.state.status?.verifiesWithApple == true ? "compliance.apple.failedTitle" : "fixr3.deregister.smsFailed"
        case .review: return "fixr3.deregister.applyFailed"
        case .pending: return "fixr3.deregister.cancelFailed"
        default: return "fixr3.deregister.readFailed"
        }
    }
    private var cancellationIssueRetry: (() -> Void)? {
        if model.state.status == nil { return { requestCancellationRead() } }
        switch model.state.step {
        case .verify:
            // The Apple button below is the retry for an APPLE account.
            if model.state.status?.verifiesWithApple == true { return nil }
            return {
                guard let intent = model.cancellationIntent() else { return }
                Task { await model.sendBoundSMSOnContract(intent: intent) }
            }
        case .pending:
            return {
                cancelIntent = model.cancellationIntent()
                cancelReview = cancelIntent != nil
            }
        case .review:
            return nil
        default:
            return { requestCancellationRead() }
        }
    }
    /// P0-6: hands the fresh Apple credential to the coordinator, which moves to the review step.
    private func appleCredentialReceived(token: String, authorizationCode: String?) {
        guard let intent = model.cancellationIntent() else { return }
        model.coordinator.prepareAppleReview(identityToken: token, authorizationCode: authorizationCode, intent: intent)
    }
    @ViewBuilder private func cancellationIssue(_ error: String) -> some View {
        ContentUnavailableView {
            Label { Text(cancellationIssueTitle) } icon: { Image(systemName: "exclamationmark.triangle") }
        } description: {
            Text(LocalizedStringKey(error), tableName: error == "compliance.impactChanged" ? "AccountDeregistrationPresentation" : nil)
                .accessibilityIdentifier("compliance.error")
        } actions: { CYStateActions {
            if let retry = cancellationIssueRetry {
                Button(action: retry) { Text("fixr3.common.retry") }
                    .buttonStyle(.cy(.secondary))
                    .accessibilityIdentifier("compliance.error.retry")
            }
        } }
    }
    private var marketingIssueTitle: String {
        model.state.marketingLoaded
            ? locale.pick("营销同意状态未更新", "Marketing consent wasn't updated")
            : locale.pick("营销同意状态加载失败", "Couldn't load marketing consent")
    }
    @ViewBuilder private func marketingIssue(_ error: String) -> some View {
        ContentUnavailableView {
            Label { Text(verbatim: marketingIssueTitle) } icon: { Image(systemName: "wifi.exclamationmark") }
        } description: {
            Text(LocalizedStringKey(error))
                .accessibilityIdentifier("compliance.error")
        } actions: { CYStateActions {
            if !model.state.marketingLoaded {
                Button(action: retryMarketingRead) { Text("fixr3.common.retry") }
                    .buttonStyle(.cy(.secondary))
                    .accessibilityIdentifier("compliance.error.retry")
            }
        } }
    }
    private func retryMarketingRead() {
        guard scenePhase == .active, let intent = model.marketingRead() else { return }
        marketingChange = nil
        Task { await model.coordinator.loadMarketing(intent: intent) }
    }
    private func requestCancellationRead() {
        guard destination == .cancellation, scenePhase == .active else { return }
        guard let intent = model.cancellationIntent() else {
            model.coordinator.noteSignedOut()
            return
        }
        cancelReview = false; cancelIntent = nil
        Task { await loadCancellation(intent) }
    }
    @ViewBuilder private var cancellation: some View {
        if cancellationSceneIsCard, let request = model.state.originalApplicationRequestID {
            Section {
                // B-DR-01: the request id is support detail, folded under 详情.
                DisclosureGroup {
                    (Text("c08.display.43", tableName: "AccountDeregistrationPresentation") + Text(verbatim: request)).font(.subheadline).textSelection(.enabled)
                } label: { Text("compliance.details").font(.subheadline) }
                if let receipt = model.state.originalApplication {
                    Text(receipt.outcome)
                    if receipt.reason == "ACCOUNT_IMPACT_CHANGED_REFRESH_AND_CONFIRM" { Text("c08.display.37", tableName: "AccountDeregistrationPresentation") }
                    if let impact = receipt.impactAtConfirmation { AccountDeregistrationImpactSection(impact: impact) }
                    if receipt.accepted {
                        Text("c08.display.44", tableName: "AccountDeregistrationPresentation")
                        if let applicationID = receipt.applicationId {
                            Text("c08.display.45", tableName: "AccountDeregistrationPresentation") + Text(verbatim: String(applicationID))
                        }
                    } else if receipt.settled {
                        Text("c08.display.38", tableName: "AccountDeregistrationPresentation")
                    } else { Text("c08.display.39", tableName: "AccountDeregistrationPresentation") }
                } else { Text("c08.display.40", tableName: "AccountDeregistrationPresentation") }
            } header: { Text("c08.display.36", tableName: "AccountDeregistrationPresentation") }
        }
        if let status = model.state.status, cancellationSceneIsCard, let impact = status.impact {
            // The scene paints no impact list. A list the server actually sent still shows; nil shows nothing.
            AccountDeregistrationImpactSection(impact: impact)
        }
        switch model.state.step {
        case .idle: EmptyView()
        case .blocked:
            // B-DR-02 (MP BLOCKED card): 暂时无法注销, 「请先处理以下事项：」, one row per blocker, and
            // 「我已处理，重新检查」 in place of the generic refresh.
            blockedCard(model.state.status?.blockers ?? [], rowIdentifier: "compliance.blocker",
                        recheckIdentifier: "compliance.blocked.recheck") { requestCancellationRead() }
        case .notice:
            if model.state.status?.cancellationConfirmed == true {
                Text("compliance.cancellationConfirmed", tableName: "AccountDeregistrationPresentation").accessibilityIdentifier("compliance.cancellationConfirmed")
            }
            Group {
                if !model.entryBlockers.isEmpty {
                    // r8 B-DR-04b: blockers from the entry precheck replace the eligible card (MP BLOCKED card).
                    blockedCard(model.entryBlockers, rowIdentifier: "compliance.entryBlocker",
                                recheckIdentifier: "compliance.entryBlocked.recheck", recheckDisabled: model.entryPrecheckLoading) {
                        Task { await model.entryPrecheckOnContract() }
                    }
                } else {
                    Section {
                        // ELIGIBLE card: one consequence sentence, then the notice sheet. The full text is not inlined.
                        eligibleSceneLead
                        if document != nil {
                            // Source content stays exact; availability is not release approval.
                            // MP `.deregister-check`: a checkbox + 我已阅读并理解注销后果 (label size, 88rpx row).
                            Button { agreement.toggle() } label: {
                                HStack(spacing: CYDS.Space.x2) {
                                    Image(systemName: agreement ? "checkmark.square.fill" : "square")
                                        .font(.body.weight(.medium))
                                        .foregroundStyle(agreement ? CYDS.Tone.text : CYDS.Tone.text2)
                                        .accessibilityHidden(true)
                                    Text("fixr3.deregister.agreeNotice")
                                        .cyText(.label)
                                        .foregroundStyle(CYDS.Tone.text)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                .frame(maxWidth: .infinity, minHeight: CYDS.Size.touch, alignment: .leading)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .disabled(!model.state.localCancellationConsent.allowsNewConsent)
                            .accessibilityAddTraits(.isToggle)
                            .accessibilityValue(agreement ? Text("fixr9.ap.consent.checked") : Text("fixr9.ap.consent.unchecked"))
                            .accessibilityIdentifier("compliance.agreeNotice")
                        } else { Text("compliance.legalMissing") }
                        stepPrimary("compliance.precheck") {
                            guard let intent = model.cancellationIntent() else { return }
                            let displayedVersion = document?.version
                            let documentWasRead = document != nil
                            let explicitlyAgreed = agreement
                            // B-DR-04: the notice step only reads the precheck; AGREE is recorded in apply(), after SMS (MP order).
                            Task { await model.precheckOnContract(documentRead: documentWasRead, explicitAgreement: explicitlyAgreed, expectedConsentVersion: displayedVersion, intent: intent) }
                        }
                        .disabled(document?.version.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty != false
                            || !agreement || !model.state.localCancellationConsent.allowsNewConsent)
                    }
                }
            }
            .task { await model.entryPrecheckOnContract() }
        case .verify where model.state.status?.verifiesWithApple == true:
            Section { eligibleSceneLead }
            DeregistrationAppleReauthSection(busy: model.state.busy, enabled: model.state.localCancellationConsent.allowsNewConsent,
                onCredential: { token, authorizationCode in appleCredentialReceived(token: token, authorizationCode: authorizationCode) },
                onFailure: { cancelled in model.coordinator.noteAppleReauthFailed(cancelled: cancelled) })
        case .verify:
            Section {
                eligibleSceneLead
                // MP ELIGIBLE card order: the 短信验证码 row (code + 获取验证码 at its end), then the inline status under it.
                // Liquid Dark: the 3-dash-3 code cells (std-api CYCodeField) instead of a bare TextField.
                // vf 12-11 `.deregister-code-row`: one 88rpx row on action-secondary, radius-md, padding 0 space-3 —
                // the 短信验证码 input, then the underlined 获取验证码 text at its end.
                // B-DR-03 (MP deregister-flow sendSms): the code goes to the account's bound phone, read from
                // `/api/user/info`; there is no number field. Core blocks a second send for 60 seconds.
                // The button reads 发送中… / 重新发送 / 获取验证码, and stays greyed out for 60 s with no countdown.
                HStack(spacing: 0) {
                    TextField("fixr3.deregister.code", text: $code)
                        .cyText(.body)
                        .foregroundStyle(CYDS.Tone.text)
                        .keyboardType(.numberPad)
                        .textContentType(.oneTimeCode)
                        .frame(maxWidth: .infinity, minHeight: CYDS.Size.touch)
                        .accessibilityIdentifier("compliance.code")
                        .onChange(of: code) { _, value in
                            let digits = String(value.filter(\.isNumber).prefix(6))
                            if digits != value { code = digits }
                        }
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        smsSendButton(locked: model.state.busy || !model.state.localCancellationConsent.allowsNewConsent
                                      || model.smsResendLocked(at: context.date))
                    }
                    .fixedSize(horizontal: true, vertical: false)
                }
                .padding(.horizontal, CYDS.Space.x3)
                .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
                if model.state.error == DeregistrationBoundPhone.missingMessage {
                    Text("deregister.sms.bindPhone").cyText(.label).foregroundStyle(CYColor.dangerText)
                        .accessibilityIdentifier("compliance.boundPhoneMissing")
                } else if let notice = model.state.smsNotice, model.state.smsSent {
                    Text(verbatim: notice).cyText(.label).foregroundStyle(CYColor.successText)
                        .accessibilityIdentifier("compliance.smsSent")
                } else if model.state.smsSent { Text("compliance.smsSent").cyText(.label).foregroundStyle(CYColor.successText) }
                stepPrimary("compliance.review") {
                    guard model.cancellationIntent() != nil else { return }
                    model.rememberContractCode(code)
                    model.coordinator.prepareReview(code: code); code = ""
                }
                .disabled(!model.state.smsSent || !model.state.localCancellationConsent.allowsNewConsent)
            }
        case .verificationUnavailable:
            Section { eligibleSceneLead }
            DeregistrationVerificationUnavailableSection(method: model.state.status?.verificationMethod) { requestCancellationRead() }
        case .review:
            Section {
                eligibleSceneLead
                Label { Text("compliance.reviewWarning").fixedSize(horizontal: false, vertical: true) } icon: { Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(CYColor.warningText) }
                    .accessibilityIdentifier("compliance.reviewWarning")
                Text("c08.display.42", tableName: "AccountDeregistrationPresentation").font(.subheadline).foregroundStyle(.secondary)
                if let impact = model.state.status?.impact, impact.confirmable {
                    AccountDeregistrationImpactConfirmation(revision: impact.revision) {
                        guard let intent = model.cancellationIntent() else { return }; code = ""
                        let displayedVersion = document?.version
                        Task { await model.applyOnContract(recordNoticeConsent: true, expectedConsentVersion: displayedVersion, intent: intent) }
                    }.id(impact.revision).disabled(!model.state.localCancellationConsent.allowsNewConsent)
                } else if model.coordinator.deregistrationOriginalRevision == nil {
                    Button("fixr3.deregister.confirmApply", role: .destructive) {
                        guard let intent = model.cancellationIntent() else { return }; code = ""
                        let displayedVersion = document?.version
                        Task { await model.applyOnContract(recordNoticeConsent: true, expectedConsentVersion: displayedVersion, intent: intent) }
                    }
                    .buttonStyle(.cy(.destructive))
                    .disabled(!model.state.localCancellationConsent.allowsNewConsent)
                    .accessibilityIdentifier("compliance.confirmApply")
                }
                Button("compliance.back") {
                    guard model.cancellationIntent() != nil else { return }
                    model.coordinator.backToVerification()
                }
                .buttonStyle(.cy(.link))
            }
        case .pending:
            // MP PENDING card: 注销申请已提交, the cooling-off sentence, the (formatted) time line, then the
            // secondary 撤销注销申请 (its cancel error sits on the card via `cancellationIssue`).
            Section {
                // vf 12-11 `.deregister-title` (font-title, 700) → `.deregister-copy` (body, text-body).
                Text("compliance.pending.submitted").cyText(.sectionTitle, weight: .bold).foregroundStyle(CYDS.Tone.text)
                    .accessibilityIdentifier("compliance.pending.submitted")
                pendingCoolingOffCopy.cyText(.body).foregroundStyle(CYDS.Tone.text2).accessibilityIdentifier("compliance.pending")
                if let status = model.state.status {
                    DeregistrationExecuteAfterRow(raw: status.executeAfter, coolingOffEnded: model.coordinator.coolingOffHasPassed(now: Date()))
                }
                pendingWithdrawButton
            }
        case .completed: Text("compliance.completed", tableName: "AccountDeregistrationPresentation").accessibilityIdentifier("compliance.completed")
        case .freshLogin:
            // LOGIN_REQUIRED: title, empty sub, 登录. Close this sheet, then open sign-in.
            ContentUnavailableView {
                Label { Text("fixr3.deregister.signedOut").accessibilityIdentifier("compliance.freshLogin") } icon: { Image(systemName: "person.crop.circle") }
            } description: {
                EmptyView()
            } actions: { CYStateActions {
                stepPrimary("compliance.signIn") {
                    dismiss()
                    PlayerJourneySignInBridge.shared.request()
                }
            } }
        case .denied:
            // DENIED: title, empty sub, 刷新 (loginToRead reloads the status).
            ContentUnavailableView {
                Label { Text("compliance.denied.identity").accessibilityIdentifier("compliance.denied") } icon: { Image(systemName: "person.crop.circle.badge.exclamationmark") }
            } description: {
                EmptyView()
            } actions: { CYStateActions {
                Button { requestCancellationRead() } label: { Text("compliance.denied.detail") }
                    .buttonStyle(.cy(.secondary))
                    .accessibilityIdentifier("compliance.denied.refresh")
            } }
        case .unknown:
            // wx:else cy-error: 账号状态待确认 + 重试. Not the longer unconfirmed-outcome sentence.
            ContentUnavailableView {
                Label { Text("compliance.status.unconfirmed").accessibilityIdentifier("compliance.unknown") } icon: { Image(systemName: "questionmark.circle") }
            } description: {
                EmptyView()
            } actions: { CYStateActions {
                Button { requestCancellationRead() } label: { Text("fixr3.common.retry") }
                    .buttonStyle(.cy(.secondary))
                    .accessibilityIdentifier("compliance.status.unconfirmed.retry")
            } }
        }
        // The scene has no standing 刷新状态 row. Retry lives on the error, denied, unknown, and blocked cards.
        if cancellationSceneIsCard {
        // B-DR-01: the on-device consent record is support detail, folded under 详情 instead of a permanent section.
        Section {
            DisclosureGroup {
                Text(LocalizedStringKey(model.state.localCancellationConsent.messageKey), tableName: "AccountDeregistrationConsent")
                    .font(.subheadline).foregroundStyle(.secondary).accessibilityIdentifier("cancellationConsent.state")
                if let request = model.state.localCancellationConsent.requestID {
                    Text("cancellationConsent.request", tableName: "AccountDeregistrationConsent").font(.subheadline)
                    Text(verbatim: request).font(.subheadline).textSelection(.enabled)
                }
                Text("cancellationConsent.scope", tableName: "AccountDeregistrationConsent").font(.subheadline)
            } label: { Text("cancellationConsent.title", tableName: "AccountDeregistrationConsent").font(.subheadline) }
        }
        .accessibilityElement(children: .combine)
        }
    }
    /// LOGIN_REQUIRED, DENIED, and the unknown fallback replace the card. Everything else is a scene card.
    private var cancellationSceneIsCard: Bool {
        switch model.state.step {
        case .freshLogin, .denied, .unknown, .idle: return false
        default: return true
        }
    }
    /// ELIGIBLE card lead from scene-settings-deregister/index.wxml. The notice opens as a sheet.
    @ViewBuilder private var eligibleSceneLead: some View {
        // vf 12-11 `.deregister-copy`: body size, --cy-text-body, normal leading.
        Text("vfo.deregister.eligible.lead")
            .cyText(.body)
            .foregroundStyle(CYDS.Tone.text2)
            .fixedSize(horizontal: false, vertical: true)
        if document != nil {
            // `.deregister-link`: title colour + underline, 88rpx tall (not the blue text link).
            Button { showCancellationNotice = true } label: {
                Text("vfo.deregister.notice.link")
                    .cyText(.body)
                    .underline()
                    .foregroundStyle(CYDS.Tone.text)
                    .frame(maxWidth: .infinity, minHeight: CYDS.Size.touch, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("compliance.cancellationNotice")
        }
    }
    @ViewBuilder private var cancellationNoticeDocument: some View {
        if let document {
            Text(document.title).font(.headline).accessibilityAddTraits(.isHeader)
            Text(document.intro)
            ForEach(Array(document.sections.enumerated()), id: \.offset) { _, section in
                Text(section.heading).font(.headline).accessibilityAddTraits(.isHeader)
                Text(section.body)
            }
        }
    }
    @ViewBuilder private var smsSendLabel: some View {
        if model.state.busy {
            Text("admission.sending")
        } else if model.state.smsSent {
            Text("fixr3.deregister.resendSMS")
        } else {
            Text("fixr3.deregister.sendSMS")
        }
    }
    /// `.deregister-code-send`: underlined label-size text at the end of the code row; dimmed while locked (MP .58).
    private func smsSendButton(locked: Bool) -> some View {
        Button {
            guard let intent = model.cancellationIntent() else { return }
            Task { await model.sendBoundSMSOnContract(intent: intent) }
        } label: {
            smsSendLabel
                .cyText(.label)
                .underline()
                .foregroundStyle(locked ? CYDS.Tone.text3 : CYDS.Tone.text)
                .padding(.leading, CYDS.Space.x3)
                .frame(minHeight: CYDS.Size.touch)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(locked)
        .accessibilityIdentifier("compliance.sendSMS")
    }
    /// MP PENDING `cy-btn variant="secondary"` 撤销注销申请. The tier-1 confirm (`MemberDeregistrationCancelConfirmSheet`) follows.
    private var pendingWithdrawButton: some View {
        Button { cancelIntent = model.cancellationIntent(); cancelReview = cancelIntent != nil } label: {
            Text("compliance.withdrawCancellation")
        }
        .buttonStyle(.cy(.secondary))
        .accessibilityIdentifier("compliance.cancelApplication")
        .accessibilityLabel(Text("compliance.withdrawCancellation"))
        .accessibilityValue(Text("compliance.pending.submitted"))
        .accessibilityHint(Text(LocalizedStringKey(model.coordinator.coolingOffHasPassed(now: Date()) ? "compliance.pending.afterCoolingOff" : "compliance.pending.duringCoolingOff")))
    }
    /// scene-settings-deregister BLOCKED card: 暂时无法注销 (danger title inside the card), 请先处理以下事项：,
    /// one `· item` per blocker, then the secondary 我已处理，重新检查.
    private func blockedCard(_ blockers: [String], rowIdentifier: String, recheckIdentifier: String,
                             recheckDisabled: Bool = false, recheck: @escaping () -> Void) -> some View {
        Section {
            // vf 12-11 `.deregister-card--blocked`: centred; danger title (font-title, 700), body-size copy.
            Text("fixr3.deregister.blocked.title")
                .cyText(.sectionTitle, weight: .bold)
                .foregroundStyle(CYColor.dangerText)
                .frame(maxWidth: .infinity, alignment: .center)
                .accessibilityAddTraits(.isHeader)
            Text("fixr3.deregister.blocked.lead")
                .cyText(.body).foregroundStyle(CYDS.Tone.text2)
                .frame(maxWidth: .infinity, alignment: .center)
            ForEach(Array(blockers.enumerated()), id: \.offset) { _, blocker in
                Text(verbatim: "· " + blocker)
                    .cyText(.body).foregroundStyle(CYDS.Tone.text2)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .accessibilityIdentifier(rowIdentifier)
            }
            Button(action: recheck) { Text("fixr3.deregister.blocked.recheck") }
                .buttonStyle(.cy(.secondary))
                .disabled(recheckDisabled)
                .accessibilityIdentifier(recheckIdentifier)
        }
    }
    @ViewBuilder private var pendingCoolingOffCopy: some View {
        if model.coordinator.coolingOffHasPassed(now: Date()) {
            Text("compliance.pending.afterCoolingOff")
        } else {
            Text("compliance.pending.duringCoolingOff")
        }
    }
    private var roam: some View {
        Section {
            NavigationLink { SettingsLegalDocumentView(type: .privacyPolicy, market: UserMarketMemory.legalDocumentMarket(deployment: market), reader: legalReader) } label: { Text("compliance.readPrivacy") }
            Text("compliance.roamExplanation")
            // E2E-20261112 F3: offer Agree while the latest server row is not a current AGREE.
            if model.state.roamConsent == .notAgreed {
                Text("compliance.roamConsent.notAgreed").accessibilityIdentifier("compliance.roamConsent.notAgreed")
                Button("compliance.roamAgree") {
                    Task {
                        await SessionOfflineSyncModel.shared.performWriteOptIn(
                            environmentSession: offlineWriteSession.session,
                            routes: ["/api/compliance/consents"]
                        ) {
                            await model.coordinator.agreeRoam(explicitlyConfirmed: true)
                        }
                    }
                }
                    .accessibilityIdentifier("compliance.roamAgree")
            } else {
                if model.state.roamConsent == .agreed {
                    Text("compliance.roamConsent.agreed").accessibilityIdentifier("compliance.roamConsent.agreed")
                }
                Text(LocalizedStringKey("compliance.cleanup." + String(describing: model.state.roamCleanup)))
                // B-PV-06: a partial (server revoked, local cleanup pending) or failed withdrawal gets an inline row with 重试.
                if model.state.roamCleanup == .serverConfirmed || model.state.roamCleanup == .trackingStopped
                    || (model.state.error != nil && model.state.roamCleanup != .complete && model.state.roamConsent != .notAgreed) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Label { Text("fixr3.privacy.roam.incomplete") } icon: {
                            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(CYColor.warningText)
                        }
                        Spacer(minLength: 8)
                        Button { performRoamRevoke() } label: { Text("fixr3.common.retry") }
                            .buttonStyle(.cy(.link))
                            .accessibilityIdentifier("compliance.revoke.retry")
                    }
                    .accessibilityElement(children: .contain)
                }
                Button("compliance.revoke", role: .destructive) { performRoamRevoke() }
                    .disabled(model.state.roamCleanup == .complete).accessibilityIdentifier("compliance.revoke")
            }
        } footer: {
            // r10 N-16: queued consent writes show as the section footer (system), not a banner row.
            CYScreenOfflineWriteBanner(
                routes: ["/api/compliance/consents"],
                session: offlineWriteSession.session
            )
        }
        .task { if model.state.roamConsent == .unknown { await model.coordinator.loadRoamConsent() } }
    }
    private func performRoamRevoke() {
        let previous = model.state.roamCleanup
        Task {
            await SessionOfflineSyncModel.shared.performWriteOptIn(
                environmentSession: offlineWriteSession.session,
                routes: ["/api/compliance/consents"]
            ) {
                await model.coordinator.revokeRoam(explicitlyConfirmed: true)
            }
            switch RoamConsentWithdrawalFeedback.evaluate(
                previous: previous,
                current: model.state.roamCleanup,
                error: model.state.error
            ) {
            case .withdrawn:
                toastTone = .success
                toastMessage = LocalizedStringKey(MemberPopupCopy.text(
                    "已撤回漫游定位同意",
                    "Roam location consent withdrawn",
                    locale: locale))
            case .partialLocalPending:
                toastTone = .warning
                toastMessage = LocalizedStringKey(MemberPopupCopy.text(
                    "已撤回平台授权，但本机清理未完成",
                    "Platform consent revoked; local cleanup pending",
                    locale: locale))
            case .failed:
                toastTone = .warning
                toastMessage = LocalizedStringKey(MemberPopupCopy.text(
                    "撤回漫游定位同意失败，请稍后再试",
                    "Failed to withdraw roam consent",
                    locale: locale))
            case .idle:
                break
            }
        }
    }
    /// pages/shezhi/marketing/index read model over the coordinator state already on screen. No extra request.
    private var marketingPage: ShezhiMarketingIndexPageModel { ShezhiMarketingIndexPageModel(state: model.state) }
    /// marketing-consent shapeMerchant: blank name is 商家. The mark is a circle.
    private func merchantDisplayName(_ row: ComplianceMarketingConsent) -> String {
        let name = row.merchantName ?? ""
        if name.isEmpty { return appLocalized("compliance.merchant", locale: locale) }
        return name
    }
    /// B-MK-06: a non-empty https `merchantLogo` replaces the MP default logo `/images/d_logo.png`.
    /// One fallback app-wide (design consistency `monogram avatar`): never a per-screen letter disc.
    private func merchantMark(_ row: ComplianceMarketingConsent) -> some View {
        ZStack {
            MPAsset.BrandLogo.dLogo.resizable().scaledToFill()
            if let logo = QuestifyCardArtwork.safeURL(row.merchantLogo) {
                CYAsyncImage(url: logo) { phase in
                    if let image = phase.image { image.resizable().scaledToFill() } else { Color.clear }
                }
            }
        }
        .frame(width: merchantMarkSide, height: merchantMarkSide)
        .clipShape(Circle())
        .accessibilityHidden(true)
    }
    private var marketing: some View {
        let page = marketingPage
        return Section {
            if page.phase == .empty {
                // mp-settings r3: MP marketing-consent cy-empty kind="empty" 还没有商家消息 → system empty view.
                ContentUnavailableView {
                    Label { Text("compliance.marketing.empty", tableName: "MarketingConsentOriginalPresentation") } icon: { Image(systemName: "ticket") }
                }
                .accessibilityIdentifier("compliance.marketing.empty")
            }
            // B-MK-02: no engineering scope line on the user page.
            ForEach(model.state.marketingOriginalResults) { receipt in
                MarketingConsentOriginalReceiptView(receipt: receipt)
            }
            ForEach(model.state.marketing) { row in
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: CYSpacing.lg) {
                        merchantMark(row)
                        // mc--page .mc-name is the card title (semibold), not a body line.
                        Text(verbatim: merchantDisplayName(row))
                            .cyText(.cardTitle)
                            .accessibilityAddTraits(.isHeader)
                    }
                    .padding(.bottom, 8)
                    ForEach(ComplianceMarketingChannel.allCases, id: \.rawValue) { channel in
                        Toggle(isOn: Binding(get: { row.value(channel) }, set: { value in
                            guard scenePhase == .active, model.marketingRead() != nil else { return }
                            if let change = model.coordinator.reviewMarketing(row, channel: channel, optedIn: value) { sendMarketing(change) }
                        })) {
                            // The row is the channel name and the switch. The switches start under the name.
                            Text(LocalizedStringKey("compliance.channel." + channel.rawValue))
                        }
                        .tint(nil)
                        .disabled(!designModeAllowsToggles && model.coordinator.reviewMarketing(row, channel: channel, optedIn: !row.value(channel)) == nil)
                        .accessibilityIdentifier("compliance.marketing.\(row.id).\(channel.rawValue)")
                        .padding(.leading, merchantMarkSide + CYSpacing.lg)
                    }
                }
                .padding(.vertical, 4)
            }
            // After the rows are on screen, a failed save is 营销同意状态未更新 · sub, with no retry button.
            if model.state.marketingLoaded, let error = model.state.error, error != DeregistrationBoundPhone.missingMessage {
                VStack(alignment: .leading, spacing: CYSpacing.xs) {
                    Text(verbatim: marketingIssueTitle).cyText(.bodyMedium)
                    Text(LocalizedStringKey(error))
                        .cyText(.meta)
                        .accessibilityIdentifier("compliance.error")
                }
                .foregroundStyle(CYColor.dangerText)
                .accessibilityElement(children: .combine)
            }
            // G8 mine-settings: MP has no standing refresh row (重试 lives in the failure state above, marketing-consent
            // /index.wxml:4); the read-only re-check stays only while an earlier change is unconfirmed.
            if !model.state.marketingUnresolved.isEmpty {
                Button("compliance.refresh") {
                    guard scenePhase == .active, let intent = model.marketingRead() else { return }
                    marketingChange = nil
                    Task { await model.coordinator.loadMarketing(intent: intent) }
                }.accessibilityIdentifier("compliance.marketing.refresh")
            }
        } footer: {
            // r10 N-15: MP shezhi/marketing has no banner row; queued consent writes are the section footer.
            CYScreenOfflineWriteBanner(
                routes: ["/api/compliance/consents"],
                session: offlineWriteSession.session
            )
        }
    }
    /// B-MK-05 (r9): MP pages/marketing-consent/index.js:60-80 sends on toggle (no confirm sheet), then toasts 已同意 / 已退订.
    private func sendMarketing(_ change: ComplianceMarketingReview) {
        guard scenePhase == .active, model.marketingRead() != nil else { marketingChange = nil; return }
        marketingChange = nil
        Task {
            await SessionOfflineSyncModel.shared.performWriteOptIn(
                environmentSession: offlineWriteSession.session,
                routes: ["/api/compliance/consents"]
            ) {
                await model.coordinator.setMarketing(change, explicitlyConfirmed: true)
            }
            if model.state.error == nil,
               model.state.marketing.first(where: { $0.id == change.row.id })?.value(change.channel) == change.optedIn {
                toastTone = .info
                toastMessage = change.optedIn ? "compliance.marketing.toast.agreed" : "compliance.marketing.toast.unsubscribed"
            }
        }
    }
}

/// Bridge for Registration/Play merchant-on-site consent. Content must be source-backed and
/// approved independently; missing content never becomes a guessed legal statement.
@MainActor struct ComplianceConsentReviewSheet: View {
    let subject: ComplianceSubject
    let sourceText: String?
    let service: AccountComplianceService
    let session: ComplianceSession
    let onConfirmed: (ComplianceConsent) -> Void
    @State private var agreed = false
    @State private var busy = false
    @State private var errorKey: String?
    @State private var requestID = UUID().uuidString
    @Environment(\.dismiss) private var dismiss
    @Environment(\.offlineWriteSession) private var offlineWriteSession
    var body: some View {
        Form {
            Group {
                CYScreenOfflineWriteSection(
                    routes: ["/api/compliance/consents"],
                    session: offlineWriteSession.session
                )
                if let sourceText, !sourceText.isEmpty {
                    Text(sourceText).accessibilityIdentifier("compliance.scope.document")
                    Toggle("compliance.scope.agree", isOn: $agreed)
                        .tint(nil)
                    Button("compliance.scope.confirm") {
                        Task {
                            guard !busy, agreed else { return }; busy = true; defer { busy = false }
                            do {
                                let record = try await SessionOfflineSyncModel.shared.performWriteOptIn(
                                    environmentSession: offlineWriteSession.session,
                                    routes: ["/api/compliance/consents"],
                                    explicitKey: requestID
                                ) {
                                    try await service.consent(subject, event: .agree, requestID: requestID, session: session)
                                }
                                try service.check(session); onConfirmed(record); dismiss()
                            } catch { errorKey = "compliance.unknown" }
                        }
                    }.disabled(!agreed || busy).accessibilityIdentifier("compliance.scope.confirm")
                } else { Text("compliance.legalMissing") }
                if busy {
                    CYSkeleton(variant: .row, label: "compliance.loading").listRowBackground(Color.clear)
                }
                if let errorKey { Text(LocalizedStringKey(errorKey)) }
            }
            .listRowBackground(CYDS.Tone.card)
        }
        .scrollContentBackground(.hidden)
        .cyLiquidCanvas()
        .cyTransparentEdgeNav()
        .interactiveDismissDisabled(busy)
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("compliance.close") { dismiss() }.disabled(busy) } }
    }
}

/// The registration host can inspect the missing/legal-gated source without granting creation.
private struct ComplianceSignupDestinationKey: EnvironmentKey {
    static let defaultValue: (() -> AnyView)? = nil
}
extension EnvironmentValues {
    var complianceSignupDestination: (() -> AnyView)? {
        get { self[ComplianceSignupDestinationKey.self] }
        set { self[ComplianceSignupDestinationKey.self] = newValue }
    }
}
@MainActor struct SessionComplianceSignupView: View {
    @ObservedObject var session: AppSession
    var body: some View {
        Group {
            if let context = session.complianceSignupContext() {
                ComplianceConsentReviewSheet(subject: .signup, sourceText: nil, service: context.0,
                    session: context.1, onConfirmed: { _ in })
            } else { Text("compliance.legalMissing") }
        }.id(session.sessionRevision)
    }
}


/// Header for the roam screen. The cancellation scene does not mount this: pages/deregister/index is a shell
/// into scene-settings-deregister, which has no intro and no step count. Marketing is the merchant list only.
struct ComplianceHeader: View {
    let destination: ComplianceDestination
    let step: ComplianceStep
    private var symbol: String {
        switch destination { case .cancellation: return "person.crop.circle.badge.minus"; case .marketing: return "megaphone.fill"; case .roam: return "location.fill" }
    }
    private var intro: LocalizedStringKey {
        switch destination {
        case .cancellation: return "compliance.cancellation.intro"
        case .marketing: return "compliance.marketingExplanation"
        case .roam: return "compliance.roamExplanation"
        }
    }
    private var stage: Int {
        switch step { case .idle, .notice, .blocked: return 0; case .verify, .verificationUnavailable: return 1; default: return 2 }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label {
                Text(intro).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: symbol).foregroundStyle(.tint).accessibilityHidden(true)
            }
            if destination == .cancellation, ![.completed, .pending, .freshLogin, .unknown].contains(step) {
                let names = ["compliance.step.1", "compliance.step.2", "compliance.step.3"]
                ProgressView(value: Double(stage + 1), total: 3) {
                    Text(LocalizedStringKey(names[stage])).font(.subheadline)
                } currentValueLabel: {
                    Text(verbatim: "\(stage + 1)/3").monospacedDigit()
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(LocalizedStringKey(names[stage])))
                .accessibilityValue(Text("g6a11y.compliance.step \(stage + 1) \(3)"))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
