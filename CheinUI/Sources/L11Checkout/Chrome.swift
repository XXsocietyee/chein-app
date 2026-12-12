import SwiftUI
import CheinDesign

struct L11Scroll<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        ZStack {
            LinearGradient(colors: [CheinColor.surface, CheinColor.ground], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            ScrollView {
                content()
                    .padding(.bottom, CheinSpace.sectionTop)
            }
        }
    }
}

extension View {
    func l11Nav<Trailing: View>(title: String, showsBack: Bool = true, showsTitle: Bool = true, back: @escaping () -> Void, @ViewBuilder trailing: () -> Trailing) -> some View {
        self.toolbar {
            if showsBack {
                ToolbarItem(placement: .topBarLeading) {
                    CheinBackButton(action: back)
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
        if kind == .primary { return CheinColor.primaryText }
        return CheinColor.textPrimary
    }

    private var background: Color {
        if dimmed { return CheinColor.surface }
        switch kind {
        case .primary: return CheinColor.primaryFill
        case .secondary: return CheinColor.secondaryFill
        case .destructive: return CheinColor.destructive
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
            Circle().fill(isOn ? CheinColor.success : CheinColor.secondaryFill)
            if isOn {
                Image(systemName: "checkmark")
                    .font(.chein(.caption, weight: .bold))
                    .foregroundStyle(CheinColor.primaryText)
            }
        }
        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
        .accessibilityAddTraits(isOn ? .isSelected : .isButton)
    }
}

struct L11Badge: View {
    var text: String
    var tone: Color

    var body: some View {
        Text(text)
            .font(.chein(.caption, weight: .semibold))
            .foregroundStyle(tone)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, CheinRadius.s)
            .padding(.vertical, CheinRadius.xs)
            .background(CheinColor.secondaryFill, in: Capsule())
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
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: CheinSpace.side) {
            Image(systemName: systemImage)
                .font(.chein(.largeTitle))
                .foregroundStyle(CheinColor.textSecondary)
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
                L11Pill(title: actionTitle, action: action)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(CheinSpace.side)
        .padding(.top, CheinSpace.sectionTop)
    }
}

struct L11Skeleton: View {
    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            CheinRadius.continuous(CheinRadius.card)
                .fill(CheinColor.surface)
                .frame(height: CheinSpace.rowHeight * 3)
            CheinRadius.continuous(CheinRadius.s)
                .fill(CheinColor.surface)
                .frame(width: CheinSpace.rowHeight * 3, height: CheinSpace.side)
            CheinRadius.continuous(CheinRadius.card)
                .fill(CheinColor.surface)
                .frame(height: CheinSpace.rowHeight * 2)
            CheinRadius.continuous(CheinRadius.s)
                .fill(CheinColor.surface)
                .frame(width: CheinSpace.rowHeight * 2, height: CheinSpace.side)
        }
        .padding(CheinSpace.side)
        .accessibilityLabel(L11TextPair(zh: "正在加载", en: "Loading").text(.zh))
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
