import SwiftUI
import CheinDesign
import CheinAssets

// channel-create (新建群聊) and channel-info (频道信息) — proto/pages/channel/channel-admin.js.
// Sheets follow the prototype's iOS sheet header (glass ✕ · title · ✓ mirroring the sheet's primary button);
// member menus and confirmations are Revolut-style cards (white primary, grey secondary, red destructive text).

// MARK: - Metrics (derived from CheinDesign tokens)

fileprivate enum L06ChannelMetric {
    /// 86 pt group mark (prototype .channel-ihead .big)
    static let mark: CGFloat = CheinSpace.rowHeight + CheinSpace.titleToContent
    /// 30 pt colour swatch
    static let swatch: CGFloat = CheinRadius.l + CheinRadius.xs / 4
    /// 24 pt pick check
    static let check: CGFloat = CheinSpace.titleToContent
    /// 40 pt avatar in pick rows and sheets
    static let pick: CGFloat = CheinHit.minimum - CheinRadius.xs / 2
    /// 38 pt avatar in the selected strip
    static let chosen: CGFloat = CheinHit.minimum - CheinRadius.xs * 0.75
    /// 46 pt avatar in the member grid
    static let grid: CGFloat = CheinHit.minimum + CheinRadius.xs / 4
    /// 76 pt success seal
    static let done: CGFloat = CheinSpace.rowHeight + CheinRadius.s + CheinRadius.xs / 4
    /// 56 pt state-box icon
    static let stateIcon: CGFloat = CheinHit.minimum + CheinRadius.s
    /// 40 pt row icon well
    static let cellIcon: CGFloat = CheinHit.minimum - CheinRadius.xs / 2
    /// 64 × 44 history thumbnail
    static let thumb: CGFloat = CheinSpace.rowHeight + CheinRadius.xs / 4
    /// 110 pt notice editor
    static let tallField: CGFloat = CheinSpace.rowHeight + CheinSpace.sectionTop + CheinRadius.m + CheinRadius.xs / 4
    /// 36 pt small pill
    static let smallPill: CGFloat = CheinRadius.l + CheinRadius.xs
    static let gap10: CGFloat = CheinRadius.xs + CheinRadius.xs / 4
    static let gap14: CGFloat = CheinRadius.s + CheinRadius.xs / 4
    static let gap18: CGFloat = CheinSpace.side + CheinRadius.xs / 4
    static let gap22: CGFloat = CheinSpace.titleToContent - CheinRadius.xs / 4
    static let line: CGFloat = CheinRadius.xs / 5
}

// MARK: - Revolut-style menus and confirmations

fileprivate struct L06ChannelChoice: Identifiable {
    let id = UUID()
    let title: CheinCopy
    let destructive: Bool
    let run: () -> Void

    init(_ zh: String, _ en: String, destructive: Bool = false, run: @escaping () -> Void) {
        self.title = CheinCopy(zh: zh, en: en)
        self.destructive = destructive
        self.run = run
    }
}

fileprivate struct L06ChannelPrompt: Identifiable {
    enum Style { case actions, dialog }
    let id = UUID()
    let style: Style
    let title: CheinCopy
    let message: CheinCopy?
    let danger: Bool
    let choices: [L06ChannelChoice]

    init(_ style: Style, _ title: CheinCopy, message: CheinCopy? = nil, danger: Bool = false, choices: [L06ChannelChoice]) {
        self.style = style
        self.title = title
        self.message = message
        self.danger = danger
        self.choices = choices
    }
}

@MainActor
fileprivate struct L06ChannelPromptLayer: View {
    @Binding var prompt: L06ChannelPrompt?
    @EnvironmentObject private var session: L06Session

    var body: some View {
        ZStack {
            if prompt != nil {
                CheinColor.ground.opacity(0.6)
                    .ignoresSafeArea()
                    .onTapGesture { prompt = nil }
                    .transition(.opacity)
            }
            if let current = prompt {
                if current.style == .actions {
                    VStack(spacing: 0) {
                        Spacer(minLength: 0)
                        actionCard(current)
                    }
                    .padding(.horizontal, L06ChannelMetric.gap10)
                    .padding(.bottom, L06ChannelMetric.gap10)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                } else {
                    dialogCard(current)
                        .padding(.horizontal, L06ChannelMetric.gap18)
                        .transition(.scale(scale: 1.08).combined(with: .opacity))
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .animation(CheinMotion.sheet, value: prompt?.id)
        .allowsHitTesting(prompt != nil)
    }

    private func actionCard(_ current: L06ChannelPrompt) -> some View {
        VStack(spacing: L06ChannelMetric.gap10) {
            Capsule()
                .fill(CheinColor.textTertiary)
                .frame(width: CheinRadius.l + CheinRadius.s, height: CheinRadius.xs * 0.625)
                .padding(.bottom, CheinRadius.xs / 2)
            L06Label(current.title, style: .title3, weight: .bold, alignment: .center)
                .frame(maxWidth: .infinity)
                .padding(.bottom, CheinRadius.xs / 2)
            if let message = current.message {
                L06Label(message, style: .subhead, color: CheinColor.textSecondary, alignment: .center)
                    .frame(maxWidth: .infinity)
            }
            ForEach(current.choices) { choice in
                pill(choice.title, fill: CheinColor.secondaryFill, ink: choice.destructive ? CheinColor.destructive : CheinColor.textPrimary) {
                    pick(choice)
                }
            }
            pill(CheinCopy(zh: "取消", en: "Cancel"), fill: CheinColor.textPrimary.opacity(0.07), ink: CheinColor.textSecondary) {
                prompt = nil
            }
        }
        .padding(.horizontal, L06ChannelMetric.gap18)
        .padding(.top, L06ChannelMetric.gap10)
        .padding(.bottom, L06ChannelMetric.gap18)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.sheet))
        .gesture(
            DragGesture(minimumDistance: CheinRadius.xs)
                .onEnded { value in
                    if value.translation.height > CheinSpace.rowHeight {
                        prompt = nil
                        session.bump(.light)
                    }
                }
        )
    }

    private func dialogCard(_ current: L06ChannelPrompt) -> some View {
        VStack(spacing: 0) {
            if current.danger {
                Image(systemName: "exclamationmark.triangle")
                    .font(.chein(.title1, weight: .semibold))
                    .foregroundStyle(CheinColor.warning)
                    .padding(.bottom, L06ChannelMetric.gap14)
                    .accessibilityHidden(true)
            }
            L06Label(current.title, style: .title3, weight: .bold, alignment: .center)
                .frame(maxWidth: .infinity)
            if let message = current.message {
                L06Label(message, style: .subhead, color: CheinColor.textSecondary, alignment: .center)
                    .frame(maxWidth: .infinity)
                    .padding(.top, L06ChannelMetric.gap10)
            }
            VStack(spacing: L06ChannelMetric.gap10) {
                ForEach(current.choices) { choice in
                    pill(choice.title, fill: CheinColor.primaryFill, ink: choice.destructive ? CheinColor.destructive : CheinColor.primaryText) {
                        pick(choice)
                    }
                }
                pill(CheinCopy(zh: "取消", en: "Cancel"), fill: CheinColor.secondaryFill, ink: CheinColor.textPrimary) {
                    prompt = nil
                }
            }
            .padding(.top, L06ChannelMetric.gap22)
        }
        .padding(.horizontal, L06ChannelMetric.gap22)
        .padding(.top, CheinSpace.sectionTop)
        .padding(.bottom, L06ChannelMetric.gap22)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.sheet))
        .overlay(CheinRadius.continuous(CheinRadius.sheet).strokeBorder(CheinColor.textPrimary.opacity(0.1), lineWidth: 0.5))
    }

    private func pill(_ title: CheinCopy, fill: Color, ink: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            L06Label(title, weight: .semibold, color: ink, alignment: .center)
                .padding(.horizontal, CheinSpace.side)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                .background(fill, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(L06ChannelViewsPressStyle())
    }

    private func pick(_ choice: L06ChannelChoice) {
        let run = choice.run
        prompt = nil
        if choice.destructive { session.bump(.warning) }
        run()
    }
}

// MARK: - Building blocks

@MainActor
fileprivate struct L06ChannelStateBox: View {
    let icon: String
    let title: CheinCopy
    var detail: CheinCopy?
    var actionTitle: CheinCopy?
    var busy = false
    var compact = false
    var action: (() -> Void)?
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(spacing: L06ChannelMetric.gap14) {
            if !compact {
                Image(systemName: icon)
                    .font(.chein(.title2))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: L06ChannelMetric.stateIcon, height: L06ChannelMetric.stateIcon)
                    .background(CheinColor.secondaryFill, in: Circle())
                    .accessibilityHidden(true)
            }
            L06Label(title, style: compact ? .subhead : .title3, weight: .bold, alignment: .center)
            if let detail {
                L06Label(detail, style: .subhead, color: CheinColor.textSecondary, alignment: .center)
            }
            if let actionTitle, let action {
                Button(action: action) {
                    ZStack {
                        L06Label(actionTitle, weight: .semibold, color: CheinColor.primaryText, alignment: .center)
                            .opacity(busy ? 0 : 1)
                        if busy {
                            ProgressView().tint(CheinColor.primaryText)
                        }
                    }
                    .padding(.horizontal, L06ChannelMetric.gap22)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.primaryFill, in: Capsule())
                }
                .buttonStyle(L06ChannelViewsPressStyle())
                .disabled(busy)
                .padding(.top, CheinRadius.xs / 2)
                .accessibilityLabel(Text(actionTitle.text(lang)))
            }
        }
        .padding(.horizontal, L06ChannelMetric.gap22)
        .padding(.vertical, compact ? CheinRadius.m + CheinRadius.xs / 2 : CheinSpace.sectionTop + CheinRadius.xs / 4)
        .frame(maxWidth: .infinity)
        .overlay(CheinRadius.continuous(CheinRadius.card).strokeBorder(CheinColor.textPrimary.opacity(0.1), lineWidth: 0.5))
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, compact ? L06ChannelMetric.gap10 : CheinRadius.l)
    }
}

