import CheinDesign
import Foundation
import SwiftUI

struct SettlementScreen: View {
    private struct Topic {
        let name: CheinCopy
        let amount: String
        let lines: [CheinCopy]
        let paid: CheinCopy
        let showPaid: Bool
        let chip: CheinCopy
        let ok: Bool
    }

    private struct Session {
        let name: CheinCopy
        let net: String
        let date: CheinCopy
        let gross: String
        let feeLabel: CheinCopy
        let feeText: String
        let merchant: String
        let payee: CheinCopy
    }

    private enum ActiveSheet: String, Identifiable {
        case topic, session, ledger, stage
        var id: String { rawValue }
    }

    @State private var mode: String
    @State private var sheet: ActiveSheet?
    @State private var askWithdraw = false
    @State private var leaving = false
    @Environment(\.office) private var office
    @Environment(\.cheinLang) private var lang

    init(state: String) {
        _mode = State(initialValue: state)
    }

    private let topics: [Topic] = [
        Topic(
            name: CheinCopy(zh: "外滩建筑线索", en: "Bund building clues"),
            amount: "¥6,240.00",
            lines: [
                CheinCopy(zh: "原始应结 ¥6,500.00", en: "Original amount due ¥6,500.00"),
                CheinCopy(zh: "已执行调整 -¥260.00", en: "Adjustment applied -¥260.00"),
                CheinCopy(zh: "核算净额 ¥6,240.00", en: "Net amount ¥6,240.00"),
                CheinCopy(zh: "已到账 8月28日", en: "Received Aug 28")
            ],
            paid: CheinCopy(zh: "实付 ¥7,800.00", en: "Paid ¥7,800.00"),
            showPaid: false,
            chip: CheinCopy(zh: "已入账", en: "Credited"),
            ok: true
        ),
        Topic(
            name: CheinCopy(zh: "苏州河夜航", en: "Suzhou Creek night cruise"),
            amount: "¥6,240.00",
            lines: [
                CheinCopy(zh: "原始应结 ¥6,240.00", en: "Original amount due ¥6,240.00"),
                CheinCopy(zh: "已执行调整 ¥0.00", en: "Adjustment applied ¥0.00"),
                CheinCopy(zh: "核算净额 ¥6,240.00", en: "Net amount ¥6,240.00"),
                CheinCopy(zh: "结算中", en: "Settling")
            ],
            paid: CheinCopy(zh: "实付 ¥7,800.00", en: "Paid ¥7,800.00"),
            showPaid: true,
            chip: CheinCopy(zh: "待入账", en: "Pending credit"),
            ok: false
        )
    ]

    private let creditLine = CheinCopy(zh: "入账单号 ST-20260828-0142", en: "Credit no. ST-20260828-0142")

    private let session = Session(
        name: CheinCopy(zh: "外滩夜行 · 霓虹拾光 · 8月31日场", en: "Bund Night Walk · Neon Glow · Aug 31 session"),
        net: "¥2,816.00",
        date: CheinCopy(zh: "8月31日 14:00", en: "Aug 31 14:00"),
        gross: "¥3,072.00",
        feeLabel: CheinCopy(zh: "平台服务费 6%", en: "Platform service fee 6%"),
        feeText: "¥184.32",
        merchant: "¥71.68",
        payee: CheinCopy(zh: "收款人 · 主理人本人", en: "Payee · Club manager (you)")
    )

    private var owner: Bool { mode != "admin" }
    private var withdraw: String {
        if mode == "zero-balance" { return "zero" }
        if mode == "admin" { return "unknown" }
        return "positive"
    }

