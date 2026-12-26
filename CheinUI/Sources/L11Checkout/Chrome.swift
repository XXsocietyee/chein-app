import Observation
import SwiftUI
import CheinDesign
import CheinRoute
import CheinAssets

struct L11Scroll<Content: View>: View {
    var scrollTo: String?
    var scrollToken: Int = 0
    var ambient = false
    @ViewBuilder var content: () -> Content

    var body: some View {
        ZStack {
            if ambient {
                CheinAmbientGround()
            } else {
                // r2 pages sit on the flat paper ground (`--r2-paper`), no top gradient.
                CheinPaper.ground
                    .ignoresSafeArea()
            }
            ScrollViewReader { proxy in
                ScrollView {
                    content()
                        .padding(.bottom, CheinSpace.sectionTop)
                }
                // QA-508: return makes a new line in a reason box, so scrolling is what closes the keyboard.
                .scrollDismissesKeyboard(.interactively)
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

struct L11PressStyle: ButtonStyle {
    var scale: CGFloat = 0.97

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

struct L11Settle: ViewModifier {
    @State private var on = false

    func body(content: Content) -> some View {
        content
            .opacity(on ? 1 : 0)
            .offset(y: on ? 0 : CheinSpace.side)
            .animation(CheinMotion.push, value: on)
            .onAppear { on = true }
    }
}

struct L11CoverZoom: ViewModifier {
    @State private var on = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(on ? 1 : 1.14)
            .animation(CheinMotion.push, value: on)
            .onAppear { on = true }
    }
}

struct L11GlassIn: ViewModifier {
    @State private var on = false

    func body(content: Content) -> some View {
        content
            .opacity(on ? 1 : 0)
            .scaleEffect(on ? 1 : 0.86)
            .animation(CheinMotion.glass, value: on)
            .onAppear { on = true }
    }
}

/// Native sheets for `store.sheet`. Switching sheets keeps the previous one underneath; closing the top one returns to it.
struct L11SheetStage<Content: View>: View {
    @Binding var sheet: L11Sheet?
    @ViewBuilder var content: (L11Sheet, @escaping () -> Void) -> Content

    @State private var front: L11Sheet?
    @State private var behind: L11Sheet?

    var body: some View {
        level(behind ?? front, top: behind == nil)
            .onAppear(perform: sync)
            .onChange(of: sheet?.id) { _, _ in sync() }
    }

    @ViewBuilder
    private func level(_ item: L11Sheet?, top: Bool) -> some View {
        if let item {
            CheinSheetHost(kind: Self.kind(item), onClose: top ? { requestDismiss() } : { sheet = nil }) {
                content(item, { requestDismiss() })
                    .overlay {
                        if !top, let front {
                            CheinSheetHost(kind: Self.kind(front), onClose: { requestDismiss() }) {
                                content(front, { requestDismiss() })
                            }
                            .id(front.id)
                        }
                    }
            }
            .id(item.id)
        }
    }

    private static func kind(_ item: L11Sheet) -> CheinPresentationKind {
        switch item {
        case .review, .participantForm: .tall
        default: .medium
        }
    }

    private func sync() {
        guard let next = sheet else {
            front = nil
            behind = nil
            return
        }
        if front?.id == next.id { return }
        if behind?.id == next.id {
            behind = nil
        } else if let front {
            behind = front
        }
        front = next
    }

    private func requestDismiss() {
        sheet = behind
    }
}

extension View {
    func l11Settle() -> some View { modifier(L11Settle()) }
    func l11CoverZoom() -> some View { modifier(L11CoverZoom()) }
    func l11Glass() -> some View { modifier(L11GlassIn()) }
}

extension View {
    /// The lane's bar. Rule R1 (ui-1): back is always the system's. A pushed page (`cheinPushedPage`) keeps the system
    /// back and the edge swipe; only the first page of a stack (or the picture host) draws our own chevron. A page
    /// with `showsBack: false` (checkout-success) has no back at all.
    func l11Nav<Trailing: View>(title: String, showsBack: Bool = true, showsTitle: Bool = true, overImage: Bool = false, back: @escaping () -> Void, @ViewBuilder trailing: () -> Trailing) -> some View {
        modifier(L11Nav(title: title, showsBack: showsBack, showsTitle: showsTitle, overImage: overImage, back: back, trailing: trailing()))
    }
}

struct L11Nav<Trailing: View>: ViewModifier {
    @Environment(\.cheinPushedPage) private var pushed
    let title: String
    let showsBack: Bool
    let showsTitle: Bool
    let overImage: Bool
    let back: () -> Void
    let trailing: Trailing

    /// Our chevron only where the system has no back to show.
    private var drawsOwnBack: Bool { showsBack && !pushed }

    func body(content: Content) -> some View {
        content
            .toolbar {
                if drawsOwnBack {
                    ToolbarItem(placement: .topBarLeading) {
                        CheinBackButton(action: back)
                            .background {
                                if overImage {
                                    Circle().fill(.ultraThinMaterial)
                                        .l11Glass()
                                }
                            }
                    }
                    .l11OwnGlass()
                }
                ToolbarItem(placement: .topBarTrailing) {
                    trailing
                }
                .l11OwnGlass()
            }
            // Prototype pushed pages: back chevron, then a 34 pt large title that glides to a centred
            // 17 pt title on scroll (owner rule) — the system large title does exactly that.
            .navigationTitle(showsTitle ? title : "")
            .navigationBarTitleDisplayMode(showsTitle ? .large : .inline)
            // Hidden only where we draw our own back, or where the page has none (`showsBack: false`).
            .navigationBarBackButtonHidden(!(showsBack && pushed))
            .toolbarBackground(.hidden, for: .navigationBar)
    }
}

struct L11Section<Content: View>: View {
    var title: String = ""
    var eventSpacing = false
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: eventSpacing ? 10 : CheinRadius.s) {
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
        .padding(.top, eventSpacing ? 22 : CheinSpace.sectionTop)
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
    @Environment(\.dynamicTypeSize) private var typeSize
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
                .buttonStyle(L11PressStyle())
        } else {
            row
        }
    }

    private var row: some View {
        // ticketing-a-row uses a 15 pt font and 13 pt vertical insets.
        let stacked = typeSize.isAccessibilitySize
        let layout = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinRadius.xs))
            : AnyLayout(HStackLayout(spacing: 14))
        return layout {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textPrimary.opacity(0.85))
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
            }
            Text(title)
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textPrimary.opacity(0.85))
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
            if let value {
                Text(value)
                    .font(.chein(.subhead))
                    .foregroundStyle(valueColor)
                    .underline(underlinesValue)
                    .multilineTextAlignment(stacked ? .leading : .trailing)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: stacked ? .leading : .trailing)
            }
            if showsChevron && !stacked {
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
            }
        }
        .padding(.vertical, 13)
        .frame(minHeight: CheinHit.minimum + 3)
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
        .buttonStyle(L11PressStyle())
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
                .l11Glass()
        }
        .buttonStyle(L11PressStyle(scale: 0.9))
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
            // u3-allin 1226: a fixed circle; past .xxxLarge the letter outgrew it.
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .foregroundStyle(CheinColor.textPrimary)
            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
            .background(Self.tone(index), in: Circle())
    }

    static func tone(_ index: Int) -> Color {
        // The fixed letter-circle colours of #903 (L06Lists.groupColors), so a host has the same circle everywhere.
        let tones = [
            CheinLetterColor.blue,
            CheinLetterColor.brown,
            CheinLetterColor.green,
            CheinLetterColor.pink,
            CheinLetterColor.wine,
            CheinLetterColor.grey
        ]
        return tones[index % tones.count]
    }
}

