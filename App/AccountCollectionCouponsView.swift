import SwiftUI

@MainActor struct AccountCollectionCouponsView: View {
    let reader: any AccountCollectionReading
    /// R7-MEM-9-1: a `coupon-qr?couponHistoryId=` link. Once the owner's list is read, an unused coupon with this
    /// history id opens its code; anything else stays on the list (the code page re-checks the owner anyway).
    var focusHistoryID: Int? = nil
    @State private var focusedCode: OwnedCouponCodeDestination?
    @State private var focusHandled = false
    @StateObject private var model = OwnedCouponReadScreenModel()
    @State private var viewPresentation = OwnedCouponReadViewPresentation()
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.couponCodeFactory) private var makeCode
    @State private var filter = AccountCollectionCouponFilter.all
    @State private var needsReturnRefresh = false
    /// The live wallet always posts `keyword: ''`. There is no search field on the page.
    private var key: AccountCollectionLoadKey { AccountCollectionLoadKey(reader: reader, query: "") }
    private var request: OwnedCouponReadRequest { .list(ownerScope: key.scope, keyword: nil) }
    private func activePermit(foreground: Bool) -> OwnedCouponReadLifetime? {
        viewPresentation.permit ?? viewPresentation.begin(model: model, request: request, foreground: foreground)
    }

    /// The linked coupon, once the accepted list holds it unused for this owner (read once per screen).
    private var focusMatch: OwnedCouponDetailSelection? {
        guard let focusHistoryID, !focusHandled, makeCode != nil, model.loadedRequest == request,
              let coupon = model.rows(for: request)?.first(where: { $0.id == focusHistoryID }),
              coupon.status == .unused else { return nil }
        return OwnedCouponDetailSelection(historyID: coupon.id, ownerScope: request.ownerScope)
    }

    var body: some View {
        let appearance = viewPresentation
        let offeredRequest = request
        return ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                if !reader.isAuthenticated {
                    AccountCollectionIssueView(issue: .login, couponWallet: true)
                        .frame(maxWidth: .infinity)
                        .padding(.top, CYDS.Space.x8)
                } else if !reader.isConfigured {
                    AccountCollectionIssueView(issue: .notConfigured)
                        .frame(maxWidth: .infinity)
                        .padding(.top, CYDS.Space.x8)
                } else {
                    filterPillsRow
                    if model.isLoading || model.loadedRequest != offeredRequest {
                        // scene-game-coupon-wallet: cy-skeleton type="card" count="3".
                        VStack(spacing: CYDS.Space.x3) {
                            CYSkeleton(variant: .card, label: "accountCollection.loading")
                            CYSkeleton(variant: .card, label: "accountCollection.loading")
                            CYSkeleton(variant: .card, label: "accountCollection.loading")
                        }
                        .accessibilityIdentifier("accountCollection.coupons.loading")
                    } else if let issue = model.issue(for: offeredRequest) {
                        AccountCollectionIssueView(issue: issue, retry: {
                            let permit = activePermit(foreground: scenePhase == .active)
                            model.schedule(request: offeredRequest, reader: reader, presentation: permit)
                        }, couponWallet: true)
                        .frame(maxWidth: .infinity)
                        .padding(.top, CYDS.Space.x6)
                    } else if let coupons = model.rows(for: offeredRequest) {
                        let rows = coupons.filter { filter.includes($0) }
                        if rows.isEmpty {
                            emptyStateView(isUnfiltered: filter == .all)
                        } else {
                            let selections = model.selections(for: offeredRequest, filter: filter)
                            LazyVStack(spacing: CYDS.Space.x3) {
                                ForEach(Array(rows.enumerated()), id: \.offset) { index, coupon in
                                    couponCardLink(coupon: coupon, selection: selections[index])
                                }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.top, CYDS.Space.x2)
            .padding(.bottom, CYDS.Space.x6)
        }
        .scrollContentBackground(.hidden)
        .background(CYDS.Tone.bg.ignoresSafeArea())
        .cyDomainScreen(.player)
        .cyPageTitle("accountCollection.coupons.title")
        .cyHideTabBar()
        .onAppear {
            guard let permit = appearance.begin(model: model, request: offeredRequest, foreground: scenePhase == .active) else { return }
            if needsReturnRefresh {
                model.schedule(request: offeredRequest, reader: reader, presentation: permit)
            } else {
                model.scheduleListIfNeeded(request: offeredRequest, reader: reader, presentation: permit)
            }
            if scenePhase == .active { needsReturnRefresh = false }
        }
        .onChange(of: key) { _, _ in
            guard let permit = appearance.replace(model: model, request: offeredRequest, foreground: scenePhase == .active) else { return }
            model.schedule(request: offeredRequest, reader: reader, presentation: permit)
        }
        .refreshable {
            let permit = activePermit(foreground: scenePhase == .active)
            await model.refresh(request: offeredRequest, reader: reader, presentation: permit)
        }
        .onChange(of: scenePhase) { _, phase in
            // A hidden list must still reread after the app left the foreground.
            if phase != .active { needsReturnRefresh = true }
            let permit = activePermit(foreground: phase == .active)
            model.setForeground(phase == .active, request: offeredRequest, reader: reader, presentation: permit)
            if phase == .active, let permit, permit.isActive,
               model.presentation === permit { needsReturnRefresh = false }
        }
        .onChange(of: focusMatch, initial: true) { _, match in
            guard let match else { return }
            focusHandled = true
            focusedCode = OwnedCouponCodeDestination(selection: match)
        }
        .navigationDestination(isPresented: Binding(get: { focusedCode != nil }, set: { if !$0 { focusedCode = nil } })) {
            if let destination = focusedCode, let makeCode {
                OwnedCouponCodeDestinationView(destination: destination, reader: reader, factory: makeCode).id(destination.id)
            }
        }
        .onDisappear {
            appearance.end(model: model)
            if viewPresentation === appearance { viewPresentation = OwnedCouponReadViewPresentation() }
        }
    }

    private var filterPillsRow: some View {
        HStack(spacing: CYDS.Space.x1) {
            ForEach(AccountCollectionCouponFilter.allCases) { option in
                let isSelected = filter == option
                Button {
                    filter = option
                } label: {
                    Text(LocalizedStringKey("accountCollection.coupons.filter." + option.rawValue))
                        .cyText(.label)
                        .foregroundStyle(isSelected ? CYDS.Tone.onAccent : CYDS.Tone.text2)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: CYDS.Size.chip + CYDS.Space.x1)
                        .padding(.horizontal, CYDS.Space.x2)
                        .background {
                            if isSelected {
                                Capsule().fill(CYDS.Tone.accent)
                            }
                        }
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("accountCollection.coupons.filter." + option.rawValue)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("accountCollection.coupons.filter")
    }

    @ViewBuilder
    private func emptyStateView(isUnfiltered: Bool) -> some View {
        // cy-empty title only: 这里还没有优惠券 / 当前筛选暂无优惠券. No subtitle.
        VStack(spacing: CYDS.Space.x2) {
            Text(isUnfiltered ? "accountCollection.coupons.empty" : "accountCollection.coupons.filteredEmpty")
                .cyText(.sectionTitle)
                .foregroundStyle(CYDS.Tone.text)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, CYDS.Space.x4)
        .padding(.vertical, CYDS.Space.x8 * 2)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(isUnfiltered ? "accountCollection.coupons.empty" : "accountCollection.coupons.filteredEmpty")
    }

    @ViewBuilder
    private func couponCardLink(coupon: AccountCollectionCoupon, selection: OwnedCouponDetailSelection) -> some View {
        Group {
            // MKT-8-1: as in the MP (coupon-wallet/index.js:165-170) an unused coupon opens its code in one tap.
            if coupon.status == .unused, let makeCode {
                let destination = OwnedCouponCodeDestination(selection: selection)
                NavigationLink {
                    OwnedCouponCodeDestinationView(destination: destination, reader: reader, factory: makeCode).id(destination.id)
                } label: {
                    AccountCollectionCouponRow(coupon: coupon, showsCodeFooter: true, walletList: true)
                }
            } else {
                NavigationLink {
                    AccountCollectionCouponDetailView(selection: selection, reader: reader).id(selection.id)
                } label: {
                    AccountCollectionCouponRow(coupon: coupon, walletList: true)
                }
            }
        }
        .buttonStyle(.plain)
        .padding(CYDS.Space.x4)
        .background(
            RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                .fill(CYDS.Tone.card)
        )
        .overlay(
            RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                // `_isUsable` is unused and already started. A future coupon keeps the plain card border.
                .strokeBorder(coupon.status == .unused && coupon.futureStartDay(relativeTo: Date()) == nil ? CYDS.Tone.hairline : Color.clear, lineWidth: CYDS.Size.hairline * 2)
        )
        .overlay(alignment: Alignment(horizontal: .trailing, vertical: .couponShopLine)) {
            AccountCollectionCouponNavigateButton(coupon: coupon)
                .padding(.trailing, CYDS.Space.x4)
        }
        .accessibilityIdentifier("accountCollection.coupon.\(coupon.id)")
    }
}

struct AccountCollectionCouponRow: View {
    let coupon: AccountCollectionCoupon
    /// MKT-8-1: list rows that open the code directly say so (出示核销码 / 查看可用时间).
    var showsCodeFooter = false
    /// The wallet card (scene-game-coupon-wallet). The detail reuses this row and keeps its own date block.
    var walletList = false
    @Environment(\.locale) private var locale
    @Environment(\.openURL) private var openURL
    @Environment(\.dynamicTypeSize) private var typeSize
    /// a11y-dt r3: at accessibility sizes the badge goes under the name instead of squeezing it to a few letters a line.
    private var head: AnyLayout {
        typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYDS.Space.x1))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: CYDS.Space.x2))
    }
    private var statusKind: CYStatusKind {
        switch coupon.status {
        case .unused: return .approved
        case .used: return .completed
        case .expired, .unknown: return .neutral
        case .invalid: return .canceled
        }
    }
    private var statusTitle: String {
        appLocalized(String.LocalizationValue(stringLiteral: "accountCollection.coupon.status." + coupon.status.rawValue), locale: locale)
    }
    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            // mp-mine r3: MP coupon card head — name, then the status badge at the end of the same line.
            head {
                AccountCollectionTitle(value: coupon.name, fallback: "accountCollection.coupon.untitled")
                    .cyText(.cardTitle)
                    .foregroundStyle(CYDS.Tone.text)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if walletList {
                    WalletCouponStatusBadge(status: coupon.status, title: statusTitle)
                } else {
                    CYSemanticStatusBadge(statusKind, title: statusTitle)
                }
            }
            if let description = coupon.displayDescription, !description.isEmpty {
                Text(verbatim: description)
                    .cyText(.bodyCompact)
                    .foregroundStyle(CYDS.Tone.text2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            // mp-mine r3: MP wallet-card order — head, description, shop address (导航 on the same line), then the date foot.
            if coupon.shopAddress != nil {
                AccountCollectionCouponShopLine(coupon: coupon, plain: walletList, open: walletList ? { openShop() } : nil)
                    .padding(.trailing, walletList && coupon.hasShopNavigation ? 96 : 0)
                    .frame(minHeight: walletList && coupon.hasShopNavigation ? CYDS.Size.touch : 0)
                    .alignmentGuide(.couponShopLine) { d in d[VerticalAlignment.center] }
            }
            if walletList {
                walletFoot
            } else if let day = coupon.futureStartDay(relativeTo: Date()) {
                Text("accountCollection.coupon.startsLater")
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.warning)
                    .accessibilityIdentifier("accountCollection.coupon.futureStart")
                // Mini-program date line: {day} 起可用.
                QuestifyMetadataLine(label: "accountCollection.coupon.validFrom", value: appLocalized("couponWallet.validFrom \(day)", locale: locale),
                                     systemImage: "calendar.badge.clock")
            }
            if !walletList {
                // MP: an invalid coupon replaces the date line with 该券已被平台手动失效.
                if coupon.status == .invalid {
                    Text("accountCollection.coupon.invalidHint")
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                }
                // Otherwise an unknown end date is an em dash, as in the mini-program.
                if coupon.status != .invalid {
                    HStack(alignment: .center, spacing: CYDS.Space.x2) {
                        // MP `有效期至 {day}`; an unknown end date stays the bare em dash.
                        QuestifyMetadataLine(label: "accountCollection.coupon.validUntil",
                                             value: AccountCollectionCoupon.calendarDay(coupon.endTime).map { appLocalized("couponWallet.validUntil \($0)", locale: locale) } ?? "—",
                                             systemImage: "calendar")
                        if showsCodeFooter {
                            Spacer(minLength: 0)
                            codeFooter
                        }
                    }
                } else if showsCodeFooter {
                    codeFooter
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// scene-game-coupon-wallet `_dateText`: invalid replaces the line; a future start is
    /// `{day} 起可用 · 有效期至 {day}`; a missing end date is an em dash, never 0.
    private var walletDateLine: String {
        if coupon.status == .invalid {
            return appLocalized("accountCollection.coupon.invalidHint", locale: locale)
        }
        let end = AccountCollectionCoupon.calendarDay(coupon.endTime)
            .map { appLocalized("couponWallet.validUntil \($0)", locale: locale) } ?? "—"
        if let day = coupon.futureStartDay(relativeTo: Date()) {
            return appLocalized("couponWallet.validFrom \(day)", locale: locale) + " · " + end
        }
        return end
    }

    private var walletFoot: some View {
        HStack(alignment: .center, spacing: CYDS.Space.x2) {
            Text(verbatim: walletDateLine)
                .cyText(.caption)
                .foregroundStyle(CYDS.Tone.text2)
                .fixedSize(horizontal: false, vertical: true)
            if showsCodeFooter {
                Spacer(minLength: 0)
                HStack(spacing: CYDS.Space.x1) {
                    Text(coupon.futureStartDay(relativeTo: Date()) != nil ? "accountCollection.coupon.viewAvailability" : "couponCode.show")
                        .cyText(.label)
                        .fontWeight(.semibold)
                        .foregroundStyle(CYDS.Tone.text)
                    Image(systemName: "chevron.right")
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text)
                        .accessibilityHidden(true)
                }
                .accessibilityIdentifier("accountCollection.coupon.codeFooter")
            }
        }
    }

    private var codeFooter: some View {
        HStack(spacing: CYDS.Space.x1) {
            Label(coupon.futureStartDay(relativeTo: Date()) != nil ? "accountCollection.coupon.viewAvailability" : "couponCode.show",
                  systemImage: coupon.futureStartDay(relativeTo: Date()) != nil ? "calendar" : "qrcode")
                .cyText(.label)
                .foregroundStyle(CYDS.Tone.text)
            Image(systemName: "chevron.right")
                .cyText(.caption)
                .foregroundStyle(CYDS.Tone.text2)
                .accessibilityHidden(true)
        }
        .accessibilityIdentifier("accountCollection.coupon.codeFooter")
    }

    /// Address opens Maps. Coordinates pin the place; an address alone is a search, as in open-address.
    private func openShop() {
        guard let address = coupon.shopAddress else { return }
        if let destination = AccountCollectionCouponNavigateButton.destination(for: coupon) {
            Task { _ = await NativePlatformMapOpener().open(destination) }
            return
        }
        MyProjectAddressLink.open(address: address, name: coupon.shopName, openURL: openURL)
    }
}

/// mp-mine r3: the list's 导航 capsule sits on the shop line, as in the MP wallet card.
/// The row sets the guide to the shop line's centre; any view without it uses its own centre.
extension VerticalAlignment {
    private enum CouponShopLine: AlignmentID {
        static func defaultValue(in context: ViewDimensions) -> CGFloat { context[VerticalAlignment.center] }
    }
    static let couponShopLine = VerticalAlignment(CouponShopLine.self)
}

/// Public shop on a received coupon. Unknown name or address is left out, never an empty place.
struct AccountCollectionCouponShopLine: View {
    let coupon: AccountCollectionCoupon
    /// Wallet card: the address text only. The detail keeps the storefront mark.
    var plain = false
    var open: (() -> Void)? = nil
    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            if !plain {
                Image(systemName: "storefront").foregroundStyle(CYDS.Tone.text3).accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 2) {
                // MP wallet-card__shop draws the address only; the shop name is in the 导航 label.
                if let address = coupon.shopAddress {
                    addressText(address)
                }
            }
        }
        .accessibilityElement(children: plain ? .contain : .combine)
        .accessibilityIdentifier("accountCollection.coupon.shop")
    }
    @ViewBuilder private func addressText(_ address: String) -> some View {
        let text = Text(verbatim: address).cyText(plain ? .caption : .bodyCompact).foregroundStyle(CYDS.Tone.text2)
            .fixedSize(horizontal: false, vertical: true)
        if let open {
            Button(action: open) { text }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("accountCollection.coupon.openInMaps") + Text(verbatim: " ") + Text(verbatim: coupon.shopName ?? address))
        } else {
            text
        }
    }
}

