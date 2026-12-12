import CheinDesign
import SwiftUI

struct L14PointsHistory: View {
    @ObservedObject var session: L14Session

    var body: some View {
        let state = session.route.state
        L14Page(session: session) {
            switch state {
            case "signed-out":
                L14StateBox(system: "person", title: session.t(L14Copy.signInPoints), detail: session.t(L14Copy.syncPoints), primaryTitle: session.t(L14Copy.signIn), primaryAction: { session.go("login") })
            case "loading":
                L14Skeleton()
            case "error":
                L14StateBox(system: "exclamationmark.triangle", title: session.t(L14Copy.pointsLoadFailed), detail: session.t(L14Copy.invoicesLoadDetail), primaryTitle: session.t(L14Copy.retry), primaryAction: { session.setState("normal") })
            case "empty":
                L14StateBox(system: "star.circle", title: session.t(L14Copy.noPoints), detail: session.t(L14Copy.noPointsDetail), primaryTitle: session.t(L14Copy.earnPoints), primaryAction: { session.go("growth") })
            default:
                VStack(alignment: .leading, spacing: 0) {
                    L14Chips(titles: [L14Copy.all, L14Copy.earned, L14Copy.used].map { session.t($0) }, selected: session.pointFilter) { session.pointFilter = $0 }
                    let groups = session.pointGroups()
                    if groups.isEmpty {
                        L14StateBox(
                            system: "star.circle",
                            title: session.t(session.pointFilter == 1 ? L14Copy.noEarned : L14Copy.noUsed),
                            detail: nil
                        )
                        .padding(.top, CheinSpace.side)
                    } else {
                        ForEach(groups) { group in
                            L14SectionTitle(text: session.t(group.month))
                            L14Group {
                                ForEach(group.rows) { row in
                                    pointRow(row)
                                }
                            }
                        }
                    }
                    if session.showOlderPoints {
                        L14EndNote(text: session.t(L14Copy.endOfList))
                    } else {
                        Button { session.loadOlderPoints() } label: {
                            Text(session.t(session.loadingOlderPoints ? L14Copy.loadingMore : L14Copy.loadMore))
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        }
                        .buttonStyle(L14Press())
                        .disabled(session.loadingOlderPoints)
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.top, CheinSpace.side)
                    }
                }
            }
        } footer: {
            EmptyView()
        }
    }

    private func pointRow(_ row: L14Point) -> some View {
        Button {
            session.pickedPointID = row.id
            session.present(.point)
        } label: {
            HStack(alignment: .top, spacing: CheinRadius.s) {
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    Text(session.t(row.reason))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(session.t(row.time))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: CheinRadius.xs)
                VStack(alignment: .trailing, spacing: CheinRadius.xs) {
                    Text(session.deltaText(row.delta))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(row.delta > 0 ? CheinColor.success : CheinColor.textPrimary)
                    Text(session.balanceLabel(row.after))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
            .padding(.horizontal, CheinSpace.side)
            .contentShape(Rectangle())
        }
        .buttonStyle(L14Press())
    }
}

struct L14WithdrawHistory: View {
    @ObservedObject var session: L14Session

