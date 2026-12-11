import SwiftUI
import UIKit

/// Native counterpart of mini-program pages/play/merchant: arrival, photo proof, verification
/// hand-off and records only. Gameplay beyond the in-store quiz is handed back to the play host.
@MainActor struct PlayStoreDayMerchantView: View {
    @Bindable var model: PlayStoreDayCoordinator
    var makeExternalMaps: (@MainActor () -> PlatformExternalMaps)? = nil
    var mediaScope: UUID = UUID()
    /// Hero artwork loads only from explicitly approved https hosts; otherwise a placeholder.
    var approvedImageHosts: Set<String> = []
    @Environment(\.dismiss) private var dismiss
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var pendingProof: PlayStoreDayPreparedProof?
    @State private var showingProof = false
    @State private var confirmRevoke = false
    /// PLAYM-1: MP shows the purpose once (用一次位置确认你到店了) before the first foreground fix.
    @State private var showingArrivePurpose = false
    @State private var arrivePurposeShown = false
    @State private var showingMore = false
    /// PLAYM-3: no 到店体验 page-type title over the hero; the store's name shows inline once the hero scrolls away.
    @State private var heroScrolledAway = false

    private enum Sheet: String, Identifiable { case game, task; var id: String { rawValue } }
    private var sheet: Binding<Sheet?> {
        Binding(get: { model.game.show ? .game : model.taskVisible ? .task : nil },
                set: { if $0 == nil { model.closeSheets() } })
    }

    var body: some View {
        Group {
            switch model.phase {
            case .loaded:
                if let node = model.node { content(node) } else { stateView("playStoreDay.state.notFound", id: "notFound") }
            case .loading: ProgressView { Text("playStoreDay.state.loading", tableName: "PlayStoreDay") }.accessibilityIdentifier("storeDayPage.state.loading")
            case .notFound: stateView("playStoreDay.state.notFound", id: "notFound")
            case .failed: stateView("playStoreDay.state.failed", id: "failed")
            case .signedOut: stateView("playStoreDay.state.signedOut", id: "signedOut")
            case .unavailable: stateView("playStoreDay.state.unavailable", id: "unavailable")
            }
        }
        .privacySensitive()
        // MP .mp: hex 0D0E12 page floor, the same as the play page's bar.
        .background(SDMP.page)
        .modifier(PlayStoreDayTitle(hero: model.phase == .loaded && model.node != nil, name: model.node?.name, scrolledAway: heroScrolledAway))
        .task(id: model.nodeID) { await model.load() }
        .cySheet(item: sheet) { item in
            switch item {
            case .game:
                gameSheet
                    .cyDomainSheet(detents: [.half, .full])
                    .themeDomain(.player)
            case .task:
                taskSheet
                    .cyDomainSheet(detents: [.half])
                    .themeDomain(.player)
            }
        }
        // N-MERCHANT (r10): the MP wx.showModal confirmations (pages/play/merchant.js) as system alerts.
        .alert(Text(verbatim: String(localized: LocalizedStringResource("playStoreDay.proofConfirm.title", table: "PlayStoreDay", locale: locale))),
               isPresented: $showingProof) {
            Button(String(localized: LocalizedStringResource("playStoreDay.cancel", table: "PlayStoreDay", locale: locale)), role: .cancel) {
                showingProof = false
                pendingProof = nil
                model.cancelPreparedProof()
            }
            Button(pendingProofIsPhoto
                   ? String(localized: LocalizedStringResource("playStoreDay.proofConfirm.photo", table: "PlayStoreDay", locale: locale))
                   : String(localized: LocalizedStringResource("playStoreDay.proofConfirm.scan", table: "PlayStoreDay", locale: locale))) {
                showingProof = false
                guard let proof = pendingProof else { return }
                pendingProof = nil
                Task { await model.submitProof(proof) }
            }
        } message: {
            Text(verbatim: String(localized: LocalizedStringResource("playStoreDay.proofConfirm.notice", table: "PlayStoreDay", locale: locale)))
        }
        .onChange(of: model.preparedProof) { _, proof in
            guard let proof else { return }
            pendingProof = proof
            // Let a closing task sheet finish before the confirmation is presented.
            Task { try? await Task.sleep(nanoseconds: 450_000_000); if pendingProof == proof, model.preparedProof == proof { showingProof = true } }
        }
        .onChange(of: showingProof) { _, visible in if !visible, pendingProof != nil { pendingProof = nil; model.cancelPreparedProof() } }
        .alert(Text(verbatim: String(localized: LocalizedStringResource("playStoreDay.modal.title", table: "PlayStoreDay", locale: locale))),
               isPresented: consentPromptBinding) {
            Button(String(localized: LocalizedStringResource("playStoreDay.cancel", table: "PlayStoreDay", locale: locale)), role: .cancel) {
                model.declineConsent()
            }
            Button(String(localized: LocalizedStringResource("playStoreDay.modal.confirm", table: "PlayStoreDay", locale: locale))) {
                Task { await model.agreeConsent() }
            }
            .accessibilityIdentifier("storeDayPage.modal.confirm")
        } message: {
            Text(verbatim: String(format: String(localized: LocalizedStringResource("playStoreDay.modal.body", table: "PlayStoreDay", locale: locale)), storeName))
        }
        .alert(Text(verbatim: String(localized: LocalizedStringResource("playStoreDay.revokeConfirm.title", table: "PlayStoreDay", locale: locale))),
               isPresented: $confirmRevoke) {
            Button(String(localized: LocalizedStringResource("playStoreDay.cancel", table: "PlayStoreDay", locale: locale)), role: .cancel) {
                confirmRevoke = false
            }
            Button(String(localized: LocalizedStringResource("playStoreDay.consent.revoke", table: "PlayStoreDay", locale: locale)), role: .destructive) {
                confirmRevoke = false
                Task { await model.revokeConsent() }
            }
        }
        .onChange(of: model.dismissRequested) { _, requested in if requested { dismiss() } }
        .sensoryFeedback(.selection, trigger: model.game.choice)
        .sensoryFeedback(.success, trigger: model.game.result != nil, condition: CYHapticTransition.turnedOn)
        .sensoryFeedback(.error, trigger: model.game.error != nil, condition: CYHapticTransition.turnedOn)
        .sensoryFeedback(.warning, trigger: confirmRevoke, condition: CYHapticTransition.turnedOn)
    }

    /// The consent prompt is model state; the alert buttons call decline / agree, so a write from the alert is ignored.
    private var consentPromptBinding: Binding<Bool> {
        Binding(get: { model.consentPromptVisible }, set: { _ in })
    }
    private var pendingProofIsPhoto: Bool { if case .photo = pendingProof { return true }; return false }
    private var storeName: String { model.node?.name ?? L("playStoreDay.consent.defaultStore") }
    private func L(_ key: String.LocalizationValue) -> String { String(localized: key, table: "PlayStoreDay") }

