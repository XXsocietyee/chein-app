import SwiftUI
import CheinDesign
import CheinAssets

// Shared pieces for the club list / ops pages in ClubRest.swift (成员, 我的俱乐部, 勋章, 报名名册, 入会申请).
// They mirror the prototype's `clubs-a-*` fragments: nav row + large title, `clubs-a-mini` pills,
// `clubs-a-ierr` inline errors, `ui.error` boxes whose button spins and then reloads, and the
// `clubs-a-rise` staggered entrance.

/// A list / ops page: the system bar carries the large title, the back and the trailing icons.
struct L08RsPage<Trailing: View, Content: View>: View {
    let title: CheinCopy
    var subtitle: CheinCopy?
    var forceBack: Bool = true
    private let trailing: Trailing
    private let content: Content
    @Environment(\.cheinLang) private var lang

    init(title: CheinCopy, subtitle: CheinCopy? = nil, forceBack: Bool = true, @ViewBuilder trailing: () -> Trailing, @ViewBuilder content: () -> Content) {
        self.title = title
        self.subtitle = subtitle
        self.forceBack = forceBack
        self.trailing = trailing()
        self.content = content()
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                if let subtitle {
                    L08Text(copy: subtitle, style: .footnote, color: CheinColor.textTertiary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, CheinSpace.side)
                }
                content
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .scrollDismissesKeyboard(.interactively)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinColor.ground)
        .navigationTitle(title.text(lang))
        .l08LargeTitle()
        .l08RsNav(forceBack: forceBack) { trailing }
    }
}

extension L08RsPage where Trailing == EmptyView {
    init(title: CheinCopy, subtitle: CheinCopy? = nil, forceBack: Bool = true, @ViewBuilder content: () -> Content) {
        self.init(title: title, subtitle: subtitle, forceBack: forceBack, trailing: { EmptyView() }, content: content)
    }
}

/// The page's back (only at a stack root; a pushed page has the system back) and trailing icons, in the system bar.
struct L08RsNav<Trailing: View>: ViewModifier {
    @EnvironmentObject private var session: L08Session
    @Environment(\.l08Root) private var isRoot
    var forceBack: Bool = true
    @ViewBuilder var trailing: () -> Trailing

    func body(content: Content) -> some View {
        content.toolbar {
            if forceBack || !isRoot {
                ToolbarItem(placement: .l08Lead) { L08Back { session.back() } }
            }
            ToolbarItem(placement: .l08Trail) { trailing() }
        }
    }
}

extension View {
    func l08RsNav<Trailing: View>(forceBack: Bool = true, @ViewBuilder trailing: @escaping () -> Trailing) -> some View {
        modifier(L08RsNav(forceBack: forceBack, trailing: trailing))
    }

    @ViewBuilder
    func l08LargeTitle() -> some View {
        #if os(iOS)
        navigationBarTitleDisplayMode(.large)
        #else
        self
        #endif
    }
}

extension ToolbarItemPlacement {
    static var l08Lead: ToolbarItemPlacement {
        #if os(iOS)
        .topBarLeading
        #else
        .navigation
        #endif
    }

    static var l08Trail: ToolbarItemPlacement {
        #if os(iOS)
        .topBarTrailing
        #else
        .primaryAction
        #endif
    }
}

struct L08RsTitle: View {
    let title: CheinCopy
    var subtitle: CheinCopy?

    var body: some View {
        // `.lt{margin-bottom:22px}` + `.clubs-a-sub{margin-top:-2px}`: ~20 pt between title and subtitle.
        VStack(alignment: .leading, spacing: subtitle == nil ? 0 : CheinRadius.m) {
            L08Text(copy: title, style: .largeTitle, weight: .bold)
            if let subtitle {
                L08Text(copy: subtitle, style: .footnote, color: CheinColor.textTertiary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, CheinSpace.side)
        // `.screen:not(.is-root)>.lt{margin-bottom:24px}`: the page stack's 16 pt + 8 pt = 24 pt to content.
        .padding(.bottom, CheinRadius.xs)
    }
}

/// `clubs-a-rise` / `clubs-a-insert`: rows rise 12 pt and fade in, each a step later than the one above.
struct L08RsRise: ViewModifier {
    let index: Int
    var step: Double = 0.06
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown ? 0 : CheinRadius.s)
            .onAppear {
                guard !shown else { return }
                withAnimation(CheinMotion.push.delay(Double(min(index, 10)) * step)) { shown = true }
            }
    }
}