/// `R2.empty` (`.r2-cuv`, ContentUnavailableView-style) and its presets `R2.error` / `R2.signedOut` / `R2.noPerm`
/// (proto 00-r2-1219f.js): a centred column 72 pt below the title, 32 pt sides; a 44 pt ink3 symbol (or the 56 pt
/// dim seal) with 8 pt extra under it; 22 pt bold title; 15 pt ink2 line, at most 280 wide; one tinted 44 pt pill.
struct L11Status: View {
    var systemImage: String = "info.circle"
    /// `R2.empty({ seal })`: the off (dashed, dim) seal glyph instead of the symbol.
    var seal: String?
    var title: String
    var detail: String?
    var actionTitle: String?
    var busy: Bool = false
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: 8) {
            Group {
                if let seal {
                    CheinSeal(seal, size: 56, off: true)
                } else {
                    Image(systemName: systemImage)
                        .font(.cheinFigure(44, weight: .regular, relativeTo: .largeTitle))
                        .foregroundStyle(CheinPaper.ink3)
                }
            }
            .padding(.bottom, 8)
            .accessibilityHidden(true)
            Text(title)
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinPaper.ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let detail {
                Text(detail)
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinPaper.ink2)
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 280)
            }
            if let actionTitle, let action {
                Button {
                    guard busy == false else { return }
                    action()
                } label: {
                    HStack(spacing: CheinRadius.xs) {
                        if busy {
                            ProgressView()
                                .controlSize(.small)
                                .tint(CheinPaper.accent)
                        }
                        Text(actionTitle)
                    }
                }
                .buttonStyle(CheinPaperTintedButtonStyle())
                .padding(.top, 14)
                .accessibilityLabel(Text(actionTitle))
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 72)
        .padding(.horizontal, 32)
        .padding(.bottom, 40)
    }
}

