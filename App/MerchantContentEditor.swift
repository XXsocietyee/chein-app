import SwiftUI
import UIKit

@MainActor struct MerchantContentEditView: View {
    enum Kind {
        case apply(Int), registrationCreate(topicID: Int, nodeID: Int), registrationEdit(Int), chapterNode(Int), placement, npc(Int), voice(Int)
        case auditApplication(Int), auditNode(Int), station(nodeID: Int, action: MerchantStationAction)
    }
    let service: any MerchantContentServing
    let query: MerchantContentQuery
    let kind: Kind
    let placeSearch: (any PublishingPlaceSearching)?
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var addressScenePhase
    @StateObject private var addressChoice = MerchantCityAddressChoice()
    @StateObject private var model: MerchantContentViewModel
    @StateObject private var cityTemplateHandoff = MerchantCityTemplateHandoffModel()
    @State private var text: [String: String] = [:]
    @State private var checked: [String: Bool] = [:]
    @State private var availabilityReplacement: MerchantRegistrationAvailability?
    @State private var availabilityEditor: MerchantRegistrationAvailabilityPicker.Session?
    @State private var templateID = 0
    /// Source merchantapply 可配合日期 range (create only); nil until the merchant chooses it.
    @State private var applyDays: ClosedRange<Date>?
    @State private var applyStart = Date()
    @State private var applyEnd = Date()
    @State private var pauseFallback: MerchantStationPauseChoice?
    @State private var approve = true
    /// R7-PC-B3-2: MP merchantapply location/photo picker sheet.
    @State private var showApplyPicker = false
    /// R7-PC-B3-3: MP merchantapply target summary lines (topicName / chapterName / nodeName from the link).
    var applyTarget: [String]? = nil
    /// R7-PC-B3-3: MP merchantapply 你的门店 card (index.js:225-262 `/api/merchant/info`); nil hides the section.
    @State private var applyShop: MerchantApplyShop?
    @State private var showsApplyProgress = false
    @State private var showsApplySignIn = false
    /// pp7 (MP merchantapply validateForm): field errors show only after the grey submit is tapped.
    @State private var applyShowsErrors = false
    /// pp7 (MP cy-date-range-sheet 选择可配合日期 / cy-sheet 可配合时间): the two time pickers are sheets opened from their rows.
    @State private var showsApplyDates = false
    @State private var showsApplyHours = false
    @Environment(\.merchantApplyShopService) private var makeApplyShopService
    @Environment(\.playerContentImageUploader) private var imageUploader
    private struct AddressConfirmation: Equatable {
        let scope: UUID
        let observedAt: Date
        let generation: UUID
        let fields: [String: Data]
    }
    @State private var addressConfirmation: AddressConfirmation?
    @State private var addressGeneration = UUID()
    @State private var dirty = false
    @State private var discard = false
    @State private var placementTemplateReturnReadback = false
    @State private var placementTemplateProtectedReadback: Date?
    @Environment(\.dismiss) private var dismiss
    init(service: any MerchantContentServing, query: MerchantContentQuery, kind: Kind, placeSearch: (any PublishingPlaceSearching)? = nil,
         applyTarget: [String]? = nil) {
        self.service = service; self.query = query; self.kind = kind; self.placeSearch = placeSearch; self.applyTarget = applyTarget
        _model = StateObject(wrappedValue: .init(service: service, query: query))
    }
    private var c: MerchantContentCoordinator { model.coordinator }
    private var availabilityContext: MerchantRegistrationAvailabilityPicker.Context? {
        guard case .registrationEdit(let id) = kind, c.isCurrent, let snapshot = c.snapshot else { return nil }
        return .init(scope: snapshot.scope, registrationID: id, observedAt: snapshot.observedAt)
    }
    private var registrationWritesGated: Bool {
        switch kind { case .apply, .registrationCreate, .registrationEdit: return true; default: return false }
    }
    private var canEditAvailability: Bool {
        availabilityContext != nil && !c.busy && !c.locked && c.review == nil && c.receipt == nil
    }
    private func applyAvailability(_ replacement: MerchantRegistrationAvailability?,
                                   expected: MerchantRegistrationAvailabilityPicker.Context?,
                                   source: MerchantRegistrationAvailabilitySource?) -> Bool {
        guard canEditAvailability, availabilityContext == expected,
              c.snapshot.map({ MerchantRegistrationAvailabilitySource($0.value) }) == source else { return false }
        availabilityReplacement = replacement; dirty = true; model.cancel(); return true
    }
    var body: some View {
        let currentAvailabilityContext = availabilityContext
        let currentAvailabilitySource = c.snapshot.map { MerchantRegistrationAvailabilitySource($0.value) }
        let renderedScope = service.scope
        let applyGate = registrationLoadGate
        Form {
            Group {
                if let applyGate {
                    applyGate
                } else {
                    Section { MerchantContentStatus(model: model, allowsReload: !dirty, reload: {
                        guard service.scope == renderedScope, !dirty, !c.busy, !c.locked else { return }
                        addressGeneration = UUID()
                        await model.load()
                    }) }
                }
                // Registration create/edit has no live write grant yet: say so up front instead of after the review sheet.
                if applyGate == nil, registrationWritesGated, !service.permitsWrites { Section { MerchantContentBoundary() } }
                // Keep this entry mounted while the parent's existing read clears its snapshot.
                if case .placement = kind { Section { MerchantCityTemplateHandoffField(binding: placementTemplateBinding, model: cityTemplateHandoff) } }
                if availabilityReplacement != nil, c.receipt != nil, c.snapshot == nil, !c.busy {
                    Button("merchant.registrationAvailability.retryReadback") {
                        Task {
                            availabilityReplacement = nil; text = [:]; dirty = false
                            addressGeneration = UUID(); await model.load(); if c.isCurrent, let source = c.snapshot { seed(source) }
                        }
                    }.accessibilityIdentifier("merchant.registrationAvailability.retryReadback")
                }
                if let progressTopicID = applySuccessTopicID {
                    applySuccessSection(topicID: progressTopicID)
                } else if c.isCurrent, let source = c.snapshot {
                    fields(source)
                    Section {
                        if case .placement = kind, !MerchantCityQuota(catalog: source.value["catalog"]).canPlace {
                            Text("merchant.cityQuota.reviewBlocked").foregroundStyle(.secondary)
                        } else if let command = try? command(source) {
                            let renderedAddress = addressContext(source)
                            let renderedDraft = placementTemplateLocalDraft
                            Button(LocalizedStringKey(primaryActionKey)) {
                                if case .placement = kind {
                                    guard c.isCurrent, !c.busy, !c.locked, c.review == nil, c.receipt == nil,
                                          MerchantCityTemplateHandoff.sameSnapshot(c.snapshot, source),
                                          addressConfirmation == renderedAddress,
                                          addressContext(source) == renderedAddress,
                                          placementTemplateLocalDraft == renderedDraft,
                                          let currentCommand = try? self.command(source) else { return }
                                    model.prepare(currentCommand)
                                } else { model.prepare(command) }
                            }
                                .buttonStyle(CYDSButtonStyle(kind: .primary, isLoading: c.busy))
                                .disabled(c.busy || c.locked || c.receipt != nil)
                                .listRowBackground(Color.clear)
                                .listRowInsets(EdgeInsets())
                                .accessibilityIdentifier("merchant.content.review")
                        } else if isRegistrationForm {
                            // MP merchantapply onSubmitDisabledTap → validateForm: the grey button stays, a tap puts each
                            // problem under its own field (pp7: no list of missing items under the time group).
                            Button(LocalizedStringKey(primaryActionKey)) { applyShowsErrors = true }
                                .buttonStyle(CYDSButtonStyle(kind: .primary))
                                .opacity(0.45)
                                .listRowBackground(Color.clear)
                                .listRowInsets(EdgeInsets())
                                .accessibilityIdentifier("merchantApply.submit.why")
                        } else { Text("merchant.content.completeFields").foregroundStyle(.secondary) }
                    }
                } else if c.busy { ProgressView("merchant.loading") }
            }
            .listRowBackground(CYDS.Tone.card)
        }
        .scrollContentBackground(.hidden)
        // vf 12-11: MP merchantapply sits on the merchant page floor (`--cy-bg-page` hex F3F4F4) with cards 12 rpx apart.
        .background(isRegistrationForm ? CYColor.bgPage : CYDS.Tone.bg)
        .listSectionSpacing(isRegistrationForm ? ListSectionSpacing.compact : .default)
        .cyTransparentEdgeNav()
        .accessibilityIdentifier("merchant.content.editor")
        .task(id: service.scope) { await loadApplyShop() }
        .navigationDestination(isPresented: $showsApplyProgress) {
            if let topicID = applySuccessTopicID {
                MerchantContentDocumentView(service: service, query: .project(topicID: topicID), focusedTopicID: topicID)
            }
        }
        .cySheet(isPresented: $showApplyPicker) {
            NavigationStack {
                MerchantApplyPickerGapView(location: applyLocationBinding, ruleInstructions: binding("activityDesc"),
                                           uploadedPicURLs: applyPicBinding, writesEnabled: service.permitsWrites, showsSubmit: false)
                    .environment(\.playerContentImageUploader, imageUploader)
                    .navigationTitle(Text("merchantApply.location.title"))
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) { Button("common.done") { showApplyPicker = false } }
                    }
            }
        }
        // pp7: MP cy-date-range-sheet 选择可配合日期 and the 可配合时间 sheet (start 至 end, 完成). Tier 2 layered sheets.
        .cyLayeredSheet(isPresented: $showsApplyDates) {
            PP7ApplyDateRangeSheet(start: applyDays?.lowerBound ?? Date(), end: applyDays?.upperBound ?? Date()) { start, end in
                applyStart = start; applyEnd = max(start, end); applyDays = start...max(start, end)
                dirty = true; model.cancel(); showsApplyDates = false
            }
        }
        .cyLayeredSheet(isPresented: $showsApplyHours, detents: [.medium]) {
            PP7ApplyHoursSheet(current: text["cooperateDate"] ?? "") { value in
                binding("cooperateDate").wrappedValue = value
                showsApplyHours = false
            }
        }
        .modifier(MerchantRegistrationAvailabilityPresentation(editor: $availabilityEditor,
            context: currentAvailabilityContext, source: currentAvailabilitySource,
            replacement: availabilityReplacement, canEdit: canEditAvailability,
            apply: { applyAvailability($0, expected: currentAvailabilityContext, source: currentAvailabilitySource) }))
        .modifier(MerchantCityTemplateHandoffPresentation(model: cityTemplateHandoff, binding: placementTemplateBinding))
        .background {
            if case .placement = kind {
                if let attachment = addressChoice.attachment {
                    MerchantCityAddressChoiceLifetime(owner: addressChoice, attachment: attachment).id(attachment)
                }
                if let original = addressChoice.item {
                    MerchantCityAddressChoicePresentation(owner: addressChoice, original: original,
                        current: { addressChoiceSource }, apply: applyChosenAddress).id(original.id)
                }
            }
        }
        .onAppear { if case .placement = kind { addressChoice.appear(active: addressScenePhase == .active) } }
        .onChange(of: addressScenePhase) { _, phase in addressChoice.sceneChanged(active: phase == .active) }
        .onChange(of: service.scope) { _, _ in addressChoice.invalidate() }
        .appNavigationTitle(key: navigationTitleKey).navigationBarTitleDisplayMode(.inline)
        .cySheet(isPresented: $showsApplySignIn) { LoginView(intent: .merchant) }
        .task(id: service.scope) { addressGeneration = UUID(); addressConfirmation = nil; placementTemplateReturnReadback = false; placementTemplateProtectedReadback = nil; text = [:]; availabilityReplacement = nil; pauseFallback = nil; dirty = false; addressGeneration = UUID(); await model.load(); if c.isCurrent, let s = c.snapshot { seed(s) } }
        // type-and-chrome §3: one exit guard — system back while clean; the same-looking guarded back asks first while dirty.
        .cyGuardedBack(when: dirty) { discard = true }
        .interactiveDismissDisabled(dirty || c.busy)
        .cyModalConfirm(
            isPresented: $discard,
            // pp7: MP merchantapply onSheetRequestClose copy (放弃这次报名？ / 继续填写 / 放弃) on the registration form.
            title: appLocalized(isRegistrationForm ? "pp7.merchantApply.discard.title" : "merchant.content.discardTitle", locale: locale),
            message: isRegistrationForm ? appLocalized("pp7.merchantApply.discard.message", locale: locale) : "",
            cancelTitle: appLocalized(isRegistrationForm ? "club.ops.create.keep" : "merchant.content.keepEditing", locale: locale),
            confirmTitle: appLocalized(isRegistrationForm ? "pp7.merchantApply.discard.confirm" : "merchant.content.discard", locale: locale),
            isDestructive: true,
            onCancel: { discard = false },
            onConfirm: { discard = false; model.invalidate(); dismiss() }
        )
        .cySheet(item: Binding(get: { c.isCurrent ? c.review : nil }, set: { if $0 == nil { model.cancel() } })) {
            MerchantContentReviewView(model: model, review: $0)
                .cyDomainSheet(detents: [.half, .full])
                .themeDomain(.merchant)
        }
        .onChange(of: c.snapshot?.observedAt) { _, _ in
            if availabilityReplacement != nil, c.receipt != nil, let s = c.snapshot {
                text = [:]; availabilityReplacement = nil; seed(s)
            } else if !dirty, !placementTemplateReturnReadback, let s = c.snapshot, s.observedAt != placementTemplateProtectedReadback { seed(s) }
        }
        .onChange(of: service.scope) { _, _ in addressGeneration = UUID(); addressConfirmation = nil; placementTemplateReturnReadback = false; placementTemplateProtectedReadback = nil; model.invalidate(); text = [:]; checked = [:]; availabilityReplacement = nil; pauseFallback = nil; dirty = false }
    }
    // This Boolean records unchanged local confirmation intent only.
    // prepare() still requires exact current scope, fields and observedAt.
    private var placementTemplateLocalDraft: MerchantCityTemplateLocalDraft {
        .init(fields: text, templateID: templateID, confirmedAddress: addressConfirmation != nil, dirty: dirty)
    }
    private var placementTemplateBinding: MerchantCityTemplateHandoffBinding {
        .init(scope: { service.scope }, isAuthenticated: { service.isAuthenticated },
              snapshot: { c.snapshot }, draft: { placementTemplateLocalDraft },
              canOpen: { c.isCurrent && !c.busy && !c.locked && c.review == nil && c.receipt == nil },
              canReload: { service.isAuthenticated && !c.busy && !c.locked && c.review == nil && c.receipt == nil },
              reload: {
            placementTemplateReturnReadback = true
            addressGeneration = UUID(); await model.load()
            // SwiftUI may deliver observedAt after this closure returns; retain its exact stamp.
            placementTemplateProtectedReadback = c.snapshot?.observedAt
            placementTemplateReturnReadback = false
        }, apply: { original, id, refreshed in
            guard c.isCurrent, !c.busy, !c.locked, c.review == nil, c.receipt == nil,
                  placementTemplateLocalDraft == original,
                  MerchantCityTemplateHandoff.sameSnapshot(c.snapshot, refreshed),
                  let merchantID = refreshed.access.merchantID,
                  (try? MerchantCityTemplateHandoff.returnedTemplate(id: id, snapshot: refreshed,
                      scope: service.scope, merchantID: merchantID)) != nil else { return false }
            templateID = id; dirty = true; model.cancel(); return true
        })
    }
    private var addressChoiceSource: MerchantCityAddressChoice.Source? {
        guard case .placement = kind, service.isAuthenticated, c.isCurrent, !c.busy, !c.locked,
              c.review == nil, c.receipt == nil, let snapshot = c.snapshot,
              let merchantID = snapshot.access.merchantID else { return nil }
        return .init(scope: service.scope, observedAt: snapshot.observedAt, merchantID: merchantID,
            templateID: templateID, addressGeneration: addressGeneration, fields: text.mapValues { Data($0.utf8) },
            addressConfirmed: addressConfirmation == addressContext(snapshot))
    }
    private func applyChosenAddress(_ original: MerchantCityAddressChoice.Source, _ place: PublishingPlace) -> Bool {
        guard addressChoiceSource == original, let snapshot = c.snapshot else { return false }
        text = MerchantCityAddressChoice.replacingAddress(in: text, with: place)
        addressGeneration = UUID(); addressConfirmation = addressContext(snapshot)
        dirty = true; model.cancel(); return true
    }
    /// MP merchantapply phase `success` (index.wxml:173-216): the registration was created or saved.
    private var applySuccessTopicID: Int? {
        guard c.isCurrent, c.receipt != nil, availabilityReplacement == nil, !c.busy, !c.locked else { return nil }
        switch kind {
        case .registrationCreate(let topicID, _): return topicID
        case .registrationEdit: return c.snapshot?.value["topicId"].integer ?? 0
        default: return nil
        }
    }
    private var isApplyEdit: Bool { if case .registrationEdit = kind { return true }; return false }
    /// G2 pages-ops (MP topic/merchantapply/index.wxml:21): 商家报名 / 修改报名 head the form.
    /// After submit the nav title becomes 提交成功 / 修改已保存 (index.wxml:21 `nav-title`).
    private var navigationTitleKey: String {
        if applySuccessTopicID != nil {
            return isApplyEdit ? "merchantApply.success.saved" : "merchant.onboarding.submittedTitle"
        }
        switch kind {
        case .registrationCreate: return "merchantApply.title.create"
        case .registrationEdit: return "merchant.content.edit"
        default: return "merchant.content." + query.key
        }
    }
    private var isRegistrationForm: Bool {
        switch kind { case .registrationCreate, .registrationEdit: return true; default: return false }
    }
    /// MP load states (index.wxml:32-47): 登录后填写报名 / 登录, or 报名信息加载失败 / 重试.
    private var registrationLoadGate: AnyView? {
        guard isRegistrationForm, c.snapshot == nil, !c.busy, applySuccessTopicID == nil else { return nil }
        // pp7 (Liquid Dark): each MP cy-error / cy-empty load state is the one outlined empty state.
        if c.issue == "merchant.content.signedOut" {
            return AnyView(CYEmptyState(systemImage: "person.crop.circle.badge.exclamationmark",
                                        "pp7.merchantApply.signInTitle",
                                        actionTitle: "auth.signIn",
                                        actionIdentifier: "merchantApply.signIn",
                                        actionStyle: .primary,
                                        action: { showsApplySignIn = true })
                .accessibilityIdentifier("merchantApply.signInState"))
        }
        if c.issue == "merchant.content.loadFailed" {
            let message = c.serverMessage.flatMap { $0.isEmpty ? nil : $0 }
            return AnyView(CYEmptyState(systemImage: "exclamationmark.triangle",
                                        "pp7.merchantApply.loadFailed",
                                        detailVerbatim: message,
                                        actionTitle: "action.retry",
                                        actionIdentifier: "merchantApply.reload",
                                        action: { Task { addressGeneration = UUID(); await model.load() } })
                .accessibilityIdentifier("merchantApply.loadFailed"))
        }
        // MP index.wxml:44-46: 403 is a permission empty, not a retryable load failure. No retry button.
        if c.issue == "merchant.content.denied" {
            let message = c.serverMessage.flatMap { $0.isEmpty ? nil : $0 }
            return AnyView(CYEmptyState(systemImage: "lock",
                                        LocalizedStringKey(isApplyEdit ? "merchantApplyXcx.editBlockTitle" : "pp7.merchantApply.identityBlocked"),
                                        detail: message == nil ? "pp7.merchantApply.stateBlocked" : nil,
                                        detailVerbatim: message,
                                        actionTitle: "action.back",
                                        actionIdentifier: "merchantApply.permission.back",
                                        action: { dismiss() })
                .accessibilityIdentifier("merchantApply.permission"))
        }
        return nil
    }
    /// MP `isRejectedRegistration`: status 2 or 3 with auditStatus 2.
    private var applyResubmittedAfterRejection: Bool {
        guard isApplyEdit, let value = c.snapshot?.value else { return false }
        let status = value["status"].integer
        let audit = value["auditStatus"].integer
        return (status == 2 || status == 3) && audit == 2
    }
    /// G2 pages-ops (MP topic/merchantapply/index.wxml:203-206): 提交报名 / 保存修改; other editors keep 下一步.
    private var primaryActionKey: String {
        switch kind {
        case .registrationCreate: return "merchantApply.submit"
        case .registrationEdit: return "merchantApply.saveEdit"
        default: return "merchant.content.review"
        }
    }
    @ViewBuilder private func applySuccessSection(topicID: Int) -> some View {
        Section {
            MerchantApplySuccessSummaryView(
                saved: isApplyEdit,
                lines: applyTarget ?? [],
                resubmitted: applyResubmittedAfterRejection,
                onViewProgress: topicID > 0 ? { showsApplyProgress = true } : nil,
                // MP shows 返回商家首页 only after an edit (index.wxml:208-210).
                onBackHome: isApplyEdit ? { dismiss() } : nil)
        }
        .accessibilityIdentifier("merchantApply.success")
    }
    /// MP `.ma-shop-note` + `.ma-shop`: a title-size bold 你的门店 over one white card (10/12 pt inset, 14 pt radius) —
    /// cover 100 x 72 on the left, then 营业时间 caption, store name title-size bold, address body (opens the map).
    @ViewBuilder private func applyShopSection(_ shop: MerchantApplyShop) -> some View {
        Section {
            HStack(alignment: .center, spacing: MAMP.rpx(24)) {
                if let cover = shop.cover {
                    CYAsyncImage(url: cover) { image in
                        image.resizable().scaledToFill()
                    } placeholder: { CYColor.bgSurfaceSubtle }
                    .frame(width: MAMP.rpx(200), height: MAMP.rpx(144))
                    .clipShape(RoundedRectangle(cornerRadius: MAMP.fieldRadius, style: .continuous))
                    .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: MAMP.rpx(8)) {
                    if !shop.businessTime.isEmpty {
                        Text(verbatim: shop.businessTime).cyText(.caption).foregroundStyle(CYColor.textSecondary)
                    }
                    if !shop.name.isEmpty {
                        Text(verbatim: shop.name).cyText(.sectionTitle, weight: .bold).foregroundStyle(CYColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if !shop.address.isEmpty {
                        // MP 第九轮 m1-9: the store address opens the map.
                        if let mapURL = shop.mapURL {
                            Link(destination: mapURL) {
                                Text(verbatim: shop.address).cyText(.bodyCompact).foregroundStyle(CYColor.textSecondary)
                                    .multilineTextAlignment(.leading)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        } else {
                            Text(verbatim: shop.address).cyText(.bodyCompact).foregroundStyle(CYColor.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, MAMP.rpx(24)).padding(.vertical, MAMP.rpx(20))
            .background(CYColor.bgSurface, in: RoundedRectangle(cornerRadius: MAMP.cardRadius, style: .continuous))
            .modifier(MAMPRow())
        } header: {
            MAMPGroupHead(title: "merchantApply.shop.title")
        }
        .accessibilityIdentifier("merchantApply.shop")
    }
    private func loadApplyShop() async {
        switch kind { case .registrationCreate, .registrationEdit: break; default: return }
        applyShop = nil
        guard let gap = makeApplyShopService?() else { return }
        let scope = service.scope
        let reply = await gap.fetchMerchantPrefillInfo()
        guard !Task.isCancelled, service.scope == scope, case .ok(let data, _) = reply else { return }
        applyShop = MerchantApplyShop(data)
        prefillApplyHoursFromShop()
    }
    private func binding(_ name: String) -> Binding<String> { Binding(get: { text[name] ?? "" }, set: {
        if Self.addressFields.contains(name), text[name]?.utf8.elementsEqual($0.utf8) != true { addressGeneration = UUID(); addressConfirmation = nil }
        text[name] = $0; dirty = true; model.cancel()
    }) }
    private static let addressFields = ["name", "address", "latitude", "longitude", "cityCode"]
    /// R7-PC-B3-2: the picker writes address/latitude/longitude through the same dirty-tracking field bindings.
    private var applyLocationBinding: Binding<MerchantApplyLocationSelection?> {
        Binding(get: {
            let address = (text["address"] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !address.isEmpty, let lat = Double(text["latitude"] ?? ""), let lng = Double(text["longitude"] ?? "") else { return nil }
            return MerchantApplyLocationSelection(address: address, latitude: lat, longitude: lng)
        }, set: { selection in
            binding("address").wrappedValue = selection?.address ?? ""
            binding("latitude").wrappedValue = selection.map { String($0.latitude) } ?? ""
            binding("longitude").wrappedValue = selection.map { String($0.longitude) } ?? ""
        })
    }
    /// MP merchantapply keeps photos as one comma-joined `picUrl` (index.js:504-508), at most 9.
    private var applyPicBinding: Binding<[String]> {
        Binding(get: { (text["picUrl"] ?? "").split(separator: ",").map(String.init).filter { !$0.isEmpty } },
                set: { binding("picUrl").wrappedValue = $0.prefix(MerchantApplyXcx.maximumPhotos).joined(separator: ",") })
    }
    /// MP textarea maxlength 500 (index.wxml:102-104).
    private var applyRuleBinding: Binding<String> {
        Binding(get: { text["activityDesc"] ?? "" }, set: { binding("activityDesc").wrappedValue = String($0.prefix(500)) })
    }
    /// MP index.wxml:110-129: empty state is the grey 上传现场照片 box (plus glyph, 5:3 hint); with photos, a grid of
    /// 100 pt tiles (radius-sm) and a 添加照片 tile, both opening the same picker.
    @ViewBuilder private var applyPhotoRow: some View {
        let photos = applyPicBinding.wrappedValue
        VStack(alignment: .leading, spacing: MAMP.rpx(12)) {
            MAMPFieldLabel(title: "merchantApply.pic.title", required: true)
            Button { showApplyPicker = true } label: {
                if photos.isEmpty {
                    VStack(spacing: MAMP.rpx(12)) {
                        HStack(spacing: MAMP.rpx(8)) {
                            Image(systemName: "plus").accessibilityHidden(true)
                            Text("pp7.merchantApply.pic.upload")
                        }
                        .cyText(.bodyCompact).foregroundStyle(CYColor.textSecondary)
                        Text("merchantApplyXcx.photosHint").cyText(.caption).foregroundStyle(CYColor.textPlaceholder)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, MAMP.rpx(52)).padding(.horizontal, MAMP.rpx(28))
                    .background(CYColor.bgSurfaceSubtle, in: RoundedRectangle(cornerRadius: MAMP.fieldRadius, style: .continuous))
                    .contentShape(Rectangle())
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: MAMP.rpx(200), maximum: MAMP.rpx(200)), spacing: MAMP.rpx(16), alignment: .leading)],
                              alignment: .leading, spacing: MAMP.rpx(16)) {
                        ForEach(Array(photos.enumerated()), id: \.offset) { _, raw in
                            Group {
                                if let url = URL(string: raw) {
                                    CYAsyncImage(url: url) { image in image.resizable().scaledToFill() } placeholder: { CYColor.bgSurfaceSubtle }
                                } else {
                                    CYColor.bgSurfaceSubtle
                                }
                            }
                            .frame(width: MAMP.rpx(200), height: MAMP.rpx(200))
                            .clipShape(RoundedRectangle(cornerRadius: MAMP.tileRadius, style: .continuous))
                            .accessibilityHidden(true)
                        }
                        VStack(spacing: MAMP.rpx(6)) {
                            Image(systemName: "plus").cyText(.sectionTitle).accessibilityHidden(true)
                            Text("pp7.merchantApply.pic.add").cyText(.caption)
                        }
                        .foregroundStyle(CYColor.textSecondary)
                        .frame(width: MAMP.rpx(200), height: MAMP.rpx(200))
                        .background(CYColor.bgSurfaceSubtle, in: RoundedRectangle(cornerRadius: MAMP.tileRadius, style: .continuous))
                    }
                    .contentShape(Rectangle())
                }
            }
            .buttonStyle(.cyPressable)
            .accessibilityIdentifier("merchantApply.pic.open")
            .accessibilityValue(Text("a11y.value.ofTotal \(photos.count) \(MerchantApplyXcx.maximumPhotos)"))
        }
    }
    private func addressContext(_ source: MerchantContentSnapshot) -> AddressConfirmation {
        .init(scope: source.scope, observedAt: source.observedAt, generation: addressGeneration,
              fields: Dictionary(uniqueKeysWithValues: Self.addressFields.map { ($0, Data((text[$0] ?? "").utf8)) }))
    }
    private func field(_ name: String) -> some View {
        TextField(LocalizedStringKey("merchant.content.field." + name), text: binding(name), axis: .vertical)
            .textInputAutocapitalization(.sentences).autocorrectionDisabled()
            .accessibilityIdentifier("merchant.content.field." + name)
    }
    @ViewBuilder private func fields(_ s: MerchantContentSnapshot) -> some View {
        switch kind {
        case .apply:
            Section { field("message"); Text("merchant.content.applyTwoSteps").font(.footnote) }
        case .registrationCreate, .registrationEdit:
            // R7-PC-B3-3: MP merchantapply target summary (route · chapter · stop) from the link.
            // MP `.ma-target`: white card, 10/12 pt inset, 14 pt radius — 承接标的 caption, stop name 16 bold, route caption.
            if let target = applyTarget, !target.isEmpty {
                Section {
                    VStack(alignment: .leading, spacing: MAMP.rpx(4)) {
                        Text("merchantApply.target.title").cyText(.caption).foregroundStyle(CYColor.textSecondary)
                        ForEach(Array(target.enumerated()), id: \.offset) { index, line in
                            if index == 0 {
                                Text(verbatim: line).cyText(.cardTitle, weight: .bold).foregroundStyle(CYColor.textPrimary)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .padding(.top, MAMP.rpx(4))
                            } else {
                                Text(verbatim: line).cyText(.caption).foregroundStyle(CYColor.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, MAMP.rpx(24)).padding(.vertical, MAMP.rpx(20))
                    .background(CYColor.bgSurface, in: RoundedRectangle(cornerRadius: MAMP.cardRadius, style: .continuous))
                    .modifier(MAMPRow())
                }
                .accessibilityIdentifier("merchantApply.target")
            }
            if let shop = applyShop, !shop.isEmpty { applyShopSection(shop) }
            // pp7: MP merchantapply draws 承接地点 / 承接说明 / 承接图片 as three cards in that order (index.wxml:80-131).
            // vf 12-11: each is a top label (label size, body ink, red *) over a 48 pt radius-md box — grey while empty,
            // white once filled, danger-soft with a danger edge on a field error.
            Section {
                // MP form has no 场地名称 field. addressName still rides the POI payload; it is not a row.
                let address = applyLocationBinding.wrappedValue?.address
                VStack(alignment: .leading, spacing: MAMP.rpx(12)) {
                    MAMPFieldLabel(title: "merchantApply.location.field", required: true)
                    Button { showApplyPicker = true } label: {
                        Group {
                            if let address { Text(verbatim: address).foregroundStyle(CYColor.textPrimary) }
                            else { Text("merchantApply.location.placeholder").foregroundStyle(CYColor.textPlaceholder) }
                        }
                        .cyText(.bodyCompact)
                        .modifier(MAMPFieldBox(filled: address != nil, error: applyShowsErrors && applyMissingSlots.contains(.address)))
                    }
                    .buttonStyle(.cyPressable)
                    .accessibilityIdentifier("merchantApply.location.open")
                    applyFieldError(.address)
                }
                .modifier(MAMPRow())
            }
            Section {
                // MP index.wxml:99-108: 承接说明 sits on the form, maxlength 500 with a 0/500 counter.
                VStack(alignment: .leading, spacing: MAMP.rpx(8)) {
                    CYField(label: appLocalized("merchantApply.rule.title", locale: locale),
                            placeholder: appLocalized("merchantApply.rule.placeholder", locale: locale),
                            text: applyRuleBinding, isRequired: true, maxLength: 500, multiline: true)
                        .accessibilityIdentifier("merchant.content.field.activityDesc")
                    applyFieldError(.description)
                }
                .modifier(MAMPRow())
            }
            Section {
                VStack(alignment: .leading, spacing: MAMP.rpx(8)) {
                    applyPhotoRow
                    applyFieldError(.photos)
                }
                .modifier(MAMPRow())
            }
            if case .registrationCreate = kind { applyDateSection }
            if case .registrationEdit = kind, let block = MerchantApplyXcx.editBlock(status: s.value["status"].integer, auditStatus: s.value["auditStatus"].integer,
                                                                                     topicStartDay: s.value["topicStartDate"].text, today: MerchantApplyXcx.chinaToday()) {
                // Source merchantapply edit-block notice; the server still decides on submit.
                Section {
                    Text(LocalizedStringKey("merchantApplyXcx.editBlock." + String(describing: block))).foregroundStyle(CYColor.warningText)
                        .accessibilityIdentifier("merchantApply.editBlock")
                } header: { Text("merchantApplyXcx.editBlockTitle") }
            }
            if case .registrationEdit(let id) = kind {
                MerchantRegistrationAvailabilityPicker(context: .init(scope: s.scope, registrationID: id, observedAt: s.observedAt),
                    source: .init(s.value), replacement: availabilityReplacement,
                    canEdit: canEditAvailability, editor: $availabilityEditor) { replacement in
                    guard c.isCurrent, !c.busy, !c.locked, c.review == nil, c.receipt == nil,
                          c.snapshot == s, c.snapshot?.observedAt == s.observedAt else { return false }
                    availabilityReplacement = replacement; dirty = true; model.cancel(); return true
                }
                // pp7: MP keeps 限定人数 last in the 可配合的时间 group (index.wxml:160-165), after dates and hours.
                Section { applyGuestLimitField.modifier(MAMPRow()) }
            }
        case .chapterNode:
            Section { templates(s); ForEach(["name", "description", "address", "longitude", "latitude", "imgUrl", "businessTime"], id: \.self) { field($0) }; Text("merchant.content.nodeReviewWarning").font(.footnote).foregroundStyle(.secondary) }
        case .placement:
            let renderedAddress = addressContext(s)
            Section { MerchantCityQuotaSummary(quota: .init(catalog: s.value["catalog"])) }
            Section {
                let original = addressChoiceSource
                let choose: () -> Void = original.map {
                    addressChoice.openAction($0, provider: placeSearch, current: { addressChoiceSource })
                } ?? {}
                Button("publishModes.choosePlace", action: choose).disabled(original == nil || placeSearch == nil)
                    .accessibilityIdentifier("merchant.cityAddress.choose")
                if placeSearch == nil { Text("publishModes.mapUnavailable") }
            }

            Section { templates(s); ForEach(["name", "address", "latitude", "longitude", "tags", "coverImg", "cityCode"], id: \.self) { field($0) }
                Toggle("merchant.content.confirmAddress", isOn: Binding(get: { addressConfirmation == renderedAddress && addressContext(s) == renderedAddress }, set: {
                    guard c.isCurrent, !c.busy, !c.locked, c.review == nil, c.receipt == nil,
                          service.scope == s.scope, c.snapshot == s, c.snapshot?.observedAt == s.observedAt,
                          addressContext(s) == renderedAddress else { return }
                    addressGeneration = UUID()
                    addressConfirmation = $0 ? addressContext(s) : nil; dirty = true; model.cancel()
                }))
                    .accessibilityIdentifier("merchant.content.confirmAddress")
                Text("merchant.content.placementWarning").font(.footnote)
            }
        case .npc:
            Section { field("name"); field("avatar"); field("greeting"); Text("merchant.content.npcBoundary").font(.footnote) }
        case .voice(let node):
            Section { field("voiceSample"); Text("merchant.content.voiceBoundary").font(.footnote)
                Button("merchant.content.resetVoice", role: .destructive) { model.prepare(.resetVoice(nodeID: node)) }.disabled(c.busy || c.locked)
            }
        case .auditApplication(let id), .auditNode(let id):
            Section { MerchantContentFields(value: s.rows.first { $0["id"].integer == id } ?? .null, names: ["merchantName", "chapterName", "name", "message", "description", "address", "status"]); Toggle("merchant.content.approve", isOn: Binding(get: { approve }, set: { approve = $0; dirty = true; model.cancel() })); field("reason"); Text("merchant.content.auditWarning").font(.footnote) }
        case .station(let node, let action):
            if let p = try? MerchantStationProjection(s.value), let station = p.station(nodeID: node) { stationFields(p, station: station, action: action, snapshot: s) }
        }
    }
    private func templates(_ s: MerchantContentSnapshot) -> some View {
        Picker("merchant.content.template", selection: Binding(get: { templateID }, set: { templateID = $0; dirty = true; model.cancel() })) {
            Text("merchant.content.chooseTemplate").tag(0)
            ForEach(Array((s.value["templates"].array ?? []).enumerated()), id: \.offset) { _, row in
                if let id = row["id"].integer, id > 0 { Text(verbatim: row["title"].text ?? "—").tag(id) }
            }
        }.accessibilityIdentifier("merchant.content.template")
    }
    @ViewBuilder private func stationFields(_ p: MerchantStationProjection, station: MerchantContentValue, action: MerchantStationAction, snapshot: MerchantContentSnapshot) -> some View {
        Section { Text(LocalizedStringKey("merchant.content." + action.rawValue)); Text(verbatim: station["nodeName"].text ?? "—") }
        switch action {
        case .accept, .resume: Section { Text("merchant.content.stationReviewWarning") }
        case .decline:
            Section { reasonPicker(["SCHEDULE_CONFLICT", "RESOURCE_UNAVAILABLE", "LOCATION_UNSUITABLE"]); field("reason") }
        case .ready:
            Section {
                field("capacity"); field("serviceStartAt"); field("serviceEndAt"); field("note")
                MerchantStationServiceTimeFields(context: .init(scope: snapshot.scope, activityID: p.activityID,
                    nodeID: station["nodeId"].safeInteger ?? 0, revision: p.revision, observedAt: snapshot.observedAt),
                    start: text["serviceStartAt"] ?? "", end: text["serviceEndAt"] ?? "",
                    canEdit: c.isCurrent && !c.busy && !c.locked && c.review == nil) { window, originalStart, originalEnd in
                    guard c.isCurrent, !c.busy, !c.locked, c.review == nil,
                          c.snapshot == snapshot, c.snapshot?.observedAt == snapshot.observedAt,
                          (text["serviceStartAt"] ?? "") == originalStart, (text["serviceEndAt"] ?? "") == originalEnd,
                          let pair = try? window.wireValues() else { return false }
                    if pair.start == originalStart && pair.end == originalEnd { return true }
                    text["serviceStartAt"] = pair.start; text["serviceEndAt"] = pair.end
                    dirty = true; model.cancel(); return true
                }.id(snapshot.observedAt)
                Text("merchant.content.civilTime").font(.footnote)
                ForEach(Array((station["preparationChecklist"].array ?? []).enumerated()), id: \.offset) { _, item in
                    if let code = item["code"].text, let label = item["label"].text {
                        Toggle(isOn: Binding(get: { checked[code] ?? false }, set: { checked[code] = $0; dirty = true; model.cancel() })) { Text(verbatim: label) }
                            .accessibilityIdentifier("merchant.content.check." + code)
                    }
                }
            }
        case .pause:
            Section {
                reasonPicker(["CAPACITY", "STAFF", "EQUIPMENT", "EMERGENCY"]); field("reason"); field("resumeEta")
                let options = MerchantStationPauseChoice.available(in: p, nodeID: station["nodeId"].safeInteger ?? 0)
                Picker("merchant.content.fallback", selection: Binding<MerchantStationPauseChoice?>(get: { pauseFallback }, set: {
                    guard c.isCurrent, !c.busy, !c.locked, c.review == nil else { return }
                    pauseFallback = $0; dirty = true; model.cancel()
                })) {
                    Text("merchant.stationPause.noFallback").tag(nil as MerchantStationPauseChoice?)
                    ForEach(Array(options.enumerated()), id: \.offset) { _, option in Text(verbatim: option.nodeName).tag(Optional(option)) }
                    if let pauseFallback, !options.contains(pauseFallback) {
                        Text("merchant.stationPause.selectionChanged").tag(Optional(pauseFallback))
                    }
                }.accessibilityIdentifier("merchant.stationPause.fallback")
                if let pauseFallback {
                    if options.contains(pauseFallback) { Text(verbatim: pauseFallback.playerMessage) }
                    else { Text("merchant.stationPause.selectionChanged").foregroundStyle(.secondary) }
                } else {
                    Text("merchant.stationPause.noFallbackConsequence").font(.footnote).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("merchant.stationPause.noFallbackNotice")
                }
                Text("merchant.content.civilTime").font(.footnote)
            }
        case .verify:
            MerchantStationSubmissionImportView(owner: model, snapshot: snapshot, nodeID: station["nodeId"].safeInteger ?? 0, text: $text, approve: $approve) {
                dirty = true; model.cancel()
            }
        }
    }
    private func reasonPicker(_ values: [String]) -> some View {
        Picker("merchant.content.field.reasonCode", selection: binding("reasonCode")) {
            Text("merchant.content.chooseReason").tag("")
            ForEach(values, id: \.self) { code in Text(LocalizedStringKey("merchant.content.reason." + code)).tag(code) }
        }
    }
    private func seed(_ s: MerchantContentSnapshot) {
        addressGeneration = UUID(); addressConfirmation = nil
        var value = s.value
        switch kind {
        case .placement:
            value = s.value["profile"]
            text["latitude"] = value["locationLat"].display ?? value["latitude"].display
            text["longitude"] = value["locationLng"].display ?? value["longitude"].display
        case .chapterNode: value = s.value["nodes"].array?.first ?? .null
        case .station(let node, _):
            value = (try? MerchantStationProjection(s.value))?.station(nodeID: node) ?? .null
            for item in value["preparationChecklist"].array ?? [] { if let code = item["code"].text { checked[code] = item["checked"].flag == true } }
        default: break
        }
        for name in ["name", "avatar", "greeting", "description", "addressName", "address", "longitude", "latitude", "activityDesc", "picUrl", "limitNum", "imgUrl", "businessTime", "voiceSample", "capacity", "serviceStartAt", "serviceEndAt"] {
            if text[name] == nil { text[name] = value[name].display ?? "" }
        }
        templateID = value["templateId"].integer ?? 0; dirty = false
        prefillApplyHoursFromShop()
    }
    private func registrationDraft() -> MerchantRegistrationContentDraft {
        var draft = MerchantRegistrationContentDraft(detail: .object(text.mapValues { .string($0) }))
        if case .registrationEdit = kind { draft.availabilityReplacement = availabilityReplacement }
        if case .registrationCreate = kind, let days = applyDays {
            draft.createStartDay = MerchantApplyXcx.chinaToday(days.lowerBound); draft.createEndDay = MerchantApplyXcx.chinaToday(days.upperBound)
        }
        return draft
    }
    /// MP 限定人数 / placeholder 不填则不限 (index.wxml:160-165).
    private var applyGuestLimitField: some View {
        CYField(label: appLocalized("pp7.merchantApply.limit.title", locale: locale),
                placeholder: appLocalized("pp7.merchantApply.limit.placeholder", locale: locale),
                text: binding("limitNum"))
            .keyboardType(.numberPad)
            .accessibilityIdentifier("merchant.content.field.limitNum")
    }
    /// pp7: the chosen 可配合日期 range as MP writes it (`start 至 end`), in China days like the wire value.
    private var applyDaysText: String? {
        guard let days = applyDays else { return nil }
        let china = TimeZone(secondsFromGMT: 8 * 3600)
        let start = LocaleDisplay.day(days.lowerBound, locale: locale, timeZone: china)
        let end = LocaleDisplay.day(days.upperBound, locale: locale, timeZone: china)
        return appLocalized("pp7.merchantApply.dates.range \(start) \(end)", locale: locale)
    }
    /// pp7 (MP validateForm): which field a missing item belongs under. `.dates` with days already chosen is the hours slot.
    private enum ApplyFieldSlot { case address, description, photos, dates, hours }
    private var applyMissingSlots: [ApplyFieldSlot] {
        let draft = registrationDraft()
        let missing = MerchantApplyXcx.allMissing(
                address: text["address"] ?? "", startDay: draft.createStartDay, endDay: draft.createEndDay,
                cooperateDate: text["cooperateDate"] ?? "", description: text["activityDesc"] ?? "",
                photoCount: (text["picUrl"] ?? "").split(separator: ",").count)
        return missing.map { (failure) -> ApplyFieldSlot in
            switch failure.kind {
            case .address: return .address
            case .description: return .description
            case .photos: return .photos
            case .dates:
                if case .registrationCreate = kind, applyDays != nil { return .hours }
                return .dates
            }
        }
    }
    /// MP cy-inline-error kind=field under each card, shown after the grey submit is tapped (onSubmitDisabledTap).
    @ViewBuilder private func applyFieldError(_ slot: ApplyFieldSlot) -> some View {
        if applyShowsErrors, applyMissingSlots.contains(slot) {
            Label {
                Text(LocalizedStringKey(Self.applyErrorKey(slot)))
            } icon: {
                Image(systemName: "exclamationmark.circle")
            }
            .cyText(.meta)
            .foregroundStyle(CYDS.Tone.danger)
            .accessibilityIdentifier("merchantApply.missing." + String(describing: slot))
        }
    }
    private static func applyErrorKey(_ slot: ApplyFieldSlot) -> String {
        switch slot {
        case .address: return "pp7.merchantApply.error.address"
        case .description: return "pp7.merchantApply.error.description"
        case .photos: return "pp7.merchantApply.error.photos"
        case .dates: return "pp7.merchantApply.error.dates"
        case .hours: return "pp7.merchantApply.error.hours"
        }
    }
    /// Source 可配合的时间 group: 可配合日期, 每日可接待时段 (选填), 限定人数.
    /// pp7: dates and hours are rows that open their pickers (MP cy-date-range-sheet / 可配合时间 sheet), not inline wheels.
    /// The success sentence 主理人确认后生效 stays on the success screen, not under this group.
    @ViewBuilder private var applyDateSection: some View {
        Section {
            VStack(alignment: .leading, spacing: MAMP.rpx(24)) {
                VStack(alignment: .leading, spacing: MAMP.rpx(12)) {
                    MAMPFieldLabel(title: "pp7.merchantApply.dates.title", required: true)
                    Button { showsApplyDates = true } label: {
                        HStack(spacing: MAMP.rpx(16)) {
                            if let days = applyDaysText { Text(verbatim: days).foregroundStyle(CYColor.textPrimary) }
                            else { Text("merchantApplyXcx.pickDates").foregroundStyle(CYColor.textPlaceholder) }
                            Spacer(minLength: 0)
                            Image(systemName: "calendar").foregroundStyle(CYColor.textPrimary).accessibilityHidden(true)
                        }
                        .cyText(.bodyCompact)
                        .modifier(MAMPFieldBox(filled: applyDays != nil, error: applyShowsErrors && applyMissingSlots.contains(.dates)))
                    }
                    .buttonStyle(.cyPressable)
                    .accessibilityIdentifier("merchantApply.pickDates")
                    applyFieldError(.dates)
                }
                VStack(alignment: .leading, spacing: MAMP.rpx(12)) {
                    // MP 稿 133:310 (2026-09-06): 每日可接待时段 is optional (选填), prefilled from the store hours.
                    MAMPFieldLabel(title: "pp7.merchantApply.hours.title", optional: true)
                    Button { showsApplyHours = true } label: {
                        let hours = text["cooperateDate"] ?? ""
                        Group {
                            if hours.isEmpty { Text("pp7.merchantApply.hours.placeholder").foregroundStyle(CYColor.textPlaceholder) }
                            else { Text(verbatim: hours).foregroundStyle(CYColor.textPrimary) }
                        }
                        .cyText(.bodyCompact)
                        .modifier(MAMPFieldBox(filled: !hours.isEmpty, error: applyShowsErrors && applyMissingSlots.contains(.hours)))
                    }
                    .buttonStyle(.cyPressable)
                    .accessibilityIdentifier("merchant.content.field.cooperateDate")
                    applyFieldError(.hours)
                }
                applyGuestLimitField
            }
            .modifier(MAMPRow())
        } header: { MAMPGroupHead(title: "merchantApplyXcx.timeGroup") }
        .onChange(of: applyStart) { _, start in if applyEnd < start { applyEnd = start }; if applyDays != nil { applyDays = start...max(start, applyEnd); dirty = true } }
        .onChange(of: applyEnd) { _, end in if applyDays != nil { applyDays = applyStart...max(applyStart, end); dirty = true } }
    }
    /// pp7 (MP applyShopBusinessTime): an empty 每日可接待时段 starts from the store's opening hours when they parse.
    private func prefillApplyHoursFromShop() {
        guard case .registrationCreate = kind, (text["cooperateDate"] ?? "").isEmpty,
              let hours = MerchantApplyXcx.cooperateDate(fromBusinessTime: applyShop?.businessTime) else { return }
        text["cooperateDate"] = hours
    }
    private func command(_ s: MerchantContentSnapshot) throws -> MerchantContentCommand {
        func value(_ key: String) -> String { text[key] ?? "" }
        let result: MerchantContentCommand
        switch kind {
        case .apply(let chapter): result = .apply(chapterID: chapter, message: value("message"))
        case .registrationCreate(let topic, let node): result = .register(topicID: topic, nodeID: node, draft: registrationDraft(), cooperateDate: value("cooperateDate"))
        case .registrationEdit(let id):
            guard let topic = s.value["topicId"].integer else { throw MerchantContentFailure.invalid }
            result = .updateRegistration(id: id, topicID: topic, draft: registrationDraft())
        case .chapterNode(let chapter):
            var d = MerchantChapterContentDraft(); d.templateID = templateID; d.name = value("name"); d.description = value("description")
            d.address = value("address"); d.longitude = value("longitude"); d.latitude = value("latitude"); d.imgUrl = value("imgUrl"); d.businessTime = value("businessTime")
            result = .submitNode(chapterID: chapter, draft: d)
        case .placement:
            var d = MerchantCityPlacementDraft(); d.templateID = templateID; d.latitude = value("latitude"); d.longitude = value("longitude")
            d.name = value("name"); d.address = value("address"); d.tags = value("tags"); d.coverImg = value("coverImg"); d.cityCode = value("cityCode"); d.addressConfirmed = service.scope == s.scope && addressConfirmation == addressContext(s)
            result = .place(d)
        case .npc(let node): result = .saveNPC(nodeID: node, name: value("name"), avatar: value("avatar"), greeting: value("greeting"))
        case .voice(let node): result = .enrollVoice(nodeID: node, voiceSample: value("voiceSample"))
        case .auditApplication(let id): result = .auditApplication(id: id, approve: approve, reason: value("reason"))
        case .auditNode(let node): result = .auditNode(nodeID: node, approve: approve, reason: value("reason"))
        case .station(let node, let action):
            let p = try MerchantStationProjection(s.value); guard let station = p.station(nodeID: node) else { throw MerchantContentFailure.invalid }
            var f: [String: MerchantContentValue] = [:]
            switch action {
            case .accept, .resume: break
            case .decline: f = ["reasonCode": .string(value("reasonCode")), "reason": .string(value("reason"))]
            case .ready:
                f = ["capacity": .integer(Int(value("capacity")) ?? 0), "serviceStartAt": .string(value("serviceStartAt")), "serviceEndAt": .string(value("serviceEndAt")), "note": .string(value("note")),
                     "checklist": .array((station["preparationChecklist"].array ?? []).map { .object(["code": $0["code"], "checked": .bool(checked[$0["code"].text ?? ""] == true)]) })]
            case .pause:
                f = try MerchantStationPauseChoice.pausePayload(reasonCode: value("reasonCode"), reason: value("reason"),
                    resumeEta: value("resumeEta"), selection: pauseFallback, projection: p, nodeID: node)
            case .verify:
                f = ["submissionId": .string(value("submissionId")), "decision": .string(approve ? "APPROVE" : "REJECT")]
                if !approve { f["reasonCode"] = .string(value("reasonCode")) }
            }
            result = .station(.init(activityID: p.activityID, nodeID: node, expectedRevision: p.revision, action: action, payload: f))
        }
        try result.validate(against: s); return result
    }
}

/// pp7 (MP merchantapply cy-date-range-sheet 选择可配合日期): the range is chosen in its own sheet, then 完成 writes it back.
private struct PP7ApplyDateRangeSheet: View {
    @State private var start: Date
    @State private var end: Date
    let onDone: (Date, Date) -> Void

    init(start: Date, end: Date, onDone: @escaping (Date, Date) -> Void) {
        let today = Calendar.current.startOfDay(for: Date())
        let first = max(start, today)
        _start = State(initialValue: first)
        _end = State(initialValue: max(first, end))
        self.onDone = onDone
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                Text("pp7.merchantApply.dates.sheetTitle")
                    .cyText(.sheetTitle)
                    .foregroundStyle(CYDS.Tone.text)
                    .frame(maxWidth: .infinity)
                // MP allow-same-day, min = today.
                DatePicker("merchantApplyXcx.startDay", selection: $start, in: Calendar.current.startOfDay(for: Date())..., displayedComponents: .date)
                DatePicker("merchantApplyXcx.endDay", selection: $end, in: start..., displayedComponents: .date)
                Button { onDone(start, max(start, end)) } label: { Text("common.done") }
                    .buttonStyle(CYDSButtonStyle(kind: .primary))
                    .accessibilityIdentifier("merchantApply.dates.done")
            }
            .padding(CYDS.Space.x4)
        }
        .onChange(of: start) { _, value in if end < value { end = value } }
    }
}

/// pp7 (MP merchantapply 可配合时间 sheet): 开始时间 至 结束时间 on hour and half-hour wheels (minuteStep 30), 完成 confirms.
/// The end must be later than the start (MP isEndAfterStart); otherwise the sheet stays open and says so.
private struct PP7ApplyHoursSheet: View {
    @State private var startHour: Int
    @State private var startMinute: Int
    @State private var endHour: Int
    @State private var endMinute: Int
    @State private var showsOrderError = false
    let onDone: (String) -> Void

    init(current: String, onDone: @escaping (String) -> Void) {
        let parsed = PP7ApplyHoursSheet.parse(current)
        _startHour = State(initialValue: parsed?.startHour ?? 9)
        _startMinute = State(initialValue: parsed?.startMinute ?? 0)
        _endHour = State(initialValue: parsed?.endHour ?? 18)
        _endMinute = State(initialValue: parsed?.endMinute ?? 0)
        self.onDone = onDone
    }

    /// MP parseBusinessTime: `HH:mm-HH:mm`; minutes land on the half-hour wheel.
    static func parse(_ raw: String) -> (startHour: Int, startMinute: Int, endHour: Int, endMinute: Int)? {
        let halves = raw.split(separator: "-").map(String.init)
        guard halves.count == 2 else { return nil }
        let s = halves[0].split(separator: ":").compactMap { Int($0) }
        let e = halves[1].split(separator: ":").compactMap { Int($0) }
        guard s.count == 2, e.count == 2, (0...23).contains(s[0]), (0...23).contains(e[0]) else { return nil }
        return (s[0], s[1] >= 30 ? 30 : 0, e[0], e[1] >= 30 ? 30 : 0)
    }

    private static func pad(_ value: Int) -> String { value < 10 ? "0" + String(value) : String(value) }

    var body: some View {
        VStack(spacing: CYDS.Space.x4) {
            Text("merchant.content.field.cooperateDate")
                .cyText(.sheetTitle)
                .foregroundStyle(CYDS.Tone.text)
            HStack(alignment: .center, spacing: CYDS.Space.x2) {
                column("merchant.content.field.startTime", hour: $startHour, minute: $startMinute)
                Text("pp7.merchantApply.hours.to")
                    .cyText(.body)
                    .foregroundStyle(CYDS.Tone.text2)
                column("pp7.merchantApply.hours.end", hour: $endHour, minute: $endMinute)
            }
            if showsOrderError {
                Label {
                    Text("publishModes.timeRange.invalid")
                } icon: {
                    Image(systemName: "exclamationmark.circle")
                }
                .cyText(.meta)
                .foregroundStyle(CYDS.Tone.danger)
                .accessibilityIdentifier("merchantApply.hours.orderError")
            }
            Button { confirm() } label: { Text("common.done") }
                .buttonStyle(CYDSButtonStyle(kind: .primary))
                .accessibilityIdentifier("merchantApply.hours.done")
        }
        .padding(CYDS.Space.x4)
        .onChange(of: [startHour, startMinute, endHour, endMinute]) { _, _ in showsOrderError = false }
    }

    private func column(_ title: LocalizedStringKey, hour: Binding<Int>, minute: Binding<Int>) -> some View {
        VStack(spacing: CYDS.Space.x2) {
            Text(title)
                .cyText(.meta)
                .foregroundStyle(CYDS.Tone.text2)
            HStack(spacing: 0) {
                Picker(selection: hour) {
                    ForEach(0..<24, id: \.self) { value in Text(verbatim: Self.pad(value)).tag(value) }
                } label: { Text(title) }
                    .pickerStyle(.wheel)
                    .frame(maxWidth: .infinity)
                    .clipped()
                Picker(selection: minute) {
                    ForEach([0, 30], id: \.self) { value in Text(verbatim: Self.pad(value)).tag(value) }
                } label: { Text(title) }
                    .pickerStyle(.wheel)
                    .frame(maxWidth: .infinity)
                    .clipped()
            }
            .frame(height: 150)
        }
        .frame(maxWidth: .infinity)
    }

    private func confirm() {
        guard endHour * 60 + endMinute > startHour * 60 + startMinute else {
            showsOrderError = true
            return
        }
        onDone(Self.pad(startHour) + ":" + Self.pad(startMinute) + "-" + Self.pad(endHour) + ":" + Self.pad(endMinute))
    }
}

/// Mini-program pages/topic/merchantapply/index.wxss values with no shared token (rpx → pt = screen width / 750).
fileprivate enum MAMP {
    /// Mini-program rpx → pt (screen width / 750; 375 pt board fallback).
    static func rpx(_ v: CGFloat) -> CGFloat { v * scale }
    static var scale: CGFloat { MainActor.assumeIsolated { () -> CGFloat in
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let w = scenes.first.map { min($0.screen.bounds.width, $0.screen.bounds.height) } ?? 375
        return (w > 0 ? w : 375) / 750 } }
    /// `--cy-radius-md` 24 rpx: field boxes, upload box, shop cover.
    static var fieldRadius: CGFloat { rpx(24) }
    /// `.ma-target` / `.ma-shop` 28 rpx (稿 14 px).
    static var cardRadius: CGFloat { rpx(28) }
    /// `--cy-radius-sm` 16 rpx: photo grid tiles.
    static var tileRadius: CGFloat { rpx(16) }
}

/// One MP form block as a bare Form row: no row card of its own, no separator, the page floor behind it.
fileprivate struct MAMPRow: ViewModifier {
    func body(content: Content) -> some View {
        content
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: MAMP.rpx(12), leading: 0, bottom: MAMP.rpx(12), trailing: 0))
    }
}

/// MP `.ma-row-tit`: label-size body-ink title, a red `*` when required, a tertiary 选填 when optional.
fileprivate struct MAMPFieldLabel: View {
    let title: LocalizedStringKey
    var required = false
    var optional = false
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: MAMP.rpx(8)) {
            HStack(alignment: .firstTextBaseline, spacing: MAMP.rpx(4)) {
                Text(title).cyText(.caption).foregroundStyle(CYColor.textSecondary)
                if required { Text(verbatim: "*").cyText(.caption).foregroundStyle(CYColor.dangerText).accessibilityHidden(true) }
            }
            if optional { Text("liquid.field.optional").cyText(.caption).foregroundStyle(CYColor.textTertiary) }
        }
        .accessibilityElement(children: .combine)
    }
}

