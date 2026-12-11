import SwiftUI
import PhotosUI
import UIKit

/// Host in the existing NavigationStack and retain coordinator outside this view.
@MainActor
struct MerchantOnboardingView<Session: MerchantOnboardingObserving>: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.locale) private var locale
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.deepLinkDirtyTracker) private var dirtyTracker
    @ObservedObject var session: Session
    @StateObject private var model: MerchantOnboardingModel
    let openMerchant: (() -> Void)?
    @State private var loadedRevision: UInt64?
    @State private var baselineDraft: MerchantOnboardingDraft?
    @State private var showsDiscardModal = false
    @State private var photo: PhotosPickerItem?
    @State private var showBrandPhotos = false
    @State private var showBrandUploadConfirmation = false
    @State private var showPhotos = false
    @State private var showHours = false
    /// MC8-02-1: the 店铺地址 map picker (MP wx.chooseLocation) writes address + locationLat/locationLng.
    @State private var showsAddressPicker = false
    /// MC8-02-4: the 开场屏 shows once before step 1 of a fresh application (no /merchant/info application).
    @State private var introDismissed = false
    @State private var hoursEditor: MerchantOnboardingHoursSession?
    @State private var showUploadConfirmation = false
    @State private var showSubmitConfirmation = false
    @State private var showLicenseRemoval = false
    @State private var licenseRemoval: MerchantOnboardingModel.LicenseRemoval?
    @State private var toastMessage: String?
    /// G2-wp-money WP-03: MP apply intro 「门店已在城瘾上线？认领已有门店」 opens the claim sheet.
    @State private var showsClaim = false
    /// G2 pages-ops (apply/index.wxml:61-77): clubs this account still owns; non-empty shows 主理人身份处理 and skips the intro.
    @State private var ownedClubs: [MerchantOwnedClubHandoverItem] = []
    @Environment(\.merchantOwnedClubHandover) private var ownedClubHandover
    init(session: Session, coordinator: MerchantOnboardingCoordinator, openMerchant: (() -> Void)? = nil) {
        self.session = session; _model = StateObject(wrappedValue: MerchantOnboardingModel(coordinator: coordinator))
        self.openMerchant = openMerchant
    }
    private var hasUnsavedChanges: Bool {
        model.isEditing && baselineDraft != nil && model.draft != baselineDraft && model.coordinator.submission != .acknowledged
    }
    var body: some View {
        ZStack {
            if !session.isConfigured || !model.coordinator.isConfigured {
                VStack(spacing: CYSpacing.md) {
                    CYEmptyState(systemImage: "network.slash", "merchant.onboarding.title")
                    Text("auth.notConfigured").cyText(.body).foregroundStyle(CYColor.textSecondary)
                }
            } else if !session.isSignedIn {
                // MC7-02-1 (apply/index.wxml:52): 登录后申请商家入驻 + 登录.
                MerchantSignInState(title: "merchant.apply.signInTitle", identifier: "merchant.onboarding.signIn")
            } else if model.identity != model.coordinator.identity {
                CYSkeleton(label: "merchant.onboarding.checking")
            } else {
                content
            }
            if showsDiscardModal {
                MemberSettingsSceneDiscardModal(
                    onCancel: { showsDiscardModal = false },
                    onConfirm: {
                        showsDiscardModal = false
                        baselineDraft = nil
                        dirtyTracker?.isDirty = false
                        model.leave()
                        dismiss()
                    }
                )
            }
        }
        .cyDomainScreen(.merchant)
        .cyHideTabBar(true)
        .appNavigationTitle(key: navigationTitleKey)
        .navigationBarTitleDisplayMode(.inline)
        // type-and-chrome §3: one exit guard (system back until there are edits, then the discard confirm).
        .cyGuardedBack(when: hasUnsavedChanges) { showsDiscardModal = true }
        .task(id: session.sessionRevision) {
            // Returning from a transient sheet may restart .task without a new account.
            guard loadedRevision != session.sessionRevision else { return }
            loadedRevision = session.sessionRevision
            photo = nil; showPhotos = false; showHours = false
            showBrandPhotos = false; showBrandUploadConfirmation = false
            showUploadConfirmation = false; showSubmitConfirmation = false
            showLicenseRemoval = false; licenseRemoval = nil; model.cancelLicenseRemoval()
            showsDiscardModal = false; baselineDraft = nil
            model.reset(); ownedClubs = []; await model.load()
            if model.isEditing { baselineDraft = model.draft }
            await loadOwnedClubs()
        }
        .onChange(of: model.isEditing) { _, editing in
            if editing, baselineDraft == nil { baselineDraft = model.draft }
            if !editing { baselineDraft = nil; showsDiscardModal = false }
            dirtyTracker?.isDirty = hasUnsavedChanges
        }
        .onChange(of: hasUnsavedChanges) { _, dirty in
            dirtyTracker?.isDirty = dirty
        }
        .onDisappear {
            // Presenting a child surface is not leaving the application. Keep the draft
            // and selected item through picker/sheet/confirmation transitions.
            guard !showPhotos, !showHours, !showUploadConfirmation, !showSubmitConfirmation, !showBrandPhotos, !showBrandUploadConfirmation, !showLicenseRemoval else { return }
            loadedRevision = nil; baselineDraft = nil; dirtyTracker?.isDirty = false; model.leave(); photo = nil
        }
        .photosPicker(isPresented: $showPhotos, selection: $photo, matching: .images, preferredItemEncoding: .compatible)
        .onChange(of: photo) { _, value in
            guard let value else { return }
            Task { await model.select(value); photo = nil }
        }
        .cySheet(isPresented: $showHours) {
            if let hoursEditor {
                MerchantOnboardingHoursEditor(editor: hoursEditor) { hoursEditor.cancel(); showHours = false }
                    .cyDomainSheet(detents: [.half, .full])
                    .themeDomain(.merchant)
            }
        }
        .onChange(of: showHours) { _, shown in if !shown { hoursEditor?.cancel(); hoursEditor = nil } }
        .cyModalConfirm(
            isPresented: showUploadConfirmation,
            title: appLocalized("merchant.onboarding.uploadConfirm.title", locale: locale),
            message: appLocalized("merchant.onboarding.uploadConfirm.message", locale: locale),
            cancelTitle: appLocalized("action.cancel", locale: locale),
            confirmTitle: appLocalized("merchant.onboarding.uploadConfirm.action", locale: locale),
            onCancel: { showUploadConfirmation = false },
            onConfirm: {
                showUploadConfirmation = false
                Task { await model.uploadSelected() }
            }
        )
        .cyModalConfirm(
            isPresented: showLicenseRemoval && licenseRemoval != nil,
            title: appLocalized("merchant.onboardingLicenseRemoval.title", locale: locale),
            message: appLocalized("merchant.onboardingLicenseRemoval.message", locale: locale),
            cancelTitle: appLocalized("action.cancel", locale: locale),
            confirmTitle: appLocalized("merchant.onboardingLicenseRemoval.action", locale: locale),
            isDestructive: true,
            onCancel: {
                showLicenseRemoval = false
                if let request = licenseRemoval { model.cancelLicenseRemoval(request) }
                licenseRemoval = nil
            },
            onConfirm: {
                showLicenseRemoval = false
                if let request = licenseRemoval { model.removeLicense(request) }
                licenseRemoval = nil
            }
        )
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { model.cancelLicenseRemoval(); showLicenseRemoval = false; licenseRemoval = nil }
        }
        .cyModalConfirm(
            isPresented: showSubmitConfirmation,
            title: appLocalized("merchant.onboarding.submitConfirm.title", locale: locale),
            message: appLocalized("merchant.onboarding.submitConfirm.message", locale: locale),
            cancelTitle: appLocalized("action.cancel", locale: locale),
            confirmTitle: appLocalized("merchant.onboarding.submitConfirm.action", locale: locale),
            onCancel: {
                showSubmitConfirmation = false
                model.cancelConfirmation()
            },
            onConfirm: {
                showSubmitConfirmation = false
                model.submitConfirmed()
            }
        )
        .onChange(of: model.coordinator.submission) { _, submission in
            switch submission {
            case .acknowledged:
                toastMessage = MerchantCloseCopy.text("已提交入驻资料", "Onboarding submitted", locale)
            case .outcomeUnknown:
                toastMessage = MerchantCloseCopy.text("提交结果待确认，请刷新核对", "Submission status unknown, please check again", locale)
            case .rejected(let failure):
                let detail = failure.message?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                toastMessage = detail.isEmpty
                    ? MerchantCloseCopy.text("提交失败，请重试", "Submission failed, please retry", locale)
                    : detail
            default:
                break
            }
        }
        .cyToast(verbatimMessage: $toastMessage)
        .onChange(of: showSubmitConfirmation) { _, shown in
            if !shown, model.confirmation != nil, !model.isBusy { model.cancelConfirmation() }
        }
    }
    /// MP apply/index.wxml cy-nav-bar title: 审核状态 in status mode, 提交成功 after a submit, else the 商家入驻 bar.
    private var navigationTitleKey: String {
        if model.coordinator.submission == .acknowledged { return "merchant.onboarding.submittedTitle" }
        if case .loaded(let snapshot) = model.coordinator.loadState, case .application(let application) = snapshot,
           !model.isEditing || !application.canReapply {
            return "merchant.onboarding.statusTitle"
        }
        return "merchant.onboarding.title"
    }
    @ViewBuilder private var content: some View {
        switch model.coordinator.loadState {
        case .idle, .loading:
            CYSkeleton()
                .accessibilityIdentifier("merchant.onboarding.loading")
                .accessibilityLabel(Text("merchant.onboarding.checking"))
        case .unavailable:
            // pp4 (apply/index.wxml:47-54): the bootstrap error is a state shell only, no wizard head.
            Form {
                submissionSection
                Section {
                    CYEmptyState(systemImage: "exclamationmark.triangle", "merchant.onboarding.stateUnavailable")
                    refreshButton
                }
            }
            .merchantMPPage()
        case .loaded(let snapshot):
            if model.coordinator.submission.isLocked && model.coordinator.submission != .awaitingConfirmation {
                Form {
                    // pp4 (apply/index.wxml:7): the wizard head shows only while the form is open, not on 提交成功.
                    if model.coordinator.submission != .acknowledged { onboardingHero }
                    submissionSection
                    if case .application(let application) = snapshot { statusSection(application) }
                    else { Section { CYEmptyState("merchant.onboarding.noApplicationReadback") } }
                    Section { refreshButton }
                }
                .merchantMPPage()
            } else if case .application(let application) = snapshot, (!model.isEditing || !application.canReapply) {
                // pp4 (apply/index.wxml:61-109): status mode = 主理人身份处理 (when clubs are owned), the status card,
                // the timeline and one action: 重新申请 / 进入经营台 / 返回. No wizard head.
                Form {
                    ownedClubSection
                    submissionSection
                    statusSection(application)
                    Section {
                        if application.canReapply {
                            CYPillButton("merchant.onboarding.reapply") { model.reapply(application) }
                                .accessibilityIdentifier("merchant.onboarding.reapply")
                        }
                        if application.status == 1 && application.accountStatus == 1, let openMerchant {
                            CYPillButton("merchant.onboarding.openMerchant", style: application.canReapply ? .secondary : .primary, action: openMerchant)
                        } else if !application.canReapply {
                            CYPillButton("action.back") { dismiss() }
                                .accessibilityIdentifier("merchant.onboarding.status.back")
                        }
                        refreshButton
                    }
                    // MP .bottom: the status action floats on the page, not in a white card.
                    .listRowBackground(Color.clear)
                }
                .merchantMPPage()
            } else if snapshot == .none, !introDismissed, ownedClubs.isEmpty, model.step == 1, !model.isBusy {
                introScreen
            } else { applicationForm }
        }
    }
    /// MC8-02-4 (apply/index.wxml:22-31): 把你的店放进玩家的路线里 + 开始入驻, and below it 认领已有门店
    /// (G2-wp-money: the claim sheet, MP components/merchant-claim-sheet).
    /// vf 12-11 (apply/index.wxss .intro--merchant): full-bleed merchant_coop_banner photo under a top/bottom scrim,
    /// the 58 rpx / 800 white title at the top (180 rpx below the safe area), the white-on-black-text 开始入驻 and the
    /// underlined 86 % white claim link at the bottom (48 rpx above the safe area). The navigation bar overlays it.
    private var introScreen: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("merchantR8.onboarding.introTitle")
                .cyText(.pageTitle, weight: .heavy).foregroundStyle(CYDS.Tone.onMedia)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, MerchantMP.rpx(180) - MerchantMP.rpx(88))
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: MerchantMP.rpx(64))
            CYPillButton("merchantR8.onboarding.start") { introDismissed = true }
                .accessibilityIdentifier("merchant.onboarding.intro.start")
            Button { showsClaim = true } label: {
                Text("merchantClaim.entry").underline()
                    .cyText(.meta).foregroundStyle(CYDS.Tone.onMedia2)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, minHeight: CYSpacing.minTouchTarget)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.top, MerchantMP.rpx(24) - MerchantMP.rpx(16))
            .accessibilityIdentifier("merchant.onboarding.intro.claim")
        }
        .cySheet(isPresented: $showsClaim) {
            MerchantClaimSheet(model: model, openMerchant: openMerchant)
                .environment(\.colorScheme, .light)
        }
        .padding(.horizontal, MerchantMP.Metric.pageX)
        .padding(.bottom, MerchantMP.rpx(48))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background {
            ZStack {
                MPAsset.BannerCover.merchantCoopBanner
                    .resizable()
                    .scaledToFill()
                LinearGradient(stops: [
                    .init(color: Color.black.opacity(0.46), location: 0),
                    .init(color: Color.black.opacity(0.06), location: 0.28),
                    .init(color: Color.black.opacity(0), location: 0.62),
                    .init(color: Color.black.opacity(0.68), location: 1),
                ], startPoint: .top, endPoint: .bottom)
            }
            .ignoresSafeArea()
            .accessibilityHidden(true)
        }
        // The CTA on the photo is the white primary (MP .intro-cta: bg-surface / text-primary); the dark scheme draws it.
        .environment(\.colorScheme, .dark)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .accessibilityIdentifier("merchant.onboarding.intro")
    }
    private var onboardingHero: some View {
        Section {
            VStack(alignment: .leading, spacing: 0) {
                // pp4 (apply/index.wxml:7-21): wizard head = 商家入驻 · n / N, the segment bar, then the step headline.
                // vf 12-11 (apply/index.wxss .wizard-head): meta 22 rpx text-secondary (min 48 rpx), bar 16 rpx below,
                // the 56 rpx / 750 headline 16 rpx below the bar, the legend 24 rpx below it; 64 rpx under the head.
                HStack(alignment: .firstTextBaseline, spacing: CYSpacing.sm) {
                    Text("merchant.onboarding.wizardMeta")
                    Spacer(minLength: CYSpacing.sm)
                    Text("merchant.onboarding.stepCount \(min(model.step, MerchantOnboardingSteps.count)) \(MerchantOnboardingSteps.count)")
                        .monospacedDigit()
                }
                .cyText(.caption)
                .foregroundStyle(MerchantMP.Palette.text3)
                .frame(minHeight: MerchantMP.rpx(48))
                .accessibilityHidden(true)
                // Figma 182:7693: a five-segment bar; the current and earlier segments are filled.
                MerchantOnboardingProgressBar(step: model.step, count: MerchantOnboardingSteps.count)
                    .padding(.top, MerchantMP.rpx(16))
                Text(heroSubtitle)
                    .cyText(.pageTitle, weight: .heavy)
                    .foregroundStyle(MerchantMP.Palette.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, MerchantMP.rpx(16))
                    .accessibilityAddTraits(.isHeader)
                // pq-merchant 12-10 (apply/index.wxml:18): 标 * 的是必填 under the headline on steps 1-3.
                if model.step < MerchantOnboardingSteps.review {
                    Text("pqm.apply.requiredLegend")
                        .cyText(.meta)
                        .foregroundStyle(MerchantMP.Palette.text3)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, MerchantMP.rpx(24))
                        .accessibilityIdentifier("merchant.onboarding.requiredLegend")
                }
            }
            .listRowInsets(EdgeInsets(top: 0, leading: MerchantMP.Metric.pageX, bottom: MerchantMP.rpx(64) - MerchantMP.rpx(24), trailing: MerchantMP.Metric.pageX))
            .listRowBackground(Color.clear)
        }
    }
    private var heroSubtitle: LocalizedStringKey {
        switch model.step {
        // The source STEP_HEADLINES (apply/index.js:13); 经营者实名 sits inside 确认这份入驻信息 (step 4), as in the MP.
        case 1: return "merchant.onboarding.headline.1"
        case 2: return "merchant.onboarding.headline.2"
        case 3: return "merchant.onboarding.headline.3"
        default: return "merchant.onboarding.headline.review"
        }
    }
    /// Source 主理人身份处理: 商家账号生效前，须完成俱乐部移交 · 仅已生效的俱乐部可移交; 前往移交 opens that club's governance.
    @ViewBuilder private var ownedClubSection: some View {
        if !ownedClubs.isEmpty {
            Section {
                // vf 12-11 (apply/index.wxss .club-transfer-*): 28 rpx / 600 title, 24 rpx text-secondary sub 16 rpx below.
                VStack(alignment: .leading, spacing: MerchantMP.rpx(16)) {
                    Text("merchantApply.club.title").cyText(.bodyCompact, weight: .semibold).foregroundStyle(MerchantMP.Palette.text)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("merchantApply.club.sub").cyText(.meta).foregroundStyle(MerchantMP.Palette.text3)
                        .fixedSize(horizontal: false, vertical: true)
                }
                ForEach(ownedClubs) { club in
                    HStack(alignment: .center, spacing: CYSpacing.sm) {
                        VStack(alignment: .leading, spacing: CYSpacing.xs) {
                            if club.name.isEmpty { Text("merchantApply.club.unnamed").cyText(.bodyCompact) } else { Text(verbatim: club.name).cyText(.bodyCompact) }
                            CYStatusChip(LocalizedStringKey(club.statusText), tone: club.canTransfer ? .warning : .neutral)
                        }
                        Spacer(minLength: CYSpacing.sm)
                        if club.canTransfer, let destination = ownedClubHandover?.destination {
                            NavigationLink { destination(club.id) } label: { Text("merchantApply.club.transfer") }
                                .accessibilityIdentifier("merchant.onboarding.club.transfer.\(club.id)")
                        }
                    }
                }
            } header: { MerchantApplySectionLabel(title: "merchantApply.club.header") }
            .listRowBackground(MerchantMP.Palette.surface)
            .accessibilityIdentifier("merchant.onboarding.ownedClubs")
        }
    }
    private func loadOwnedClubs() async {
        guard let ownedClubHandover, session.isSignedIn else { ownedClubs = []; return }
        // A failed read keeps the form usable; the server still refuses activation while a club is owned.
        ownedClubs = (try? await ownedClubHandover.read()) ?? ownedClubs
    }
    private var applicationForm: some View {
        Form {
            onboardingHero
            ownedClubSection
            submissionSection
            switch model.step {
            case 1: basicSection
            case 2: businessSection
            case 3: licenseSection
            default: reviewSection
            }
            // The review step shows identity field errors under the 经营者实名 fields; the page-level line would repeat them.
            if let error = model.errorKey, !(model.step == MerchantOnboardingSteps.review && error.hasPrefix("merchant.onboarding.identity.")) {
                Section { Text(LocalizedStringKey(error)).foregroundStyle(CYColor.dangerText).accessibilityIdentifier("merchant.onboarding.error") }
            }
            if model.isBusy {
                Section {
                    CYSkeleton(label: "merchant.onboarding.working")
                }
            }
        }
        .disabled(model.isBusy)
        .merchantMPPage()
        .scrollDismissesKeyboard(.interactively)
        // Source wizard: one pinned primary action, 继续 on steps 1-3 and 提交申请 on step 4.
        .questifyBottomAction {
            Group {
                if model.step < MerchantOnboardingSteps.review {
                    // Code r3: 上一步 is the secondary beside 下一步 in the one bottom bar (not alone in a white card).
                    onboardingButtonRow {
                        CYPillButton("merchant.onboarding.next") { model.next() }
                            .accessibilityIdentifier("merchant.onboarding.next")
                    }
                } else {
                    // MP apply/index.js validate(): on 预览确认 the only gate is 经营者实名 (registered, or both fields
                    // plus the consent box); 提交申请 stays disabled until then, with the reason above it (Figma 182:7628).
                    // Missing answers from steps 1-3 still jump back to that step (HANDOFF-R1 MR-01 / MR-11).
                    let identityHint = reviewIdentityBlocker
                    VStack(spacing: CYSpacing.sm) {
                        if let identityHint {
                            Text(LocalizedStringKey(identityHint))
                                .cyText(.meta)
                                .foregroundStyle(CYColor.textSecondary)
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                                .accessibilityIdentifier("merchant.onboarding.identity.consentHint")
                        }
                        Text("r1merchant.onboarding.consent", tableName: "DesignR1Merchant")
                            .cyText(.meta)
                            .foregroundStyle(CYColor.textSecondary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                        onboardingButtonRow {
                        CYPillButton("r1merchant.onboarding.submit", tableName: "DesignR1Merchant") {
                            if model.draft.blocker() != nil {
                                let step = firstIncompleteStep
                                model.step = step
                                model.errorKey = model.draft.blocker(step: step)
                            } else if model.coordinator.identityGate != .registered && !model.draft.canRegisterIdentity {
                                model.errorKey = "merchant.onboarding.identity.required"
                            } else {
                                model.prepare(); showSubmitConfirmation = model.confirmation != nil
                            }
                        }
                        .disabled(identityHint != nil)
                        .accessibilityHint(identityHint.map { Text(LocalizedStringKey($0)) } ?? Text(verbatim: ""))
                        .accessibilityIdentifier("merchant.onboarding.submit")
                        }
                    }
                }
            }
            .disabled(model.isBusy || model.coordinator.submission.isLocked)
        }
    }
    /// 上一步 (secondary, from step 2) and the step's primary side by side; stacked at accessibility sizes.
    @ViewBuilder private func onboardingButtonRow<Primary: View>(@ViewBuilder primary: () -> Primary) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: CYSpacing.sm)) : AnyLayout(HStackLayout(spacing: CYSpacing.sm))
        layout {
            if model.step > 1 {
                CYPillButton("merchant.onboarding.previous", style: .secondary) { model.step -= 1; model.errorKey = nil }
                    .disabled(model.isBusy || model.coordinator.submission.isLocked)
                    .accessibilityIdentifier("merchant.onboarding.previous")
            }
            primary()
        }
    }
    /// vf 12-11 (apply/index.wxml:113-133): one white card, no section title; each field is the 24 rpx / 600 label
    /// with the red * and a 92 rpx surface-subtle input under it (placeholders 品牌名称 / 11位手机号).
    private var basicSection: some View {
        Section {
            merchantApplyField("merchant.onboarding.name") {
                TextField("vfMerchant.apply.namePlaceholder", text: $model.draft.name)
                    .merchantApplyFieldBox()
                    .accessibilityLabel(Text("merchant.onboarding.name"))
                    .accessibilityIdentifier("merchant.onboarding.name")
            }
            // Parity apply P0 (M-16): 行业类型 picked from the MERCHANT catalog, 1–5, sent as categoryIds.
            MerchantOnboardingCategoryRow(model: model)
                .merchantApplyRowInsets()
            merchantApplyField("merchant.onboarding.phone") {
                TextField("vfMerchant.apply.phonePlaceholder", text: $model.draft.phone).keyboardType(.phonePad)
                    .merchantApplyFieldBox()
                    .accessibilityLabel(Text("merchant.onboarding.phone"))
                    .accessibilityIdentifier("merchant.onboarding.phone")
            }
        }
        .listRowBackground(MerchantMP.Palette.surface)
    }
    /// One MP `.frow--field`: label, then the field 12 rpx below it.
    private func merchantApplyField<Field: View>(_ title: LocalizedStringKey, required: Bool = true,
                                                 @ViewBuilder field: () -> Field) -> some View {
        VStack(alignment: .leading, spacing: MerchantMP.rpx(12)) {
            MerchantApplyFieldLabel(title: title, required: required)
            field()
        }
        .merchantApplyRowInsets()
    }
    /// The MP `.field-control`: a tappable surface-subtle slot with the value (or the placeholder) and a chevron.
    private func merchantApplyPickerControl(placeholder: LocalizedStringKey, value: String?) -> some View {
        HStack(spacing: MerchantMP.rpx(8)) {
            if let value, !value.isEmpty {
                Text(verbatim: value).foregroundStyle(MerchantMP.Palette.text)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text(placeholder).foregroundStyle(MerchantMP.Palette.text3)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .cyText(.label)
                .foregroundStyle(MerchantMP.Palette.text3)
                .accessibilityHidden(true)
        }
        .padding(.vertical, MerchantMP.rpx(12))
        .merchantApplyFieldBox()
    }
    @ViewBuilder private var businessSection: some View {
        // vf 12-11 (apply/index.wxml:138-150): address + hours in one white card, no section title.
        Section {
            // MC8-02-1 (apply/index.js:509-540, index.wxml:140-142): the address is picked on the map, not typed.
            Button { showsAddressPicker = true } label: {
                VStack(alignment: .leading, spacing: MerchantMP.rpx(12)) {
                    MerchantApplyFieldLabel(title: "merchant.onboarding.address")
                    merchantApplyPickerControl(placeholder: "merchantR8.onboarding.pickAddress", value: model.draft.address)
                }
                .frame(minHeight: CYSpacing.minTouchTarget)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .merchantApplyRowInsets()
            .disabled(model.isBusy || model.coordinator.submission.isLocked)
            .accessibilityIdentifier("merchant.onboarding.address")
            .cySheet(isPresented: $showsAddressPicker) {
                PublishingPlacePicker(provider: PublishingMapKitAdapter()) { place in
                    model.draft.address = place.address.isEmpty ? place.name : place.address
                    model.draft.locationLat = place.latitude
                    model.draft.locationLng = place.longitude
                    showsAddressPicker = false
                }
                .presentationDetents([.medium, .large]).presentationDragIndicator(.visible)
            }
            // pp4 (apply/index.wxml:144-148): 经营时间 is one tappable row that opens 设置经营时间.
            Button {
                hoursEditor = MerchantOnboardingHoursSession(model: model)
                showHours = hoursEditor != nil
            } label: {
                // MP label 经营时间 (apply/index.wxml:145); the review row keeps 营业时间 (index.wxml:203).
                VStack(alignment: .leading, spacing: MerchantMP.rpx(12)) {
                    MerchantApplyFieldLabel(title: "vfMerchant.apply.businessTime")
                    merchantApplyPickerControl(placeholder: "merchant.onboarding.hoursPlaceholder",
                                               value: model.draft.businessTime.isEmpty ? nil : displayHours(model.draft.businessTime))
                }
                .frame(minHeight: CYSpacing.minTouchTarget)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .merchantApplyRowInsets()
            .disabled(model.isBusy || model.coordinator.submission.isLocked)
            .accessibilityIdentifier("merchant.onboarding.hours")
        }
        .listRowBackground(MerchantMP.Palette.surface)
        // pp4 (apply/index.wxml:151-158): 店铺介绍 sits in its own card under the address/hours card.
        // vf 12-11 (apply/index.wxss .text-area-block): label, then a 16 rpx-radius surface-subtle block holding the
        // 220 rpx text area and the 24 rpx n / 200 count at its bottom right.
        Section {
            VStack(alignment: .leading, spacing: MerchantMP.rpx(12)) {
                MerchantApplyFieldLabel(title: "merchant.onboarding.description", required: false)
                VStack(alignment: .trailing, spacing: MerchantMP.rpx(8)) {
                    TextField("merchant.onboarding.descriptionPlaceholder", text: $model.draft.description, axis: .vertical).lineLimit(3...8)
                        .cyText(.bodyCompact)
                        .foregroundStyle(MerchantMP.Palette.text)
                        .frame(maxWidth: .infinity, minHeight: MerchantMP.rpx(220) - MerchantMP.rpx(64), alignment: .topLeading)
                        .onChange(of: model.draft.description) { old, new in
                            // Only user edits are clamped; a loaded reapplication is never rewritten on display.
                            if new.count > MerchantOnboardingDescriptionLimit.maximum, old.count <= MerchantOnboardingDescriptionLimit.maximum {
                                model.draft.description = MerchantOnboardingDescriptionLimit.clamped(new)
                            }
                        }
                    Text("merchant.onboarding.descriptionCount \(model.draft.description.count) \(MerchantOnboardingDescriptionLimit.maximum)")
                        .cyText(.label, monospacedDigit: true)
                        .foregroundStyle(MerchantMP.Palette.text3)
                        .accessibilityIdentifier("merchant.onboarding.descriptionCount")
                }
                .padding(.horizontal, MerchantMP.rpx(24))
                .padding(.top, MerchantMP.rpx(24))
                .padding(.bottom, MerchantMP.rpx(16))
                .background(MerchantMP.Palette.subtle, in: RoundedRectangle(cornerRadius: MerchantMP.Metric.smallRadius, style: .continuous))
            }
            .merchantApplyRowInsets()
        }
        .listRowBackground(MerchantMP.Palette.surface)
    }
    private var licenseSection: some View {
        // pq-merchant 12-10: the MP asks for the identity status only on step 4 (apply/index.js ensureIdentityStatus),
        // so step 3 is 营业执照 + 品牌形象图（选填） only.
        Group {
            // vf 12-11 (apply/index.wxml:162-180): one white card holding the surface-subtle `.up-row` — 营业执照 * on the
            // left, the 160 rpx white upload box with the plus (or the picked photo) on the right. No section title.
            Section {
                HStack(alignment: .top, spacing: MerchantMP.rpx(24)) {
                    MerchantApplyFieldLabel(title: "vfMerchant.apply.license")
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Button { showPhotos = true } label: {
                        let box = RoundedRectangle(cornerRadius: MerchantMP.Metric.innerRadius, style: .continuous)
                        ZStack {
                            box.fill(MerchantMP.Palette.surface)
                            if let selectedImage = model.selectedImage, let preview = UIImage(data: selectedImage.data) {
                                Image(uiImage: preview).resizable().scaledToFill()
                            } else {
                                Image(systemName: "plus")
                                    .cyText(.sectionTitle)
                                    .foregroundStyle(MerchantMP.Palette.text3)
                            }
                        }
                        .frame(width: MerchantMP.rpx(160), height: MerchantMP.rpx(160))
                        .clipShape(box)
                        .contentShape(box)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("merchant.onboarding.chooseLicense"))
                    .accessibilityIdentifier("merchant.onboarding.chooseLicense")
                }
                .padding(MerchantMP.rpx(24))
                .background(MerchantMP.Palette.subtle, in: RoundedRectangle(cornerRadius: MerchantMP.Metric.innerRadius, style: .continuous))
                .merchantApplyRowInsets()
                if model.draft.license != nil {
                    Label("merchant.onboarding.licenseUploaded", systemImage: "checkmark.circle")
                        .accessibilityIdentifier("merchant.onboarding.licenseUploaded")
                    Button("merchant.onboardingLicenseRemoval.action", role: .destructive) {
                        licenseRemoval = model.prepareLicenseRemoval(); showLicenseRemoval = licenseRemoval != nil
                    }.disabled(!model.canRemoveLicense)
                        .accessibilityIdentifier("merchant.onboarding.license.remove")
                }
                if model.selectedImage != nil {
                    Text("merchant.onboarding.licenseSelected")
                        .cyText(.meta)
                        .foregroundStyle(MerchantMP.Palette.text3)
                        .accessibilityLabel(Text("merchant.onboarding.licensePreview"))
                        .accessibilityIdentifier("merchant.onboarding.licenseSelected")
                    Button("merchant.onboarding.uploadLicense") { showUploadConfirmation = true }
                    Button("merchant.onboarding.discardPhoto", role: .destructive) { model.selectedImage = nil }
                }
            }
            .listRowBackground(MerchantMP.Palette.surface)
            MerchantOnboardingBrandImagesEditor(model: model, pickerPresented: $showBrandPhotos,
                uploadConfirmationPresented: $showBrandUploadConfirmation)
        }
    }
    private var reviewSection: some View {
        Group {
            // HANDOFF-R1 MR-01: step 4 is a review — every answer as a row, 修改 per group, one consent
            // sentence above the pinned 提交入驻申请.
            Section {
                reviewRow("merchant.onboarding.name", model.draft.name)
                reviewRow("merchant.onboarding.category", model.draft.categoryNames.isEmpty
                          ? (model.draft.categoryIDs.isEmpty ? "" : model.draft.categoryIDs.map { "#\($0)" }.joined(separator: " · "))
                          : model.draft.categoryNames.joined(separator: " · "))
                reviewRow("merchant.onboarding.phone", model.draft.phone)
            } header: { reviewHeader(group: 1) }
            .listRowBackground(MerchantMP.Palette.surface)
            Section {
                reviewRow("merchant.onboarding.address", model.draft.address)
                reviewRow("merchant.onboarding.hours", displayHours(model.draft.businessTime))
                reviewRow("merchant.onboarding.description", model.draft.description)
            } header: { reviewHeader(group: 2) }
            .listRowBackground(MerchantMP.Palette.surface)
            Section {
                if model.draft.license != nil {
                    Label("merchant.onboarding.licenseUploaded", systemImage: "doc.badge.checkmark")
                } else {
                    Label { Text(verbatim: merchantR1("onboarding.review.licenseMissing", locale)) } icon: { Image(systemName: "doc.badge.ellipsis") }
                        .foregroundStyle(CYColor.dangerText)
                }
            } header: { reviewHeader(group: 3) }
            // pp4 (apply/index.wxml:213-219): 品牌形象图 follows 营业执照, before 经营者实名.
            if model.draft.brandImages?.urls.isEmpty == false {
                Section("merchant.onboardingBrand.title") { MerchantOnboardingBrandImageRows(images: model.draft.brandImages) }
            }
            // pq-merchant 12-10 (apply/index.wxml:220-245): 经营者实名 closes the review — the two fields and the consent
            // box while unregistered, or only the 已登记 line once the account is registered.
            identitySection
        }
        .task { if model.coordinator.identityGate == .unchecked { await model.checkIdentity() } }
    }
    /// Translate only the exact source-generated weekday grammar; preserve unknown server text.
    private func displayHours(_ value: String) -> String {
        let parts = value.split(separator: " ", maxSplits: 1)
        guard parts.count == 2 else { return value }
        if parts[0] == "周一至周日" { return appLocalized("merchant.onboarding.everyDay",locale:locale) + " " + String(parts[1]) }
        guard parts[0].hasPrefix("周") else { return value }
        let labels = ["一", "二", "三", "四", "五", "六", "日"]
        let names = [appLocalized("merchant.onboarding.day.0",locale:locale), appLocalized("merchant.onboarding.day.1",locale:locale),
                     appLocalized("merchant.onboarding.day.2",locale:locale), appLocalized("merchant.onboarding.day.3",locale:locale),
                     appLocalized("merchant.onboarding.day.4",locale:locale), appLocalized("merchant.onboarding.day.5",locale:locale),
                     appLocalized("merchant.onboarding.day.6",locale:locale)]
        let days = parts[0].dropFirst().split(separator: "、")
        let indexes = days.compactMap { labels.firstIndex(of: String($0)) }
        guard !days.isEmpty, indexes.count == days.count else { return value }
        return indexes.map { names[$0] }.joined(separator: ", ") + " " + String(parts[1])
    }
    private func reviewHeader(group: Int) -> some View {
        MerchantR1SectionHeader(title: merchantR1("onboarding.review.group\(group)", locale),
                                actionTitle: merchantR1("onboarding.review.edit", locale)) {
            model.errorKey = nil
            model.step = group
        }
        .accessibilityIdentifier("merchant.onboarding.review.edit.\(group)")
    }
    /// The first of steps 1-3 with a missing answer; the review step when they are complete.
    private var firstIncompleteStep: Int {
        (1..<MerchantOnboardingSteps.review).first { model.draft.blocker(step: $0) != nil } ?? MerchantOnboardingSteps.review
    }
    /// MP publisherIdentity.identitySatisfied: a registered account passes; otherwise name, ID number and consent.
    private var reviewIdentityBlocker: String? {
        if model.coordinator.identityGate == .registered { return nil }
        return model.draft.identityBlocker() ?? model.draft.consentBlocker()
    }
    private func reviewRow(_ key: String, _ value: String) -> some View {
        // vf 12-11 (apply/index.wxss .preview-kv): 28 rpx text-secondary key (min 140 rpx) then the 28 rpx / 500 value,
        // left-aligned beside it, 24 rpx padding, no divider.
        MerchantApplyKeyValue(key: LocalizedStringKey(key), value: value)
            .merchantApplyRowInsets()
    }
    @ViewBuilder private var identitySection: some View {
        switch model.coordinator.identityGate {
        case .registered:
            // MP identityDoneHint: 已登记。如需变更实名信息，请联系平台客服。
            Section("merchant.onboarding.headline.identity") {
                CYStatusChip("merchant.onboarding.identity.registered", tone: .success, systemImage: "checkmark")
                Text("pqm.apply.identityDone")
                    .cyText(.meta)
                    .foregroundStyle(CYColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("merchant.onboarding.identity.done")
            }
        case .checking:
            Section("merchant.onboarding.headline.identity") { CYSkeleton(label: "merchant.onboarding.identity.checking") }
        case .required, .unchecked, .unavailable:
            // MP loadIdentityStatus treats a failed read as unregistered: the fields stay on screen either way.
            MerchantOnboardingIdentitySection(model: model)
            Section {
                if model.coordinator.identityGate == .required {
                    // Parity apply P0: the identity entered here is registered first when the application is submitted.
                    Text("merchant.onboarding.identity.registerOnSubmit").accessibilityIdentifier("merchant.onboarding.identityGate")
                    Text("merchant.onboarding.identity.regionalGate").cyText(.meta).foregroundStyle(MerchantMP.Palette.text3)
                } else {
                    Text("merchant.onboarding.identity.unavailable")
                    Button("merchant.onboarding.identity.recheck") { Task { await model.checkIdentity() } }
                }
            }
        }
    }
    /// Parity apply P1: source index.wxml:246-249 offers 重新提交 in place; it re-opens the same reviewed confirm.
    private var resubmitButton: some View {
        CYPillButton("merchant.onboarding.resubmit", style: .secondary) { model.prepare() }
            .disabled(model.isBusy)
            .accessibilityIdentifier("merchant.onboarding.resubmit")
    }
    @ViewBuilder private var submissionSection: some View {
        switch model.coordinator.submission {
        case .acknowledged:
            // MC7-02-5 (apply/index.wxml:253-300): 你的申请已提交, the receipt, the four-step timeline and 返回首页.
            Section {
                // vf 12-11 (apply/index.wxss .success): the 120 rpx success-green disc with the white check, 28 rpx above
                // the 58 rpx / 800 你的申请已提交, on the page (not in a card); 64 rpx above, 32 rpx below.
                VStack(spacing: MerchantMP.rpx(28)) {
                    Image(systemName: "checkmark")
                        .cyText(.sectionTitle, weight: .bold)
                        .foregroundStyle(MerchantMP.Palette.onPrimary)
                        .frame(width: MerchantMP.rpx(120), height: MerchantMP.rpx(120))
                        .background(MerchantMP.Palette.success, in: Circle())
                        .accessibilityHidden(true)
                    Text("merchant.apply.submitted.title")
                        .cyText(.pageTitle, weight: .heavy)
                        .foregroundStyle(MerchantMP.Palette.text)
                        .multilineTextAlignment(.center)
                        .accessibilityAddTraits(.isHeader)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, MerchantMP.rpx(64))
                .padding(.bottom, MerchantMP.rpx(32))
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("merchant.onboarding.submitted")
            }
            Section {
                MerchantApplyKeyValue(key: "merchant.onboarding.name", value: model.draft.name)
                    .merchantApplyRowInsets()
                MerchantApplyKeyValue(key: "merchant.onboarding.phone", value: model.draft.phone)
                    .merchantApplyRowInsets()
            }
            .listRowBackground(MerchantMP.Palette.surface)
            MerchantApplyTimelineSection(steps: MerchantApplyTimelineStep.submitted)
            Section {
                // MP .bottom .done-home: the one full-width primary 返回首页.
                CYPillButton("merchant.apply.submitted.home") { dismiss() }
                    .accessibilityIdentifier("merchant.onboarding.submitted.home")
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
            }
        case .outcomeUnknown:
            Section { Text("merchant.onboarding.outcomeUnknown").accessibilityIdentifier("merchant.onboarding.outcomeUnknown") }
        case .rejected(let failure):
            Section {
                Text("merchant.onboarding.rejectedByServer")
                if let message = failure.message, !message.isEmpty { Text(message) }
                resubmitButton
            }
        case .notSent: Section { Text("merchant.onboarding.notSent"); resubmitButton }
        case .checking, .submitting:
            Section { CYSkeleton(label: "merchant.onboarding.working") }
        default: EmptyView()
        }
    }
    @ViewBuilder private func statusSection(_ application: MerchantOnboardingApplication) -> some View {
        // vf 12-11 (apply/index.wxml:84-96): sec-label 商家入驻申请, then one white card — the status badge, the 28 rpx
        // status line, and the preview-kv rows (店铺名称 / 联系电话 / 店铺地址).
        Section {
            CYStatusChip(LocalizedStringKey(application.statusKey), tone: application.accountStatus == 2 || application.status == 2 ? .danger : application.status == 1 ? .success : .warning)
                .accessibilityIdentifier("merchant.onboarding.status")
                .merchantApplyRowInsets()
            Text(LocalizedStringKey(application.explanationKey))
                .cyText(.bodyCompact)
                .foregroundStyle(MerchantMP.Palette.text2)
                .fixedSize(horizontal: false, vertical: true)
                .merchantApplyRowInsets()
            if let reason = application.displayedReason {
                Text(reason)
                    .cyText(.bodyCompact)
                    .foregroundStyle(MerchantMP.Palette.text2)
                    .fixedSize(horizontal: false, vertical: true)
                    .merchantApplyRowInsets()
            }
            MerchantApplyKeyValue(key: "merchant.onboarding.name", value: application.name)
                .merchantApplyRowInsets()
            if !application.createTime.isEmpty {
                MerchantApplyKeyValue(key: "merchant.onboarding.submittedAt", value: application.createTime)
                    .merchantApplyRowInsets()
            }
            // MC7-02-5 / MC7-02-6: 联系电话 and a tappable 店铺地址 (opens Maps), as the MP status card shows.
            MerchantApplyKeyValue(key: "merchant.onboarding.phone", value: application.phone)
                .merchantApplyRowInsets()
            MerchantApplyAddressRow(name: application.name, address: application.address)
        } header: { MerchantApplySectionLabel(title: "vfMerchant.apply.statusHeader") }
        .listRowBackground(MerchantMP.Palette.surface)
        MerchantApplyTimelineSection(steps: MerchantApplyTimelineStep.status(application))
    }
    private var refreshButton: some View {
        CYPillButton("merchant.onboarding.checkAgain", style: .tertiary) { Task { await model.load() } }
            .disabled(model.isBusy).accessibilityIdentifier("merchant.onboarding.refresh")
    }
}

// MARK: - Identity step (owner 2026-11-16; verify-r1 Q2 changed)

/// 真实姓名 and 身份证号. The ID field takes 18 characters (digits, last may be X), has no autofill or suggestions, and
/// once you leave it shows only the masked form (110***********1234); tap to edit. Errors sit under the field they
/// belong to. The value is never logged (see `MerchantIdentityNumber`) and is redacted in system snapshots.
struct MerchantOnboardingIdentitySection: View {
    @ObservedObject var model: MerchantOnboardingModel
    private enum Field: Hashable { case name, idCard }
    @FocusState private var focus: Field?
    @State private var touchedName = false
    @State private var touchedID = false
    @Environment(\.cyPalette) private var palette

    // Each field reports its own problem (the draft's identityBlocker() stops at the first one).
    private var nameError: String? {
        guard touchedName || isIdentityError else { return nil }
        var probe = model.draft
        probe.idCardNumber = MerchantIdentityNumber("11010519491231002X")
        return probe.identityBlocker()
    }
    private var idError: String? {
        guard touchedID || isIdentityError else { return nil }
        var probe = model.draft
        probe.realName = "姓名"
        return probe.identityBlocker()
    }
    /// The wizard's 继续 / 提交 tapped with a problem here: show both fields' errors at once.
    private var isIdentityError: Bool { model.errorKey?.hasPrefix("merchant.onboarding.identity.") == true && model.errorKey != "merchant.onboarding.identity.required" }

    var body: some View {
        Section {
            // vf 12-11 (apply/index.wxml:225-243, .identity-bare): no white card — the labelled fields sit on the grey page
            // with the deeper bg-raised input fill (placeholders 与身份证一致 / 18 位).
            VStack(alignment: .leading, spacing: MerchantMP.rpx(12)) {
                MerchantApplyFieldLabel(title: "merchant.onboarding.identity.realName")
                TextField("vfMerchant.apply.realNamePlaceholder", text: $model.draft.realName)
                    .merchantApplyFieldBox(fill: MerchantMP.Palette.raised)
                    .accessibilityLabel(Text("merchant.onboarding.identity.realName"))
                    .textContentType(.name)
                    .autocorrectionDisabled()
                    .submitLabel(.next)
                    .focused($focus, equals: .name)
                    .onSubmit { touchedName = true; focus = .idCard }
                    .accessibilityIdentifier("merchant.onboarding.identity.realName")
                fieldError(nameError, id: "realName")
            }
            .merchantApplyRowInsets()
            .listRowBackground(Color.clear)
            VStack(alignment: .leading, spacing: MerchantMP.rpx(12)) {
                MerchantApplyFieldLabel(title: "merchant.onboarding.identity.idCard")
                // While masked, the raw field is not in the view tree at all, so neither VoiceOver nor UI tooling can
                // read the number; tapping the masked row brings the field back and focuses it.
                ZStack(alignment: .leading) {
                    if showsMasked {
                        Button { editingID = true } label: {
                            HStack {
                                Text(verbatim: model.draft.idCardNumber.masked)
                                    .cyText(.numericBody)
                                    .foregroundStyle(palette.textPrimary)
                                Spacer(minLength: CYSpacing.sm)
                                Image(systemName: "pencil").foregroundStyle(palette.textSecondary).accessibilityHidden(true)
                            }
                            .frame(minHeight: CYSpacing.minTouchTarget)
                            .contentShape(Rectangle())
                            .merchantApplyFieldBox(fill: MerchantMP.Palette.raised)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text("merchant.onboarding.identity.idCard"))
                        .accessibilityValue(Text("merchant.onboarding.identity.idCardEntered"))
                        .accessibilityHint(Text("merchant.onboarding.identity.idCardEditHint"))
                        .accessibilityIdentifier("merchant.onboarding.identity.idCardMasked")
                    } else {
                        TextField("vfMerchant.apply.idCardPlaceholder", text: idBinding)
                            .textContentType(nil)
                            .keyboardType(.asciiCapable)
                            .textInputAutocapitalization(.characters)
                            .autocorrectionDisabled()
                            .cyText(.numericBody)
                            .merchantApplyFieldBox(fill: MerchantMP.Palette.raised)
                            .accessibilityLabel(Text("merchant.onboarding.identity.idCard"))
                            .focused($focus, equals: .idCard)
                            .onAppear { if editingID { focus = .idCard } }
                            .accessibilityIdentifier("merchant.onboarding.identity.idCard")
                    }
                }
                .privacySensitive()
                fieldError(idError, id: "idCard")
            }
            .merchantApplyRowInsets()
            .listRowBackground(Color.clear)
        } header: {
            // MP sec-label 经营者实名 (apply/index.wxml:220).
            MerchantApplySectionLabel(title: "merchant.onboarding.headline.identity")
        } footer: {
            Label { Text("merchant.onboarding.identity.privacy") } icon: { Image(systemName: "lock.fill") }
                .cyText(.meta)
                .foregroundStyle(palette.textSecondary)
                .accessibilityIdentifier("merchant.onboarding.identity.privacy")
        }
        .onChange(of: focus) { old, _ in
            if old == .name { touchedName = true }
            if old == .idCard { touchedID = true; editingID = false }
        }
        consentSection
    }

    // MARK: PIPL consent (Figma `182:7628` unchecked, `406:9580` checked)

    @Environment(\.locale) private var locale
    @State private var showsRule = false
    private static let ruleURL = URL(string: "questify-legal://merchant-identity-rule")!

    /// 我已阅读并同意《个人信息处理规则》: the rule is a link; tapping anywhere else on the row toggles the box.
    /// Starts unchecked; 继续 stays disabled with the hint 勾选同意后才能继续 until it is checked.
    private var consentText: AttributedString {
        var prefix = AttributedString(appLocalized("merchant.onboarding.identity.consent.prefix", locale: locale))
        prefix.foregroundColor = palette.textSecondary
        var rule = AttributedString(appLocalized("merchant.onboarding.identity.consent.rule", locale: locale))
        rule.link = Self.ruleURL
        rule.foregroundColor = palette.info
        rule.underlineStyle = .single
        return prefix + rule
    }

    private var consentSection: some View {
        Section {
            HStack(alignment: .firstTextBaseline, spacing: CYSpacing.sm) {
                Image(systemName: model.draft.identityConsent ? "checkmark.square.fill" : "square")
                    .cyText(.sectionTitle)
                    .foregroundStyle(model.draft.identityConsent ? palette.textPrimary : palette.textSecondary)
                    .contentTransition(.symbolEffect(.replace))
                Text(consentText)
                    .cyText(.meta)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(minHeight: CYSpacing.minTouchTarget)
            .contentShape(Rectangle())
            .onTapGesture { model.draft.identityConsent.toggle() }
            .sensoryFeedback(.selection, trigger: model.draft.identityConsent)
            .environment(\.openURL, OpenURLAction { url in
                guard url == Self.ruleURL else { return .systemAction }
                showsRule = true
                return .handled
            })
            .accessibilityRepresentation {
                Toggle(isOn: $model.draft.identityConsent) { Text("merchant.onboarding.identity.consent.label") }
            }
            .accessibilityAction(named: Text("merchant.onboarding.identity.consent.openRule")) { showsRule = true }
            .accessibilityIdentifier("merchant.onboarding.identity.consent")
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 0, leading: CYSpacing.xs, bottom: 0, trailing: CYSpacing.xs))
        }
        .cySheet(isPresented: $showsRule) {
            Group {
                NavigationStack {
                    SettingsLegalDocumentView(type: .privacyPolicy, market: RegionalLaunchConfiguration.market,
                                              reader: SettingsBundledLegalReader(privacyPolicyApproved:
                                                RegionalLaunchConfiguration.composition.reviewed?.legalCatalogApproved == true))
                        .toolbar {
                            ToolbarItem(placement: .topBarTrailing) {
                                Button("action.close") { showsRule = false }
                            }
                        }
                }
                .presentationDragIndicator(.visible)
            }
            .presentationDetents([.medium, .large]).presentationDragIndicator(.visible)
        }
    }

    @State private var editingID = false
    private var showsMasked: Bool { !editingID && focus != .idCard && !model.draft.idCardNumber.normalized.isEmpty }

    /// Digits and X only, at most 18; lower-case x becomes X.
    private var idBinding: Binding<String> {
        Binding(get: { model.draft.idCardNumber.rawValue }, set: { new in
            let cleaned = String(new.uppercased().filter { ($0.isASCII && $0.isNumber) || $0 == "X" }.prefix(18))
            if cleaned != model.draft.idCardNumber.rawValue { model.draft.idCardNumber = MerchantIdentityNumber(cleaned) }
        })
    }

    @ViewBuilder private func fieldError(_ key: String?, id: String) -> some View {
        if let key {
            Label { Text(LocalizedStringKey(key)) } icon: { Image(systemName: "exclamationmark.circle.fill") }
                .cyText(.meta)
                .foregroundStyle(CYColor.dangerText)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("merchant.onboarding.identity.error.\(id)")
        }
    }
}

/// Figma 182:7693: N equal segments, filled up to the current step. Announced as "第 3 步，共 4 步".
struct MerchantOnboardingProgressBar: View {
    let step: Int
    let count: Int
    @Environment(\.cyPalette) private var palette
    @QuestifyReduceMotion private var reduceMotion

    var body: some View {
        // vf 12-11 (apply/index.wxss .progress-segment): 6 rpx pill segments, 8 rpx gap, text-primary / border-subtle.
        HStack(spacing: MerchantMP.rpx(8)) {
            ForEach(1...max(count, 1), id: \.self) { index in
                Capsule(style: .continuous)
                    .fill(index <= step ? MerchantMP.Palette.text : MerchantMP.Palette.border)
                    .frame(height: MerchantMP.rpx(6))
            }
        }
        .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: step)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("merchant.onboarding.progress \(min(step, count)) \(count)"))
        .accessibilityIdentifier("merchant.onboarding.progress")
    }
}

