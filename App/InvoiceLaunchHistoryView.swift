import SwiftUI

/// Mount only from a reviewed normal account entry, retaining the same model across child pages.
@MainActor struct InvoiceLaunchHistoryView: View {
    @ObservedObject var model: InvoiceLaunchPresentation
    /// Source 微信登录 on the signed-out state. Nil hides the button.
    var onSignIn: (() -> Void)? = nil
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var scenePhase
    @QuestifyReduceMotion private var reduceMotion
    @State private var filter = "all"
    @State private var withdraw = InvoiceLaunchWithdrawFlow()
    @State private var toast: String?
    @ScaledMetric(relativeTo: .caption) private var metaIconSize: CGFloat = 12
    @State private var openTitles = false
    @State private var openApply = false
    private var rows: [InvoiceLaunchApplication] {
        InvoiceLaunchHistoryRules.rows(model.overview?.applications ?? [], filter: filter)
    }
    var body: some View {
        ScrollView {
            // MP invoice/index.wxss:7-8 .order-tabs-wrap / .inv-recovery: 24rpx (space-3) under the tabs and the banners.
            VStack(spacing: CYDS.Space.x3) {
                // mp-mine r3: MP invoice/index draws the chip tabs first, then the state / recovery banners
                // (「上次的开票申请结果未确认」). Before the first load there are no tabs, so the state section still leads.
                if let overview = model.overview, !overview.applications.isEmpty {
                    // Source cy-tabs variant="chip": 全部 / 处理中 / 已开具 / 已驳回 / 已撤回 (FIN-11-8), one pill each.
                    filterChips
                        .sensoryFeedback(.selection, trigger: filter)
                        .accessibilityIdentifier("invoice.history.filter")
                }
                InvoiceLaunchStateSection(model: model, onSignIn: onSignIn, loadFailedKey: "historyLoadFailed", skeletonCount: 3)
                    .padding(.horizontal, CYDS.Space.pageX)
                if let overview = model.overview {
                    if rows.isEmpty {
                        CYEmptyState(systemImage: "tray",
                                     LocalizedStringKey(InvoiceLaunchHistoryRules.emptyKey(total: overview.applications.count, filter: filter)),
                                     tableName: "InvoiceLaunchUI")
                        .padding(.top, CYDS.Space.x6)
                        .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                    } else {
                        // MP .orderbox_li margin-bottom 48rpx (space-5) between cards.
                        LazyVStack(spacing: CYDS.Space.x6) {
                            ForEach(rows, id: \.id) { row in
                                VStack(alignment: .leading, spacing: 0) {
                                    NavigationLink {
                                        InvoiceLaunchDetailView(model: model, applicationID: row.id, onSignIn: onSignIn)
                                    } label: {
                                        historyRow(row)
                                            .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityIdentifier("invoice.history.row.\(row.id)")
                                    // Source orderbox_li_bot: 开票金额：¥… then 撤回申请 (outline) and 查看详情 (solid).
                                    historyFooter(row)
                                }
                                // MP invoice/index.wxss:10 .orderbox_li: padding 24rpx, radius 32rpx, --cy-bg-card
                                // (= --cy-color-bg-surface, rgb 10, 10, 11) and a 2rpx --cy-border-card outline, no shadow.
                                .padding(CYDS.Space.x3)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(MemberVF.rgba(10, 10, 11), in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
                                .overlay {
                                    RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                                        .strokeBorder(CYDS.Tone.hairline, lineWidth: MemberVF.rpx(2))
                                }
                            }
                        }
                        .padding(.horizontal, CYDS.Space.pageX)
                        .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                    }
                }
            }
            .padding(.top, CYDS.Space.x3)
            .padding(.bottom, CYDS.Space.x8)
        }
        // MP order-page: the flat --cy-color-bg-page, no ambient glow.
        .background(CYDS.Tone.bg.ignoresSafeArea())
        .cyMotion(.smooth, value: filter)
        .cyMotion(.smooth, value: rows.map(\.id))
        // Source cy-footer-bar 管理抬头 + 申请开票 stays visible above the list (FIN-11-9): a solid page-colour bar,
        // 24rpx / page-x padding, secondary slot flex 1 and primary slot flex 2 with a 24rpx gap.
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if model.overview != nil {
                InvoiceVFFooterSplit(spacing: CYDS.Space.x3) {
                    Button { openTitles = true } label: { Text("manageTitlesShort", tableName: "InvoiceLaunchUI").frame(maxWidth: .infinity) }
                        .buttonStyle(.cy(.secondary))
                        .accessibilityIdentifier("invoice.titles.entry")
                    if model.allows(.apply) {
                        Button { openApply = true } label: { Text("apply", tableName: "InvoiceLaunchUI").frame(maxWidth: .infinity) }
                            .buttonStyle(.cy(.primary))
                            .accessibilityIdentifier("invoice.apply.entry")
                    }
                }
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.vertical, CYDS.Space.x3)
                .background(CYDS.Tone.bg.ignoresSafeArea(edges: .bottom))
            }
        }
        .navigationDestination(isPresented: $openTitles) { InvoiceLaunchTitlesView(model: model, onSignIn: onSignIn) }
        .navigationDestination(isPresented: $openApply) { InvoiceLaunchApplyView(model: model, onSignIn: onSignIn) }
        .cyPageTitle(verbatim: invoiceString("history"))
        .task { await model.refresh() }.refreshable { await model.refresh() }
        .memberConfirmAlert(isPresented: Binding(
            get: { withdraw.confirming != nil }, set: { if !$0 { withdraw.cancelAsk() } })) {
            MemberInvoiceWithdrawConfirmSheet(confirmIdentifier: "invoice.history.withdraw.confirm") {
                // A successful withdraw only refreshes the list. The live page has no success banner.
                if let id = withdraw.confirm() {
                    Task { let ok = await model.cancel(id); withdraw.finish(id: id, success: ok) }
                }
            }
        }
        // A refused or unconfirmed withdraw keeps the list and says so (source toast 撤回未完成 / 撤回结果未确认，请刷新查看, FIN-11-2).
        .onChange(of: model.writeNotice) { _, notice in
            guard let notice, notice.action == .cancel else { return }
            toast = invoiceString(notice.kind == .unknown ? "toast.cancelUnknown" : "write.cancel.failed")
        }
        .cyToast(verbatimMessage: $toast, tone: .warning)
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { model.invalidate() }
            else { Task { await model.refresh() } }
        }
        .cyPushedChrome(domain: .player)
        .cyPlainPlayer()
        .cyDomainScreen(.player)
    }
    private func canWithdraw(_ row: InvoiceLaunchApplication) -> Bool {
        InvoiceLaunchHistoryRules.canWithdraw(row.status) && model.allows(.cancel)
    }

    /// MP components/cy/tabs `.cy-tabs--chip`: one pill per filter, 14rpx / 28rpx padding, 16rpx apart, 24rpx text;
    /// idle --cy-color-bg-elevated + primary text (regular), on = action-primary fill (medium). Hit area 88rpx.
    private var filterChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: CYDS.Space.x2) {
                ForEach(InvoiceLaunchHistoryRules.filterKeys, id: \.self) { key in
                    let isOn = key == filter
                    Button { filter = key } label: {
                        Text(verbatim: invoiceString(key))
                            .cyText(.label, weight: isOn ? .medium : .regular)
                            .foregroundStyle(isOn ? CYDS.Tone.onAccent : CYDS.Tone.text)
                            // MP tabs/index.wxss:181 padding 14rpx var(--cy-space-3-5)
                            .padding(.vertical, MemberVF.rpx(14))
                            .padding(.horizontal, MemberVF.rpx(28))
                            .background(isOn ? CYDS.Tone.accent : CYDS.Tone.card, in: Capsule())
                            .frame(minHeight: CYDS.Size.touch)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isOn ? .isSelected : [])
                }
            }
            .padding(.horizontal, CYDS.Space.pageX)
        }
    }

    /// Source card body: 发票申请 + status pill, 单位/个人 tag + masked tax, title, 申请于, issuer · N 笔订单.
    private func historyRow(_ row: InvoiceLaunchApplication) -> some View {
        let status = invoiceString(row.status.playerState == .issuing ? "detailTag.issuing" : row.status.labelKey)
        return VStack(alignment: .leading, spacing: 0) {
            // invoice/index orderbox_li_top: 发票申请 leading, player status trailing. No symbol.
            // MP index.wxss:11 80rpx row + 10rpx top padding, 24rpx label, 2rpx --cy-border-card rule, 24rpx below.
            HStack(alignment: .center) {
                invoiceText("historyCardKind")
                    .cyText(.label)
                    .foregroundStyle(CYDS.Tone.text3)
                Spacer(minLength: CYDS.Space.x2)
                // pp9: the status word is the status chip (v3 §4), same words as MP `.moh-state`, on its
                // 48rpx --cy-bg-page pill (index.wxss:14: radius 24rpx, 0 16rpx padding, bold).
                CYStatusChip(verbatim: status, tone: row.status.chipTone, isSelected: true)
                    .padding(.horizontal, CYDS.Space.x2)
                    .frame(minHeight: MemberVF.rpx(48))
                    .background(CYDS.Tone.bg, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
            }
            .frame(minHeight: MemberVF.rpx(80))
            .padding(.top, MemberVF.rpx(10))
            Rectangle()
                .fill(CYDS.Tone.hairline)
                .frame(height: MemberVF.rpx(2))
                .padding(.bottom, CYDS.Space.x3)
            // MP order-mode-line comes before the title name and only when the title has a type.
            if !row.titleType.isEmpty {
                // MP index.wxss:17-20 gap 10rpx; tag 34rpx pill, 0 12rpx, --cy-bg-subtle, 22rpx weight 800.
                HStack(alignment: .center, spacing: MemberVF.rpx(10)) {
                    let personal = row.titleType == "PERSONAL"
                    Text(verbatim: invoiceString(row.titleType == "COMPANY" ? "COMPANY" : "PERSONAL"))
                        .cyText(.caption, weight: .heavy)
                        .foregroundStyle(personal ? CYColor.successText : CYColor.infoText)
                        .padding(.horizontal, MemberVF.rpx(12))
                        .frame(minHeight: MemberVF.rpx(34))
                        .background(MemberVF.rgba(255, 255, 255, 0.04), in: Capsule())
                    Text(verbatim: row.taxNoMasked.flatMap { $0.isEmpty ? nil : $0 } ?? invoiceString("personalTitle"))
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text3)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            // MP index.wxss:23 36rpx bold title, 12rpx above.
            Text(verbatim: row.titleName)
                .cyText(.sectionTitle, weight: .bold)
                .foregroundStyle(CYDS.Tone.text)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, MemberVF.rpx(12))
            // MP `moh-ico`: d_orderIcon (申请于) and d_orderIcon2 (issuer · N 笔订单). Hide 申请于 when timeText is empty.
            // MP index.wxss:21-25 24rpx --cy-text-body lines, 16rpx / 12rpx above, 24rpx icon 6rpx before the text.
            let applied = invoiceLaunchLiveTime(row.createTime, locale: locale)
            if !applied.isEmpty {
                HStack(alignment: .firstTextBaseline, spacing: MemberVF.rpx(6)) {
                    metaIcon(MPAsset.FeatureIcon.dOrderIcon)
                    Text(verbatim: invoiceString("appliedAt") + " " + applied)
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.top, CYDS.Space.x2)
            }
            HStack(alignment: .firstTextBaseline, spacing: MemberVF.rpx(6)) {
                metaIcon(MPAsset.FeatureIcon.dOrderIcon2)
                Text(verbatim: issuerLine(row))
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, MemberVF.rpx(12))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // MP index.wxss:15 .orderbox_li_con margin-bottom 32rpx.
        .padding(.bottom, CYDS.Space.x4)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(verbatim: [invoiceString("historyCardKind"), status, row.titleName]
            .filter { !$0.isEmpty }
            .joined(separator: appLocalized("i18nR3.clauseSeparator", locale: locale))))
    }

    /// Source orderbox_li_bot: 开票金额：amount, then 撤回申请 and 查看详情.
    /// MP index.wxss:26-36: 2rpx top rule, 24rpx vertical padding; 56rpx-tall visual buttons in an 88rpx hit box,
    /// 28rpx medium text, 16rpx apart. 撤回申请 is outlined (2rpx --cy-border-line); 查看详情 is filled.
    private func historyFooter(_ row: InvoiceLaunchApplication) -> some View {
        let buttons = HStack(spacing: CYDS.Space.x2) {
            if canWithdraw(row) {
                Button { withdraw.ask(row.id) } label: {
                    invoiceText("withdraw")
                        .cyText(.bodyCompact, weight: .medium)
                        .foregroundStyle(CYDS.Tone.text2)
                        .padding(.horizontal, CYDS.Space.x3)
                        .frame(minWidth: MemberVF.rpx(148), minHeight: MemberVF.rpx(56))
                        .overlay { Capsule().strokeBorder(MemberVF.rgba(255, 255, 255, 0.16), lineWidth: MemberVF.rpx(2)) }
                        .frame(minHeight: CYDS.Size.touch)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("invoice.history.withdrawButton.\(row.id)")
            }
            NavigationLink {
                InvoiceLaunchDetailView(model: model, applicationID: row.id, onSignIn: onSignIn)
            } label: {
                // One white primary per screen (申请开票 below); the row action is the filled raised pill.
                Text("profile.orders.viewDetails")
                    .cyText(.bodyCompact, weight: .medium)
                    .foregroundStyle(CYDS.Tone.text)
                    .padding(.horizontal, CYDS.Space.x3)
                    .frame(minWidth: MemberVF.rpx(160), minHeight: MemberVF.rpx(56))
                    .background(CYDS.Tone.raised, in: Capsule())
                    .frame(minHeight: CYDS.Size.touch)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("invoice.history.detail.\(row.id)")
        }
        return VStack(spacing: 0) {
            Rectangle()
                .fill(CYDS.Tone.hairline)
                .frame(height: MemberVF.rpx(2))
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: CYDS.Space.x2) {
                    historyAmount(row)
                    Spacer(minLength: CYDS.Space.x2)
                    buttons
                }
                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                    historyAmount(row)
                    buttons
                }
            }
            // 24rpx padding less the 88rpx hit box's slack around the 56rpx visual buttons.
            .padding(.vertical, max(0, CYDS.Space.x3 - (CYDS.Size.touch - MemberVF.rpx(56)) / 2))
        }
    }

    /// MP index.wxss:27-28: 开票金额： in 24rpx --cy-text-body, the amount 40rpx bold --cy-price.
    private func historyAmount(_ row: InvoiceLaunchApplication) -> some View {
        // The full-width colon already spaces the Chinese label; other languages keep a narrow gap.
        HStack(alignment: .firstTextBaseline, spacing: LocaleDisplay.isChinese(locale) ? 0 : CYDS.Space.x1) {
            Text("invoiceLaunch.history.amountLabel")
                .cyText(.meta)
                .foregroundStyle(CYDS.Tone.text2)
            Text(verbatim: invoiceLaunchLiveAmount(row.totalAmount, locale: locale))
                .cyText(.numericTitle, weight: .bold)
                .foregroundStyle(CYDS.Tone.text)
        }
        .accessibilityElement(children: .combine)
    }

    private func metaIcon(_ image: Image) -> some View {
        image.resizable().scaledToFit()
            .frame(width: metaIconSize, height: metaIconSize)
            .accessibilityHidden(true)
    }
    /// Source `{issuerName · }orderCount 笔订单`. The list uses the application issuer, not an order line.
    private func issuerLine(_ row: InvoiceLaunchApplication) -> String {
        let issuer = row.issuerName?.trimmingCharacters(in: .whitespacesAndNewlines)
        let count = String(format: invoiceString("orderCountFormat"), locale: locale, row.orderCount)
        if let issuer, !issuer.isEmpty { return issuer + " · " + count }
        return count
    }
}