@MainActor
fileprivate struct L06ChannelCard<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0) { content() }
            .padding(.vertical, CheinRadius.xs * 0.75)
            .frame(maxWidth: .infinity)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .padding(.horizontal, CheinSpace.side)
    }
}

@MainActor
fileprivate struct L06ChannelGroupTitle: View {
    let copy: CheinCopy

    var body: some View {
        L06Label(copy, style: .subhead, weight: .semibold, color: CheinColor.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 2)
            .padding(.top, CheinSpace.sectionTop)
            .padding(.bottom, CheinRadius.s)
            .accessibilityAddTraits(.isHeader)
    }
}

@MainActor
fileprivate struct L06ChannelFoot: View {
    let copy: CheinCopy

    var body: some View {
        L06Label(copy, style: .footnote, color: CheinColor.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CheinSpace.side * 2)
            .padding(.top, L06ChannelMetric.gap18)
    }
}

fileprivate struct L06ChannelCellPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(CheinColor.textPrimary.opacity(configuration.isPressed ? 0.06 : 0))
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

fileprivate struct L06ChannelQuickPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .animation(configuration.isPressed ? CheinMotion.press : CheinMotion.pop, value: configuration.isPressed)
    }
}

@MainActor
fileprivate struct L06ChannelCellIcon: View {
    let name: String

    var body: some View {
        Image(systemName: name)
            .font(.chein(.body, weight: .medium))
            .foregroundStyle(CheinColor.textPrimary)
            .frame(width: L06ChannelMetric.cellIcon, height: L06ChannelMetric.cellIcon)
            .background(CheinColor.textPrimary.opacity(0.08), in: Circle())
            .accessibilityHidden(true)
    }
}

@MainActor
fileprivate struct L06ChannelCell: View {
    var icon: String?
    let title: CheinCopy
    var sub: CheinCopy?
    var value: CheinCopy?
    var chevron = true
    var destructive = false
    var action: (() -> Void)?

    var body: some View {
        Button { action?() } label: {
            HStack(spacing: CheinSpace.side) {
                if let icon { L06ChannelCellIcon(name: icon) }
                VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                    L06Label(title, weight: .medium, color: destructive ? CheinColor.destructive : CheinColor.textPrimary)
                    if let sub {
                        L06Label(sub, style: .subhead, color: CheinColor.textTertiary)
                    }
                }
                Spacer(minLength: CheinRadius.xs)
                if let value {
                    L06Label(value, style: .subhead, color: CheinColor.textTertiary, alignment: .trailing)
                }
                if chevron {
                    Image(systemName: "chevron.right")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textTertiary)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinRadius.s)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(L06ChannelCellPress())
        .disabled(action == nil)
    }
}

@MainActor
fileprivate struct L06ChannelToggleCell: View {
    var icon: String?
    let title: CheinCopy
    var sub: CheinCopy?
    @Binding var isOn: Bool
    var changed: (Bool) -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        HStack(spacing: CheinSpace.side) {
            if let icon { L06ChannelCellIcon(name: icon) }
            VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                L06Label(title, weight: .medium)
                if let sub {
                    L06Label(sub, style: .subhead, color: CheinColor.textTertiary)
                }
            }
            Spacer(minLength: CheinRadius.xs)
            Toggle(isOn: Binding(get: { isOn }, set: { value in
                isOn = value
                changed(value)
            })) {
                Text(title.text(lang))
            }
            .labelsHidden()
            .tint(CheinColor.success)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinRadius.s)
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
    }
}

@MainActor
fileprivate struct L06ChannelFace: View {
    let id: String
    let size: CGFloat

    var body: some View {
        if let path = L06People.picture(id) {
            // channel-admin.js `mav`/`mbg`: a person with an avatar shows the photo on the raised fill.
            CheinPicture(path)
                .frame(width: size, height: size)
                .background(CheinColor.secondaryFill)
                .clipShape(Circle())
                .accessibilityHidden(true)
        } else {
            Text(L06People.letter(id))
                .font(.chein(size > CheinHit.minimum ? .title3 : .subhead, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: size, height: size)
                .background(L06People.color(id), in: Circle())
                .accessibilityHidden(true)
        }
    }
}

@MainActor
fileprivate struct L06ChannelCheck: View {
    let on: Bool

    var body: some View {
        ZStack {
            Circle().fill(on ? CheinColor.accent : Color.clear)
            Circle().strokeBorder(on ? CheinColor.accent : CheinColor.textTertiary, lineWidth: L06ChannelMetric.line)
            Image(systemName: "checkmark")
                .font(.chein(.caption, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .scaleEffect(on ? 1 : 0.4)
                .opacity(on ? 1 : 0)
        }
        .frame(width: L06ChannelMetric.check, height: L06ChannelMetric.check)
        .animation(CheinMotion.pop, value: on)
        .accessibilityHidden(true)
    }
}

@MainActor
fileprivate struct L06ChannelSearch: View {
    let prompt: CheinCopy
    var label: CheinCopy?
    @Binding var text: String
    @Environment(\.cheinLang) private var lang

    var body: some View {
        HStack(spacing: CheinRadius.xs) {
            Image(systemName: "magnifyingglass")
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(CheinColor.textTertiary)
                .accessibilityHidden(true)
            TextField(prompt.text(lang), text: $text)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .accessibilityLabel(Text((label ?? prompt).text(lang)))
            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textTertiary)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L06ChannelViewsPressStyle())
                .accessibilityLabel(Text(CheinCopy(zh: "清除", en: "Clear").text(lang)))
            }
        }
        .padding(.leading, CheinRadius.s)
        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum + CheinRadius.xs / 2, alignment: .leading)
        .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.card))
    }
}

fileprivate struct L06ChannelFieldSkin: ViewModifier {
    let focused: Bool
    let error: Bool
    let tall: Bool
    let onSheet: Bool

    func body(content: Content) -> some View {
        content
            .font(.chein(.body))
            .foregroundStyle(CheinColor.textPrimary)
            .padding(.horizontal, L06ChannelMetric.gap18)
            .padding(.vertical, tall ? L06ChannelMetric.gap18 : 0)
            .frame(maxWidth: .infinity, minHeight: tall ? L06ChannelMetric.tallField : CheinSpace.fieldHeight, alignment: tall ? .topLeading : .leading)
            .background(fill, in: CheinRadius.continuous(CheinRadius.card))
            .animation(CheinMotion.press, value: focused)
            .animation(CheinMotion.press, value: error)
    }

    private var fill: Color {
        if error { return CheinColor.destructive.opacity(0.2) }
        if focused { return CheinColor.textPrimary.opacity(0.18) }
        return onSheet ? CheinColor.secondaryFill : CheinColor.surface
    }
}

@MainActor
fileprivate struct L06ChannelField: View {
    var label: CheinCopy?
    let prompt: CheinCopy
    @Binding var text: String
    var hint: CheinCopy?
    var counter: String?
    var error = false
    var multiline = false
    var onSheet = false
    var focusTick = 0
    @FocusState private var focused: Bool
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            if let label {
                VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                    L06Label(label, style: .caption, weight: .medium, color: CheinColor.textSecondary)
                        .accessibilityHidden(true)
                    TextField(prompt.text(lang), text: $text)
                        .focused($focused)
                        .accessibilityLabel(Text(label.text(lang)))
                }
                .padding(.vertical, CheinRadius.s)
                .frame(minHeight: CheinSpace.rowHeight + CheinRadius.xs / 2)
                .modifier(L06ChannelFieldSkin(focused: focused, error: error, tall: false, onSheet: onSheet))
            } else {
                input
            }
            if hint != nil || counter != nil {
                HStack(alignment: .top, spacing: CheinRadius.xs) {
                    if let hint {
                        L06Label(hint, style: .footnote, color: hintColor)
                    }
                    Spacer(minLength: CheinRadius.xs)
                    if let counter {
                        Text(counter)
                            .font(.chein(.footnote))
                            .monospacedDigit()
                            .foregroundStyle(hintColor)
                    }
                }
                .padding(.horizontal, CheinRadius.xs * 0.75)
            }
        }
        .onChange(of: focusTick) { _, _ in focused = true }
    }

    private var hintColor: Color {
        if error { return CheinColor.destructive }
        return label == nil ? CheinColor.textTertiary : CheinColor.textSecondary
    }

    @ViewBuilder
    private var input: some View {
        if multiline {
            TextField(prompt.text(lang), text: $text, axis: .vertical)
                .lineLimit(4...8)
                .focused($focused)
                .modifier(L06ChannelFieldSkin(focused: focused, error: error, tall: true, onSheet: onSheet))
        } else {
            TextField(prompt.text(lang), text: $text)
                .focused($focused)
                .modifier(L06ChannelFieldSkin(focused: focused, error: error, tall: false, onSheet: onSheet))
        }
    }
}