extension View {
    func l08RsRise(_ index: Int = 0, step: Double = 0.06) -> some View {
        modifier(L08RsRise(index: index, step: step))
    }
}

enum L08RsTone {
    case plain
    case warn
    case red
    case primary
}

/// `clubs-a-mini`: a 32 pt pill inside a 44 pt hit area. `primary` is the white pill.
struct L08RsMini: View {
    @Environment(\.cheinLang) private var lang
    let title: CheinCopy
    var tone: L08RsTone = .plain
    var busy: Bool = false
    var enabled: Bool = true
    var haptic: CheinHaptic = .light
    var label: CheinCopy?
    let action: () -> Void
    @State private var taps = 0

    private var foreground: Color {
        switch tone {
        case .plain: return CheinColor.textPrimary
        case .warn: return CheinColor.warning
        case .red: return CheinColor.destructive
        case .primary: return CheinColor.primaryText
        }
    }

    private var fill: Color {
        tone == .primary ? CheinColor.primaryFill : CheinColor.secondaryFill
    }

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            ZStack {
                Text(title.text(lang))
                    .font(.chein(.caption, weight: .medium))
                    .foregroundStyle(foreground)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .opacity(busy ? 0 : 1)
                if busy {
                    ProgressView()
                        .controlSize(.small)
                        .tint(foreground)
                }
            }
            .padding(.horizontal, CheinSpace.side * 0.75)
            .padding(.vertical, CheinRadius.xs / 2)
            .frame(minHeight: CheinHit.minimum - CheinRadius.s)
            .background(fill, in: Capsule())
            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L08RsPress())
        .disabled(!enabled || busy)
        .opacity(enabled ? 1 : 0.5)
        .accessibilityLabel(Text((label ?? title).text(lang)))
        .cheinHaptic(haptic, trigger: taps)
    }
}

/// Wide secondary/primary capsule with a leading symbol (`btn secondary` with an icon).
struct L08RsWideButton: View {
    @Environment(\.cheinLang) private var lang
    let symbol: String
    let title: CheinCopy
    var primary: Bool = false
    var haptic: CheinHaptic = .light
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            HStack(spacing: CheinRadius.xs) {
                Image(systemName: symbol)
                    .font(.chein(.body, weight: .semibold))
                Text(title.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(primary ? CheinColor.primaryText : CheinColor.textPrimary)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
            .background(primary ? CheinColor.primaryFill : CheinColor.secondaryFill.opacity(0.6), in: Capsule())
            .overlay(Capsule().stroke(primary ? Color.clear : CheinColor.secondaryFill, lineWidth: 0.5))
            .contentShape(Capsule())
        }
        .buttonStyle(L08PressStyle())
        .cheinHaptic(haptic, trigger: taps)
    }
}

/// Letter avatar used where the prototype shows a member photo.
struct L08RsAvatar: View {
    @Environment(\.cheinLang) private var lang
    let name: CheinCopy
    var size: CGFloat = CheinHit.minimum
    /// Prototype avatar picture (`assets/…` without the prefix); empty falls back to the initial.
    var path: String = ""

    var body: some View {
        if path.isEmpty {
            Text(String(name.text(lang).prefix(1)))
                .font(.chein(.subhead, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: size, height: size)
                .background(CheinColor.secondaryFill, in: Circle())
                .accessibilityHidden(true)
        } else {
            L08Face(path: path, side: size)
        }
    }
}

/// Small rounded tag (role badge, 已取消, 主理人).
struct L08RsTag: View {
    let copy: CheinCopy
    var tint: Color = CheinColor.textSecondary

    var body: some View {
        L08Text(copy: copy, style: .caption, weight: .semibold, color: tint)
            .padding(.horizontal, CheinRadius.xs * 0.75)
            .padding(.vertical, CheinRadius.xs / 4)
            .background(tint.opacity(0.18), in: Capsule())
    }
}

/// `ui.error` / `state-box`: the primary spins for 900 ms (`data-busy`), reports success, then `onDone` reloads the page.
struct L08RsRetryBox: View {
    @EnvironmentObject private var session: L08Session
    let symbol: String
    let title: CheinCopy
    var detail: CheinCopy? = L08RsCopy.hiccup
    var label: CheinCopy = L08Strings.reload
    var showsBack: Bool = false
    let onDone: () -> Void