/// MP `.ma-group-head` / `.ma-shop-note`: title-size bold group title on the page floor.
fileprivate struct MAMPGroupHead: View {
    let title: LocalizedStringKey
    var body: some View {
        Text(title).cyText(.sectionTitle, weight: .bold).foregroundStyle(CYColor.textPrimary)
            .textCase(nil)
            .padding(.top, MAMP.rpx(16))
            .accessibilityAddTraits(.isHeader)
    }
}

/// MP `.ma-row-cont`: 96 rpx box, radius-md, 28 rpx inset; surface-subtle while empty, surface once filled,
/// danger-soft with a 2 rpx danger edge on a field error.
fileprivate struct MAMPFieldBox: ViewModifier {
    let filled: Bool
    let error: Bool
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: MAMP.fieldRadius, style: .continuous)
        content
            .frame(maxWidth: .infinity, minHeight: MAMP.rpx(96), alignment: .leading)
            .padding(.horizontal, MAMP.rpx(28))
            .background(error ? CYColor.dangerSoft : (filled ? CYColor.bgSurface : CYColor.bgSurfaceSubtle), in: shape)
            .overlay(shape.strokeBorder(error ? CYColor.dangerText : Color.clear, lineWidth: MAMP.rpx(2)))
            .contentShape(shape)
    }
}
