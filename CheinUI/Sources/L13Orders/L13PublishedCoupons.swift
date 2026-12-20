import SwiftUI
import CheinDesign
import CheinRoute

private struct L13PublishedCoupon: Identifiable {
    let id: String
    let name: CheinCopy
    let type: CheinCopy
    let status: CheinCopy
    let danger: Bool
    let desc: CheinCopy
    let validity: CheinCopy
    let got: Int
    let total: Int
    let code: String?
    let canStop: Bool

    var remaining: Int { max(total - got, 0) }
    var showsBadge: Bool { status.zh != L13Copy.batchInProgress.zh }

    func stopped() -> L13PublishedCoupon {
        L13PublishedCoupon(
            id: id,
            name: name,
            type: type,
            status: L13Copy.issuingStopped,
            danger: true,
            desc: desc,
            validity: validity,
            got: got,
            total: total,
            code: code,
            canStop: false
        )
    }
}

private enum L13PublishedSamples {
    static let rows: [L13PublishedCoupon] = [
        L13PublishedCoupon(
            id: "c1",
            name: L13Copy.visitOff,
            type: L13Copy.spendSave,
            status: L13Copy.batchInProgress,
            danger: false,
            desc: L13Copy.noDescription,
            validity: L13Copy.visitRange,
            got: 18,
            total: 50,
            code: "CY-BATCH-8816",
            canStop: true
        ),
        L13PublishedCoupon(
            id: "c2",
            name: L13Copy.coffeeCoupon,
            type: L13Copy.exchangeCoupon,
            status: L13Copy.batchEnded,
            danger: false,
            desc: L13Copy.noDescription,
            validity: L13Copy.coffeeRange,
            got: 40,
            total: 40,
            code: nil,
            canStop: false
        ),
        L13PublishedCoupon(
            id: "c3",
            name: L13Copy.newCustomerOff,
            type: L13Copy.spendSave,
            status: L13Copy.batchVoided,
            danger: true,
            desc: L13Copy.platformVoided,
            validity: L13Copy.newCustomerRange,
            got: 6,
            total: 20,
            code: "CY-BATCH-7702",
            canStop: false
        )
    ]
}

struct L13PublishedCouponsView: View {
    let state: String
    @EnvironmentObject private var session: L13Session
    @Environment(\.cheinLang) private var lang
    @State private var phase: String
    @State private var issuedStopped: Bool
    @State private var openID: String?
    @State private var announcedStop = false

    init(state: String) {
        self.state = state
        _phase = State(initialValue: state)
        _issuedStopped = State(initialValue: state == "stopped")
    }

    private var rows: [L13PublishedCoupon] {
        guard CheinData.samplesAllowed else { return [] }
        return L13PublishedSamples.rows.map { coupon in
            guard issuedStopped, coupon.id == "c1" else { return coupon }
            return coupon.stopped()
        }
    }

    private var openCoupon: L13PublishedCoupon? {
        guard let openID else { return nil }
        return rows.first { $0.id == openID }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                L13LargeTitle(copy: L13Copy.coupons)
                content
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .modifier(L13Chrome(title: L13Copy.coupons, showsHeading: false))
        .modifier(L13EdgeBack(blocked: openID != nil))
        .overlay { sheetLayer }
        .onAppear(perform: openEntry)
    }

    @ViewBuilder
    private var content: some View {
        switch phase {
        case "loading":
            skeleton
        case "signed-out":
            L13StatusBlock(title: L13Copy.couponLoadFailed, detail: L13Copy.logInFirst, symbol: "person", actionTitle: L13Copy.wechatSignIn) {
                session.go(CheinLink.to("login"))
            }
        case "denied":
            L13StatusBlock(title: L13Copy.couponRoleBlocked, symbol: "lock", actionTitle: L13Copy.viewMyCoupons) {
                session.go(CheinLink.to("coupon-wallet"))
            }
        case "denied-merchant":
            L13StatusBlock(title: L13Copy.couponRoleBlocked, symbol: "lock", actionTitle: L13Copy.back) {
                session.back()
            }
        case "error":
            L13StatusBlock(title: L13Copy.couponLoadFailed, detail: L13Copy.couponNetwork, symbol: "exclamationmark.triangle")
        case "bad-response":
            L13StatusBlock(title: L13Copy.couponLoadFailed, detail: L13Copy.couponBadResponse, symbol: "exclamationmark.triangle")
        case "empty":
            L13StatusBlock(title: L13Copy.noPublishedCoupons, symbol: "gift")
        default:
            if rows.isEmpty {
                L13StatusBlock(title: L13Copy.noPublishedCoupons, symbol: "gift")
            } else {
                list
            }
        }
    }

    private var skeleton: some View {
        VStack(spacing: CheinRadius.s) {
            ForEach(0..<3, id: \.self) { _ in
                RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous)
                    .fill(CheinColor.surface)
                    .frame(height: CheinSpace.rowHeight * 3)
                    .l13Shimmer(radius: CheinRadius.m)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(L13Copy.coupons.text(lang)))
    }