/// `R2.skeleton(kind)`: ink-8 % blocks that pulse (1.4 s, held still under Reduce Motion).
/// `.list` is one inset card of five rows (44 pt square, a 62 % and a 40 % line); `.detail` is the 260 pt hero,
/// a 30 pt title line, a 12 pt line and a card of three rows; `.cards` is two 150 pt cards.
struct L11Skeleton: View {
    enum Kind { case detail, list, cards }
    var kind: Kind = .detail
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dim = false

    private static let barRadius: CGFloat = 8
    /// `color-mix(var(--r2-ink) 8%)`, dimmed to 45 % at the bottom of the pulse (the card stays put).
    private var fill: Color { CheinPaper.ink.opacity(dim ? 0.036 : 0.08) }

    var body: some View {
        Group {
            switch kind {
            case .list: rows(5)
            case .detail: detail
            case .cards: cards
            }
        }
        .padding(.top, 8)
        .onAppear {
            guard reduceMotion == false else { return }
            withAnimation(.easeInOut(duration: 0.7).repeatForever(autoreverses: true)) { dim = true }
        }
        .onChange(of: reduceMotion) { _, reduced in
            if reduced {
                var still = Transaction()
                still.disablesAnimations = true
                withTransaction(still) { dim = false }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L11TextPair(zh: "正在加载", en: "Loading").text(lang))
        .accessibilityAddTraits(.updatesFrequently)
    }

    private var detail: some View {
        VStack(alignment: .leading, spacing: 0) {
            CheinRadius.continuous(4)
                .fill(fill)
                .frame(height: 260)
                .padding(.horizontal, 26)
                .padding(.bottom, 22)
            bar(0.6, height: 30)
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, 12)
            bar(0.4, height: 12)
                .padding(.leading, CheinSpace.side)
            rows(3)
        }
    }

