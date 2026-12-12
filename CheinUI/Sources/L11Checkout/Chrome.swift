import SwiftUI
import CheinDesign

struct L11Scroll<Content: View>: View {
    var scrollTo: String?
    var scrollToken: Int = 0
    @ViewBuilder var content: () -> Content

    var body: some View {
        ZStack {
            LinearGradient(colors: [CheinColor.surface, CheinColor.ground], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            ScrollViewReader { proxy in
                ScrollView {
                    content()
                        .padding(.bottom, CheinSpace.sectionTop)
                }
                .onChange(of: scrollTo) { _, id in
                    scroll(proxy, to: id)
                }
                .onChange(of: scrollToken) { _, _ in
                    scroll(proxy, to: scrollTo)
                }
            }
        }
    }

    private func scroll(_ proxy: ScrollViewProxy, to id: String?) {
        guard let id else { return }
        withAnimation(CheinMotion.sheet) {
            proxy.scrollTo(id, anchor: .center)
        }
    }
}

extension View {
    func l11Nav<Trailing: View>(title: String, showsBack: Bool = true, showsTitle: Bool = true, overImage: Bool = false, back: @escaping () -> Void, @ViewBuilder trailing: () -> Trailing) -> some View {
        self.toolbar {
            if showsBack {
                ToolbarItem(placement: .topBarLeading) {
                    CheinBackButton(action: back)
                        .background {
                            if overImage {
                                Circle().fill(.ultraThinMaterial)
                            }
                        }
                }
            }
            if showsTitle {
                ToolbarItem(placement: .principal) {
                    Text(title)
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                trailing()
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbarBackground(.hidden, for: .navigationBar)
    }
}

struct L11Section<Content: View>: View {
    var title: String = ""
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            if title.isEmpty == false {
                Text(title)
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.sectionTop)
    }
}

struct L11Card<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
    }
}

struct L11ValueRow: View {
    let title: String
    var value: String?
    var valueColor: Color = CheinColor.textPrimary
    var systemImage: String?
    var showsChevron: Bool = false
    var underlinesValue: Bool = false
    var action: (() -> Void)?

    @ViewBuilder
    var body: some View {
        if let action {
            Button(action: action) { row }
                .buttonStyle(.plain)
        } else {
            row
        }
    }

    private var row: some View {
        HStack(alignment: .center, spacing: CheinRadius.s) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
            }
            Text(title)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: CheinRadius.xs)
            if let value {
                Text(value)
                    .font(.chein(.body))
                    .foregroundStyle(valueColor)
                    .underline(underlinesValue)
                    .multilineTextAlignment(.trailing)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
            }
        }
        .frame(minHeight: CheinSpace.rowHeight)
        .padding(.horizontal, CheinSpace.side)
        .contentShape(Rectangle())
    }
}

struct L11Pill: View {
    enum Kind { case primary, secondary, destructive }

    var title: String
    var systemImage: String?
    var kind: Kind = .primary
    var dimmed: Bool = false
    var busy: Bool = false
    var fills: Bool = true
    var haptic: CheinHaptic = .medium
    var action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            HStack(spacing: CheinRadius.xs) {
                if busy {
                    ProgressView()
                        .tint(foreground)
                } else {
                    if let systemImage {
                        Image(systemName: systemImage)
                            .font(.chein(.body, weight: .semibold))
                    }
                    if title.isEmpty == false {
                        Text(title)
                            .font(.chein(.body, weight: .semibold))
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .foregroundStyle(foreground)
            .frame(maxWidth: fills ? .infinity : nil, minHeight: CheinSpace.cta)
            .padding(.horizontal, CheinSpace.side)
            .background(background, in: Capsule())
        }
        .buttonStyle(.plain)
        .frame(minHeight: CheinHit.minimum)
        .cheinHaptic(haptic, trigger: taps)
    }

    private var foreground: Color {
        if dimmed { return CheinColor.textTertiary }
        switch kind {
        case .primary: return CheinColor.primaryText
        case .secondary: return CheinColor.textPrimary
        case .destructive: return CheinColor.destructive
        }
    }

    private var background: Color {
        if dimmed { return CheinColor.surface }
        switch kind {
        case .primary: return CheinColor.primaryFill
        case .secondary: return CheinColor.secondaryFill
        case .destructive: return CheinColor.destructive.opacity(0.16)
        }
    }
}

struct L11GlassIcon: View {
    var systemImage: String
    var label: String
    var action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Image(systemName: systemImage)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(.ultraThinMaterial, in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .cheinHaptic(.light, trigger: taps)
    }
}

struct L11Radio: View {
    var isOn: Bool