    var body: some View {
        var actions: [L08RsBoxAction] = [L08RsBoxAction(title: label, busy: true, run: onDone)]
        if showsBack {
            actions.append(L08RsBoxAction(title: L08Strings.back, primary: false, run: { session.back() }))
        }
        return L08RsBox(symbol: symbol, title: title, detail: detail, actions: actions)
    }
}

/// `clubs-a-ierr`: red inline error; its action spins for `delay` ms before `onAction` runs.
struct L08RsErrorNote: View {
    @Environment(\.cheinLang) private var lang
    let title: CheinCopy
    var detail: CheinCopy?
    var action: CheinCopy?
    var delay: Int = 800
    var onAction: (() -> Void)?
    @State private var busy = false

    var body: some View {
        HStack(alignment: .top, spacing: CheinRadius.s) {
            Image(systemName: "exclamationmark.triangle")
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(CheinColor.destructive)
                .padding(.top, CheinRadius.xs / 4)
            VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                L08Text(copy: title, style: .subhead, weight: .semibold, color: CheinColor.destructive)
                if let detail {
                    L08Text(copy: detail, style: .footnote, color: CheinColor.textSecondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let action, onAction != nil {
                Button { run() } label: {
                    ZStack {
                        Text(action.text(lang))
                            .font(.chein(.subhead, weight: .semibold))
                            .foregroundStyle(CheinColor.destructive)
                            .fixedSize(horizontal: false, vertical: true)
                            .opacity(busy ? 0 : 1)
                        if busy {
                            ProgressView().controlSize(.small).tint(CheinColor.destructive)
                        }
                    }
                    .padding(.horizontal, CheinRadius.s)
                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                    .background(CheinColor.destructive.opacity(0.16), in: Capsule())
                    .contentShape(Rectangle())
                }
                .buttonStyle(L08RsPress())
                .disabled(busy)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinRadius.s)
        .background(CheinColor.destructive.opacity(0.14), in: CheinRadius.continuous(CheinRadius.s))
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .contain)
        .l08RsRise()
    }

    private func run() {
        guard !busy, let onAction else { return }
        busy = true
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(delay))
            busy = false
            withAnimation(CheinMotion.push) { onAction() }
        }
    }
}

/// `ui.skeleton('list')`: thumbnail + two lines per row, gently pulsing.
struct L08RsSkeleton: View {
    var rows: Int = 5
    @State private var dim = false

    var body: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            ForEach(0..<rows, id: \.self) { _ in
                HStack(alignment: .top, spacing: CheinRadius.s) {
                    CheinRadius.continuous(CheinRadius.s)
                        .fill(CheinColor.surface)
                        .frame(width: CheinSpace.rowHeight + CheinSpace.titleToContent * 2, height: CheinSpace.rowHeight + CheinRadius.xs)
                    VStack(alignment: .leading, spacing: CheinRadius.xs) {
                        CheinRadius.continuous(CheinRadius.xs / 2)
                            .fill(CheinColor.surface)
                            .frame(height: CheinSpace.side)
                            .padding(.trailing, CheinSpace.side * 2)
                        CheinRadius.continuous(CheinRadius.xs / 2)
                            .fill(CheinColor.surface)
                            .frame(height: CheinRadius.s)
                            .padding(.trailing, CheinSpace.rowHeight + CheinSpace.side)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .opacity(dim ? 0.55 : 1)
        .onAppear {
            withAnimation(CheinMotion.sheet.repeatForever(autoreverses: true)) { dim = true }
        }
        .accessibilityElement()
        .accessibilityLabel(Text("Loading"))
    }
}

/// `.searchf`: magnifier, field and a clear button.
struct L08RsSearchField: View {
    @Environment(\.cheinLang) private var lang
    let placeholder: CheinCopy
    @Binding var text: String
    var inset: Bool = true
    var focused: FocusState<Bool>.Binding?

    var body: some View {
        HStack(spacing: CheinRadius.xs) {
            Image(systemName: "magnifyingglass")
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
            field
            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textTertiary)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L08PressStyle())
                .accessibilityLabel(Text(CheinCopy(zh: "清除", en: "Clear").text(lang)))
            }
        }
        .padding(.leading, CheinRadius.s)
        .frame(minHeight: CheinHit.minimum + CheinRadius.xs / 2)
        .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, inset ? CheinSpace.side : 0)
    }

    @ViewBuilder private var field: some View {
        if let focused {
            TextField(placeholder.text(lang), text: $text)
                .focused(focused)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .submitLabel(.search)
                .accessibilityLabel(Text(placeholder.text(lang)))
        } else {
            TextField(placeholder.text(lang), text: $text)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .submitLabel(.search)
                .accessibilityLabel(Text(placeholder.text(lang)))
        }
    }
}