    private var cards: some View {
        VStack(spacing: 14) {
            ForEach(0..<2, id: \.self) { _ in
                CheinRadius.continuous(22)
                    .fill(fill)
                    .frame(height: 150)
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func rows(_ count: Int) -> some View {
        VStack(spacing: 0) {
            ForEach(0..<count, id: \.self) { _ in
                HStack(alignment: .center, spacing: 14) {
                    CheinRadius.continuous(10)
                        .fill(fill)
                        .frame(width: 44, height: 44)
                    VStack(alignment: .leading, spacing: 8) {
                        bar(0.62, height: 14)
                        bar(0.4, height: 12)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.vertical, 14)
                .padding(.horizontal, 16)
            }
        }
        .background(CheinPaper.card, in: CheinRadius.continuous(CheinPaperMetric.listRadius))
        .padding(.horizontal, CheinSpace.side)
    }

    private func bar(_ fraction: CGFloat, height: CGFloat) -> some View {
        L11FractionWidth(fraction: fraction) {
            CheinRadius.continuous(Self.barRadius)
                .fill(fill)
                .frame(height: height)
        }
    }
}

/// Lays its one child out at `fraction` of the offered width, leading-aligned (CSS `width: N%`).
private struct L11FractionWidth: Layout {
    var fraction: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let height = subviews.first?.sizeThatFits(.unspecified).height ?? 0
        return CGSize(width: proposal.width ?? 0, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let child = subviews.first else { return }
        child.place(
            at: bounds.origin,
            anchor: .topLeading,
            proposal: ProposedViewSize(width: max(0, bounds.width * fraction), height: bounds.height)
        )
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
                .buttonStyle(L11PressStyle())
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
        let actions = items.filter { $0.role != .ghost }.map { item in
            CheinPopupAction(item.title, role: item.role == .danger || item.role == .plainDanger ? .destructive : .standard) {
                store.dialog = nil
                item.action()
            }
        }
        let cancel = items.first { $0.role == .ghost }?.title
        if isSheet {
            CheinActionsHost(title.isEmpty ? nil : title, message: message.isEmpty ? nil : message, actions: actions, cancel: cancel, onClose: close)
        } else {
            CheinAlertHost(title, message: message.isEmpty ? nil : message, actions: actions, cancel: cancel, showsCancel: cancel != nil, onClose: close)
        }
    }

    private var title: String {
        switch dialog {
        case .ticketFull: t("本票种已满", "This ticket type is full")
        case .ownerConfirm: t("确认取消这场活动？", "Cancel this event?")
        case .ownerDone: t("活动已取消", "Event canceled")
        case .deleteParticipant: t("删除这位参与人？", "Delete this participant?")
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
                ? t("完成任意 1 项任务后自动发放到你的账户", "Credited to your account automatically once you complete any 1 task")
                : t("完成全部任务后自动发放到你的账户", "Credited to your account automatically once you complete all tasks")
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
            // ui-3 (#1030): the shared map rows (CheinMapApp) open the app for real; no usable address, no map rows.
            let name = store.activity.meeting.text(lang)
            let address = store.activity.address.text(lang)
            if full, CheinMapApp.usable(address) != nil {
                let apps = CheinData.samplesAllowed ? CheinMapApp.allCases : CheinMapApp.installed()
                for app in apps {
                    rows.append(L11PromptItem(title: app.title.text(lang), role: .plain) {
                        store.dialog = nil
                        Task { @MainActor in
                            guard await !app.open(name: name, address: address) else { return }
                            store.toast(app.failure.text(lang))
                        }
                    })
                }
            }
            if let text = CheinMapApp.usable(address) {
                rows.append(L11PromptItem(title: t("复制地址", "Copy address"), role: .plain) {
                    store.dialog = nil
                    // The address on the page, written before the message says it was copied.
                    CheinShareTargets.copy(text)
                    store.toast(t("地址已复制", "Address copied"))
                })
            }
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
                    store.go(CheinLink.to("topic-detail"), params: ["id": store.activity.topic])
                },
                L11PromptItem(title: t("举报活动", "Report event"), role: .plainDanger) {
                    store.dialog = nil
                    store.go(CheinLink.to("report"), params: ["type": "activity"])
                },
                L11PromptItem(title: t("取消", "Cancel"), role: .ghost) { close() }
            ].filter { CheinData.samplesAllowed || $0.title != t("复制活动链接", "Copy event link") }
            // ↑ The sample event has no link, so 复制活动链接 (it copied nothing) stays in previews only.
        default:
            return []
        }
    }

    private func close() {
        store.dialog = nil
    }

    private func t(_ zh: String, _ en: String) -> String {
        L11TextPair.text(lang, zh: zh, en: en)
    }
}

struct L11PromptItem: Identifiable {
    enum Role { case primary, danger, plain, plainDanger, ghost }

    let id = UUID()
    var title: String
    var role: Role
    var action: () -> Void
}

enum L11Pages {
    static func title(for id: String) -> CheinCopy {
        switch id {
        case "activity-detail": CheinCopy(zh: "活动详情", en: "Event details")
        case "official-detail": CheinCopy(zh: "官方活动", en: "Official event")
        case "checkout": CheinCopy(zh: "结算", en: "Checkout")
        case "checkout-success": CheinCopy(zh: "支付成功", en: "Payment successful")
        case "participant-pick": CheinCopy(zh: "参与人信息", en: "Participant info")
        case "friend-profile": CheinCopy(zh: "主页", en: "Profile")
        case "topic-detail": CheinCopy(zh: "主题详情", en: "Theme details")
        case "template-detail": CheinCopy(zh: "玩法", en: "Games")
        case "participation-list": CheinCopy(zh: "我的参与", en: "My participation")
        case "participation-detail": CheinCopy(zh: "参与详情", en: "Participation details")
        case "order-detail": CheinCopy(zh: "订单详情", en: "Order details")
        case "ticket-wallet": CheinCopy(zh: "票夹", en: "Ticket wallet")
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
                // Sheet Close is leading (owner 12-19).
                HStack(alignment: .center, spacing: CheinRadius.s) {
                    CheinGlassClose { store.sheet = nil }
                    Text(t("分享", "Share"))
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 0)
                }
                L11ShareTargets(store: store)
            }
            .padding(CheinSpace.side)
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func t(_ zh: String, _ en: String) -> String {
        L11TextPair.text(lang, zh: zh, en: en)
    }
}

/// The activity shared through the system share sheet; copy link only while `QUESTIFY_SHARE_BASE_URL` is set.
struct L11ShareTargets: View {
    var store: L11Store
    @Environment(\.cheinLang) private var lang

    var body: some View {
        let name = store.activity.name.text(lang)
        CheinShareTargets(title: name, text: "\(lang == .en ? "Chein" : "城瘾") · \(name)", link: CheinShareLink.link()) {
            store.sheet = nil
            store.toast(CheinShareTargets.copied.text(lang))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

extension ToolbarContent {
    /// The trailing icons are separate glass circles in the prototype; iOS 26 would otherwise wrap
    /// the whole item in one shared glass capsule.
    @ToolbarContentBuilder
    func l11OwnGlass() -> some ToolbarContent {
        if #available(iOS 26.0, macOS 26.0, *) {
            self.sharedBackgroundVisibility(.hidden)
        } else {
            self
        }
    }
}

extension View {
    /// Pages whose hero picture runs under a clear nav bar (prototype `nav.clear`): iOS 26 otherwise
    /// blurs and darkens the top scroll edge, which drew a hard band across the top of the hero.
    @ViewBuilder
    func l11ClearTopEdge(_ active: Bool = true) -> some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            self.scrollEdgeEffectHidden(active, for: .top)
        } else {
            self
        }
    }
}

// MARK: - r2 page parts (proto ticketing-a/00-r2-1219f.js) on the CheinPaper kit

/// `R2.hero`: the perforated stamp cover with the 54 pt seal over its lower-right corner, a 13 pt kicker,
/// the 32 pt serif moment title, one secondary line and an optional meta row (20 pt sides).
struct L11PaperHero<Kicker: View, Meta: View>: View {
    let picture: String
    let seal: String
    let title: String
    var sub: String?
    /// QA-201: the live event's https cover. A live hero (no bundle `picture`) always draws the cover view, which
    /// shows the dark card stand-in while it loads, when it fails and when there is none.
    var coverURL: String? = nil
    @ViewBuilder var kicker: () -> Kicker
    @ViewBuilder var meta: () -> Meta

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            CheinPaperStamp {
                Color.clear
                    .aspectRatio(3 / 2, contentMode: .fit)
                    .overlay {
                        if picture.isEmpty || coverURL != nil {
                            L11LiveCover(url: coverURL)
                        } else {
                            CheinPicture(picture)
                        }
                    }
            }
            .overlay(alignment: .bottomTrailing) {
                CheinPaperSeal(seal, size: 54, angle: -7)
                    .shadow(color: .black.opacity(0.35), radius: 8, y: 6)
                    .offset(x: 6, y: 18)
            }
            .padding(.horizontal, 6)
            .padding(.bottom, 22)
            kicker()
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinPaper.ink2)
                .padding(.bottom, 6)
            Text(title)
                .font(.cheinSerif(32, relativeTo: .largeTitle))
                .tracking(0.5)
                .foregroundStyle(CheinPaper.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let sub, !sub.isEmpty {
                Text(sub)
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinPaper.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 10)
            }
            meta()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, CheinPaperMetric.side)
        .padding(.top, 4)
    }
}

