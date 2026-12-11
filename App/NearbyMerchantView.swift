import SwiftUI
import UIKit

private struct CooperationNearbyDestinationKey: EnvironmentKey {
    static let defaultValue: (@MainActor () -> AnyView)? = nil
}
extension EnvironmentValues {
    var cooperationNearbyDestination: (@MainActor () -> AnyView)? {
        get { self[CooperationNearbyDestinationKey.self] }
        set { self[CooperationNearbyDestinationKey.self] = newValue }
    }
}
@MainActor struct SessionNearbyMerchantsView: View {
    @ObservedObject var session: AppSession
    /// MC8-33-3: `?topicId=&topicName=` (or coop-list 再邀别人) scopes the page to one topic.
    var topic: CoopNearbyTopicContext? = nil
    var body: some View {
        Group {
            if session.account == nil {
                // MC7-33-8: a guest sees 登录后查看附近商家 + 登录 (MP coop/nearby/index.wxml:46), not plain text.
                List {
                    MerchantCoopSignInState(title: "merchantCoop.nearby.signIn", identifier: "nearbyMerchant.signIn")
                        .listRowBackground(Color.clear)
                }
                .cyMiniListScreen().cyPageTitle("cooperation.nearby.title")
            } else if let model = session.nearbyMerchantCoordinator {
                NearbyMerchantView(model: model, publicMerchant: session.publicMerchantHomeContext,
                                   topicScope: Self.topicScope(session: session, topic: topic))
            } else { Text("coopflow.nearby.unavailable") }
        }.id(session.sessionRevision).privacySensitive()
    }
}
@MainActor struct NearbyMerchantView: View {
    @Bindable var model: NearbyMerchantCoordinator
    var publicMerchant = PublicMerchantHomeContext()
    /// MC8-33-1/-2/-5: topic mode (邀请商家): invitable merge and 邀请补位. Nil keeps the plain 找商家 page.
    var topicScope: NearbyMerchantTopicScope? = nil
    /// Design fixtures only: open with the consent already given (the search itself is still the caller's).
    var startsConsented = false
    @State private var invitable: [NearbyMerchantInvitableRow] = []
    @State private var invitableFailed = false
    /// MP 选择补位操作 → chosen candidate; pushes the focused C9 flow.
    @State private var replacementFocus: CoopNearbyReplacementOption?
    @State private var purposeAccepted = false
    @State private var operation: Task<Void, Never>?
    @State private var publicHomeSelection: NearbyMerchantCoordinator.PublicHomeSelection?
    @State private var toastMessage: String?
    /// MP coop/nearby callMerchant: 已打开拨号界面 on success, 电话暂时没有拨出 on failure (action-state, wxml:16-18).
    @State private var callOpened: Bool?
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    var body: some View {
        let page = NearbyMerchantPage.resolve(phase: model.phase, rows: model.rows)
        // vf 12-11 (MP coop/nearby, theme-merchant): `cy-page-title` 附近商家 / 找商家承接 with the topic name under it,
        // then one `.merchant-result` venue photo card per merchant (24rpx apart) on the flat page ground — no grouped list.
        CYLargeTitleScroll(title: Text(LocalizedStringKey(topicScope == nil ? "cooperation.nearby.title" : "merchantCoop.nearby.topic.title"))) {
            VStack(alignment: .leading, spacing: NearbyMP.resultGap) {
                if let topicScope {
                    // MP `cy-page-title` subtitle = topicName (8rpx under the title).
                    Text(verbatim: topicScope.topic.topicName)
                        .cyText(.bodyCompact).foregroundStyle(CYDS.Tone.text2)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, NearbyMP.subtitlePull)
                        .accessibilityIdentifier("nearbyMerchant.topic.header")
                }
                if callOpened != nil {
                    // MP coop/nearby wxml:16-18: the action receipt / 操作未完成 line sits under the title, above every list state.
                    if callOpened == true {
                        // MP `.action-state--ok`: a 44 pt card line in the success colour.
                        Text("mpr3.coop.nearby.callOpened").cyText(.meta).foregroundStyle(CYColor.successText)
                            .modifier(NearbyMPStateLine())
                            .accessibilityIdentifier("nearbyMerchant.callOpened")
                    }
                    if callOpened == false {
                        // MP wxml:17-18 cy-inline-error title 操作未完成 over the action error.
                        VStack(alignment: .leading, spacing: CYSpacing.xs) {
                            Label("mpr3.coop.nearby.actionFailed", systemImage: "exclamationmark.circle")
                                .cyText(.bodyMedium).foregroundStyle(CYColor.dangerText)
                            Text("mpr3.coop.nearby.callFailed").cyText(.meta).foregroundStyle(CYColor.textSecondary)
                        }
                        .fixedSize(horizontal: false, vertical: true)
                        .modifier(NearbyMPStateLine())
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("nearbyMerchant.callFailed")
                    }
                }
                // App-only privacy step (the MP opens with the privacy gate): purpose + consent + search as one card.
                VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                    Text("nearbyMerchant.purpose").cyText(.meta).foregroundStyle(CYColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Toggle("nearbyMerchant.consent", isOn: $purposeAccepted)
                        .tint(nil)
                    Button("nearbyMerchant.search") { operation = Task { await model.search(purposeAccepted: purposeAccepted) } }
                        .buttonStyle(.cyPrimary)
                        .disabled(!purposeAccepted || !model.available || model.isBusy)
                        .accessibilityIdentifier("nearbyMerchant.search")
                    if !model.available { Text("coopflow.nearby.unavailable").cyText(.meta).foregroundStyle(CYColor.textTertiary) }
                }
                .modifier(NearbyMPCard())
                // Loading / failure / permission states (grouped so the stack stays within ten children).
                Group {
                if model.isBusy {
                    // MP coop/nearby: skeleton on the first load, 正在刷新附近商家… while results are already on screen.
                    if model.rows.isEmpty { CYSkeleton(variant: .card) } else {
                        Label { Text("mpr3.coop.nearby.refreshing") } icon: { ProgressView() }
                            .cyText(.meta).foregroundStyle(CYColor.textSecondary)
                            .modifier(NearbyMPStateLine())
                            .accessibilityIdentifier("nearbyMerchant.refreshing")
                    }
                }
                if model.phase == .failed && !model.rows.isEmpty {
                    // MP coop/nearby wxml:22-24 refreshErrorText: results already on screen keep their cards under one inline line + 重试.
                    CYInlineError("cooperation.nearby.failed", retryTitle: "nearbyMerchant.retry") {
                        operation = Task { await model.search(purposeAccepted: purposeAccepted) }
                    }
                    .disabled(!purposeAccepted || !model.available || model.isBusy)
                    .accessibilityIdentifier("nearbyMerchant.refreshFailed")
                }
                if model.phase == .failed && model.rows.isEmpty {
                    // MP coop/nearby cy-error 附近商家加载失败 · sub · 重试: one state, the retry inside it.
                    CYEmptyState(systemImage: "wifi.exclamationmark", "cooperation.nearby.failed",
                                 detail: "cooperation.nearby.failed.detail", actionTitle: "nearbyMerchant.retry",
                                 actionIdentifier: "nearbyMerchant.retry", kind: .failure) {
                        operation = Task { await model.search(purposeAccepted: purposeAccepted) }
                    }
                    .disabled(!purposeAccepted || !model.available || model.isBusy)
                    .accessibilityIdentifier("cooperation.nearby.failed")
                }
                if model.phase == .locationFailed && model.rows.isEmpty {
                    // MP coop/nearby locate() fail → cy-error 附近商家加载失败 · 定位原因 · 重试 (one state, the retry inside it).
                    CYEmptyState(systemImage: "location.slash", "cooperation.nearby.failed",
                                 detail: "nearbyMerchant.locationFailed", actionTitle: "nearbyMerchant.retry",
                                 actionIdentifier: "nearbyMerchant.retry", kind: .failure) {
                        operation = Task { await model.search(purposeAccepted: purposeAccepted) }
                    }
                    .disabled(!purposeAccepted || !model.available || model.isBusy)
                    .accessibilityIdentifier("nearbyMerchant.locationFailed")
                }
                if model.phase == .locationFailed && !model.rows.isEmpty {
                    // MP hadSnapshot: results stay on screen under one inline location line + 重试.
                    CYInlineError("nearbyMerchant.locationFailed", retryTitle: "nearbyMerchant.retry") {
                        operation = Task { await model.search(purposeAccepted: purposeAccepted) }
                    }
                    .disabled(!purposeAccepted || !model.available || model.isBusy)
                    .accessibilityIdentifier("nearbyMerchant.retry")
                }
                if model.phase == .locationDenied {
                    // MP coop/nearby cy-empty kind=permission 当前无法查看附近商家 · sub · 去设置 (one state).
                    CYEmptyState(systemImage: "location.slash", "nearbyMerchant.locationDenied.title",
                                 detail: "nearbyMerchant.locationDenied.detail", actionTitle: "nearbyMerchant.openSettings",
                                 actionIdentifier: "nearbyMerchant.openSettings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    }
                    .accessibilityIdentifier("nearbyMerchant.locationDenied")
                }
                if model.phase == .permissionDenied {
                    CYEmptyState(systemImage: "lock", "nearbyMerchant.permissionDenied.title",
                                 detail: "nearbyMerchant.permissionDenied.detail")
                        .accessibilityIdentifier("nearbyMerchant.permissionDenied")
                }
                }
                if page.phase == .ready || page.phase == .empty {
                    if invitableFailed {
                        Text("merchantCoop.nearby.topic.failed").cyText(.meta).foregroundStyle(CYColor.warningText)
                            .accessibilityIdentifier("nearbyMerchant.topic.failed")
                    }
                    if page.phase == .empty {
                        // Image parity: MP cy-empty kind="empty" → MPAsset.EmptyState art via "tray".
                        // MC7-33-7: MP cy-empty 附近暂无商家 · cta 刷新附近商家 re-runs the same consented search.
                        CYEmptyState(systemImage: "tray", "cooperation.nearby.empty", actionTitle: "merchantCoop.nearby.refresh",
                                     actionIdentifier: "cooperation.nearby.refresh") {
                            operation = Task { await model.search(purposeAccepted: purposeAccepted) }
                        }
                        .disabled(!purposeAccepted || !model.available || model.isBusy)
                        .accessibilityIdentifier("cooperation.nearby.empty")
                    }
                    ForEach(model.rows) { row in
                        if model.publicHomeSelection(rowID: row.id) != nil {
                            VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                                Button {
                                    publicHomeSelection = model.publicHomeSelection(rowID: row.id)
                                } label: { card(row) }
                                    .buttonStyle(.cyPressable)
                                    .accessibilityIdentifier("nearbyMerchant.open.\(row.id)")
                                if let topicScope, let member = row.memberID,
                                   let match = invitable.first(where: { $0.memberID == member }), match.hasReplacement {
                                    NearbyMerchantReplacementLink(scope: topicScope, memberID: member, options: match.replacements) { option in
                                        replacementFocus = option
                                    }
                                }
                            }
                        } else {
                            VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                                Button {
                                    toastMessage = appLocalized("nearbyMerchant.unlisted.toast", locale: locale)
                                } label: {
                                    card(row)
                                }
                                .buttonStyle(.cyPressable)
                                Text("nearbyMerchant.unlisted").cyText(.meta).foregroundStyle(CYColor.textTertiary)
                                // Source: unregistered leads with a server-released phone offer "电话联系" (system dialer only).
                                // MP `.contact-action`: a small secondary button on the right under the card.
                                if let phone = row.callablePhone, let url = URL(string: "tel:" + phone.filter { $0.isNumber || $0 == "+" }) {
                                    Button {
                                        callOpened = nil
                                        openURL(url) { accepted in callOpened = accepted }
                                    } label: { Label("cooperation.nearby.call", systemImage: "phone") }
                                        .buttonStyle(.cy(.secondary, fullWidth: false)).accessibilityIdentifier("cooperation.nearby.call.\(row.id)")
                                        .frame(maxWidth: .infinity, alignment: .trailing)
                                }
                            }
                        }
                    }
                    if let topicScope {
                        let nearbyMembers = Set(model.rows.compactMap(\.memberID))
                        NearbyMerchantInvitableOnlyRows(scope: topicScope, rows: invitable.filter { !nearbyMembers.contains($0.memberID) },
                                                        publicMerchant: publicMerchant) { option in
                            replacementFocus = option
                        }
                    }
                }
            }
            .padding(.bottom, CYDS.Space.x3)
        }
        .cyPageBackground()
        .cyPageTitle(topicScope == nil ? "cooperation.nearby.title" : "merchantCoop.nearby.topic.title")
            .cyTransparentEdgeNav()
            .accessibilityIdentifier("nearbyMerchant.list")
            .modifier(NearbyMerchantInvitableLoader(scope: topicScope, ready: model.phase == .ready,
                                                    coordinates: model.searchCoordinates,
                                                    rows: $invitable, failed: $invitableFailed))
            .navigationDestination(item: $replacementFocus) { option in
                if let topicScope { NearbyMerchantReplacementDestination(scope: topicScope, option: option) }
            }
            .cySheet(item: $publicHomeSelection) { selection in
                NavigationStack {
                    Group {
                        if model.isCurrent(selection), purposeAccepted {
                            PublicMerchantHomeView(target: selection.target, context: publicMerchant)
                        } else { Text("merchant.publicHome.unavailable") }
                    }
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("action.close") {
                                guard publicHomeSelection?.id == selection.id else { return }
                                publicHomeSelection = nil
                            }
                                .accessibilityIdentifier("nearbyMerchant.closeHome")
                        }
                    }
                }
                .cyDomainSheet(detents: [.half, .full])
                .themeDomain(.merchant)
            }
            // A sheet leaves the browser mounted; exiting the browser always retires it.
            .onDisappear { cancel() }
            .onChange(of: purposeAccepted) { _, accepted in if !accepted { cancel() } }
            .onChange(of: scenePhase) { _, phase in if phase == .background { cancel() } }
            .onChange(of: model.available) { _, available in if !available { cancel() } }
        .cyToast(verbatimMessage: $toastMessage)
        .cyDomainScreen(.merchant)
        .onAppear(perform: applyStartingConsent)
    }
    private func applyStartingConsent() {
        if startsConsented { purposeAccepted = true }
    }
    private func cancel() {
        operation?.cancel(); operation = nil; publicHomeSelection = nil
        model.cancel(); purposeAccepted = false
    }
    /// MP `cy-merchant-card variant="venue"` (style/photo-card.wxss): a 343 × 214 photo card — cover (default cover when
    /// none), logo (citylink brand when none) and the venue tags on top; name, distance, hours and address on the
    /// progressive blur; suit types / 可承接 chapters and the chevron along the bottom.
    private func card(_ row: NearbyMerchantRow) -> some View {
        let chapter = row.memberID.flatMap { member in invitable.first(where: { $0.memberID == member })?.chapterText(chinese: LocaleDisplay.isChinese(locale)) }
        let distance = LocaleDisplay.isChinese(locale) ? NearbyMerchantPage.distanceText(row.distance) : row.distance.flatMap({ LocaleDisplay.distance(meters: $0, locale: locale) })
        return CYPhotoCard(aspectRatio: NearbyMP.cardAspect) {
            NearbyMPImage(urlString: row.cover) { MPAsset.BannerCover.defaultCover.resizable().scaledToFill() }
        } caption: {
            Text(verbatim: row.name).cyText(.sectionTitle, weight: .bold)
                .fixedSize(horizontal: false, vertical: true)
            if let distance { Text(verbatim: distance).cyText(.caption).monospacedDigit() }
            if let time = NearbyMP.nonEmpty(row.businessTime) {
                NearbyMPDetailLine(icon: MPAsset.FeatureIcon.clock, text: time)
            }
            if let address = NearbyMP.nonEmpty(row.address) {
                NearbyMPDetailLine(icon: MPAsset.FeatureIcon.pin, text: address)
            }
            HStack(spacing: NearbyMP.detailGap) {
                // MP `.mc__suit`: suit types joined with ' · ' (else the topic's 可承接 chapters).
                if let suit = NearbyMP.suitText(row.suitActivityTypes) {
                    Text(verbatim: suit).cyText(.caption).foregroundStyle(CYDS.Tone.onMedia2)
                } else if let chapter {
                    Text("merchantCoop.nearby.topic.chapters \(chapter)").cyText(.caption).foregroundStyle(CYDS.Tone.onMedia2)
                }
                Spacer(minLength: 0)
                MPAsset.FeatureIcon.chevron.resizable().scaledToFit()
                    .frame(width: NearbyMP.icon, height: NearbyMP.icon)
                    .accessibilityHidden(true)
            }
        }
        .overlay(alignment: .topLeading) {
            HStack(alignment: .center, spacing: NearbyMP.detailGap) {
                NearbyMPImage(urlString: row.logo) {
                    MPAsset.FeatureIcon.citylink.resizable().scaledToFit().padding(NearbyMP.brandInset)
                }
                .frame(width: NearbyMP.logo, height: NearbyMP.logo)
                .clipShape(RoundedRectangle(cornerRadius: NearbyMP.logoRadius, style: .continuous))
                .accessibilityHidden(true)
                Spacer(minLength: 0)
                NearbyMPVenueTags(chargeType: row.chargeType, capacity: row.capacity)
            }
            .padding(.horizontal, NearbyMP.cardPadX)
            .padding(.top, NearbyMP.cardPadY)
        }
    }
}