// MARK: - 报名名册 fixtures (proto ops.js `TEAMS`)

struct L08RsMoney: Identifiable {
    let id: String
    let title: CheinCopy
    let received: String
    let refunded: String
    let net: String
    let cancelled: Bool
}

struct L08RsReg: Identifiable {
    let id: String
    let name: CheinCopy
    let redeemed: Bool
}

struct L08RsTicket: Identifiable {
    let id: String
    let name: CheinCopy
    let count: CheinCopy
    let regs: [L08RsReg]
}

struct L08RsTeam: Identifiable {
    let id: String
    let name: CheinCopy
    let date: String
    let signups: Int
    let symbol: String
    let summary: CheinCopy
    let money: [L08RsMoney]
    let tickets: [L08RsTicket]
    var picture: String = ""

    static let all: [L08RsTeam] = [
        L08RsTeam(
            id: "t1",
            name: CheinCopy(zh: "外滩夜行档案", en: "Bund Night Walk archive"),
            date: "2026-08-09",
            signups: 6,
            symbol: "moon.stars",
            summary: CheinCopy(zh: "已支付 6 人 · 可退款 4 人 · 截止 08-09 18:00", en: "6 paid · 4 refundable · Deadline 08-09 18:00"),
            money: [
                L08RsMoney(id: "m1", title: CheinCopy(zh: "08-09 19:00 场", en: "08-09 19:00 session"), received: "¥408.00", refunded: "¥68.00", net: "¥340.00", cancelled: false),
                L08RsMoney(id: "m2", title: CheinCopy(zh: "08-10 20:00 场", en: "08-10 20:00 session"), received: "¥0.00", refunded: "¥0.00", net: "¥0.00", cancelled: true)
            ],
            tickets: [
                L08RsTicket(id: "k1", name: CheinCopy(zh: "单人票", en: "Solo ticket"), count: CheinCopy(zh: "5 / 20", en: "5 / 20"), regs: [
                    L08RsReg(id: "r1", name: CheinCopy(zh: "阿柚", en: "Ayou"), redeemed: true),
                    L08RsReg(id: "r2", name: CheinCopy(zh: "Kiki", en: "Kiki"), redeemed: true),
                    L08RsReg(id: "r3", name: CheinCopy(zh: "夜猫子", en: "Night owl"), redeemed: false),
                    L08RsReg(id: "r4", name: CheinCopy(zh: "小满", en: "Xiao Man"), redeemed: false),
                    L08RsReg(id: "r5", name: CheinCopy(zh: "城瘾玩家", en: "Chein player"), redeemed: false)
                ]),
                L08RsTicket(id: "k2", name: CheinCopy(zh: "成员票", en: "Member ticket"), count: CheinCopy(zh: "1 / 4", en: "1 / 4"), regs: [
                    L08RsReg(id: "r6", name: CheinCopy(zh: "老周", en: "Lao Zhou"), redeemed: true)
                ]),
                L08RsTicket(id: "k3", name: CheinCopy(zh: "早鸟票", en: "Early bird ticket"), count: CheinCopy(zh: "0 人", en: "0 people"), regs: [])
            ],
            picture: "clubs-a/d_frametu.jpg"
        ),
        L08RsTeam(
            id: "t2",
            name: CheinCopy(zh: "寻宝猎人 · 豫园篇", en: "Treasure Hunter · Yu Garden edition"),
            date: "2026-12-14",
            signups: 12,
            symbol: "map",
            summary: CheinCopy(zh: "已支付 12 人 · 可退款 12 人", en: "12 paid · 12 refundable"),
            money: [
                L08RsMoney(id: "m3", title: CheinCopy(zh: "12-14 14:00 场", en: "12-14 14:00 session"), received: "¥1,056.00", refunded: "¥0.00", net: "¥1,056.00", cancelled: false)
            ],
            tickets: [],
            picture: "treasure-hunter.jpg"
        )
    ]
}

/// `clubs-a-enroll-search` sheet: focused field, registrants filtered by nickname as you type.
struct L08RsRosterSearch: View {
    @Environment(\.cheinLang) private var lang
    let teams: [L08RsTeam]
    var onClose: () -> Void = {}
    let onPick: (L08RsReg) -> Void
    @State private var query = ""
    @FocusState private var focused: Bool

