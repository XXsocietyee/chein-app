import CheinDesign
import SwiftUI

/// `club-payout` (个人收款): binding status card, the bind consent pop-up (Revolut card), the 1.1 s binding
/// spinner, and the unbind danger sheet with its busy confirm.
struct PayoutScreen: View {
    @State private var mode: String
    @State private var askBind = false
    @State private var askUnbind = false
    @State private var unbinding = false
    @State private var unbound = 0
    @State private var retrying = false
    @State private var reloaded = 0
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
                    busy: retrying,
                    hugAction: true,
                    action: {
                        guard !retrying else { return }
                        retrying = true
                    }
                )
            case "missing-param":
                OfficeStatus(
                    symbol: "exclamationmark.triangle",
                    title: CheinCopy(zh: "没有找到这个俱乐部", en: "Couldn't find this club"),
                    actionTitle: CheinCopy(zh: "返回", en: "Back"),
                    primary: false,
                    hugAction: true,
                    action: { office.back() }
                )
            case "no-club":
                OfficeStatus(
                    symbol: "person.2",
                    title: CheinCopy(zh: "还没有自己的俱乐部", en: "You don't have a club of your own yet"),
                    actionTitle: CheinCopy(zh: "创建俱乐部", en: "Create club"),
                    hugAction: true,
                    action: { office.open(CheinLink.to("club-create")) }
                )
            default:
                statusBody
            }
        }
        .overlay {
            if askBind {
                L09PayoutDialog(
                    title: CheinCopy(zh: "绑定个人收款", en: "Link personal payout"),
                    message: CheinCopy(zh: "收入将分账到你本人的微信，绑定后可随时解除。", en: "Income is split to your own WeChat. You can unlink it anytime after linking."),
                    confirm: CheinCopy(zh: "同意并绑定", en: "Agree and link"),
                    onConfirm: { mode = "binding" },
                    onDismiss: { askBind = false }
                )
            } else if askUnbind {
                OfficePresenter(onDismiss: { askUnbind = false }) {
                    L09PayoutUnbindSheet(busy: unbinding, finished: unbound) {
                        guard !unbinding else { return }
                        unbinding = true
                    }
                }
            }
        }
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
            unbound += 1
            mode = "normal"
            office.report(CheinCopy(zh: "已解除绑定", en: "Unlinked"), .success)
        }
        .task(id: retrying) {
            guard retrying else { return }
            try? await Task.sleep(nanoseconds: OfficeWait.save)
            guard !Task.isCancelled, retrying else { return }
            retrying = false
            reloaded += 1
            mode = "normal"
        }
        .cheinHaptic(.success, trigger: reloaded)
    }

    private var statusCopy: CheinCopy {
        switch mode {
        case "bound": CheinCopy(zh: "已绑定", en: "Linked")
        case "paused": CheinCopy(zh: "已暂停", en: "Paused")
        default: CheinCopy(zh: "未绑定", en: "Not linked")
        }
    }

    /// `B.row` tones: ok = green, warn = orange, none = the faint ink.
    private var statusTint: Color {
        switch mode {
        case "bound": CheinColor.success
        case "paused": CheinColor.warning
        default: CheinColor.textTertiary
        }
    }

    private var statusBody: some View {
        VStack(alignment: .leading, spacing: 0) {
            OfficeCard {
                OfficeLine(title: CheinCopy(zh: "状态", en: "Status").text(lang), value: statusCopy.text(lang), valueColor: statusTint)
                    .animation(CheinMotion.glass, value: mode)
                if mode == "paused" {
                    Divider().padding(.leading, CheinSpace.side)
                    OfficeLine(
                        title: CheinCopy(zh: "原因", en: "Reason").text(lang),
                        value: CheinCopy(zh: "绑定尚未确认", en: "Link not confirmed yet").text(lang),
                        valueColor: CheinColor.textTertiary
                    )
                }
                Divider().padding(.leading, CheinSpace.side)
                OfficeLine(
                    title: CheinCopy(zh: "收款", en: "Collect payment").text(lang),
                    value: CheinCopy(zh: "平台开通后开始", en: "Starts once the platform is activated").text(lang),
                    valueColor: CheinColor.textTertiary
                )
            }
            actions
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.titleToContent)
            OfficeText(
                copy: CheinCopy(zh: "只认服务端给的绑定状态，不在端上推断资金结果。", en: "Uses only the binding status from the server. Fund results aren't inferred on the device."),
                style: .caption,
                color: CheinColor.textTertiary
            )
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side)
        }
    }

    /// The prototype's `.clubs-b-cta` is a flex row: 重新绑定 and 解除绑定 sit side by side when paused.
    @ViewBuilder
    private var actions: some View {
        HStack(alignment: .top, spacing: CheinSpace.xsSpace) {
            if mode == "binding" {
                ProgressView()
                    .tint(CheinColor.primaryText)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                    .background(CheinColor.primaryFill, in: Capsule())
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(CheinCopy(zh: "正在绑定", en: "Linking").text(lang)))
                    .transition(.opacity)
            } else if mode != "bound" {
                CheinButton(
                    mode == "paused"
                        ? CheinCopy(zh: "重新绑定", en: "Link again").text(lang)
                        : CheinCopy(zh: "同意并绑定", en: "Agree and link").text(lang)
                ) { askBind = true }
                .transition(.opacity)
            }
            if mode == "bound" || mode == "paused" {
                CheinButton(CheinCopy(zh: "解除绑定", en: "Unlink").text(lang), kind: .secondary, haptic: .light) {
                    askUnbind = true
                }
                .transition(.opacity)
            }
        }
        .animation(CheinMotion.glass, value: mode)
    }
}

