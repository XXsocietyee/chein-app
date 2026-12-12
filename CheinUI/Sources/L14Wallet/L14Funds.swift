import CheinDesign
import SwiftUI

// Points history, withdrawal history, and the customer-service withdrawal
// page. zz-opt.js replaces the bank form: balances stay fixtures, and the
// only confirm is the support sheet. There is no in-app payout form.

struct L14PointsHistory: View {
    @ObservedObject var session: L14Session

    var body: some View {
        let state = session.route.state
        L14Page(session: session) {
            switch state {
            case "signed-out":
                L14StateBox(
                    system: "person",
                    title: session.t(L14Copy.signInPoints),
                    detail: session.t(L14Copy.syncPoints),
                    primaryTitle: session.t(L14Copy.signIn),
                    primaryAction: { session.go("login") }
                )
            case "loading":
                L14Skeleton()
            case "error":
                L14StateBox(
                    system: "exclamationmark.triangle",
                    title: session.t(L14Copy.pointsLoadFailed),
                    detail: session.t(L14Copy.invoicesLoadDetail),
                    primaryTitle: session.t(L14Copy.retry),
                    primaryAction: { session.setState("normal") }
                )
            case "empty":
                L14StateBox(
                    system: "seal",
                    title: session.t(L14Copy.noPoints),
                    detail: session.t(L14Copy.noPointsDetail),
                    primaryTitle: session.t(L14Copy.earnPoints),
                    primaryAction: { session.go("growth") }
                )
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
            L14Chips(
                titles: [L14Copy.all, L14Copy.earned, L14Copy.used].map { session.t($0) },
                selected: session.pointFilter
            ) { session.pointFilter = $0 }
            if groups.isEmpty {
                L14StateBox(system: "seal", title: filterEmptyTitle, detail: nil)
                    .padding(.top, CheinSpace.side)
            } else {
                ForEach(groups) { group in
                    L14SectionTitle(text: session.t(group.month))
                    L14Group {
                        ForEach(group.rows) { row in
                            L14FundsRow(
                                title: session.t(row.reason),
                                subtitle: session.t(row.time),
                                value: session.deltaText(row.delta),
                                valueColor: row.delta > 0 ? CheinColor.success : CheinColor.textPrimary,
                                meta: session.balanceLabel(row.after)
                            ) {
                                session.pickedPointID = row.id
                                session.present(.point)
                            }
                        }
                    }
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
                    title: session.t(L14Copy.signInWithdrawals),
                    detail: session.t(L14Copy.syncWithdrawals),
                    primaryTitle: session.t(L14Copy.signIn),
                    primaryAction: { session.go("login") }
                )
            case "no-permission":
                L14StateBox(
                    system: "lock",
                    title: session.t(L14Copy.noPermission),
                    detail: session.t(L14Copy.noPermissionDetail),
                    primaryTitle: session.t(L14Copy.retry),
                    primaryAction: { session.setState("normal") }
                )
            case "loading":
                L14Skeleton()
            case "error":
                L14StateBox(
                    system: "exclamationmark.triangle",
                    title: session.t(L14Copy.withdrawalsLoadFailed),
                    detail: session.t(L14Copy.invoicesLoadDetail),
                    primaryTitle: session.t(L14Copy.retry),
                    primaryAction: { session.setState("normal") }
                )
            case "empty":
                L14StateBox(
                    system: "wallet.pass",
                    title: session.t(L14Copy.noWithdrawals),
                    detail: session.t(L14Copy.noWithdrawalsDetail),
                    primaryTitle: session.t(L14Copy.goWithdraw),
                    primaryAction: { session.go("withdraw-apply") }
                )
            default:
                history(state)
            }
        } footer: {
            EmptyView()
        }
    }

    private func history(_ state: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            L14Group {
                ForEach(session.withdrawals()) { item in
                    let status = session.withdrawStatus(item.status)
                    L14FundsRow(
                        title: session.t(L14Copy.toBank),
                        subtitle: item.time,
                        value: L14Money.full(item.amount),
                        valueColor: CheinColor.textPrimary,
                        meta: session.t(status.0),
                        metaColor: toneColor(status.1)
                    ) {
                        session.pickedWithdrawID = item.id
                        session.present(.withdrawal)
                    }
                }
            }
            .padding(.top, CheinRadius.xs)
            if state == "more-error" {
                L14Banner(
                    title: session.t(L14Copy.moreFailed),
                    actionTitle: session.t(L14Copy.retry),
                    tone: .err
                ) { session.setState("normal") }
                .padding(.top, CheinSpace.side)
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
                    primaryTitle: session.t(L14Copy.signIn),
                    primaryAction: { session.go("login") }
                )
            case "loading":
                loading
            case "error":
                L14StateBox(
                    system: "exclamationmark.triangle",
                    title: session.t(L14Copy.earningsLoadFailed),
                    detail: session.t(L14Copy.invoicesLoadDetail),
                    primaryTitle: session.t(L14Copy.retry),
                    primaryAction: { session.setState("normal") }
                )
            case "empty":
                L14StateBox(
                    system: "tray",
                    title: session.t(L14Copy.noEarnings),
                    detail: session.t(L14Copy.noEarningsDetail)
                )
            default:
                balance
            }
        } footer: {
            if state == "normal" || state == "cs" {
                L14Footer {
                    CheinButton(session.t(L14Copy.contactToWithdraw)) { session.present(.withdrawCS) }
                }
            }
        }
        .task(id: state) {
            guard state == "cs" else { return }
            try? await Task.sleep(nanoseconds: 350_000_000)
            guard !Task.isCancelled else { return }
            guard session.route.pageID == "withdraw-apply", session.route.state == "cs" else { return }
            guard session.sheet != .withdrawCS else { return }
            session.present(.withdrawCS)
        }
    }

    private var loading: some View {
        VStack(spacing: CheinSpace.cardGap) {
            CheinRadius.continuous(CheinRadius.card)
                .fill(CheinColor.surface)
                .frame(height: CheinSpace.rowHeight * 2)
            CheinRadius.continuous(CheinRadius.card)
                .fill(CheinColor.surface)
                .frame(height: CheinSpace.sectionTop * 5)
        }
        .padding(.horizontal, CheinSpace.side)
        .accessibilityLabel(Text(session.t(L14Copy.loadingMore)))
    }

    private var balance: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                Text(session.t(L14Copy.withdrawable))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l14Wrap()
                Text(L14Money.full(L14Fixture.withdrawable))
                    .font(.chein(.largeTitle, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .monospacedDigit()
                    .l14Wrap()
                HStack(alignment: .top, spacing: CheinSpace.side) {
                    stat(session.t(L14Copy.pendingSettlement), L14Money.full(L14Fixture.pendingSettlement))
                    stat(session.t(L14Copy.totalEarnings), L14Money.full(L14Fixture.lifetimeEarnings))
                }
                .padding(.top, CheinRadius.xs)
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .padding(.horizontal, CheinSpace.side)
            .accessibilityElement(children: .combine)

            HStack(alignment: .top, spacing: CheinRadius.s) {
                Image(systemName: "info.circle")
                    .font(.chein(.body))
                    .symbolRenderingMode(.monochrome)
                    .foregroundStyle(CheinColor.textSecondary)
                    .accessibilityHidden(true)
                offlineNote
                    .foregroundStyle(CheinColor.textPrimary)
                    .l14Wrap()
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side)

            Text(session.t(L14Copy.howTo))
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
                .l14Wrap()
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, CheinSpace.sectionTop)
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinRadius.s)

            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                step("1", session.t(L14Copy.stepOpen), session.t(L14Copy.stepOpenDetail))
                step("2", session.t(L14Copy.stepAmount), session.t(L14Copy.stepAmountDetail))
                step("3", session.t(L14Copy.stepOffline), session.t(L14Copy.stepOfflineDetail))
            }
            .padding(.horizontal, CheinSpace.side)

            L14Group {
                L14LinkRow(system: "clock", title: session.t(L14Copy.withdrawHistory)) {
                    session.go("withdraw-history")
                }
                L14LinkRow(system: "info.circle", title: session.t(L14Copy.stageGuide)) {
                    session.present(.stages)
                }
            }
            .padding(.top, CheinSpace.side)
        }
    }

    private var offlineNote: Text {
        let full = session.t(L14Copy.offlineNote)
        let mark = session.lang == .en ? "platform support" : "平台客服"
        let base = Font.chein(.footnote)
        guard let range = full.range(of: mark) else { return Text(full).font(base) }
        let before = String(full[..<range.lowerBound])
        let mid = String(full[range])
        let after = String(full[range.upperBound...])
        return Text(before).font(base) + Text(mid).font(base).bold() + Text(after).font(base)
    }

    private func stat(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            Text(title)
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .l14Wrap()
            Text(value)
                .font(.chein(.subhead, weight: .semibold))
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
                .frame(width: CheinRadius.l, height: CheinRadius.l)
                .background(CheinColor.secondaryFill, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                Text(title)
                    .font(.chein(.body, weight: .medium))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l14Wrap()
                Text(detail)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textTertiary)
                    .l14Wrap()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct L14FundsRow: View {
    let title: String
    let subtitle: String
    let value: String
    let valueColor: Color
    let meta: String
    var metaColor = CheinColor.textTertiary
    let action: () -> Void

    var body: some View {
        L14FundsButton(action: action) {
            HStack(alignment: .top, spacing: CheinRadius.s) {
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    Text(title)
                        .font(.chein(.body, weight: .medium))
                        .foregroundStyle(CheinColor.textPrimary)
                        .l14Wrap()
                    Text(subtitle)
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textTertiary)
                        .l14Wrap()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .trailing, spacing: CheinRadius.xs) {
                    Text(value)
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(valueColor)
                        .monospacedDigit()
                        .l14Wrap(.trailing)
                    Text(meta)
                        .font(.chein(.footnote))
                        .foregroundStyle(metaColor)
                        .l14Wrap(.trailing)
                }
                .frame(width: CheinSpace.rowHeight * 2 + CheinSpace.side, alignment: .trailing)
            }
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinRadius.s)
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
            HStack(alignment: .center, spacing: CheinRadius.s) {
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
