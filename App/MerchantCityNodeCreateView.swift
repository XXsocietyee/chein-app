import SwiftUI
import MapKit

/// Native counterpart of mini `pages/merchant/citynode/create` (报名成为节点).
/// The template is configured in the existing full merchant template editor; this page only
/// confirms the store address and submits the existing `city-node/save` placement application.
@MainActor struct MerchantCityNodeCreateView: View {
    private struct Picked: Equatable { var name: String, address: String, latitude: String, longitude: String }
    private enum Readback: Equatable { case idle, reading, missing, failed }
    let service: any MerchantContentServing
    let placeSearch: (any PublishingPlaceSearching)?
    let isOfflineFixture: Bool
    private let templateSeed: Int?
    @Environment(\.dismiss) private var dismiss
    /// MC7-25-2: 登录 opens the app sign-in (injected hook, else 我的 tab); with neither it relabels to 返回.
    @Environment(\.merchantOpenSignIn) private var openSignIn
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.merchantCityTemplateHandoffFactory) private var handoffFactory
    @Environment(\.locale) private var locale
    @StateObject private var model: MerchantContentViewModel
    @StateObject private var handoff = MerchantCityTemplateHandoffModel()
    @StateObject private var addressChoice = MerchantCityAddressChoice()
    @State private var templateID = 0
    @State private var picked: Picked?
    @State private var fromProfile = false
    @State private var confirmed = false
    @State private var addressGeneration = UUID()
    @State private var dirty = false
    @State private var stamps: [Int: Date] = [:]
    @State private var submittedID: Int?
    @State private var readback: Readback = .idle
    @State private var uncertainReadback: Bool?
    @State private var submitAttempted = false
    @State private var confirming = false
    @State private var leave = false
    @State private var toast: String?
    @State private var handoffReading = false
    @State private var protectedReadback: Date?

    init(service: any MerchantContentServing, placeSearch: (any PublishingPlaceSearching)? = nil, isOfflineFixture: Bool = false, templateSeed: Int? = nil) {
        self.service = service; self.placeSearch = placeSearch; self.isOfflineFixture = isOfflineFixture; self.templateSeed = templateSeed
        _model = StateObject(wrappedValue: MerchantContentViewModel(service: service, query: .cityPlacement))
    }
    private var c: MerchantContentCoordinator { model.coordinator }
    /// vf 12-11: the merchant domain is light (MP `merchant-light.wxss`): white cards on the page grey.
    private var palette: CYDomainPalette { CYDomainPalette(.merchant) }
    private var submitting: Bool { c.busy || confirming || readback == .reading }
    private var fields: [String: String] {
        guard let picked else { return [:] }
        return ["name": picked.name, "address": picked.address, "latitude": picked.latitude, "longitude": picked.longitude]
    }
    private var localDraft: MerchantCityTemplateLocalDraft { .init(fields: fields, templateID: templateID, confirmedAddress: confirmed, dirty: dirty) }

    var body: some View {
        ScrollView {
            // MP `.cnc-card` margin 16rpx, `--cy-page-x` 32rpx, `.cnc-pad` 48rpx.
            VStack(alignment: .leading, spacing: VFM2.rpx(16)) { content }
                .padding(.horizontal, VFM2.rpx(32)).padding(.top, VFM2.rpx(16)).padding(.bottom, VFM2.rpx(48))
        }
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .bottom, spacing: 0) { if c.isCurrent, c.snapshot != nil || submittedID != nil { submitBar } }
        .cyDomainScreen(.merchant)
        .cyHideTabBar(true)
        .navigationTitle(MerchantCityNodeCopy.string("merchantCityNode.create.title")).navigationBarTitleDisplayMode(.inline)
        .task(id: service.scope) { resetDraft(); await model.load(); seedIfNeeded() }
        .onChange(of: c.snapshot?.observedAt) { _, stamp in
            if !dirty, !handoffReading, submittedID == nil, stamp != protectedReadback { seedIfNeeded() }
        }
        .onChange(of: service.scope) { _, _ in addressChoice.invalidate() }
        .onAppear { addressChoice.appear(active: scenePhase == .active) }
        .onChange(of: scenePhase) { _, phase in addressChoice.sceneChanged(active: phase == .active) }
        .cyGuardedBack(when: dirty || submitting) { back() }
        .interactiveDismissDisabled(dirty || submitting)
        .cyModalConfirm(
            isPresented: leave,
            title: MerchantCityNodeCopy.string("merchantCityNode.create.leaveTitle"),
            message: appLocalized("vfm2.cityNode.leaveBody", locale: locale),
            cancelTitle: MerchantCityNodeCopy.string("merchantCityNode.create.leaveCancel"),
            confirmTitle: MerchantCityNodeCopy.string("merchantCityNode.create.leaveConfirm"),
            isDestructive: true,
            confirmIdentifier: "cityNodeCreate.leave.confirm",
            onCancel: { leave = false },
            onConfirm: {
                leave = false
                dirty = false
                model.invalidate()
                dismiss()
            }
        )
        .cyModalConfirm(
            isPresented: c.isCurrent && c.review != nil,
            title: MerchantCityNodeCopy.string("merchantCityNode.confirm.placeTitle"),
            message: MerchantCityNodeCopy.string("merchantCityNode.confirm.placeBody"),
            cancelTitle: MerchantCityNodeCopy.string("merchantCityNode.action.cancel"),
            confirmTitle: MerchantCityNodeCopy.string("merchantCityNode.create.submit"),
            isConfirmLoading: confirming,
            confirmIdentifier: "cityNodeCreate.confirm",
            onCancel: { if !confirming { model.cancel() } },
            onConfirm: {
                if let review = c.review {
                    confirming = true
                    Task { await confirm(review) }
                }
            }
        )
        .modifier(MerchantCityTemplateHandoffPresentation(model: handoff, binding: templateBinding))
        .background {
            if let attachment = addressChoice.attachment {
                MerchantCityAddressChoiceLifetime(owner: addressChoice, attachment: attachment).id(attachment)
            }
            if let original = addressChoice.item {
                MerchantCityAddressChoicePresentation(owner: addressChoice, original: original, current: { addressSource }, apply: applyPlace).id(original.id)
            }
        }
        .cyToast(verbatimMessage: $toast, tone: .info)
        .task(id: toast) { if toast != nil { try? await Task.sleep(nanoseconds: 4_000_000_000); toast = nil } }
    }

    @ViewBuilder private var content: some View {
        if c.isCurrent, let snapshot = c.snapshot { ready(snapshot) }
        else if c.isCurrent, submittedID != nil { ready(nil) }
        else if c.busy || c.loadedScope != service.scope {
            // MP `.cnc-state`: the words alone, centred, secondary colour.
            MerchantCityNodeCopy.text("merchantCityNode.create.accessLoading").cyText(.bodyCompact).foregroundStyle(palette.textTertiary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity).padding(.vertical, VFM2.rpx(240)).accessibilityIdentifier("cityNodeCreate.loading")
        } else if c.issue == "merchant.content.signedOut" || !service.isAuthenticated {
            VStack(spacing: 0) {
                stateView(title: "merchantCityNode.create.login", sub: nil, identifier: "cityNodeCreate.login", retry: false)
                Button {
                    if let openSignIn { openSignIn() }
                    else if rootTabSwitch.isAvailable { rootTabSwitch(.mine) }
                    else { dismiss() }
                } label: {
                    // MP `.cy-empty-cta`: a compact solid pill under the title, `--cy-space-3` above it.
                    Text(openSignIn != nil || rootTabSwitch.isAvailable ? LocalizedStringKey("auth.signIn") : LocalizedStringKey("action.back"))
                        .frame(minHeight: CYSpacing.minTouchTarget)
                }
                    .buttonStyle(.cy(.primary, .l, fullWidth: false))
                    .padding(.top, VFM2.rpx(24))
                    .accessibilityIdentifier("cityNodeCreate.login.action")
            }.frame(maxWidth: .infinity).padding(.vertical, VFM2.rpx(160))
        } else if c.issue == "merchant.content.denied" {
            // MP `cy-empty kind="no-permission"`: lock glyph + title, no sub line.
            stateView(title: "merchantCityNode.permission.title", sub: nil, identifier: "cityNodeCreate.noPermission", retry: false)
                .padding(.vertical, VFM2.rpx(160))
        } else {
            // MP `.cnc-state` > `cy-inline-error kind="network"` with 重试.
            VFM2InlineError(kind: .network, title: MerchantCityNodeCopy.text("merchantCityNode.create.accessFailed"),
                            message: MerchantCityNodeCopy.failure(c, fallback: appLocalized("vfm2.cityNode.accessFallback", locale: locale)),
                            action: MerchantCityNodeCopy.text("merchantCityNode.action.retry"), actionIdentifier: "cityNodeCreate.retry") {
                Task { await model.load(); seedIfNeeded() }
            }
            .padding(.vertical, VFM2.rpx(160))
            .accessibilityIdentifier("cityNodeCreate.accessError")
        }
    }
    /// MP `cy-empty size="lg"`: 64-size line glyph, 36rpx semibold title, 28rpx sub, centred.
    private func stateView(title: String, sub: String?, identifier: String, retry: Bool) -> some View {
        VStack(spacing: 0) {
            Image(systemName: retry ? "exclamationmark.triangle" : "lock")
                .font(.largeTitle).foregroundStyle(palette.textTertiary)
                .frame(width: VFM2.rpx(240), height: VFM2.rpx(180)).padding(.bottom, VFM2.rpx(24))
                .accessibilityHidden(true)
            MerchantCityNodeCopy.text(title).cyText(.sectionTitle).foregroundStyle(palette.textPrimary)
                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            if let sub {
                Text(verbatim: sub).cyText(.bodyCompact).foregroundStyle(palette.textTertiary)
                    .multilineTextAlignment(.center).padding(.top, VFM2.rpx(16))
            }
            if retry {
                Button { Task { await model.load(); seedIfNeeded() } } label: { MerchantCityNodeCopy.text("merchantCityNode.action.retry") }
                    .buttonStyle(.cy(.secondary, .l, fullWidth: false)).padding(.top, VFM2.rpx(24)).accessibilityIdentifier("cityNodeCreate.retry")
            } else if identifier == "cityNodeCreate.noPermission" {
                // MC8-25-2: MP 申请入驻 when the merchant identity is not active yet; 返回 for an active member.
                MerchantCityNodeDenyAction(identifier: "cityNodeCreate.apply").padding(.top, VFM2.rpx(24))
            }
        }
        .frame(maxWidth: .infinity).accessibilityElement(children: .contain).accessibilityIdentifier(identifier)
    }

    @ViewBuilder private func ready(_ snapshot: MerchantContentSnapshot?) -> some View {
        // MP `.cnc-lede`: 28rpx, `--cy-text-secondary`, no card.
        MerchantCityNodeCopy.text("merchantCityNode.create.lede").cyText(.bodyCompact).foregroundStyle(palette.textTertiary)
            .fixedSize(horizontal: false, vertical: true)
        if !MerchantCityNodeWriteGate.saveAvailable(permitsWrites: service.permitsWrites, isOfflineExample: isOfflineFixture) {
            MerchantCityNodeCopy.text("merchantCityNode.write.disabled").cyText(.bodyCompact).foregroundStyle(.secondary)
                .padding(10).frame(maxWidth: .infinity, alignment: .leading)
                .background(CYColor.warningSoft, in: RoundedRectangle(cornerRadius: CYRadius.card, style: .continuous))
                .accessibilityIdentifier("cityNodeCreate.writeUnavailable")
        }
        timeline
        templateCard(snapshot)
        addressCard
        if c.locked {
            VStack(alignment: .leading, spacing: 6) {
                MerchantCityNodeCopy.text("merchantCityNode.write.lockedTitle").cyText(.bodyMedium)
                MerchantCityNodeCopy.text("merchantCityNode.create.unknownBody").cyText(.bodyCompact).foregroundStyle(.secondary)
                if let found = uncertainReadback {
                    MerchantCityNodeCopy.text(found ? "merchantCityNode.create.unknownFound" : "merchantCityNode.create.unknownMissing").cyText(.bodyCompact)
                        .accessibilityIdentifier("cityNodeCreate.unknown.result")
                }
                Button { Task { await readUncertain() } } label: { MerchantCityNodeCopy.text("merchantCityNode.write.readback") }
                    .cyText(.bodyMedium).disabled(c.busy).accessibilityIdentifier("cityNodeCreate.unknown.readback")
            }.padding(10).frame(maxWidth: .infinity, alignment: .leading)
                .background(CYColor.warningSoft, in: RoundedRectangle(cornerRadius: CYRadius.card, style: .continuous)).accessibilityIdentifier("cityNodeCreate.locked")
        } else if submitAttempted, submittedID == nil, c.issue != nil, c.review == nil, c.receipt == nil, !submitting {
            // MP `cy-inline-error kind="network"` 投放申请未提交 · 重试提交.
            VFM2InlineError(kind: .network, title: Text("vfm2.cityNode.submitFailed"),
                message: MerchantCityNodeCopy.failure(c, fallback: MerchantCityNodeCopy.string("merchantCityNode.create.submitFallback")),
                action: MerchantCityNodeCopy.text("merchantCityNode.create.retrySubmit"), actionIdentifier: "cityNodeCreate.submit.retry") { submit() }
        }
        if submittedID != nil, readback == .missing || readback == .failed {
            // MP `cy-inline-error kind="data"` 申请状态更新中 · 重新读取.
            VFM2InlineError(kind: .data, title: Text("vfm2.cityNode.readbackTitle"),
                message: MerchantCityNodeCopy.string(readback == .missing ? "merchantCityNode.create.readbackMissing" : "merchantCityNode.create.readbackFailed"),
                action: MerchantCityNodeCopy.text("merchantCityNode.create.readbackRetry"), actionIdentifier: "cityNodeCreate.readback.retry") { submit() }
        }
    }

    private var timeline: some View {
        let states = MerchantCityNodeTimeline.states(templateReady: templateID > 0, addressConfirmed: confirmed, submitted: submittedID != nil)
        let titles = ["merchantCityNode.station.template", "merchantCityNode.station.address", "merchantCityNode.station.submit", "merchantCityNode.station.review"]
        // Four columns squeeze each caption to a few characters at accessibility sizes; stack the stations instead.
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: VFM2.rpx(16)))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 0))
        // MP `cy-timeline mode="horizontal"`: a 20rpx status dot, then a 10rpx bar in the next station's status
        // colour; the 24rpx semibold title and the time hang below, left-aligned. Status colour sits on the rail only.
        return layout {
            ForEach(0..<4, id: \.self) { index in
                VStack(alignment: .leading, spacing: VFM2.rpx(16)) {
                    HStack(spacing: VFM2.rpx(8)) {
                        Circle().fill(stationColor(states[index])).frame(width: VFM2.rpx(20), height: VFM2.rpx(20))
                        if index < 3 {
                            Capsule().fill(stationColor(states[index + 1]).opacity(states[index + 1] == .todo ? 0.38 : 1))
                                .frame(maxWidth: .infinity).frame(height: VFM2.rpx(10))
                        }
                    }.accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: VFM2.rpx(8)) {
                        MerchantCityNodeCopy.text(titles[index]).cyText(.caption, weight: .semibold)
                            .foregroundStyle(states[index] == .todo ? palette.textSecondary : palette.textPrimary)
                        if let stamp = stamps[index] {
                            Text(verbatim: MerchantCityNodeCopy.format("merchantCityNode.station.today", stamp.formatted(date: .omitted, time: .shortened)))
                                .cyText(.caption).foregroundStyle(palette.textSecondary)
                        }
                    }.padding(.trailing, VFM2.rpx(24))
                }.frame(maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .combine)
                    .accessibilityValue(Text(LocalizedStringKey(stationStateKey(states[index]))))
                    .accessibilityIdentifier("cityNodeCreate.station.\(index).\(states[index].rawValue)")
            }
        }
        .padding(.bottom, VFM2.rpx(8))
    }

    /// MP `.cyt__dot--*`: done success, doing info, todo tertiary text.
    private func stationColor(_ state: MerchantCityNodeStationState) -> Color {
        switch state {
        case .done: return palette.success
        case .doing: return palette.info
        case .todo: return palette.textTertiary
        }
    }

    /// Confirm / re-pick sit side by side, and stack at accessibility text sizes.
    private var addressButtonsLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
    }

    /// The station symbol and bold weight carry the state visually; VoiceOver hears it as text.
    private func stationStateKey(_ state: MerchantCityNodeStationState) -> String {
        switch state {
        case .done: return "merchant.settlementProgress.stepState.done"
        case .doing: return "merchant.settlementProgress.stepState.current"
        case .todo: return "merchant.settlementProgress.stepState.pending"
        }
    }

    @ViewBuilder private func templateCard(_ snapshot: MerchantContentSnapshot?) -> some View {
        VStack(alignment: .leading, spacing: VFM2.rpx(16)) {
            HStack {
                MerchantCityNodeCopy.text("merchantCityNode.create.templateStep").cyText(.bodyCompact, weight: .semibold).foregroundStyle(palette.textPrimary)
                Spacer()
                if templateID > 0 {
                    // MP `.cnc-ok-wrap`: check icon + 24rpx success label.
                    HStack(spacing: VFM2.rpx(8)) {
                        Image(systemName: "checkmark").accessibilityHidden(true)
                        MerchantCityNodeCopy.text("merchantCityNode.create.configured")
                    }.cyText(.caption).foregroundStyle(palette.success).accessibilityElement(children: .combine)
                        .accessibilityIdentifier("cityNodeCreate.template.configured")
                }
            }
            if templateID > 0 {
                let summary = MerchantCityNodeTemplateSummary(templateID: templateID, templates: snapshot?.value["templates"] ?? .null)
                VStack(alignment: .leading, spacing: VFM2.rpx(8)) {
                    Text(verbatim: summary.title ?? "#\(templateID)").cyText(.bodyCompact, weight: .semibold).foregroundStyle(palette.textPrimary)
                        .accessibilityIdentifier("cityNodeCreate.template.title")
                    let meta = [summary.interaction.map { MerchantCityNodeCopy.string(interactionKey($0)) },
                                summary.validationMethod.map { MerchantCityNodeCopy.string(validationKey($0)) }].compactMap { $0 }
                    if !meta.isEmpty { Text(verbatim: meta.joined(separator: " · ")).cyText(.caption).foregroundStyle(palette.textTertiary).accessibilityIdentifier("cityNodeCreate.template.summary") }
                }
            }
            Button { openTemplate() } label: {
                MerchantCityNodeCopy.text(templateID > 0 ? "merchantCityNode.create.reconfigure" : "merchantCityNode.create.configure")
            }.buttonStyle(.cy(.secondary, .l))
                .disabled(!handoff.active || handoffFactory == nil || !templateBinding.canOpen() || handoff.busy || handoff.opening != nil)
                .accessibilityIdentifier("cityNodeCreate.template.configure")
            // KG-11: a configure button that can never open says why, instead of staying silently grey.
            if handoffFactory == nil || !templateBinding.canOpen() {
                MerchantCityNodeCopy.text("merchantCityNode.create.templateUnavailable").cyText(.meta).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("cityNodeCreate.template.unavailable")
            }
            if handoff.busy && handoff.opening == nil { ProgressView() }
            if handoff.recoveryNeeded, handoff.opening == nil, c.snapshot == nil {
                Button { let permit = handoff.generation; Task { await handoff.recoverParent(binding: templateBinding, permit: permit) } } label: {
                    MerchantCityNodeCopy.text("merchantCityNode.create.templateReread")
                }.cyText(.bodyCompact).disabled(!handoff.active || handoff.busy || !templateBinding.canReload())
            }
            if let issue = handoff.issue, handoff.opening == nil { Text(LocalizedStringKey(issue.key)).cyText(.meta) }
        }.modifier(VFM2Card(palette: palette))
            .accessibilityElement(children: .contain).accessibilityIdentifier("cityNodeCreate.template")
    }

    private static func coordinate(_ picked: Picked) -> CLLocationCoordinate2D? {
        guard let lat = Double(picked.latitude), let lng = Double(picked.longitude), lat.isFinite, lng.isFinite,
              (-90...90).contains(lat), (-180...180).contains(lng), !(lat == 0 && lng == 0) else { return nil }
        return CLLocationCoordinate2D(latitude: lat, longitude: lng)
    }
    private func openPickedInMaps(_ picked: Picked) {
        guard let coordinate = Self.coordinate(picked) else { return }
        let item = MKMapItem(placemark: MKPlacemark(coordinate: coordinate))
        item.name = picked.name.isEmpty ? MerchantCityNodeCopy.string("merchantCityNode.create.myStore") : picked.name
        item.openInMaps()
    }

    @ViewBuilder private var addressCard: some View {
        VStack(alignment: .leading, spacing: VFM2.rpx(16)) {
            HStack {
                MerchantCityNodeCopy.text("merchantCityNode.create.addressStep").cyText(.bodyCompact, weight: .semibold).foregroundStyle(palette.textPrimary)
                Spacer()
                if picked != nil {
                    // MP `.cnc-ok-wrap`: success colour for both 已确认 and 待确认; the check only once confirmed.
                    HStack(spacing: VFM2.rpx(8)) {
                        if confirmed { Image(systemName: "checkmark").accessibilityHidden(true) }
                        MerchantCityNodeCopy.text(confirmed ? "merchantCityNode.create.addressConfirmed" : "merchantCityNode.create.addressPending")
                    }.cyText(.caption).foregroundStyle(palette.success).accessibilityIdentifier("cityNodeCreate.address.state")
                }
            }
            let choose: () -> Void = addressSource.map { addressChoice.openAction($0, provider: placeSearch, current: { addressSource }) } ?? {}
            let canChoose = addressSource != nil && placeSearch != nil
            if let picked {
                // MC7-25-4: MP `viewPicked` (cy-addr-tap → wx.openLocation) — the picked address opens the system map.
                Button { openPickedInMaps(picked) } label: {
                    VStack(alignment: .leading, spacing: VFM2.rpx(8)) {
                        Text(verbatim: picked.name.isEmpty ? MerchantCityNodeCopy.string("merchantCityNode.create.myStore") : picked.name).cyText(.bodyCompact, weight: .semibold)
                            .foregroundStyle(palette.textPrimary)
                            .accessibilityIdentifier("cityNodeCreate.address.name")
                        if !picked.address.isEmpty { Text(verbatim: picked.address).cyText(.caption).foregroundStyle(palette.textTertiary).accessibilityIdentifier("cityNodeCreate.address.line") }
                    }
                    .frame(maxWidth: .infinity, minHeight: CYSpacing.minTouchTarget, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(Self.coordinate(picked) == nil)
                .accessibilityHint(Text("merchantCoop.cityNode.create.viewOnMap"))
                .accessibilityIdentifier("cityNodeCreate.address.viewOnMap")
                if fromProfile && !confirmed {
                    // MP `.cnc-hint`: 22rpx secondary, 1.7 leading, 8rpx above / 20rpx below.
                    Text(verbatim: profileHint).cyText(.caption).foregroundStyle(palette.textTertiary)
                        .fixedSize(horizontal: false, vertical: true).padding(.bottom, VFM2.rpx(4))
                        .accessibilityIdentifier("cityNodeCreate.address.hint")
                    addressButtonsLayout {
                        Button { confirmProfileAddress() } label: { MerchantCityNodeCopy.text("merchantCityNode.create.confirmAddress") }
                            .buttonStyle(.cy(.primary, .l)).disabled(submitting || submittedID != nil).accessibilityIdentifier("cityNodeCreate.address.confirm")
                        Button(action: choose) { MerchantCityNodeCopy.text("merchantCityNode.create.repick") }
                            .buttonStyle(.cy(.secondary, .l)).disabled(!canChoose).accessibilityIdentifier("cityNodeCreate.address.repick")
                    }
                } else {
                    Button(action: choose) { MerchantCityNodeCopy.text("merchantCityNode.create.repickAddress") }
                        .buttonStyle(.cy(.secondary, .l)).disabled(!canChoose).accessibilityIdentifier("cityNodeCreate.address.repickAddress")
                }
            } else {
                Text("vfm2.cityNode.pickDoor").cyText(.caption).foregroundStyle(palette.textTertiary)
                    .fixedSize(horizontal: false, vertical: true).padding(.bottom, VFM2.rpx(4))
                Button(action: choose) { MerchantCityNodeCopy.text("merchantCityNode.create.markOnMap") }
                    .buttonStyle(.cy(.secondary, .l)).disabled(!canChoose).accessibilityIdentifier("cityNodeCreate.address.mark")
            }
            // KG-11: map search is unavailable; what was entered stays.
            if !canChoose {
                MerchantCityNodeCopy.text("merchantCityNode.create.mapUnavailable").cyText(.meta).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("cityNodeCreate.address.mapUnavailable")
            }
        }.modifier(VFM2Card(palette: palette))
            .accessibilityElement(children: .contain).accessibilityIdentifier("cityNodeCreate.address")
    }

    /// MP `玩家需到达店址 {{radius || 80}} 米内，请确认位置`; the distance follows the app language.
    private var profileHint: String {
        let distance = LocaleDisplay.distance(meters: 80, locale: locale) ?? String(80)
        return String(format: appLocalized("vfm2.cityNode.profileHint", locale: locale), distance)
    }

    private var submitBar: some View {
        let ready = templateID > 0 && picked != nil && confirmed
        // MP `.cnc-cta`: white bar, 2rpx top border, 16rpx / 32rpx padding, one full-width black primary.
        return VStack(spacing: 0) {
            Rectangle().fill(palette.borderSubtle).frame(height: VFM2.rpx(2)).accessibilityHidden(true)
            Button { submit() } label: {
                HStack(spacing: 8) {
                    if submitting { ProgressView() }
                    MerchantCityNodeCopy.text(submittedID != nil ? "merchantCityNode.create.reread" : "merchantCityNode.create.submit")
                }.cyText(.cardTitle).frame(maxWidth: .infinity)
            }.buttonStyle(.cy(.primary, .l)).disabled(!ready && submittedID == nil)
                .accessibilityIdentifier("cityNodeCreate.submit")
                .padding(.horizontal, VFM2.rpx(32)).padding(.vertical, VFM2.rpx(16))
        }
        .frame(maxWidth: .infinity)
        .background(palette.bgSurface.ignoresSafeArea(edges: .bottom))
    }

    // MARK: Draft state

    private func resetDraft() {
        templateID = templateSeed ?? 0; picked = nil; fromProfile = false; confirmed = false; dirty = false; stamps = [:]
        submittedID = nil; readback = .idle; uncertainReadback = nil; submitAttempted = false; addressGeneration = UUID()
        if templateSeed != nil { stamp(0) }
    }
    private func seedIfNeeded() {
        guard c.isCurrent, let snapshot = c.snapshot else { return }
        if let profile = MerchantCityNodeProfileAddress(profile: snapshot.value["profile"]) {
            picked = .init(name: profile.name, address: profile.address, latitude: profile.latitude, longitude: profile.longitude); fromProfile = true
        } else { picked = nil; fromProfile = false }
        confirmed = false; addressGeneration = UUID()
    }
    private func stamp(_ index: Int) { if stamps[index] == nil { stamps[index] = Date() } }
    private func confirmProfileAddress() {
        guard picked != nil, !submitting, submittedID == nil else { return }
        confirmed = true; addressGeneration = UUID(); stamp(1); dirty = true; model.cancel()
    }
    private var addressSource: MerchantCityAddressChoice.Source? {
        guard service.isAuthenticated, c.isCurrent, !c.busy, !c.locked, c.review == nil, c.receipt == nil, submittedID == nil,
              let snapshot = c.snapshot, let merchantID = snapshot.access.merchantID else { return nil }
        return .init(scope: service.scope, observedAt: snapshot.observedAt, merchantID: merchantID, templateID: templateID,
                     addressGeneration: addressGeneration, fields: fields.mapValues { Data($0.utf8) }, addressConfirmed: confirmed)
    }
    private func applyPlace(_ original: MerchantCityAddressChoice.Source, _ place: PublishingPlace) -> Bool {
        guard addressSource == original else { return false }
        picked = .init(name: place.name, address: place.address, latitude: String(place.latitude), longitude: String(place.longitude))
        fromProfile = false; confirmed = true; addressGeneration = UUID(); stamp(1); dirty = true; model.cancel(); return true
    }
    private var templateBinding: MerchantCityTemplateHandoffBinding {
        .init(scope: { service.scope }, isAuthenticated: { service.isAuthenticated }, snapshot: { c.snapshot }, draft: { localDraft },
              canOpen: { c.isCurrent && !c.busy && !c.locked && c.review == nil && c.receipt == nil && submittedID == nil },
              canReload: { service.isAuthenticated && !c.busy && !c.locked && c.review == nil && c.receipt == nil },
              reload: {
            handoffReading = true
            await model.load()
            protectedReadback = c.snapshot?.observedAt
            handoffReading = false
        }, apply: { original, id, refreshed in
            guard c.isCurrent, !c.busy, !c.locked, c.review == nil, c.receipt == nil, localDraft == original,
                  MerchantCityTemplateHandoff.sameSnapshot(c.snapshot, refreshed), let merchantID = refreshed.access.merchantID,
                  (try? MerchantCityTemplateHandoff.returnedTemplate(id: id, snapshot: refreshed, scope: service.scope, merchantID: merchantID)) != nil else { return false }
            templateID = id; stamp(0); dirty = true; model.cancel(); return true
        }, isOfflineFixture: isOfflineFixture)
    }
    private func openTemplate() {
        let permit = handoff.generation
        Task {
            guard handoff.accepts(permit) else { return }
            await handoff.open(handoffFactory?(), binding: templateBinding, permit: permit)
        }
    }

    // MARK: Submit, confirmation and readback

    private func back() {
        if submitting { toast = MerchantCityNodeCopy.string("merchantCityNode.create.busy"); return }
        if dirty { leave = true } else { dismiss() }
    }
    private func submit() {
        if submitting { toast = MerchantCityNodeCopy.string("merchantCityNode.create.busy"); return }
        if let submittedID { Task { await readBack(submittedID) }; return }
        guard templateID > 0 else { toast = MerchantCityNodeCopy.string("merchantCityNode.create.needTemplate"); return }
        guard let picked else { toast = MerchantCityNodeCopy.string("merchantCityNode.create.needAddress"); return }
        guard confirmed else { toast = MerchantCityNodeCopy.string("merchantCityNode.create.needConfirm"); return }
        guard c.isCurrent, let snapshot = c.snapshot, !c.locked, c.review == nil else { return }
        switch MerchantCityQuota(catalog: snapshot.value["catalog"]).state {
        case .unknown: toast = MerchantCityNodeCopy.string("merchantCityNode.place.quotaRetry"); return
        case .none: toast = MerchantCityNodeCopy.string("merchantCityNode.place.noQuota"); return
        case .full: toast = MerchantCityNodeCopy.string("merchantCityNode.place.full"); return
        case .available: break
        }
        guard MerchantCityNodeWriteGate.enabled(permitsWrites: service.permitsWrites, isOfflineExample: isOfflineFixture, path: "api/merchant/city-node/save") else {
            toast = MerchantCityNodeCopy.string("merchantCityNode.write.disabled"); return
        }
        var draft = MerchantCityPlacementDraft()
        draft.templateID = templateID; draft.latitude = picked.latitude; draft.longitude = picked.longitude
        draft.name = picked.name; draft.address = picked.address; draft.addressConfirmed = true
        submitAttempted = true
        model.prepare(.place(draft))
    }
    private func confirm(_ review: MerchantContentReview) async {
        await model.confirm(review); confirming = false
        guard let receipt = c.receipt, let id = MerchantCityPlacementReceipt.applicationID(receipt.data) else { return }
        submittedID = id; stamp(2); dirty = false
        toast = MerchantCityNodeCopy.string("merchantCityNode.create.submitted")
        await readBack(id)
    }
    private func readBack(_ id: Int) async {
        readback = .reading
        await model.load()
        guard c.isCurrent, let snapshot = c.snapshot else { readback = .failed; return }
        if MerchantCityPlacementReceipt.contains(applicationID: id, catalog: snapshot.value["catalog"]) { readback = .idle; dismiss() }
        else { readback = .missing }
    }
    /// The journal lock stays: a projection that resembles success never clears an unknown write.
    private func readUncertain() async {
        uncertainReadback = nil
        await model.load()
        guard c.isCurrent, let snapshot = c.snapshot else { return }
        uncertainReadback = MerchantCityPlacementReceipt.hasPendingPlacement(snapshot.value["catalog"])
    }

    private func interactionKey(_ code: String) -> String {
        switch code {
        case "city_story_card": return "merchantCityNode.interaction.cityStoryCard"
        case "hidden_menu": return "merchantCityNode.interaction.hiddenMenu"
        case "photo_spot": return "merchantCityNode.interaction.photoSpot"
        default: return "merchantCityNode.interaction.qrCheckin"
        }
    }
    private func validationKey(_ code: Int) -> String {
        switch code {
        case 0: return "merchantCityNode.validation.0"
        case 1: return "merchantCityNode.validation.1"
        case 2: return "merchantCityNode.validation.2"
        case 3: return "merchantCityNode.validation.3"
        case 4: return "merchantCityNode.validation.4"
        case 5: return "merchantCityNode.validation.5"
        case 6: return "merchantCityNode.validation.6"
        default: return "merchantCityNode.validation.7"
        }
    }
}

/// vf 12-11: mini-program rpx → pt on the 390 pt design width (MP 750 rpx).
private enum VFM2 { static func rpx(_ value: CGFloat) -> CGFloat { value * 390 / 750 } }

/// MP `.cnc-card`: white card, 32rpx radius, 20rpx top / 28rpx side and bottom padding, no shadow.
private struct VFM2Card: ViewModifier {
    let palette: CYDomainPalette
    func body(content: Content) -> some View {
        content
            .padding(.top, VFM2.rpx(20)).padding(.horizontal, VFM2.rpx(28)).padding(.bottom, VFM2.rpx(28))
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(palette.bgSurface, in: RoundedRectangle(cornerRadius: VFM2.rpx(32), style: .continuous))
    }
}

/// MP `cy-inline-error`: soft status fill (network = warning, data = info), 24rpx radius, glyph + title / sub,
/// and a compact 24rpx semibold action on the right that wraps below on narrow widths.
private struct VFM2InlineError: View {
    enum Kind { case network, data }
    let kind: Kind
    let title: Text
    let message: String
    let action: Text
    let actionIdentifier: String
    let perform: () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    private var palette: CYDomainPalette { CYDomainPalette(.merchant) }

    init(kind: Kind, title: Text, message: String, action: Text, actionIdentifier: String, perform: @escaping () -> Void) {
        self.kind = kind; self.title = title; self.message = message; self.action = action
        self.actionIdentifier = actionIdentifier; self.perform = perform
    }

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: VFM2.rpx(24)))
            : AnyLayout(HStackLayout(alignment: .center, spacing: VFM2.rpx(24)))
        return layout {
            Image(systemName: kind == .network ? "exclamationmark.triangle" : "info.circle")
                .font(.body).foregroundStyle(kind == .network ? palette.warning : palette.info)
                .frame(width: VFM2.rpx(48), height: VFM2.rpx(48)).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: VFM2.rpx(8)) {
                title.cyText(.bodyCompact, weight: .semibold).foregroundStyle(palette.textPrimary)
                if !message.isEmpty {
                    Text(verbatim: message).cyText(.caption).foregroundStyle(palette.textSecondary)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: perform) {
                action.cyText(.caption, weight: .semibold).foregroundStyle(palette.textPrimary)
                    .padding(.horizontal, VFM2.rpx(24))
                    .frame(minWidth: VFM2.rpx(144), minHeight: CYSpacing.minTouchTarget)
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier(actionIdentifier)
        }
        .padding(.vertical, VFM2.rpx(16)).padding(.horizontal, VFM2.rpx(24))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(kind == .network ? palette.warningSoft : palette.infoSoft, in: RoundedRectangle(cornerRadius: VFM2.rpx(24), style: .continuous))
        .accessibilityElement(children: .contain)
    }
}
