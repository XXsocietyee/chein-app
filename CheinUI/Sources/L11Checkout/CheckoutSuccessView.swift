import SwiftUI
import CheinDesign
import CheinAssets
#if canImport(UIKit)
import UIKit
#endif

struct CheckoutSuccessView: View {
    var store: L11Store
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.cheinRootTab) private var rootTab
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var burst = false

    private var activity: L11Activity { L11Fixtures.activity(store.successAid) }
    private var ticket: L11Ticket {
        activity.tickets.first { $0.id == store.successTid } ?? activity.tickets[0]
    }
    private var free: Bool {
        if store.successState == "free" { return true }
        if store.successState == "normal" { return store.successTotal <= 0 }
        return store.successTotal <= 0
    }
    private var ring: CGFloat { CheinSpace.rowHeight + CheinRadius.card + CheinRadius.xs / 2 }

    var body: some View {
        L11Scroll(ambient: true) {
            ZStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 0) {
                    header
                    stub
                    order
                    actions
                }
                if !reduceMotion { confetti }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .top, spacing: 0) {
            done
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, -6)
        }
        .onAppear { burst = true }
    }

    private var done: some View {
        Button {
            if let rootTab {
                store.pulse(.medium)
                rootTab("home", nil, nil)
            } else {
                store.go(CheinLink.to("home"))
            }
        } label: {
            // Prototype nav text buttons sit in their own glass capsule, like the icon circles.
            Text(t("完成", "Done"))
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize()
                .padding(.horizontal, CheinRadius.s)
                .frame(minHeight: CheinHit.minimum)
                .background(.ultraThinMaterial, in: Capsule())
                .l11Glass()
        }
        .buttonStyle(L11SheetsPressStyle())
    }

    private var confetti: some View {
        SuccessConfetti(burst: burst)
            .frame(height: CheinSpace.sectionTop * 4 + CheinSpace.rowHeight)
            .allowsHitTesting(false)
    }

    private var header: some View {
        VStack(spacing: CheinRadius.xs) {
            ZStack {
                Circle().fill(CheinColor.success)
                Image(systemName: "checkmark")
                    .font(.chein(.largeTitle, weight: .bold))
                    .foregroundStyle(CheinColor.primaryText)
            }
            .frame(width: ring, height: ring)
            .scaleEffect(burst ? 1 : 0.3)
            .opacity(burst ? 1 : 0)
            .animation(reduceMotion ? nil : CheinMotion.pop, value: burst)
            .padding(.bottom, CheinRadius.s / 2)
            Text(free ? t("报名成功", "You're in") : t("支付成功", "Payment successful"))
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text(free
                 ? t("票已放入票夹，出发前 30 分钟到集合点核验", "Your ticket is in Tickets. Check in at the meeting point 30 min before start")
                 : t("票已放入票夹，可随时出示入场码", "Your ticket is in Tickets. Show the entry code anytime"))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary.opacity(0.85))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, 18)
    }

    private var stub: some View {
        Button {
            store.go(CheinLink.to("ticket-wallet"))
        } label: {
            HStack(spacing: 0) {
                if !typeSize.isAccessibilitySize {
                    CheinPicture(activity.img)
                        .frame(width: 96)
                        .frame(maxHeight: .infinity)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(activity.name.text(lang))
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.primaryText)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("\(ticket.name.text(lang)) × \(store.successQty)")
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.primaryText.opacity(0.62))
                        .fixedSize(horizontal: false, vertical: true)
                    Text("\(activity.dateShort.text(lang)) · \(activity.meeting.text(lang))")
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.primaryText.opacity(0.62))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(14)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .overlay(alignment: .trailing) {
                    StubDash()
                        .stroke(CheinColor.primaryText.opacity(0.18), style: StrokeStyle(lineWidth: 2, dash: [CheinRadius.xs / 2, CheinRadius.xs / 2]))
                        .frame(width: 2)
                }
                Image(systemName: "qrcode")
                    .font(.chein(.largeTitle))
                    .accessibilityHidden(true)
                    .foregroundStyle(CheinColor.primaryText)
                    .frame(width: 76)
                    .frame(maxHeight: .infinity)
            }
            .frame(minHeight: CheinSpace.rowHeight + CheinSpace.sectionTop)
            .background(CheinColor.primaryFill)
            .clipShape(CheinRadius.continuous(CheinRadius.m))
        }
        .buttonStyle(L11SheetsPressStyle())
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.sectionTop)
        // taUp .6s with a .15s delay: the stub rises in after the ring pops.
        .offset(y: burst || reduceMotion ? 0 : 14)
        .opacity(burst || reduceMotion ? 1 : 0)
        .animation(reduceMotion ? nil : CheinMotion.push.delay(0.15), value: burst)
        .accessibilityLabel(t("查看票夹", "View tickets"))
    }

    private var names: String {
        let ids = store.picked.isEmpty ? ["p1"] : store.picked
        return ids.compactMap { id in store.participants.first { $0.id == id }?.name }.joined(separator: "、")
    }

    private var order: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            Text(t("订单信息", "Order info"))
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary.opacity(0.85))
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 4)
            L11Card {
                VStack(spacing: 0) {
                Button {
                    #if canImport(UIKit)
                    UIPasteboard.general.string = "CY2026121110\(store.successQty)"
                    #endif
                    store.toast(t("订单号已复制", "Order number copied"), haptic: .success)
                } label: {
                    row(t("订单号", "Order number"), "CY2026121110\(store.successQty)")
                }
                .buttonStyle(L11SheetsPressStyle())
                Button {
                    store.go(CheinLink.to("order-list"))
                } label: {
                    row(
                        free ? t("费用", "Fee") : t("实付金额", "Amount paid"),
                        free ? t("免费", "Free") : L11Money.fixed(store.successTotal)
                    )
                }
                .buttonStyle(L11SheetsPressStyle())
                Button {
                    store.go(CheinLink.to("participant-pick"))
                } label: {
                    row(t("参与人", "Attendee"), names, chevron: true)
                }
                .buttonStyle(L11SheetsPressStyle())
                Button {
                    store.go(CheinLink.to("roam-map"))
                } label: {
                    row(t("集合点", "Meeting point"), activity.meeting.text(lang), chevron: true)
                }
                .buttonStyle(L11SheetsPressStyle())
                }
                // Prototype spacing pass: `.group{padding:6px 0}` around the 62 pt cells.
                .padding(.vertical, 6)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.sectionTop)
    }

    private func row(_ title: String, _ value: String, chevron: Bool = false) -> some View {
        let stacked = typeSize.isAccessibilitySize
        let layout = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinRadius.xs))
            : AnyLayout(HStackLayout(spacing: CheinSpace.side))
        return layout {
            Text(title)
                .font(.chein(.body, weight: .medium))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .layoutPriority(1)
            if !stacked { Spacer(minLength: CheinRadius.s) }
            Text(value)
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textPrimary.opacity(0.67))
                .multilineTextAlignment(stacked ? .leading : .trailing)
                .fixedSize(horizontal: false, vertical: true)
            if chevron && !stacked {
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary.opacity(0.67))
            }
        }
        .padding(.horizontal, 18)
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
        .contentShape(Rectangle())
    }

    private var actions: some View {
        VStack(spacing: CheinRadius.s) {
            iconButton(t("查看票夹", "View tickets"), systemImage: "ticket.fill") {
                store.go(CheinLink.to("ticket-wallet"))
            }
            iconButton(t("和队友一起出发", "Set out with your teammates"), systemImage: "person.2.fill", kind: .secondary) {
                store.go(CheinLink.to("team-create"))
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: CheinRadius.s) {
                    calendar
                    orderButton
                }
                VStack(spacing: CheinRadius.s) {
                    calendar
                    orderButton
                }
            }
            iconButton(t("分享给朋友", "Share with a friend"), systemImage: "square.and.arrow.up", kind: .secondary) {
                store.openShare()
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, 22)
    }

    private var calendar: some View {
        iconButton(t("添加到日历", "Add to Calendar"), systemImage: "calendar", kind: .secondary) {
            store.toast(t("已添加到日历", "Added to Calendar"))
        }
    }

    private func iconButton(_ title: String, systemImage: String, kind: CheinButton.Kind = .primary, action: @escaping () -> Void) -> some View {
        SuccessIconButton(title: title, systemImage: systemImage, kind: kind, action: action)
    }

    private var orderButton: some View {
        CheinButton(t("查看订单列表", "View orders"), kind: .secondary) {
            store.go(CheinLink.to("order-list"))
        }
    }

    private func t(_ zh: String, _ en: String) -> String {
        CheinCopy(zh: zh, en: en).text(lang)
    }
}