    var body: some View {
        let state = session.route.state
        L14Page(session: session) {
            switch state {
            case "signed-out":
                L14StateBox(system: "person", title: session.t(L14Copy.signInWithdrawals), detail: session.t(L14Copy.syncWithdrawals), primaryTitle: session.t(L14Copy.signIn), primaryAction: { session.go("login") })
            case "no-permission":
                L14StateBox(system: "lock", title: session.t(L14Copy.noPermission), detail: session.t(L14Copy.noPermissionDetail), primaryTitle: session.t(L14Copy.retry), primaryAction: { session.setState("normal") })
            case "loading":
                L14Skeleton()
            case "error":
                L14StateBox(system: "exclamationmark.triangle", title: session.t(L14Copy.withdrawalsLoadFailed), detail: session.t(L14Copy.invoicesLoadDetail), primaryTitle: session.t(L14Copy.retry), primaryAction: { session.setState("normal") })
            case "empty":
                L14StateBox(system: "creditcard", title: session.t(L14Copy.noWithdrawals), detail: session.t(L14Copy.noWithdrawalsDetail), primaryTitle: session.t(L14Copy.goWithdraw), primaryAction: { session.go("withdraw-apply") })
            default:
                VStack(alignment: .leading, spacing: 0) {
                    L14Group {
                        ForEach(session.withdrawals()) { item in
                            withdrawRow(item)
                        }
                    }
                    .padding(.top, CheinRadius.xs)
                    if state == "more-error" {
                        L14Banner(title: session.t(L14Copy.moreFailed), actionTitle: session.t(L14Copy.retry), tone: .err) { session.setState("normal") }
                            .padding(.top, CheinSpace.side)
                    } else if session.showOlderWithdrawals {
                        L14EndNote(text: session.t(L14Copy.endOfList))
                    } else {
                        Button { session.loadOlderWithdrawals() } label: {
                            Text(session.t(session.loadingOlderWithdrawals ? L14Copy.loadingMore : L14Copy.loadMore))
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        }
                        .buttonStyle(L14Press())
                        .disabled(session.loadingOlderWithdrawals)
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.top, CheinSpace.side)
                    }
                }
            }
        } footer: {
            EmptyView()
        }
    }

    private func withdrawRow(_ item: L14Withdrawal) -> some View {
        let status = session.withdrawStatus(item.status)
        return Button {
            session.pickedWithdrawID = item.id
            session.present(.withdrawal)
        } label: {
            HStack(alignment: .top, spacing: CheinRadius.s) {
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    Text(session.t(L14Copy.toBank))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(item.time)
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: CheinRadius.xs)
                VStack(alignment: .trailing, spacing: CheinRadius.xs) {
                    Text(L14Money.full(item.amount))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                    Text(session.t(status.0))
                        .font(.chein(.footnote))
                        .foregroundStyle(toneColor(status.1))
                        .multilineTextAlignment(.trailing)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
            .padding(.horizontal, CheinSpace.side)
            .contentShape(Rectangle())
        }
        .buttonStyle(L14Press())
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
                L14StateBox(system: "person", title: session.t(L14Copy.signInEarnings), detail: session.t(L14Copy.signInEarningsDetail), primaryTitle: session.t(L14Copy.signIn), primaryAction: { session.go("login") })
            case "loading":
                L14Skeleton(rows: 3)
            case "error":
                L14StateBox(system: "exclamationmark.triangle", title: session.t(L14Copy.earningsLoadFailed), detail: session.t(L14Copy.invoicesLoadDetail), primaryTitle: session.t(L14Copy.retry), primaryAction: { session.setState("normal") })
            case "empty":
                L14StateBox(system: "tray", title: session.t(L14Copy.noEarnings), detail: session.t(L14Copy.noEarningsDetail))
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
        .onAppear {
            if state == "cs", !session.didOpenCS {
                session.didOpenCS = true
                session.present(.withdrawCS)
            }
        }
    }

    private var balance: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                Text(session.t(L14Copy.withdrawable))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(L14Money.full(L14Fixture.withdrawable))
                    .font(.chein(.largeTitle, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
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

            HStack(alignment: .top, spacing: CheinRadius.s) {
                Image(systemName: "info.circle")
                    .font(.chein(.body))
                    .symbolRenderingMode(.monochrome)
                    .foregroundStyle(CheinColor.textSecondary)
                Text(session.t(L14Copy.offlineNote))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side)

            L14SectionTitle(text: session.t(L14Copy.howTo))
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                step("1", session.t(L14Copy.stepOpen), session.t(L14Copy.stepOpenDetail))
                step("2", session.t(L14Copy.stepAmount), session.t(L14Copy.stepAmountDetail))
                step("3", session.t(L14Copy.stepOffline), session.t(L14Copy.stepOfflineDetail))
            }
            .padding(.horizontal, CheinSpace.side)

            L14Group {
                CheinRow(session.t(L14Copy.withdrawHistory)) { session.go("withdraw-history") }
                CheinRow(session.t(L14Copy.stageGuide)) { session.present(.stages) }
            }
            .padding(.top, CheinSpace.side)
        }
    }

    private func stat(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            Text(title)
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Text(value)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func step(_ number: String, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: CheinRadius.s) {
            Text(number)
                .font(.chein(.footnote, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(CheinColor.secondaryFill, in: Circle())
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                Text(title)
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(detail)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