@MainActor
fileprivate struct L06ChannelSheetHeader: View {
    let title: CheinCopy
    let close: () -> Void
    var trailing: AnyView?

    var body: some View {
        HStack(alignment: .top, spacing: CheinRadius.xs) {
            CheinGlassClose(action: close)
            Spacer(minLength: 0)
            L06Label(title, style: .title3, weight: .bold, alignment: .center)
                .frame(minHeight: CheinHit.minimum)
            Spacer(minLength: 0)
            if let trailing {
                trailing
            } else {
                Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
            }
        }
        .l06HeaderDrag()
    }
}

@MainActor
fileprivate struct L06ChannelSecondaryPill: View {
    let title: CheinCopy
    var icon: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: CheinRadius.xs) {
                if let icon {
                    Image(systemName: icon)
                        .font(.chein(.body, weight: .semibold))
                        .accessibilityHidden(true)
                }
                L06Label(title, weight: .semibold, alignment: .center)
            }
            .foregroundStyle(CheinColor.textPrimary)
            .padding(.horizontal, CheinSpace.side)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
            .background(CheinColor.textPrimary.opacity(0.08), in: Capsule())
            .overlay(Capsule().strokeBorder(CheinColor.textPrimary.opacity(0.14), lineWidth: 0.5))
        }
        .buttonStyle(L06ChannelViewsPressStyle())
    }
}

@MainActor
fileprivate struct L06ChannelProfileSkeleton: View {
    @State private var pulse = false
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            HStack(spacing: CheinRadius.s) {
                Circle()
                    .fill(CheinColor.surface)
                    .frame(width: CheinSpace.rowHeight + CheinRadius.s, height: CheinSpace.rowHeight + CheinRadius.s)
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    bar(CheinRadius.card)
                        .padding(.trailing, CheinSpace.rowHeight + CheinSpace.side)
                    bar(CheinRadius.m - CheinRadius.xs / 4)
                        .padding(.trailing, CheinSpace.rowHeight * 2)
                }
            }
            bar(CheinSpace.cta)
            bar(CheinSpace.rowHeight * 2 + CheinRadius.m)
        }
        .padding(CheinSpace.side)
        .opacity(pulse ? 0.5 : 1)
        .onAppear {
            withAnimation(CheinMotion.sheet.speed(0.3).repeatForever(autoreverses: true)) { pulse = true }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(CheinCopy(zh: "加载中", en: "Loading").text(lang)))
    }

    private func bar(_ height: CGFloat) -> some View {
        CheinRadius.continuous(CheinRadius.s)
            .fill(CheinColor.surface)
            .frame(maxWidth: .infinity)
            .frame(height: height)
    }
}

// MARK: - channel-create

fileprivate enum L06ChannelNameIssue { case clear, short, sensitive }

fileprivate struct L06ChannelCreated {
    var id: String
    var name: CheinCopy
    var count: Int

    /// Catalog `success` with no fresh draft shows CH.convs.c2 (苏州河摄影社 · 4 位成员).
    static let sample = L06ChannelCreated(id: "c2", name: CheinCopy(zh: "苏州河摄影社", en: "Suzhou Creek Photo Club"), count: 4)
}