/// `R2.dot` + "·" + words: the hero kicker line.
struct L11Kicker: View {
    let status: String
    let tone: Color
    let words: [String]
    /// Native audit 1224 #15 (live activity-detail / official-detail): at accessibility sizes nothing is cut; the line
    /// stays one row while it fits and otherwise stacks (`ViewThatFits`, as the official meta row). Sample pages keep
    /// the one-line kicker.
    let stacksAtAccessibilitySize: Bool
    @Environment(\.dynamicTypeSize) private var typeSize

    init(status: String, tone: Color, words: [String], stacksAtAccessibilitySize: Bool = false) {
        self.status = status
        self.tone = tone
        self.words = words
        self.stacksAtAccessibilitySize = stacksAtAccessibilitySize
    }

    var body: some View {
        Group {
            if stacksAtAccessibilitySize && typeSize.isAccessibilitySize {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 6) {
                        unlimitedDot
                        unlimitedWords(separated: true)
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        unlimitedDot
                        unlimitedWords(separated: false)
                    }
                }
            } else {
                HStack(spacing: 6) {
                    CheinPaperDot(status, color: tone)
                    ForEach(Array(words.enumerated()), id: \.offset) { _, word in
                        Text("·")
                            .foregroundStyle(CheinPaper.ink3)
                            .accessibilityHidden(true)
                        Text(word)
                            .lineLimit(1)
                    }
                }
            }
        }
        .font(.chein(.footnote, weight: .semibold))
        .foregroundStyle(CheinPaper.ink2)
        .accessibilityElement(children: .combine)
    }

    /// The same dot and word as `CheinPaperDot(_:color:)` (13 pt medium), without its one-line limit.
    private var unlimitedDot: some View {
        CheinPaperDot(status, tint: tone, font: .chein(.footnote, weight: .medium))
    }

    @ViewBuilder
    private func unlimitedWords(separated: Bool) -> some View {
        ForEach(Array(words.enumerated()), id: \.offset) { _, word in
            if separated {
                Text("·")
                    .foregroundStyle(CheinPaper.ink3)
                    .accessibilityHidden(true)
            }
            Text(word)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// `sealSteps`: progress as seals — reached stops stamped, the rest dashed, one label under each.
/// With `current` (official-detail 活动流程): the current stop is ringed and labelled in the accent, and the stops are
/// joined by a rail — solid seal red after a reached stop, dashed otherwise (`.r2ta-steps>div+div::before`).
struct L11SealSteps: View {
    let done: Int
    let items: [(glyph: String, label: String)]
    var current: Int?

    private static let angles: [Double] = [-5, 3, -2, 6, -4, 2]
    private var size: CGFloat { 44 }
    private var gap: CGFloat { 8 }

    var body: some View {
        HStack(alignment: .top, spacing: gap) {
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                VStack(spacing: 8) {
                    if index == current {
                        currentSeal(item.glyph, angle: Self.angles[index % 6])
                    } else {
                        CheinPaperSeal(item.glyph, size: size, angle: Self.angles[index % 6], stamped: index < done)
                    }
                    Text(item.label)
                        // `.r2ta-steps span`: 13 pt 500, the current stop 600.
                        .font(current == nil ? Font.chein(.caption) : Font.chein(.footnote, weight: index == current ? .semibold : .medium))
                        .foregroundStyle(labelColor(index))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .background(alignment: .top) {
            if current != nil { rails }
        }
        .padding(.horizontal, CheinPaperMetric.side)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(items.map { $0.label }.joined(separator: ", ")))
        .accessibilityValue(Text("\(done)/\(items.count)"))
    }

    private func labelColor(_ index: Int) -> Color {
        guard current != nil else { return index <= done ? CheinPaper.ink : CheinPaper.ink3 }
        if index == current { return CheinPaper.coral }
        return index < done ? CheinPaper.ink : CheinPaper.ink2
    }

    private func currentSeal(_ glyph: String, angle: Double) -> some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.12, style: .continuous)
        return Text(glyph)
            .font(.cheinSerif(size * 0.54, relativeTo: .body))
            .dynamicTypeSize(.large)
            .foregroundStyle(CheinPaper.coral)
            .frame(width: size, height: size)
            .background {
                shape.fill(CheinPaper.coral.opacity(0.14))
                shape.strokeBorder(CheinPaper.coral, lineWidth: 1.6)
            }
            .rotationEffect(.degrees(angle))
            .accessibilityHidden(true)
    }

    private var rails: some View {
        GeometryReader { geo in
            let count = max(items.count, 1)
            let column = (geo.size.width - gap * CGFloat(count - 1)) / CGFloat(count)
            ForEach(Array(items.indices.dropFirst()), id: \.self) { index in
                let start = CGFloat(index - 1) * (column + gap) + column / 2 + size / 2 + 6
                let end = CGFloat(index) * (column + gap) + column / 2 - size / 2 - 6
                let reached = index - 1 < done
                Path { path in
                    path.move(to: CGPoint(x: start, y: size / 2))
                    path.addLine(to: CGPoint(x: max(start, end), y: size / 2))
                }
                .stroke(
                    reached ? CheinPaper.seal.opacity(0.7) : CheinPaper.line,
                    style: StrokeStyle(lineWidth: 1.5, dash: reached ? [] : [4, 3])
                )
            }
        }
        .frame(height: size)
        .accessibilityHidden(true)
    }
}

/// `R2.cta`: the bottom dock — 20 pt sides, 14 pt above, on a fade into the page ground.
/// The fade is the kit's `cheinBottomFade(overlapping: 14)`: clear over the first 36 pt, opaque ground below, so
/// scrolled content never shows beside or under a row of the dock. `solid` (checkout's consent line over 付款) is
/// kept for its callers and no longer draws differently.
struct L11Dock<Content: View>: View {
    var solid: Bool
    @ViewBuilder var content: () -> Content

    init(solid: Bool = false, @ViewBuilder content: @escaping () -> Content) {
        self.solid = solid
        self.content = content
    }

    var body: some View {
        HStack(spacing: 10) { content() }
            .padding(.horizontal, CheinPaperMetric.side)
            .padding(.top, 14)
            .padding(.bottom, 8)
            // K3: one bar for the app, the kit fade (clear over 36 pt, solid below) for both kinds, so no row can be
            // read beside or under the buttons. `solid` no longer draws differently.
            .cheinBottomFade(overlapping: 14)
    }
}

/// `.r2-btn.primary`: the 52 pt cream capsule (our white primary), disabled at the kit's 46 %, spinner while busy.
struct L11DockButton: View {
    let title: String
    var systemImage: String?
    var enabled = true
    var busy = false
    var haptic: CheinHaptic = .medium
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            guard enabled, !busy else { return }
            taps += 1
            action()
        } label: {
            HStack(spacing: 8) {
                if busy {
                    ProgressView()
                        .tint(CheinPaper.onPrimary)
                } else {
                    if let systemImage {
                        Image(systemName: systemImage)
                            .accessibilityHidden(true)
                    }
                    Text(title)
                        .monospacedDigit()
                        .minimumScaleFactor(0.8)
                }
            }
        }
        .buttonStyle(CheinDockButtonStyle(.primary))
        // Switched off: really disabled for touch and VoiceOver (read as dimmed). The kit style alone fades the finished
        // button once, to `CheinButton.disabledOpacity` (CheinDisabledLook); a second fade here left the word at 54/255.
        .disabled(!enabled)
        .accessibilityLabel(Text(title))
        .cheinHaptic(haptic, trigger: taps)
    }
}

