import SwiftUI
import Observation
import CheinRoute
import CheinDesign
import CheinAssets

// Shared state and building blocks for im-new, friend-profile, blocked-users and social-privacy
// (proto/pages/channel/zz-social.js + friend-profile.js). Everything here is lane-local to L06People*.

// MARK: - Shared store (prototype: BLOCKED array + CH.follow, shared by every page that reads them)

struct L06PeopleBlocked: Identifiable, Equatable {
    let id: String
    let name: CheinCopy
    let detail: CheinCopy
    let letter: String
    let tint: Color
}

@MainActor
@Observable
final class L06PeopleBook {
    static let shared = L06PeopleBook()

    var blocked: [L06PeopleBlocked]
    var following: [String: Bool] = [:]

    private init() {
        blocked = [
            L06PeopleBlocked(id: "spam", name: CheinCopy(zh: "刷屏的小号", en: "Spam accounts"), detail: CheinCopy(zh: "12月3日 · 来自 #闲聊", en: "Dec 3 · from #chat"), letter: "刷", tint: CheinColor.sealInk),
            L06PeopleBlocked(id: "scalper", name: CheinCopy(zh: "路线黄牛", en: "Route scalper"), detail: CheinCopy(zh: "11月20日 · 来自私信", en: "Nov 20 · from a direct message"), letter: "路", tint: CheinColor.accent)
        ]
    }

    func isBlocked(_ id: String) -> Bool { blocked.contains { $0.id == id } }

    func block(_ id: String) {
        guard !isBlocked(id) else { return }
        following[id] = false
        blocked.insert(L06PeopleBlocked(
            id: id,
            name: L06People.name(id),
            detail: CheinCopy(zh: "刚刚 · 来自主页", en: "Just now · from their profile"),
            letter: L06People.letter(id),
            tint: L06People.color(id)
        ), at: 0)
    }

    func unblock(_ id: String) { blocked.removeAll { $0.id == id } }

    /// Puts a removed row back where it was (4 s undo).
    func restore(_ person: L06PeopleBlocked, at index: Int) {
        guard !isBlocked(person.id) else { return }
        blocked.insert(person, at: min(max(0, index), blocked.count))
    }
}

/// Runs `work` after `ms` milliseconds on the main actor (the prototype waits 320 ms before a pop-up opened from a pop-up).
@MainActor
func l06PeopleAfter(_ ms: Int, _ work: @escaping @MainActor () -> Void) {
    Task { @MainActor in
        try? await Task.sleep(for: .milliseconds(ms))
        work()
    }
}

// MARK: - Avatar

@MainActor
struct L06PeopleAvatar: View {
    let id: String
    var size: CGFloat = CheinRadius.l + CheinRadius.xs
    var letter: String?
    var tint: Color?
    var style: CheinTextStyle = .subhead
    /// Explicit picture (im-new rows use memoji); otherwise the person's own `CH.people[k].avatar`.
    var picture: String?