private struct SuccessConfetti: View {
    var burst: Bool

    private let tones: [Color] = [
        CheinColor.warning, CheinColor.success, CheinColor.accent,
        CheinColor.sealInk, CheinColor.textPrimary, CheinColor.warning
    ]

    var body: some View {
        GeometryReader { geo in
            ForEach(0..<28, id: \.self) { index in
                CheinRadius.continuous(CheinRadius.xs / 2)
                    .fill(tones[index % tones.count])
                    .frame(width: CheinRadius.xs, height: CheinRadius.s)
                    .rotationEffect(.degrees(burst ? 540 : 0))
                    .opacity(burst ? 0 : 1)
                    .position(position(for: index, width: geo.size.width))
                    .animation(fallAnimation(for: index), value: burst)
            }
        }
        .accessibilityHidden(true)
    }

    private func fallAnimation(for index: Int) -> Animation {
        // taFall: 1.6 s fall, each piece starts (i % 7) × 60 ms late.
        .easeOut(duration: 1.6).delay(Double(index % 7) * 0.06)
    }

    private func position(for index: Int, width: CGFloat) -> CGPoint {
        let left = CGFloat(8 + (index * 31) % 84) / 100
        let drift = (CGFloat((index * 47) % 120) / 120 - 0.5) * CheinSpace.rowHeight * 2
        let startY = CheinSpace.rowHeight * 2
        return CGPoint(
            x: width * left + (burst ? drift : 0),
            y: burst ? startY + CheinSpace.sectionTop * 11 : startY
        )
    }
}

private struct SuccessIconButton: View {
    var title: String
    var systemImage: String
    var kind: CheinButton.Kind
    var action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            HStack(spacing: CheinRadius.s) {
                Image(systemName: systemImage)
                    .font(.chein(.body, weight: .semibold))
                Text(title)
                    .font(.chein(.body, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(kind == .primary ? CheinColor.primaryText : CheinColor.textPrimary)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
            .padding(.horizontal, CheinSpace.side)
            .background(kind == .primary ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
        }
        .buttonStyle(L11SheetsPressStyle())
        .cheinHaptic(.medium, trigger: taps)
    }
}

struct StubDash: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        return path
    }
}