/// vf 12-11: mini-program `coop/nearby` + `style/photo-card.wxss` + `components/cy/merchant-card` metrics (rpx ÷ 2).
private enum NearbyMP {
    /// `.merchant-result` margin-bottom `--cy-space-3` (24rpx).
    static let resultGap: CGFloat = CYDS.Space.x3
    /// Pulls the topic-name subtitle up under the large title (MP `.pt__sub` margin-top 8rpx).
    static let subtitlePull: CGFloat = CYDS.Space.x1 - CYDS.Liquid.groupGap
    /// `.photo-card` 343 × 214 (Figma 105:8), padding 28rpx 24rpx.
    static let cardAspect: CGFloat = 343.0 / 214.0
    static let cardPadY: CGFloat = 14
    static let cardPadX: CGFloat = CYDS.Space.x3
    /// `.photo-card__logo` 56rpx, radius 14rpx; `.photo-card__brand` 48rpx inside it.
    static let logo: CGFloat = 28
    static let logoRadius: CGFloat = 7
    static let brandInset: CGFloat = 2
    /// `.photo-card__detail` gap 12rpx, `.photo-card__icon` 24rpx.
    static let detailGap: CGFloat = 6
    static let icon: CGFloat = 12
    /// `.mc__tag` padding 4rpx 14rpx, 2rpx border, `--cy-radius-md`.
    static let tagPadX: CGFloat = 7
    static let tagPadY: CGFloat = 2
    static let tagBorder: CGFloat = 1
    /// `.action-state` / `.inline-state`: min-height 88rpx, padding 0 20rpx, `--cy-radius-md`.
    static let stateMinHeight: CGFloat = 44
    static let statePadX: CGFloat = 10