/// Revolut-style centred pop-up (`openDialog`): dark rounded card, bold title, grey explanation, a white
/// primary pill and a grey cancel pill. It springs in from 108 % and the scrim (72 % black) closes it.
fileprivate struct L09PayoutDialog: View {
    let title: CheinCopy
    let message: CheinCopy
    let confirm: CheinCopy
    let onConfirm: () -> Void
    let onDismiss: () -> Void
    @State private var shown = false
    @State private var leaving = false
    @Environment(\.cheinLang) private var lang

    private var visible: Bool { shown && !leaving }

    var body: some View {
        ZStack {
            CheinColor.ground
                .opacity(visible ? 0.72 : 0)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture { close() }
                .accessibilityLabel(Text(CheinCopy(zh: "关闭", en: "Close").text(lang)))
                .accessibilityAddTraits(.isButton)
            VStack(spacing: 0) {
                OfficeText(copy: title, style: .title3, weight: .bold, alignment: .center)
                    .frame(maxWidth: .infinity)
                OfficeText(copy: message, style: .subhead, color: CheinColor.textSecondary, alignment: .center)
                    .frame(maxWidth: .infinity)
                    .padding(.top, CheinSpace.xsSpace)
                VStack(spacing: CheinSpace.xsSpace) {
                    CheinButton(confirm.text(lang)) {
                        guard !leaving else { return }
                        onConfirm()
                        close()
                    }
                    CheinButton(CheinCopy(zh: "取消", en: "Cancel").text(lang), kind: .secondary, haptic: .light) {
                        close()
                    }
                }
                .padding(.top, CheinSpace.titleToContent)
            }
            .padding(.horizontal, CheinSpace.titleToContent)
            .padding(.top, CheinSpace.sectionTop)
            .padding(.bottom, CheinSpace.titleToContent)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.sheet))
            .padding(.horizontal, CheinSpace.side)
            .scaleEffect(visible ? 1 : 1.08)
            .opacity(visible ? 1 : 0)
            .accessibilityAddTraits(.isModal)
        }
        .preference(key: OfficeSheetCoverKey.self, value: true)
        .onAppear {
            withAnimation(CheinMotion.pop) { shown = true }
        }
    }

    private func close() {
        guard !leaving else { return }
        withAnimation(CheinMotion.glass) {
            leaving = true
        } completion: {
            onDismiss()
        }
    }
}

/// `B.dangerSheet` for 解除绑定: centred title, consequence rows (the warning row in red), the tinted danger
/// pill (warning haptic, busy spinner) and a plain 取消. It closes itself once the unbind has gone through.
fileprivate struct L09PayoutUnbindSheet: View {
    let busy: Bool
    let finished: Int
    let onConfirm: () -> Void
    @Environment(\.officeSheetDismiss) private var dismiss
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Capsule()
                .fill(CheinColor.textTertiary)
                .frame(width: CheinHit.minimum - CheinRadius.xs, height: CheinRadius.xs / 2)
                .frame(maxWidth: .infinity)
                .accessibilityHidden(true)
            OfficeText(copy: CheinCopy(zh: "解除个人收款绑定？", en: "Unlink personal payouts?"), style: .body, weight: .semibold, alignment: .center)
                .frame(maxWidth: .infinity)
                .padding(.top, CheinSpace.side)
                .accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: CheinSpace.xsSpace) {
                row(symbol: "info.circle", tint: CheinColor.textTertiary, copy: CheinCopy(zh: "解除后新的收入不再分账到你本人的微信", en: "New income will no longer be split to your personal WeChat"))
                row(symbol: "ticket", tint: CheinColor.textTertiary, copy: CheinCopy(zh: "已经入账的收入不受影响", en: "Income already credited is not affected"))
                row(symbol: "exclamationmark.triangle", tint: CheinColor.destructive, copy: CheinCopy(zh: "需要时可以重新绑定", en: "You can link again when needed"))
            }
            .padding(.top, CheinSpace.side)
            VStack(spacing: CheinSpace.xsSpace) {
                OfficeDangerButton(title: CheinCopy(zh: "解除绑定", en: "Unlink").text(lang), busy: busy, action: onConfirm)
                    .accessibilityValue(Text(busy ? CheinCopy(zh: "正在解除", en: "Unlinking").text(lang) : ""))
                OfficeSheetCancel()
            }
            .padding(.top, CheinSpace.titleToContent)
        }
        .onChange(of: finished) { _, _ in
            dismiss()
        }
    }

    private func row(symbol: String, tint: Color, copy: CheinCopy) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: CheinRadius.s) {
            Image(systemName: symbol)
                .font(.chein(.footnote))
                .foregroundStyle(tint)
                .accessibilityHidden(true)
            OfficeText(copy: copy, style: .footnote, color: CheinColor.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

#Preview("club-payout") {
    OfficeStateGallery(states: ["normal", "bound", "paused", "binding", "loading", "error", "missing-param", "no-club"]) {
        PayoutScreen(state: $0)
    }
}