    var body: some View {
        ZStack {
            Circle()
                .fill(isOn ? CheinColor.success : Color.clear)
                .overlay {
                    Circle().strokeBorder(isOn ? CheinColor.success : CheinColor.textTertiary, lineWidth: 1.5)
                }
                .frame(width: CheinRadius.card, height: CheinRadius.card)
            if isOn {
                Image(systemName: "checkmark")
                    .font(.chein(.caption, weight: .bold))
                    .foregroundStyle(CheinColor.primaryText)
            }
        }
        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
        .contentShape(Rectangle())
        .accessibilityAddTraits(isOn ? .isSelected : .isButton)
    }
}

struct L11Badge: View {
    var text: String
    var tone: Color
    var fill: Color = CheinColor.secondaryFill

    var body: some View {
        Text(text)
            .font(.chein(.caption, weight: .semibold))
            .foregroundStyle(tone)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, CheinRadius.s)
            .padding(.vertical, CheinRadius.xs)
            .background(fill, in: Capsule())
    }
}

struct L11Avatar: View {
    var name: String
    var index: Int

    var body: some View {
        Text(String(name.prefix(1)))
            .font(.chein(.body, weight: .bold))
            .foregroundStyle(CheinColor.textPrimary)
            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
            .background(Self.tone(index), in: Circle())
    }

    static func tone(_ index: Int) -> Color {
        let tones = [
            CheinColor.accent, CheinColor.warning, CheinColor.success,
            CheinColor.destructive, CheinColor.sealInk, CheinColor.textSecondary
        ]
        return tones[index % tones.count]
    }
}

struct L11Status: View {
    var systemImage: String
    var title: String
    var detail: String?
    var actionTitle: String?
    var busy: Bool = false
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: CheinSpace.side) {
            ZStack {
                Circle().fill(CheinColor.secondaryFill)
                Image(systemName: systemImage)
                    .font(.chein(.title3))
                    .foregroundStyle(CheinColor.textSecondary)
            }
            .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
            Text(title)
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let detail {
                Text(detail)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let actionTitle, let action {
                L11Pill(title: actionTitle, busy: busy, action: action)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(CheinSpace.side)
        .padding(.top, CheinSpace.sectionTop)
    }
}

struct L11Skeleton: View {
    enum Kind { case detail, list }
    var kind: Kind = .detail
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Group {
            if kind == .list { list } else { detail }
        }
        .accessibilityLabel(L11TextPair(zh: "正在加载", en: "Loading").text(lang))
    }

    private var detail: some View {
        VStack(alignment: .leading, spacing: 0) {
            Rectangle()
                .fill(CheinColor.surface)
                .frame(height: CheinSpace.rowHeight * 4 + CheinRadius.s)
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                bar(fraction: 0.7, height: CheinRadius.l)
                bar(fraction: 0.5, height: CheinSpace.side)
                bar(fraction: 1, height: CheinSpace.rowHeight + CheinSpace.fieldHeight)
                bar(fraction: 1, height: CheinSpace.rowHeight + CheinSpace.fieldHeight)
            }
            .padding(CheinSpace.side)
            .padding(.top, CheinSpace.side)
        }
    }

    private var list: some View {
        VStack(spacing: CheinRadius.s) {
            ForEach(0..<5, id: \.self) { _ in
                HStack(alignment: .center, spacing: CheinRadius.s) {
                    CheinRadius.continuous(CheinRadius.s)
                        .fill(CheinColor.surface)
                        .frame(width: CheinHit.minimum * 2 + CheinSpace.titleToContent, height: CheinSpace.rowHeight + CheinRadius.xs)
                    VStack(alignment: .leading, spacing: CheinRadius.s) {
                        bar(fraction: 0.8, height: CheinSpace.side)
                        bar(fraction: 0.55, height: CheinRadius.s)
                    }
                }
                .padding(.horizontal, CheinSpace.side)
            }
        }
        .padding(.vertical, CheinSpace.side)
    }

    private func bar(fraction: CGFloat, height: CGFloat) -> some View {
        GeometryReader { proxy in
            CheinRadius.continuous(CheinRadius.s)
                .fill(CheinColor.surface)
                .frame(width: proxy.size.width * fraction, height: height, alignment: .leading)
        }
        .frame(height: height)
    }
}

