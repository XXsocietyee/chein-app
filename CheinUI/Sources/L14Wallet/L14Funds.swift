import CheinDesign
import SwiftUI

// Points and withdrawals (proto r2). Organiser / merchant settles withdrawals offline; no money moves in the app.

/// proto r2 points-history: large title, 当前积分 figure, 全部 / 获得 / 使用 segment, month groups of rows
/// (reason · time, delta in jade when earned, 余额 caption), 加载更多 / end note.
struct L14PointsHistory: View {
    @ObservedObject var session: L14Session

    var body: some View {
        let state = session.route.state
        L14Page(session: session, showsLargeTitle: false) {
            L14LargeTitle(text: session.largeTitle(), compact: true)
            switch state {
            case "signed-out":
                L14StateBox(
                    system: "person",
                    title: session.t(L14FundsCopy.signInPoints),
                    detail: session.t(L14FundsCopy.syncPoints),
                    primaryTitle: session.t(L14FundsCopy.signIn),
                    primaryAction: { session.go(CheinLink.to("login")) },
                    framed: true
                )
            case "loading":
                L14FundsListSkeleton(label: session.t(L14Copy.loadingMore))
            case "error":
                L14StateBox(
                    system: "exclamationmark.triangle",
                    title: session.t(L14Copy.pointsLoadFailed),
                    detail: session.t(L14Copy.invoicesLoadDetail),
                    primaryTitle: session.t(L14Copy.retry),
                    primaryAction: { session.retryPage() },
                    framed: true,
                    busy: session.busyKey == "retry"
                )
            case "empty":
                L14StateBox(
                    system: "yensign.circle",
                    title: session.t(L14Copy.noPoints),
                    detail: session.t(L14Copy.noPointsDetail),
                    primaryTitle: session.t(L14Copy.earnPoints),
                    primaryAction: { session.go(CheinLink.to("growth")) },
                    framed: true
                )
            case "income-empty", "expense-empty":
                // proto: the figure and the segment stay, the list is replaced by its empty row.
                VStack(alignment: .leading, spacing: 0) {
                    head(selected: state == "income-empty" ? 1 : 2, locked: true)
                    L14StateBox(system: "tray", title: session.t(state == "income-empty" ? L14Copy.noEarned : L14Copy.noUsed), detail: nil, framed: true)
                }
            case "normal":
                ledger(state)
            default:
                ledger(state)
            }
        } footer: {
            EmptyView()
        }
        .onAppear {
            // proto `income`: the ledger opens on 获得.
            if state == "income", !session.isLive { session.pointFilter = 1 }
        }
    }

    /// The balance after the newest known row (the ledger is newest first). Nil hides the figure.
    private var balance: Int? {
        let rows = (session.livePoints ?? (session.isLive ? [] : L14Fixture.recentPoints)).flatMap(\.rows)
        guard let first = rows.first, first.afterKnown else { return nil }
        return first.after
    }