/// cy-badge status pill. Unused is info + an info mark, invalid is danger + a warning mark,
/// and used / expired / unknown are a neutral word with no icon (the badge forbids a status dot).
private struct WalletCouponStatusBadge: View {
    let status: AccountCollectionCouponStatus
    let title: String
    @Environment(\.cyPalette) private var palette
    var body: some View {
        let tone: CYStatusTone = switch status {
        case .unused: .info
        case .invalid: .danger
        default: .neutral
        }
        let colors = CYStatusChip.tokens(for: tone, in: palette)
        HStack(spacing: CYDS.Space.x1) {
            if let symbol {
                Image(systemName: symbol).imageScale(.small).accessibilityHidden(true)
            }
            Text(verbatim: title).cyText(.label)
        }
        .foregroundStyle(colors.foreground)
        .padding(.horizontal, CYDS.Space.x2)
        .padding(.vertical, CYDS.Space.x1)
        .background(Capsule().fill(colors.background))
    }
    private var symbol: String? {
        switch status {
        case .unused: return "info.circle"
        case .invalid: return "exclamationmark.triangle"
        default: return nil
        }
    }
}

/// MKT-8-4: MP coupon cards open Maps from the shop line (coupon-wallet/index.wxml:12-15).
/// A separate borderless 44 pt button so the row's own push stays intact. Hidden without both coordinates.
struct AccountCollectionCouponNavigateButton: View {
    let coupon: AccountCollectionCoupon
    @Environment(\.dynamicTypeSize) private var typeSize
    static func destination(for coupon: AccountCollectionCoupon) -> PlatformMapDestination? {
        guard coupon.hasShopNavigation else { return nil }
        let value = PlatformMapDestination(name: coupon.shopName ?? coupon.shopAddress ?? "", address: coupon.shopAddress,
                                           latitude: coupon.shopLatitude, longitude: coupon.shopLongitude)
        return value.hasCoordinates ? value : nil
    }
    private var destination: PlatformMapDestination? { Self.destination(for: coupon) }
    var body: some View {
        if let destination {
            Button {
                Task { _ = await NativePlatformMapOpener().open(destination) }
            } label: {
                navigateLabel
            }
            .buttonStyle(.plain)
            .foregroundStyle(CYDS.Tone.text)
            .padding(.horizontal, CYDS.Space.x3)
            .frame(minHeight: CYDS.Size.touch)
            .background(Capsule().fill(CYDS.Tone.raised))
            .accessibilityHint(Text("accountCollection.coupon.openInMaps"))
            .accessibilityIdentifier("accountCollection.coupon.list.navigate")
        }
    }
    /// G6-a11y: at accessibility sizes the capsule keeps to its icon so it fits the row's reserved trailing space
    /// instead of covering the shop address; VoiceOver still reads the full label.
    /// The live control is a pin + 导航.
    @ViewBuilder private var navigateLabel: some View {
        if typeSize.isAccessibilitySize {
            Label("accountCollection.coupon.navigate", systemImage: "mappin").labelStyle(.iconOnly)
        } else {
            Label("accountCollection.coupon.navigate", systemImage: "mappin")
                .cyText(.caption)
                .fontWeight(.semibold)
                .foregroundStyle(CYDS.Tone.text)
        }
    }
}