/// MP components/cy/footer-bar `.cy-footer-bar__actions`: the secondary slot takes one share and the primary slot two,
/// `spacing` apart (24rpx). A lone action takes the whole row.
struct InvoiceVFFooterSplit: Layout {
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.replacingUnspecifiedDimensions().width
        let widths = slotWidths(width, count: subviews.count)
        var height: CGFloat = 0
        for (index, subview) in subviews.enumerated() where index < widths.count {
            height = max(height, subview.sizeThatFits(ProposedViewSize(width: widths[index], height: nil)).height)
        }
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let widths = slotWidths(bounds.width, count: subviews.count)
        var x = bounds.minX
        for (index, subview) in subviews.enumerated() where index < widths.count {
            subview.place(at: CGPoint(x: x, y: bounds.midY), anchor: .leading,
                          proposal: ProposedViewSize(width: widths[index], height: bounds.height))
            x += widths[index] + spacing
        }
    }

    private func slotWidths(_ total: CGFloat, count: Int) -> [CGFloat] {
        guard count > 1 else { return [total] }
        let share = max(0, total - spacing) / 3
        return [share, share * 2]
    }
}

/// Live `utils/wxs/money.wxs` `amount` (chengyin de13d8e3): a missing or non-finite amount is ¥0.
/// Whole yuan drops the fraction, a zero tenths digit drops the second place, otherwise two places.
/// Chinese paints that string; other languages keep `LocaleDisplay.money` (two decimals).
func invoiceLaunchLiveAmount(_ value: Decimal?, locale: Locale) -> String {
    let symbol = LocaleDisplay.currencySymbol(locale: locale)
    guard let value, !value.isNaN else {
        return LocaleDisplay.isChinese(locale) ? symbol + "0" : LocaleDisplay.money(0, locale: locale)
    }
    if !LocaleDisplay.isChinese(locale) { return LocaleDisplay.money(value, locale: locale) }
    var rounded = Decimal()
    var source = value
    NSDecimalRound(&rounded, &source, 2, .plain)
    let negative = rounded < 0
    let magnitude = negative ? -rounded : rounded
    var cents = Decimal()
    var scaled = magnitude * 100
    NSDecimalRound(&cents, &scaled, 0, .plain)
    let centsInt = NSDecimalNumber(decimal: cents).intValue
    if centsInt == 0 { return symbol + "0" }
    let yuan = centsInt / 100
    let frac = centsInt % 100
    let digits: String
    if frac == 0 { digits = String(yuan) }
    else if frac % 10 == 0 { digits = "\(yuan).\(frac / 10)" }
    else { digits = String(format: "%d.%02d", yuan, frac) }
    return symbol + (negative ? "-" : "") + digits
}