/// `.r2ta-radio`: 24 pt circle — coral with a check when on, an ink3 ring when off.
struct L11PaperRadio: View {
    var isOn: Bool

    /// The kit radio: its tick is `onAccent`. This copy drew `onSeal` (white) on the accent fill, white on white
    /// since the neutral palette.
    var body: some View {
        CheinPaperRadio(isOn: isOn)
    }
}

/// `pickRow`: radio, title, one line and a trailing value in an `.r2-list` (68 pt, hairline from 54 pt).
struct L11PickRow<Trailing: View>: View {
    let title: String
    var sub: String?
    var isOn: Bool
    var off = false
    var separator = false
    let action: () -> Void
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                L11PaperRadio(isOn: isOn)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    if let sub, !sub.isEmpty {
                        Text(sub)
                            .font(.chein(.subhead))
                            .foregroundStyle(CheinPaper.ink2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                trailing()
            }
            .padding(.vertical, 12)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: 68, alignment: .leading)
            .opacity(off ? 0.45 : 1)
            .contentShape(Rectangle())
        }
        .buttonStyle(CheinPaperRowPress())
        .overlay(alignment: .top) {
            if separator { CheinPaperHairline(inset: 54) }
        }
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// `R2.kv`: 17 pt label, 17 pt secondary value (tabular), chevron when the row acts; 52 pt.
struct L11KVRow: View {
    let title: String
    let value: String
    var separator = false
    var action: (() -> Void)?