struct L11Note: View {
    var title: String
    var detail: String?
    var tone: Color = CheinColor.destructive
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        HStack(alignment: .center, spacing: CheinRadius.s) {
            Image(systemName: "info.circle")
                .font(.chein(.body))
                .foregroundStyle(tone)
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                Text(title)
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                if let detail {
                    Text(detail)
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: CheinRadius.xs)
            if let actionTitle, let action {
                Button(action: action) {
                    Text(actionTitle)
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinRadius.s)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
    }
}

struct L11ToastBanner: View {
    var text: String

    var body: some View {
        Text(text)
            .font(.chein(.footnote, weight: .semibold))
            .foregroundStyle(CheinColor.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
            .multilineTextAlignment(.center)
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinRadius.s)
            .frame(minHeight: CheinHit.minimum)
            .background(CheinColor.surface, in: Capsule())
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.side)
    }
}

struct L11Prompt: View {
    var store: L11Store
    var dialog: L11Dialog
    @Environment(\.cheinLang) private var lang

    private var isSheet: Bool {
        switch dialog {
        case .address, .more: true
        default: false
        }
    }

    var body: some View {
        ZStack {
            CheinColor.ground.opacity(0.72)
                .ignoresSafeArea()
                .onTapGesture { close() }
            if isSheet {
                VStack {
                    Spacer(minLength: 0)
                    card
                        .padding(.horizontal, CheinRadius.s)
                        .padding(.bottom, CheinRadius.s)
                }
            } else {
                card
                    .padding(.horizontal, CheinSpace.side)
            }
        }
    }