@MainActor
struct ChannelCreateView: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @EnvironmentObject private var session: L06Session
    @Environment(\.cheinRootTab) private var rootTab
    @Environment(\.cheinLang) private var lang
    let state: String
    @State private var phase: String
    @State private var name = ""
    @State private var showingExample: Bool
    @State private var scrolled = false
    @State private var issue: L06ChannelNameIssue
    @State private var colorIndex = 0
    @State private var picks: [String] = []
    @State private var clubID = ""
    @State private var review = false
    @State private var linkJoin = true
    @State private var query = ""
    @State private var showClubs = false
    @State private var showShare = false
    @State private var busy = false
    @State private var focusTick = 0
    @State private var created = L06ChannelCreated.sample
    @State private var sealOn = false

    init(state: String) {
        self.state = state
        _phase = State(initialValue: state)
        _showingExample = State(initialValue: state == "failed")
        _issue = State(initialValue: state == "failed" ? .sensitive : .clear)
    }

    private var working: Bool { busy || phase == "submitting" }
    private var trimmed: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var showsForm: Bool { phase != "signed-out" && phase != "success" }
    private let title = CheinCopy(zh: "新建群聊", en: "New group chat")

    var body: some View {
        Group {
            if showsForm {
                VStack(spacing: 0) {
                    HStack(spacing: CheinRadius.xs) {
                        if session.canGoBack { CheinBackButton { session.back() } }
                        Spacer(minLength: CheinRadius.xs)
                        navCreate
                    }
                    .padding(.trailing, CheinSpace.side)
                    .overlay {
                        if scrolled && !typeSize.isAccessibilitySize {
                            L06Label(title, weight: .semibold, lines: 1)
                                .padding(.horizontal, CheinSpace.rowHeight + CheinSpace.sectionTop)
                                .accessibilityAddTraits(.isHeader)
                                .allowsHitTesting(false)
                        }
                    }
                    form
                }
                .background(CheinAmbientGround().ignoresSafeArea())
            } else {
                L06Page(title: title) { content }
            }
        }
        .onAppear {
            if phase == "submitting" { startFinish(after: 1.2) }
        }
        .l06EdgeBack()
        .overlay {
            L06DragSheet(isPresented: $showClubs, fitsContent: true) { clubSheet }
            L06DragSheet(isPresented: $showShare) { L06ShareSurface { showShare = false } }
        }
    }

    private var navCreate: some View {
        Button(action: create) {
            L06Label(CheinCopy(zh: "创建", en: "Create"), style: .subhead, weight: .semibold)
                .padding(.horizontal, L06ChannelMetric.gap10)
                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().strokeBorder(CheinColor.textTertiary.opacity(0.5), lineWidth: 0.5))
                .contentShape(Capsule())
        }
        .buttonStyle(L06ChannelViewsPressStyle())
        .disabled(working)
        .accessibilityLabel(Text(CheinCopy(zh: "创建", en: "Create").text(lang)))
    }

    @ViewBuilder
    private var content: some View {
        if phase == "signed-out" {
            ScrollView {
                L06ChannelStateBox(
                    icon: "person",
                    title: CheinCopy(zh: "登录后查看", en: "Log in to view"),
                    detail: CheinCopy(zh: "登录后创建群聊", en: "Log in to create a group chat"),
                    actionTitle: CheinCopy(zh: "登录", en: "Log in")
                ) {
                    session.go("login")
                }
            }
        } else {
            ScrollView { success }
        }
    }

    // MARK: success

    private var success: some View {
        VStack(spacing: L06ChannelMetric.gap10) {
            Image(systemName: "checkmark")
                .font(.chein(.largeTitle, weight: .bold))
                .foregroundStyle(CheinColor.success)
                .frame(width: L06ChannelMetric.done, height: L06ChannelMetric.done)
                .background(CheinColor.success.opacity(0.18), in: Circle())
                .scaleEffect(sealOn ? 1 : 0.4)
                .opacity(sealOn ? 1 : 0)
                .accessibilityHidden(true)
            L06Label(CheinCopy(zh: "群聊已创建", en: "Group chat created"), style: .title3, weight: .bold, alignment: .center)
            L06Label(createdLine, color: CheinColor.textSecondary, alignment: .center)
            VStack(spacing: CheinRadius.xs) {
                CheinButton(CheinCopy(zh: "进入群聊", en: "Join group chat").text(lang)) { enterCreated() }
                CheinButton(CheinCopy(zh: "邀请更多人", en: "Invite more people").text(lang), kind: .secondary, haptic: .light) {
                    showShare = true
                }
                CheinButton(CheinCopy(zh: "回到频道", en: "Back to channel").text(lang), kind: .secondary, haptic: .selection) {
                    if let rootTab { rootTab("channel", nil, nil) } else { session.go("channel") }
                }
            }
            .padding(.top, CheinSpace.side)
        }
        .padding(.horizontal, CheinSpace.titleToContent)
        .padding(.vertical, CheinSpace.sectionTop + L06ChannelMetric.gap10)
        .frame(maxWidth: .infinity)
        .onAppear {
            session.bump(.success)
            withAnimation(CheinMotion.pop) { sealOn = true }
        }
    }

    private var createdLine: CheinCopy {
        let n = created.count
        return CheinCopy(
            zh: "「\(created.name.zh)」· \(n) 位成员",
            en: "“\(created.name.en)” · \(n) \(n == 1 ? "member" : "members")"
        )
    }

    // MARK: form

    private var form: some View {
        ScrollView {
            VStack(spacing: 0) {
                L06Label(title, style: .largeTitle, weight: .bold)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.bottom, CheinSpace.titleToContent)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityHidden(scrolled && !typeSize.isAccessibilitySize)
                    .onGeometryChange(for: Bool.self) { proxy in
                        // proto.js bindLargeTitle switches at 92% of 56 pt.
                        proxy.frame(in: .named("channel-create")).minY <= -52
                    } action: { scrolled = $0 }
                if phase == "failed" {
                    failBanner.padding(.bottom, CheinRadius.s)
                }
                groupMark
                swatches
                nameField
                settingsCard
                L06ChannelFoot(copy: CheinCopy(zh: "关联俱乐部后，俱乐部成员可以在「频道」里直接找到这个群聊。", en: "Once linked to a club, club members can find this group chat directly in Channels."))
                L06ChannelGroupTitle(copy: CheinCopy(zh: "邀请成员 · 已选 \(picks.count)", en: "Invite members · Selected \(picks.count)"))
                friendsSection
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .coordinateSpace(name: "channel-create")
        .safeAreaInset(edge: .bottom, spacing: 0) {
            ctaButton
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private var failBanner: some View {
        HStack(alignment: .top, spacing: CheinRadius.xs) {
            Image(systemName: "exclamationmark.triangle")
                .font(.chein(.subhead, weight: .semibold))
                .accessibilityHidden(true)
            L06Label(CheinCopy(zh: "创建失败：群名称包含敏感词，请修改后重试", en: "Couldn't create: the group name contains a sensitive word. Edit it and try again."), style: .footnote, color: CheinColor.destructive)
            Spacer(minLength: 0)
        }
        .foregroundStyle(CheinColor.destructive)
        .padding(.horizontal, L06ChannelMetric.gap14)
        .padding(.vertical, CheinRadius.s)
        .background(CheinColor.destructive.opacity(0.14), in: CheinRadius.continuous(CheinRadius.s))
        .padding(.horizontal, CheinSpace.side)
        .transition(.move(edge: .top).combined(with: .opacity))
    }

    private var groupMark: some View {
        Button(action: cycleColor) {
            Text(name.isEmpty ? "群" : String(name.prefix(1)))
                .font(.chein(.largeTitle, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: L06ChannelMetric.mark, height: L06ChannelMetric.mark)
                .background(L06Lists.groupColors[colorIndex], in: CheinRadius.continuous(CheinRadius.l))
                .animation(CheinMotion.glass, value: colorIndex)
        }
        .buttonStyle(L06ChannelViewsPressStyle())
        .frame(maxWidth: .infinity)
        .padding(.bottom, L06ChannelMetric.gap14)
        .accessibilityLabel(Text(CheinCopy(zh: "更换群头像颜色", en: "Change group avatar color").text(lang)))
    }

    private var swatches: some View {
        HStack(spacing: 0) {
            ForEach(L06Lists.groupColors.indices, id: \.self) { index in
                Button { pickColor(index) } label: {
                    Circle()
                        .fill(L06Lists.groupColors[index])
                        .overlay(Circle().strokeBorder(colorIndex == index ? CheinColor.textPrimary : Color.clear, lineWidth: CheinRadius.xs / 4))
                        .frame(width: L06ChannelMetric.swatch, height: L06ChannelMetric.swatch)
                        .scaleEffect(colorIndex == index ? 1.12 : 1)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L06ChannelViewsPressStyle())
                .accessibilityLabel(Text(CheinCopy(zh: "颜色 \(index + 1)", en: "Color \(index + 1)").text(lang)))
                .accessibilityAddTraits(colorIndex == index ? [.isSelected] : [])
            }
        }
        .animation(CheinMotion.pop, value: colorIndex)
        .frame(maxWidth: .infinity)
        .padding(.bottom, CheinRadius.xs)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(CheinCopy(zh: "群头像颜色", en: "Group avatar color").text(lang)))
    }

    // A direct failed-state preview has an input example but no draft yet.
    private var nameInput: Binding<String> {
        Binding(get: {
            showingExample ? CheinCopy(zh: "免费送票群", en: "Free ticket group").text(lang) : name
        }, set: { value in
            showingExample = false
            name = String(value.prefix(20))
            if issue != .clear { withAnimation(CheinMotion.press) { issue = .clear } }
        })
    }

    private var nameField: some View {
        L06ChannelField(
            label: CheinCopy(zh: "群名称", en: "Group name"),
            prompt: CheinCopy(zh: "例如：周末城市漫游小队", en: "e.g. Weekend city roam squad"),
            text: nameInput,
            hint: hintCopy,
            counter: "\(name.count)/20",
            error: issue != .clear,
            focusTick: focusTick
        )
        .padding(.horizontal, CheinSpace.side)
    }

    private var hintCopy: CheinCopy {
        switch issue {
        case .sensitive: return CheinCopy(zh: "请换一个群名称", en: "Choose a different group name")
        case .short: return CheinCopy(zh: "请填写 2–20 个字的群名称", en: "Enter a group name of 2–20 characters")
        case .clear: return CheinCopy(zh: "2–20 个字", en: "2–20 characters")
        }
    }

    private var settingsCard: some View {
        L06ChannelCard {
            L06ChannelCell(icon: "person.2", title: CheinCopy(zh: "关联俱乐部", en: "Linked club"), value: clubTitle) {
                showClubs = true
                session.bump(.light)
            }
            L06ChannelToggleCell(icon: "lock", title: CheinCopy(zh: "入群需要审核", en: "Joining the group requires approval"), isOn: $review) { _ in
                session.bump(.selection)
            }
            L06ChannelToggleCell(icon: "globe", title: CheinCopy(zh: "允许通过链接加入", en: "Allow joining by link"), isOn: $linkJoin) { _ in
                session.bump(.selection)
            }
        }
        .padding(.top, CheinSpace.side)
    }

    private var clubTitle: CheinCopy {
        guard !clubID.isEmpty, let club = L06Lists.club(clubID) else {
            return CheinCopy(zh: "不关联", en: "Not linked")
        }
        return club.title
    }

    @ViewBuilder
    private var friendsSection: some View {
        if phase == "empty" {
            L06ChannelStateBox(
                icon: "person.badge.plus",
                title: CheinCopy(zh: "还没有可以邀请的好友", en: "No friends to invite yet"),
                detail: CheinCopy(zh: "先去关注一些玩家，或创建后分享邀请链接", en: "Follow some players first, or create one and share the invite link"),
                actionTitle: CheinCopy(zh: "去发现找人", en: "Find people in Discover")
            ) {
                if let rootTab { rootTab("clubs", nil, nil) } else { session.go("clubs") }
            }
        } else {
            VStack(spacing: 0) {
                L06ChannelSearch(prompt: CheinCopy(zh: "搜索好友", en: "Search friends"), text: $query)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.bottom, CheinRadius.xs * 0.75)
                chosenStrip
                L06ChannelCard {
                    ForEach(shownFriends, id: \.self) { id in pickRow(id) }
                    if shownFriends.isEmpty {
                        L06ChannelStateBox(icon: "magnifyingglass", title: CheinCopy(zh: "没有找到这位好友", en: "Couldn't find this friend"), compact: true)
                    }
                }
            }
        }
    }

    private var chosenStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: CheinRadius.xs) {
                ForEach(picks, id: \.self) { id in
                    Button { toggle(id) } label: {
                        L06ChannelFace(id: id, size: L06ChannelMetric.chosen)
                            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(L06ChannelViewsPressStyle())
                    .transition(.scale(scale: 0.4).combined(with: .opacity))
                    .accessibilityLabel(Text(CheinCopy(zh: "移除\(L06People.name(id).zh)", en: "Remove \(L06People.name(id).en)").text(lang)))
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, picks.isEmpty ? CheinRadius.xs : L06ChannelMetric.gap10)
            .frame(minHeight: CheinRadius.xs)
        }
    }

    private var shownFriends: [String] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return L06People.friends }
        return L06People.friends.filter { id in
            let blob = L06People.name(id).text(lang) + L06People.level(id).text(lang)
            return blob.localizedCaseInsensitiveContains(q)
        }
    }

    private func pickRow(_ id: String) -> some View {
        let on = picks.contains(id)
        return Button { toggle(id) } label: {
            HStack(spacing: CheinRadius.s) {
                L06ChannelCheck(on: on)
                L06ChannelFace(id: id, size: L06ChannelMetric.pick)
                VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                    L06Label(L06People.name(id), weight: .medium)
                    L06Label(L06People.level(id), style: .footnote, color: CheinColor.textTertiary)
                }
                Spacer(minLength: CheinRadius.xs)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, L06ChannelMetric.gap10)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(L06ChannelCellPress())
        .accessibilityLabel(Text(L06People.name(id).text(lang)))
        .accessibilityAddTraits(on ? [.isSelected] : [])
    }

    private var ctaButton: some View {
        Button(action: create) {
            ZStack {
                L06Label(CheinCopy(zh: "创建", en: "Create"), weight: .semibold, color: CheinColor.primaryText, alignment: .center)
                    .opacity(working ? 0 : 1)
                if working {
                    ProgressView().tint(CheinColor.primaryText)
                }
            }
            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
            .background(CheinColor.primaryFill, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(L06ChannelViewsPressStyle())
        .disabled(working)
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.s)
        .background {
            LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: CheinColor.ground, location: 0.4)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea(edges: .bottom)
        }
        .accessibilityLabel(Text(CheinCopy(zh: "创建", en: "Create").text(lang)))
    }

    // MARK: club sheet

    private var clubChoices: [L06Named] {
        [L06Named(id: "", title: CheinCopy(zh: "不关联", en: "Not linked"), detail: CheinCopy(zh: "只作为普通群聊", en: "Regular group chat only"))] + L06Lists.clubs
    }

    private var clubSheet: some View {
        VStack(spacing: CheinRadius.s) {
            L06ChannelSheetHeader(title: CheinCopy(zh: "关联俱乐部", en: "Linked club"), close: { showClubs = false })
                .padding(.horizontal, CheinSpace.side)
            VStack(spacing: 0) {
                ForEach(clubChoices) { club in clubRow(club) }
            }
            .padding(.bottom, CheinSpace.side)
        }
    }

    private func clubRow(_ club: L06Named) -> some View {
        let on = clubID == club.id
        return Button {
            clubID = club.id
            session.bump(.selection)
            showClubs = false
        } label: {
            HStack(spacing: CheinRadius.s) {
                L06ChannelCheck(on: on)
                VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                    L06Label(club.title, weight: .semibold)
                    L06Label(club.detail, style: .footnote, color: CheinColor.textTertiary)
                }
                Spacer(minLength: CheinRadius.xs)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, L06ChannelMetric.gap10)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(L06ChannelCellPress())
        .accessibilityAddTraits(on ? [.isSelected] : [])
    }

    // MARK: actions

    private func cycleColor() {
        pickColor((colorIndex + 1) % L06Lists.groupColors.count)
    }

    private func pickColor(_ index: Int) {
        colorIndex = index
        session.bump(.selection)
    }

    private func toggle(_ id: String) {
        withAnimation(CheinMotion.pop) {
            if let index = picks.firstIndex(of: id) { picks.remove(at: index) } else { picks.append(id) }
        }
        session.bump(.selection)
    }

    private func create() {
        guard !working else { return }
        if showingExample {
            session.bump(.error)
            focusTick += 1
            return
        }
        let value = trimmed
        if value.count < 2 {
            withAnimation(CheinMotion.press) { issue = .short }
            focusTick += 1
            session.toast("请先填写群名称", "Enter a group name first", haptic: .warning)
            return
        }
        if ["免费", "送票", "代购"].contains(where: { value.contains($0) }) {
            withAnimation(CheinMotion.pop) {
                phase = "failed"
                issue = .sensitive
            }
            session.bump(.error)
            return
        }
        session.bump(.medium)
        startFinish(after: 1.1)
    }

    private func startFinish(after seconds: Double) {
        guard !busy else { return }
        busy = true
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(seconds))
            finish()
        }
    }

    private func finish() {
        guard busy else { return }
        let value = trimmed
        let invited = picks.isEmpty ? ["you"] : picks
        session.createdPicks = invited
        session.roomLog["new"] = []
        created = L06ChannelCreated(
            id: "new",
            name: value.isEmpty ? CheinCopy(zh: "周末城市漫游小队", en: "Weekend City Roam Squad") : CheinCopy(zh: value, en: value),
            count: invited.count + 1
        )
        busy = false
        sealOn = false
        withAnimation(CheinMotion.push) { phase = "success" }
        picks = []
        clubID = ""
        colorIndex = 0
        review = false
        linkJoin = true
        query = ""
    }

    private func enterCreated() {
        let context = ["channel": created.id, "name": created.name.text(lang), "created": "1"]
        guard session.stack.count > 1 else {
            session.go("channel-chat", context: context)
            return
        }
        session.back()
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(120))
            session.go("channel-chat", context: context)
        }
    }
}