    private func head(selected: Int, locked: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if let balance {
                L14Big(value: balance.formatted(), label: session.t(L14Copy.pointsBalance))
                    .padding(.top, CheinRadius.xs)
            }
            L14Choice(
                titles: [L14Copy.all, L14Copy.earned, L14Copy.used].map { session.t($0) },
                selected: selected,
                locked: locked,
                compact: true
            ) { session.pointFilter = $0 }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private func ledger(_ state: String) -> some View {
        let groups = session.pointGroups()
        return VStack(alignment: .leading, spacing: 0) {
            if state == "refresh-fail" {
                L14Banner(title: session.t(L14Copy.refreshFailed), actionTitle: session.t(L14Copy.retry), tone: .err, busy: session.busyKey == "retry", compact: true) { session.retryPage() }
                    .padding(.bottom, CheinRadius.s)
            }
            head(selected: session.pointFilter, locked: false)
            if groups.isEmpty {
                L14StateBox(system: "tray", title: filterEmptyTitle, detail: nil, framed: true)
            } else {
                ForEach(Array(groups.enumerated()), id: \.element.id) { offset, group in
                    VStack(alignment: .leading, spacing: 0) {
                        L14MonthHeader(text: session.t(group.month), top: offset == 0 ? 20 : 28)
                        L14Group {
                            ForEach(Array(group.rows.enumerated()), id: \.element.id) { index, row in
                                L14Row(
                                    title: session.t(L14FundsCopy.reason(row)),
                                    sub: session.t(row.time),
                                    chevron: false,
                                    divider: index > 0,
                                    action: {
                                        session.pickedPointID = row.id
                                        session.present(.point)
                                    },
                                    value: {
                                        L14ValueColumn(
                                            amount: session.pointDeltaText(row),
                                            amountColor: row.deltaKnown && row.delta > 0 ? CheinColor.success : CheinColor.textPrimary,
                                            caption: session.pointBalanceLabel(row)
                                        )
                                    }
                                )
                            }
                        }
                    }
                    .transition(.l14Rise)
                }
            }
            if !groups.isEmpty {
                if session.showOlderPoints || state == "end" {
                    L14EndNote(text: session.t(L14Copy.endOfList))
                } else {
                    L14PlainButton(
                        title: session.t(session.loadingOlderPoints ? L14Copy.loadingMore : L14Copy.loadMore),
                        busy: session.loadingOlderPoints
                    ) { session.loadOlderPoints() }
                }
            }
        }
        .animation(CheinMotion.pop, value: session.showOlderPoints)
        .animation(CheinMotion.glass, value: session.pointFilter)
    }

    private var filterEmptyTitle: String {
        if session.pointFilter == 1 { return session.t(L14Copy.noEarned) }
        return session.t(L14Copy.noUsed)
    }
}

/// proto r2 withdraw-history: 累计到账 / 处理中 stats, 全部记录 list (WeChat tile · 提现到微信 · date, amount + dot).
struct L14WithdrawHistory: View {
    @ObservedObject var session: L14Session

    var body: some View {
        let state = session.route.state
        L14Page(session: session) {
            switch state {
            case "signed-out":
                L14StateBox(
                    system: "person",
                    title: session.t(L14FundsCopy.signInWithdrawals),
                    detail: session.t(L14FundsCopy.syncWithdrawals),
                    primaryTitle: session.t(L14FundsCopy.signIn),
                    primaryAction: { session.go(CheinLink.to("login")) },
                    framed: true
                )
            case "no-permission":
                L14StateBox(
                    system: "lock",
                    title: session.t(L14Copy.noPermission),
                    detail: session.t(L14Copy.noPermissionDetail),
                    primaryTitle: session.t(L14Copy.retry),
                    primaryAction: { session.retryPage() },
                    framed: true,
                    busy: session.busyKey == "retry"
                )
            case "loading":
                L14FundsListSkeleton(label: session.t(L14Copy.loadingMore))
            case "error":
                L14StateBox(
                    system: "exclamationmark.triangle",
                    title: session.t(L14Copy.withdrawalsLoadFailed),
                    detail: session.t(L14Copy.invoicesLoadDetail),
                    primaryTitle: session.t(L14Copy.retry),
                    primaryAction: { session.retryPage() },
                    framed: true,
                    busy: session.busyKey == "retry"
                )
            case "empty":
                if session.counterpart == nil {
                    // OD #41: no withdrawal entry without a counterpart to settle with.
                    L14StateBox(system: "wallet.pass", title: session.t(L14Copy.noWithdrawals), detail: session.t(L14Copy.noWithdrawalsDetail), framed: true)
                } else {
                    L14StateBox(
                        system: "wallet.pass",
                        title: session.t(L14Copy.noWithdrawals),
                        detail: session.t(L14Copy.noWithdrawalsDetail),
                        primaryTitle: session.t(L14Copy.goWithdraw),
                        primaryAction: { session.go(CheinLink.to("withdraw-apply")) },
                        framed: true
                    )
                }
            case "normal", "more-error":
                history(state)
            default:
                history(state)
            }
        } footer: {
            EmptyView()
        }
    }

    /// Totals only when every row is loaded; a partial page would understate them.
    private var totals: (paid: Double, processing: Double)? {
        guard !session.isLive || !session.liveWithdrawalsMore else { return nil }
        let rows = session.withdrawals().filter(\.amountKnown)
        guard !rows.isEmpty else { return nil }
        let paid = rows.filter { $0.status == 1 }.reduce(0) { $0 + $1.amount }
        let processing = rows.filter { $0.status == 0 }.reduce(0) { $0 + $1.amount }
        return (paid, processing)
    }