// MARK: - vf 12-11 mini-program apply styling (pages/merchant/apply/index.wxss)

/// MP `.fl`: 24 rpx / 600 text-primary field label; required fields end in the red `*` (hidden from VoiceOver — the
/// field's own label carries it).
struct MerchantApplyFieldLabel: View {
    let title: LocalizedStringKey
    var required: Bool = true

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: MerchantMP.rpx(8)) {
            Text(title)
                .cyText(.meta, weight: .semibold)
                .foregroundStyle(MerchantMP.Palette.text)
            if required {
                Text(verbatim: "*")
                    .cyText(.bodyCompact)
                    .foregroundStyle(MerchantMP.Palette.danger)
                    .accessibilityHidden(true)
            }
        }
    }
}

/// MP `.sec-label`: 24 rpx text-secondary over a card, 8 rpx in from the card edge.
struct MerchantApplySectionLabel: View {
    let title: LocalizedStringKey

    var body: some View {
        Text(title)
            .cyText(.meta)
            .foregroundStyle(MerchantMP.Palette.text3)
            .textCase(nil)
            .padding(.leading, MerchantMP.rpx(8))
    }
}

/// MP `.preview-kv`: the 28 rpx text-secondary key (at least 140 rpx wide) and the 28 rpx / 500 value beside it.
struct MerchantApplyKeyValue: View {
    let key: LocalizedStringKey
    let value: String