    var body: some View {
        OfficePage(title: CheinCopy(zh: "俱乐部结算", en: "Club settlement")) {
            switch mode {
            case "loading":
                OfficeLoading(label: CheinCopy(zh: "正在加载结算数据", en: "Loading settlement data"))
            case "missing-param":
                OfficeStatus(
                    symbol: "exclamationmark.triangle",
                    title: CheinCopy(zh: "缺少俱乐部信息", en: "Club info is missing"),
                    detail: CheinCopy(zh: "请从俱乐部页面重新进入", en: "Re-enter from the club page"),
                    actionTitle: CheinCopy(zh: "返回", en: "Back"),
                    primary: false,
                    action: { office.back() }
                )
            case "error":
                OfficeStatus(
                    symbol: "exclamationmark.triangle",
                    title: CheinCopy(zh: "结算数据暂不可用", en: "Settlement data is unavailable right now"),
                    detail: CheinCopy(zh: "结算数据需要重新加载", en: "Settlement data needs to be reloaded"),
                    actionTitle: CheinCopy(zh: "重新加载", en: "Reload"),
                    action: { mode = "normal" }
                )
            case "offline":
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    OfficeBanner(copy: CheinCopy(zh: "网络未连接，显示的是上次缓存的内容", en: "No connection; showing content cached last time"))
                    OfficeStatus(
                        symbol: "wifi.slash",
                        title: CheinCopy(zh: "网络连接失败", en: "Network connection failed"),
                        detail: CheinCopy(zh: "网络没有连上", en: "Couldn’t connect to the network"),
                        actionTitle: CheinCopy(zh: "重新加载", en: "Reload"),
                        action: { mode = "normal" }
                    )
                }
            case "clubs":
                clubPicker
            default:
                ledgerBody
            }
        }
        .clubPushSettle(leaving)
        .clubSwipeBack { office.back() }
        .clubSheet(item: $sheet) { sheetBody($0) }
        .clubPop(isPresented: $askWithdraw) {
            OfficeDialog(
                title: CheinCopy(zh: "联系平台客服提现", en: "Contact platform support to withdraw"),
                message: CheinCopy(zh: "可提现 ¥8,128.00。客服会核对收款信息后为你发起提现。", en: "Withdrawable ¥8,128.00. Support will verify your payout info and start the withdrawal for you."),
                confirm: CheinCopy(zh: "联系客服", en: "Contact support"),
                onConfirm: {
                    askWithdraw = false
                    office.report(CheinCopy(zh: "已为你接通客服", en: "Connected you to support"), .success)
                },
                onCancel: { askWithdraw = false }
            )
        }
    }

    private var clubPicker: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            OfficeText(copy: CheinCopy(zh: "选择要查看结算的俱乐部", en: "Choose a club to view settlement"), style: .footnote, color: CheinColor.textSecondary)
                .padding(.horizontal, CheinSpace.side)
            OfficeCard {
                OfficeLine(title: CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club").text(lang), showsChevron: true) { mode = "normal" }
                OfficeLine(title: CheinCopy(zh: "苏州河摄影社", en: "Suzhou Creek Photo Club").text(lang), showsChevron: true) { mode = "normal" }
                OfficeLine(title: CheinCopy(zh: "寻味城市小队", en: "Taste the City squad").text(lang), showsChevron: true) { mode = "normal" }
            }
        }
    }

    private var ledgerBody: some View {
        VStack(alignment: .leading, spacing: 0) {
            if owner {
                OfficeSection(CheinCopy(zh: "俱乐部直接付款", en: "Club pays directly"))
                OfficeCard {
                    OfficeLine(
                        title: CheinCopy(zh: "核销 #20831", en: "Redeem #20831").text(lang),
                        subtitle: CheinCopy(zh: "记录编号 CL-0831-07 · 凭证 CY083101", en: "Record no. CL-0831-07 · Voucher CY083101").text(lang),
                        value: "¥45.00",
                        showsChevron: true
                    ) { sheet = .ledger }
                    OfficeLine(
                        title: CheinCopy(zh: "核销 #20817", en: "Redeem #20817").text(lang),
                        subtitle: CheinCopy(zh: "记录编号 CL-0830-02 · 凭证 CY083044", en: "Record no. CL-0830-02 · Voucher CY083044").text(lang),
                        value: "¥45.00",
                        showsChevron: true
                    ) { sheet = .ledger }
                }
                HStack(spacing: CheinSpace.xsSpace) {
                    OfficeText(copy: CheinCopy(zh: "有疑问请联系客服", en: "Contact support if you have questions"), style: .caption, color: CheinColor.textTertiary)
                    Button {
                        office.report(CheinCopy(zh: "已为你接通客服", en: "Connected you to support"), .success)
                    } label: {
                        OfficeText(copy: CheinCopy(zh: "联系客服", en: "Contact support"), style: .footnote, weight: .semibold)
                            .frame(minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(ClubPressStyle())
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.side)

                OfficeSection(CheinCopy(zh: "资金", en: "Funds")) {
                    Button { sheet = .stage } label: {
                        HStack(spacing: CheinSpace.xsSpace) {
                            OfficeText(copy: CheinCopy(zh: "说明", en: "Description"), style: .footnote, weight: .semibold)
                            Image(systemName: "info.circle")
                                .font(.chein(.footnote))
                                .foregroundStyle(CheinColor.textSecondary)
                        }
                        .frame(minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(ClubPressStyle())
                }
                HStack(alignment: .top, spacing: CheinSpace.side) {
                    OfficeStat(value: "¥3,072", label: CheinCopy(zh: "待结算（活动未结束）", en: "Awaiting settlement (event not ended)").text(lang)) { sheet = .stage }
                    OfficeStat(value: "¥1,280", label: CheinCopy(zh: "客诉处理中", en: "Complaint in progress").text(lang)) { sheet = .stage }
                    OfficeStat(value: withdraw == "zero" ? "¥0" : "¥8,128", label: CheinCopy(zh: "可提现", en: "Withdrawable").text(lang)) { sheet = .stage }
                }
                .padding(.horizontal, CheinSpace.side)

                OfficeCard {
                    OfficeLine(
                        title: CheinCopy(zh: "个人收款", en: "Personal payments").text(lang),
                        value: CheinCopy(zh: "已绑定", en: "Linked").text(lang),
                        valueColor: CheinColor.success,
                        showsChevron: true
                    ) { clubPush(office, page: "club-payout", leaving: $leaving) }
                }
                .padding(.top, CheinSpace.side)
            }

            if mode == "empty" {
                OfficeStatus(
                    symbol: "tray",
                    title: CheinCopy(zh: "还没有平台分润记录", en: "No platform revenue-share records yet"),
                    detail: CheinCopy(zh: "主题有报名并完成结算后，分润会出现在这里", en: "Once a theme has sign-ups and settlement completes, revenue share will appear here")
                )
            } else {
                profit
            }
        }
    }

    private var profit: some View {
        let reason = withdraw == "zero"
            ? CheinCopy(zh: "客诉期结束后可提现", en: "Withdrawable after the complaint period ends")
            : CheinCopy(zh: "仅主理人可发起提现", en: "Only the club manager can start a withdrawal")
        return VStack(alignment: .leading, spacing: 0) {
            OfficeCard {
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    OfficeText(copy: CheinCopy(zh: "已入账分润", en: "Credited revenue share"), style: .footnote, color: CheinColor.textTertiary)
                    Text("¥12,480.00")
                        .font(.chein(.largeTitle, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                }
                .padding(CheinSpace.side)
            }
            .padding(.top, CheinSpace.side)

            Group {
                if withdraw == "positive" {
                    CheinButton(CheinCopy(zh: "联系平台客服提现", en: "Contact platform support to withdraw").text(lang)) {
                        askWithdraw = true
                    }
                } else {
                    CheinButton(CheinCopy(zh: "联系平台客服提现", en: "Contact platform support to withdraw").text(lang), kind: .secondary) {
                        office.report(reason, .warning)
                    }
                    .opacity(0.45)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side)
            .accessibilityLabel(Text(withdrawLabel))

            if withdraw != "positive" {
                OfficeText(copy: reason, style: .caption, color: CheinColor.textTertiary, alignment: .center)
                    .frame(maxWidth: .infinity)
                    .padding(.top, CheinSpace.side)
            }

            if owner {
                OfficeSection(CheinCopy(zh: "各场次结算", en: "Settlement by session"))
                OfficeCard {
                    Button { sheet = .session } label: {
                        VStack(alignment: .leading, spacing: CheinSpace.xsSpace) {
                            HStack(alignment: .firstTextBaseline) {
                                OfficeText(copy: session.name, style: .subhead, weight: .semibold)
                                Spacer(minLength: CheinSpace.side)
                                Text(session.net)
                                    .font(.chein(.subhead, weight: .bold))
                                    .foregroundStyle(CheinColor.textPrimary)
                            }
                            OfficeText(copy: session.date, style: .footnote, color: CheinColor.textTertiary)
                            OfficeText(copy: CheinCopy(zh: "销售额 ¥3,072.00", en: "Sales ¥3,072.00"), style: .footnote, color: CheinColor.textTertiary)
                            OfficeText(copy: CheinCopy(zh: "平台服务费 6% ¥184.32", en: "Platform service fee 6% ¥184.32"), style: .footnote, color: CheinColor.textTertiary)
                            OfficeText(copy: CheinCopy(zh: "商家核销费 ¥71.68", en: "Merchant redemption fee ¥71.68"), style: .footnote, color: CheinColor.textTertiary)
                            OfficeText(copy: session.payee, style: .footnote, color: CheinColor.textTertiary)
                        }
                        .padding(CheinSpace.side)
                    }
                    .buttonStyle(ClubPressStyle())
                }
            }

            OfficeSection(CheinCopy(zh: "各主题结算", en: "Settlement by theme"))
            VStack(spacing: CheinSpace.cardGap) {
                ForEach(Array(topics.enumerated()), id: \.offset) { _, topic in
                    Button {
                        sheet = .topic
                    } label: {
                        VStack(alignment: .leading, spacing: CheinSpace.side) {
                            HStack(alignment: .firstTextBaseline) {
                                OfficeText(copy: topic.name, style: .title3, weight: .bold)
                                Spacer(minLength: CheinSpace.side)
                                Text(topic.amount)
                                    .font(.chein(.subhead, weight: .bold))
                                    .foregroundStyle(CheinColor.textPrimary)
                            }
                            HStack(alignment: .bottom, spacing: CheinSpace.side) {
                                VStack(alignment: .leading, spacing: CheinSpace.xsSpace) {
                                    ForEach(Array(topic.lines.enumerated()), id: \.offset) { _, line in
                                        OfficeText(copy: line, style: .footnote, color: CheinColor.textTertiary)
                                    }
                                    if topic.showPaid {
                                        OfficeText(copy: topic.paid, style: .footnote, color: CheinColor.textTertiary)
                                    }
                                }
                                Spacer(minLength: CheinSpace.side)
                                HStack(spacing: CheinSpace.xsSpace) {
                                    Text(topic.chip.text(lang))
                                        .font(.chein(.caption, weight: .semibold))
                                        .foregroundStyle(topic.ok ? CheinColor.success : CheinColor.warning)
                                        .padding(.horizontal, CheinSpace.side)
                                        .padding(.vertical, CheinSpace.xsSpace)
                                        .background((topic.ok ? CheinColor.success : CheinColor.warning).opacity(0.16), in: Capsule())
                                    Image(systemName: "chevron.right")
                                        .font(.chein(.footnote, weight: .semibold))
                                        .foregroundStyle(CheinColor.textTertiary)
                                }
                            }
                        }
                        .padding(CheinSpace.side)
                        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                    }
                    .buttonStyle(ClubPressStyle())
                    .accessibilityLabel(Text(themeA11y(topic).text(lang)))
                }
            }
            .padding(.horizontal, CheinSpace.side)

            OfficeText(
                copy: CheinCopy(zh: "金额以平台入账记录为准，前端不做计算", en: "Amounts follow platform ledger records; the app does no calculations"),
                style: .caption,
                color: CheinColor.textTertiary,
                alignment: .center
            )
            .frame(maxWidth: .infinity)
            .padding(.top, CheinSpace.side)
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private var withdrawLabel: String {
        switch withdraw {
        case "zero":
            return CheinCopy(zh: "联系平台客服提现，当前可提现为 0", en: "Contact platform support to withdraw ， Withdrawable is currently 0").text(lang)
        case "unknown":
            return CheinCopy(zh: "联系平台客服提现，可提现余额待确认", en: "Contact platform support to withdraw ， Withdrawable balance pending confirmation").text(lang)
        default:
            return CheinCopy(zh: "联系平台客服提现", en: "Contact platform support to withdraw").text(lang)
        }
    }

    @ViewBuilder
    private func sheetBody(_ item: ActiveSheet) -> some View {
        switch item {
        case .topic:
            OfficeSheet(title: CheinCopy(zh: "外滩建筑线索 · 主题结算", en: "Bund building clues· Theme settlement"), onClose: { sheet = nil }) {
                VStack(spacing: 0) {
                    ForEach(Array(topicSheetLines.enumerated()), id: \.offset) { _, line in
                        OfficeKV(key: line.0.text(lang), value: line.1.text(lang))
                    }
                }
                CheinButton(CheinCopy(zh: "复制对账单", en: "Copy statement").text(lang), kind: .secondary) {
                    OfficePasteboard.copy(topicSheetLines.map { $0.0.text(lang) + " " + $0.1.text(lang) }.joined(separator: "\n"))
                    office.report(CheinCopy(zh: "对账单已复制", en: "Statement copied"), .success)
                }
            }
        case .session:
            OfficeSheet(title: CheinCopy(zh: "本场结算明细", en: "This session's settlement details"), onClose: { sheet = nil }) {
                OfficeKV(key: CheinCopy(zh: "日期", en: "Date").text(lang), value: session.date.text(lang))
                OfficeKV(key: CheinCopy(zh: "销售额", en: "Sales").text(lang), value: session.gross)
                OfficeKV(key: session.feeLabel.text(lang), value: session.feeText)
                OfficeKV(key: CheinCopy(zh: "商家核销费", en: "Merchant redemption fee").text(lang), value: session.merchant)
                OfficeKV(key: CheinCopy(zh: "本场净入", en: "This session's net income").text(lang), value: session.net)
                OfficeKV(key: CheinCopy(zh: "收款", en: "Collect payment").text(lang), value: CheinCopy(zh: "主理人本人 · 微信", en: "Club manager in person · WeChat").text(lang))
                CheinButton(CheinCopy(zh: "查看这场活动", en: "View this event").text(lang), kind: .secondary) {
                    sheet = nil
                    clubPush(office, page: "club-topic-detail", leaving: $leaving)
                }
            }
        case .ledger:
            OfficeSheet(title: CheinCopy(zh: "核销 #20831", en: "Redeem #20831"), onClose: { sheet = nil }) {
                OfficeKV(key: CheinCopy(zh: "记录编号", en: "Record number").text(lang), value: "CL-0831-07")
                OfficeKV(key: CheinCopy(zh: "凭证", en: "Voucher").text(lang), value: "CY083101")
                OfficeKV(key: CheinCopy(zh: "金额", en: "Amount").text(lang), value: "¥45.00")
                OfficeKV(key: CheinCopy(zh: "状态", en: "Status").text(lang), value: CheinCopy(zh: "已计酬", en: "Paid out").text(lang))
                CheinButton(CheinCopy(zh: "有疑问请联系客服", en: "Contact support if you have questions").text(lang), kind: .secondary) {
                    office.report(CheinCopy(zh: "已为你接通客服", en: "Connected you to support"), .success)
                }
            }
        case .stage:
            OfficeSheet(title: CheinCopy(zh: "资金阶段", en: "Funding stage"), onClose: { sheet = nil }) {
                OfficeText(copy: CheinCopy(zh: "待结算（活动未结束）：活动结束后进入客诉期。", en: "Awaiting settlement (event not ended): The complaint period starts after the event ends."), style: .subhead, color: CheinColor.textSecondary)
                OfficeText(copy: CheinCopy(zh: "客诉处理中：客诉期内的金额暂不可提现。", en: "Complaint in progress: Amounts within the complaint period can't be withdrawn yet."), style: .subhead, color: CheinColor.textSecondary)
                OfficeText(copy: CheinCopy(zh: "可提现：可以联系平台客服发起提现。", en: "Withdrawable: contact platform support to start a withdrawal."), style: .subhead, color: CheinColor.textSecondary)
                CheinButton(CheinCopy(zh: "知道了", en: "Got it").text(lang), kind: .secondary) { sheet = nil }
            }
        }
    }

    private func themeA11y(_ topic: Topic) -> CheinCopy {
        switch topic.name.zh {
        case "外滩建筑线索":
            return CheinCopy(zh: "外滩建筑线索 主题结算", en: "Bund building clues Theme settlement")
        case "苏州河夜航":
            return CheinCopy(zh: "苏州河夜航 主题结算", en: "Suzhou Creek night cruise Theme settlement")
        default:
            return CheinCopy(zh: "\(topic.name.zh) 主题结算", en: "\(topic.name.en) Theme settlement")
        }
    }

    private var topicSheetLines: [(CheinCopy, CheinCopy)] {
        let topic = topics[0]
        let dash = CheinCopy(zh: "—", en: "—")
        func pair(_ line: CheinCopy) -> (CheinCopy, CheinCopy) {
            switch line.zh {
            case "原始应结 ¥6,500.00":
                return (CheinCopy(zh: "原始应结", en: "Original amount due"), CheinCopy(zh: "¥6,500.00", en: "¥6,500.00"))
            case "原始应结 ¥6,240.00":
                return (CheinCopy(zh: "原始应结", en: "Original amount due"), CheinCopy(zh: "¥6,240.00", en: "¥6,240.00"))
            case "已执行调整 -¥260.00":
                return (CheinCopy(zh: "已执行调整", en: "Adjustment applied"), CheinCopy(zh: "-¥260.00", en: "-¥260.00"))
            case "已执行调整 ¥0.00":
                return (CheinCopy(zh: "已执行调整", en: "Adjustment applied"), CheinCopy(zh: "¥0.00", en: "¥0.00"))
            case "核算净额 ¥6,240.00":
                return (CheinCopy(zh: "核算净额", en: "Net amount"), CheinCopy(zh: "¥6,240.00", en: "¥6,240.00"))
            case "已到账 8月28日":
                return (CheinCopy(zh: "已到账", en: "Received"), CheinCopy(zh: "8月28日", en: "Aug 28"))
            case "结算中":
                return (CheinCopy(zh: "结算中", en: "Settling"), dash)
            case "实付 ¥7,800.00":
                return (CheinCopy(zh: "实付", en: "Paid"), CheinCopy(zh: "¥7,800.00", en: "¥7,800.00"))
            default:
                return (line, dash)
            }
        }
        var rows = topic.lines.map(pair)
        rows.append(pair(topic.paid))
        rows.append((CheinCopy(zh: "平台服务费", en: "Platform service fee"), CheinCopy(zh: "6%", en: "6%")))
        let creditNo = String(creditLine.zh.split(separator: " ").last ?? "")
        rows.append((CheinCopy(zh: "入账单号", en: "Credit no."), CheinCopy(zh: creditNo, en: creditNo)))
        return rows
    }
}

private let clubSheetPortion: CGFloat = 0.62

struct ClubPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

func clubPush(_ office: OfficeActions, page: String, leaving: Binding<Bool>) {
    withAnimation(CheinMotion.push) { leaving.wrappedValue = true }
    office.open(CheinLink.to(page))
    Task { @MainActor in
        try? await Task.sleep(nanoseconds: 360_000_000)
        leaving.wrappedValue = false
    }
}

struct ClubSheetLayer<Content: View>: View {
    var presented: Bool
    var covered: Bool
    var showsScrim: Bool
    var card: Bool
    var startsOpen: Bool
    let onDismiss: () -> Void
    let onHidden: () -> Void
    @ViewBuilder var content: () -> Content

    @State private var rest: CGFloat = 1
    @State private var drag: CGFloat = 0
    @State private var dragging = false
    @State private var armed = false
    @State private var hiding = false
    @State private var tucked = false
    @State private var sheetHeight: CGFloat = 1
    @State private var pulls = 0

    var body: some View {
        GeometryReader { geo in
            let screen = max(geo.size.height, 1)
            let limit = sheetHeight > 1 ? sheetHeight : screen * clubSheetPortion
            let raw = screen * rest + drag
            let travel = raw < 0 ? raw * 0.35 : max(0, raw)
            let fade = max(0, 1 - min(travel, limit) / limit)
            ZStack(alignment: .bottom) {
                if showsScrim {
                    CheinColor.ground.opacity(0.72 * fade)
                        .ignoresSafeArea()
                        .contentShape(Rectangle())
                        .onTapGesture { requestDismiss() }
                }
                VStack(spacing: 0) {
                    if !card {
                        Capsule()
                            .fill(CheinColor.textTertiary)
                            .frame(width: CheinSpace.rowHeight, height: CheinRadius.xs / 2)
                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                            .contentShape(Rectangle())
                    }
                    content()
                }
                .frame(maxWidth: .infinity, maxHeight: card ? nil : screen * clubSheetPortion, alignment: .bottom)
                .background {
                    if !card {
                        CheinColor.ground.ignoresSafeArea(edges: .bottom)
                    }
                }
                .background {
                    GeometryReader { cardGeo in
                        CheinColor.ground.opacity(0)
                            .onAppear { sheetHeight = max(cardGeo.size.height, 1) }
                            .onChange(of: cardGeo.size.height) { _, new in sheetHeight = max(new, 1) }
                    }
                }
                .offset(y: travel)
                .scaleEffect(tucked ? 0.92 : 1, anchor: .bottom)
                .offset(y: tucked ? -CheinRadius.xs : 0)
                .brightness(tucked ? -0.2 : 0)
                .simultaneousGesture(pull(limit, card: card))
            }
            .onAppear {
                rest = startsOpen ? 0 : 1
                if !startsOpen {
                    withAnimation(CheinMotion.sheet) { rest = 0 }
                }
                if covered {
                    withAnimation(CheinMotion.sheet) { tucked = true }
                }
                armed = true
            }
            .onChange(of: covered) { _, on in
                withAnimation(CheinMotion.sheet) { tucked = on }
            }
            .onChange(of: presented) { _, on in
                guard armed else { return }
                if on {
                    hiding = false
                    drag = 0
                    withAnimation(CheinMotion.sheet) { rest = 0 }
                } else {
                    hide()
                }
            }
        }
        .ignoresSafeArea()
        .cheinHaptic(.light, trigger: pulls)
    }

    private func pull(_ height: CGFloat, card: Bool) -> some Gesture {
        DragGesture(minimumDistance: 8, coordinateSpace: .local)
            .onChanged { value in
                let header = CheinSpace.rowHeight + CheinHit.minimum
                if !card && value.startLocation.y > header { return }
                dragging = true
                drag = value.translation.height
            }
            .onEnded { value in
                guard dragging else { return }
                dragging = false
                if value.predictedEndTranslation.height > height * 0.5 {
                    requestDismiss()
                } else {
                    withAnimation(CheinMotion.sheet) { drag = 0 }
                }
            }
    }

    private func requestDismiss() {
        pulls += 1
        onDismiss()
    }

    private func hide() {
        guard !hiding else { return }
        hiding = true
        dragging = false
        withAnimation(CheinMotion.sheet) { rest = 1; drag = 0 }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 330_000_000)
            if presented {
                hiding = false
            } else {
                onHidden()
            }
        }
    }
}

struct ClubSheetStackModifier<Item: Identifiable, Sheet: View>: ViewModifier where Item.ID: Equatable {
    @Binding var back: Item?
    @Binding var front: Item?
    var frontCovered: Bool
    var card: Bool
    var clearsBack: Bool
    let sheet: (Item) -> Sheet
    @State private var backHeld: Item?
    @State private var frontHeld: Item?

    func body(content: Content) -> some View {
        content.overlay {
            ZStack {
                if let backHeld {
                    ClubSheetLayer(
                        presented: back != nil,
                        covered: front != nil,
                        showsScrim: front == nil,
                        card: card,
                        startsOpen: true,
                        onDismiss: {
                            back = nil
                            front = nil
                        },
                        onHidden: {
                            if back == nil { self.backHeld = nil }
                        }
                    ) { sheet(backHeld) }
                    .id(backHeld.id)
                }
                if let frontHeld {
                    ClubSheetLayer(
                        presented: front != nil,
                        covered: frontCovered,
                        showsScrim: true,
                        card: card,
                        startsOpen: false,
                        onDismiss: {
                            front = nil
                            if clearsBack { back = nil }
                        },
                        onHidden: {
                            if front == nil { self.frontHeld = nil }
                        }
                    ) { sheet(frontHeld) }
                    .id(frontHeld.id)
                }
            }
        }
        .onAppear { adopt() }
        .onChange(of: back?.id) { _, _ in adopt() }
        .onChange(of: front?.id) { _, _ in adopt() }
    }

    private func adopt() {
        if let back { backHeld = back }
        if let front { frontHeld = front }
    }
}

struct ClubFrontSheetModifier<Item: Identifiable, Sheet: View>: ViewModifier where Item.ID: Equatable {
    @Binding var item: Item?
    var covered: Bool
    var card: Bool
    let sheet: (Item) -> Sheet
    @State private var idle: Item?

    func body(content: Content) -> some View {
        content.modifier(
            ClubSheetStackModifier(
                back: $idle,
                front: $item,
                frontCovered: covered,
                card: card,
                clearsBack: false,
                sheet: sheet
            )
        )
    }
}

struct ClubPopModifier<Dialog: View>: ViewModifier {
    @Binding var isPresented: Bool
    let dialog: () -> Dialog
    @State private var held = false
    @State private var shown = false
    @State private var generation = 0

    func body(content: Content) -> some View {
        content.overlay {
            if held {
                ZStack {
                    CheinColor.ground.opacity(shown ? 0.72 : 0)
                        .ignoresSafeArea()
                    dialog()
                        .scaleEffect(shown ? 1 : 0.6)
                        .opacity(shown ? 1 : 0)
                }
                .animation(CheinMotion.pop, value: shown)
            }
        }
        .onAppear { sync() }
        .onChange(of: isPresented) { _, _ in sync() }
    }

    private func sync() {
        generation += 1
        let token = generation
        if isPresented {
            held = true
            withAnimation(CheinMotion.pop) { shown = true }
        } else if held {
            withAnimation(CheinMotion.pop) { shown = false }
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 360_000_000)
                if token == generation, !isPresented { held = false }
            }
        }
    }
}

struct ClubSwipeBack: ViewModifier {
    var confirms: Bool
    let onBack: () -> Void
    @State private var drag: CGFloat = 0
    @State private var dragging = false
    @State private var width: CGFloat = 1

    func body(content: Content) -> some View {
        content
            .offset(x: max(0, drag))
            .background {
                GeometryReader { geo in
                    CheinColor.ground.opacity(0)
                        .onAppear { width = max(geo.size.width, 1) }
                        .onChange(of: geo.size.width) { _, new in width = max(new, 1) }
                }
            }
            .simultaneousGesture(edge)
    }

    private var edge: some Gesture {
        DragGesture(minimumDistance: 8, coordinateSpace: .local)
            .onChanged { value in
                guard value.startLocation.x < CheinSpace.titleToContent + CheinSpace.xsSpace else { return }
                dragging = true
                drag = max(0, value.translation.width)
            }
            .onEnded { value in
                guard dragging else { return }
                dragging = false
                let projected = value.predictedEndTranslation.width
                if projected > width * 0.5 {
                    if confirms {
                        withAnimation(CheinMotion.swipeBackCancel) { drag = 0 }
                        onBack()
                    } else {
                        withAnimation(CheinMotion.swipeBackFinish) { drag = width }
                        Task { @MainActor in
                            try? await Task.sleep(nanoseconds: 320_000_000)
                            onBack()
                        }
                    }
                } else {
                    withAnimation(CheinMotion.swipeBackCancel) { drag = 0 }
                }
            }
    }
}

struct ClubPushSettle: ViewModifier {
    var leaving: Bool
    @State private var width: CGFloat = 1

    func body(content: Content) -> some View {
        content
            .offset(x: leaving ? -width * 0.3 : 0)
            .animation(CheinMotion.push, value: leaving)
            .background {
                GeometryReader { geo in
                    CheinColor.ground.opacity(0).onAppear { width = max(geo.size.width, 1) }
                }
            }
    }
}

private struct ClubFlag: Identifiable, Equatable {
    let id: String
}

struct ClubBoolSheetModifier<Sheet: View>: ViewModifier {
    @Binding var isPresented: Bool
    let sheet: () -> Sheet
    @State private var flag: ClubFlag?

    func body(content: Content) -> some View {
        content
            .onAppear { flag = isPresented ? ClubFlag(id: "sheet") : nil }
            .onChange(of: isPresented) { _, on in
                flag = on ? ClubFlag(id: "sheet") : nil
            }
            .clubSheet(item: Binding(get: { flag }, set: { new in
                flag = new
                isPresented = new != nil
            })) { _ in
                sheet()
            }
    }
}

extension View {
    func clubSheet<V: View>(isPresented: Binding<Bool>, @ViewBuilder content: @escaping () -> V) -> some View {
        modifier(ClubBoolSheetModifier(isPresented: isPresented, sheet: content))
    }

    func clubSheet<Item: Identifiable, V: View>(
        item: Binding<Item?>,
        covered: Bool = false,
        card: Bool = false,
        @ViewBuilder content: @escaping (Item) -> V
    ) -> some View where Item.ID: Equatable {
        modifier(ClubFrontSheetModifier(item: item, covered: covered, card: card, sheet: content))
    }

    func clubSheetStack<Item: Identifiable, V: View>(
        back: Binding<Item?>,
        front: Binding<Item?>,
        clearsBack: Bool = false,
        @ViewBuilder content: @escaping (Item) -> V
    ) -> some View where Item.ID: Equatable {
        modifier(ClubSheetStackModifier(back: back, front: front, frontCovered: false, card: false, clearsBack: clearsBack, sheet: content))
    }

    func clubPop<Dialog: View>(isPresented: Binding<Bool>, @ViewBuilder content: @escaping () -> Dialog) -> some View {
        modifier(ClubPopModifier(isPresented: isPresented, dialog: content))
    }

    func clubSwipeBack(confirms: Bool = false, onBack: @escaping () -> Void) -> some View {
        modifier(ClubSwipeBack(confirms: confirms, onBack: onBack))
    }

    func clubPushSettle(_ leaving: Bool) -> some View {
        modifier(ClubPushSettle(leaving: leaving))
    }
}

#Preview("club-settlement") {
    OfficeStateGallery(states: ["normal", "admin", "zero-balance", "empty", "clubs", "loading", "error", "offline", "missing-param"]) {
        SettlementScreen(state: $0)
    }
}
