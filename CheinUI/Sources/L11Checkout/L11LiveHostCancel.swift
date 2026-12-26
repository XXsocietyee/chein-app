import CheinDesign
import SwiftUI

// QA-489: the host's own event. The approved `activity-detail · owner` (sample: `ActivityDetailView.ownerForm`): the dock
// offers 取消活动并退款, which opens the reason form on the page; the app sends it through its reviewed cancel service.

/// What cancelling would refund, read before the form can be sent.
public enum L11LiveHostCancelPreview: Sendable, Equatable {
    case ready(paidPlayers: Int)
    /// The server refused; its sentence is shown on the Chinese page.
    case refused(String?)
    case failed
}

public enum L11LiveHostCancelResult: Sendable, Equatable {
    /// The server's note, e.g. used tickets it could not refund.
    case done(String?)
    case refused(String?)
    /// No answer: the event is read again, since the cancel may have arrived.
    case failed
    /// An earlier cancel of this event is still on its way; nothing was sent.
    case busy
}

enum L11LiveHostCancelWords {
    /// QA-508: the server counts sign-ups without a payment too, so a free event names sign-ups and no refund.
    static func consequence(_ paid: Int, free: Bool, _ lang: CheinLang) -> String {
        if free, paid > 0 {
            return L11TextPair.text(lang, zh: "将取消 \(paid) 人的报名，活动同时下架，不可撤销。",
                                    en: "Sign-ups to cancel: \(paid). The event is taken down. This can’t be undone.")
        }
        return paid > 0
            ? L11TextPair.text(lang, zh: "将给 \(paid) 位已付款玩家全额退款，活动同时下架，不可撤销。",
                               en: "Paid players to refund in full: \(paid). The event is taken down. This can’t be undone.")
            : L11TextPair.text(lang, zh: "活动会下架，不可撤销。", en: "The event is taken down. This can’t be undone.")
    }

    /// QA-508: nobody paid for a free event, so the server's refund line (ApiActivityController.activityCancel:
    /// 活动已取消(无可自动退款的已付款报名)) is replaced by how many sign-ups were cancelled. A paid event keeps the server's line.
    static func done(_ server: String?, free: Bool, count: Int, _ lang: CheinLang) -> String {
        if free {
            return count > 0
                ? L11TextPair.text(lang, zh: "活动已取消，\(count) 人的报名已取消", en: "Event canceled. Sign-ups canceled: \(count)")
                : L11TextPair.text(lang, zh: "活动已下架", en: "The event was taken down")
        }
        let refunds = count > 0 && !free
        return reason(server, lang, zh: refunds ? "退款按原路退回" : "活动已下架",
                      en: refunds ? "Refunds go back the way people paid. Orders with used tickets are handled by support." : "The event was taken down")
    }

    /// A server sentence is Chinese: the English page has its own line (`L11ServerSentence`).
    static func reason(_ server: String?, _ lang: CheinLang, zh: String, en: String) -> String {
        L11ServerSentence.shown(server, lang, zh: zh, en: en)
    }
}

struct L11LiveHostCancelForm: View {
    static let anchor = "owner-form"
    static let reasonLimit = 100

    let id: String
    let free: Bool
    let data: any L11CheckoutData
    let close: () -> Void
    /// Reads the event again; the cancelled event then shows its own page.
    let reread: () async -> Void

    @Environment(\.cheinLang) private var lang
    @State private var preview: L11LiveHostCancelPreview?
    @State private var reads = 0
    @State private var reason = ""
    @State private var asks = false
    @State private var busy = false
    @State private var problem: String?
    @State private var notice: String?