    var body: some View {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        HStack(alignment: .firstTextBaseline, spacing: MerchantMP.rpx(16)) {
            Text(key)
                .cyText(.bodyCompact)
                .foregroundStyle(MerchantMP.Palette.text3)
                .frame(minWidth: MerchantMP.rpx(140), alignment: .leading)
            Text(verbatim: trimmed.isEmpty ? "—" : trimmed)
                .cyText(.bodyCompact, weight: .medium)
                .foregroundStyle(MerchantMP.Palette.text)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }
}

private extension View {
    /// MP `.fi` / `.field-control`: 92 rpx tall, 20 rpx side padding, 16 rpx radius, 28 rpx text-primary.
    func merchantApplyFieldBox(fill: Color = MerchantMP.Palette.subtle) -> some View {
        self
            .cyText(.bodyCompact)
            .foregroundStyle(MerchantMP.Palette.text)
            .padding(.horizontal, MerchantMP.rpx(20))
            .frame(maxWidth: .infinity, minHeight: MerchantMP.rpx(92), alignment: .leading)
            .background(fill, in: RoundedRectangle(cornerRadius: MerchantMP.Metric.smallRadius, style: .continuous))
    }

    /// Rows of an MP `apply-card` (28 rpx card padding, 32 rpx between fields, no dividers).
    func merchantApplyRowInsets() -> some View {
        self
            .listRowInsets(EdgeInsets(top: MerchantMP.rpx(16), leading: MerchantMP.rpx(28),
                                      bottom: MerchantMP.rpx(16), trailing: MerchantMP.rpx(28)))
            .listRowSeparator(.hidden)
    }
}

/// Root-injected `api/role/info` ownedClubs read and the club governance page (pages/club/governance/index?clubId=).
struct MerchantOwnedClubHandoverAction {
    var read: @MainActor () async throws -> [MerchantOwnedClubHandoverItem]
    var destination: (@MainActor (Int) -> AnyView)?
}

private struct MerchantOwnedClubHandoverActionKey: EnvironmentKey {
    static let defaultValue: MerchantOwnedClubHandoverAction? = nil
}

extension EnvironmentValues {
    var merchantOwnedClubHandover: MerchantOwnedClubHandoverAction? {
        get { self[MerchantOwnedClubHandoverActionKey.self] }
        set { self[MerchantOwnedClubHandoverActionKey.self] = newValue }
    }
}
