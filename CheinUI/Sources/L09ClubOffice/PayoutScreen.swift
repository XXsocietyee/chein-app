import CheinDesign
import SwiftUI

struct PayoutScreen: View {
    @State private var mode: String
    @State private var askBind = false
    @State private var askUnbind = false
    @State private var unbinding = false
    @State private var leaving = false
    @Environment(\.office) private var office
    @Environment(\.cheinLang) private var lang

    init(state: String) {
        _mode = State(initialValue: state)
    }

    var body: some View {
        OfficePage(title: CheinCopy(zh: "个人收款", en: "Personal payments")) {
            switch mode {
            case "loading":
                OfficeLoading(label: CheinCopy(zh: "正在加载个人收款", en: "Loading personal payouts"))
            case "error":
                OfficeStatus(
                    symbol: "exclamationmark.triangle",
                    title: CheinCopy(zh: "个人收款加载失败", en: "Personal payments failed to load"),
                    detail: CheinCopy(zh: "网络异常，请重试", en: "Network error. Please try again"),
                    actionTitle: CheinCopy(zh: "重新加载", en: "Reload"),
                    action: { mode = "normal" }
                )
            case "missing-param":
                OfficeStatus(
                    symbol: "exclamationmark.triangle",
                    title: CheinCopy(zh: "没有找到这个俱乐部", en: "Couldn't find this club"),
                    actionTitle: CheinCopy(zh: "返回", en: "Back"),
                    primary: false,
                    action: { office.back() }
                )
            case "no-club":
                OfficeStatus(
                    symbol: "person.2",
                    title: CheinCopy(zh: "还没有自己的俱乐部", en: "You don't have a club of your own yet"),
                    actionTitle: CheinCopy(zh: "创建俱乐部", en: "Create club"),
                    action: { clubPush(office, page: "club-create", leaving: $leaving) }
                )
            default:
                boundBody
            }
        }
        .clubPushSettle(leaving)
        .clubSwipeBack { office.back() }
        .clubPop(isPresented: $askBind) {
            OfficeDialog(
                title: CheinCopy(zh: "绑定个人收款", en: "Link personal payout"),
                message: CheinCopy(zh: "收入将分账到你本人的微信，绑定后可随时解除。", en: "Income is split to your own WeChat. You can unlink it anytime after linking."),
                confirm: CheinCopy(zh: "同意并绑定", en: "Agree and link"),
                onConfirm: {
                    askBind = false
                    mode = "binding"
                },
                onCancel: { askBind = false }
            )
        }
        .clubSheet(isPresented: $askUnbind) { unbindSheet }
        .task(id: mode) {
            guard mode == "binding" else { return }
            try? await Task.sleep(nanoseconds: OfficeWait.bind)
            guard !Task.isCancelled, mode == "binding" else { return }
            mode = "bound"
            office.report(CheinCopy(zh: "已绑定", en: "Linked"), .success)
        }
        .task(id: unbinding) {
            guard unbinding else { return }
            try? await Task.sleep(nanoseconds: OfficeWait.save)
            guard !Task.isCancelled, unbinding else { return }
            unbinding = false
            askUnbind = false
            mode = "normal"
            office.report(CheinCopy(zh: "已解除绑定", en: "Unlinked"), .success)
        }
    }

