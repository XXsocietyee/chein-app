import SwiftUI
import CheinDesign

struct CheckoutSuccessView: View {
    var store: L11Store
    @Environment(\.cheinLang) private var lang

    private var activity: L11Activity { L11Fixtures.activity(store.successAid) }
    private var ticket: L11Ticket {
        activity.tickets.first { $0.id == store.successTid } ?? activity.tickets[0]
    }
    private var free: Bool { store.successState == "free" || store.successTotal <= 0 }

    var body: some View {
        L11Scroll {
            VStack(alignment: .leading, spacing: 0) {
                confetti
                header
                stub
                order
                actions
            }
        }
        .l11Nav(title: "", showsBack: false, showsTitle: false, back: {}, trailing: { done })
    }

    private var done: some View {
        Button {
            store.go("home")
        } label: {
            Text(t("完成", "Done"))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(minHeight: CheinHit.minimum)
        }
        .buttonStyle(.plain)
    }

    private var confetti: some View {
        let tones = [CheinColor.warning, CheinColor.success, CheinColor.accent, CheinColor.destructive, CheinColor.sealInk, CheinColor.textPrimary]
        return HStack(spacing: CheinRadius.xs) {
            ForEach(0..<12, id: \.self) { index in
                Circle()
                    .fill(tones[index % tones.count])
                    .frame(width: CheinRadius.s, height: CheinRadius.s)
                    .opacity(0.9)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, CheinSpace.side)
        .accessibilityHidden(true)
        .animation(CheinMotion.pop, value: store.successState)
    }

    private var header: some View {
        VStack(spacing: CheinRadius.s) {
            ZStack {
                Circle().fill(CheinColor.success)
                Image(systemName: "checkmark")
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
            }
            .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
            Text(free ? t("报名成功", "You're in") : t("支付成功", "Payment successful"))
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text(free
                 ? t("票已放入票夹，出发前 30 分钟到集合点核验", "Your ticket is in Tickets. Check in at the meeting point 30 min before start")
                 : t("票已放入票夹，可随时出示入场码", "Your ticket is in Tickets. Show the entry code anytime"))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.sectionTop)
    }

    private var stub: some View {
        Button {
            store.go("ticket-detail")
        } label: {
            HStack(spacing: CheinRadius.s) {
                CheinRadius.continuous(CheinRadius.s)
                    .fill(CheinColor.secondaryFill)
                    .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    Text(activity.name.text(lang))
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("\(ticket.name.text(lang)) × \(store.successQty)")
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("\(activity.dateShort.text(lang)) · \(activity.meeting.text(lang))")
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: CheinRadius.xs)
                Image(systemName: "qrcode")
                    .font(.chein(.title2))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
            }
            .padding(CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        }
        .buttonStyle(.plain)
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.sectionTop)
        .accessibilityLabel(t("查看入场码", "View entry code"))
    }

    private var names: String {
        let ids = store.picked.isEmpty ? ["p1"] : store.picked
        return ids.compactMap { id in store.participants.first { $0.id == id }?.name }.joined(separator: t("、", ", "))
    }

    private var order: some View {
        L11Section(title: t("订单信息", "Order info")) {
            L11Card {
                Button {
                    store.toast(t("订单号已复制", "Order number copied"))
                } label: {
                    row(t("订单号", "Order number"), store.orderNumber(qty: store.successQty, detailed: false))
                }
                .buttonStyle(.plain)
                Button {
                    store.go("order-detail")
                } label: {
                    row(
                        free ? t("费用", "Fee") : t("实付金额", "Amount paid"),
                        free ? t("免费", "Free") : L11Money.fixed(store.successTotal),
                        chevron: true
                    )
                }
                .buttonStyle(.plain)
                Button {
                    store.go("participant-pick")
                } label: {
                    row(t("参与人", "Attendee"), names, chevron: true)
                }
                .buttonStyle(.plain)
                Button {
                    store.go("roam-map")
                } label: {
                    row(t("集合点", "Meeting point"), activity.meeting.text(lang), chevron: true)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func row(_ title: String, _ value: String, chevron: Bool = false) -> some View {
        HStack {
            Text(title)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: CheinRadius.s)
            Text(value)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.trailing)
                .fixedSize(horizontal: false, vertical: true)
            if chevron {
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinSpace.rowHeight)
    }

    private var actions: some View {
        VStack(spacing: CheinRadius.s) {
            L11Pill(title: t("查看票夹", "View tickets"), systemImage: "ticket") {
                store.go("ticket-wallet")
            }
            L11Pill(title: t("和队友一起出发", "Set out with your teammates"), systemImage: "person.2", kind: .secondary) {
                store.go("team-create")
            }
            HStack(spacing: CheinRadius.s) {
                L11Pill(title: t("添加到日历", "Add to Calendar"), systemImage: "calendar", kind: .secondary) {
                    store.toast(t("已添加到日历", "Added to Calendar"))
                }
                L11Pill(title: t("查看订单", "View order"), kind: .secondary) {
                    store.go("order-detail")
                }
            }
            L11Pill(title: t("分享给朋友", "Share with a friend"), systemImage: "square.and.arrow.up", kind: .secondary) {
                store.openShare()
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.sectionTop)
    }

    private func t(_ zh: String, _ en: String) -> String {
        L11TextPair.text(lang, zh: zh, en: en)
    }
}