/// Source base.js `timeText`: 「10月27日 10:30」 through `LocaleDisplay.monthDayTime` (`Oct 27, 10:30 AM` in English).
/// Unparseable text is empty so the row stays hidden.
func invoiceLaunchLiveTime(_ time: InvoiceLaunchTime?, locale: Locale) -> String {
    switch time {
    case .text(let value): return invoiceLaunchWallClock(value, locale: locale)
    case .epochMilliseconds(let milliseconds):
        let date = Date(timeIntervalSince1970: Double(milliseconds) / 1000)
        return LocaleDisplay.monthDayTime(date, locale: locale)
    case nil: return ""
    }
}

private func invoiceLaunchWallClock(_ value: String, locale: Locale) -> String {
    let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty,
          let regex = try? NSRegularExpression(pattern: #"^(\d{4})-(\d{2})-(\d{2})[ T](\d{2}):(\d{2})"#),
          let match = regex.firstMatch(in: trimmed, range: NSRange(trimmed.startIndex..., in: trimmed)),
          match.numberOfRanges == 6 else { return "" }
    func piece(_ index: Int) -> String {
        guard let range = Range(match.range(at: index), in: trimmed) else { return "" }
        return String(trimmed[range])
    }
    guard let year = Int(piece(1)), let month = Int(piece(2)), let day = Int(piece(3)),
          let hour = Int(piece(4)), let minute = Int(piece(5)) else { return "" }
    return LocaleDisplay.monthDay(month: month, day: day, year: year, hour: hour, minute: minute, locale: locale) ?? ""
}

/// Source `orderTitle · ticketName`. An empty title is 报名订单 (`user-invoice.js` `order()`).
func invoiceLaunchOrderName(_ order: InvoiceLaunchOrder, locale: Locale) -> String {
    let title = order.orderTitle ?? ""
    let ticket = order.ticketName ?? ""
    let head = title.isEmpty ? appLocalized("invoice.order.registrationFallback", locale: locale) : title
    return ticket.isEmpty ? head : head + " · " + ticket
}