    var body: some View {
        ZStack {
            Circle().fill(tint ?? L06People.color(id))
            if let path = picture ?? L06People.picture(id) {
                CheinPicture(path).clipShape(Circle())
            } else {
                Text(letter ?? L06People.letter(id))
                    .font(.chein(style, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

// MARK: - Grouped list (proto .group / .cell / .group-title / .group-foot)

/// `.group-title` after the 12-12 spacing pass: 600 15 pt grey, 30 pt above, 20 pt side, 12 pt below.
@MainActor
struct L06PeopleGroupTitle: View {
    let copy: CheinCopy
    var body: some View {
        L06Label(copy, style: .subhead, weight: .semibold, color: CheinColor.textSecondary)
            .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 2)
            .padding(.top, CheinSpace.sectionTop)
            .padding(.bottom, CheinRadius.s)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}

@MainActor
struct L06PeopleFoot: View {
    let copy: CheinCopy
    var body: some View {
        L06Label(copy, style: .footnote, color: CheinColor.textSecondary)
            .padding(.horizontal, CheinSpace.side * 2)
            .padding(.bottom, CheinSpace.cardGap)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

@MainActor
struct L06PeopleGroup<Content: View>: View {
    @ViewBuilder var content: () -> Content
    var body: some View {
        // `.group{padding:6px 0;border-radius:22px;margin:0 16px 16px}`
        VStack(spacing: 0) { content() }
            .padding(.vertical, CheinRadius.xs - 2)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .clipShape(CheinRadius.continuous(CheinRadius.card))
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.cardGap)
    }
}

/// Divider slot between cells. The 12-12 spacing pass hides `.cell+.cell::before` (opacity 0): Revolut cards have no
/// hairlines, rows are separated by their 62 pt height alone, so this keeps the call sites and draws nothing.
@MainActor
struct L06PeopleHairline: View {
    var inset: CGFloat = CheinSpace.side
    var body: some View {
        Color.clear
            .frame(height: 0)
            .accessibilityHidden(true)
    }
}

/// `.cell{padding:12px 18px;gap:16px}` after the spacing pass.
fileprivate enum L06PeopleCellMetrics {
    static let side: CGFloat = CheinSpace.side + 2
    static let gap: CGFloat = CheinRadius.m
    /// `.cell .ic` 40 pt, radius 22 (a disc), white 8 %.
    static let icon: CGFloat = CheinRadius.l + CheinRadius.s
}

/// One `ui.cell`: optional icon tile, title, subtitle, value, chevron (default whenever it is tappable).
@MainActor
struct L06PeopleCell: View {
    let title: CheinCopy
    var subtitle: CheinCopy?
    var value: CheinCopy?
    var icon: String?
    var destructive = false
    var chevron: Bool?
    var separator = false
    var action: (() -> Void)?

    static var iconInset: CGFloat { L06PeopleCellMetrics.side + L06PeopleCellMetrics.icon + L06PeopleCellMetrics.gap }

    var body: some View {
        VStack(spacing: 0) {
            if separator { L06PeopleHairline(inset: icon == nil ? CheinSpace.side : L06PeopleCell.iconInset) }
            Button(action: { action?() }) {
                HStack(spacing: L06PeopleCellMetrics.gap) {
                    if let icon {
                        Image(systemName: icon)
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(width: L06PeopleCellMetrics.icon, height: L06PeopleCellMetrics.icon)
                            .background(CheinColor.textPrimary.opacity(0.08), in: Circle())
                            .accessibilityHidden(true)
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        L06Label(title, weight: .medium, color: destructive ? CheinColor.destructive : CheinColor.textPrimary)
                        if let subtitle {
                            L06Label(subtitle, style: .subhead, color: CheinColor.textSecondary)
                        }
                    }
                    Spacer(minLength: CheinRadius.xs)
                    if let value {
                        L06Label(value, style: .subhead, color: CheinColor.textSecondary, alignment: .trailing)
                    }
                    if chevron ?? (action != nil) {
                        Image(systemName: "chevron.right")
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(CheinColor.textTertiary)
                            .accessibilityHidden(true)
                    }
                }
                .padding(.horizontal, L06PeopleCellMetrics.side)
                .padding(.vertical, CheinRadius.s)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(L06PeopleRowPress())
            .disabled(action == nil)
        }
    }
}

/// `.cell:active` — a soft highlight on touch-down instead of a scale, as list rows do.
struct L06PeopleRowPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(CheinColor.textPrimary.opacity(configuration.isPressed ? 0.06 : 0))
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

/// Toggle cell (`ui.cell({ toggle })`): green iOS switch, selection haptic.
@MainActor
struct L06PeopleToggleCell: View {
    let title: CheinCopy
    var subtitle: CheinCopy?
    var separator = false
    @Binding var isOn: Bool
    var disabled = false
    var onChange: (Bool) -> Void = { _ in }

    var body: some View {
        VStack(spacing: 0) {
            if separator { L06PeopleHairline() }
            Toggle(isOn: Binding(get: { isOn }, set: { isOn = $0; onChange($0) })) {
                VStack(alignment: .leading, spacing: 3) {
                    L06Label(title, weight: .medium)
                    if let subtitle {
                        L06Label(subtitle, style: .subhead, color: CheinColor.textSecondary)
                    }
                }
            }
            .tint(CheinColor.success)
            .disabled(disabled)
            .padding(.horizontal, L06PeopleCellMetrics.side)
            .padding(.vertical, CheinRadius.s)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
        }
    }
}

/// Radio cell (`label.cell` + `input[type=radio]`): the iOS checkmark replaces the web radio dot.
@MainActor
struct L06PeopleRadioCell: View {
    let title: CheinCopy
    var subtitle: CheinCopy?
    let selected: Bool
    var separator = false
    let action: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(spacing: 0) {
            if separator { L06PeopleHairline() }
            Button(action: action) {
                HStack(spacing: L06PeopleCellMetrics.gap) {
                    VStack(alignment: .leading, spacing: 3) {
                        L06Label(title, weight: subtitle == nil ? .medium : .semibold)
                        if let subtitle {
                            L06Label(subtitle, style: .subhead, color: CheinColor.textSecondary)
                        }
                    }
                    Spacer(minLength: CheinRadius.xs)
                    ZStack {
                        Circle()
                            .strokeBorder(selected ? CheinColor.accent : CheinColor.textTertiary, lineWidth: 1.5)
                        if selected {
                            Circle()
                                .fill(CheinColor.accent)
                                .padding(CheinRadius.xs / 2)
                                .transition(.scale.combined(with: .opacity))
                        }
                    }
                    .frame(width: CheinRadius.card, height: CheinRadius.card)
                    .animation(CheinMotion.pop, value: selected)
                    .accessibilityHidden(true)
                }
                .padding(.horizontal, L06PeopleCellMetrics.side)
                .padding(.vertical, CheinRadius.s)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(L06PeopleRowPress())
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(selected ? AccessibilityTraits.isSelected : AccessibilityTraits())
            .accessibilityLabel(Text(title.text(lang)))
        }
    }
}

// MARK: - Empty state (proto .state-box)

@MainActor
struct L06PeopleEmpty: View {
    let icon: String
    let title: CheinCopy
    var detail: CheinCopy?
    var actionTitle: CheinCopy?
    var action: (() -> Void)?

    var body: some View {
        // `.state-box` after the spacing pass: margin 28 16, padding 32 22, gap 14, radius 22.
        VStack(spacing: CheinRadius.s + 2) {
            Image(systemName: icon)
                .font(.chein(.title2, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinSpace.fieldHeight - 2, height: CheinSpace.fieldHeight - 2)
                .background(CheinColor.secondaryFill, in: Circle())
                .accessibilityHidden(true)
            L06Label(title, style: .title3, weight: .bold, alignment: .center)
            if let detail {
                L06Label(detail, style: .subhead, color: CheinColor.textSecondary, alignment: .center)
            }
            if let actionTitle, let action {
                Button(action: action) {
                    L06Label(actionTitle, weight: .semibold, color: CheinColor.primaryText, alignment: .center)
                        .padding(.horizontal, CheinRadius.card)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.primaryFill, in: Capsule())
                }
                .buttonStyle(L06ChannelViewsPressStyle())
                .padding(.top, CheinRadius.xs)
            }
        }
        .padding(.horizontal, CheinRadius.card)
        .padding(.vertical, CheinSpace.sectionTop + 2)
        .frame(maxWidth: .infinity)
        .overlay(CheinRadius.continuous(CheinRadius.card).strokeBorder(CheinColor.textTertiary.opacity(0.35), lineWidth: 0.5))
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinRadius.l)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Pills (primary = white, secondary = grey)

@MainActor
struct L06PeoplePill: View {
    let title: CheinCopy
    var primary = true
    var destructiveText = false
    var busy = false
    var enabled = true
    var height: CGFloat = CheinSpace.cta
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                if busy {
                    ProgressView()
                        .tint(primary ? CheinColor.primaryText : CheinColor.textPrimary)
                } else {
                    L06Label(title, weight: .semibold, color: textColor, alignment: .center)
                }
            }
            .frame(maxWidth: .infinity, minHeight: height)
            .background(primary ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
            .opacity(enabled ? 1 : 0.45)
            .contentShape(Capsule())
        }
        .buttonStyle(L06ChannelViewsPressStyle())
        .animation(CheinMotion.press, value: busy)
    }

    private var textColor: Color {
        if destructiveText { return CheinColor.destructive }
        return primary ? CheinColor.primaryText : CheinColor.textPrimary
    }
}

// MARK: - Revolut pop-ups (proto openActionSheet / openDialog, `rv-*`)

struct L06PeopleAction: Identifiable {
    let id = UUID()
    let title: CheinCopy
    var destructive = false
    let run: () -> Void
}

struct L06PeopleActionSheet: Identifiable {
    let id = UUID()
    var title: CheinCopy?
    var message: CheinCopy?
    let actions: [L06PeopleAction]
}

struct L06PeopleAlert: Identifiable {
    let id = UUID()
    let title: CheinCopy
    var message: CheinCopy?
    let confirm: CheinCopy
    var danger = false
    let run: () -> Void
}

/// Bottom Revolut card for action sheets (grab, bold title, grey text, full-width pills, ghost 取消) and the centred
/// Revolut dialog (warning icon when destructive, white primary pill, grey 取消). The card can be dragged down to close.
@MainActor
struct L06PeoplePopups: View {
    @Binding var sheet: L06PeopleActionSheet?
    @Binding var alert: L06PeopleAlert?
    @EnvironmentObject private var session: L06Session
    @State private var drag: CGFloat = 0

    var body: some View {
        ZStack {
            if sheet != nil || alert != nil {
                CheinColor.ground.opacity(0.6)
                    .ignoresSafeArea()
                    .onTapGesture { dismiss() }
                    .transition(.opacity)
                    .accessibilityHidden(true)
            }
            if let sheet {
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    sheetCard(sheet)
                        .offset(y: drag)
                        .gesture(sheetDrag)
                }
                .padding(.horizontal, CheinRadius.xs)
                .padding(.bottom, CheinRadius.xs)
                .transition(.move(edge: .bottom))
            }
            if let alert {
                alertCard(alert)
                    .padding(.horizontal, CheinSpace.side * 2)
                    .transition(.scale(scale: 0.88).combined(with: .opacity))
            }
        }
        .animation(CheinMotion.sheet, value: sheet?.id)
        .animation(CheinMotion.pop, value: alert?.id)
        .allowsHitTesting(sheet != nil || alert != nil)
    }

    private func dismiss() {
        withAnimation(CheinMotion.sheet) {
            sheet = nil
            alert = nil
            drag = 0
        }
    }

    private var sheetDrag: some Gesture {
        DragGesture(minimumDistance: CheinRadius.xs / 2)
            .onChanged { value in
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) { drag = max(0, value.translation.height) }
            }
            .onEnded { value in
                if value.predictedEndTranslation.height > CheinSpace.rowHeight * 2 || value.translation.height > CheinSpace.rowHeight * 1.5 {
                    session.bump(.light)
                    dismiss()
                } else {
                    withAnimation(CheinMotion.sheet) { drag = 0 }
                }
            }
    }

    private func sheetCard(_ spec: L06PeopleActionSheet) -> some View {
        let solo = spec.actions.count == 1
        return VStack(spacing: CheinRadius.s) {
            Capsule()
                .fill(CheinColor.textTertiary)
                .frame(width: CheinRadius.sheet, height: CheinRadius.xs / 2 + 1)
                .padding(.bottom, CheinRadius.xs / 2)
                .accessibilityHidden(true)
            if let title = spec.title {
                L06Label(title, style: .title3, weight: .bold, alignment: .center)
                    .frame(maxWidth: .infinity)
            }
            if let message = spec.message {
                L06Label(message, style: .subhead, color: CheinColor.textSecondary, alignment: .center)
                    .frame(maxWidth: .infinity)
            }
            VStack(spacing: CheinRadius.xs + 2) {
                ForEach(spec.actions) { action in
                    Button {
                        if action.destructive { session.bump(.warning) }
                        let run = action.run
                        withAnimation(CheinMotion.sheet) {
                            sheet = nil
                            drag = 0
                        }
                        run()
                    } label: {
                        L06Label(action.title, weight: .semibold, color: action.destructive ? CheinColor.destructive : (solo ? CheinColor.primaryText : CheinColor.textPrimary), alignment: .center)
                            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                            .background(solo && !action.destructive ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
                            .contentShape(Capsule())
                    }
                    .buttonStyle(L06ChannelViewsPressStyle())
                }
                Button {
                    session.bump(.selection)
                    dismiss()
                } label: {
                    L06Label(CheinCopy(zh: "取消", en: "Cancel"), weight: .semibold, color: CheinColor.textSecondary, alignment: .center)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                        .background(CheinColor.secondaryFill.opacity(0.35), in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(L06ChannelViewsPressStyle())
            }
            .padding(.top, CheinRadius.xs / 2)
        }
        .padding(.horizontal, CheinSpace.side + 2)
        .padding(.top, CheinRadius.xs + 2)
        .padding(.bottom, CheinSpace.side + 2)
        .frame(maxWidth: .infinity)
        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.sheet))
        .background(CheinColor.surface.opacity(0.85), in: CheinRadius.continuous(CheinRadius.sheet))
    }

    private func alertCard(_ spec: L06PeopleAlert) -> some View {
        VStack(spacing: CheinRadius.s) {
            if spec.danger {
                Image(systemName: "exclamationmark.triangle")
                    .font(.chein(.title1, weight: .semibold))
                    .foregroundStyle(CheinColor.warning)
                    .padding(.bottom, CheinRadius.xs / 2)
                    .accessibilityHidden(true)
            }
            L06Label(spec.title, style: .title3, weight: .bold, alignment: .center)
                .frame(maxWidth: .infinity)
            if let message = spec.message {
                L06Label(message, style: .subhead, color: CheinColor.textSecondary, alignment: .center)
                    .frame(maxWidth: .infinity)
            }
            VStack(spacing: CheinRadius.xs + 2) {
                L06PeoplePill(title: spec.confirm, primary: true, destructiveText: spec.danger) {
                    if spec.danger { session.bump(.warning) }
                    let run = spec.run
                    withAnimation(CheinMotion.pop) { alert = nil }
                    run()
                }
                L06PeoplePill(title: CheinCopy(zh: "取消", en: "Cancel"), primary: false) {
                    session.bump(.selection)
                    withAnimation(CheinMotion.pop) { alert = nil }
                }
            }
            .padding(.top, CheinRadius.xs)
        }
        .padding(CheinSpace.side + CheinRadius.xs / 2)
        .frame(maxWidth: .infinity)
        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.l))
        .background(CheinColor.surface.opacity(0.85), in: CheinRadius.continuous(CheinRadius.l))
        .accessibilityAddTraits(.isModal)
    }
}

// MARK: - 举报: one reason-based sheet (zz-social.js report-reasons)

@MainActor
struct L06PeopleReportSheet: View {
    var what: CheinCopy = CheinCopy(zh: "内容", en: "content")
    let close: () -> Void
    @EnvironmentObject private var session: L06Session
    @Environment(\.cheinLang) private var lang
    @State private var pick: Int?
    @State private var note = ""
    @State private var busy = false

    private let reasons: [(CheinCopy, CheinCopy)] = [
        (CheinCopy(zh: "垃圾广告或引流", en: "Spam ads or lead generation"), CheinCopy(zh: "推广、刷屏、诱导加群", en: "Promotion, spam, luring people into groups")),
        (CheinCopy(zh: "辱骂或人身攻击", en: "Abuse or personal attacks"), CheinCopy(zh: "侮辱、威胁、骚扰", en: "Insults, threats, harassment")),
        (CheinCopy(zh: "色情或低俗", en: "Sexual or vulgar content"), CheinCopy(zh: "不适合公开展示的内容", en: "Content not suitable for public display")),
        (CheinCopy(zh: "诈骗或虚假信息", en: "Scam or misinformation"), CheinCopy(zh: "假活动、假票、索要钱款", en: "Fake events, fake tickets, asking for money")),
        (CheinCopy(zh: "危险行为", en: "Dangerous behavior"), CheinCopy(zh: "鼓励危险路线或违规进入场所", en: "Encouraging dangerous routes or trespassing")),
        (CheinCopy(zh: "侵犯版权或隐私", en: "Copyright or privacy violation"), CheinCopy(zh: "盗用照片、泄露他人信息", en: "Stolen photos, leaking others' info")),
        (CheinCopy(zh: "其他", en: "Other"), CheinCopy(zh: "写下具体原因", en: "Describe the reason"))
    ]

    init(what: CheinCopy = CheinCopy(zh: "内容", en: "content"), close: @escaping () -> Void) {
        self.what = what
        self.close = close
    }

    private var title: CheinCopy { CheinCopy(zh: "举报\(what.zh)", en: "Report \(what.en)") }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                CheinGlassClose { close() }
                Spacer(minLength: CheinRadius.xs)
                L06Label(title, style: .title3, weight: .bold, alignment: .center)
                Spacer(minLength: CheinRadius.xs)
                Button(action: submit) {
                    Image(systemName: "checkmark")
                        .font(.chein(.subhead, weight: .bold))
                        .foregroundStyle(pick == nil ? CheinColor.textTertiary : CheinColor.primaryText)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .background(pick == nil ? CheinColor.secondaryFill : CheinColor.primaryFill, in: Circle())
                }
                .buttonStyle(L06ChannelViewsPressStyle())
                .accessibilityLabel(Text(CheinCopy(zh: "提交举报", en: "Submit report").text(lang)))
                .accessibilityHint(Text(pick == nil ? CheinCopy(zh: "先选择一个原因", en: "Pick a reason first").text(lang) : ""))
            }
            .padding(.horizontal, CheinSpace.side)
            .l06HeaderDrag()
            ScrollView {
                VStack(spacing: 0) {
                    L06Label(CheinCopy(zh: "选择最贴近的原因，我们会在 24 小时内处理。", en: "Pick the closest reason and we'll handle it within 24 hours."), style: .footnote, color: CheinColor.textSecondary, alignment: .center)
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.vertical, CheinRadius.s)
                    L06PeopleGroup {
                        ForEach(Array(reasons.enumerated()), id: \.offset) { index, reason in
                            L06PeopleRadioCell(title: reason.0, subtitle: reason.1, selected: pick == index, separator: index > 0) {
                                withAnimation(CheinMotion.pop) { pick = index }
                                session.bump(.selection)
                            }
                        }
                    }
                    L06Editor(prompt: CheinCopy(zh: "补充说明（选填），例如：他在 #闲聊 连续发了 6 条广告", en: "Additional details (optional), e.g. He posted 6 ads in a row in #chat"), text: $note, axis: .vertical)
                        .accessibilityLabel(Text(CheinCopy(zh: "补充说明", en: "Additional notes").text(lang)))
                        .padding(.horizontal, CheinSpace.side)
                    VStack(spacing: CheinRadius.xs) {
                        L06PeoplePill(title: CheinCopy(zh: "提交举报", en: "Submit report"), busy: busy, enabled: pick != nil, action: submit)
                        if pick == nil {
                            L06Label(CheinCopy(zh: "先选择一个原因", en: "Pick a reason first"), style: .footnote, color: CheinColor.textSecondary, alignment: .center)
                                .frame(maxWidth: .infinity)
                                .transition(.opacity)
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinSpace.side - 2)
                    .padding(.bottom, CheinSpace.sectionTop)
                    .animation(CheinMotion.glass, value: pick == nil)
                }
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private func submit() {
        guard !busy else { return }
        guard pick != nil else {
            session.toast("先选择一个原因", "Pick a reason first", haptic: .warning)
            return
        }
        busy = true
        session.bump(.light)
        if let safety = CheinSafety.data {
            guard let target = session.reportTarget, let index = pick else {
                busy = false
                session.toast("这里暂时还不能举报", "Reporting isn't available here yet", haptic: .warning)
                return
            }
            let reason = reasons[index].0.zh
            let detail = note.trimmingCharacters(in: .whitespacesAndNewlines)
            Task { @MainActor in
                let result = await safety.report(target, reason: reason, note: detail)
                busy = false
                guard result == .done else {
                    let text = CheinSafety.failureText(result)
                    session.toast(text.zh, text.en, haptic: .warning)
                    return
                }
                close()
                session.toast("已提交举报，处理结果会通知你", "Report submitted. We'll notify you of the result.")
            }
            return
        }
        l06PeopleAfter(700) {
            busy = false
            close()
            session.toast("已提交举报，处理结果会通知你", "Report submitted. We'll notify you of the result.")
        }
    }
}

// MARK: - Scroll offset (iOS 17: no onScrollGeometryChange)

struct L06PeopleScrollY: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}