    private var card: some View {
        VStack(alignment: .center, spacing: CheinRadius.s) {
            if isSheet {
                Capsule()
                    .fill(CheinColor.textTertiary)
                    .frame(width: CheinSpace.rowHeight - CheinSpace.side, height: CheinRadius.xs / 2)
            }
            if showsWarn {
                Image(systemName: "exclamationmark.triangle")
                    .font(.chein(.title2))
                    .foregroundStyle(CheinColor.warning)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .accessibilityHidden(true)
            }
            if title.isEmpty == false {
                Text(title)
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if message.isEmpty == false {
                Text(message)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            VStack(spacing: CheinRadius.s) {
                ForEach(items) { item in
                    L11PromptButton(title: item.title, role: item.role, action: item.action)
                }
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.sheet))
    }

    private var showsWarn: Bool {
        switch dialog {
        case .ownerConfirm, .deleteParticipant: true
        default: false
        }
    }

    private var title: String {
        switch dialog {
        case .ticketFull: t("本票种已满", "This ticket type is full")
        case .ownerConfirm: t("确认取消这场活动？", "Cancel this event?")
        case .ownerDone: t("活动已取消", "Event canceled")
        case .deleteParticipant: t("删除这位参与人？", "Remove this attendee?")
        case .reward(let index):
            index == 0
                ? t("🥇 参与纪念徽章", "🥇 Participation badge")
                : t("✨ 80 成长值", "✨ 80 XP")
        case .address: store.activity.address.text(lang)
        case .more: ""
        default: ""
        }
    }

    private var message: String {
        switch dialog {
        case .ticketFull:
            t("加入后按先到先得顺序候补；名额保留有时限。", "Waitlist is first come, first served after joining. Spots are held for a limited time.")
        case .ownerConfirm:
            t("未核销报名将全额退款并下架，不可撤销。", "Unredeemed sign-ups will be fully refunded and taken down. This can't be undone.")
        case .ownerDone:
            t("已全额退款给所有已报名用户", "Fully refunded to all registered users")
        case .deleteParticipant:
            t("删除后不影响已完成的报名。", "Deleting won't affect completed sign-ups.")
        case .reward(let index):
            index == 0
                ? t("完成任意 1 项任务后自动发放到你的账户", "Complete any 1 task it's credited to your account automatically")
                : t("完成全部任务后自动发放到你的账户", "Complete all tasks it's credited to your account automatically")
        default:
            ""
        }
    }

    private var items: [L11PromptItem] {
        switch dialog {
        case .ticketFull:
            return [
                L11PromptItem(title: t("去候补", "Join waitlist"), role: .primary) { store.joinWaitlistFromActivity() },
                L11PromptItem(title: t("取消", "Cancel"), role: .ghost) { close() }
            ]
        case .ownerConfirm:
            return [
                L11PromptItem(title: t("确认取消", "Confirm cancellation"), role: .danger) { store.confirmOwnerCancel() },
                L11PromptItem(title: t("取消", "Cancel"), role: .ghost) { close() }
            ]
        case .ownerDone:
            return [L11PromptItem(title: t("知道了", "Got it"), role: .primary) { store.finishOwnerCancel() }]
        case .deleteParticipant:
            return [
                L11PromptItem(title: t("删除", "Delete"), role: .danger) { store.deleteEditingParticipant(lang: lang) },
                L11PromptItem(title: t("取消", "Cancel"), role: .ghost) { close() }
            ]
        case .reward:
            return [L11PromptItem(title: t("知道了", "Got it"), role: .primary) { close() }]
        case .address(let full):
            var rows = [
                L11PromptItem(title: t("在地图中打开", "Open in Maps"), role: .plain) {
                    store.dialog = nil
                    store.go(CheinLink.to("roam-map"))
                }
            ]
            if full {
                rows.append(L11PromptItem(title: t("用 Apple 地图导航", "Navigate with Apple Maps"), role: .plain) {
                    store.dialog = nil
                    store.toast(t("正在打开 Apple 地图", "Opening Apple Maps"))
                })
                rows.append(L11PromptItem(title: t("用高德地图导航", "Navigate with Amap"), role: .plain) {
                    store.dialog = nil
                    store.toast(t("正在打开高德地图", "Opening Amap"))
                })
            }
            rows.append(L11PromptItem(title: t("复制地址", "Copy address"), role: .plain) {
                store.dialog = nil
                store.toast(t("地址已复制", "Address copied"))
            })
            rows.append(L11PromptItem(title: t("取消", "Cancel"), role: .ghost) { close() })
            return rows
        case .more:
            return [
                L11PromptItem(title: t("分享活动", "Share event"), role: .plain) { store.openShare() },
                L11PromptItem(title: t("复制活动链接", "Copy event link"), role: .plain) {
                    store.dialog = nil
                    store.toast(t("链接已复制", "Link copied"))
                },
                L11PromptItem(title: t("查看主题路线", "View theme route"), role: .plain) {
                    store.dialog = nil
                    store.go(CheinLink.to("topic-detail"))
                },
                L11PromptItem(title: t("举报活动", "Report event"), role: .plainDanger) {
                    store.dialog = nil
                    store.go(CheinLink.to("report"))
                },
                L11PromptItem(title: t("取消", "Cancel"), role: .ghost) { close() }
            ]
        default:
            return []
        }
    }

    private func close() {
        store.dialog = nil
        store.pulse(.selection)
    }

    private func t(_ zh: String, _ en: String) -> String {
        L11TextPair.text(lang, zh: zh, en: en)
    }
}

struct L11PromptItem: Identifiable {
    let id = UUID()
    var title: String
    var role: L11PromptButton.Role
    var action: () -> Void
}

struct L11PromptButton: View {
    enum Role { case primary, danger, plain, plainDanger, ghost }

    var title: String
    var role: Role
    var action: () -> Void
    @State private var taps = 0

    @ViewBuilder var body: some View {
        if role == .primary {
            CheinButton(title, action: action)
        } else {
            Button {
                taps += 1
                action()
            } label: {
                Text(title)
                    .font(.chein(.body, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .foregroundStyle(foreground)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                    .padding(.horizontal, CheinSpace.side)
                    .background(background, in: Capsule())
            }
            .buttonStyle(.plain)
            .frame(minHeight: CheinHit.minimum)
            .cheinHaptic(haptic, trigger: taps)
        }
    }

    private var foreground: Color {
        switch role {
        case .primary: CheinColor.primaryText
        case .danger, .plainDanger: CheinColor.destructive
        case .plain: CheinColor.textPrimary
        case .ghost: CheinColor.textSecondary
        }
    }

    private var background: Color {
        switch role {
        case .primary, .danger: CheinColor.primaryFill
        case .plain, .plainDanger: CheinColor.secondaryFill
        case .ghost: CheinColor.ground
        }
    }

    private var haptic: CheinHaptic {
        switch role {
        case .primary: .medium
        case .danger, .plainDanger: .warning
        case .plain: .light
        case .ghost: .selection
        }
    }
}

enum L11Pages {
    static func title(for id: String) -> CheinCopy {
        switch id {
        case "activity-detail": CheinCopy(zh: "活动详情", en: "Event details")
        case "official-detail": CheinCopy(zh: "官方活动", en: "Official event")
        case "checkout": CheinCopy(zh: "结算", en: "Checkout")
        case "checkout-success": CheinCopy(zh: "支付成功", en: "Payment successful")
        case "participant-pick": CheinCopy(zh: "参与人信息", en: "Attendee info")
        case "friend-profile": CheinCopy(zh: "主页", en: "Profile")
        case "topic-detail": CheinCopy(zh: "主题详情", en: "Theme details")
        case "template-detail": CheinCopy(zh: "玩法", en: "Games")
        case "participation-list": CheinCopy(zh: "我的参与", en: "My participation")
        case "participation-detail": CheinCopy(zh: "参与详情", en: "Participation details")
        case "order-detail": CheinCopy(zh: "订单详情", en: "Order details")
        case "ticket-wallet": CheinCopy(zh: "票夹", en: "Tickets")
        case "ticket-detail": CheinCopy(zh: "入场码", en: "Entry code")
        case "coupon-wallet": CheinCopy(zh: "优惠券", en: "Coupon")
        case "report": CheinCopy(zh: "举报", en: "Report")
        case "roam-map": CheinCopy(zh: "城市地图", en: "City map")
        case "activity-list": CheinCopy(zh: "官方活动", en: "Official event")
        case "merchant-intro": CheinCopy(zh: "成为商家", en: "Partner with Chein")
        case "team-create": CheinCopy(zh: "发起组队", en: "Start a team")
        case "club-detail": CheinCopy(zh: "俱乐部", en: "Club")
        case "home": CheinCopy(zh: "首页", en: "Home")
        case "roam": CheinCopy(zh: "漫游", en: "Roam")
        default: CheinCopy(zh: id, en: id)
        }
    }
}

struct L11ShareSheet: View {
    var store: L11Store
    @Environment(\.cheinLang) private var lang

    var body: some View {
        L11Scroll {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                HStack(alignment: .center) {
                    Text(t("分享", "Share"))
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: CheinRadius.s)
                    CheinGlassClose { store.sheet = nil }
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: CheinSpace.side) {
                        target("bubble.left", "微信好友", "WeChat friends", "已发送给微信好友", "Sent to WeChat friend")
                        target("sparkle", "朋友圈", "Moments", "已分享到朋友圈", "Shared to Moments")
                        target("link", "复制链接", "Copy link", "已复制链接", "Link copied")
                        target("camera", "生成海报", "Create poster", "海报已生成，长按可保存", "Poster created. Long-press to save")
                        target("arrow.down", "保存图片", "Save image", "已保存到相册", "Saved to Photos")
                    }
                }
            }
            .padding(CheinSpace.side)
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func target(_ symbol: String, _ zh: String, _ en: String, _ toastZh: String, _ toastEn: String) -> some View {
        Button {
            store.sheet = nil
            store.toast(t(toastZh, toastEn))
        } label: {
            VStack(spacing: CheinRadius.s) {
                Image(systemName: symbol)
                    .font(.chein(.title3))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                    .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.m))
                Text(t(zh, en))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(minWidth: CheinSpace.rowHeight + CheinSpace.side, minHeight: CheinHit.minimum)
        }
        .buttonStyle(.plain)
    }

    private func t(_ zh: String, _ en: String) -> String {
        L11TextPair.text(lang, zh: zh, en: en)
    }
}