    private func stateView(_ key: String.LocalizationValue, id: String) -> some View {
        ContentUnavailableView {
            Label { Text(L(key)) } icon: { Image(systemName: stateSymbol(id)) }
        } actions: {
            // PLAYM-6: MP cy-access-gate kind=login — signed out offers 登录 (opens 我的).
            if id == "signedOut", rootTabSwitch.isAvailable {
                Button { rootTabSwitch(.mine) } label: { Text("auth.signIn") }
                    .buttonStyle(.cyPrimary(fullWidth: false)).accessibilityIdentifier("storeDayPage.signIn")
            }
            // pages/play/merchant index.wxml: a missing node is cy-empty kind=missing-param.
            // The live sentence is the title 链接已失效 and an empty subtitle. The one CTA is
            // 重新加载 when the play page can reload the node, otherwise 返回.
            // A direct link with no target (no node id) has nothing to reload.
            if id == "notFound" {
                if model.nodeID > 0 { reloadButton } else { backButton }
            } else {
                reloadButton
                backButton
            }
        }
        .accessibilityElement(children: .contain).accessibilityIdentifier("storeDayPage.state." + id)
    }
    private func stateSymbol(_ id: String) -> String {
        switch id {
        case "signedOut": return "person.crop.circle"
        case "failed": return "exclamationmark.triangle"
        case "notFound": return "info.circle" // cy-empty missing-param glyph is info
        default: return "storefront"
        }
    }
    private var reloadButton: some View {
        Button { Task { await model.load() } } label: { Text("playStoreDay.state.reload", tableName: "PlayStoreDay") }
            .buttonStyle(.cyPrimary(fullWidth: false))
            .disabled(model.phase == .loading).accessibilityIdentifier("storeDayPage.refresh")
    }
    private var backButton: some View {
        Button { dismiss() } label: { Text("playStoreDay.state.back", tableName: "PlayStoreDay") }
            .buttonStyle(.cySecondary(fullWidth: false)).accessibilityIdentifier("storeDayPage.back")
    }