    var body: some View {
        Group {
            if let action {
                Button(action: action) { row }
                    .buttonStyle(CheinPaperRowPress())
            } else {
                row.accessibilityElement(children: .combine)
            }
        }
        .overlay(alignment: .top) {
            if separator { CheinPaperHairline() }
        }
    }

    private var row: some View {
        HStack(spacing: 12) {
            Text(title)
                .font(.chein(.body))
                .foregroundStyle(CheinPaper.ink)
                .fixedSize(horizontal: false, vertical: true)
                .layoutPriority(1)
            Spacer(minLength: 12)
            Text(value)
                .font(.chein(.body))
                .foregroundStyle(CheinPaper.ink2)
                .monospacedDigit()
                .multilineTextAlignment(.trailing)
                .fixedSize(horizontal: false, vertical: true)
            if action != nil {
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink3)
                    .accessibilityHidden(true)
            }
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
        .contentShape(Rectangle())
    }
}

/// `status(...)`: one `.r2-list` row with a tinted icon well, title, one line and a coral trailing word.
struct L11StatusRow: View {
    let symbol: String
    var tint: Color = CheinPaper.ink
    let title: String
    var sub: String?
    var value: String?
    var action: (() -> Void)?

    var body: some View {
        CheinPaperList {
            CheinPaperRow(title, subtitle: sub, chevron: action != nil, titleWeight: .semibold, action: action) {
                CheinPaperLeadIcon(symbol, tint: tint)
            } trailing: {
                if let value {
                    Text(value)
                        .font(.chein(.subhead, weight: .medium))
                        .foregroundStyle(CheinPaper.coral)
                }
            }
        }
    }
}