// MARK: - channel-info

fileprivate enum L06ChannelInfoSheet { case notice, rename, nick, history, members, invite }

fileprivate struct L06ChannelHistoryRow: Identifiable {
    let id: String
    let title: CheinCopy
    let detail: CheinCopy
    let image: Bool
    var picture: String? = nil
}

@MainActor
struct ChannelInfoView: View {
    @EnvironmentObject private var session: L06Session
    @Environment(\.cheinRootTab) private var rootTab
    @Environment(\.cheinLang) private var lang
    let state: String
    @State private var phase: String
    @State private var loaded = false
    @State private var roomID = "c1"
    @State private var members: [String] = []
    @State private var title = CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club")
    @State private var renamed = false
    @State private var notice: CheinCopy?
    @State private var nickname = L06People.name("me")
    @State private var muted = false
    @State private var pinned = false
    @State private var showNames = true
    @State private var review = false
    @State private var ownersOnly = false
    @State private var sheet: L06ChannelInfoSheet?
    @State private var lastSheet: L06ChannelInfoSheet = .members
    @State private var showShare = false
    @State private var prompt: L06ChannelPrompt?
    @State private var draft = ""
    @State private var historyFilter = 0
    @State private var historyQuery = ""
    @State private var memberQuery = ""
    @State private var retrying = false

    init(state: String) {
        self.state = state
        _phase = State(initialValue: state)
    }

    private var owner: Bool { phase == "owner" || L06ChatBox.room(roomID).owner }
    private var hasClub: Bool { L06Lists.club(roomID) != nil && (roomID == "c1" || roomID == "c2") }
    private var draftTrimmed: String { draft.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        L06Page(title: CheinCopy(zh: "频道信息", en: "Channel info"), settings: true) {
            content
        }
        .onAppear(perform: load)
        .l06EdgeBack()
        .overlay {
            L06DragSheet(
                isPresented: sheetPresented,
                recessed: showShare || prompt != nil,
                fitsContent: (sheet ?? lastSheet) == .notice && !owner
            ) {
                sheetBody(sheet ?? lastSheet)
            }
            L06DragSheet(isPresented: $showShare, recessed: prompt != nil) {
                L06ShareSurface { showShare = false }
            }
            L06ChannelPromptLayer(prompt: $prompt)
        }
    }

    private var sheetPresented: Binding<Bool> {
        Binding(get: { sheet != nil }, set: { if !$0 { sheet = nil } })
    }

    @ViewBuilder
    private var content: some View {
        switch phase {
        case "loading":
            L06ChannelProfileSkeleton()
        case "error":
            ScrollView {
                L06ChannelStateBox(
                    icon: "exclamationmark.triangle",
                    title: CheinCopy(zh: "频道信息加载失败", en: "Couldn't load channel info"),
                    detail: CheinCopy(zh: "网络开小差了，请稍后重试", en: "Network hiccup. Please try again later."),
                    actionTitle: CheinCopy(zh: "重试", en: "Retry"),
                    busy: retrying
                ) {
                    retry()
                }
            }
        case "signed-out":
            ScrollView {
                L06ChannelStateBox(
                    icon: "person",
                    title: CheinCopy(zh: "登录后查看", en: "Log in to view"),
                    detail: CheinCopy(zh: "登录后查看俱乐部频道和消息", en: "Log in to view club channels and messages"),
                    actionTitle: CheinCopy(zh: "登录", en: "Log in")
                ) {
                    session.go("login")
                }
            }
        case "no-permission":
            ScrollView {
                L06ChannelStateBox(
                    icon: "lock",
                    title: CheinCopy(zh: "你已不在这个频道", en: "You're no longer in this channel"),
                    detail: CheinCopy(zh: "被移出或频道已解散", en: "Removed, or the channel was dissolved"),
                    actionTitle: CheinCopy(zh: "返回", en: "Back")
                ) {
                    goBack()
                }
            }
        default:
            details
        }
    }

    private var details: some View {
        ScrollView {
            VStack(spacing: 0) {
                header
                quickRow
                membersSection
                channelSection
                notifySection
                if owner { manageSection }
                dangerCard
            }
            .padding(.bottom, CheinSpace.sectionTop + L06ChannelMetric.gap10)
        }
    }

    // MARK: header + quick actions

    private var header: some View {
        VStack(spacing: CheinRadius.xs * 0.75) {
            groupMark
            L06Label(title, style: .title3, weight: .bold, alignment: .center)
            L06Label(memberLine, style: .footnote, color: CheinColor.textTertiary, alignment: .center)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, L06ChannelMetric.gap18)
    }