    private struct Hit: Identifiable {
        let reg: L08RsReg
        let line: CheinCopy
        var id: String { reg.id }
    }

    private var hits: [Hit] {
        let all = teams.flatMap { team in
            team.tickets.flatMap { ticket in
                ticket.regs.map { Hit(reg: $0, line: CheinCopy(zh: "\(team.name.zh) · \(ticket.name.zh)", en: "\(team.name.en) · \(ticket.name.en)")) }
            }
        }
        let needle = query.trimmingCharacters(in: .whitespaces)
        if needle.isEmpty { return Array(all.prefix(3)) }
        return all.filter { $0.reg.name.zh.contains(needle) || $0.reg.name.en.localizedCaseInsensitiveContains(needle) }
    }

    var body: some View {
        VStack(spacing: 0) {
        L08RsSheetHead(title: CheinCopy(zh: "搜索报名人", en: "Search registrants"), onClose: onClose)
        ScrollView {
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                L08RsSearchField(placeholder: CheinCopy(zh: "昵称或手机号后四位", en: "Nickname or last 4 digits of phone number"), text: $query, inset: false, focused: $focused)
                if hits.isEmpty {
                    L08Text(copy: CheinCopy(zh: "没有找到这位报名人", en: "No registrant found"), style: .subhead, color: CheinColor.textTertiary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight + CheinSpace.side)
                        .transition(.opacity)
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(hits.enumerated()), id: \.element.id) { index, hit in
                            if index > 0 {
                                Divider().overlay(CheinColor.secondaryFill).padding(.leading, CheinSpace.side)
                            }
                            CheinRow(hit.reg.name.text(lang), subtitle: hit.line.text(lang)) { onPick(hit.reg) }
                                .l08RsRise(index, step: 0.04)
                        }
                    }
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.side)
            .animation(CheinMotion.push, value: hits.map(\.id))
        }
        .scrollDismissesKeyboard(.interactively)
        }
        .background(CheinColor.ground)
        .onAppear { focused = true }
    }
}

// MARK: - Prototype primitives owned by the Rs pages

enum L08RsCopy {
    static let hiccup = CheinCopy(zh: "网络开小差了，请稍后重试", en: "Connection hiccup. Try again in a moment.")
    static let logIn = CheinCopy(zh: "登录", en: "Log in")
}

/// `.clubs-a-mini:active{transform:scale(.94)}` and other small pill presses.
struct L08RsPress: ButtonStyle {
    var scale: CGFloat = 0.94

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

/// Flow layout: children wrap onto the next line when the row is full (`flex-wrap`).
struct L08RsWrap: Layout {
    var spacing: CGFloat = CheinRadius.xs

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width: CGFloat = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var row: CGFloat = 0
        var widest: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width {
                x = 0
                y += row + spacing
                row = 0
            }
            row = max(row, size.height)
            x += size.width + spacing
            widest = max(widest, x - spacing)
        }
        let finalWidth: CGFloat = proposal.width ?? widest
        return CGSize(width: finalWidth, height: y + row)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var row: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > bounds.minX, x + size.width > bounds.maxX {
                x = bounds.minX
                y += row + spacing
                row = 0
            }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(width: size.width, height: size.height))
            row = max(row, size.height)
            x += size.width + spacing
        }
    }
}

/// One button inside a `.state-box`. `busy` mirrors `data-busy`: the pill spins 900 ms, then `run` fires with a success haptic.
struct L08RsBoxAction: Identifiable {
    let title: CheinCopy
    var primary: Bool = true
    var busy: Bool = false
    let run: () -> Void
    var id: String { title.zh }
}

/// `.state-box` (proto.css + the late override): centred, hairline-bordered 22 pt card, 56 pt icon disc,
/// 20 pt bold title, 15 pt secondary detail, auto-width 44 pt pill buttons.
struct L08RsBox: View {
    @Environment(\.cheinLang) private var lang
    let symbol: String
    let title: CheinCopy
    var detail: CheinCopy?
    var actions: [L08RsBoxAction] = []
    @State private var spinning: String?
    @State private var done = 0
    @State private var taps = 0

