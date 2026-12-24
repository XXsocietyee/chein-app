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
    // Review host only: a live account gets the unavailable block (no published-coupon read yet).
    #if DEBUG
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
    #else
    static let rows: [L13PublishedCoupon] = []
    #endif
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
                L13LargeTitle(copy: L13ParityCopy.publishedTitle)
                content
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .modifier(L13Chrome(title: L13ParityCopy.publishedTitle, showsHeading: false))
        .modifier(L13EdgeBack(blocked: openID != nil))
        .overlay { sheetLayer }
        .onAppear(perform: openEntry)
    }

    @ViewBuilder
    private var content: some View {
        if session.data != nil {
            // The batches below are prototype samples; the app has no published-coupon read yet, so a live
            // account never sees them (UI-STANDARD §5: no sample data outside previews).
            L13StatusBlock(title: L13ParityCopy.publishedUnavailable, detail: L13ParityCopy.publishedUnavailableDetail, symbol: "gift.fill")
        } else {
            sampleContent
        }
    }

    @ViewBuilder
    private var sampleContent: some View {
        switch phase {
        case "loading":
            skeleton
        // `zzz-r2-1219f.js` published-coupons: R2.signedOut / noPerm / error / empty (seal 券).
        case "signed-out":
            L13StatusBlock(title: L13StateCopy.signedOutTitle, symbol: "person.fill", actionTitle: L13StateCopy.signIn) {
                session.go(CheinLink.to("login"))
            }
        case "denied":
            L13StatusBlock(title: L13StateCopy.publishedDenied, detail: L13StateCopy.noPermDetail, symbol: "lock.fill")
        case "denied-merchant":
            L13StatusBlock(title: L13StateCopy.publishedDeniedMerchant, detail: L13StateCopy.publishedDeniedMerchantDetail, symbol: "lock.fill", actionTitle: L13ParityCopy.switchAccount) {
                session.go(CheinLink.to("login"))
            }
        case "error":
            L13StatusBlock(title: L13StateCopy.couponsError, detail: L13StateCopy.errorDetail, symbol: "wifi.slash", actionTitle: L13StateCopy.tryAgain) {
                phase = "normal"
                session.pulse(.success)
            }
        case "bad-response":
            L13StatusBlock(title: L13StateCopy.badResponse, detail: L13StateCopy.badResponseDetail, symbol: "exclamationmark.triangle.fill", actionTitle: L13StateCopy.tryAgain) {
                phase = "normal"
                session.pulse(.success)
            }
        case "empty":
            L13StatusBlock(title: L13StateCopy.publishedEmpty, detail: L13StateCopy.publishedEmptyDetail, seal: "券")
        default:
            if rows.isEmpty {
                L13StatusBlock(title: L13Copy.noPublishedCoupons, symbol: "gift")
            } else {
                list
            }
        }
    }

    private var skeleton: some View {
        L13Skeleton(rows: 5)
            .padding(.top, CheinRadius.xs)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(L13ParityCopy.publishedTitle.text(lang)))
    }

    /// `published-coupons` (zzz-r2-1219f.js): banners, the merchant stats, then 全部批次 over one `.r2-list`.
    private var list: some View {
        VStack(alignment: .leading, spacing: 0) {
            if phase == "stop-failed" {
                L13Banner(copy: L13Copy.stopFailed, tone: .err)
                    .padding(.top, CheinSpace.side)
            } else if phase == "stop-unknown" {
                L13Banner(copy: L13Copy.stopUnknown)
                    .padding(.top, CheinSpace.side)
            }
            if phase == "merchant" {
                L13StatRow(items: [
                    (value: "86", label: L13Copy.totalClaimed.text(lang)),
                    (value: "41", label: L13Copy.totalRedeemed.text(lang)),
                    (value: "48%", label: CheinCopy(zh: "核销率", en: "Redeem rate").text(lang))
                ])
                .padding(.top, CheinRadius.s)
            }
            L13GroupHeader(title: L13ParityCopy.allBatches.text(lang), first: true)
            L13ListCard {
                ForEach(Array(rows.enumerated()), id: \.element.id) { index, coupon in
                    row(coupon, divider: index > 0)
                }
            }
        }
    }

    private func tone(_ coupon: L13PublishedCoupon) -> (title: CheinCopy, color: Color, running: Bool) {
        if coupon.status.zh == L13Copy.batchInProgress.zh {
            // The running batch has the bright tile and a solid dot, as the reference batch list.
            return (title: L13ParityCopy.batchLive, color: CheinColor.success, running: true)
        }
        if coupon.status.zh == L13Copy.batchEnded.zh {
            return (title: coupon.status, color: CheinColor.textTertiary, running: false)
        }
        // 已失效 and the other closed states are states, not errors: grey as 已结束.
        return (title: coupon.status, color: CheinColor.textTertiary, running: false)
    }

    private func row(_ coupon: L13PublishedCoupon, divider: Bool) -> some View {
        let status = tone(coupon)
        let sub: String = lang == .en
            ? "\(coupon.type.en) · \(L13ParityCopy.claimed.en) \(coupon.got)/\(coupon.total)"
            : "\(coupon.type.zh) · \(L13ParityCopy.claimed.zh) \(coupon.got)/\(coupon.total)"
        return Button {
            openID = coupon.id
            session.pulse(.light)
        } label: {
            L13RowLabel(
                title: coupon.name.text(lang),
                subtitle: sub,
                lead: .icon("gift.fill", tint: status.running ? CheinColor.accent : CheinColor.textTertiary),
                divider: divider
            ) {
                L13ValueColumn(dot: L13StatusDot(title: status.title.text(lang), color: status.color))
            }
        }
        .buttonStyle(L13RowPressStyle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("\(coupon.name.text(lang))，\(sub)，\(status.title.text(lang))"))
        .accessibilityAddTraits(.isButton)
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
        CheinNavigationRoot {
            detailBody(coupon)
                .navigationTitle(L13Copy.couponDetails.text(lang))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    // UI-STANDARD §4.2: Close leading, in the system bar.
                    ToolbarItem(placement: .cancellationAction) {
                        Button(L13Copy.close.text(lang)) { openID = nil }
                            .foregroundStyle(CheinColor.textPrimary)
                    }
                }
                .background(CheinColor.ground)
        }
        // A system sheet is a new presentation: it owns its bar (CheinLaneStack rule QA-015).
        .cheinOwnsNavigation()
    }

    private func detailBody(_ coupon: L13PublishedCoupon) -> some View {
        ScrollView {
            VStack(spacing: CheinSpace.side) {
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