    private func history(_ state: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if let totals {
                L14Stats(items: [
                    (value: L14FundsMoney.grouped(totals.paid), label: session.t(L14Copy.paidOut)),
                    (value: L14FundsMoney.grouped(totals.processing), label: session.t(L14Copy.processing))
                ])
            }
            L14MonthHeader(text: session.t(L14Copy.allRecords), top: totals == nil ? CheinRadius.xs : 20)
            L14Group {
                ForEach(Array(session.withdrawals().enumerated()), id: \.element.id) { index, item in
                    let status = statusLine(item.status)
                    L14Row(
                        lead: .weChat,
                        title: session.t(L14Copy.toWeChat),
                        sub: L14FundsMoney.day(item.time, lang: session.lang),
                        chevron: false,
                        divider: index > 0,
                        action: {
                            session.pickedWithdrawID = item.id
                            session.present(.withdrawal)
                        },
                        value: {
                            L14ValueColumn(
                                amount: item.amountKnown ? L14Money.trim(item.amount) : session.withdrawAmountText(item),
                                word: session.t(status.0),
                                tone: status.1
                            )
                        }
                    )
                    .transition(.l14Rise)
                }
            }
            if state == "more-error" {
                L14Banner(
                    title: session.t(L14Copy.moreFailed),
                    actionTitle: session.t(L14Copy.retry),
                    tone: .err,
                    busy: session.busyKey == "retry",
                    compact: true
                ) { session.retryPage() }
                .padding(.top, CheinRadius.s)
            } else if (session.isLive ? session.liveWithdrawalsMore : (state == "more" && !session.showOlderWithdrawals)) {
                L14PlainButton(
                    title: session.t(session.loadingOlderWithdrawals ? L14Copy.loadingMore : L14Copy.loadMore),
                    busy: session.loadingOlderWithdrawals
                ) { session.loadOlderWithdrawals() }
            } else if session.showOlderWithdrawals {
                L14EndNote(text: session.t(L14Copy.endOfList))
            }
        }
        .animation(CheinMotion.pop, value: session.showOlderWithdrawals)
    }

    /// proto `WDS`: 处理中 / 已到账 / 未成功 · 已退回; anything else is 状态待确认.
    private func statusLine(_ status: Int) -> (CheinCopy, L14Tone) {
        switch status {
        case 0: (L14Copy.processing, L14Tone.warn)
        case 1: (L14Copy.received, L14Tone.ok)
        case 2: (L14Copy.failedReturned, L14Tone.err)
        default: (L14Copy.withdrawStatusUnknown, L14Tone.mute)
        }
    }
}

/// proto r2 withdraw-apply (owner #5 / #41): 可提现 figure, 待结算 / 累计收益 stats, 提现方式 = the counterpart's
/// WeChat row with 复制, numbered steps, 资金阶段 note, docked 联系…提现. No counterpart → no withdrawal entry.
struct L14WithdrawApply: View {
    @ObservedObject var session: L14Session