    var body: some View {
        VStack(spacing: CheinRadius.s + CheinRadius.xs / 4) {
            Image(systemName: symbol)
                .font(.chein(.title2, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinHit.minimum + CheinRadius.s, height: CheinHit.minimum + CheinRadius.s)
                .background(CheinColor.surface, in: Circle())
                .accessibilityHidden(true)
            L08Text(copy: title, style: .title3, weight: .bold)
                .multilineTextAlignment(.center)
            if let detail {
                L08Text(copy: detail, style: .subhead, color: CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: CheinSpace.rowHeight * 4.5)
            }
            if !actions.isEmpty {
                VStack(spacing: CheinRadius.s) {
                    ForEach(actions) { action in
                        button(action)
                    }
                }
                .padding(.top, CheinRadius.xs + CheinRadius.xs / 4)
            }
        }
        .padding(.vertical, CheinSpace.sectionTop + CheinRadius.xs / 4)
        .padding(.horizontal, CheinSpace.side + CheinRadius.xs * 0.75)
        .frame(maxWidth: .infinity)
        .overlay(CheinRadius.continuous(CheinRadius.card).stroke(CheinColor.secondaryFill, lineWidth: 0.5))
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinSpace.titleToContent + CheinRadius.xs / 2)
        .cheinHaptic(.success, trigger: done)
        .cheinHaptic(.selection, trigger: taps)
        .l08RsRise()
    }

    private func button(_ action: L08RsBoxAction) -> some View {
        let isSpinning = spinning == action.id
        return Button {
            run(action)
        } label: {
            ZStack {
                Text(action.title.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .opacity(isSpinning ? 0 : 1)
                if isSpinning {
                    ProgressView()
                        .controlSize(.small)
                        .tint(action.primary ? CheinColor.primaryText : CheinColor.textPrimary)
                }
            }
            .foregroundStyle(action.primary ? CheinColor.primaryText : CheinColor.textPrimary)
            .padding(.horizontal, CheinSpace.side + CheinRadius.xs * 0.75)
            .frame(minWidth: CheinSpace.rowHeight * 2, minHeight: CheinHit.minimum)
            .background(action.primary ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(L08RsPress(scale: 0.97))
        .disabled(spinning != nil)
    }

    private func run(_ action: L08RsBoxAction) {
        guard spinning == nil else { return }
        taps += 1
        guard action.busy else {
            action.run()
            return
        }
        withAnimation(CheinMotion.press) { spinning = action.id }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(900))
            spinning = nil
            done += 1
            withAnimation(CheinMotion.push) { action.run() }
        }
    }
}

/// `ui.offline()`: red banner, wifi-off icon, "网络未连接，显示的是上次缓存的内容".
struct L08RsOffline: View {
    var body: some View {
        HStack(spacing: CheinRadius.xs) {
            Image(systemName: "wifi.slash")
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.destructive)
                .accessibilityHidden(true)
            L08Text(copy: L08Strings.offline, style: .footnote, color: CheinColor.destructive)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, CheinRadius.s)
        .padding(.horizontal, CheinRadius.s + CheinRadius.xs / 4)
        .background(CheinColor.destructive.opacity(0.14), in: CheinRadius.continuous(CheinRadius.s))
        .accessibilityElement(children: .combine)
        .l08RsRise()
    }
}

/// One row of the Revolut action card.
struct L08RsActionItem: Identifiable {
    let title: CheinCopy
    var destructive: Bool = false
    var id: String { title.zh }
}

/// `P.openActionSheet` (proto.js): a card that rises from the bottom edge over a dark scrim, with a grab bar,
/// a 20 pt title, full-width 54 pt pills and a ghost 取消. Drag down or tap the scrim to close.
struct L08RsActionCard: View {
    @Environment(\.cheinLang) private var lang
    let presented: Bool
    var title: CheinCopy?
    var message: CheinCopy?
    let items: [L08RsActionItem]
    var cancel: CheinCopy = L08Strings.cancel
    let onPick: (L08RsActionItem) -> Void
    let onCancel: () -> Void
    @State private var drag: CGFloat = 0
    @State private var picks = 0
    @State private var warns = 0
    @State private var closes = 0
    @State private var snapArmed = false

