import SwiftUI

/// Mini-program parity for subpackageMember/tixianjilu and the tixian history sheet
/// (components/cy/scene-member-withdraw-history). Read-only; never starts a withdrawal.
@MainActor struct WithdrawalHistoryView: View {
    let reader: WalletCommerceReader
    /// R7-MEM-19-1: the coop entry (`pages/coop/withdraw/records`) keeps merchant chrome.
    var domain: ThemeDomain = .player
    /// FIN-19-4: MP 登录 on the signed-out state. Nil keeps the state without a button.
    var onSignIn: (() -> Void)? = nil
    @State private var model: WithdrawalHistoryCoordinator
    @State private var selected: WithdrawalHistorySelection?
    init(reader: WalletCommerceReader, domain: ThemeDomain = .player, onSignIn: (() -> Void)? = nil) {
        self.reader = reader
        self.domain = domain
        self.onSignIn = onSignIn
        _model = State(initialValue: WithdrawalHistoryCoordinator(reader: reader))
    }
    var body: some View {
        // pp10 (12-10): MP scene-member-withdraw-history is one flat list (`txjl`, in server order, no date sections) with
        // 加载更多 and an inline 更多提现记录加载失败 under it; Liquid Dark draws it as one grouped card on the canvas.
        // vf 12-11: MP tixianjilu.wxss:11-12 `.txjl-page-body` padding 0 page-x calc(space-4 + safe-bottom) under the
        // cy-page-title; the scene draws one `.txjl` card holding the rows, 加载更多 and the next-page cy-error.
        ScrollView {
          LazyVStack(alignment: .leading, spacing: 0) {
            switch model.phase {
            case .idle, .loading:
                // MP `cy-skeleton type="list" count="{{4}}"`.
                VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                    CYSkeleton(variant: .row).accessibilityIdentifier("withdrawal.history.loading")
                    ForEach(0..<3, id: \.self) { _ in CYSkeleton(variant: .row) }
                }
            case .ready:
                // Proto `提现到微信` (MP `txjl_li` said 提现到银行卡) + time on the left, amount + status on the right; tap opens the read-only detail.
                // MP scene-member-withdraw-history index.wxss:7-11: `.txjl` bg scene-card (surface-subtle), radius lg,
                // padding space-2; `.txjl_li` min-height btn-h + space-5, padding space-3, rows space-1 apart (no dividers).
                // Merchant (`.txjl-scene--merchant`): no card fill or padding, rows split by a 1rpx border-subtle.
                VStack(alignment: .leading, spacing: merchant ? 0 : CYDS.Space.x1) {
                    ForEach(Array(model.rows.enumerated()), id: \.offset) { index, row in
                        Button { selected = WithdrawalHistorySelection(row: row) } label: {
                            WithdrawalHistoryRowView(row: row)
                                .padding(.horizontal, CYDS.Space.x3)
                                .padding(.vertical, merchant ? CYDS.Space.x2 : CYDS.Space.x3)
                                .frame(minHeight: merchant ? CYDS.Size.row : MemberVF.rpx(88 + 48))
                                .overlay(alignment: .top) {
                                    if merchant && index > 0 {
                                        Rectangle().fill(CYDS.Tone.hairline).frame(height: CYDS.Size.hairline)
                                    }
                                }
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(CYPressScaleStyle())
                        .accessibilityIdentifier("withdrawal.history.row.\(row.id.map(String.init) ?? "index\(index)")")
                    }
                    pagingFooter
                }
                .padding(merchant ? 0 : CYDS.Space.x2)
                .background(merchant ? Color.clear : Self.cardFill,
                            in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
            case .empty:
                CYEmptyState(systemImage: "tray", "wallet.withdrawals.emptyTitle", messageIdentifier: "withdrawal.history.empty")
            // mp-states r3: MP scene-member-withdraw-history index.wxml:19 cy-error is the title alone (no sub line);
            // only the not-configured read keeps its explanation.
            case .login:
                state(title: "withdrawal.history.login.title", detail: nil, image: "person.crop.circle", id: "login")
            case .denied:
                state(title: "withdrawal.history.denied.title", detail: nil, image: "lock", id: "denied")
            case .unavailable:
                state(title: "withdrawal.history.failed.title", detail: "withdrawal.history.unavailable.detail", image: "nosign", id: "unavailable")
            case .failed:
                state(title: "withdrawal.history.failed.title", detail: nil, image: "exclamationmark.triangle", id: "failed")
            }
          }
          .padding(.horizontal, CYDS.Space.pageX)
          .padding(.bottom, CYDS.Space.x4)
        }
        // vf 12-11: MP tixianjilu.wxss:5-6 flat `--cy-color-bg-page` on both themes (no ambient glow); the merchant coop
        // entry resolves the same token to its light page through the domain scheme.
        .background(CYDS.Tone.bg.ignoresSafeArea())
        // vf 12-11: MP cy-page-title 提现记录 is the large left title.
        .cyLargeTitle("wallet.withdrawals")
        .cyPushedChrome(domain: domain)
        .task(id: reader.scope) { await model.load() }
        .refreshable { await model.load() }
        .onDisappear { model.cancel() }
        .cySheet(item: $selected) { item in WithdrawalHistoryDetailSheet(row: item.row) }
        .accessibilityIdentifier("withdrawal.history")
    }
    private var merchant: Bool { domain == .merchant }
    /// MP index.wxss:7 `.txjl` background `--cy-scene-card-bg` fallback `--cy-color-bg-surface-subtle` (rgb 20,20,22); no CYDS tone.
    static let cardFill = MemberVF.rgba(20, 20, 22)
    /// MP index.wxml:13-16: 加载更多 and the next-page cy-error sit inside the `.txjl` card under the rows.
    @ViewBuilder private var pagingFooter: some View {
        // FIN-19-1: tixianjilu shows 加载更多 while another page exists.
        // loadMore is the existing read; a failure keeps the rows already on screen.
        if model.hasMore && !model.loadMoreFailed {
            // ADA 11-28 §3: the shared paging row (loads when it scrolls in, MP onReachBottom).
            // MP index.wxss:22 `.txjl-more` min-height btn-h, label 600, text primary.
            CYLoadMoreRow("wallet.loadMore") { Task { await model.loadMore() } }
                .cyText(.label, weight: .semibold)
                .foregroundStyle(CYDS.Tone.text)
                .accessibilityIdentifier("withdrawal.history.loadMore")
        }
        // FIN-19-1: MP scene-member-withdraw-history index.wxml:16 `cy-error` 更多提现记录加载失败 · 重试 (onPageRetry).
        if model.loadMoreFailed {
            // mp-states r3: one state with 重试 inside (cy-error), not a label over a separate button row.
            CYEmptyState(systemImage: "exclamationmark.triangle", "withdrawal.history.loadMoreFailed",
                         messageIdentifier: "withdrawal.history.loadMoreFailed",
                         actionTitle: "wallet.retry", actionIdentifier: "withdrawal.history.loadMoreRetry",
                         kind: .failure) { Task { await model.loadMore() } }
        }
    }
    @ViewBuilder private func state(title: LocalizedStringKey, detail: LocalizedStringKey?, image: String, id: String) -> some View {
        // Retry only re-reads; FIN-19-4: the signed-out state offers 登录 when the host supplies it.
        if model.phase == .login, let onSignIn {
            CYEmptyState(systemImage: image, title, detail: detail, messageIdentifier: "withdrawal.history." + id,
                         actionTitle: "auth.signIn", actionIdentifier: "withdrawal.history.signIn", action: onSignIn)
        } else {
            CYEmptyState(systemImage: image, title, detail: detail, messageIdentifier: "withdrawal.history." + id,
                         actionTitle: model.phase == .failed ? "wallet.retry" : nil, actionIdentifier: "withdrawal.history.retry",
                         action: model.phase == .failed ? { Task { await model.load() } } : nil)
        }
    }
}

/// MP L09-023 `moneyText` plus the wxml fallback `money.amount2(null)`.
/// A real zero is `¥0`. Any other amount is `−¥` plus whole yuan with no fraction, one decimal otherwise,
/// and two decimals only when the hundredths place is non-zero (`−¥12.3`, `−¥8`, `−¥0.01`).
/// Chinese paints that string. `moneyText` returns null for a missing or invalid amount, and
/// `amount2(null)` is `¥0`, so the Chinese row and detail sheet paint `¥0` (not a dash, not 金额待确认).
/// Other languages keep `LocaleDisplay` for a real amount, and "—" when the amount is missing.
enum WithdrawalAmountDisplay {
    static func text(_ row: WithdrawalHistoryRow, locale: Locale) -> String {
        guard let amount = row.receivedAmount else {
            return LocaleDisplay.isChinese(locale) ? siteYuan(0, locale: locale) : "—"
        }
        if LocaleDisplay.isChinese(locale) { return siteYuan(amount, locale: locale) }
        return LocaleDisplay.money(amount, negative: amount != 0, locale: locale)
    }

