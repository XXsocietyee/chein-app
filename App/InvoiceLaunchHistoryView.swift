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
            VStack(spacing: CYDS.Space.x4) {
                // mp-mine r3: MP invoice/index draws the chip tabs first, then the state / recovery banners
                // (「上次的开票申请结果未确认」). Before the first load there are no tabs, so the state section still leads.
                if let overview = model.overview, !overview.applications.isEmpty {
                    // Source cy-tabs variant="chip": 全部 / 处理中 / 已开具 / 已驳回 / 已撤回 (FIN-11-8).
                    // Native r2: a segmented Picker replaces the chip tabs (same keys, same selection).
                    Picker(selection: $filter) {
                        ForEach(InvoiceLaunchHistoryRules.filterKeys, id: \.self) { key in
                            Text(verbatim: invoiceString(key)).tag(key)
                        }
                    } label: {
                        invoiceText("history")
                    }
                    .cyAdaptiveSegmented()
                    .labelsHidden()
                    .sensoryFeedback(.selection, trigger: filter)
                    .padding(.horizontal, CYDS.Space.pageX)
                    .accessibilityIdentifier("invoice.history.filter")
                }
                InvoiceLaunchStateSection(model: model, onSignIn: onSignIn, loadFailedKey: "historyLoadFailed")
                    .padding(.horizontal, CYDS.Space.pageX)
                if let overview = model.overview {
                    if rows.isEmpty {
                        ContentUnavailableView {
                            Label {
                                Text(LocalizedStringKey(InvoiceLaunchHistoryRules.emptyKey(total: overview.applications.count, filter: filter)),
                                     tableName: "InvoiceLaunchUI")
                            } icon: {
                                Image(systemName: "tray")
                            }
                        }
                        .padding(.top, CYDS.Space.x6)
                        .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                    } else {
                        LazyVStack(spacing: CYDS.Space.x3) {
                            ForEach(rows, id: \.id) { row in
                                CYGroupedSectionCard {
                                    VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                                        NavigationLink {
                                            InvoiceLaunchDetailView(model: model, applicationID: row.id, onSignIn: onSignIn)
                                        } label: {
                                            historyRow(row)
                                                .contentShape(Rectangle())
                                        }
                                        .buttonStyle(.plain)
                                        .accessibilityIdentifier("invoice.history.row.\(row.id)")
                                        Divider().overlay(CYDS.Tone.hairline)
                                        // Source orderbox_li_bot: 开票金额：¥… then 撤回申请 (outline) and 查看详情 (solid).
                                        historyFooter(row)
                                    }
                                }
                            }
                        }
                        .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                    }
                }
            }
            .padding(.top, CYDS.Space.x3)
            .padding(.bottom, CYDS.Space.x8)
        }
        .background(CYDS.Tone.bg)
        .cyMotion(.smooth, value: filter)
        .cyMotion(.smooth, value: rows.map(\.id))
        // Source cy-footer-bar 管理抬头 + 申请开票 stays visible above the list (FIN-11-9).
        // Native r2: the system bottom toolbar carries the two actions.
        .toolbar {
            ToolbarItemGroup(placement: .bottomBar) {
                if model.overview != nil {
                    Button { openTitles = true } label: { Text("manageTitlesShort", tableName: "InvoiceLaunchUI") }
                        .buttonStyle(.cy(.secondary))
                        .accessibilityIdentifier("invoice.titles.entry")
                    Spacer()
                    if model.allows(.apply) {
                        Button { openApply = true } label: { Text("apply", tableName: "InvoiceLaunchUI") }
                            .buttonStyle(.cy(.primary))
                            .accessibilityIdentifier("invoice.apply.entry")
                    }
                }
            }
        }
        .navigationDestination(isPresented: $openTitles) { InvoiceLaunchTitlesView(model: model, onSignIn: onSignIn) }
        .navigationDestination(isPresented: $openApply) { InvoiceLaunchApplyView(model: model, onSignIn: onSignIn) }
        .cyPageTitle(verbatim: invoiceString("history"))
        .task { await model.refresh() }.refreshable { await model.refresh() }
        .cySheet(isPresented: Binding(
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
    /// Source card body: 发票申请 + status pill, 单位/个人 tag + masked tax, title, 申请于, issuer · N 笔订单.
    private func historyRow(_ row: InvoiceLaunchApplication) -> some View {
        let status = invoiceString(row.status.playerState == .issuing ? "detailTag.issuing" : row.status.labelKey)
        return VStack(alignment: .leading, spacing: 4) {
            // invoice/index orderbox_li_top: 发票申请 leading, player status trailing. No symbol.
            HStack(alignment: .firstTextBaseline) {
                invoiceText("historyCardKind").font(.subheadline).foregroundStyle(.secondary)
                Spacer(minLength: 8)
                Text(verbatim: status)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(listStatusColor(row.status))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(CYDS.Tone.bg, in: Capsule())
            }
            // MP order-mode-line comes before the title name and only when the title has a type.
            if !row.titleType.isEmpty {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    let personal = row.titleType == "PERSONAL"
                    Text(verbatim: invoiceString(row.titleType == "COMPANY" ? "COMPANY" : "PERSONAL"))
                        .font(.caption.weight(.heavy))
                        .foregroundStyle(personal ? CYColor.successText : CYColor.infoText)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1)
                        .background(CYDS.Tone.bg, in: Capsule())
                    Text(verbatim: row.taxNoMasked.flatMap { $0.isEmpty ? nil : $0 } ?? invoiceString("personalTitle"))
                        .font(.footnote).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Text(verbatim: row.titleName)
                .font(.headline)
                .fixedSize(horizontal: false, vertical: true)
            // MP `moh-ico`: d_orderIcon (申请于) and d_orderIcon2 (issuer · N 笔订单). Hide 申请于 when timeText is empty.
            let applied = invoiceLaunchLiveTime(row.createTime, locale: locale)
            if !applied.isEmpty {
                HStack(alignment: .firstTextBaseline) {
                    metaIcon(MPAsset.FeatureIcon.dOrderIcon)
                    Text(verbatim: invoiceString("appliedAt") + " " + applied)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            HStack(alignment: .firstTextBaseline) {
                metaIcon(MPAsset.FeatureIcon.dOrderIcon2)
                Text(verbatim: issuerLine(row))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(verbatim: [invoiceString("historyCardKind"), status, row.titleName]
            .filter { !$0.isEmpty }
            .joined(separator: appLocalized("i18nR3.clauseSeparator", locale: locale))))
    }

    /// Source orderbox_li_bot: 开票金额：amount, then 撤回申请 and 查看详情.
    private func historyFooter(_ row: InvoiceLaunchApplication) -> some View {
        let buttons = HStack(spacing: 8) {
            if canWithdraw(row) {
                Button { withdraw.ask(row.id) } label: { invoiceText("withdraw") }
                    .buttonStyle(.cy(.secondary, fullWidth: false))
                    .accessibilityIdentifier("invoice.history.withdrawButton.\(row.id)")
            }
            NavigationLink {
                InvoiceLaunchDetailView(model: model, applicationID: row.id, onSignIn: onSignIn)
            } label: {
                Text(verbatim: locale.pick("查看详情", "View details"))
            }
            .buttonStyle(.cy(.primary, fullWidth: false))
            .accessibilityIdentifier("invoice.history.detail.\(row.id)")
        }
        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: 8) {
                historyAmount(row)
                Spacer(minLength: 8)
                buttons
            }
            VStack(alignment: .leading, spacing: 8) {
                historyAmount(row)
                buttons
            }
        }
    }

    private func historyAmount(_ row: InvoiceLaunchApplication) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text("invoiceLaunch.history.amountLabel")
                .font(.subheadline)
                .foregroundStyle(CYDS.Tone.text)
            Text(verbatim: invoiceLaunchLiveAmount(row.totalAmount, locale: locale))
                .cyText(.numericTitle)
                .foregroundStyle(.primary)
        }
        .accessibilityElement(children: .combine)
    }

    /// List status colours from invoice/index.wxss `.moh-state` (issued is body text, rejected is success).
    private func listStatusColor(_ status: InvoiceLaunchStatus) -> Color {
        switch status.playerState {
        case .issuing: return CYColor.infoText
        case .paused: return CYColor.warningText
        case .issued: return CYDS.Tone.text
        case .rejected: return CYColor.successText
        case .cancelled: return CYDS.Tone.text3
        }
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
    let head = title.isEmpty ? locale.pick("报名订单", "Registration order") : title
    return ticket.isEmpty ? head : head + " · " + ticket
}