/// `R2.note`: the ⓘ line that opens the rules in a small system sheet (Close leading).
struct L11PaperNote: View {
    let title: String
    let text: String
    @State private var open = false

    var body: some View {
        Button {
            open = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "info.circle")
                    .accessibilityHidden(true)
                Text(title)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .font(.chein(.footnote, weight: .medium))
            .foregroundStyle(CheinPaper.ink2)
            .frame(minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L11PressStyle())
        .padding(.horizontal, CheinPaperMetric.side + 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .sheet(isPresented: $open) {
            L11InfoSheet(title: title, text: text)
        }
    }
}

/// FORMS-REVOLUT "Info sheet": title, the text, Close in `.cancellationAction`.
struct L11InfoSheet: View {
    let title: String
    let text: String
    @Environment(\.dismiss) private var dismiss
    @Environment(\.cheinLang) private var lang

    var body: some View {
        NavigationStack {
            ScrollView {
                Text(text)
                    .font(.chein(.body))
                    .foregroundStyle(CheinPaper.ink2)
                    .lineSpacing(5)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, CheinPaperMetric.side)
                    .padding(.top, 8)
            }
            .background(CheinPaper.ground)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.chein(.body, weight: .semibold))
                    }
                    .foregroundStyle(CheinPaper.ink)
                    .accessibilityLabel(Text(L11TextPair.text(lang, zh: "关闭", en: "Close")))
                }
            }
        }
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
    }
}

/// Overlapping initials (`c7.avatars`): up to `max` 38 pt circles ringed in the card colour, then "+N".
struct L11AvatarStack: View {
    let names: [String]
    var total: Int
    var limit: Int = 5

    var body: some View {
        HStack(spacing: -10) {
            ForEach(Array(names.prefix(limit).enumerated()), id: \.offset) { index, name in
                L11Avatar(name: name, index: index)
                    .scaleEffect(38 / CheinHit.minimum)
                    .frame(width: 38, height: 38)
                    .overlay(Circle().strokeBorder(CheinPaper.card, lineWidth: 2))
                    .zIndex(Double(limit - index))
            }
            let extra = total - Swift.min(names.count, limit)
            if extra > 0 {
                Text("+\(extra)")
                    .font(.chein(.caption, weight: .bold))
                    .foregroundStyle(CheinPaper.ink)
                    .frame(minWidth: 38, minHeight: 38)
                    .background(CheinPaper.raised, in: Circle())
                    .overlay(Circle().strokeBorder(CheinPaper.card, lineWidth: 2))
            }
        }
        .accessibilityHidden(true)
    }
}

extension L11Participant {
    /// 138 **** 0000: the prototype masks the middle four digits of a mainland mobile number.
    var maskedPhone: String {
        let digits = phone.filter(\.isNumber)
        guard digits.count == 11 else { return phone }
        return "\(digits.prefix(3)) **** \(digits.suffix(4))"
    }
}

/// `CheinPaperLeadIcon`'s tile (40 pt, radius 12, the ink at 16 %) with the kit's drop pin (`CheinPin`, the approved
/// `I('pin')`) where the rows drew SF `mappin`. The kit tile itself is left as it is.
struct L11PinLeadIcon: View {
    var body: some View {
        CheinPin(style: .body)
            .cheinBarText()
            .foregroundStyle(CheinPaper.ink)
            .frame(width: 40, height: 40)
            .background(CheinPaper.ink.opacity(0.16), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .accessibilityHidden(true)
    }
}