    /// `utils/money-format.js` `yuan` for a non-negative amount, with the withdrawal sign.
    /// A value that rounds to 0 cents is `¥0`, including a non-zero amount smaller than half a fen.
    private static func siteYuan(_ amount: Decimal, locale: Locale) -> String {
        let digits = siteDigits(amount)
        let yuan = LocaleDisplay.currencySymbol(locale: locale)
        return digits == "0" ? yuan + digits : "−" + yuan + digits
    }

    /// `decimalText`: round half-up to fen, then drop a trailing zero.
    private static func siteDigits(_ amount: Decimal) -> String {
        var magnitude = amount < 0 ? -amount : amount
        var rounded = Decimal()
        NSDecimalRound(&rounded, &magnitude, 2, .plain)
        var scaled = rounded * 100
        var centsDecimal = Decimal()
        NSDecimalRound(&centsDecimal, &scaled, 0, .plain)
        let cents = NSDecimalNumber(decimal: centsDecimal).int64Value
        if cents <= 0 { return "0" }
        let whole = cents / 100
        let frac = cents % 100
        if frac == 0 { return String(whole) }
        if frac % 10 == 0 { return "\(whole).\(frac / 10)" }
        return "\(whole).\(frac / 10)\(frac % 10)"
    }
}

struct WithdrawalHistoryRowView: View {
    let row: WithdrawalHistoryRow
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize
    /// a11y-dt r3: at accessibility sizes amount + status go under the title and time (same order) instead of
    /// squeezing both columns to a few letters a line.
    private var columns: AnyLayout {
        typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYSpacing.xs))
            : AnyLayout(HStackLayout(alignment: .center, spacing: CYDS.Space.x3))
    }
    private var trailingAlignment: HorizontalAlignment {
        typeSize.isAccessibilitySize ? .leading : .trailing
    }
    var body: some View {
        columns {
            // MP scene-member-withdraw-history index.wxss:15-16: title body / text primary, 6rpx above the time
            // (caption, `--cy-text-body` = text secondary).
            VStack(alignment: .leading, spacing: MemberVF.rpx(6)) {
                Text("wallet.withdrawal.rowTitle").cyText(.body, weight: .regular).foregroundStyle(CYDS.Tone.text)
                timeText.cyText(.caption).foregroundStyle(CYDS.Tone.text2)
            }
            if !typeSize.isAccessibilitySize { Spacer(minLength: CYDS.Space.x3) }
            VStack(alignment: trailingAlignment, spacing: 0) {
                // MP index.wxss:18 `.txjl-li__amount` font-title (36rpx) 700, tabular, text primary.
                amountText.cyText(.sectionTitle, weight: .bold, monospacedDigit: true).foregroundStyle(CYDS.Tone.text)
                CYStatusChip(LocalizedStringKey(row.statusKey), tone: tone)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
    /// a11y-dt r3: a missing time shows "—" but is spoken "Unknown" / "未知", not "dash".
    private var timeText: Text {
        if let time = row.createTime { return Text(verbatim: LocaleDisplay.civil(time, locale: locale)) }
        return Text(verbatim: "—").accessibilityLabel(Text("growth.unknownValue"))
    }
    private var amountText: Text {
        let shown = WithdrawalAmountDisplay.text(row, locale: locale)
        if shown == "—" { return Text(verbatim: shown).accessibilityLabel(Text("growth.unknownValue")) }
        return Text(verbatim: shown)
    }
    private var tone: CYStatusTone {
        switch row.status {
        case .processing: return .warning
        case .succeeded: return .success
        case .failed: return .danger
        case .unknown: return .neutral
        }
    }
}

struct WithdrawalHistorySelection: Identifiable {
    let id = UUID()
    let row: WithdrawalHistoryRow
}

/// Read-only detail sheet. It names no action: payouts are offline and nothing is sent from here.
struct WithdrawalHistoryDetailSheet: View {
    let row: WithdrawalHistoryRow
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    var body: some View {
        NavigationStack {
            List {
                Section {
                    LabeledContent("withdrawal.history.detail.amount") {
                        let shown = WithdrawalAmountDisplay.text(row, locale: locale)
                        if shown == "—" {
                            Text(verbatim: shown).accessibilityLabel(Text("growth.unknownValue"))
                        } else {
                            Text(verbatim: shown).monospacedDigit()
                        }
                    }
                    LabeledContent("withdrawal.history.detail.status") { Text(LocalizedStringKey(row.statusKey)) }
                    LabeledContent("withdrawal.history.detail.created") {
                        if let time = row.createTime {
                            Text(verbatim: LocaleDisplay.civil(time, locale: locale))
                        } else {
                            Text(verbatim: "—").accessibilityLabel(Text("growth.unknownValue"))
                        }
                    }
                    if let id = row.id {
                        // a11y-dt r3: the record number is read digit by digit (support quotes it), like invoice numbers.
                        LabeledContent("withdrawal.history.detail.id") { Text(verbatim: String(id)).monospacedDigit().speechSpellsOutCharacters().textSelection(.enabled) }
                    }
                } footer: { Text("withdrawal.history.detail.note") }
            }
            .cyGroupedSurface()
            .navigationTitle("withdrawal.history.detail.title")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("action.done") { dismiss() } } }
        }
        .presentationDetents([.medium, .large]).presentationDragIndicator(.visible)
        .accessibilityIdentifier("withdrawal.history.detail")
    }
}