    private var list: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            if phase == "merchant" {
                merchantSummary
            }
            if phase == "stop-failed" {
                L13Banner(copy: L13Copy.stopFailed, tone: .err)
            } else if phase == "stop-unknown" {
                L13Banner(copy: L13Copy.stopUnknown)
            }
            VStack(spacing: CheinRadius.s) {
                ForEach(rows) { coupon in
                    card(coupon)
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
        .padding(.top, CheinSpace.side)
    }

    private var merchantSummary: some View {
        HStack(spacing: CheinRadius.s) {
            summary(L13Copy.totalClaimed, "86")
            summary(L13Copy.totalRedeemed, "41")
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func summary(_ title: CheinCopy, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            L13Text(copy: title, style: .caption, color: CheinColor.textTertiary)
            Text(value)
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
    }

    private func card(_ coupon: L13PublishedCoupon) -> some View {
        Button {
            openID = coupon.id
            session.pulse(.light)
        } label: {
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                HStack(alignment: .firstTextBaseline, spacing: CheinSpace.side) {
                    L13Text(copy: coupon.name, style: .body, weight: .bold)
                    Spacer(minLength: CheinSpace.side)
                    if coupon.showsBadge {
                        Text(coupon.status.text(lang))
                            .font(.chein(.caption, weight: .semibold))
                            .foregroundStyle(coupon.danger ? CheinColor.destructive : CheinColor.textSecondary)
                            .padding(.horizontal, CheinRadius.s)
                            .frame(minHeight: 26)
                            .background(
                                (coupon.danger ? CheinColor.destructive : CheinColor.textSecondary).opacity(0.16),
                                in: Capsule()
                            )
                    }
                }
                L13Text(copy: coupon.desc, style: .subhead, color: CheinColor.textSecondary)
                HStack(alignment: .firstTextBaseline, spacing: CheinSpace.side) {
                    Text(coupon.validity.text(lang))
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text(stockLine(coupon))
                }
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            .opacity(coupon.canStop ? 1 : 0.72)
        }
        .buttonStyle(L13PressButtonStyle())
        .accessibilityLabel(Text("\(coupon.name.text(lang))，\(coupon.status.text(lang))"))
    }

    private func stockLine(_ coupon: L13PublishedCoupon) -> String {
        let type = coupon.type.text(lang)
        let stock = L13Copy.inStock.text(lang)
        if lang == .en {
            return "\(type) · \(coupon.remaining) \(stock)"
        }
        return "\(type) · \(coupon.remaining)\(stock)"
    }

    @ViewBuilder
    private var sheetLayer: some View {
        if let coupon = openCoupon {
            CheinSheetHost(kind: .medium, onClose: { openID = nil }) {
                detailSheet(coupon)
            }
            .id(coupon.id)
        }
    }

    private func detailSheet(_ coupon: L13PublishedCoupon) -> some View {
        ScrollView {
            VStack(spacing: CheinSpace.side) {
                HStack(alignment: .firstTextBaseline, spacing: CheinSpace.side) {
                    L13Text(copy: L13Copy.couponDetails, style: .title3, weight: .bold)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                        .accessibilityAddTraits(.isHeader)
                    CheinRoundButton(systemName: "xmark", label: L13Copy.close.text(lang)) { openID = nil }
                }
                Image(systemName: "gift")
                    .font(.chein(.title2, weight: .semibold))
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .accessibilityHidden(true)
                L13Text(copy: coupon.name, style: .title3, weight: .bold, alignment: .center)
                L13Text(
                    copy: CheinCopy(zh: "\(coupon.type.zh) · \(coupon.status.zh)", en: "\(coupon.type.en) · \(coupon.status.en)"),
                    style: .subhead,
                    color: CheinColor.textSecondary,
                    alignment: .center
                )
                L13Text(copy: coupon.desc, style: .subhead, color: CheinColor.textSecondary, alignment: .center)
                VStack(spacing: 0) {
                    fact(L13Copy.validBeijing, coupon.validity.text(lang))
                    fact(L13Copy.claimedLabel, "\(coupon.got) / \(coupon.total)")
                    fact(L13Copy.remainingLabel, "\(coupon.remaining)")
                    if let code = coupon.code {
                        fact(L13Copy.batchCode, code)
                    }
                }
                if coupon.canStop {
                    L13Pill(title: L13Copy.stopIssue.text(lang), role: .destructive) {
                        askStop(coupon)
                    }
                    L13Text(copy: L13Copy.stopIssueNote, style: .caption, color: CheinColor.textTertiary, alignment: .center)
                }
                CheinButton(L13Copy.close.text(lang), kind: .secondary) { openID = nil }
            }
            .padding(CheinSpace.side)
        }
    }

    private func fact(_ label: CheinCopy, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: CheinSpace.side) {
            L13Text(copy: label, style: .subhead, color: CheinColor.textSecondary)
            Spacer(minLength: CheinSpace.side)
            Text(value)
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.trailing)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(minHeight: CheinHit.minimum)
    }

    private func askStop(_ coupon: L13PublishedCoupon) {
        let name = coupon.name
        session.ask(L13Dialog(
            title: L13Copy.stopIssueAsk(name),
            message: L13Copy.stopIssueMessage,
            confirm: L13Copy.stopIssue,
            cancel: L13Copy.cancel,
            destructive: true,
            onConfirm: {
                issuedStopped = true
                phase = "stopped"
                openID = nil
                session.toast(L13Copy.stoppedIssue(name), haptic: .success)
            }
        ))
    }

    private func openEntry() {
        session.lang = lang
        if state == "detail", CheinData.samplesAllowed {
            openID = "c1"
        }
        guard state == "stopped", announcedStop == false else { return }
        announcedStop = true
        guard let name = rows.first?.name else { return }
        session.toast(L13Copy.stoppedIssue(name), haptic: .success)
    }
}