    @ViewBuilder
    private var groupMark: some View {
        if owner {
            Button { open(.rename) } label: { markFace }
                .buttonStyle(L06ChannelViewsPressStyle())
                .accessibilityLabel(Text(CheinCopy(zh: "修改频道名称", en: "Rename channel").text(lang)))
        } else {
            markFace
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(title.text(lang)))
        }
    }

    private var markFace: some View {
        Text(markLetter)
            .font(.chein(.largeTitle, weight: .bold))
            .foregroundStyle(CheinColor.textPrimary)
            .frame(width: L06ChannelMetric.mark, height: L06ChannelMetric.mark)
            .background(L06People.color(roomID), in: CheinRadius.continuous(CheinRadius.l))
    }

    private var markLetter: String {
        if renamed { return String(title.text(lang).prefix(1)) }
        return L06People.letter(roomID)
    }

    private var memberLine: CheinCopy {
        let n = members.count
        if hasClub {
            return CheinCopy(zh: "\(n) 位成员 · 俱乐部频道", en: "\(n) \(n == 1 ? "member" : "members") · Club channel")
        }
        return CheinCopy(zh: "\(n) 位成员", en: "\(n) \(n == 1 ? "member" : "members")")
    }

    private var quickRow: some View {
        HStack(spacing: L06ChannelMetric.gap10) {
            quick(CheinCopy(zh: "发消息", en: "Send message"), icon: "bubble.left", on: false) { sendMessage() }
            quick(muted ? CheinCopy(zh: "已免打扰", en: "Muted") : CheinCopy(zh: "免打扰", en: "Do not disturb"), icon: muted ? "bell.slash" : "bell", on: muted) {
                muted.toggle()
                muteToast(muted)
            }
            quick(CheinCopy(zh: "查找记录", en: "Find records"), icon: "magnifyingglass", on: false) { open(.history) }
            quick(CheinCopy(zh: "分享", en: "Share"), icon: "square.and.arrow.up", on: false) {
                showShare = true
                session.bump(.light)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinRadius.xs / 2)
    }

    private func quick(_ label: CheinCopy, icon: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: CheinRadius.xs / 2) {
                Image(systemName: icon)
                    .font(.chein(.title3))
                    .foregroundStyle(on ? CheinColor.warning : CheinColor.textPrimary)
                    .contentTransition(.symbolEffect(.replace))
                    .accessibilityHidden(true)
                L06Label(label, style: .caption, weight: .medium, color: on ? CheinColor.warning : CheinColor.textPrimary, alignment: .center)
            }
            .padding(.horizontal, CheinRadius.xs / 2)
            .padding(.vertical, CheinRadius.xs)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
            .contentShape(Rectangle())
        }
        .buttonStyle(L06ChannelQuickPress())
        .accessibilityLabel(Text(label.text(lang)))
        .accessibilityAddTraits(on ? [.isSelected] : [])
    }

    // MARK: members

    private var gridColumns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: CheinRadius.xs * 0.75, alignment: .top), count: 5)
    }

    private var shownMembers: [String] { Array(members.prefix(owner ? 8 : 9)) }

    private var membersSection: some View {
        VStack(spacing: 0) {
            L06ChannelGroupTitle(copy: CheinCopy(zh: "成员", en: "Members"))
            L06ChannelCard {
                LazyVGrid(columns: gridColumns, spacing: L06ChannelMetric.gap14) {
                    ForEach(shownMembers, id: \.self) { id in memberTile(id) }
                    tileAction("plus", CheinCopy(zh: "邀请", en: "Invite"), label: CheinCopy(zh: "邀请成员", en: "Invite members")) { open(.invite) }
                    if owner {
                        tileAction("minus", CheinCopy(zh: "移除", en: "Remove"), label: CheinCopy(zh: "移除成员", en: "Remove member")) { open(.members) }
                    }
                }
                .padding(.horizontal, CheinRadius.s)
                .padding(.vertical, L06ChannelMetric.gap14)
                .animation(CheinMotion.pop, value: members)
                L06ChannelCell(title: CheinCopy(zh: "查看全部成员", en: "View all members"), value: CheinCopy(zh: "\(members.count) 人", en: "\(members.count) people")) {
                    open(.members)
                }
            }
        }
    }

    private func crowned(_ id: String) -> Bool {
        (id == "host" && !owner) || (id == "me" && owner)
    }

    private func memberTile(_ id: String) -> some View {
        Button { tapMember(id) } label: {
            VStack(spacing: CheinRadius.xs * 0.625) {
                L06ChannelFace(id: id, size: L06ChannelMetric.grid)
                    .overlay(alignment: .topTrailing) {
                        if crowned(id) { crown }
                    }
                L06Label(id == "me" ? CheinCopy(zh: "我", en: "Me") : L06People.name(id), style: .caption, color: CheinColor.textSecondary, lines: 2, alignment: .center)
            }
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L06ChannelViewsPressStyle())
        .transition(.scale(scale: 0.4).combined(with: .opacity))
        .accessibilityLabel(Text(crowned(id) ? CheinCopy(zh: "\(L06People.name(id).zh)，群主", en: "\(L06People.name(id).en), owner").text(lang) : L06People.name(id).text(lang)))
    }

    private var crown: some View {
        L06Label(CheinCopy(zh: "主", en: "Owner"), style: .caption, weight: .bold, color: CheinColor.primaryText, lines: 1)
            .padding(.horizontal, CheinRadius.xs / 2 - 1)
            .background(CheinColor.warning, in: CheinRadius.continuous(CheinRadius.xs * 0.625))
            .fixedSize()
            .offset(x: CheinRadius.xs / 2, y: -CheinRadius.xs / 2)
            .accessibilityHidden(true)
    }

    private func tileAction(_ icon: String, _ copy: CheinCopy, label: CheinCopy, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: CheinRadius.xs * 0.625) {
                Image(systemName: icon)
                    .font(.chein(.title3, weight: .medium))
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(width: L06ChannelMetric.grid, height: L06ChannelMetric.grid)
                    .overlay(
                        Circle().strokeBorder(
                            CheinColor.textTertiary,
                            style: StrokeStyle(lineWidth: L06ChannelMetric.line, dash: [CheinRadius.xs / 2, CheinRadius.xs * 0.375])
                        )
                    )
                L06Label(copy, style: .caption, color: CheinColor.textSecondary, lines: 2, alignment: .center)
            }
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L06ChannelViewsPressStyle())
        .accessibilityLabel(Text(label.text(lang)))
    }

    // MARK: groups

    private var channelSection: some View {
        VStack(spacing: 0) {
            L06ChannelGroupTitle(copy: CheinCopy(zh: "频道", en: "Channel"))
            L06ChannelCard {
                L06ChannelCell(title: CheinCopy(zh: "频道名称", en: "Channel name"), value: title) {
                    if owner {
                        open(.rename)
                    } else {
                        session.toast("只有群主可以修改名称", "Only the group owner can change the name", haptic: .warning)
                    }
                }
                L06ChannelCell(title: CheinCopy(zh: "置顶公告", en: "Pinned announcement"), sub: notice ?? CheinCopy(zh: "暂无公告", en: "No announcements yet")) {
                    open(.notice)
                }
                L06ChannelCell(title: CheinCopy(zh: "我在本频道的昵称", en: "My nickname in this channel"), value: nickname) {
                    open(.nick)
                }
                if hasClub {
                    L06ChannelCell(title: CheinCopy(zh: "所属俱乐部", en: "Club"), value: L06Lists.club(roomID)?.title) {
                        session.go("club-detail", context: ["club": roomID])
                    }
                }
            }
        }
    }

    private var notifySection: some View {
        VStack(spacing: 0) {
            L06ChannelGroupTitle(copy: CheinCopy(zh: "通知", en: "Notifications"))
            L06ChannelCard {
                L06ChannelToggleCell(
                    title: CheinCopy(zh: "消息免打扰", en: "Do not disturb"),
                    sub: CheinCopy(zh: "开启后仍会收到 @我 和公告", en: "You'll still get @mentions and announcements"),
                    isOn: $muted
                ) { on in
                    muteToast(on)
                }
                L06ChannelToggleCell(title: CheinCopy(zh: "置顶频道", en: "Pinned channel"), isOn: $pinned) { on in
                    session.toast(on ? "已置顶" : "已关闭置顶", on ? "Pinned" : "Unpinned", haptic: .selection)
                }
                L06ChannelToggleCell(title: CheinCopy(zh: "显示成员昵称", en: "Show member nicknames"), isOn: $showNames) { on in
                    session.toast(on ? "已显示昵称" : "已关闭显示昵称", on ? "Nicknames shown" : "Nicknames hidden", haptic: .selection)
                }
            }
        }
    }

    private var manageSection: some View {
        VStack(spacing: 0) {
            L06ChannelGroupTitle(copy: CheinCopy(zh: "管理", en: "Manage"))
            L06ChannelCard {
                L06ChannelToggleCell(icon: "lock", title: CheinCopy(zh: "入群需要审核", en: "Joining the group requires approval"), isOn: $review) { _ in
                    session.bump(.selection)
                }
                L06ChannelToggleCell(icon: "megaphone", title: CheinCopy(zh: "仅群主和管理员可以发言", en: "Only the group owner and admins can speak"), isOn: $ownersOnly) { _ in
                    session.bump(.selection)
                }
                L06ChannelCell(icon: "person.2", title: CheinCopy(zh: "入群申请", en: "Group join request"), value: CheinCopy(zh: "2", en: "2")) {
                    session.go("club-join-requests")
                }
                L06ChannelCell(icon: "star", title: CheinCopy(zh: "设置管理员", en: "Set admins")) {
                    open(.members)
                }
            }
        }
    }

    private var dangerCard: some View {
        L06ChannelCard {
            L06ChannelCell(title: CheinCopy(zh: "清空聊天记录", en: "Clear chat history"), chevron: false, destructive: true) {
                askClear()
            }
            L06ChannelCell(title: CheinCopy(zh: "举报", en: "Report"), chevron: false) {
                session.report()
            }
            L06ChannelCell(title: owner ? CheinCopy(zh: "解散频道", en: "Disband channel") : CheinCopy(zh: "退出频道", en: "Leave channel"), chevron: false, destructive: true) {
                askLeave()
            }
        }
        .padding(.top, L06ChannelMetric.gap22)
    }

    // MARK: sheets

    @ViewBuilder
    private func sheetBody(_ item: L06ChannelInfoSheet) -> some View {
        switch item {
        case .notice:
            if owner { noticeEditor } else { noticeReader }
        case .rename:
            renameSheet
        case .nick:
            nickSheet
        case .history:
            historySheet
        case .members:
            membersSheet
        case .invite:
            inviteSheet
        }
    }

    private var noticeEditor: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L06ChannelSheetHeader(
                title: CheinCopy(zh: "置顶公告", en: "Pinned announcement"),
                close: closeSheet,
                trailing: AnyView(
                    CheinFormConfirm(isComplete: !draftTrimmed.isEmpty, missing: CheinCopy(zh: "写一条所有成员都会看到的公告", en: "Write an announcement every member will see").text(lang)) {
                        saveNotice(clear: false)
                    }
                )
            )
            L06ChannelField(
                prompt: CheinCopy(zh: "写一条所有成员都会看到的公告", en: "Write an announcement every member will see"),
                text: $draft,
                hint: CheinCopy(zh: "发布后会在频道顶部置顶", en: "Pinned at the top of the channel once posted"),
                multiline: true,
                onSheet: true
            )
            .onChange(of: draft) { _, value in
                if value.count > 200 { draft = String(value.prefix(200)) }
            }
            HStack(spacing: CheinRadius.s) {
                CheinButton(CheinCopy(zh: "撤下公告", en: "Take down announcement").text(lang), kind: .secondary, haptic: .selection) {
                    saveNotice(clear: true)
                }
                CheinButton(CheinCopy(zh: "发布", en: "Publish").text(lang)) {
                    saveNotice(clear: false)
                }
            }
            Spacer(minLength: 0)
        }
        .padding([.horizontal, .bottom], CheinSpace.side)
    }

    private var noticeReader: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            L06ChannelSheetHeader(title: CheinCopy(zh: "置顶公告", en: "Pinned announcement"), close: closeSheet)
            L06Label(CheinCopy(zh: "群主·老陈 · 今天 17:40", en: "Group owner · Lao Chen · today 17:40"), style: .footnote, color: CheinColor.textTertiary)
            L06Label(notice ?? CheinCopy(zh: "暂无公告", en: "No announcements yet"))
                .lineSpacing(CheinRadius.xs * 0.75)
            CheinButton(CheinCopy(zh: "知道了", en: "Got it").text(lang), kind: .secondary, haptic: .selection) {
                closeSheet()
            }
            .padding(.top, CheinRadius.xs / 2)
        }
        .padding([.horizontal, .bottom], CheinSpace.side)
    }

    private var renameSheet: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L06ChannelSheetHeader(
                title: CheinCopy(zh: "修改频道名称", en: "Rename channel"),
                close: closeSheet,
                trailing: AnyView(
                    CheinFormConfirm(isComplete: draftTrimmed.count >= 2, missing: CheinCopy(zh: "名称至少 2 个字", en: "Name must be at least 2 characters").text(lang)) {
                        saveRename()
                    }
                )
            )
            L06ChannelField(prompt: CheinCopy(zh: "频道名称", en: "Channel name"), text: $draft, counter: "\(draft.count)/20", onSheet: true)
                .onChange(of: draft) { _, value in
                    if value.count > 20 { draft = String(value.prefix(20)) }
                }
            CheinButton(CheinCopy(zh: "保存", en: "Save").text(lang)) { saveRename() }
            Spacer(minLength: 0)
        }
        .padding([.horizontal, .bottom], CheinSpace.side)
    }

    private var nickSheet: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L06ChannelSheetHeader(
                title: CheinCopy(zh: "我在本频道的昵称", en: "My nickname in this channel"),
                close: closeSheet,
                trailing: AnyView(
                    CheinFormConfirm(isComplete: true, missing: "") { saveNick() }
                )
            )
            L06ChannelField(
                prompt: L06People.name("me"),
                text: $draft,
                hint: CheinCopy(zh: "只在这个频道里显示", en: "Shown only in this channel"),
                onSheet: true
            )
            .onChange(of: draft) { _, value in
                if value.count > 16 { draft = String(value.prefix(16)) }
            }
            CheinButton(CheinCopy(zh: "保存", en: "Save").text(lang)) { saveNick() }
            Spacer(minLength: 0)
        }
        .padding([.horizontal, .bottom], CheinSpace.side)
    }

    private var historyFilters: [CheinCopy] {
        [
            CheinCopy(zh: "全部", en: "All"),
            CheinCopy(zh: "图片", en: "Image"),
            CheinCopy(zh: "位置", en: "Location"),
            CheinCopy(zh: "路线", en: "Route"),
            CheinCopy(zh: "语音", en: "Voice")
        ]
    }

    private var historySheet: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            L06ChannelSheetHeader(title: CheinCopy(zh: "查找聊天记录", en: "Search chat history"), close: closeSheet)
                .padding(.horizontal, CheinSpace.side)
            L06ChannelSearch(prompt: CheinCopy(zh: "搜索", en: "Search"), label: CheinCopy(zh: "搜索聊天记录", en: "Search chat history"), text: $historyQuery)
                .padding(.horizontal, CheinSpace.side)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: L06ChannelMetric.gap10) {
                    ForEach(historyFilters.indices, id: \.self) { index in
                        CheinChip(historyFilters[index].text(lang), isOn: historyFilter == index) {
                            withAnimation(CheinMotion.glass) { historyFilter = index }
                            session.bump(.selection)
                        }
                    }
                }
                .padding(.horizontal, CheinSpace.side)
            }
            ScrollView {
                LazyVStack(spacing: 0) {
                    if historyRows.isEmpty {
                        L06Label(CheinCopy(zh: "没有相关记录", en: "No related records"), style: .footnote, color: CheinColor.textTertiary, alignment: .center)
                            .frame(maxWidth: .infinity)
                            .padding(CheinSpace.side)
                    } else {
                        ForEach(historyRows) { row in historyLine(row) }
                    }
                }
                .padding(.bottom, CheinSpace.side)
            }
        }
    }

    private func historyLine(_ row: L06ChannelHistoryRow) -> some View {
        Button { jump(row.id) } label: {
            HStack(spacing: CheinRadius.s) {
                if row.image {
                    CheinPicture(row.picture ?? L06ChatPhoto.picks[0])
                        .frame(width: L06ChannelMetric.thumb, height: CheinHit.minimum)
                        .clipShape(CheinRadius.continuous(CheinRadius.xs))
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                    L06Label(row.title, weight: .medium)
                    L06Label(row.detail, style: .footnote, color: CheinColor.textTertiary)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, L06ChannelMetric.gap10)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(L06ChannelCellPress())
    }

    private var historyRows: [L06ChannelHistoryRow] {
        guard !session.clearedRooms.contains(roomID) else { return [] }
        let allowed: [L06Bubble.Kind]
        switch historyFilter {
        case 1: allowed = [.image]
        case 2: allowed = [.location]
        case 3: allowed = [.route]
        case 4: allowed = [.voice]
        default: allowed = [.text, .image, .location, .route, .voice]
        }
        let q = historyQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        return L06ChatBox.roomMessages(roomID).filter { allowed.contains($0.kind) }.compactMap { bubble in
            let detail = preview(bubble)
            let who = bubble.author == "me" ? CheinCopy(zh: "我", en: "Me") : L06People.name(bubble.author)
            let blob = who.text(lang) + detail.text(lang)
            guard q.isEmpty || blob.localizedCaseInsensitiveContains(q) else { return nil }
            return L06ChannelHistoryRow(id: bubble.id, title: who, detail: detail, image: bubble.kind == .image, picture: bubble.kind == .image ? L06ChatPhoto.path(for: bubble) : nil)
        }
    }

    private func preview(_ bubble: L06Bubble) -> CheinCopy {
        switch bubble.kind {
        case .image: return CheinCopy(zh: "[图片]", en: "[Image]")
        case .voice: return CheinCopy(zh: "[语音]", en: "[Voice]")
        case .location: return CheinCopy(zh: "[位置] \(bubble.text.zh)", en: "[Location] \(bubble.text.en)")
        case .route: return CheinCopy(zh: "[路线] \(bubble.text.zh)", en: "[Route] \(bubble.text.en)")
        default: return bubble.text
        }
    }

    private var filteredMembers: [String] {
        let q = memberQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return members }
        return members.filter { id in
            let blob = memberTitle(id).text(lang)
            return blob.localizedCaseInsensitiveContains(q)
        }
    }

    private func memberTitle(_ id: String) -> CheinCopy {
        if id == "me" {
            return CheinCopy(zh: "\(L06People.name("me").zh)（我）", en: "\(L06People.name("me").en) (Me)")
        }
        return L06People.name(id)
    }

    private var membersSheet: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            L06ChannelSheetHeader(title: CheinCopy(zh: "全部成员 · \(members.count)", en: "All members · \(members.count)"), close: closeSheet)
                .padding(.horizontal, CheinSpace.side)
            L06ChannelSearch(prompt: CheinCopy(zh: "搜索成员", en: "Search members"), text: $memberQuery)
                .padding(.horizontal, CheinSpace.side)
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(filteredMembers, id: \.self) { id in memberRow(id) }
                }
                .padding(.bottom, CheinSpace.side)
            }
        }
    }

    @ViewBuilder
    private func memberRow(_ id: String) -> some View {
        if id == "me" {
            memberLineBody(id)
        } else {
            Button { menuFromSheet(id) } label: { memberLineBody(id) }
                .buttonStyle(L06ChannelCellPress())
        }
    }

    private func memberLineBody(_ id: String) -> some View {
        HStack(spacing: CheinRadius.s) {
            L06ChannelFace(id: id, size: L06ChannelMetric.pick)
            VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                L06Label(memberTitle(id), weight: .medium)
                L06Label(crowned(id) ? CheinCopy(zh: "群主", en: "Owner") : CheinCopy(zh: "成员", en: "Member"), style: .footnote, color: CheinColor.textTertiary)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, L06ChannelMetric.gap10)
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
        .contentShape(Rectangle())
    }

    private var inviteSheet: some View {
        let outside = L06People.friends.filter { !members.contains($0) }
        return VStack(alignment: .leading, spacing: CheinRadius.s) {
            L06ChannelSheetHeader(title: CheinCopy(zh: "邀请成员", en: "Invite members"), close: closeSheet)
                .padding(.horizontal, CheinSpace.side)
            ScrollView {
                LazyVStack(spacing: 0) {
                    if outside.isEmpty {
                        L06Label(CheinCopy(zh: "好友都已经在频道里了", en: "Your friends are already in the channel"), style: .footnote, color: CheinColor.textTertiary, alignment: .center)
                            .frame(maxWidth: .infinity)
                            .padding(CheinSpace.side)
                    } else {
                        ForEach(outside, id: \.self) { id in inviteLine(id) }
                    }
                }
            }
            L06ChannelSecondaryPill(title: CheinCopy(zh: "分享邀请链接", en: "Share invite link"), icon: "square.and.arrow.up") {
                showShare = true
                session.bump(.light)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.side)
        }
    }

    private func inviteLine(_ id: String) -> some View {
        Button { invite(id) } label: {
            HStack(spacing: CheinRadius.s) {
                L06ChannelFace(id: id, size: L06ChannelMetric.pick)
                VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                    L06Label(L06People.name(id), weight: .medium)
                    L06Label(L06People.level(id), style: .footnote, color: CheinColor.textTertiary)
                }
                Spacer(minLength: CheinRadius.xs)
                L06Label(CheinCopy(zh: "邀请", en: "Invite"), style: .footnote, weight: .semibold)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: L06ChannelMetric.smallPill)
                    .background(CheinColor.textPrimary.opacity(0.08), in: Capsule())
                    .overlay(Capsule().strokeBorder(CheinColor.textPrimary.opacity(0.14), lineWidth: 0.5))
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, L06ChannelMetric.gap10)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(L06ChannelCellPress())
        .accessibilityLabel(Text(CheinCopy(zh: "邀请\(L06People.name(id).zh)", en: "Invite \(L06People.name(id).en)").text(lang)))
    }

    // MARK: actions

    private func load() {
        guard !loaded else { return }
        loaded = true
        roomID = session.context["channel"] ?? session.context["id"] ?? "c1"
        let room = L06ChatBox.room(roomID)
        members = room.members
        title = room.name
        notice = room.notice
        ownersOnly = room.readonly
    }

    private func open(_ item: L06ChannelInfoSheet) {
        switch item {
        case .notice: draft = notice?.text(lang) ?? ""
        case .rename: draft = title.text(lang)
        case .nick: draft = nickname.text(lang)
        case .history: historyQuery = ""
        case .members: memberQuery = ""
        case .invite: break
        }
        lastSheet = item
        sheet = item
        session.bump(.light)
    }

    private func closeSheet() {
        sheet = nil
    }

    /// The prototype closes the current overlay first and opens the next one 330 ms later (CH.later).
    private func later(_ action: @escaping @MainActor () -> Void) {
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(330))
            action()
        }
    }

    private func present(_ next: L06ChannelPrompt) {
        prompt = next
        session.bump(next.style == .dialog ? .warning : .medium)
    }

    private func retry() {
        guard !retrying else { return }
        retrying = true
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(900))
            retrying = false
            withAnimation(CheinMotion.push) { phase = "normal" }
            session.bump(.success)
        }
    }

    private func goBack() {
        if session.stack.count > 1 { session.back() } else { session.go("channel") }
    }

    private func sendMessage() {
        if session.stack.count > 1 {
            session.back()
        } else {
            session.go("channel-chat", context: ["channel": roomID])
        }
    }

    private func muteToast(_ on: Bool) {
        session.toast(on ? "已开启免打扰" : "已关闭免打扰", on ? "Do Not Disturb on" : "Do Not Disturb turned off", haptic: .selection)
    }

    private func tapMember(_ id: String) {
        if id == "me" {
            if let rootTab { rootTab("me", nil, nil) } else { session.go("me") }
            return
        }
        present(memberMenu(id))
    }

    private func menuFromSheet(_ id: String) {
        closeSheet()
        later { present(memberMenu(id)) }
    }

    private func memberMenu(_ id: String) -> L06ChannelPrompt {
        let person = L06People.name(id)
        var choices = [
            L06ChannelChoice("查看主页", "View profile") { session.go("friend-profile", context: ["person": id]) },
            L06ChannelChoice("发私信", "Send direct message") { session.go("im-chat", context: ["peer": id]) },
            L06ChannelChoice("@ TA", "@ them") { mention(id) }
        ]
        if owner {
            choices.append(L06ChannelChoice("设为管理员", "Make admin") { session.toast("已设为管理员", "Set as admin") })
            choices.append(L06ChannelChoice("禁言 1 小时", "Mute for 1 hour") { session.toast("已禁言 1 小时", "Muted for 1 hour") })
            choices.append(L06ChannelChoice("移出频道", "Remove from channel", destructive: true) {
                later { askRemove(id) }
            })
        } else {
            choices.append(L06ChannelChoice("举报", "Report") {
                later { present(reportReasons()) }
            })
        }
        return L06ChannelPrompt(.actions, person, choices: choices)
    }

    private func reportReasons() -> L06ChannelPrompt {
        let reasons: [(String, String)] = [
            ("广告或营销骚扰", "Ads or marketing spam"),
            ("色情低俗或违法内容", "Pornographic, vulgar, or illegal content"),
            ("诈骗或虚假信息", "Scam or misinformation"),
            ("辱骂或人身攻击", "Abuse or personal attacks"),
            ("其他问题", "Other issue")
        ]
        let choices = reasons.map { reason in
            L06ChannelChoice(reason.0, reason.1) {
                session.toast("举报已提交，我们会尽快处理", "Report submitted. We'll handle it soon")
            }
        }
        return L06ChannelPrompt(.actions, CheinCopy(zh: "选择举报原因", en: "Choose a report reason"), choices: choices)
    }

    private func askRemove(_ id: String) {
        let person = L06People.name(id)
        present(L06ChannelPrompt(
            .dialog,
            CheinCopy(zh: "把 \(person.zh) 移出频道？", en: "Remove \(person.en) from the channel?"),
            danger: true,
            choices: [
                L06ChannelChoice("移出", "Remove", destructive: true) {
                    withAnimation(CheinMotion.pop) { members.removeAll { $0 == id } }
                    session.logRoom(roomID, CheinCopy(zh: "你把 \(person.zh) 移出了频道", en: "You removed \(person.en) from the channel"))
                    session.toast("已移出", "Removed", haptic: .medium)
                }
            ]
        ))
    }

    private func mention(_ id: String) {
        let handle = "@\(L06People.name(id).text(lang)) "
        if session.stack.count > 1 {
            session.context["channel"] = roomID
            session.context["draft"] = handle
            session.back()
        } else {
            session.go("channel-chat", context: ["channel": roomID, "draft": handle])
        }
    }

    private func jump(_ messageID: String) {
        closeSheet()
        later {
            if session.stack.count > 1 {
                session.context["channel"] = roomID
                session.context["jump"] = messageID
                session.back()
            } else {
                session.go("channel-chat", context: ["channel": roomID, "jump": messageID])
            }
        }
    }

    private func invite(_ id: String) {
        closeSheet()
        withAnimation(CheinMotion.pop) {
            if !members.contains(id) { members.append(id) }
        }
        let person = L06People.name(id)
        session.logRoom(roomID, CheinCopy(zh: "你邀请 \(person.zh) 加入了频道", en: "You invited \(person.en) to the channel"))
        session.toast("已邀请 \(person.zh)", "Invited \(person.en)")
    }

    private func saveNotice(clear: Bool) {
        if clear {
            notice = nil
            session.toast("公告已撤下", "Announcement taken down")
        } else {
            let text = draftTrimmed
            guard !text.isEmpty else {
                session.toast("写一条所有成员都会看到的公告", "Write an announcement every member will see", haptic: .warning)
                return
            }
            notice = CheinCopy(zh: text, en: text)
            session.logRoom(roomID, CheinCopy(zh: "你发布了新的置顶公告", en: "You posted a new pinned announcement"))
            session.toast("公告已发布，已通知全体成员", "Announcement posted; all members notified")
        }
        closeSheet()
    }

    private func saveRename() {
        let text = draftTrimmed
        guard text.count >= 2 else {
            session.toast("名称至少 2 个字", "Name must be at least 2 characters", haptic: .warning)
            return
        }
        title = CheinCopy(zh: text, en: text)
        renamed = true
        session.toast("已修改频道名称", "Channel name changed")
        closeSheet()
    }

    private func saveNick() {
        let text = draftTrimmed
        nickname = text.isEmpty ? L06People.name("me") : CheinCopy(zh: text, en: text)
        session.toast("已保存", "Saved")
        closeSheet()
    }

    private func askClear() {
        present(L06ChannelPrompt(
            .dialog,
            CheinCopy(zh: "清空聊天记录？", en: "Clear chat history?"),
            message: CheinCopy(zh: "只会清空你设备上的记录。", en: "This only clears records on your device."),
            danger: true,
            choices: [
                L06ChannelChoice("清空", "Clear", destructive: true) {
                    session.clearedRooms.insert(roomID)
                    session.roomLog[roomID] = []
                    session.toast("已清空聊天记录", "Chat history cleared", haptic: .medium)
                }
            ]
        ))
    }

    private func askLeave() {
        let name = title
        let disband = owner
        present(L06ChannelPrompt(
            .dialog,
            disband
                ? CheinCopy(zh: "解散「\(name.zh)」？", en: "Disband “\(name.en)”?")
                : CheinCopy(zh: "退出「\(name.zh)」？", en: "Leave “\(name.en)”?"),
            message: disband
                ? CheinCopy(zh: "解散后所有成员都会被移出，聊天记录不可恢复。", en: "After disbanding, all members are removed and chat history can't be recovered.")
                : CheinCopy(zh: "退出后将不再接收这个频道的消息。", en: "After leaving, you'll no longer get messages from this channel."),
            danger: true,
            choices: [
                L06ChannelChoice(disband ? "解散" : "退出", disband ? "Disband" : "Leave", destructive: true) {
                    let message = CheinCopy(zh: "已退出「\(name.zh)」", en: "Left “\(name.en)”")
                    if let rootTab { rootTab("channel", nil, message) } else { session.go("channel", outcome: message) }
                }
            ]
        ))
    }
}
