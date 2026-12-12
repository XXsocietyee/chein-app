import CheinDesign
import SwiftUI

// Points history, withdrawal history, and the customer-service withdrawal
// page. zz-opt.js replaces the bank form: balances stay fixtures, and the
// only confirm is the support sheet. There is no in-app payout form.

struct L14PointsHistory: View {
    @ObservedObject var session: L14Session
    @State private var covers: [L14FundsCover] = []

    var body: some View {
        let state = session.route.state
        L14Page(session: session) {
            switch state {
            case "signed-out":
                L14StateBox(
                    system: "person",
                    title: session.t(L14FundsCopy.signInPoints),
                    detail: session.t(L14FundsCopy.syncPoints),
                    primaryTitle: session.t(L14FundsCopy.signIn),
                    primaryAction: { session.go(CheinLink.to("login")) }
                )
            case "loading":
                L14FundsListSkeleton(label: session.t(L14Copy.loadingMore))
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
                    system: "yensign.circle",
                    title: session.t(L14Copy.noPoints),
                    detail: session.t(L14Copy.noPointsDetail),
                    primaryTitle: session.t(L14Copy.earnPoints),
                    primaryAction: { session.go(CheinLink.to("growth")) }
                )
            case "normal":
                ledger
            default:
                ledger
            }
        } footer: {
            EmptyView()
        }
        .l14FundsMotion(session: session, covers: $covers)
    }

    private var ledger: some View {
        let groups = session.pointGroups()
        return VStack(alignment: .leading, spacing: 0) {
            L14FundsSegment(
                titles: [L14Copy.all, L14Copy.earned, L14Copy.used].map { session.t($0) },
                selected: session.pointFilter
            ) { session.pointFilter = $0 }
            if groups.isEmpty {
                L14StateBox(system: "yensign.circle", title: filterEmptyTitle, detail: nil)
                    .padding(.top, CheinSpace.side)
            } else {
                ForEach(groups) { group in
                    L14SectionTitle(text: session.t(group.month))
                    L14FundsRows {
                        ForEach(Array(group.rows.enumerated()), id: \.element.id) { index, row in
                            if index > 0 {
                                Divider().padding(.leading, CheinSpace.side)
                            }
                            L14FundsRow(
                                title: session.t(L14FundsCopy.reason(row)),
                                subtitle: session.t(row.time),
                                value: session.deltaText(row.delta),
                                valueColor: row.delta > 0 ? CheinColor.success : CheinColor.textPrimary,
                                meta: session.balanceLabel(row.after)
                            ) {
                                session.pickedPointID = row.id
                                L14FundsCover.present($covers, .point(row.id))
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
    @State private var covers: [L14FundsCover] = []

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
                    primaryAction: { session.go(CheinLink.to("login")) }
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
                L14FundsListSkeleton(label: session.t(L14Copy.loadingMore))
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
                    system: "wallet",
                    title: session.t(L14Copy.noWithdrawals),
                    detail: session.t(L14Copy.noWithdrawalsDetail),
                    primaryTitle: session.t(L14Copy.goWithdraw),
                    primaryAction: { session.go(CheinLink.to("withdraw-apply")) }
                )
            case "normal", "more-error":
                history(state)
            default:
                history(state)
            }
        } footer: {
            EmptyView()
        }
        .l14FundsMotion(session: session, covers: $covers)
    }

    private func history(_ state: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            L14FundsRows {
                ForEach(Array(session.withdrawals().enumerated()), id: \.element.id) { index, item in
                    if index > 0 {
                        Divider().padding(.leading, CheinSpace.side)
                    }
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
                        L14FundsCover.present($covers, .withdrawal(item.id))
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
    @State private var covers: [L14FundsCover] = []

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
                    primaryAction: { session.go(CheinLink.to("login")) }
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
            case "normal", "cs":
                balance
            default:
                balance
            }
        } footer: {
            if state == "normal" || state == "cs" {
                L14Footer {
                    CheinButton(session.t(L14Copy.contactToWithdraw)) {
                        L14FundsCover.present($covers, .withdrawCS)
                    }
                }
            }
        }
        .task(id: state) {
            guard state == "cs" else { return }
            try? await Task.sleep(nanoseconds: 350_000_000)
            guard !Task.isCancelled else { return }
            guard session.route.pageID == "withdraw-apply", session.route.state == "cs" else { return }
            L14FundsCover.present($covers, .withdrawCS)
        }
        .l14FundsMotion(session: session, covers: $covers)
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
            .background(
                LinearGradient(
                    colors: [CheinColor.accent.opacity(0.28), CheinColor.accent.opacity(0.22)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                in: CheinRadius.continuous(CheinRadius.card)
            )
            .padding(.horizontal, CheinSpace.side)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text(session.t(L14FundsCopy.earningsBalance)))

            HStack(alignment: .top, spacing: CheinRadius.s) {
                Image(systemName: "info.circle")
                    .font(.chein(.subhead))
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

            VStack(alignment: .leading, spacing: CheinSpace.side) {
                step("1", session.t(L14Copy.stepOpen), session.t(L14FundsCopy.stepOpenDetail))
                step("2", session.t(L14Copy.stepAmount), session.t(L14Copy.stepAmountDetail))
                step("3", session.t(L14Copy.stepOffline), session.t(L14FundsCopy.stepOfflineDetail))
            }
            .padding(.horizontal, CheinSpace.side)

            L14Group {
                L14LinkRow(system: "clock", title: session.t(L14Copy.withdrawHistory)) {
                    session.go(CheinLink.to("withdraw-history"))
                }
                L14LinkRow(system: "info.circle", title: session.t(L14Copy.stageGuide)) {
                    L14FundsCover.present($covers, .stages)
                }
            }
            .padding(.top, CheinSpace.side)
        }
    }

    private var offlineNote: Text {
        let base = Font.chein(.footnote)
        let by = session.t(L14FundsCopy.noteBy)
        let who = session.t(L14FundsCopy.noteWho)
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
                .frame(width: CheinRadius.l, height: CheinRadius.l)
                .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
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
            HStack(alignment: .center, spacing: CheinRadius.s) {
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    Text(title)
                        .font(.chein(.subhead, weight: .medium))
                        .foregroundStyle(CheinColor.textPrimary)
                        .l14Wrap()
                    Text(subtitle)
                        .font(.chein(.caption))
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
                        .font(.chein(.caption))
                        .foregroundStyle(metaColor)
                        .l14Wrap(.trailing)
                }
                .layoutPriority(1)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinRadius.s)
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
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

private struct L14FundsRows<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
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

private struct L14FundsSegment: View {
    let titles: [String]
    let selected: Int
    let onSelect: (Int) -> Void
    @State private var taps = 0

    var body: some View {
        HStack(spacing: 0) {
            ForEach(titles.indices, id: \.self) { index in
                let on = selected == index
                Button {
                    taps += 1
                    onSelect(index)
                } label: {
                    Text(titles[index])
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(on ? CheinColor.primaryText : CheinColor.textSecondary)
                        .l14Wrap(.center)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .padding(.horizontal, CheinRadius.xs)
                        .background {
                            if on {
                                Capsule().fill(CheinColor.primaryFill)
                            }
                        }
                }
                .buttonStyle(L14Press())
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .background(CheinColor.surface, in: Capsule())
        .padding(.horizontal, CheinSpace.side)
        .animation(CheinMotion.glass, value: selected)
        .cheinHaptic(.selection, trigger: taps)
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
    static let stepOpenDetail = CheinCopy(zh: "在「城瘾客服」里说明要提现", en: #"Say you want to withdraw in "Chein Support""#)
    static let stepOfflineDetail = CheinCopy(zh: "处理进度可在「提现记录」查看", en: #"Track progress in "Withdrawal history""#)
    static let complaintProgress = CheinCopy(zh: "提交后可在「我的投诉」查看进度", en: #"Track progress in "My complaints" after submitting"#)
    static let adjustHeight = CheinCopy(zh: "调整高度", en: "Adjust height")
    static let noteBy = CheinCopy(zh: "提现由", en: "Withdrawals are handled by")
    static let noteWho = CheinCopy(zh: "平台客服", en: "Platform support")
    static let noteRest = CheinCopy(zh: "线下处理，不在 App 内提交，也不需要填写银行卡。", en: "Handled offline, not submitted in the app, and no bank card needed.")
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

private enum L14FundsCover: Equatable, Identifiable {
    case point(String)
    case withdrawal(String)
    case stages
    case withdrawCS
    case support
    case call

    var id: String {
        switch self {
        case .point(let id): return "prow-\(id)"
        case .withdrawal(let id): return "wd-\(id)"
        case .stages: return "stages"
        case .withdrawCS: return "wd-cs"
        case .support: return "cs"
        case .call: return "call"
        }
    }

    var isDialog: Bool {
        if case .call = self { return true }
        return false
    }

    static func present(_ stack: Binding<[L14FundsCover]>, _ cover: L14FundsCover) {
        guard !stack.wrappedValue.contains(cover) else { return }
        let motion: Animation = cover.isDialog ? CheinMotion.pop : CheinMotion.sheet
        withAnimation(motion) { stack.wrappedValue.append(cover) }
    }
}

private extension View {
    func l14FundsMotion(session: L14Session, covers: Binding<[L14FundsCover]>) -> some View {
        modifier(L14FundsMotion(session: session, covers: covers))
    }
}

private struct L14FundsMotion: ViewModifier {
    @ObservedObject var session: L14Session
    @Binding var covers: [L14FundsCover]
    @State private var width: CGFloat = 0
    @State private var x: CGFloat = 0
    @State private var arrived = false
    @State private var tracking = false

    func body(content: Content) -> some View {
        content
            .opacity(width == 0 ? 0 : 1)
            .offset(x: x + (arrived ? 0 : width))
            .background {
                GeometryReader { geo in
                    Color.clear
                        .onAppear { width = geo.size.width }
                        .onChange(of: geo.size.width) { _, next in width = next }
                }
            }
            .simultaneousGesture(swipe)
            .onChange(of: width) { _, next in
                guard next > 0, !arrived else { return }
                withAnimation(CheinMotion.push) { arrived = true }
            }
            .overlay {
                L14FundsDeck(session: session, stack: $covers)
            }
    }

    private var swipe: some Gesture {
        DragGesture(minimumDistance: CheinRadius.xs, coordinateSpace: .local)
            .onChanged { value in
                guard covers.isEmpty else { return }
                guard value.startLocation.x <= CheinSpace.titleToContent else { return }
                guard abs(value.translation.width) > abs(value.translation.height) else { return }
                tracking = true
                let raw = value.translation.width
                x = raw < 0 ? raw / 3 : max(0, raw)
            }
            .onEnded { value in
                guard tracking else { return }
                tracking = false
                let projected = value.predictedEndTranslation.width
                let go = session.routes.count > 1 && projected > width * 0.5
                if go {
                    session.chime(.light)
                    withAnimation(CheinMotion.swipeBackFinish) { x = width }
                    session.back()
                } else {
                    session.chime(.selection)
                    withAnimation(CheinMotion.swipeBackCancel) { x = 0 }
                }
            }
    }
}

private struct L14FundsDeck: View {
    @ObservedObject var session: L14Session
    @Binding var stack: [L14FundsCover]
    @State private var drag: CGFloat = 0
    @State private var scrim: CGFloat = 0
    @State private var dragging = false
    @State private var sheetHeight: CGFloat = 1
    @State private var dialogGlass = false

    var body: some View {
        GeometryReader { geo in
            let lastSheet = stack.lastIndex { !$0.isDialog }
            ZStack {
                CheinColor.settingsGround
                    .opacity(0.5 * scrim)
                    .ignoresSafeArea()
                    .onTapGesture { closeTop() }
                ZStack(alignment: .bottom) {
                    ForEach(Array(stack.enumerated()), id: \.element.id) { index, cover in
                        if !cover.isDialog {
                            let covered = stack.dropFirst(index + 1).contains { !$0.isDialog }
                            panel(cover, travel: geo.size.height, interactive: index == lastSheet, covered: covered)
                                .transition(.move(edge: .bottom))
                        }
                    }
                }
                if stack.last?.isDialog == true {
                    callDialog
                        .opacity(dialogGlass ? 1 : 0.6)
                        .onAppear { withAnimation(CheinMotion.glass) { dialogGlass = true } }
                        .onDisappear { dialogGlass = false }
                        .transition(.scale(scale: 1.08).combined(with: .opacity))
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .ignoresSafeArea()
        .allowsHitTesting(!stack.isEmpty)
        .onChange(of: stack.count) { _, count in
            guard !dragging else { return }
            let motion: Animation = stack.last?.isDialog == true ? CheinMotion.pop : CheinMotion.sheet
            withAnimation(motion) { scrim = count == 0 ? 0 : 1 }
        }
    }

    private func panel(_ cover: L14FundsCover, travel: CGFloat, interactive: Bool, covered: Bool) -> some View {
        L14FundsPanel(
            title: title(cover),
            grab: session.t(L14FundsCopy.adjustHeight),
            offset: interactive ? drag : 0,
            covered: covered,
            interactive: interactive,
            maxHeight: travel * 0.62,
            onChanged: { value in
                guard interactive else { return }
                dragging = true
                let raw = value.translation.height
                let dy: CGFloat = raw < 0 ? -CGFloat(pow(Double(-raw), 0.7)) : raw
                drag = dy
                let span = max(sheetHeight, 1)
                scrim = max(0, 1 - max(0, dy) / span)
            },
            onEnded: { value in
                guard interactive else { return }
                finishDrag(value, travel: travel)
            },
            onHeight: { next in
                if interactive { sheetHeight = next }
            }
        ) {
            sheetBody(cover)
        }
    }

    @ViewBuilder
    private func sheetBody(_ cover: L14FundsCover) -> some View {
        switch cover {
        case .point(let id):
            pointBody(id)
        case .withdrawal(let id):
            withdrawalBody(id)
        case .stages:
            stagesBody
        case .withdrawCS:
            withdrawCSBody
        case .support:
            supportBody
        case .call:
            EmptyView()
        }
    }

    private func title(_ cover: L14FundsCover) -> String {
        switch cover {
        case .point: session.t(L14Copy.pointDetail)
        case .withdrawal: session.t(L14Copy.withdrawDetail)
        case .stages: session.t(L14Copy.stageGuide)
        case .withdrawCS: session.t(L14Copy.contactPlatform)
        case .support: session.t(L14Copy.contactSupport)
        case .call: ""
        }
    }

    private func finishDrag(_ value: DragGesture.Value, travel: CGFloat) {
        dragging = false
        let span = max(sheetHeight, 1)
        if value.predictedEndTranslation.height > span * 0.5 {
            session.chime(.light)
            withAnimation(CheinMotion.sheet) {
                drag = max(span, travel)
                scrim = stack.count > 1 ? 1 : 0
            } completion: {
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    if !stack.isEmpty { stack.removeLast() }
                    drag = 0
                }
            }
        } else {
            session.chime(.selection)
            withAnimation(CheinMotion.sheet) {
                drag = 0
                scrim = 1
            }
        }
    }

    private func closeTop() {
        guard let top = stack.last else { return }
        let motion: Animation = top.isDialog ? CheinMotion.pop : CheinMotion.sheet
        session.chime(.light)
        withAnimation(motion) {
            stack.removeLast()
            drag = 0
            scrim = stack.isEmpty ? 0 : 1
        }
    }

    private func open(_ cover: L14FundsCover) {
        L14FundsCover.present($stack, cover)
    }

    private func leave(_ pageID: String) {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) { stack.removeAll() }
        withAnimation(CheinMotion.push) { session.go(CheinLink.to(pageID)) }
    }

    @ViewBuilder
    private func pointBody(_ id: String) -> some View {
        let rows = L14Fixture.recentPoints.flatMap(\.rows) + L14Fixture.olderPoints.rows
        if let point = rows.first(where: { $0.id == id }) {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L14FundsRows {
                    kv(session.t(L14Copy.reason), session.t(L14FundsCopy.reason(point)), CheinColor.textPrimary)
                    Divider().padding(.leading, CheinSpace.side)
                    kv(session.t(L14Copy.time), session.t(point.time), CheinColor.textPrimary)
                    Divider().padding(.leading, CheinSpace.side)
                    kv(session.t(L14Copy.change), session.deltaText(point.delta), point.delta > 0 ? CheinColor.success : CheinColor.textPrimary)
                    Divider().padding(.leading, CheinSpace.side)
                    kv(session.t(L14Copy.balanceAfter), "\(point.after)", CheinColor.textPrimary)
                }
                switch point.link {
                case .order:
                    CheinButton(session.t(L14Copy.viewOrder), kind: .secondary) { leave("order-detail") }
                case .coupon:
                    CheinButton(session.t(L14Copy.viewRedeem), kind: .secondary) { leave("coupon-wallet") }
                case .dismiss:
                    CheinButton(session.t(L14Copy.ok), kind: .secondary) { closeTop() }
                }
            }
        }
    }

    @ViewBuilder
    private func withdrawalBody(_ id: String) -> some View {
        let all = L14Fixture.withdrawals + L14Fixture.olderWithdrawals
        let item = all.first { $0.id == id } ?? L14Fixture.withdrawals[0]
        let status = session.withdrawStatus(item.status)
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            VStack(spacing: CheinRadius.xs) {
                Text(L14Money.full(item.amount))
                    .font(.chein(.title1, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                Text(session.t(status.0))
                    .font(.chein(.subhead))
                    .foregroundStyle(tone(status.1))
                    .multilineTextAlignment(.center)
                    .l14Wrap(.center)
            }
            .frame(maxWidth: .infinity)
            HStack(alignment: .top, spacing: CheinRadius.xs) {
                ForEach(Array(session.withdrawStages(item.status).enumerated()), id: \.offset) { _, stage in
                    Text(session.t(stage.0))
                        .font(.chein(.caption, weight: stage.1 ? .semibold : .regular))
                        .foregroundStyle(stage.1 ? CheinColor.textPrimary : CheinColor.textTertiary)
                        .multilineTextAlignment(.center)
                        .l14Wrap(.center)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                }
            }
            L14FundsRows {
                kv(session.t(L14Copy.bankCard), session.t(L14Copy.bankValue), CheinColor.textPrimary)
                Divider().padding(.leading, CheinSpace.side)
                kv(session.t(L14Copy.fee), session.t(L14Copy.feeValue), CheinColor.textPrimary)
                Divider().padding(.leading, CheinSpace.side)
                kv(session.t(L14Copy.appliedAt), item.time, CheinColor.textPrimary)
                Divider().padding(.leading, CheinSpace.side)
                L14KV(key: session.t(L14Copy.serial), value: session.serial(for: item.id), showsCopy: true) {
                    session.copyText(session.serial(for: item.id), outcome: L14Copy.serialCopied)
                }
            }
            if item.status == 2 {
                Text(session.t(L14Copy.failReason))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l14Wrap()
            }
            if item.status == 2 {
                CheinButton(session.t(L14Copy.withdrawAgain)) { leave("withdraw-apply") }
            }
            CheinButton(session.t(L14Copy.questionWithdraw), kind: .secondary) { open(.support) }
        }
    }

    private var stagesBody: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            stage(session.t(L14Copy.pendingSettlement), session.t(L14Copy.stagePendingBody))
            stage(session.t(L14Copy.ready), session.t(L14Copy.stageReadyBody))
            stage(session.t(L14Copy.withdrawing), session.t(L14Copy.stageMovingBody))
            stage(session.t(L14Copy.received), session.t(L14Copy.stageDoneBody))
            CheinButton(session.t(L14Copy.gotIt)) { closeTop() }
        }
    }

    private var withdrawCSBody: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            (Text(session.t(L14Copy.confirmInChat) + " ")
                + Text(session.t(L14Copy.noDirectPay)).bold()
                + Text(" " + session.t(L14Copy.supportOffline)))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
                .l14Wrap()
            CheinButton(session.t(L14Copy.openChat)) { leave("channel-chat") }
            CheinButton(session.t(L14Copy.gotIt), kind: .secondary) { closeTop() }
        }
    }

    private var supportBody: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            option("bubble.left", session.t(L14Copy.liveSupport), session.t(L14Copy.liveSupportDetail)) {
                leave("channel-chat")
            }
            option("phone", session.t(L14Copy.phoneSupport), session.t(L14Copy.phoneNumber)) {
                open(.call)
            }
            option("pencil", session.t(L14Copy.feedback), session.t(L14FundsCopy.complaintProgress)) {
                leave("complaint")
            }
        }
    }

    private var callDialog: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            Text(session.t(L14Copy.callAsk))
                .font(.chein(.title3, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .l14Wrap(.center)
                .frame(maxWidth: .infinity)
            Text(session.t(L14Copy.callDetail))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
                .multilineTextAlignment(.center)
                .l14Wrap(.center)
                .frame(maxWidth: .infinity)
            HStack(spacing: CheinRadius.s) {
                CheinButton(session.t(L14Copy.call)) {
                    closeTop()
                    session.placeCall()
                }
                CheinButton(session.t(L14Copy.cancel), kind: .secondary) { closeTop() }
            }
        }
        .padding(CheinSpace.titleToContent)
        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.sheet))
        .padding(.horizontal, CheinSpace.side)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }

    private func kv(_ key: String, _ value: String, _ color: Color) -> some View {
        L14KV(key: key, value: value, valueColor: color)
    }

    private func stage(_ title: String, _ body: String) -> some View {
        (Text(title).bold().foregroundStyle(CheinColor.textPrimary)
            + Text(" · " + body).foregroundStyle(CheinColor.textSecondary))
            .font(.chein(.body))
            .l14Wrap()
    }

    private func option(_ system: String, _ title: String, _ detail: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(alignment: .center, spacing: CheinRadius.s) {
                Image(systemName: system)
                    .font(.chein(.body))
                    .symbolRenderingMode(.monochrome)
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .background(CheinColor.secondaryFill, in: Circle())
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    Text(title)
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .l14Wrap()
                    Text(detail)
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .l14Wrap()
                }
                Spacer(minLength: CheinRadius.xs)
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            .frame(minHeight: CheinSpace.rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(L14Press())
    }

    private func tone(_ tone: L14Tone) -> Color {
        switch tone {
        case .ok: CheinColor.success
        case .warn: CheinColor.warning
        case .err: CheinColor.destructive
        case .mute: CheinColor.textTertiary
        }
    }
}

private struct L14FundsPanel<Content: View>: View {
    let title: String
    let grab: String
    let offset: CGFloat
    let covered: Bool
    let interactive: Bool
    let maxHeight: CGFloat
    let onChanged: (DragGesture.Value) -> Void
    let onEnded: (DragGesture.Value) -> Void
    let onHeight: (CGFloat) -> Void
    @ViewBuilder var content: () -> Content
    @State private var glass = false
    @State private var contentHeight: CGFloat = 0

    private var contentLimit: CGFloat {
        let cap = max(maxHeight - CheinSpace.rowHeight, CheinHit.minimum)
        if contentHeight <= 0 { return cap }
        return min(contentHeight, cap)
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: CheinRadius.s) {
                Capsule()
                    .fill(CheinColor.textPrimary.opacity(0.3))
                    .frame(width: CheinSpace.sectionTop, height: CheinRadius.xs / 2)
                    .accessibilityLabel(grab)
                Text(title)
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .l14Wrap(.center)
                    .frame(maxWidth: .infinity)
            }
            .padding(.top, CheinRadius.xs)
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinRadius.s)
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
            .gesture(headerDrag)
            ScrollView {
                content()
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.bottom, CheinSpace.titleToContent)
                    .background {
                        GeometryReader { geo in
                            Color.clear.preference(key: L14FundsHeightKey.self, value: geo.size.height)
                        }
                    }
            }
            .frame(height: contentLimit)
            .onPreferenceChange(L14FundsHeightKey.self) { next in
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) { contentHeight = next }
            }
        }
        .opacity(glass ? 1 : 0.6)
        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.sheet))
        .padding(.horizontal, CheinRadius.xs)
        .padding(.bottom, CheinRadius.xs)
        .frame(maxWidth: .infinity, maxHeight: maxHeight, alignment: .bottom)
        .scaleEffect(covered ? 0.92 : 1, anchor: .bottom)
        .offset(y: (covered ? CheinRadius.xs : 0) + offset)
        .allowsHitTesting(interactive)
        .background {
            GeometryReader { geo in
                Color.clear
                    .onAppear { onHeight(geo.size.height) }
                    .onChange(of: geo.size.height) { _, next in onHeight(next) }
            }
        }
        .onAppear {
            withAnimation(CheinMotion.glass) { glass = true }
        }
    }

    private var headerDrag: some Gesture {
        DragGesture(minimumDistance: 1, coordinateSpace: .global)
            .onChanged { if interactive { onChanged($0) } }
            .onEnded { if interactive { onEnded($0) } }
    }
}

private struct L14FundsHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}