    private var trimmed: String { reason.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            CheinPaperSection(t("取消活动", "Cancel event")) {
                Button(action: close) {
                    Text(t("收起", "Hide"))
                        .foregroundStyle(CheinPaper.ink2)
                        .frame(minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L11PressStyle())
                .disabled(busy)
            }
            VStack(alignment: .leading, spacing: 12) {
                switch preview {
                case nil:
                    L11LiveLineRow(t("加载中", "Loading"), busy: true, separator: false)
                case .refused(let server)?:
                    L11LiveLineRow(L11LiveHostCancelWords.reason(server, lang, zh: "现在不能取消这场活动", en: "This event can’t be canceled now"),
                                   symbol: "exclamationmark.triangle", separator: false)
                case .failed?:
                    L11LiveLineRow(t("加载失败", "Couldn’t load"), symbol: "wifi.slash", actionTitle: t("重试", "Try again"), separator: false) { reads += 1 }
                case .ready(let paid)?:
                    form(paid: paid)
                }
            }
            .padding(.horizontal, CheinPaperMetric.side)
        }
        .l11Settle()
        .accessibilityIdentifier("activity.hostCancel.form")
        .task(id: reads) {
            preview = nil
            let answer = await data.hostCancelPreview(activityID: id)
            if !Task.isCancelled { preview = answer }
        }
        .alert(t("确认取消这场活动？", "Cancel this event?"), isPresented: $asks, presenting: preview) { _ in
            Button(t("确认取消", "Cancel event"), role: .destructive) { Task { await send() } }
            Button(t("返回", "Back"), role: .cancel) {}
        } message: { shown in
            if case .ready(let paid) = shown { Text(L11LiveHostCancelWords.consequence(paid, free: free, lang)) }
        }
        .alert(t("活动已取消", "Event canceled"), isPresented: Binding(get: { notice != nil }, set: { if !$0 { notice = nil } })) {
            Button(t("知道了", "Got it")) { Task { await reread() } }
        } message: {
            Text(notice ?? "")
        }
    }

    @ViewBuilder
    private func form(paid: Int) -> some View {
        TextField(t("取消原因（会展示给已报名的人）", "Reason (shown to people going)"),
                  text: Binding(get: { reason }, set: { reason = String($0.prefix(Self.reasonLimit)) }), axis: .vertical)
            .font(.chein(.body))
            .foregroundStyle(CheinPaper.ink)
            .lineLimit(3...6)
            .padding(16)
            .background(CheinPaper.card, in: RoundedRectangle(cornerRadius: CheinPaperMetric.listRadius, style: .continuous))
            .disabled(busy)
            .accessibilityLabel(t("取消原因", "Reason"))
            .accessibilityIdentifier("activity.hostCancel.reason")
        Text(L11LiveHostCancelWords.consequence(paid, free: free, lang))
            .font(.chein(.footnote))
            .foregroundStyle(CheinPaper.ink3)
            .fixedSize(horizontal: false, vertical: true)
        if let problem {
            L11LiveLineRow(problem, symbol: "exclamationmark.triangle", separator: false)
                .accessibilityIdentifier("activity.hostCancel.submitError")
        }
        L11Pill(title: paid > 0 && !free ? t("确认取消并退款", "Cancel and refund") : t("确认取消", "Cancel event"),
                kind: .destructive, dimmed: trimmed.isEmpty && !busy, busy: busy, haptic: .light) {
            guard !busy, !trimmed.isEmpty else { return }
            asks = true
        }
        .disabled(trimmed.isEmpty || busy)
        .accessibilityIdentifier("activity.hostCancel.confirm")
    }

    private func send() async {
        guard !busy, !trimmed.isEmpty else { return }
        busy = true
        problem = nil
        let result = await data.cancelHostedActivity(activityID: id, reason: trimmed)
        switch result {
        case .done(let server):
            let count: Int = if case .ready(let value)? = preview { value } else { 0 }
            notice = L11LiveHostCancelWords.done(server, free: free, count: count, lang)
        case .refused(let server):
            problem = L11LiveHostCancelWords.reason(server, lang, zh: "活动取消失败", en: "Couldn’t cancel this event")
        case .failed:
            await reread()
            problem = t("没有收到结果，请重试", "No answer yet. Try again")
        case .busy:
            problem = t("上一次取消还在处理，请稍候", "An earlier cancel is still on its way. Please wait")
        }
        busy = false
    }

    private func t(_ zh: String, _ en: String) -> String { L11TextPair.text(lang, zh: zh, en: en) }
}