    // MARK: Page
    // Mini-program order: hero -> head (tag, name, meta) -> proof steps -> reference stats -> feedback
    // -> consent -> merchant info; primary action docked at the bottom.
    // vf 12-11: sizes, surfaces and type follow pages/play/merchant/index.wxss (see SDMP below).
    private func content(_ node: PlayStoreDayNode) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                hero(node)
                VStack(alignment: .leading, spacing: 0) {
                    // .mp-head: padding space-4 page-x 0
                    header(node).padding(.top, SDMP.rpx(32))
                    // MP FIXA (2026-11-25): a perk-only store leads with 本店权益 and the 核销码 card.
                    if node.perkOnly { perkOnlySection(node).padding(.top, SDMP.rpx(48)) }
                    proofSection(node).padding(.top, SDMP.rpx(48))
                    referenceSection(node).padding(.top, SDMP.rpx(48))
                    if let notice = model.notice {
                        // .mp-feedback: margin-top space-3, 20/24 rpx padding, radius-md, action-secondary-bg.
                        Text(verbatim: noticeText(notice)).cyText(.caption).foregroundStyle(CYColor.textPrimary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, SDMP.rpx(24)).padding(.vertical, SDMP.rpx(20))
                            .background(CYColor.actionSecondary, in: RoundedRectangle(cornerRadius: SDMP.radiusMD, style: .continuous))
                            .padding(.top, SDMP.rpx(24))
                            .accessibilityIdentifier("storeDayPage.feedback")
                    }
                    if model.consent == .agree { consentSection.padding(.top, SDMP.rpx(48)) }
                    if !node.perkOnly, let perk = node.perk, let name = perk.name {
                        perkSection(name: name, rule: perk.redeemRule).padding(.top, SDMP.rpx(48))
                    }
                    if let address = node.address { infoSection(node, address: address).padding(.top, SDMP.rpx(48)) }
                }
                .padding(.horizontal, SDMP.rpx(32)).padding(.bottom, SDMP.rpx(48))
            }
        }
        .scrollIndicators(.hidden)
        // .mp hero runs under the status bar (navigationStyle custom); the bar returns once the hero has scrolled away.
        .ignoresSafeArea(edges: .top)
        .background(SDMP.page)
        .overlay(alignment: .topLeading) {
            // .mp-back: 44 pt round control, page-x from the leading edge, 8 pt under the status bar.
            if !heroScrolledAway {
                CYHeroBackButton().padding(.leading, SDMP.rpx(32)).padding(.top, SDMP.rpx(16))
                    .accessibilityIdentifier("storeDayPage.back.hero")
            }
        }
        .cyTracksHeroScroll($heroScrolledAway, threshold: SDMP.rpx(660) - SDMP.rpx(176))
        .safeAreaInset(edge: .bottom) { bottomBar(node) }
    }
    @ViewBuilder private func hero(_ node: PlayStoreDayNode) -> some View {
        let url: URL? = node.heroImage.flatMap { raw in
            guard let parsed = QuestifyCardArtwork.safeURL(PlayStationImageResolver.secured(raw)) else { return nil }
            if approvedImageHosts.isEmpty { return parsed }
            return approvedImageHosts.contains(parsed.host?.lowercased() ?? "") ? parsed : nil
        }
        ZStack {
            SDMP.heroFill
            if let url {
                CYAsyncImage(url: url) { image in image.resizable().scaledToFill() } placeholder: { Color.clear }
            } else {
                // MP .mp-hero__ph: no cover paints the pin glyph (88 rpx, white 12 %), not a stock photograph.
                Image(systemName: "mappin")
                    .resizable()
                    .scaledToFit()
                    .frame(width: SDMP.rpx(88), height: SDMP.rpx(88))
                    .foregroundStyle(Color.white.opacity(0.12))
                    .accessibilityHidden(true)
            }
            // MP .mp-hero__vig: keeps the floating back control legible over the art.
            LinearGradient(stops: [.init(color: Color.black.opacity(0.34), location: 0),
                                   .init(color: Color.black.opacity(0), location: 0.34),
                                   .init(color: Color.black.opacity(0.30), location: 1)],
                           startPoint: .top, endPoint: .bottom)
                .allowsHitTesting(false)
        }
        // MP .mp-hero: 660 rpx tall, 52 rpx bottom corners, hex 1A1D24 under the art.
        .frame(maxWidth: .infinity).frame(height: SDMP.rpx(660))
        .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: SDMP.rpx(52), bottomTrailingRadius: SDMP.rpx(52), style: .continuous))
        .accessibilityHidden(true)
    }
    private func header(_ node: PlayStoreDayNode) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            // MP .mp-tag: eyebrow capsule, white 10 % fill, tertiary bold letter-spaced text.
            Text(L(tagKey(PlayStoreDayHeaderTag(node)))).cyText(.caption, weight: .bold).tracking(SDMP.rpx(3))
                .foregroundStyle(CYColor.textTertiary)
                .padding(.horizontal, SDMP.rpx(20)).padding(.vertical, SDMP.rpx(8))
                .background(Color.white.opacity(0.10), in: Capsule())
                .padding(.bottom, SDMP.rpx(16))
                .accessibilityIdentifier("storeDayPage.tag")
            Group {
                if let name = node.name { Text(verbatim: name) } else { Text("playStoreDay.name.untitled", tableName: "PlayStoreDay") }
            }.cyText(.pageTitle).foregroundStyle(CYColor.textPrimary).accessibilityAddTraits(.isHeader).accessibilityIdentifier("storeDayPage.name")
            // MP .mp-meta: margin-top space-3, 12 rpx between rows.
            VStack(alignment: .leading, spacing: SDMP.rpx(12)) {
                if let open = openText {
                    metaRow(label: Text("playStoreDay.meta.open", tableName: "PlayStoreDay"), value: Text(verbatim: open)).accessibilityIdentifier("storeDayPage.meta.open")
                }
                metaRow(label: Text("playStoreDay.meta.onsite", tableName: "PlayStoreDay"), value: Text(L(crowdKey(PlayStoreDayCrowd(node)))))
                    .accessibilityIdentifier("storeDayPage.meta.onsite")
            }.padding(.top, SDMP.rpx(24))
        }
    }
    /// Letter-spaced key + primary value, baseline aligned (mini-program .mp-mc).
    private func metaRow(label: Text, value: Text) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: SDMP.rpx(12)) {
            label.cyText(.caption, weight: .bold).tracking(SDMP.rpx(3)).foregroundStyle(CYColor.textTertiary)
            value.cyText(.label, weight: .semibold).foregroundStyle(CYColor.textPrimary).frame(maxWidth: .infinity, alignment: .leading)
        }.accessibilityElement(children: .combine)
    }
    /// MP .mp-sec__h: 28 rpx bold primary.
    private func sectionHeader(_ text: Text) -> some View {
        text.cyText(.label, weight: .bold).foregroundStyle(CYColor.textPrimary).accessibilityAddTraits(.isHeader)
    }
    private var openText: String? {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: Date())
        switch model.openText(nowMinutes: (parts.hour ?? 0) * 60 + (parts.minute ?? 0)) {
        case .server(let text): return text
        case .open: return L("playStoreDay.open.open")
        case .closed: return L("playStoreDay.open.closed")
        case nil: return nil
        }
    }
    private func proofSection(_ node: PlayStoreDayNode) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionHeader(Text("playStoreDay.section.proof", tableName: "PlayStoreDay"))
            // MP .mp-proof: three titles; only step 2 has a sub line, the store's photoDesc once arrived. 16 rpx apart.
            VStack(alignment: .leading, spacing: SDMP.rpx(16)) {
                step(1, done: node.arrived, title: L("playStoreDay.step.scan.title"), detail: nil, id: "scan")
                // MP `wx:if="{{!perkOnly}}"`: a perk-only store has no photo step, so 商家核销 is step 2.
                if !node.perkOnly {
                    step(2, done: node.selfReported, title: L("playStoreDay.step.photo.title"),
                         detail: node.arrived ? node.photoDescription : nil, id: "photo")
                }
                step(node.perkOnly ? 2 : 3, done: node.done, title: L("playStoreDay.step.verify.title"), detail: nil, id: "verify")
            }.padding(.top, SDMP.rpx(24))
            if node.arrived, let rule = node.rule {
                // MP .mp-note: margin-top space-2-5, caption-size tertiary.
                Text(verbatim: rule).cyText(.caption).foregroundStyle(CYColor.textTertiary).cyWrapText()
                    .padding(.top, SDMP.rpx(20)).accessibilityIdentifier("storeDayPage.rule")
            }
        }
    }
    /// MP .mp-proof__row: 22 rpx padded card (radius-lg, play-surface-solid, play-line hairline) with a 48 rpx round
    /// number badge; the whole row reads tertiary until the step is done, then primary.
    private func step(_ index: Int, done: Bool, title: String, detail: String?, id: String) -> some View {
        let ink = done ? CYColor.textPrimary : CYColor.textTertiary
        return HStack(alignment: .center, spacing: SDMP.rpx(20)) {
            Text(verbatim: String(index)).cyText(.label, monospacedDigit: true).foregroundStyle(ink)
                .frame(width: SDMP.rpx(48), height: SDMP.rpx(48))
                .background(CYColor.borderSubtle, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: SDMP.rpx(6)) {
                Text(verbatim: title).cyText(.label, weight: .bold).foregroundStyle(ink)
                if let detail, !detail.isEmpty {
                    Text(verbatim: detail).cyText(.caption).foregroundStyle(CYColor.textTertiary).cyWrapText()
                }
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(SDMP.rpx(22))
        .modifier(SDMPCard(radius: SDMP.radiusLG))
        .accessibilityElement(children: .combine).accessibilityIdentifier("storeDayPage.step." + id)
        .accessibilityValue(done ? Text("playStoreDay.step.done", tableName: "PlayStoreDay") : Text(verbatim: ""))
    }
    private func referenceSection(_ node: PlayStoreDayNode) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionHeader(Text("playStoreDay.section.reference", tableName: "PlayStoreDay"))
            // MP 现场参考: a missing count is — except 每小时接待, which paints 0 when
            // serviceCapacity is absent and stays blank when the object has no perHour.
            // .mp-stat: three equal columns, 12 rpx apart.
            HStack(alignment: .top, spacing: SDMP.rpx(12)) {
                stat(node.inStoreLoad.map(String.init) ?? "—", L("playStoreDay.stat.load"), id: "load")
                stat(perHourText(node), L("playStoreDay.stat.perHour"), id: "perHour")
                stat(node.expectedWaitMinutes.map(String.init) ?? "—", L("playStoreDay.stat.wait"), id: "wait")
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, SDMP.rpx(24))
        }
    }
    /// `node.serviceCapacity ? node.serviceCapacity.perHour : 0` (pages/play/merchant/index.wxml).
    private func perHourText(_ node: PlayStoreDayNode) -> String {
        let capacity = node.raw["serviceCapacity"]
        guard case .object = capacity else { return "0" }
        if let value = node.servicePerHour { return Self.number(value) }
        if case .string(let text) = capacity?["perHour"] { return text }
        return ""
    }
    private static func number(_ value: Double) -> String { value.rounded() == value ? String(Int(value)) : String(format: "%.1f", value) }
    /// MP .mp-stat>view: 22/12 rpx padding, 8 rpx gap, radius-md, play surface + hairline; title-size bold number.
    private func stat(_ value: String, _ label: String, id: String) -> some View {
        VStack(spacing: SDMP.rpx(8)) {
            ZStack {
                if value.isEmpty {
                    // A blank perHour still holds the number line (the live text node keeps its font box).
                    Text(verbatim: "0").cyText(.sectionTitle, weight: .bold, monospacedDigit: true).hidden().accessibilityHidden(true)
                }
                Text(verbatim: value).cyText(.sectionTitle, weight: .bold, monospacedDigit: true).foregroundStyle(CYColor.textPrimary).cyWrapText(alignment: .center)
                    .contentTransition(.numericText())
            }
            Text(verbatim: label).cyText(.caption, monospacedDigit: true).foregroundStyle(CYColor.textTertiary).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(.vertical, SDMP.rpx(22)).padding(.horizontal, SDMP.rpx(12))
        .modifier(SDMPCard(radius: SDMP.radiusMD))
        .accessibilityElement(children: .combine).accessibilityIdentifier("storeDayPage.stat." + id)
    }
    private var consentSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionHeader(Text("playStoreDay.section.consent", tableName: "PlayStoreDay"))
            // MP .mp-consent: 22/24 rpx card; caption secondary sentence and an underlined primary text action.
            HStack(spacing: SDMP.rpx(20)) {
                Text(verbatim: String(format: L("playStoreDay.consent.scope"), storeName)).cyText(.caption).foregroundStyle(CYColor.textSecondary)
                    .cyWrapText()
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button { confirmRevoke = true } label: {
                    Text(L(model.consentBusy ? "playStoreDay.consent.revoking" : "playStoreDay.consent.revoke"))
                        .cyText(.caption).underline().foregroundStyle(CYColor.textPrimary)
                        .frame(minHeight: CYSpacing.minTouchTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.cyPressable)
                .disabled(model.consentBusy).accessibilityIdentifier("storeDayPage.consent.revoke")
            }
            .padding(.horizontal, SDMP.rpx(24)).padding(.vertical, SDMP.rpx(22))
            .modifier(SDMPCard(radius: SDMP.radiusLG))
            .padding(.top, SDMP.rpx(24))
        }
    }
    /// MP .mp-perk row: 32 rpx glyph in tertiary, body-size semibold name over a caption rule.
    private func perkRow(name: String, rule: String?) -> some View {
        HStack(alignment: .center, spacing: SDMP.rpx(24)) {
            Image(systemName: "gift").resizable().scaledToFit().frame(width: SDMP.rpx(32), height: SDMP.rpx(32))
                .foregroundStyle(CYColor.textTertiary).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: SDMP.rpx(8)) {
                Text(verbatim: name).cyText(.label, weight: .semibold).foregroundStyle(CYColor.textPrimary).cyWrapText()
                if let rule { Text(verbatim: rule).cyText(.caption).foregroundStyle(CYColor.textTertiary).cyWrapText() }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(SDMP.rpx(32))
        .modifier(SDMPCard(radius: SDMP.radiusLG))
        .accessibilityElement(children: .combine).accessibilityIdentifier("storeDayPage.perk")
    }
    /// MP FIXA perk-only `mp-sec`: 本店权益 (perk name + rule when sent), then the 核销码 card. Before arrival the card
    /// runs 我已到店 (the code opens once the arrival lands); after it, it shows the code (MP `perkCodeTap`).
    private func perkOnlySection(_ node: PlayStoreDayNode) -> some View {
        let off = node.done || node.supplyAdjusting || node.redeemBlockedNotice != nil
        let spoken = node.done ? L("playStoreDay.cta.redeemed")
            : node.arrived ? L("playStoreDay.cta.verify") : G1TJ.string("g1tj.merchant.arriveOpenCode")
        return VStack(alignment: .leading, spacing: 0) {
            sectionHeader(Text("playMerchant.perk.title"))
            if let perk = node.perk, let name = perk.name {
                perkRow(name: name, rule: perk.redeemRule).padding(.top, SDMP.rpx(24))
            }
            Button {
                guard !node.done, model.receipt != .unknown else { return }
                if !node.arrived && !node.supplyAdjusting { arriveHere() } else { model.openVerifyCode() }
            } label: {
                // MP .mp-perk--code: same surface as the perk row, 16 rpx under it; .is-off fades to 50 %.
                HStack(alignment: .center, spacing: SDMP.rpx(24)) {
                    Image(systemName: "qrcode").resizable().scaledToFit().frame(width: SDMP.rpx(32), height: SDMP.rpx(32))
                        .foregroundStyle(CYColor.textTertiary).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: SDMP.rpx(8)) {
                        G1TJ.text("g1tj.merchant.code").cyText(.label, weight: .semibold).foregroundStyle(CYColor.textPrimary)
                        if node.done { Text(verbatim: L("playStoreDay.cta.redeemed")).cyText(.caption).foregroundStyle(CYColor.textTertiary) }
                    }
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, minHeight: CYSpacing.minTouchTarget, alignment: .leading)
                .padding(SDMP.rpx(32))
                .modifier(SDMPCard(radius: SDMP.radiusLG))
                .contentShape(Rectangle())
                .opacity(off ? 0.5 : 1)
            }
            .buttonStyle(.cyPressable)
            .disabled(off || model.busy || model.consentBusy || model.receipt == .unknown)
            .padding(.top, SDMP.rpx(node.perk?.name == nil ? 24 : 16))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: spoken))
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier("storeDayPage.perkOnly.code")
        }
    }
    /// PLAYM-2: MP 本店权益 (`node.perk.name` + `redeemRule`).
    private func perkSection(name: String, rule: String?) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionHeader(Text("playMerchant.perk.title"))
            perkRow(name: name, rule: rule).padding(.top, SDMP.rpx(24))
        }
    }
    private func infoSection(_ node: PlayStoreDayNode, address: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionHeader(Text("playStoreDay.section.info", tableName: "PlayStoreDay"))
            // MP .mp-addr: one 24 rpx card — pin, address over open hours, trailing 导航 capsule.
            VStack(alignment: .leading, spacing: SDMP.rpx(20)) {
                HStack(alignment: .center, spacing: SDMP.rpx(20)) {
                    Image(systemName: "mappin").resizable().scaledToFit().frame(width: SDMP.rpx(32), height: SDMP.rpx(32))
                        .foregroundStyle(CYColor.textTertiary).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: SDMP.rpx(6)) {
                        Text(verbatim: address).cyText(.meta).foregroundStyle(CYColor.textPrimary).cyWrapText()
                        if let open = openText { Text(verbatim: open).cyText(.caption).foregroundStyle(CYColor.textTertiary) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if !(node.hasCoordinates && makeExternalMaps != nil) {
                        Button { model.mapUnavailable() } label: {
                            Text(verbatim: L("playStoreDay.info.navigate")).cyText(.caption, weight: .semibold).foregroundStyle(CYColor.textPrimary)
                                .padding(.horizontal, SDMP.rpx(26)).padding(.vertical, SDMP.rpx(12))
                                .background(Color.white.opacity(0.12), in: Capsule())
                                .frame(minHeight: CYSpacing.minTouchTarget)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.cyPressable)
                        .accessibilityIdentifier("storeDayPage.info.navigate")
                    }
                }
                if node.hasCoordinates, makeExternalMaps != nil {
                    mapControl(node, label: L("playStoreDay.info.navigate"), id: "storeDayPage.info.navigate")
                }
                if !node.hasCoordinates { PlayStoreDayGeocodeEntry(name: node.name ?? "", address: address) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(SDMP.rpx(24))
            .modifier(SDMPCard(radius: SDMP.radiusLG))
            .padding(.top, SDMP.rpx(24))
        }
    }
    /// Coordinates come only from the server row; the existing external-map host is reused.
    @ViewBuilder private func mapControl(_ node: PlayStoreDayNode, label: String, id: String, spoken: String? = nil) -> some View {
        if node.hasCoordinates, makeExternalMaps != nil {
            PlatformExternalMapHost(destination: .init(name: node.name ?? "", address: node.address, latitude: node.latitude, longitude: node.longitude),
                                    scope: mediaScope, makeModel: makeExternalMaps)
                .accessibilityLabel(Text(verbatim: spoken ?? label)).accessibilityIdentifier(id)
        } else {
            Button { model.mapUnavailable() } label: { ghostTile(label, systemImage: "mappin") }
                .buttonStyle(.cyPressable)
                .accessibilityLabel(Text(verbatim: spoken ?? label)).accessibilityIdentifier(id)
        }
    }
    /// MP .mp-cta__ghost: 108 x 100 rpx tile, radius-lg, play surface + hairline, 34 rpx glyph over an 18 rpx tertiary word.
    private func ghostTile(_ title: String, systemImage: String) -> some View {
        VStack(spacing: SDMP.rpx(4)) {
            Image(systemName: systemImage).resizable().scaledToFit().frame(width: SDMP.rpx(34), height: SDMP.rpx(34))
                .accessibilityHidden(true)
            Text(verbatim: title).cyText(.caption)
        }
        .foregroundStyle(CYColor.textTertiary)
        .frame(minWidth: SDMP.rpx(108), minHeight: SDMP.rpx(100))
        .modifier(SDMPCard(radius: SDMP.radiusLG))
        .contentShape(Rectangle())
    }

    // MARK: Bottom bar
    // Status line sits right above the control it governs; colour only on the dot (mini-program .mp-status).
    // .mp-cta-wrap: one material fading from transparent to the page colour at 16 %, content scrolls under it.
    private func bottomBar(_ node: PlayStoreDayNode) -> some View {
        VStack(spacing: 0) {
            if let degraded = model.degraded {
                Button { Task { await model.retryProofReadback() } } label: {
                    HStack(spacing: SDMP.rpx(16)) {
                        Circle().fill(model.receipt == .unknown ? CYColor.warningText : CYColor.textSecondary)
                            .frame(width: SDMP.rpx(12), height: SDMP.rpx(12)).accessibilityHidden(true)
                        Text(verbatim: degradedText(degraded)).cyText(.caption).foregroundStyle(CYColor.textSecondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.horizontal, SDMP.rpx(8))
                    .frame(minHeight: CYSpacing.minTouchTarget)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.cyPressable)
                .disabled(model.receipt != .unknown).accessibilityIdentifier("storeDayPage.degraded")
                .padding(.bottom, SDMP.rpx(20))
            }
            // AX sizes: the address control, the primary action and 更多 stack, so the primary title is never squeezed.
            bottomBarLayout {
                // fix-1128b #21 (J-11a): MP mp-cta__ghost shows 地址 and reads 导航去这里.
                mapControl(node, label: L("playStoreDay.cta.address"), id: "storeDayPage.cta.address",
                           spoken: L("playStoreDay.cta.navigateHere")).fixedSize()
                // MP .mp-cta order: 地址, then 更多, then the main control.
                if node.offersMore, model.receipt != .unknown {
                    Button { showingMore = true } label: { ghostTile(L("playStoreDay.cta.more"), systemImage: "ellipsis") }
                    .buttonStyle(.cyPressable).disabled(model.busy).fixedSize()
                    .accessibilityLabel(G1TJ.text("g1tj.merchant.moreWays"))  // MP aria-label 更多到店方式
                    .accessibilityIdentifier("storeDayPage.cta.more")
                }
                // BL-89 / pp6 (MP .mp-cta 已核销 branch): 评价 sits in the bottom bar right before 已核销, only after
                // redemption and only when the row carries a merchant id (the entry draws nothing otherwise).
                if node.done { PlayStoreDaySafetyRatingEntry(ownerMemberID: node.merchantID).fixedSize() }
                primaryButton(node).frame(maxWidth: .infinity)
            }
            .confirmationDialog(Text("playStoreDay.cta.more", tableName: "PlayStoreDay"), isPresented: $showingMore, titleVisibility: .hidden) {
                // MP more sheet: 扫描门店码 before arrival; 拍摄到店凭证 after arrival, never for a perk-only store.
                if !node.arrived { Button(L("playStoreDay.more.scan")) { Task { await model.captureAndPrepareScan() } } }
                if !node.perkOnly, node.arrived, !node.selfReported {
                    Button(L("playStoreDay.more.photo")) { Task { await model.captureAndPreparePhoto() } }
                }
                Button(L("playStoreDay.cancel"), role: .cancel) {}
            }
            .alert(Text(verbatim: L("playStoreDay.arrive.purpose")), isPresented: $showingArrivePurpose) {
                Button(L("playStoreDay.cancel"), role: .cancel) { showingArrivePurpose = false }
                Button(L("playStoreDay.arrive.confirm")) { showingArrivePurpose = false; arrivePurposeShown = true; Task { await locateAndArrive() } }
            }
        }
        .padding(.horizontal, SDMP.rpx(32)).padding(.top, SDMP.rpx(56)).padding(.bottom, SDMP.rpx(52))
        .background {
            LinearGradient(stops: [.init(color: SDMP.page.opacity(0), location: 0), .init(color: SDMP.page, location: 0.16)],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea(edges: .bottom)
                .allowsHitTesting(false)
        }
    }
    private var bottomBarLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: SDMP.rpx(22)))
            : AnyLayout(HStackLayout(spacing: SDMP.rpx(22)))
    }
    @ViewBuilder private func primaryButton(_ node: PlayStoreDayNode) -> some View {
        let action = PlayStoreDayPrimaryAction.resolve(node, receipt: model.receipt, arriveRetry: model.arriveRetry)
        // pages/play/merchant: after 我已到店, redeemBlockedText is aria-role=status
        // (.mp-cta__main.is-dead). It replaces 出示核销码 and is not a control.
        if action != .confirmPending, node.supplyAdjusting, !node.done {
            // P1-9: supply left / being replaced → a dead status, no arrive or verify control (MP 门店调整中).
            perkBlockedStatus(L("playStoreDay.cta.supplyAdjusting"))
        } else if let notice = node.redeemBlockedNotice, action == .photo || action == .scan || action == .verify {
            perkBlockedStatus(notice)
        } else {
            switch action {
            case .confirmPending: primary(L("playStoreDay.cta.confirmPending"), disabled: false) { Task { await model.retryProofReadback() } }
            case .arrive: primary(L(model.busy ? "playStoreDay.cta.arriveBusy" : "playStoreDay.cta.arrive"), disabled: model.busy) { arriveHere() }
            case .relocate: primary(L(model.busy ? "playStoreDay.cta.arriveBusy" : "playStoreDay.cta.relocate"), disabled: model.busy) { arriveHere() }
            case .scanUnlock: primary(L(model.busy ? "playStoreDay.cta.scanBusy" : "playStoreDay.cta.scanUnlock"), disabled: model.busy) { Task { await model.captureAndPrepareScan() } }
            case .scan: primary(L(model.busy ? "playStoreDay.cta.scanBusy" : "playStoreDay.cta.scan"), disabled: model.busy) { Task { await model.captureAndPrepareScan() } }
            case .photo: primary(L(model.busy ? "playStoreDay.cta.photoBusy" : "playStoreDay.cta.photo"), disabled: model.busy) { Task { await model.captureAndPreparePhoto() } }
            case .verify: primary(L(model.consentBusy ? "playStoreDay.cta.verifyBusy" : "playStoreDay.cta.verify"), disabled: model.consentBusy) { model.openVerifyCode() }
            case .redeemed: deadTile(L("playStoreDay.cta.redeemed")).accessibilityIdentifier("storeDayPage.cta.primary")
            }
        }
    }
    /// Dead status row. The sentence is the server's; tapping it must not open a code or send a write.
    private func perkBlockedStatus(_ text: String) -> some View {
        deadTile(text)
            .accessibilityAddTraits(.isStaticText)
            .accessibilityIdentifier("storeDayPage.perk.blocked")
    }
    /// MP .mp-cta__main.is-dead: hex 1A1C22 tile, hex 5C636E semibold label, play-line hairline.
    private func deadTile(_ text: String) -> some View {
        Text(verbatim: text)
            .cyText(.button, weight: .semibold)
            .foregroundStyle(SDMP.deadInk)
            .multilineTextAlignment(.center)
            .padding(.horizontal, SDMP.rpx(16))
            .frame(maxWidth: .infinity, minHeight: SDMP.rpx(100), alignment: .center)
            .background(SDMP.deadFill, in: RoundedRectangle(cornerRadius: SDMP.radiusLG, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: SDMP.radiusLG, style: .continuous).strokeBorder(SDMP.line, lineWidth: SDMP.hairline))
            .accessibilityElement(children: .combine)
    }
    /// MP `arriveHere`: purpose prompt once, then one foreground GCJ-02 fix handed to /api/play/arrive.
    private func arriveHere() {
        guard !model.busy else { return }
        if arrivePurposeShown { Task { await locateAndArrive() } } else { showingArrivePurpose = true }
    }
    private func locateAndArrive() async {
        do {
            let fix = try await RoamDeviceFixGCJ.currentGCJ02Fix(provider: RuntimeNativeLocationProvider(enabled: true))
            await model.arrive(longitude: fix.coordinate.longitude, latitude: fix.coordinate.latitude, accuracy: fix.accuracyMeters)
        } catch is CancellationError {
            return
        } catch {
            model.arriveLocationFailed(denied: error as? RoamActionFailure == .locationDenied)
        }
    }
    /// MP .mp-cta__main: 100 rpx white tile, radius-lg, hex 101828 bold button-size label; disabled at 58 %.
    private func primary(_ title: String, disabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(verbatim: title)
                .cyText(.button, weight: .bold)
                .foregroundStyle(SDMP.mainInk)
                .multilineTextAlignment(.center)
                .padding(.horizontal, SDMP.rpx(16))
                .frame(maxWidth: .infinity, minHeight: SDMP.rpx(100))
                .background(Color.white, in: RoundedRectangle(cornerRadius: SDMP.radiusLG, style: .continuous))
                .contentShape(Rectangle())
                .opacity(disabled ? 0.58 : 1)
        }
        .buttonStyle(.cyPressable)
        .disabled(disabled).accessibilityIdentifier("storeDayPage.cta.primary")
    }

    // MARK: Sheets
    // Mini-program half-screen cards (.mp-sheet): play-surface-solid, 24 pt top corners, 44/40 rpx padding;
    // eyebrow, question, option rows with a selected outline, one pill action and a quiet minor link.
    private var gameSheet: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if let node = model.node {
                    Group {
                        if let title = node.gameTitle { Text(verbatim: title) } else { Text("playStoreDay.game.defaultTitle", tableName: "PlayStoreDay") }
                    }
                    .cyText(.caption).tracking(SDMP.rpx(2)).foregroundStyle(CYColor.textTertiary)
                    .accessibilityAddTraits(.isHeader)
                    if let question = node.question {
                        Text(verbatim: question).cyText(.bodyCompact, weight: .semibold).foregroundStyle(CYColor.textPrimary).cyWrapText()
                            .padding(.top, SDMP.rpx(16))
                            .accessibilityIdentifier("storeDayPage.game.question")
                    }
                    if let result = model.game.result {
                        Text(verbatim: resultText(result)).cyText(.bodyCompact, weight: .bold).foregroundStyle(CYColor.textPrimary).cyWrapText()
                            .padding(.top, SDMP.rpx(20))
                            .accessibilityIdentifier("storeDayPage.game.result")
                        sheetPill(L(node.selfReported ? "playStoreDay.game.finish" : "playStoreDay.game.next"), disabled: false) { model.closeGame() }
                            .accessibilityIdentifier("storeDayPage.game.close")
                    } else {
                        if let options = node.options {
                            VStack(spacing: SDMP.rpx(14)) {
                                ForEach(options) { option in
                                    let on = model.game.choice == option.key
                                    Button { model.pick(option.key) } label: {
                                        HStack(spacing: SDMP.rpx(16)) {
                                            Text(verbatim: option.key).cyText(.bodyCompact, weight: .bold)
                                            Text(verbatim: option.text).cyText(.bodyCompact).cyWrapText().frame(maxWidth: .infinity, alignment: .leading)
                                        }
                                        .foregroundStyle(on ? CYColor.textPrimary : CYColor.textSecondary)
                                        .padding(.horizontal, SDMP.rpx(24)).padding(.vertical, SDMP.rpx(22))
                                        .frame(minHeight: CYSpacing.minTouchTarget)
                                        .overlay(RoundedRectangle(cornerRadius: SDMP.optionRadius, style: .continuous)
                                            .strokeBorder(on ? CYColor.textPrimary : CYColor.borderSubtle, lineWidth: SDMP.hairline))
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.cyPressable)
                                    .accessibilityLabel(Text(verbatim: String(format: L("playStoreDay.game.option"), option.key) + " " + option.text))
                                    .accessibilityAddTraits(on ? .isSelected : [])
                                    .accessibilityIdentifier("storeDayPage.game.option." + option.key)
                                }
                            }
                            .padding(.top, SDMP.rpx(24))
                        } else {
                            TextField(text: Binding(get: { model.game.answer }, set: { model.setAnswer($0) })) { Text("playStoreDay.game.placeholder", tableName: "PlayStoreDay") }
                                .cyText(.bodyCompact).foregroundStyle(CYColor.textPrimary)
                                .padding(.horizontal, SDMP.rpx(24)).padding(.vertical, SDMP.rpx(22))
                                .frame(minHeight: CYSpacing.minTouchTarget)
                                .overlay(RoundedRectangle(cornerRadius: SDMP.optionRadius, style: .continuous)
                                    .strokeBorder(CYColor.borderSubtle, lineWidth: SDMP.hairline))
                                .padding(.top, SDMP.rpx(24))
                                .accessibilityLabel(Text("playStoreDay.game.answerLabel", tableName: "PlayStoreDay")).accessibilityIdentifier("storeDayPage.game.answer")
                        }
                        if let error = model.game.error {
                            Button { Task { await model.retryGameReadback() } } label: {
                                Text(verbatim: gameErrorText(error) + (model.game.receipt == .unknown ? " · " + L("playStoreDay.game.recheck") : ""))
                                    .cyText(.caption)
                                    .foregroundStyle(model.game.receipt == .unknown ? CYColor.warningText : CYColor.textTertiary)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.cyPressable)
                            .disabled(model.game.receipt != .unknown).accessibilityIdentifier("storeDayPage.game.error")
                            .padding(.top, SDMP.rpx(16))
                        }
                        let locked = model.game.submitting || model.game.receipt == .unknown
                        sheetPill(L(model.game.receipt == .unknown ? "playStoreDay.game.pending" : model.game.submitting ? "playStoreDay.game.submitting" : "playStoreDay.game.submit"),
                                  disabled: locked) { Task { await model.submitGame() } }
                            .accessibilityIdentifier("storeDayPage.game.submit")
                    }
                }
            }
            .padding(.horizontal, SDMP.rpx(40)).padding(.top, SDMP.rpx(44)).padding(.bottom, SDMP.rpx(56))
        }
        .scrollBounceBehavior(.basedOnSize)
        // MP .mp-mask closes the card; the grabber swipe does the same, and VoiceOver gets the named action.
        .accessibilityAction(named: Text("playStoreDay.mask.close", tableName: "PlayStoreDay")) { model.closeSheets() }
        .presentationBackground(SDMP.surface)
        .presentationCornerRadius(CYRadius.sheet)
        .cyPlayerSheetGlass().presentationDragIndicator(.visible)
    }
    private var taskSheet: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text("playStoreDay.task.title", tableName: "PlayStoreDay").cyText(.caption).tracking(SDMP.rpx(2)).foregroundStyle(CYColor.textTertiary)
                    .accessibilityAddTraits(.isHeader)
                Text(verbatim: model.node?.photoDescription ?? L("playStoreDay.step.photo.default")).cyText(.bodyCompact, weight: .semibold)
                    .foregroundStyle(CYColor.textPrimary).cyWrapText()
                    .padding(.top, SDMP.rpx(16))
                    .accessibilityIdentifier("storeDayPage.task.requirement")
                if let rule = model.node?.rule {
                    Text(verbatim: rule).cyText(.caption).foregroundStyle(CYColor.textSecondary).cyWrapText().padding(.top, SDMP.rpx(14))
                }
                sheetPill(L(model.busy ? "playStoreDay.task.busy" : "playStoreDay.task.photo"), disabled: model.busy) { Task { await model.taskGoPhotoCapturing() } }
                    .accessibilityIdentifier("storeDayPage.task.photo")
                Button { model.closeTaskCard() } label: {
                    Text("playStoreDay.task.later", tableName: "PlayStoreDay").cyText(.caption).foregroundStyle(CYColor.textTertiary)
                        .frame(maxWidth: .infinity, minHeight: CYSpacing.minTouchTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.cyPressable)
                .padding(.top, SDMP.rpx(20))
                .accessibilityIdentifier("storeDayPage.task.later")
            }
            .padding(.horizontal, SDMP.rpx(40)).padding(.top, SDMP.rpx(44)).padding(.bottom, SDMP.rpx(56))
        }
        .scrollBounceBehavior(.basedOnSize)
        .presentationBackground(SDMP.surface)
        .presentationCornerRadius(CYRadius.sheet)
        .cyPlayerSheetGlass().presentationDragIndicator(.visible)
    }
    /// MP .mp-sheet__btn: 32 rpx under the content, btn-h pill, text-primary fill with play-surface ink, bold.
    private func sheetPill(_ title: String, disabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(verbatim: title).cyText(.bodyCompact, weight: .bold).foregroundStyle(SDMP.surface)
                .frame(maxWidth: .infinity, minHeight: SDMP.rpx(88))
                .background(CYColor.textPrimary, in: Capsule())
                .contentShape(Capsule())
                .opacity(disabled ? 0.58 : 1)
        }
        .buttonStyle(.cyPressable)
        .disabled(disabled)
        .padding(.top, SDMP.rpx(32))
    }

    // MARK: Copy
    private func tagKey(_ tag: PlayStoreDayHeaderTag) -> String.LocalizationValue {
        switch tag { case .redeemed: return "playStoreDay.tag.redeemed"; case .photoRecorded: return "playStoreDay.tag.photoRecorded"
        case .arrived: return "playStoreDay.tag.arrived"; case .pending: return "playStoreDay.tag.pending" }
    }
    private func crowdKey(_ crowd: PlayStoreDayCrowd) -> String.LocalizationValue {
        switch crowd { case .queue: return "playStoreDay.crowd.queue"; case .go: return "playStoreDay.crowd.go"; case .unknown: return "playStoreDay.crowd.unknown" }
    }
    private func degradedText(_ value: PlayStoreDayDegraded) -> String {
        switch value { case .quantityUnavailable: return L("playStoreDay.degraded.quantity")
        case .checking: return L("playStoreDay.degraded.checking"); case .stillUnknown: return L("playStoreDay.degraded.still") }
    }
    private func gameErrorText(_ error: PlayStoreDayGameError) -> String {
        switch error {
        case .chooseOption: return L("playStoreDay.game.error.choose")
        case .writeAnswer: return L("playStoreDay.game.error.write")
        case .wrong(let message): return message ?? L("playStoreDay.game.error.wrong")
        case .checking: return L("playStoreDay.game.error.checking")
        case .stillUnknown: return L("playStoreDay.game.error.still")
        case .notRecorded: return L("playStoreDay.game.error.notRecorded")
        }
    }
    private func resultText(_ result: PlayStoreDayAnswerResult) -> String {
        if result.confirmedByReadback { return L("playStoreDay.game.result.recorded") }
        let base = result.message ?? L(result.firstTime ? "playStoreDay.game.result.correct" : "playStoreDay.game.result.completed")
        return base + (result.experience.map { "  " + String(format: L("playStoreDay.game.result.xp"), $0) } ?? "")
    }
    private func noticeText(_ notice: PlayStoreDayNotice) -> String {
        switch notice {
        case .server(let text): return text
        case .arriveTooFar(let meters?): return String(format: L("playStoreDay.notice.arriveTooFar"), meters)
        case .arriveTooFar(nil): return L("playStoreDay.notice.notArrived")
        case .arriveAccuracyLow: return L("playStoreDay.notice.accuracyLow")
        case .arriveLocationMissing: return L("playStoreDay.notice.locationMissing")
        case .arriveScanRequired: return L("playStoreDay.notice.scanRequired")
        case .locationDenied: return L("playStoreDay.notice.locationDenied")
        case .locationFailed: return L("playStoreDay.notice.locationFailed")
        case .arrivalRecorded: return L("playStoreDay.notice.arrivalRecorded")
        case .photoRecorded: return L("playStoreDay.notice.photoRecorded")
        case .proofFailed: return L("playStoreDay.notice.proofFailed")
        case .proofLanded: return L("playStoreDay.notice.proofLanded")
        case .proofNotLanded: return L("playStoreDay.notice.proofNotLanded")
        case .arriveFirst: return L("playStoreDay.notice.arriveFirst")
        case .preferenceUnreachable: return L("playStoreDay.notice.preferenceUnreachable")
        case .handoffFailed: return L("playStoreDay.notice.handoffFailed")
        case .noCoordinates: return L("playStoreDay.notice.noCoordinates")
        case .noCode: return L("playStoreDay.notice.noCode")
        case .noPhoto: return L("playStoreDay.notice.noPhoto")
        case .deviceUnavailable: return L("playStoreDay.notice.deviceUnavailable")
        case .writesUnavailable: return L("playStoreDay.notice.writesUnavailable")
        case .needTicket: return L("playStoreDay.notice.needTicket")
        case .merchantUnconfirmed: return L("playStoreDay.notice.merchantUnconfirmed")
        case .verifyOpenFailed: return L("playStoreDay.notice.verifyOpenFailed")
        case .consentRevoked: return L("playStoreDay.notice.consentRevoked")
        case .consentDeclined: return L("playStoreDay.notice.consentDeclined")
        case .consentWriteFailed: return L("playStoreDay.notice.consentWriteFailed")
        case .consentUnconfirmed: return L("playStoreDay.notice.consentUnconfirmed")
        case .consentWritesUnavailable: return L("playStoreDay.notice.consentWritesUnavailable")
        case .scanFailed: return G1TJ.string("g1tj.merchant.scanFailed")
        case .supplyAdjusting: return G1TJ.string("g1tj.merchant.supplyAdjusting")
        }
    }
}