    var body: some View {
        let state = session.route.state
        L14Page(session: session) {
            switch state {
            case "signed-out":
                L14StateBox(
                    system: "person",
                    title: session.t(L14Copy.signInEarnings),
                    detail: session.t(L14Copy.signInEarningsDetail),
                    primaryTitle: session.t(L14FundsCopy.signIn),
                    primaryAction: { session.go(CheinLink.to("login")) },
                    framed: true
                )
            case "loading":
                loading
            case "error":
                L14StateBox(
                    system: "exclamationmark.triangle",
                    title: session.t(L14Copy.earningsLoadFailed),
                    detail: session.t(L14Copy.invoicesLoadDetail),
                    primaryTitle: session.t(L14Copy.retry),
                    primaryAction: { session.retryPage() },
                    framed: true,
                    busy: session.busyKey == "retry"
                )
            case "empty":
                VStack(alignment: .leading, spacing: 0) {
                    L14Big(value: L14Money.full(0), label: session.t(L14Copy.available))
                    L14StateBox(
                        system: "tray",
                        title: session.t(L14Copy.noEarnings),
                        detail: session.t(L14Copy.noEarningsDetail),
                        framed: true
                    )
                }
            default:
                if let who = session.counterpart, !session.isLive {
                    balance(who)
                } else {
                    // OD #41: no withdrawal entry without an organiser / merchant to settle with (live has no
                    // counterpart or balance read yet, so it never shows figures).
                    L14StateBox(
                        system: "person.crop.circle.badge.questionmark",
                        title: session.t(L14CounterpartCopy.noneTitle),
                        detail: session.t(L14CounterpartCopy.noneDetail),
                        primaryTitle: session.t(L14Copy.withdrawHistory),
                        primaryAction: { session.go(CheinLink.to("withdraw-history")) },
                        framed: true
                    )
                }
            }
        } footer: {
            if (state == "normal" || state == "cs"), !session.isLive, let who = session.counterpart {
                L14Footer(bottomPadding: 0) {
                    CheinButton(session.t(L14CounterpartCopy.cta(who.roleCopy))) {
                        session.showContact = true
                    }
                }
            }
        }
        .task(id: state) {
            guard state == "cs", !session.isPeek, session.counterpart != nil else { return }
            try? await Task.sleep(nanoseconds: 350_000_000)
            guard !Task.isCancelled else { return }
            guard session.route.pageID == "withdraw-apply", session.route.state == "cs", session.sheet == nil else { return }
            session.showContact = true
        }
    }

    private var loading: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            CheinRadius.continuous(CheinRadius.xs)
                .fill(CheinColor.surface)
                .frame(width: CheinSpace.rowHeight * 3, height: CheinSpace.fieldHeight)
            CheinRadius.continuous(CheinRadius.card)
                .fill(CheinColor.surface)
                .frame(height: CheinSpace.rowHeight + CheinRadius.xs)
            CheinRadius.continuous(CheinRadius.card)
                .fill(CheinColor.surface)
                .frame(height: CheinSpace.rowHeight * 3)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.s)
        .modifier(L14FundsShimmer())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(session.t(L14Copy.loadingMore)))
    }

    private func balance(_ who: L14Counterpart) -> some View {
        let role = who.roleCopy
        return VStack(alignment: .leading, spacing: 0) {
            L14Big(value: L14Money.full(L14Fixture.withdrawable), label: session.t(L14Copy.available))
                .padding(.top, CheinRadius.s)
                .padding(.bottom, -22)
            L14Stats(items: [
                (value: L14Money.full(L14Fixture.pendingSettlement), label: session.t(L14Copy.pendingSettlement)),
                (value: L14FundsMoney.grouped(L14Fixture.lifetimeEarnings), label: session.t(L14Copy.totalEarnings))
            ])
            .padding(.top, CheinSpace.side)

            L14Heading(session.t(L14Copy.howToWithdraw))
            L14Group {
                L14Row(
                    lead: .weChat,
                    title: who.name,
                    sub: session.t(L14CounterpartCopy.weChat) + " " + who.weChatID,
                    chevron: false,
                    action: { session.copyText(who.weChatID, outcome: L14CounterpartCopy.copied) },
                    value: {
                        Text(session.t(L14CounterpartCopy.copy))
                            .font(.chein(.subhead, weight: .medium))
                            .foregroundStyle(CheinColor.accent)
                            .fixedSize(horizontal: true, vertical: true)
                    }
                )
                .accessibilityHint(Text(session.t(L14CounterpartCopy.copy) + " " + session.t(L14CounterpartCopy.weChat)))
            }

            L14Timeline(steps: [
                L14Step(state: .todo, title: session.t(L14CounterpartCopy.stepOpen(role))),
                L14Step(state: .todo, title: session.t(L14CounterpartCopy.stepCheck)),
                L14Step(state: .todo, title: session.t(L14CounterpartCopy.stepPay(role)), sub: session.t(L14CounterpartCopy.noMoneyMoves))
            ], numbers: true)
            .padding(.top, CheinSpace.side)

            L14NoteLink(title: session.t(L14Copy.moneyStages)) { session.present(.stages) }
        }
    }
}

/// Money strings the r2 pages draw: `¥2,108` (grouped, no cents when whole) and `12月8日 14:22` row dates.
private enum L14FundsMoney {
    static func grouped(_ value: Double) -> String {
        let whole = value.rounded() == value
        return "¥" + value.formatted(.number.precision(.fractionLength(whole ? 0 : 2)).locale(Locale(identifier: "en_US")))
    }