    var body: some View {
        ZStack(alignment: .bottom) {
            if presented {
                CheinColor.settingsGround.opacity(0.72)
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture { close() }
                    .transition(.opacity)
                card
                    .offset(y: drag)
                    .gesture(pull)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .accessibilityAddTraits(.isModal)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .animation(CheinMotion.sheet, value: presented)
        .cheinHaptic(.selection, trigger: picks)
        .cheinHaptic(.light, trigger: warns)
        .cheinHaptic(.light, trigger: closes)
        .onChange(of: presented) { _, _ in drag = 0 }
    }

    private var card: some View {
        VStack(spacing: 0) {
            Capsule()
                .fill(CheinColor.textTertiary)
                .frame(width: CheinRadius.l + CheinRadius.s, height: CheinRadius.xs / 2 + 1)
                .padding(.bottom, CheinRadius.s + CheinRadius.xs / 4)
            if let title {
                L08Text(copy: title, style: .title3, weight: .bold)
                    .multilineTextAlignment(.center)
                    .padding(.top, CheinRadius.xs * 0.75)
                    .padding(.bottom, CheinRadius.xs)
            }
            if let message {
                L08Text(copy: message, style: .subhead, color: CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.bottom, CheinSpace.side)
            }
            VStack(spacing: CheinRadius.s - CheinRadius.xs / 4) {
                ForEach(items) { item in
                    pill(item.title, color: item.destructive ? CheinColor.destructive : CheinColor.textPrimary, fill: CheinColor.secondaryFill) {
                        if item.destructive { warns += 1 } else { picks += 1 }
                        onPick(item)
                    }
                }
                pill(cancel, color: CheinColor.textSecondary, fill: CheinColor.surface) { close() }
            }
            .padding(.top, title == nil ? 0 : CheinRadius.xs + CheinRadius.xs / 4)
        }
        .padding(.top, CheinRadius.s - CheinRadius.xs / 4)
        .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 4)
        .padding(.bottom, CheinSpace.side + CheinRadius.xs / 4)
        .frame(maxWidth: .infinity)
        .background(CheinColor.surface.opacity(0.98), in: CheinRadius.continuous(CheinRadius.sheet))
        .overlay(CheinRadius.continuous(CheinRadius.sheet).stroke(CheinColor.secondaryFill, lineWidth: 0.5))
        .padding(.horizontal, CheinRadius.s - CheinRadius.xs / 4)
        .padding(.bottom, CheinRadius.s - CheinRadius.xs / 4)
    }

    private func pill(_ copy: CheinCopy, color: Color, fill: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(copy.text(lang))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(color)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinSpace.side)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta + 2)
                .background(fill, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(L08RsPress(scale: 0.97))
    }

    private var pull: some Gesture {
        DragGesture(minimumDistance: CheinRadius.xs)
            .onChanged { value in
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    drag = L08Feel.resist(value.translation.height, range: 0...CGFloat.greatestFiniteMagnitude)
                }
                let inZone = value.translation.height > CheinSpace.rowHeight * 2
                if inZone, snapArmed == false {
                    snapArmed = true
                    closes += 1
                } else if inZone == false {
                    snapArmed = false
                }
            }
            .onEnded { value in
                if value.predictedEndTranslation.height > CheinSpace.rowHeight * 2 {
                    close(tick: snapArmed == false)
                } else {
                    snapArmed = false
                    withAnimation(L08Feel.release(CheinMotion.sheet, response: 0.33, dampingFraction: 1, velocity: value.velocity.height)) {
                        drag = 0
                    }
                }
            }
    }

    private func close(tick: Bool = true) {
        if tick { closes += 1 }
        snapArmed = false
        onCancel()
    }
}

/// `.ios-sh`: glass ✕ on the left, 17 pt title, and a ✓ on the right that stays dim until `ready`.
/// An early ✓ tap still calls `onOK` so the page can say what is missing.
struct L08RsSheetHead: View {
    @Environment(\.cheinLang) private var lang
    let title: CheinCopy
    let onClose: () -> Void
    var ready: Bool = true
    var onOK: (() -> Void)?
    @State private var oks = 0

    var body: some View {
        HStack(spacing: CheinRadius.xs) {
            CheinGlassClose(action: onClose)
            Text(title.text(lang))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
                .accessibilityAddTraits(.isHeader)
            if let onOK {
                Button {
                    oks += 1
                    onOK()
                } label: {
                    Image(systemName: "checkmark")
                        .font(.chein(.subhead, weight: .bold))
                        .foregroundStyle(CheinColor.primaryText)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .background(CheinColor.primaryFill, in: Circle())
                        .opacity(ready ? 1 : 0.35)
                }
                .buttonStyle(L08RsPress(scale: 0.88))
                .accessibilityLabel(Text(CheinCopy(zh: "完成", en: "Done").text(lang)))
                .cheinHaptic(.light, trigger: oks)
            } else {
                Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
            }
        }
        .padding(.horizontal, CheinRadius.s)
        .padding(.top, CheinRadius.s)
        .padding(.bottom, CheinRadius.s + CheinRadius.xs / 4)
    }
}

