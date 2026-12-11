import SwiftUI
import UIKit

@MainActor struct CooperationInviteDetailView: View {
    let key: CooperationInviteKey
    let reader: any CooperationReading
    var peerReader: (any CoopFlowReading)? = nil
    private struct CopyHost: Hashable { let reader: ObjectIdentifier; let key: CooperationInviteKey }
    var body: some View {
        CooperationInviteDetailContent(key: key, reader: reader, peerReader: peerReader)
            .id(CopyHost(reader: ObjectIdentifier(reader), key: key))
            .environment(\.cooperationMissingInvite, true)
            .environment(\.cooperationListIssues, false)
    }
}

@MainActor private struct CooperationInviteDetailContent: View {
    let key: CooperationInviteKey
    let reader: any CooperationReading
    var peerReader: (any CoopFlowReading)? = nil
    @Environment(\.cooperationProjectDestination) private var topicDestination
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.locale) private var locale
    @StateObject private var phoneCopy: CooperationPhoneCopyOwner
    @State private var openedTopic: Int?
    @State private var topicReturn: UInt64 = 0
    @State private var phoneToastKey: LocalizedStringKey?
    @State private var phoneToastTone: IslandTone = .success
    init(key: CooperationInviteKey, reader: any CooperationReading, peerReader: (any CoopFlowReading)? = nil) {
        self.key = key; self.reader = reader; self.peerReader = peerReader
        _phoneCopy = StateObject(wrappedValue: CooperationPhoneCopyOwner(reader: reader, key: key))
    }
    /// MP invite-detail `.iv-top .hd-status`: pending / accepted / closed status pill (caption, pill radius).
    private func statusLabel(_ row: CooperationInvite) -> some View {
        let tone: CYMiniBadgeTone = row.status == 0 ? .pending : row.status == 1 ? .accepted : .muted
        return CYMiniBadge(Text(LocalizedStringKey(row.statusKey)), tone: tone)
            .accessibilityIdentifier("cooperation.detail.status")
    }
    /// MP `.kv meta-contact` muted value: the 联系方式 label with the reason the contact isn't shown.
    private func contactNote(_ note: LocalizedStringKey, divider: Bool) -> some View {
        detailKV(divider: divider) { Text("cooperation.detail.section.contact") } value: {
            Text(note).cyText(.caption, weight: .medium).foregroundStyle(CYColor.textTertiary).fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("cooperation.detail.contactNote")
    }
    /// MP `.kv`: 48 pt row, label `--cy-font-label` in secondary text on the left, value 600 on the right; a hairline
    /// (`--cy-border-card`) between consecutive rows.
    private func detailKV<Key: View, Value: View>(divider: Bool = true, @ViewBuilder _ key: () -> Key, @ViewBuilder value: () -> Value) -> some View {
        VStack(spacing: 0) {
            if divider { Divider() }
            HStack(alignment: .center, spacing: CoopInvMetric.mainGap) {
                key().cyText(.caption).foregroundStyle(CYColor.textTertiary)
                value()
                    .cyText(.caption, weight: .semibold)
                    .foregroundStyle(CYColor.textPrimary)
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .frame(minHeight: CoopDetailMetric.kvHeight)
        }
    }
    /// MP `.card-title`: `--cy-type-section-title` 700, 8 pt above the first row.
    private func detailCardTitle(_ key: LocalizedStringKey) -> some View {
        Text(key).cyText(.sectionTitle, weight: .bold).foregroundStyle(CYColor.textPrimary)
            .accessibilityAddTraits(.isHeader)
            .padding(.bottom, CYSpacing.sm)
    }
    /// MP `.iv-from`: 发给/来自 {name} · {time}, caption tertiary, right-aligned.
    private func partnerLine(_ row: CooperationInvite) -> some View {
        HStack(spacing: CYSpacing.xs) {
            Text(LocalizedStringKey(key.direction == .received ? "cooperation.detail.from" : "cooperation.detail.to"))
            if let name = row.partner?.name, !name.isEmpty { Text(verbatim: name) } else { Text("cooperation.detail.counterparty") }
            if let time = partnerTime(row.createTime) {
                Text(verbatim: "· " + time).monospacedDigit()
            }
        }
        .cyText(.caption).foregroundStyle(CYColor.textTertiary)
        .multilineTextAlignment(.trailing)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("cooperation.detail.partner")
    }
    private func partnerTime(_ value: CooperationSourceTime?) -> String? {
        guard let value else { return nil }
        if case .text(let text) = value { return text.isEmpty ? nil : text }
        return value.date.map { LocaleDisplay.monthDayTime($0, locale: locale) }
    }
    var body: some View {
        CooperationReadScreen(reader: reader, resource: "invite.\(key.direction.rawValue).\(key.id).return.\(topicReturn)", operation: {
            guard key.id > 0 else { throw CooperationReadFailure.unavailable }
            return try await phoneCopy.load(reader: reader, key: key)
        }) { detail in
            let row = detail.row
            let view = CooperationInvitePresentation(invite: row, direction: key.direction)
            let closed = (row.status ?? 0) >= 2
            Section {
                // MP invite-detail `.iv` (wxml:40-66): one white hero card, radius 40rpx — cover (dimmed once closed, bottom
                // shade) → status pill + 来自/发给 · time → topic name → 合作双方 type line → countdown → 查看主题 target.
                // MC7-32-2: the invite's real cover only; no cover data → no cover block.
                VStack(alignment: .leading, spacing: 0) {
                    if let cover = TemplateBrowserPort.coverURL(row.coverURL) {
                        CYAsyncImage(url: cover) { phase in
                            if let image = phase.image { image.resizable().scaledToFill() }
                            else { Rectangle().fill(CYColor.bgSurfaceSubtle) }
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: CoopDetailMetric.coverHeight)
                        .overlay(alignment: .bottom) {
                            LinearGradient(colors: [Color.black.opacity(0), Color.black.opacity(0.16)], startPoint: .top, endPoint: .bottom)
                                .frame(height: CoopDetailMetric.coverShade)
                        }
                        .clipped()
                        .opacity(closed ? 0.55 : 1)
                        .accessibilityHidden(true)
                    }
                    VStack(alignment: .leading, spacing: 0) {
                        ViewThatFits(in: .horizontal) {
                            HStack(alignment: .center, spacing: CYSpacing.md) {
                                statusLabel(row)
                                Spacer(minLength: CYSpacing.sm)
                                partnerLine(row)
                            }
                            VStack(alignment: .leading, spacing: CYSpacing.xs) {
                                statusLabel(row)
                                partnerLine(row)
                            }
                        }
                        if let name = row.topicName {
                            // MP `.iv-name`: `--cy-font-sheet-title` 800, 16 pt below the status row.
                            Text(verbatim: name).cyText(.sheetTitle, weight: .heavy).foregroundStyle(CYColor.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                                .accessibilityAddTraits(.isHeader)
                                .padding(.top, CYSpacing.lg)
                        }
                        // MP `.iv-type` (typeText): the parties line under the topic name.
                        CooperationInvitePartyText(view: view).cyText(.caption).foregroundStyle(CYColor.textTertiary)
                            .padding(.top, CYSpacing.sm)
                            .accessibilityIdentifier("cooperation.detail.typeLine")
                        // MC8-32-3 (invite-detail wxml:52): the pending invite's validity under the hero.
                        if let countdown = CoopInviteCountdown.value(status: row.status, expire: row.expireTime) {
                            CoopInviteCountdownText(value: countdown).cyText(.caption).foregroundStyle(CYColor.warningText).monospacedDigit()
                                .padding(.top, CYSpacing.xs)
                                .accessibilityIdentifier("cooperation.detail.countdown")
                        }
                        // MP `.iv-target`: 邀请你承接 {据点} / 查看主题 · 章节、节点与玩法, 主题详情 ›; opens the public topic screen.
                        if let topic = row.topicId, CooperationProjectNavigation(topicID: topic, invite: key).opens, topicDestination != nil {
                            Button { openedTopic = topic } label: {
                                HStack(alignment: .center, spacing: CYSpacing.md) {
                                    Image(systemName: "mappin.and.ellipse").imageScale(.medium).accessibilityHidden(true)
                                    VStack(alignment: .leading, spacing: CYSpacing.xxs) {
                                        Text(LocalizedStringKey(row.supplyStationId != nil ? "vfo.coop.detail.target.station" : "nativeR2.mapHome.card.viewTopic"))
                                            .cyText(.caption)
                                        Group {
                                            if row.supplyStationId != nil {
                                                if let station = row.supplyStationName { Text(verbatim: station) }
                                                else if let stationID = row.supplyStationId { Text("merchantCoop.station.fallback \(stationID)") }
                                            } else { Text("vfo.coop.detail.target.topicValue") }
                                        }
                                        .cyText(.bodyCompact, weight: .bold)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    Text("vfo.coop.detail.target.go").cyText(.caption, weight: .semibold)
                                    Image(systemName: "chevron.right").imageScale(.small).accessibilityHidden(true)
                                }
                                .foregroundStyle(CYColor.infoText)
                                .padding(CYSpacing.lg)
                                .background(CYColor.infoSoft, in: RoundedRectangle(cornerRadius: CoopDetailMetric.targetRadius, style: .continuous))
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.cyPressable)
                            .padding(.top, CYSpacing.xxl)
                            .accessibilityIdentifier("cooperation.project.open.\(topic)")
                        }
                    }
                    .padding(CoopDetailMetric.cardPadding)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(CYColor.bgElevated)
                .clipShape(RoundedRectangle(cornerRadius: CYRadius.xl, style: .continuous))
                .padding(.top, CYSpacing.sm)
                .padding(.bottom, CYSpacing.lg)
                .coopDetailBareRow()
                // MP has no 邀约编号 / 创建时间 / 招募截止时间 rows: the time is on the partner line, validity in the countdown.
                CoopInviteReadReceiptRow(peerReader: peerReader, inviteID: row.id, direction: key.direction)
                    .cyText(.caption)
                    .padding(.horizontal, CoopInvMetric.inlinePaddingX)
                    .frame(maxWidth: .infinity, minHeight: CYSpacing.minTouchTarget, alignment: .leading)
                    .background(CYColor.bgElevated, in: RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous))
                    .padding(.bottom, CYSpacing.lg)
                    .coopDetailBareRow()
            }
            // mp-activity r3 (MP invite-detail wxml:69-95, 走查 v2 "联系方式并进条款卡"): one white 合作条款 card in MP order —
            // own club, contact, parties, split, station, seats, deposit, then the partner's credit.
            let creditPeer: CoopPeerMember? = peerReader == nil ? nil : CoopPeerMember(direction: key.direction, fromType: row.fromType, fromID: row.fromId, toType: row.toType, toID: row.toId)
            let showsContact = view.contact != .acceptedWithoutContact
            Section {
                VStack(alignment: .leading, spacing: 0) {
                    detailCardTitle("cooperation.detail.section.terms")
                    if let party = row.viewerPartyName {
                        detailKV(divider: false) { Text(LocalizedStringKey(key.direction == .received ? "cooperation.detail.receivingClub" : "cooperation.detail.sendingClub")) } value: { Text(verbatim: party) }
                            .accessibilityElement(children: .combine)
                            .accessibilityIdentifier("cooperation.detail.viewerParty")
                    }
                    switch view.contact {
                    case .visible(let text):
                        detailKV(divider: row.viewerPartyName != nil) { Text("cooperation.detail.section.contact") } value: {
                            HStack(spacing: CYSpacing.sm) {
                                Text(verbatim: text).textSelection(.enabled).accessibilityIdentifier("cooperation.detail.contact")
                                // MP `.meta-copy`: 复制 pill beside the number.
                                if let intent = phoneCopy.intent(detail: detail, reader: reader, key: key) {
                                    Button {
                                        phoneCopy.copy(intent) { phone in
                                            UIPasteboard.general.setItems([["public.utf8-plain-text": phone]],
                                                options: [.localOnly: true, .expirationDate: Date().addingTimeInterval(120)])
                                        }
                                    } label: {
                                        Text("merchant.ledger.copy").cyText(.caption, weight: .semibold).foregroundStyle(CYColor.textPrimary)
                                            .padding(.horizontal, CoopDetailMetric.copyPaddingX)
                                            .padding(.vertical, CYSpacing.xxs)
                                            .background(CYColor.bgSurfaceSubtle, in: Capsule())
                                            .frame(minHeight: CYSpacing.minTouchTarget)
                                            .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.cyPressable)
                                    .accessibilityLabel(Text("cooperation.phone.copy"))
                                    .accessibilityIdentifier("cooperation.phone.copy")
                                }
                            }
                        }
                        if let result = phoneCopy.resultKey {
                            Text(LocalizedStringKey(result)).cyText(.caption).foregroundStyle(CYColor.textTertiary)
                                .accessibilityIdentifier("cooperation.phone.copy.result")
                        }
                    case .afterAcceptReceived: contactNote("cooperation.detail.contact.afterAcceptReceived", divider: row.viewerPartyName != nil)
                    case .afterAcceptSent: contactNote("cooperation.detail.contact.afterAcceptSent", divider: row.viewerPartyName != nil)
                    // MP k9 (p2 N-14): accepted without contact details → no contact row; 联系合作方 below covers it.
                    case .acceptedWithoutContact: EmptyView()
                    case .ended: contactNote("cooperation.detail.contact.ended", divider: row.viewerPartyName != nil)
                    }
                    // MP 合作双方 (utils/coop-invite-view.js typeText) after the contact row.
                    detailKV(divider: row.viewerPartyName != nil || showsContact) { Text("cooperation.parties") } value: { CooperationInvitePartyText(view: view) }
                        .accessibilityElement(children: .combine).accessibilityIdentifier("cooperation.detail.parties")
                    // MR-36 (`186:6119`): the terms read as a table; the split is the one bold row.
                    detailKV { Text("cooperation.detail.share") } value: { CooperationInviteTermsText(terms: view.terms) }
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("cooperation.detail.terms")
                    // MC7-32-3: MP invite-detail/index.wxml:85 核销据点 (supplyStationView): name, else 据点 #id, plus the lock note.
                    if let stationID = row.supplyStationId {
                        detailKV { Text("merchantCoop.station.label") } value: {
                            VStack(alignment: .trailing, spacing: CYSpacing.xxs) {
                                if let name = row.supplyStationName { Text(verbatim: name) }
                                else { Text("merchantCoop.station.fallback \(stationID)") }
                                Text(LocalizedStringKey(row.status == 1 ? "merchantCoop.station.note.accepted" : "merchantCoop.station.note.beforeAccept"))
                                    .cyText(.caption).foregroundStyle(CYColor.textTertiary)
                            }
                        }
                        .accessibilityElement(children: .combine).accessibilityIdentifier("cooperation.detail.supplyStation")
                    }
                    // MP order: 席位 after 核销据点.
                    let slotPage = CooperationInviteDetailPage.project(key: key, result: .success(detail))
                    if case .text(let slotCount) = slotPage.slotCount, case .text(let slotCapacity) = slotPage.slotCapacity, let kind = detail.slotLine?.kind {
                        detailKV { Text(LocalizedStringKey(kind == .gamePending ? "cooperation.slot.game" : "cooperation.slot.topic")) } value: {
                            Text(verbatim: "\(slotCount) / \(slotCapacity)").monospacedDigit()
                        }
                        .accessibilityElement(children: .combine)
                    }
                    // MP `.v--owed`: the deposit is the one value in the danger colour when owed.
                    detailKV { Text("cooperation.detail.section.deposit") } value: { CooperationInviteDepositText(deposit: view.deposit) }
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("cooperation.detail.deposit")
                    if row.termsFrozen {
                        detailKV { Label("cooperation.termsFrozen", systemImage: "lock") } value: { EmptyView() }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .coopDetailCard(piece: creditPeer == nil ? .whole : .top)
                if let peerReader, let creditPeer {
                    // BL-103: MP shows the partner's 90-day credit as the last row; the app opens its credit page.
                    NavigationLink { CoopPeerCreditView(reader: peerReader, peer: creditPeer) } label: {
                        VStack(spacing: 0) {
                            Divider()
                            HStack {
                                Text("context.coop.peerCredit").cyText(.caption).foregroundStyle(CYColor.textTertiary)
                                Spacer(minLength: CYSpacing.sm)
                                Image(systemName: "chevron.right").imageScale(.small).foregroundStyle(CYColor.textTertiary).accessibilityHidden(true)
                            }
                            .frame(minHeight: CoopDetailMetric.kvHeight)
                        }
                    }
                    .questifyHidesLinkIndicator()
                    .coopDetailCard(piece: .bottom)
                }
            }
            Section {
                // MP `.card` 留言 (wxml:97-121): bubbles on the page tone, radius 8/16/16/16; the handling reason on the warm
                // tone; 还没有留言。 when both are empty.
                VStack(alignment: .leading, spacing: 0) {
                    detailCardTitle("cooperation.detail.messages")
                    if let message = row.message, !message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        VStack(alignment: .leading, spacing: CYSpacing.sm) {
                            Text(verbatim: message).cyText(.bodyCompact).foregroundStyle(CYColor.textPrimary).fixedSize(horizontal: false, vertical: true)
                            HStack(spacing: CYSpacing.xs) {
                                Text(LocalizedStringKey(view.messageIsOurs ? "cooperation.detail.us" : "cooperation.detail.them"))
                                if let time = partnerTime(row.createTime) { Text(verbatim: "· " + time).monospacedDigit() }
                            }.cyText(.caption).foregroundStyle(CYColor.textTertiary)
                        }
                        .padding(CYSpacing.lg)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(CYColor.bgPage, in: UnevenRoundedRectangle(topLeadingRadius: CYRadius.sm, bottomLeadingRadius: CoopDetailMetric.bubbleRadius,
                                                                              bottomTrailingRadius: CoopDetailMetric.bubbleRadius, topTrailingRadius: CoopDetailMetric.bubbleRadius, style: .continuous))
                        .padding(.top, CYSpacing.sm)
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("cooperation.detail.message")
                    }
                    if let reason = row.handleReason, !reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        VStack(alignment: .leading, spacing: CYSpacing.sm) {
                            Text(verbatim: reason).cyText(.bodyCompact).foregroundStyle(CYColor.textPrimary).fixedSize(horizontal: false, vertical: true)
                            Text(LocalizedStringKey(view.handleReasonIsOurs ? "cooperation.detail.reason.us" : "cooperation.detail.reason.them"))
                                .cyText(.caption).foregroundStyle(CYColor.textTertiary)
                        }
                        .padding(CYSpacing.lg)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(CYColor.warningSoft, in: UnevenRoundedRectangle(topLeadingRadius: CYRadius.sm, bottomLeadingRadius: CoopDetailMetric.bubbleRadius,
                                                                                   bottomTrailingRadius: CoopDetailMetric.bubbleRadius, topTrailingRadius: CoopDetailMetric.bubbleRadius, style: .continuous))
                        .padding(.top, CYSpacing.sm)
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("cooperation.detail.handleReason")
                    }
                    if (row.message ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && (row.handleReason ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Text("cooperation.detail.noMessages").cyText(.caption).foregroundStyle(CYColor.textTertiary)
                            .padding(.vertical, CYSpacing.md)
                    }
                    if view.input == .hidden && row.status == 1 && !row.legacyReadonly {
                        Text("cooperation.detail.contactHint").cyText(.caption).foregroundStyle(CYColor.textTertiary)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, CYSpacing.sm)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .coopDetailCard(piece: .whole)
            }
            CooperationInviteActionSections(view: view, peerReader: peerReader)
            if !row.legacyReadonly && row.depositRefundPending {
                Section {
                    VStack(alignment: .leading, spacing: 0) {
                        detailCardTitle("cooperation.deposit")
                        Label("cooperation.refundPending", systemImage: "clock").cyText(.caption).foregroundStyle(CYColor.textSecondary)
                            .frame(minHeight: CoopDetailMetric.kvHeight)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .coopDetailCard(piece: .whole)
                }
            }
            Section { CooperationReadOnlyNotice() }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            // MP `cy-page-title 协作详情` under a plain nav bar (the status lives on the hero card, not in the title).
            CYHeroHeader("cooperation.detail.title")
                .padding(.horizontal, CYSpacing.pageHorizontal)
                .padding(.top, CYSpacing.sm)
                .padding(.bottom, CYSpacing.md)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(CYColor.bgPage)
        }
        .cyHeroScreen()
        // vf 12-11: MP invite-detail is flat `--cy-bg-page` (merchant ground) with white cards 16 pt apart.
        .scrollContentBackground(.hidden)
        .listSectionSpacing(.compact)
        .cyDomainScreen(.merchant)
        .cyHideTabBar(true)
        .onAppear { phoneCopy.appear(active: scenePhase == .active) }
        .onDisappear { phoneCopy.disappear() }
        .onChange(of: scenePhase) { _, phase in phoneCopy.sceneChanged(active: phase == .active) }
        .onChange(of: reader.scope) { _, _ in phoneCopy.retire(); openedTopic = nil }
        .onChange(of: ObjectIdentifier(reader)) { _, _ in phoneCopy.retire(); openedTopic = nil }
        .onChange(of: reader.isAuthenticated) { _, _ in openedTopic = nil }
        .onChange(of: key) { _, _ in phoneCopy.retire(); openedTopic = nil; phoneToastKey = nil }
        .onChange(of: phoneCopy.resultKey) { _, resultKey in
            guard let resultKey else { return }
            phoneToastTone = ClubIslandStatusTone.forResultKey(resultKey)
            phoneToastKey = LocalizedStringKey(resultKey)
        }
        .clubIslandStatus(message: $phoneToastKey, tone: phoneToastTone, surface: "coop-invite")
        .onChange(of: openedTopic) { previous, next in
            guard previous != nil, next == nil else { return }
            topicReturn &+= 1
        }
        .navigationDestination(item: $openedTopic) { topicID in
            CooperationProjectNavigationDestination(topicID: topicID, invite: key, destination: topicDestination)
        }
    }
}

/// A local device action belongs to one successful detail read and one explicit gesture.
@MainActor final class CooperationPhoneCopyOwner: ObservableObject {
    struct Intent {
        fileprivate let id: UUID
        fileprivate let readID: UUID
        fileprivate let scope: UUID
        fileprivate let phone: String
    }
    private let reader: any CooperationReading
    private let key: CooperationInviteKey
    private var visible = false, active = false
    private var readID = UUID(), gestureID = UUID()
    private var loadedScope: UUID?
    private var detail: CooperationInviteDetail?
    @Published private var result: String?
    @Published private var revision = 0
    init(reader: any CooperationReading, key: CooperationInviteKey) { self.reader = reader; self.key = key }
    private var current: Bool {
        reader.isConfigured && reader.isAuthenticated && loadedScope == reader.scope
    }
    var resultKey: String? { visible && active && current ? result : nil }
    func appear(active: Bool) {
        visible = true; self.active = active
        if !active { retire() }
    }
    func disappear() { visible = false; active = false; retire() }
    func sceneChanged(active: Bool) {
        self.active = visible && active
        if !self.active { retire() }
    }
    func retire() {
        readID = UUID(); gestureID = UUID(); loadedScope = nil; detail = nil; result = nil; revision += 1
    }
    func load(reader supplied: any CooperationReading, key suppliedKey: CooperationInviteKey) async throws -> CooperationInviteDetail {
        // The original read remains authoritative even when local copying is unavailable.
        let observes = suppliedKey == key && ObjectIdentifier(supplied) == ObjectIdentifier(reader)
        if observes { retire() }
        let request = readID, scope = supplied.scope
        let value = try await supplied.detail(key: suppliedKey)
        if observes, !Task.isCancelled, request == readID, scope == reader.scope,
           reader.isConfigured, reader.isAuthenticated, value.row.id == key.id {
            detail = value; loadedScope = scope; revision += 1
        }
        return value
    }
    func intent(detail displayed: CooperationInviteDetail, reader supplied: any CooperationReading,
                key suppliedKey: CooperationInviteKey) -> Intent? {
        guard visible, active, current, suppliedKey == key,
              ObjectIdentifier(supplied) == ObjectIdentifier(reader), let detail, detail == displayed,
              let phone = detail.row.partner?.phone, !phone.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              let displayedPhone = displayed.row.partner?.phone, phone.utf8.elementsEqual(displayedPhone.utf8),
              let loadedScope else { return nil }
        return Intent(id: gestureID, readID: readID, scope: loadedScope, phone: phone)
    }
    @discardableResult func copy(_ intent: Intent, write: (String) throws -> Void) -> Bool {
        guard visible, active, current, intent.id == gestureID, intent.readID == readID,
              intent.scope == loadedScope, let phone = detail?.row.partner?.phone,
              phone.utf8.elementsEqual(intent.phone.utf8) else { return false }
        let completion = UUID(); gestureID = completion; result = nil
        do {
            try write(phone)
            guard visible, active, current, gestureID == completion, readID == intent.readID else { return true }
            result = "cooperation.phone.copied"
        } catch {
            guard visible, active, current, gestureID == completion, readID == intent.readID else { return false }
            result = "cooperation.phone.copyFailed"
            return false
        }
        return true
    }
}

/// Received invites post `/api/coop/invite/read`. Opening a sent invite does not.
@MainActor private struct CoopInviteReadReceiptRow: View {
    let peerReader: (any CoopFlowReading)?
    let inviteID: Int
    let direction: CooperationDirection
    @State private var phase = Phase.loading
    private enum Phase { case loading, done, failed }
    var body: some View {
        Group {
            if direction == .sent {
                Text("coop.readReceipt.sent")
                    .font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("cooperation.detail.read.sent")
            } else {
                switch phase {
                case .loading:
                    Text("coop.readReceipt.marking").font(.footnote).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("cooperation.detail.read.loading")
                case .done:
                    Label { Text("coop.readReceipt.done") } icon: { Image(systemName: "checkmark.circle.fill").foregroundStyle(.green) }
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("cooperation.detail.read.done")
                case .failed:
                    CYSectionFailure {
                        Text("coop.readReceipt.failed")
                    } actions: {
                        Button { Task { await mark() } } label: { Text("action.retry") }
                    }.accessibilityIdentifier("cooperation.detail.read.failed")
                }
            }
        }
        .task(id: "\(direction.rawValue).\(inviteID)") { await mark() }
    }
    private func mark() async {
        guard direction == .received, inviteID > 0, let peerReader else { phase = .failed; return }
        phase = .loading
        do { _ = try await peerReader.markInviteRead(inviteID: inviteID); phase = .done }
        catch { phase = .failed }
    }
}

/// vf 12-11 — MP invite-detail metrics (rpx ÷ 2): `.iv-body` / `.card` padding `--cy-space-5` 24, cover 320rpx, shade 140rpx,
/// `.iv-target` radius 28rpx, `.kv` / `.op` min height 96rpx, bubble radius `--cy-radius-lg`, `.meta-copy` 18rpx side padding.
enum CoopDetailMetric {
    static let cardPadding: CGFloat = 24
    static let coverHeight: CGFloat = 160
    static let coverShade: CGFloat = 70
    static let targetRadius: CGFloat = 14
    static let kvHeight: CGFloat = 48
    static let bubbleRadius: CGFloat = 16
    static let copyPaddingX: CGFloat = 9
    static let cardGap: CGFloat = 16
}

private extension View {
    /// A row that draws its own surface: no List background, insets or separators.
    func coopDetailBareRow() -> some View {
        listRowInsets(EdgeInsets()).listRowSeparator(.hidden).listRowBackground(Color.clear)
    }
    /// MP invite-detail `.card`: white, radius 40rpx, 24 pt padding, 16 pt below; `piece` joins a card's List rows.
    func coopDetailCard(piece: CoopCardPiece) -> some View {
        let opensTop = piece == .whole || piece == .top
        let closesBottom = piece == .whole || piece == .bottom
        let topRadius = opensTop ? CYRadius.xl : 0
        let bottomRadius = closesBottom ? CYRadius.xl : 0
        return padding(EdgeInsets(top: opensTop ? CoopDetailMetric.cardPadding : 0, leading: CoopDetailMetric.cardPadding,
                                  bottom: closesBottom ? CoopDetailMetric.cardPadding : 0, trailing: CoopDetailMetric.cardPadding))
            .background(UnevenRoundedRectangle(topLeadingRadius: topRadius, bottomLeadingRadius: bottomRadius,
                                               bottomTrailingRadius: bottomRadius, topTrailingRadius: topRadius, style: .continuous)
                .fill(CYColor.bgElevated))
            .padding(.bottom, closesBottom ? CoopDetailMetric.cardGap : 0)
            .coopDetailBareRow()
    }
}