    /// `2026-12-08 14:22[:ss]` → `12月8日 14:22` / `Dec 8 14:22`; anything else is shown as given.
    static func day(_ raw: String, lang: CheinLang) -> String {
        let parts = raw.split(separator: " ")
        let date = parts.first.map { $0.split(separator: "-") } ?? []
        guard date.count == 3, let month = Int(date[1]), let day = Int(date[2]), (1...12).contains(month) else { return raw }
        let time = parts.count > 1 ? String(parts[1].prefix(5)) : ""
        let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        let head = lang == .en ? "\(months[month - 1]) \(day)" : "\(month)月\(day)日"
        return time.isEmpty ? head : head + " " + time
    }
}
private struct L14FundsListSkeleton: View {
    let label: String

    var body: some View {
        VStack(spacing: CheinRadius.s) {
            ForEach(0..<5, id: \.self) { _ in
                HStack(alignment: .center, spacing: CheinRadius.xs) {
                    CheinRadius.continuous(CheinRadius.s)
                        .fill(CheinColor.surface)
                        .frame(
                            width: CheinSpace.rowHeight * 2 - CheinRadius.s,
                            height: CheinSpace.rowHeight + CheinRadius.xs
                        )
                    VStack(alignment: .leading, spacing: CheinRadius.xs) {
                        CheinRadius.continuous(CheinRadius.xs)
                            .fill(CheinColor.surface)
                            .frame(height: CheinSpace.side)
                            .padding(.trailing, CheinSpace.side)
                        CheinRadius.continuous(CheinRadius.xs)
                            .fill(CheinColor.surface)
                            .frame(height: CheinRadius.s)
                            .padding(.trailing, CheinSpace.sectionTop + CheinSpace.side)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.horizontal, CheinSpace.side)
            }
        }
        .padding(.top, CheinRadius.s)
        .modifier(L14FundsShimmer())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(label))
    }
}

private struct L14FundsShimmer: ViewModifier {
    @State private var dim = false

    func body(content: Content) -> some View {
        content
            .opacity(dim ? 0.45 : 1)
            .onAppear {
                withAnimation(CheinMotion.glass.repeatForever(autoreverses: true)) {
                    dim = true
                }
            }
    }
}

private enum L14FundsCopy {
    static let earningsBalance = CheinCopy(zh: "收益余额", en: "Earnings balance")
    static let signIn = CheinCopy(zh: "登录", en: "Log in")
    static let signInPoints = CheinCopy(zh: "登录后查看积分明细", en: "Log in to view points details")
    static let syncPoints = CheinCopy(zh: "登录后同步你的积分收支", en: "Log in to sync your points activity")
    static let signInWithdrawals = CheinCopy(zh: "登录后查看提现记录", en: "Log in to view withdrawal records")
    static let syncWithdrawals = CheinCopy(zh: "登录后同步你的收益与提现", en: "Log in to sync your earnings and withdrawals")
    static let stepOpenDetail = CheinCopy(zh: "添加客服微信，说明要提现", en: "Add support on WeChat and request a withdrawal")
    static let stepOfflineDetail = CheinCopy(zh: "处理进度可在「提现记录」查看", en: #"Track progress in "Withdrawal history""#)
    static let noteBy = CheinCopy(zh: "提现由", en: "Withdrawals are handled by")
    static let noteRest = CheinCopy(zh: "线下处理，不在 App 内提交，也不需要填写银行卡。", en: "offline. Nothing is submitted in the app and no bank card is needed.")
    static let inviteFriend = CheinCopy(zh: "邀请好友「阿柚」注册", en: #"Invite friend "A-You" to sign up"#)
    static let redeemStamp = CheinCopy(zh: "兑换城市印章「外白渡桥」", en: #"Redeem city stamp "Waibaidu Bridge""#)
    static let redeemFilm = CheinCopy(zh: "兑换「胶片冲洗 9 折」", en: #"Redeem "10% off film developing""#)

    static func reason(_ row: L14Point) -> CheinCopy {
        switch row.id {
        case "p4": inviteFriend
        case "p6": redeemStamp
        case "p11": redeemFilm
        default: row.reason
        }
    }
}
