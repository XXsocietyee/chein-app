import CoreImage.CIFilterBuiltins
import SwiftUI
import CheinDesign
import CheinAssets
import CheinRoute
#if canImport(UIKit)
import UIKit
#endif

/// proto ticketing-a/zzz-r2-1219f.js `checkout-success` (H · the seal stamps onto the ticket): kicker + serif
/// moment title, the entry ticket with its QR stub, the order rows, next steps and 查看票夹 in the dock.
/// 完成 is the trailing toolbar item; there is no back to the paid checkout.
struct CheckoutSuccessView: View {
    var store: L11Store
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.cheinRootTab) private var rootTab
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var stamped = false
    @State private var code: Image?

    private var activity: L11Activity { L11Fixtures.activity(store.successAid) }
    private var ticket: L11Ticket {
        activity.tickets.first { $0.id == store.successTid } ?? activity.tickets[0]
    }
    private var free: Bool {
        store.successState == "free" || store.successTotal <= 0
    }
    private var orderNumber: String { "CY2026121110\(store.successQty)" }
    private var seal: String {
        switch activity.id {
        case "a2": "影"
        case "a3": "宝"
        default: "夜"
        }
    }

    var body: some View {
        L11Scroll {
            VStack(alignment: .leading, spacing: 0) {
                header
                entryTicket
                order
                next
                if typeSize.isAccessibilitySize { dock }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 0) {
                if !typeSize.isAccessibilitySize { dock }
            }
        }
        .l11Nav(title: "", showsBack: false, showsTitle: false, back: {}) { done }
        .onAppear {
            // The order number is not an entry code: only a sample build draws a picture of it.
            if code == nil, Self.stub(samples: CheinData.samplesAllowed) == .picture { code = Self.qr(orderNumber) }
            stamped = true
            NotificationCenter.default.post(name: Notification.Name("u3.push.ask.success"), object: nil, userInfo: ["moment": free ? "signedUp" : "bought", "event": activity.name.text(lang), "detail": activity.meeting.text(lang), "when": activity.dateShort.text(lang)])
        }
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
            Text(t("完成", "Done"))
                .fixedSize()
        }
        .buttonStyle(CheinPaperGlassStyle(.capsule))
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(activity.name.text(lang))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinPaper.ink2)
                .padding(.bottom, 6)
            Text(free ? t("报名成功", "You’re in") : t("支付成功", "Paid"))
                .font(.cheinSerif(40, relativeTo: .largeTitle))
                .tracking(0.5)
                .foregroundStyle(CheinPaper.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text(t("票已放入票夹", "Added to your ticket wallet"))
                .font(.chein(.subhead))
                .foregroundStyle(CheinPaper.ink2)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, CheinPaperMetric.side)
        .padding(.top, 4)
    }

    private var names: String {
        let ids = store.picked.isEmpty ? ["p1"] : store.picked
        return ids.compactMap { id in store.participants.first { $0.id == id }?.name }.joined(separator: t("、", ", "))
    }

    /// `c7.ticket`: kicker, title, one line, two fields, a torn edge with side notches, then the QR stub.
    private var entryTicket: some View {
        Button {
            store.go(CheinLink.to("ticket-wallet"))
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("\(ticket.name.text(lang)) × \(store.successQty)")
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink2)
                    Text(activity.name.text(lang))
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinPaper.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("\(activity.dateShort.text(lang)) · \(activity.meeting.text(lang))")
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinPaper.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(alignment: .top, spacing: 12) {
                        field(t("参与人", "Guest"), names)
                        field(t("入场", "Entry"), t("出示入场码", "Show code"))
                    }
                    .padding(.top, 14)
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
                tear
                if Self.stub(samples: CheinData.samplesAllowed) == .inWallet {
                    walletStub
                } else {
                VStack(spacing: 10) {
                    Group {
                        if let code {
                            code
                                .resizable()
                                .interpolation(.none)
                                .scaledToFit()
                        } else {
                            Image(systemName: "qrcode")
                                .resizable()
                                .scaledToFit()
                                .foregroundStyle(CheinPaper.ground)
                                .padding(12)
                        }
                    }
                    .frame(width: 132, height: 132)
                    .padding(14)
                    .background(CheinPaper.cream, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .accessibilityHidden(true)
                    Text(t("入场码", "Entry code"))
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinPaper.ink)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 20)
                .padding(.bottom, 22)
                }
            }
            .background(CheinPaper.card)
            .clipShape(RoundedRectangle(cornerRadius: CheinPaperMetric.listRadius, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: CheinPaperMetric.listRadius, style: .continuous))
        }
        .buttonStyle(L11PressStyle(scale: 0.98))
        .overlay(alignment: .trailing) {
            CheinPaperSeal(seal, size: 64, angle: -9)
                .shadow(color: .black.opacity(0.35), radius: 8, y: 6)
                .scaleEffect(stamped || reduceMotion ? 1 : 1.6)
                .opacity(stamped || reduceMotion ? 1 : 0)
                .animation(reduceMotion ? nil : CheinMotion.pop.delay(0.2), value: stamped)
                .offset(x: 10, y: 48)
                .allowsHitTesting(false)
        }
        .padding(.horizontal, CheinPaperMetric.side)
        .padding(.top, 24)
        .accessibilityLabel(t("查看入场码", "View entry code"))
        .accessibilityHint(t("打开票夹", "Opens the ticket wallet"))
    }

    /// What the ticket's stub shows. Without samples there is no scannable code here: the real one lives in 票夹.
    enum Stub: Equatable { case picture, inWallet }

    static func stub(samples: Bool) -> Stub { samples ? .picture : .inWallet }

    /// The stub without a code picture: one line and the way to the ticket (the whole card opens 票夹).
    private var walletStub: some View {
        VStack(spacing: 10) {
            Text(t("入场码在票夹里", "Your entry code is in your ticket wallet"))
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(CheinPaper.ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 4) {
                Text(t("打开票夹", "Open ticket wallet"))
                Image(systemName: "chevron.right")
                    .imageScale(.small)
                    .accessibilityHidden(true)
            }
            .font(.chein(.subhead, weight: .semibold))
            .foregroundStyle(CheinPaper.ink2)
        }
        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
        .padding(.horizontal, 20)
        .padding(.top, 20)
        .padding(.bottom, 22)
    }

    private func field(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.chein(.caption))
                .foregroundStyle(CheinPaper.ink2)
            Text(value)
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(CheinPaper.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The perforation between the ticket and its stub: a dashed rule with a half-circle notch on each side.
    private var tear: some View {
        Rectangle()
            .fill(Color.clear)
            .frame(height: 18)
            .overlay {
                Line()
                    .stroke(CheinPaper.ink3.opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                    .frame(height: 1)
                    .padding(.horizontal, 20)
            }
            .overlay(alignment: .leading) {
                Circle().fill(CheinPaper.ground).frame(width: 18, height: 18).offset(x: -9)
            }
            .overlay(alignment: .trailing) {
                Circle().fill(CheinPaper.ground).frame(width: 18, height: 18).offset(x: 9)
            }
            .accessibilityHidden(true)
    }

    private var order: some View {
        VStack(alignment: .leading, spacing: 0) {
            CheinPaperSection(t("订单", "Order"))
            CheinPaperList {
                L11KVRow(title: t("订单号", "Order no."), value: orderNumber, action: {
                    #if canImport(UIKit)
                    UIPasteboard.general.string = orderNumber
                    #endif
                    store.toast(t("订单号已复制", "Order number copied"), haptic: .success)
                })
                L11KVRow(
                    title: free ? t("费用", "Price") : t("实付", "Paid"),
                    value: free ? t("免费", "Free") : L11Money.fixed(store.successTotal),
                    separator: true,
                    action: { store.go(CheinLink.to("order-list")) }
                )
                L11KVRow(title: t("参与人", "Guest"), value: names, separator: true, action: {
                    store.go(CheinLink.to("participant-pick"))
                })
                L11KVRow(title: t("集合点", "Meet at"), value: activity.meeting.text(lang), separator: true, action: {
                    store.go(CheinLink.to("roam-map"))
                })
            }
        }
    }

    private var next: some View {
        VStack(alignment: .leading, spacing: 0) {
            CheinPaperSection(t("接下来", "Next"))
            CheinPaperList {
                CheinPaperRow(t("和队友一起出发", "Go with teammates"), titleWeight: .semibold, action: {
                    store.go(CheinLink.to("team-create"))
                }) { CheinPaperLeadIcon("person.2.fill") }
                CheinPaperRow(t("添加到日历", "Add to Calendar"), separator: 70, titleWeight: .semibold, action: {
                    store.toast(t("已添加到日历", "Added to Calendar"))
                }) { CheinPaperLeadIcon("calendar") }
                CheinPaperRow(t("分享给朋友", "Share with friends"), separator: 70, titleWeight: .semibold, action: {
                    store.openShare()
                }) { CheinPaperLeadIcon("square.and.arrow.up") }
            }
        }
    }

    private var dock: some View {
        L11Dock {
            L11DockButton(title: t("查看票夹", "View ticket wallet"), systemImage: "ticket.fill") {
                store.go(CheinLink.to("ticket-wallet"))
            }
            .accessibilityIdentifier("checkout.success.wallet")
        }
    }

    /// A QR image with a four-module quiet zone (same CoreImage path as L10 team codes).
    private static func qr(_ message: String) -> Image? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(message.utf8)
        guard let output = filter.outputImage else { return nil }
        let padded = output.composited(over: CIImage(color: .white))
            .cropped(to: output.extent.insetBy(dx: -2, dy: -2))
            .transformed(by: CGAffineTransform(scaleX: 12, y: 12))
        guard let image = CIContext().createCGImage(padded, from: padded.extent) else { return nil }
        return Image(decorative: image, scale: 1)
    }

    private func t(_ zh: String, _ en: String) -> String {
        CheinCopy(zh: zh, en: en).text(lang)
    }
}

private struct Line: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return path
    }
}

#Preview("Success") {
    L11CheckoutRoot(pageID: "checkout-success", state: "normal")
        .l11CheckoutPreview(true)
}

#Preview("Success free") {
    L11CheckoutRoot(pageID: "checkout-success", state: "free")
        .l11CheckoutPreview(true)
}