/// `.field`: 13 pt grey label, 22 pt rounded input (58 pt tall) that turns red on error, hint row with message + counter.
struct L08RsField: View {
    @Environment(\.cheinLang) private var lang
    let label: CheinCopy
    let placeholder: CheinCopy
    @Binding var text: String
    var limit: Int = 30
    var error: CheinCopy?
    var multiline: Bool = false
    var showsCount: Bool = true

    var body: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            L08Text(copy: label, style: .footnote, weight: .medium, color: CheinColor.textTertiary)
                .padding(.horizontal, CheinRadius.xs / 2)
            input
                .background(error == nil ? CheinColor.surface : CheinColor.destructive.opacity(0.2), in: CheinRadius.continuous(CheinRadius.card))
                .animation(CheinMotion.press, value: error == nil)
                .onChange(of: text) { _, value in
                    if value.count > limit { text = String(value.prefix(limit)) }
                }
                .accessibilityLabel(Text(label.text(lang)))
            if showsCount || error != nil {
                HStack(alignment: .top) {
                    if let error {
                        HStack(spacing: CheinRadius.xs / 2) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .font(.chein(.caption))
                            L08Text(copy: error, style: .caption, color: CheinColor.destructive)
                        }
                        .foregroundStyle(CheinColor.destructive)
                        .transition(.opacity)
                    }
                    Spacer(minLength: CheinSpace.side)
                    if showsCount {
                        Text("\(text.count)/\(limit)")
                            .font(.chein(.caption))
                            .foregroundStyle(error == nil ? CheinColor.textTertiary : CheinColor.destructive)
                            .contentTransition(.numericText())
                    }
                }
                .padding(.horizontal, CheinRadius.xs / 2)
            }
        }
    }

    @ViewBuilder private var input: some View {
        if multiline {
            ZStack(alignment: .topLeading) {
                if text.isEmpty {
                    Text(placeholder.text(lang))
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textTertiary)
                        .padding(.horizontal, CheinRadius.m + CheinRadius.xs / 4)
                        .padding(.vertical, CheinRadius.m + CheinRadius.xs / 4)
                        .allowsHitTesting(false)
                }
                TextEditor(text: $text)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .scrollContentBackground(.hidden)
                    .padding(.horizontal, CheinRadius.s)
                    .padding(.vertical, CheinRadius.xs)
                    .frame(minHeight: CheinSpace.rowHeight + CheinSpace.cta - CheinRadius.xs / 2)
            }
        } else {
            TextField(placeholder.text(lang), text: $text)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.horizontal, CheinRadius.m + CheinRadius.xs / 4)
                .frame(minHeight: CheinSpace.fieldHeight)
        }
    }
}

/// `btn small` (36 pt visual in a 44 pt hit area, 13 pt label, 16 pt side padding): grey bordered, or the white primary pill.
struct L08RsSmall: View {
    @Environment(\.cheinLang) private var lang
    let title: CheinCopy
    var primary: Bool = false
    var enabled: Bool = true
    var haptic: CheinHaptic = .light
    var label: CheinCopy?
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Text(title.text(lang))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(primary ? CheinColor.primaryText : CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinSpace.side)
                .padding(.vertical, CheinRadius.xs / 2)
                .frame(minHeight: CheinHit.minimum - CheinRadius.xs)
                .background(primary ? CheinColor.primaryFill : CheinColor.secondaryFill.opacity(0.6), in: Capsule())
                .overlay(Capsule().stroke(primary ? Color.clear : CheinColor.secondaryFill, lineWidth: 0.5))
                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(L08RsPress(scale: 0.95))
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.5)
        .accessibilityLabel(Text((label ?? title).text(lang)))
        .cheinHaptic(haptic, trigger: taps)
    }
}

/// Cross-lane `data-push` with the prototype's params: the owning lane's real page (`L08DtPushedPage` →
/// `CheinRoutedPage(id:state:params:)`) pushed onto this navigation stack, with its own edge swipe-back.
struct L08RsPushes: ViewModifier {
    @Binding var push: L08DtPush?

    func body(content: Content) -> some View {
        content.navigationDestination(item: $push) { item in
            L08DtPushedPage(push: item)
        }
    }
}

extension View {
    func l08RsPushes(_ push: Binding<L08DtPush?>) -> some View {
        modifier(L08RsPushes(push: push))
    }
}