    private var unbindSheet: some View {
        OfficeSheet(title: CheinCopy(zh: "解除个人收款绑定？", en: "Unlink personal payouts?"), onClose: {
            guard !unbinding else { return }
            askUnbind = false
        }) {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                unbindRow(symbol: "info.circle", tint: CheinColor.textTertiary, copy: CheinCopy(zh: "解除后新的收入不再分账到你本人的微信", en: "New income will no longer be split to your personal WeChat"))
                unbindRow(symbol: "ticket", tint: CheinColor.textTertiary, copy: CheinCopy(zh: "已经入账的收入不受影响", en: "Income already credited is not affected"))
                unbindRow(symbol: "exclamationmark.triangle", tint: CheinColor.destructive, copy: CheinCopy(zh: "需要时可以重新绑定", en: "You can link again when needed"))
            }
            Button {
                guard !unbinding else { return }
                unbinding = true
            } label: {
                HStack(spacing: CheinSpace.side) {
                    Text(CheinCopy(zh: "解除绑定", en: "Unlink").text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .fixedSize(horizontal: false, vertical: true)
                    if unbinding {
                        ProgressView()
                            .tint(CheinColor.primaryFill)
                    }
                }
                .foregroundStyle(CheinColor.primaryFill)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
            }
            .buttonStyle(ClubPressStyle())
            .background(CheinColor.destructive, in: Capsule())
            .disabled(unbinding)
            Button {
                guard !unbinding else { return }
                askUnbind = false
            } label: {
                OfficeText(copy: CheinCopy(zh: "取消", en: "Cancel"), style: .body, weight: .semibold, color: CheinColor.textSecondary, alignment: .center)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            }
            .buttonStyle(ClubPressStyle())
            .disabled(unbinding)
        }
    }

    private func unbindRow(symbol: String, tint: Color, copy: CheinCopy) -> some View {
        HStack(alignment: .top, spacing: CheinSpace.side) {
            Image(systemName: symbol)
                .font(.chein(.footnote))
                .foregroundStyle(tint)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
            OfficeText(copy: copy, style: .subhead, color: CheinColor.textSecondary)
        }
    }

    private var statusCopy: CheinCopy {
        switch mode {
        case "bound": CheinCopy(zh: "已绑定", en: "Linked")
        case "paused": CheinCopy(zh: "已暂停", en: "Paused")
        default: CheinCopy(zh: "未绑定", en: "Not linked")
        }
    }

    private var statusTint: Color {
        switch mode {
        case "bound": CheinColor.success
        case "paused": CheinColor.warning
        default: CheinColor.textSecondary
        }
    }

    private var boundBody: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            OfficeCard {
                OfficeLine(title: CheinCopy(zh: "状态", en: "Status").text(lang), value: statusCopy.text(lang), valueColor: statusTint)
                if mode == "paused" {
                    OfficeLine(title: CheinCopy(zh: "原因", en: "Reason").text(lang), value: CheinCopy(zh: "绑定尚未确认", en: "Link not confirmed yet").text(lang))
                }
                OfficeLine(title: CheinCopy(zh: "收款", en: "Collect payment").text(lang), value: CheinCopy(zh: "平台开通后开始", en: "Starts once the platform is activated").text(lang))
            }
            VStack(spacing: CheinSpace.side) {
                if mode == "binding" {
                    ProgressView()
                        .tint(CheinColor.primaryText)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                        .background(CheinColor.primaryFill, in: Capsule())
                        .accessibilityLabel(Text(CheinCopy(zh: "正在绑定", en: "Linking").text(lang)))
                } else if mode != "bound" {
                    CheinButton(
                        mode == "paused"
                            ? CheinCopy(zh: "重新绑定", en: "Link again").text(lang)
                            : CheinCopy(zh: "同意并绑定", en: "Agree and link").text(lang)
                    ) { askBind = true }
                }
                if mode == "bound" || mode == "paused" {
                    CheinButton(CheinCopy(zh: "解除绑定", en: "Unlink").text(lang), kind: .secondary) {
                        askUnbind = true
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
            OfficeText(
                copy: CheinCopy(zh: "只认服务端给的绑定状态，不在端上推断资金结果。", en: "Uses only the binding status from the server. Fund results aren't inferred on the device."),
                style: .caption,
                color: CheinColor.textTertiary
            )
            .padding(.horizontal, CheinSpace.side)
        }
    }
}

#Preview("club-payout") {
    OfficeStateGallery(states: ["normal", "bound", "paused", "binding", "loading", "error", "missing-param", "no-club"]) {
        PayoutScreen(state: $0)
    }
}