/// PLAYM-3: states keep the 到店体验 bar title; the loaded hero page shows the store name only after the hero.
private struct PlayStoreDayTitle: ViewModifier {
    let hero: Bool
    let name: String?
    let scrolledAway: Bool
    func body(content: Content) -> some View {
        if hero {
            // MP navigationStyle custom: the hero carries its own round back control (.mp-back); the system bar
            // (with the store's name) only returns once the hero has scrolled away.
            content.cyPageTitle(verbatim: scrolledAway ? (name ?? "") : "")
                .cyHeroChrome(heroScrolledAway: scrolledAway)
        } else {
            content.navigationTitle(Text("playStoreDay.title", tableName: "PlayStoreDay")).navigationBarTitleDisplayMode(.inline)
        }
    }
}

/// Mini-program pages/play/merchant/index.wxss values with no shared token (rpx → pt = screen width / 750).
fileprivate enum SDMP {
    /// Mini-program rpx → pt (screen width / 750; 375 pt board fallback).
    static func rpx(_ v: CGFloat) -> CGFloat { v * scale }
    static var scale: CGFloat { MainActor.assumeIsolated { () -> CGFloat in
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let w = scenes.first.map { min($0.screen.bounds.width, $0.screen.bounds.height) } ?? 375
        return (w > 0 ? w : 375) / 750 } }
    /// `.mp` page floor hex 0D0E12 → nearest token, the surface floor (no CYDS token carries the MP tint).
    static let page = CYColor.bgSurface
    /// `.mp-hero` fill under the cover hex 1A1D24.
    static let heroFill = CYColor.bgElevated
    /// `--cy-color-play-surface-solid` hex 101010 (cards, ghost keys, sheets).
    static let surface = CYColor.bgSurface
    /// `--cy-color-play-line` rgba(255,255,255,.22).
    static let line = Color.white.opacity(0.22)
    /// `.mp-cta__main` label hex 101828 on white.
    static let mainInk = CYDS.Tone.onAccent
    /// `.mp-cta__main.is-dead` hex 1A1C22 fill and hex 5C636E label.
    static let deadFill = CYColor.bgElevated
    static let deadInk = CYDS.Tone.text3
    /// `--cy-radius-lg` 32 rpx / `--cy-radius-md` 24 rpx / option + input 18 rpx.
    static var radiusLG: CGFloat { rpx(32) }
    static var radiusMD: CGFloat { rpx(24) }
    static var optionRadius: CGFloat { rpx(18) }
    /// 1 rpx border.
    static var hairline: CGFloat { max(0.5, rpx(1)) }
}

/// MP play card face: play-surface-solid fill + 1 rpx play-line border at the given radius.
fileprivate struct SDMPCard: ViewModifier {
    let radius: CGFloat
    func body(content: Content) -> some View {
        content
            .background(SDMP.surface, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(SDMP.line, lineWidth: SDMP.hairline))
    }
}
