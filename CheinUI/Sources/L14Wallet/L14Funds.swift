import CheinDesign
import SwiftUI

// Points and withdrawals use fixture balances. Support handles withdrawals offline.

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
            case "normal":
                ledger
            default:
                ledger
            }
        } footer: {
            EmptyView()
        }
    }

    private var ledger: some View {
        let groups = session.pointGroups()
        return VStack(alignment: .leading, spacing: 0) {
            L14Choice(
                titles: [L14Copy.all, L14Copy.earned, L14Copy.used].map { session.t($0) },
                selected: session.pointFilter,
                compact: true, shortLabels: true
            ) { session.pointFilter = $0 }
            .padding(.horizontal, CheinSpace.side)
            if groups.isEmpty {
                L14StateBox(system: "yensign.circle", title: filterEmptyTitle, detail: nil, framed: true)
                    .padding(.top, CheinSpace.side)
            } else {
                ForEach(groups) { group in
                    VStack(alignment: .leading, spacing: 0) {
                        L14SectionTitle(text: session.t(group.month))
                        L14FundsRows {
                            ForEach(Array(group.rows.enumerated()), id: \.element.id) { index, row in
                                // `.xm-ph-row + .xm-ph-row`: a full-width 1 px white 8 % rule.
                                if index > 0 {
                                    Rectangle()
                                        .fill(CheinColor.textPrimary.opacity(0.08))
                                        .frame(height: 1)
                                        .accessibilityHidden(true)
                                }
                                L14FundsRow(
                                    title: session.t(L14FundsCopy.reason(row)),
                                    subtitle: session.t(row.time),
                                    value: session.pointDeltaText(row),
                                    valueColor: CheinColor.textPrimary,
                                    meta: session.pointBalanceLabel(row)
                                ) {
                                    session.pickedPointID = row.id
                                    session.present(.point)
                                }
                            }
                        }
                    }
                    .transition(.l14Rise)
                }
            }
            if session.showOlderPoints {
                L14EndNote(text: session.t(L14Copy.endOfList))
            } else {
                L14MoreButton(
                    title: session.t(session.loadingOlderPoints ? L14Copy.loadingMore : L14Copy.loadMore),
                    busy: session.loadingOlderPoints
                ) { session.loadOlderPoints() }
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
                L14StateBox(
                    system: "wallet.pass",
                    title: session.t(L14Copy.noWithdrawals),
                    detail: session.t(L14Copy.noWithdrawalsDetail),
                    // QA-163 (OD #41): no 去提现 entry without a counterpart to settle with (live has no counterpart read).
                    primaryTitle: session.counterpart == nil ? nil : session.t(L14Copy.goWithdraw),
                    primaryAction: session.counterpart == nil ? nil : { session.go(CheinLink.to("withdraw-apply")) },
                    framed: true
                )
            case "normal", "more-error":
                history(state)
            default:
                history(state)
            }
        } footer: {
            EmptyView()
        }
    }

    private func history(_ state: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            // `.xm-wd-card`: #141416, 16 pt radius, 8 pt padding; `.xm-wd-li` 68 pt rows, 12 pt padding, 4 pt apart, no rules.
            L14FundsRows(history: true) {
                ForEach(Array(session.withdrawals().enumerated()), id: \.element.id) { index, item in
                    let status = session.withdrawStatus(item.status)
                    VStack(spacing: 0) {
                        L14FundsRow(
                            title: session.t(L14Copy.withdraw),
                            subtitle: item.time,
                            value: session.withdrawAmountText(item),
                            valueColor: CheinColor.textPrimary,
                            meta: session.t(status.0),
                            metaColor: toneColor(status.1),
                            history: true
                        ) {
                            session.pickedWithdrawID = item.id
                            session.present(.withdrawal)
                        }
                    }
                    .transition(.l14Rise)
                }
            }
            .padding(.top, CheinRadius.xs)
            if state == "more-error" {
                L14Banner(
                    title: session.t(L14Copy.moreFailed),
                    actionTitle: session.t(L14Copy.retry),
                    tone: .err,
                    busy: session.busyKey == "retry"
                ) { session.retryPage() }
                .padding(.top, CheinRadius.s)
            } else if session.showOlderWithdrawals {
                L14EndNote(text: session.t(L14Copy.endOfList))
            } else {
                L14MoreButton(
                    title: session.t(session.loadingOlderWithdrawals ? L14Copy.loadingMore : L14Copy.loadMore),
                    busy: session.loadingOlderWithdrawals
                ) { session.loadOlderWithdrawals() }
            }
        }
        .animation(CheinMotion.pop, value: session.showOlderWithdrawals)
    }

    private func toneColor(_ tone: L14Tone) -> Color {
        switch tone {
        case .ok: CheinColor.success
        case .warn: CheinColor.warning
        case .err: CheinColor.destructive
        case .mute: CheinColor.textTertiary
        }
    }
}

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
                L14StateBox(
                    system: "tray",
                    title: session.t(L14Copy.noEarnings),
                    detail: session.t(L14Copy.noEarningsDetail),
                    framed: true
                )
            default:
                if session.counterpart == nil {
                    // OD #41: no withdrawal entry without an organiser / merchant to settle with.
                    L14StateBox(
                        system: "person.crop.circle.badge.questionmark",
                        title: session.t(L14CounterpartCopy.noneTitle),
                        detail: session.t(L14CounterpartCopy.noneDetail),
                        primaryTitle: session.t(L14Copy.withdrawHistory),
                        primaryAction: { session.go(CheinLink.to("withdraw-history")) },
                        framed: true
                    )
                } else {
                    balance
                }
            }
        } footer: {
            if (state == "normal" || state == "cs"), let who = session.counterpart {
                L14Footer {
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
        VStack(spacing: CheinRadius.s) {
            CheinRadius.continuous(CheinRadius.card)
                .fill(CheinColor.surface)
                .frame(height: CheinSpace.rowHeight * 2 + CheinRadius.xs)
            CheinRadius.continuous(CheinRadius.s)
                .fill(CheinColor.surface)
                .frame(height: CheinSpace.sectionTop * 4 + CheinSpace.side * 2 + CheinRadius.xs)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.s)
        .modifier(L14FundsShimmer())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(session.t(L14Copy.loadingMore)))
    }

    /// Withdrawals have no live balance read; live shows a dash instead of the sample figures.
    private func sampleMoney(_ value: Double) -> String {
        session.isLive ? "—" : L14Money.full(value)
    }

    private var balance: some View {
        VStack(alignment: .leading, spacing: 0) {
            // `.ob-bal`: 18 pt padding, 6 pt gap, 22 pt radius; split 18 pt apart, 6 pt down.
            VStack(alignment: .leading, spacing: 6) {
                Text(session.t(L14Copy.withdrawable))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l14Wrap()
                Text(sampleMoney(L14Fixture.withdrawable))
                    .font(.chein(.largeTitle, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .monospacedDigit()
                    .l14Wrap()
                HStack(alignment: .top, spacing: 18) {
                    stat(session.t(L14Copy.pendingSettlement), sampleMoney(L14Fixture.pendingSettlement))
                    stat(session.t(L14Copy.totalEarnings), sampleMoney(L14Fixture.lifetimeEarnings))
                }
                .padding(.top, 6)
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                LinearGradient(
                    // `.ob-bal`: 135° rgba(10,132,255,.28) → rgba(94,92,230,.22).
                    colors: [CheinColor.accent.opacity(0.28), CheinColor.swipeMute.opacity(0.22)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                in: CheinRadius.continuous(CheinRadius.card)
            )
            .padding(.horizontal, CheinSpace.side)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text(session.t(L14FundsCopy.earningsBalance)))

            // `.opt-note`: 12 14 padding, 12 pt radius, white 6 %, 13 px, 10 pt gap.
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "info.circle")
                    .font(.chein(.subhead))
                    .symbolRenderingMode(.monochrome)
                    .foregroundStyle(CheinColor.textSecondary)
                    .accessibilityHidden(true)
                offlineNote
                    .foregroundStyle(CheinColor.textPrimary)
                    .l14Wrap()
            }
            .padding(.horizontal, CheinSpace.side - 2)
            .padding(.vertical, CheinRadius.s)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.textPrimary.opacity(0.06), in: CheinRadius.continuous(CheinRadius.s))
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side - 2)

            if let who = session.counterpart {
                Text(session.t(L14CounterpartCopy.section))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l14Wrap()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, CheinSpace.titleToContent)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.bottom, CheinRadius.s)
                    .accessibilityAddTraits(.isHeader)
                L14CounterpartCard(counterpart: who, session: session)
            }

            Text(session.t(L14Copy.howTo))
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
                .l14Wrap()
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, CheinSpace.sectionTop)
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinRadius.s)

            // `.ob-steps div`: 10 0 padding, 12 pt gap; `i` 26 pt / 12 pt radius on white 12 %.
            VStack(alignment: .leading, spacing: 0) {
                step("1", session.t(L14CounterpartCopy.stepOpen(role)), session.t(L14CounterpartCopy.stepOpenDetail))
                step("2", session.t(L14CounterpartCopy.stepAmount(role)), session.t(L14CounterpartCopy.stepAmountDetail(role)))
                step("3", session.t(L14CounterpartCopy.stepOffline(role)), session.t(L14FundsCopy.stepOfflineDetail))
            }
            .padding(.horizontal, CheinSpace.side)

            L14Group {
                L14LinkRow(system: "clock", title: session.t(L14Copy.withdrawHistory)) {
                    session.go(CheinLink.to("withdraw-history"))
                }
                // `.cell.icon + .cell.icon::before`: the rule starts at the label, past the round icon.
                L14Rule(inset: CheinSpace.side + CheinHit.minimum + CheinSpace.side)
                L14LinkRow(system: "info.circle", title: session.t(L14Copy.stageGuide)) {
                    session.present(.stages)
                }
            }
            .padding(.top, CheinSpace.side)
        }
    }

    private static let badge: CGFloat = 26

    private var role: CheinCopy { session.counterpart?.roleCopy ?? CheinCopy(zh: "主理人", en: "organiser") }

    private var offlineNote: Text {
        let base = Font.chein(.footnote)
        let by = session.t(L14FundsCopy.noteBy)
        let who = session.lang == .en ? "the " + role.en.lowercased() : role.zh
        let rest = session.t(L14FundsCopy.noteRest)
        let lead = session.lang == .en ? by + " " : by
        let tail = session.lang == .en ? " " + rest : rest
        return Text(lead).font(base) + Text(who).font(base).bold() + Text(tail).font(base)
    }

    private func stat(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            Text(title)
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .l14Wrap()
            Text(value)
                .font(.chein(.subhead, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .monospacedDigit()
                .l14Wrap()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func step(_ number: String, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: CheinRadius.s) {
            Text(number)
                .font(.chein(.footnote, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: Self.badge, height: Self.badge)
                .background(CheinColor.textPrimary.opacity(0.12), in: CheinRadius.continuous(CheinRadius.s))
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l14Wrap()
                Text(detail)
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                    .l14Wrap()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 10)
        .accessibilityElement(children: .combine)
    }
}

private struct L14FundsRow: View {
    let title: String
    let subtitle: String
    let value: String
    let valueColor: Color
    let meta: String
    var metaColor = L14FundsRow.key
    /// 提现记录 (`.xm-wd-li`): 700 18 amount, 68 pt row, 12 pt padding. Otherwise 积分明细 (`.xm-ph-row`): 700 14, 12 16.
    var history = false
    let action: () -> Void

    /// `#C7C7C7` secondary lines.
    static let key = CheinColor.textPrimary.opacity(0.78)

    var body: some View {
        L14FundsButton(action: action) {
            HStack(alignment: .center, spacing: CheinRadius.s) {
                VStack(alignment: .leading, spacing: history ? 3 : 2) {
                    Text(title)
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textPrimary)
                        .l14Wrap()
                    Text(subtitle)
                        .font(.chein(.caption))
                        .monospacedDigit()
                        .foregroundStyle(Self.key)
                        .l14Wrap()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .trailing, spacing: 2) {
                    Text(value)
                        .font(.chein(history ? .body : .subhead, weight: .bold))
                        .foregroundStyle(valueColor)
                        .monospacedDigit()
                        .l14Wrap(.trailing)
                    Text(meta)
                        .font(.chein(.caption))
                        .foregroundStyle(metaColor)
                        .l14Wrap(.trailing)
                }
                .layoutPriority(1)
            }
            .padding(.horizontal, history ? CheinRadius.s : CheinSpace.side)
            .padding(.vertical, CheinRadius.s)
            .frame(maxWidth: .infinity, minHeight: history ? 68 : CheinHit.minimum, alignment: .leading)
            .contentShape(Rectangle())
        }
    }
}

private struct L14LinkRow: View {
    let system: String
    let title: String
    let action: () -> Void

    var body: some View {
        L14FundsButton(action: action) {
            HStack(alignment: .center, spacing: CheinSpace.side) {
                Image(systemName: system)
                    .font(.chein(.body))
                    .symbolRenderingMode(.monochrome)
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .background(CheinColor.secondaryFill, in: Circle())
                    .accessibilityHidden(true)
                Text(title)
                    .font(.chein(.body, weight: .medium))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l14Wrap()
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
            .padding(.horizontal, CheinSpace.side)
            .contentShape(Rectangle())
        }
    }
}

private struct L14MoreButton: View {
    let title: String
    let busy: Bool
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            guard !busy else { return }
            taps += 1
            action()
        } label: {
            Text(title)
                .font(.chein(.footnote, weight: .medium))
                .foregroundStyle(CheinColor.textPrimary)
                .l14Wrap(.center)
                .padding(.horizontal, CheinSpace.side)
                .frame(minWidth: CheinSpace.rowHeight, minHeight: CheinHit.minimum)
                .background(CheinColor.secondaryFill, in: Capsule())
        }
        .buttonStyle(L14Press())
        .opacity(busy ? 0.6 : 1)
        .frame(maxWidth: .infinity)
        .padding(.top, CheinSpace.side)
        .padding(.horizontal, CheinSpace.side)
        .cheinHaptic(.selection, trigger: taps)
    }
}

private struct L14FundsButton<Label: View>: View {
    let action: () -> Void
    let label: Label
    @State private var taps = 0

    init(action: @escaping () -> Void, @ViewBuilder label: () -> Label) {
        self.action = action
        self.label = label()
    }

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            label
        }
        .buttonStyle(L14Press())
        .cheinHaptic(.selection, trigger: taps)
    }
}

private extension View {
    func l14Wrap(_ align: TextAlignment = .leading) -> some View {
        multilineTextAlignment(align)
            .lineLimit(nil)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// `.xm-ph-card`: #1C1C1E, 1 px white 8 % border, 16 pt radius. `history` = `.xm-wd-card`: #141416, 8 pt padding, rows 4 pt apart.
private struct L14FundsRows<Content: View>: View {
    var history = false
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: history ? 4 : 0) {
            content()
        }
        .padding(history ? CheinRadius.xs : 0)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(history ? CheinColor.textPrimary.opacity(0.04) : CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .overlay {
            if !history {
                CheinRadius.continuous(CheinRadius.m)
                    .strokeBorder(CheinColor.textPrimary.opacity(0.08), lineWidth: 1)
            }
        }
        .clipShape(CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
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