    static func nonEmpty(_ text: String?) -> String? {
        guard let value = text?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else { return nil }
        return value
    }

    /// MP merchant-card `suitTypes`: split on , ; 、 ， ； / and joined with ' · '.
    static func suitText(_ raw: String?) -> String? {
        let separators: Set<Character> = [",", ";", "、", "，", "；", "/"]
        let parts = (raw ?? "").split(whereSeparator: { separators.contains($0) })
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}

/// A server image (https only) over its MP fallback artwork.
private struct NearbyMPImage<Fallback: View>: View {
    let urlString: String?
    @ViewBuilder let fallback: () -> Fallback
    private var url: URL? {
        guard let raw = NearbyMP.nonEmpty(urlString), let url = URL(string: raw), url.scheme == "https" else { return nil }
        return url
    }
    var body: some View {
        if let url {
            CYAsyncImage(url: url) { image in image.resizable().scaledToFill() } placeholder: { fallback() }
        } else {
            fallback()
        }
    }
}

/// MP `.photo-card__detail`: 12 pt icon + 11 pt caption on the photo.
private struct NearbyMPDetailLine: View {
    let icon: Image
    let text: String
    var body: some View {
        HStack(alignment: .center, spacing: NearbyMP.detailGap) {
            icon.resizable().scaledToFit()
                .frame(width: NearbyMP.icon, height: NearbyMP.icon)
                .accessibilityHidden(true)
            Text(verbatim: text).cyText(.caption)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// MP merchant-card venue `_tags`: 场地免费 / 场地收费 and 可承接 N 人, top right on the photo.
private struct NearbyMPVenueTags: View {
    let chargeType: Int?
    let capacity: Int?
    var body: some View {
        HStack(spacing: NearbyMP.detailGap) {
            if chargeType == 0 { tag(Text("vfo.coop.nearby.tag.free")) }
            if chargeType == 1 { tag(Text("vfo.coop.nearby.tag.paid")) }
            if let capacity, capacity > 0 { tag(Text("vfo.coop.nearby.tag.capacity \(capacity)")) }
        }
    }
    private func tag(_ text: Text) -> some View {
        let shape = RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous)
        return text
            .cyText(.caption)
            .foregroundStyle(CYDS.Tone.onMedia)
            .padding(.horizontal, NearbyMP.tagPadX)
            .padding(.vertical, NearbyMP.tagPadY)
            .background(CYDS.Tone.mediaScrim.opacity(0.47), in: shape)
            .overlay(shape.strokeBorder(CYDS.Tone.onMedia.opacity(0.3), lineWidth: NearbyMP.tagBorder))
    }
}

/// MP `.action-state` / `.inline-state`: a 44 pt card line (`--cy-bg-card`, `--cy-radius-md`, 10 pt sides).
private struct NearbyMPStateLine: ViewModifier {
    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity, minHeight: NearbyMP.stateMinHeight, alignment: .leading)
            .padding(.horizontal, NearbyMP.statePadX)
            .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous))
    }
}

/// A `--cy-bg-card` card (`--cy-radius-md`, `--cy-space-4` padding) for the app-only location consent step.
private struct NearbyMPCard: ViewModifier {
    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(CYDS.Space.x4)
            .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous))
    }
}
