import SwiftUI
import CheinRoute
import CheinDesign
import CheinAssets

enum DiscordMeasure {
    static var cover: CGFloat { CheinSpace.rowHeight + CheinSpace.rowHeight }
    /// Reference `.dce .cov`: the event card cover is 150 pt tall.
    static let eventCover: CGFloat = 150
    static var hero: CGFloat { cover + cover + CheinSpace.rowHeight }
    static var heroBleed: CGFloat { CheinSpace.sectionTop * 10 }
    static var heroUnderlap: CGFloat { CheinSpace.rowHeight + CheinSpace.cardGap + CheinSpace.titleToContent + CheinRadius.xs }
    static var map: CGFloat { CheinSpace.rowHeight + CheinSpace.side * 3 }
    /// `.dc-dmrow .av` 40 pt.
    static var avatar: CGFloat { CheinSpace.side + CheinSpace.side + CheinRadius.xs }
    static var avatarSmall: CGFloat { CheinSpace.side + CheinRadius.s }
    static var tile: CGFloat { CheinSpace.titleToContent + CheinRadius.s }
    static var radio: CGFloat { CheinSpace.titleToContent }
    /// `.dcx-choice .ic` 28 pt tile.
    static let choiceTile: CGFloat = 28
    static var upload: CGFloat { CheinSpace.rowHeight + CheinSpace.side + CheinRadius.m }
    /// `.cell { padding: 12px 18px }` with a 40 pt icon → 64 pt row.
    static let cell: CGFloat = 64
    static let cellSide: CGFloat = 18
    /// `.group { padding: 6px 0 }`
    static let groupInset: CGFloat = 6
    /// `.group-title { margin: 0 20px }`
    static let groupTitleSide: CGFloat = 20
    /// `.dcx-radio { padding: 13px 14px }` → 48 pt row (the full row is the hit target).
    static let radioRow: CGFloat = 48
    static let radioSide: CGFloat = 14
    /// Reference `.field input`: 52 pt filled box; a textarea is 98 pt.
    static let field: CGFloat = 52
    static let textArea: CGFloat = 98
    /// Reference form rhythm: ~28 pt from one field / card to the next label.
    static let formGap: CGFloat = 28
    /// Reference field labels and hints sit 20 pt inside the field edge (36 pt from the screen edge).
    static let labelInset: CGFloat = 20
}

enum DiscordIconPlate {
    case plain
    case glass
    case fill
    case faint
}

enum DiscordBar {
    static var leading: ToolbarItemPlacement {
        #if os(iOS)
        .topBarLeading
        #else
        .navigation
        #endif
    }

    static var trailing: ToolbarItemPlacement {
        #if os(iOS)
        .topBarTrailing
        #else
        .primaryAction
        #endif
    }
}

extension View {
    @ViewBuilder
    func discordLargeTitle(_ large: Bool) -> some View {
        #if os(iOS)
        self.navigationBarTitleDisplayMode(large ? .large : .inline)
        #else
        self
        #endif
    }

    @ViewBuilder
    func discordHideSystemBack() -> some View {
        #if os(iOS)
        self.navigationBarBackButtonHidden(true)
        #else
        self
        #endif
    }

    @ViewBuilder
    func discordSheetDetents(full: Bool) -> some View {
        cheinPresentation(full ? .tall : .medium)
    }

    /// Reference `.field input`: 52 pt filled box, 20 pt continuous corners; `.r3e-sec.err` keeps the fill and adds
    /// a 1 pt red ring (`inset 0 0 0 1px` red 55%).
    func discordInput(error: Bool = false) -> some View {
        font(.chein(.body))
            .foregroundStyle(CheinColor.textPrimary)
            .frame(maxWidth: .infinity, minHeight: DiscordMeasure.field, alignment: .leading)
            .padding(.horizontal, CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .overlay { DiscordFieldErrorRing(error: error) }
    }

    /// Reference `.dcx-prefix`: the #/🔊 prefix sits inside the same 52 pt field box.
    func discordPrefixInput(error: Bool = false) -> some View {
        frame(maxWidth: .infinity, minHeight: DiscordMeasure.field, alignment: .leading)
            .padding(.horizontal, CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .overlay { DiscordFieldErrorRing(error: error) }
            .animation(CheinMotion.press, value: error)
    }

    /// Reference `.field textarea` / padded input: the label sits above the box (`DiscordField`), the value
    /// starts 15 pt from the top so a one-line box is 52 pt and a textarea keeps its own min height.
    func discordInsetInput(error: Bool = false) -> some View {
        font(.chein(.body))
            .foregroundStyle(CheinColor.textPrimary)
            .padding(.vertical, 15)
            .padding(.horizontal, CheinSpace.side)
            .frame(maxWidth: .infinity, minHeight: DiscordMeasure.field, alignment: .topLeading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .overlay { DiscordFieldErrorRing(error: error) }
            .animation(CheinMotion.press, value: error)
    }
}

extension View {
    /// Reference `.dcx-time` chip: a raised rounded chip holding a short centred value (date, time).
    func discordChip() -> some View {
        self
            .font(.chein(.body))
            .foregroundStyle(CheinColor.textPrimary)
            .multilineTextAlignment(.center)
            .textFieldStyle(.plain)
            .padding(.horizontal, CheinRadius.xs)
            .frame(minHeight: CheinHit.minimum - 8)
            .background(CheinColor.raised, in: CheinRadius.continuous(CheinRadius.xs))
    }
}

struct DiscordText: View {
    let copy: CheinCopy
    var style: CheinTextStyle = .body
    var weight: Font.Weight?
    var color: Color = CheinColor.textPrimary
    var alignment: TextAlignment = .leading
    var lines: Int? = nil

    @Environment(\.cheinLang) private var lang

    var body: some View {
        Text(copy.text(lang))
            .font(.chein(style, weight: weight))
            .foregroundStyle(color)
            .multilineTextAlignment(alignment)
            .lineLimit(lines)
            .fixedSize(horizontal: false, vertical: true)
    }
}

struct DiscordChrome: ViewModifier {
    let title: String
    let large: Bool
    let showsBack: Bool
    let settings: Bool
    let heroBack: Bool

    @Environment(\.dismiss) private var dismiss
    @State private var backX: CGFloat = 0
    @State private var trackingBack = false
    @State private var pageWidth: CGFloat = 1000
    @State private var backTick = 0
    @State private var backFinished = false

    func body(content: Content) -> some View {
        content
            .offset(x: showsBack ? backX : 0)
            .background {
                GeometryReader { proxy in
                    Color.clear.preference(key: DiscordWidthKey.self, value: proxy.size.width)
                }
            }
            .onPreferenceChange(DiscordWidthKey.self) { width in
                if width > 1 { pageWidth = width }
            }
            .simultaneousGesture(backSwipe)
            .cheinHaptic(backFinished ? .light : .selection, trigger: backTick)
            .navigationTitle(title)
            .discordLargeTitle(large)
            .discordHideSystemBack()
            .toolbar {
                if canGoBack && !heroBack {
                    ToolbarItem(placement: DiscordBar.leading) {
                        CheinBackButton(action: goBack)
                    }
                }
                if canGoBack && heroBack {
                    ToolbarItem(placement: DiscordBar.leading) {
                        CheinBackButton(action: goBack)
                            .background(.ultraThinMaterial, in: Circle())
                            .modifier(DiscordGlassPlate(enabled: true))
                    }
                }
            }
            .background {
                if settings || heroBack {
                    (settings ? CheinColor.settingsGround : CheinColor.ground).ignoresSafeArea()
                } else {
                    CheinAmbientGround()
                }
            }
    }

    private var canGoBack: Bool { showsBack || CheinRoute.hasExit }

    private func goBack() {
        if showsBack { dismiss() } else { CheinRoute.exitRoute() }
    }

    private var backSwipe: some Gesture {
        DragGesture(minimumDistance: CheinRadius.xs, coordinateSpace: .local)
            .onChanged { value in
                guard showsBack else { return }
                if !trackingBack {
                    let dx = value.translation.width
                    let dy = value.translation.height
                    guard value.startLocation.x < CheinSpace.titleToContent, dx > CheinRadius.xs, abs(dx) > abs(dy) else { return }
                    trackingBack = true
                }
                let dx = value.translation.width
                backX = dx < 0 ? dx / 3 : max(0, dx)
            }
            .onEnded { value in
                guard trackingBack else { return }
                trackingBack = false
                let projected = value.predictedEndTranslation.width
                if projected > pageWidth * 0.5 {
                    backFinished = true
                    backTick += 1
                    withAnimation(CheinMotion.swipeBackFinish) { backX = pageWidth }
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 320_000_000)
                        var transaction = Transaction()
                        transaction.disablesAnimations = true
                        withTransaction(transaction) { dismiss() }
                    }
                } else {
                    backFinished = false
                    backTick += 1
                    withAnimation(CheinMotion.swipeBackCancel) { backX = 0 }
                }
            }
    }
}

private struct DiscordWidthKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

extension View {
    func discordChrome(title: String, large: Bool = true, showsBack: Bool, settings: Bool = false, heroBack: Bool = false) -> some View {
        modifier(DiscordChrome(title: title, large: large, showsBack: showsBack, settings: settings, heroBack: heroBack))
    }

    @ViewBuilder
    func discordNavVisible(_ visible: Bool) -> some View {
        #if os(iOS)
        self.toolbarBackground(visible ? .automatic : .hidden, for: .navigationBar)
        #else
        self
        #endif
    }

    @ViewBuilder
    func discordDeleteSwipe(title: String, action: @escaping () -> Void) -> some View {
        #if os(iOS)
        self.swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button(action: action) {
                Text(title)
            }
            .tint(CheinColor.swipeDelete)
        }
        #else
        self
        #endif
    }
}

struct DiscordPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.72 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

struct DiscordGlassPlate: ViewModifier {
    var enabled: Bool
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(!enabled || shown ? 1 : 0.9)
            .opacity(!enabled || shown ? 1 : 0)
            .onAppear {
                guard enabled else { return }
                withAnimation(CheinMotion.glass) { shown = true }
            }
    }
}

struct DiscordIconButton: View {
    let systemName: String
    let label: CheinCopy
    var haptic: CheinHaptic = .selection
    var plate: DiscordIconPlate = .plain
    let action: () -> Void

    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Image(systemName: systemName)
                .font(.chein(.body, weight: .semibold))
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .contentShape(Rectangle())
                .background { plateMark }
        }
        .buttonStyle(DiscordPress())
        .modifier(DiscordGlassPlate(enabled: plate == .glass))
        .foregroundStyle(CheinColor.textPrimary)
        .accessibilityLabel(label.text(lang))
        .cheinHaptic(haptic, trigger: taps)
    }

    @ViewBuilder
    private var plateMark: some View {
        switch plate {
        case .plain:
            EmptyView()
        case .glass:
            Circle()
                .fill(.ultraThinMaterial)
                .overlay(Circle().strokeBorder(CheinColor.textPrimary.opacity(0.16)))
        case .fill:
            Circle().fill(CheinColor.secondaryFill)
        case .faint:
            Circle().fill(CheinColor.textPrimary.opacity(0.1))
        }
    }
}

struct DiscordSectionTitle: View {
    let copy: CheinCopy
    /// Reference small label (选择模板 / 慢速模式 / 名称与颜色): 13 pt medium, 36 pt from the screen edge.
    /// Otherwise the reference `.group-title` (或者 / 权限 / 频道权限): 15 pt semibold, 32 pt from the edge.
    var small = false

    var body: some View {
        DiscordText(
            copy: copy,
            style: small ? .footnote : .subhead,
            weight: small ? .medium : .semibold,
            color: CheinColor.textSecondary
        )
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.leading, CheinSpace.side + (small ? DiscordMeasure.labelInset : CheinSpace.side))
        .padding(.trailing, CheinSpace.side)
        .padding(.top, small ? DiscordMeasure.formGap : CheinSpace.sectionTop)
        .accessibilityAddTraits(.isHeader)
    }
}

struct DiscordSubtitle: View {
    let copy: CheinCopy
    var alignment: TextAlignment = .leading

    var body: some View {
        DiscordText(copy: copy, style: .subhead, color: CheinColor.textSecondary, alignment: alignment)
            .frame(maxWidth: .infinity, alignment: alignment == .center ? .center : .leading)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.s)
    }
}

struct DiscordFoot: View {
    let copy: CheinCopy

    var body: some View {
        DiscordText(copy: copy, style: .footnote, color: CheinColor.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.s)
    }
}

struct DiscordGroup<Content: View>: View {
    /// Space above the card: 16 pt in lists, `DiscordMeasure.formGap` between form blocks.
    var top: CGFloat = CheinSpace.cardGap
    @ViewBuilder var content: () -> Content

    var body: some View {
        // `.group { padding: 6px 0 }` on the raised surface.
        VStack(spacing: 0) { content() }
            .padding(.vertical, DiscordMeasure.groupInset)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, top)
    }
}

struct DiscordRow: View {
    let title: CheinCopy
    var subtitle: CheinCopy?
    var value: String?
    var symbol: String?
    var destructive: Bool = false
    var chevron: Bool = false
    var toggle: Binding<Bool>?
    var action: (() -> Void)?

    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        Group {
            if let toggle {
                labeled.frame(maxWidth: .infinity, minHeight: DiscordMeasure.cell, alignment: .leading)
                    .padding(.horizontal, DiscordMeasure.cellSide)
                    .overlay(alignment: .trailing) {
                        Toggle("", isOn: toggle)
                            .labelsHidden()
                            .toggleStyle(CheinToggleStyle())
                            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                            .padding(.trailing, DiscordMeasure.cellSide)
                    }
                    .onChange(of: toggle.wrappedValue) { _ in taps += 1 }
                    .cheinHaptic(.selection, trigger: taps)
            } else if let action {
                Button {
                    taps += 1
                    action()
                } label: {
                    labeled
                        .frame(maxWidth: .infinity, minHeight: DiscordMeasure.cell, alignment: .leading)
                        .padding(.horizontal, DiscordMeasure.cellSide)
                        .contentShape(Rectangle())
                }
                .buttonStyle(DiscordPress())
                .cheinHaptic(.selection, trigger: taps)
            } else {
                labeled
                    .frame(maxWidth: .infinity, minHeight: DiscordMeasure.cell, alignment: .leading)
                    .padding(.horizontal, DiscordMeasure.cellSide)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var labeled: some View {
        HStack(spacing: CheinRadius.s) {
            if let symbol {
                Image(systemName: symbol)
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(destructive ? CheinColor.destructive : CheinColor.textSecondary)
                    .frame(width: CheinSpace.side + CheinSpace.titleToContent, height: CheinSpace.side + CheinSpace.titleToContent)
                    .background(CheinColor.secondaryFill, in: Circle())
            }
            VStack(alignment: .leading, spacing: 2) {
                // Reference `.cell b`: 17 pt semibold; `.cell .tx span`: 15 pt secondary.
                DiscordText(
                    copy: title,
                    style: .body,
                    weight: .semibold,
                    color: destructive ? CheinColor.destructive : CheinColor.textPrimary
                )
                if let subtitle {
                    DiscordText(copy: subtitle, style: .subhead, color: CheinColor.textSecondary)
                }
            }
            Spacer(minLength: CheinRadius.s)
            if let value {
                Text(value)
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if chevron {
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            if toggle != nil {
                Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
            }
        }
    }
}

struct DiscordHairline: View {
    var body: some View {
        Divider()
            .overlay(CheinColor.textTertiary)
            .padding(.leading, CheinSpace.side)
            .accessibilityHidden(true)
    }
}

struct DiscordWideButton: View {
    let title: CheinCopy
    var symbol: String?
    var symbolTrailing = false
    var kind: CheinButton.Kind = .primary
    var hairline = false
    var ink: Color? = nil
    var haptic: CheinHaptic = .medium
    let action: () -> Void

    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            HStack(spacing: CheinRadius.s) {
                if let symbol, !symbolTrailing {
                    Image(systemName: symbol)
                        .font(.chein(.body, weight: .semibold))
                }
                Text(title.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                if let symbol, symbolTrailing {
                    Image(systemName: symbol)
                        .font(.chein(.body, weight: .semibold))
                }
            }
            .foregroundStyle(ink ?? (kind == .primary ? CheinColor.primaryText : CheinColor.textPrimary))
            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
            .padding(.horizontal, CheinSpace.side)
            .background(wideFill, in: Capsule())
            .overlay {
                if hairline && kind != .primary {
                    Capsule().strokeBorder(CheinColor.textPrimary.opacity(0.14))
                }
            }
        }
        .buttonStyle(DiscordPress())
        .cheinHaptic(haptic, trigger: taps)
    }

    private var wideFill: Color {
        if kind == .primary { return CheinColor.primaryFill }
        if hairline { return CheinColor.textPrimary.opacity(0.08) }
        return CheinColor.secondaryFill
    }
}

struct DiscordDangerButton: View {
    let title: CheinCopy
    let action: () -> Void

    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Text(title.text(lang))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.destructive)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                .padding(.horizontal, CheinSpace.side)
                .background(CheinColor.destructive.opacity(0.16), in: Capsule())
        }
        .buttonStyle(DiscordPress())
        .cheinHaptic(.warning, trigger: taps)
    }
}

struct DiscordPrimaryBar: View {
    let title: CheinCopy
    let isComplete: Bool
    let missing: CheinCopy
    var saving: Bool = false
    /// Reference pages that validate on tap (创建活动) keep the white button while the form is incomplete.
    var dimsIncomplete = true
    var onIncomplete: () -> Void = {}
    let action: () -> Void

    @Environment(\.cheinLang) private var lang
    @State private var note: CheinCopy?
    @State private var taps = 0

    var body: some View {
        VStack(spacing: CheinRadius.s) {
            Button {
                guard !saving else { return }
                taps += 1
                if isComplete {
                    note = nil
                    action()
                } else {
                    note = missing
                    onIncomplete()
                }
            } label: {
                Group {
                    if saving {
                        ProgressView()
                            .tint(CheinColor.primaryText)
                    } else {
                        Text(title.text(lang))
                            .font(.chein(.body, weight: .semibold))
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .foregroundStyle(CheinColor.primaryText)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                .padding(.horizontal, CheinSpace.side)
                .background(CheinColor.primaryFill, in: Capsule())
            }
            .buttonStyle(DiscordPress())
            .disabled(saving)
            // Incomplete form (创建频道 `.btn.primary[disabled]`): the finished button fades once as one picture, at the
            // kit's `CheinButton.disabledOpacity`, so the word stays black on the faded white.
            .compositingGroup()
            .opacity(saving || isComplete || !dimsIncomplete ? 1 : CheinButton.disabledOpacity)
            .grayscale(saving || isComplete || !dimsIncomplete ? 0 : 1)
            .cheinHaptic(isComplete ? .medium : .warning, trigger: taps)

            if let note, !saving {
                DiscordText(copy: note, style: .footnote, color: CheinColor.textSecondary, alignment: .center)
                    .frame(maxWidth: .infinity)
            }
        }
    }
}

struct DiscordPill: View {
    let title: CheinCopy
    var symbol: String?
    var kind: CheinButton.Kind = .secondary
    var emphasis: Bool = false
    var subdued: Bool = false
    var haptic: CheinHaptic = .medium
    let action: () -> Void

    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    private var ink: Color {
        if emphasis { return CheinColor.textPrimary }
        return kind == .primary ? CheinColor.primaryText : CheinColor.textPrimary
    }

    private var fill: Color {
        if emphasis { return CheinColor.accent }
        if subdued { return CheinColor.textPrimary.opacity(0.1) }
        return kind == .primary ? CheinColor.primaryFill : CheinColor.secondaryFill
    }

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            HStack(spacing: CheinRadius.xs) {
                if let symbol {
                    Image(systemName: symbol)
                        .font(.chein(.footnote, weight: .semibold))
                }
                Text(title.text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .fixedSize(horizontal: true, vertical: true)
            }
            .foregroundStyle(ink)
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinHit.minimum)
            .background(fill, in: Capsule())
        }
        .buttonStyle(DiscordPress())
        .cheinHaptic(haptic, trigger: taps)
    }
}

/// Prototype `ui.empty / ui.error` state box (proto.js + c7-kit-1219e.js): no card, a 64 pt gradient icon tile with
/// two ring halos, a 20 pt bold title, an optional 15 pt detail and at most one auto-width cream capsule action.
enum DiscordStateBox {
    static let tile: CGFloat = 64
    static let tileRadius: CGFloat = 20
    static let innerRing: CGFloat = 104
    static let outerRing: CGFloat = 148
    static let tileGap: CGFloat = 10
    static let titleGap: CGFloat = 8
    static let actionGap: CGFloat = 14
    static let margin: CGFloat = 28
    static let insetV: CGFloat = 28
    static let insetH: CGFloat = 20
    static let detailWidth: CGFloat = 28 * 15
    static let actionHeight: CGFloat = 44
    static let actionSide: CGFloat = 22
    static let shadowRadius: CGFloat = 12
    static let shadowY: CGFloat = 8
}

struct DiscordEmpty: View {
    let symbol: String
    let title: CheinCopy
    var detail: CheinCopy?
    var actionTitle: CheinCopy?
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: 0) {
            DiscordStateTile(symbol: symbol)
                .padding(.bottom, DiscordStateBox.tileGap)
            DiscordText(copy: title, style: .title3, weight: .bold, alignment: .center)
            if let detail {
                DiscordText(copy: detail, style: .subhead, color: CheinColor.textSecondary, alignment: .center)
                    .frame(maxWidth: DiscordStateBox.detailWidth)
                    .padding(.top, DiscordStateBox.titleGap)
            }
            if let actionTitle, let action {
                DiscordStateAction(title: actionTitle, action: action)
                    .padding(.top, DiscordStateBox.actionGap)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, DiscordStateBox.insetV)
        .padding(.horizontal, DiscordStateBox.insetH)
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, DiscordStateBox.margin)
        .accessibilityElement(children: .contain)
    }
}

struct DiscordStateTile: View {
    let symbol: String

    var body: some View {
        Image(systemName: symbol)
            .font(.chein(.title3, weight: .medium))
            .foregroundStyle(CheinColor.textPrimary)
            .frame(width: DiscordStateBox.tile, height: DiscordStateBox.tile)
            .background {
                CheinRadius.continuous(DiscordStateBox.tileRadius)
                    .fill(
                        LinearGradient(
                            colors: [DiscordStatePalette.tileTop, DiscordStatePalette.tileBottom],
                            startPoint: UnitPoint(x: 0.33, y: 0),
                            endPoint: UnitPoint(x: 0.67, y: 1)
                        )
                    )
                    .shadow(color: DiscordStatePalette.tileShadow, radius: DiscordStateBox.shadowRadius, y: DiscordStateBox.shadowY)
            }
            .overlay {
                CheinRadius.continuous(DiscordStateBox.tileRadius)
                    .strokeBorder(DiscordStatePalette.tileStroke, lineWidth: 0.5)
            }
            .background {
                Circle()
                    .stroke(DiscordStatePalette.innerRing, lineWidth: 1)
                    .frame(width: DiscordStateBox.innerRing, height: DiscordStateBox.innerRing)
                Circle()
                    .stroke(DiscordStatePalette.outerRing, lineWidth: 1)
                    .frame(width: DiscordStateBox.outerRing, height: DiscordStateBox.outerRing)
            }
            .accessibilityHidden(true)
    }
}

/// The state box's single action: cream capsule, dark label, 44 pt tall, 22 pt sides, sized to its label.
struct DiscordStateAction: View {
    let title: CheinCopy
    let action: () -> Void

    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Text(title.text(lang))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.primaryText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, DiscordStateBox.actionSide)
                .frame(minHeight: DiscordStateBox.actionHeight)
                .background(CheinColor.primaryFill, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(DiscordPress())
        .cheinHaptic(.medium, trigger: taps)
    }
}

/// Prototype `ui.skeleton(kind)`: flat blocks in the surface fill (no shimmer).
struct DiscordSkeleton: View {
    enum Kind { case cards, list }

    var kind: Kind = .cards

    @Environment(\.cheinLang) private var lang

    var body: some View {
        Group {
            switch kind {
            case .cards:
                VStack(spacing: DiscordSkeletonMeasure.gap) {
                    ForEach(0..<3, id: \.self) { _ in
                        DiscordSkeletonBlock(radius: CheinRadius.s)
                            .frame(height: DiscordSkeletonMeasure.card)
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.side)
            case .list:
                VStack(spacing: DiscordSkeletonMeasure.gap) {
                    ForEach(0..<5, id: \.self) { _ in
                        HStack(spacing: DiscordSkeletonMeasure.gap) {
                            DiscordSkeletonBlock(radius: CheinRadius.s)
                                .frame(width: DiscordSkeletonMeasure.thumbWidth, height: DiscordSkeletonMeasure.thumbHeight)
                            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                                DiscordFractionWidth(fraction: 0.8) {
                                    DiscordSkeletonBlock(radius: CheinRadius.xs)
                                        .frame(height: DiscordSkeletonMeasure.line)
                                }
                                DiscordFractionWidth(fraction: 0.55) {
                                    DiscordSkeletonBlock(radius: CheinRadius.xs)
                                        .frame(height: DiscordSkeletonMeasure.lineShort)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, DiscordSkeletonMeasure.listTop)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(CheinCopy(zh: "加载中", en: "Loading").text(lang))
    }
}

enum DiscordSkeletonMeasure {
    static let gap: CGFloat = 12
    static let card: CGFloat = 180
    static let thumbWidth: CGFloat = 112
    static let thumbHeight: CGFloat = 70
    static let line: CGFloat = 16
    static let lineShort: CGFloat = 12
    static let listTop: CGFloat = 10
}

struct DiscordSkeletonBlock: View {
    var radius: CGFloat = CheinRadius.s

    var body: some View {
        CheinRadius.continuous(radius)
            .fill(CheinColor.surface)
    }
}

/// Proposes `fraction` of the offered width to its single child and keeps the full width itself.
struct DiscordFractionWidth: Layout {
    let fraction: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 0
        let child = subviews.first?.sizeThatFits(ProposedViewSize(width: width * fraction, height: proposal.height))
        return CGSize(width: width, height: child?.height ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(
            at: bounds.origin,
            anchor: .topLeading,
            proposal: ProposedViewSize(width: bounds.width * fraction, height: bounds.height)
        )
    }
}

/// Reference `.field`: a 13 pt label above the box and the helper / counter row below it, both 20 pt inside
/// the field edge; ~28 pt from the previous block.
/// `.r3e-sec.err .r3e`: an inset 1 pt ring in red at 55%.
struct DiscordFieldErrorRing: View {
    let error: Bool

    var body: some View {
        CheinRadius.continuous(CheinRadius.card)
            .strokeBorder(CheinColor.destructive.opacity(error ? 0.55 : 0), lineWidth: 1)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

struct DiscordField<Content: View>: View {
    let label: CheinCopy
    var hint: CheinCopy?
    var error: CheinCopy?
    var counter: String?
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            DiscordText(copy: label, style: .footnote, weight: .medium, color: CheinColor.textSecondary)
                .padding(.horizontal, DiscordMeasure.labelInset)
                .accessibilityAddTraits(.isHeader)
            content()
            if error != nil || hint != nil || counter != nil {
                HStack(alignment: .firstTextBaseline, spacing: CheinRadius.s) {
                    if let error {
                        // `.r3e-sec.err .r3e-msg`: the helper line turns red; no leading glyph.
                        DiscordText(copy: error, style: .footnote, color: CheinColor.destructive)
                    } else if let hint {
                        DiscordText(copy: hint, style: .footnote, color: CheinColor.textTertiary)
                    }
                    Spacer(minLength: CheinRadius.s)
                    if let counter {
                        Text(counter)
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textTertiary)
                    }
                }
                .padding(.horizontal, DiscordMeasure.labelInset)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, DiscordMeasure.formGap)
    }
}

/// Prototype `ui.seg(…, 'segmented')` (`.seg.cyt-segmented`, proto/pages/channel/00-r3-kit-1219f.js): equal-width
/// segments on a 9 pt rounded system-fill track with a 2 pt inset; the raised 7 pt thumb slides under the selected
/// title; 14 pt titles in primary ink, medium, selected semibold. Behaves as the system segmented control.
struct DiscordSegments: View {
    let titles: [CheinCopy]
    @Binding var selection: Int

    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinPalette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var thumb
    @ScaledMetric(relativeTo: .subheadline) private var height: CGFloat = 32

    var body: some View {
        HStack(spacing: 0) {
            ForEach(titles.indices, id: \.self) { index in
                let on = selection == index
                Button {
                    guard !on else { return }
                    withAnimation(reduceMotion ? .easeOut(duration: 0.15) : CheinMotion.push) { selection = index }
                } label: {
                    Text(titles[index].text(lang))
                        .font(.chein(.subhead, weight: on ? .semibold : .medium))
                        .foregroundStyle(CheinColor.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .padding(.horizontal, CheinRadius.xs / 2)
                        .frame(maxWidth: .infinity, minHeight: height)
                        .background {
                            if on {
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .fill(palette.raised)
                                    .shadow(color: .black.opacity(0.12), radius: 4, y: 3)
                                    .matchedGeometryEffect(id: "thumb", in: thumb)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? [.isSelected, .isButton] : .isButton)
            }
        }
        .padding(2)
        .background(palette.systemFill, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .contain)
        .cheinHaptic(.selection, trigger: selection)
    }
}

/// Prototype pane switch: rows of the newly shown pane rise in, 40 ms apart.
struct DiscordRise: ViewModifier {
    let index: Int
    let token: Int
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown ? 0 : CheinRadius.m)
            .onAppear { rise() }
            .onChange(of: token) { _ in
                shown = false
                rise()
            }
    }

    private func rise() {
        let step = Double(min(index, 9)) * 0.04
        DispatchQueue.main.async {
            withAnimation(CheinMotion.push.delay(step)) { shown = true }
        }
    }
}

extension View {
    func discordRise(_ index: Int, token: Int = 0) -> some View {
        modifier(DiscordRise(index: index, token: token))
    }
}

struct DiscordSearchField: View {
    let prompt: CheinCopy
    @Binding var text: String

    @Environment(\.cheinLang) private var lang

    var body: some View {
        // Reference `.searchf`: 48 pt pill, 15 pt magnifier, prompt in the placeholder ink.
        HStack(spacing: CheinRadius.xs) {
            Image(systemName: "magnifyingglass")
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(CheinColor.textTertiary)
            TextField(prompt.text(lang), text: $text, prompt: Text(prompt.text(lang)).foregroundStyle(CheinColor.placeholder))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .textFieldStyle(.plain)
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinHit.minimum + 4)
        .background(CheinColor.surface, in: Capsule())
        .padding(.horizontal, CheinSpace.side)
        .accessibilityLabel(prompt.text(lang))
    }
}

/// One option of a single-choice list (`.dcx-choice` in the reference): a small icon tile, title + one-line detail,
/// and a trailing accent checkmark on the selected row. Rows sit together in one `DiscordChoiceGroup` card,
/// separated by hairlines that start at the text.
struct DiscordChoice: View {
    let title: CheinCopy
    let detail: CheinCopy
    let symbol: String
    let selected: Bool
    var separator: Bool = false
    let action: () -> Void

    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            HStack(spacing: CheinRadius.s) {
                Image(systemName: symbol)
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: DiscordMeasure.choiceTile, height: DiscordMeasure.choiceTile)
                    .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.xs - 2))
                // Reference: the hairline starts at the text and runs to the card's trailing edge.
                HStack(spacing: CheinRadius.s) {
                    VStack(alignment: .leading, spacing: 2) {
                        DiscordText(copy: title, style: .body, weight: .semibold)
                        DiscordText(copy: detail, style: .footnote, color: CheinColor.textSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, CheinRadius.s)
                    DiscordCheck(on: selected)
                }
                .padding(.trailing, CheinSpace.side)
                .overlay(alignment: .top) {
                    if separator {
                        Rectangle().fill(CheinColor.separator).frame(height: 0.5).accessibilityHidden(true)
                    }
                }
            }
            .padding(.leading, CheinSpace.side)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(DiscordPress())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? [.isSelected, .isButton] : .isButton)
        .cheinHaptic(.selection, trigger: taps)
    }
}

/// The card that holds a single-choice list (`DiscordChoice` / `DiscordRadioRow` rows).
struct DiscordChoiceGroup<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0) { content() }
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .clipShape(CheinRadius.continuous(CheinRadius.card))
            .padding(.horizontal, CheinSpace.side)
    }
}

/// Selected mark for single-choice rows: the accent checkmark (iOS list selection), nothing when unselected.
struct DiscordCheck: View {
    let on: Bool

    var body: some View {
        ZStack {
            if on {
                Image(systemName: "checkmark")
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.accent)
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .frame(width: DiscordMeasure.radio, height: DiscordMeasure.radio)
        .animation(CheinMotion.pop, value: on)
        .accessibilityHidden(true)
    }
}

struct DiscordRadioRow: View {
    let title: CheinCopy
    let selected: Bool
    var separator: Bool = false
    let action: () -> Void

    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            HStack(spacing: CheinRadius.s) {
                DiscordText(copy: title, style: .body)
                Spacer(minLength: CheinRadius.s)
                DiscordCheck(on: selected)
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(maxWidth: .infinity, minHeight: DiscordMeasure.radioRow + CheinRadius.xs, alignment: .leading)
            .overlay(alignment: .top) {
                if separator {
                    Rectangle().fill(CheinColor.separator).frame(height: 0.5)
                        .padding(.leading, CheinSpace.side)
                        .accessibilityHidden(true)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(DiscordPress())
        .accessibilityAddTraits(selected ? .isSelected : [])
        .cheinHaptic(.selection, trigger: taps)
    }
}

struct DiscordAvatar: View {
    let letter: String
    let tint: Int
    var size: CGFloat = DiscordMeasure.avatarSmall
    /// A prototype picture (`assets/…`). People without one keep the lettered colour disc, as `CH.avatarHtml` does.
    var picture: String? = nil

    var body: some View {
        if let picture {
            CheinPicture(picture)
                .frame(width: size, height: size)
                .clipShape(Circle())
        } else {
            Text(letter)
                .font(.chein(size >= DiscordMeasure.avatar ? .subhead : .footnote, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: size, height: size)
                .background(DiscordPalette.avatar(letter: letter, index: tint), in: Circle())
        }
    }
}

/// The prototype's `FACES` strip: three memoji and the player's own photo, used on event cards and the event page.
enum DiscordFaces {
    static let all: [String] = ["member/memoji-1.webp", "member/memoji-2.webp", "member/memoji-3.webp", "avatar.jpg"]
}

struct DiscordStatusChip: View {
    let title: CheinCopy
    var live: Bool

    var body: some View {
        DiscordText(
            copy: title,
            style: .footnote,
            weight: .bold,
            color: live ? CheinColor.primaryText : CheinColor.textPrimary
        )
        .padding(.horizontal, CheinRadius.s)
        .padding(.vertical, CheinRadius.xs)
        .background(live ? CheinColor.accent : CheinColor.secondaryFill, in: Capsule())
    }
}

struct DiscordToastBar: View {
    @EnvironmentObject private var session: DiscordSession

    var body: some View {
        if let toast = session.toast {
            DiscordText(copy: toast, style: .subhead, weight: .semibold, alignment: .center)
                .frame(maxWidth: .infinity)
                .padding(CheinSpace.side)
                .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.card))
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinRadius.s)
                .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }
}

struct DiscordUndoBar: View {
    @EnvironmentObject private var session: DiscordSession
    @State private var taps = 0

    var body: some View {
        if let undo = session.undo {
            HStack(spacing: CheinRadius.s) {
                DiscordText(copy: undo.message, style: .subhead, weight: .semibold)
                Spacer(minLength: CheinRadius.s)
                Button {
                    taps += 1
                    session.undoDelete()
                } label: {
                    DiscordText(copy: CheinCopy(zh: "撤销", en: "Undo"), style: .subhead, weight: .bold, color: CheinColor.primaryText)
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                        .padding(.horizontal, CheinRadius.s)
                        .background(CheinColor.primaryFill, in: Capsule())
                }
                .buttonStyle(DiscordPress())
                .cheinHaptic(.light, trigger: taps)
            }
            .padding(.leading, CheinSpace.side)
            .padding(.trailing, CheinRadius.s)
            .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.card))
            .padding(.horizontal, CheinSpace.side)
        }
    }
}

struct DiscordDialogCard: View {
    @EnvironmentObject private var session: DiscordSession
    @Environment(\.cheinLang) private var lang

    var body: some View {
        if let dialog = session.dialog {
            CheinAlertHost(
                dialog.title.text(lang),
                message: dialog.message?.text(lang),
                actions: [
                    CheinPopupAction(dialog.confirm.text(lang), role: dialog.destructive ? .destructive : .standard) {
                        session.confirmDialog()
                    }
                ],
                cancel: CheinCopy(zh: "取消", en: "Cancel").text(lang),
                onClose: { session.dialog = nil }
            )
            .id(dialog.id)
        }
    }
}

struct DiscordShareSheet: View {
    @EnvironmentObject private var session: DiscordSession
    @Environment(\.dismiss) private var dismiss
    @Environment(\.cheinLang) private var lang

    private let items: [(String, CheinCopy, CheinCopy)] = [
        ("bubble.left", CheinCopy(zh: "微信好友", en: "WeChat friends"), CheinCopy(zh: "已发送给微信好友", en: "Sent to WeChat friend")),
        ("sparkles", CheinCopy(zh: "朋友圈", en: "Moments"), CheinCopy(zh: "已分享到朋友圈", en: "Shared to Moments")),
        ("link", CheinCopy(zh: "复制链接", en: "Copy link"), CheinCopy(zh: "已复制链接", en: "Link copied")),
        ("camera", CheinCopy(zh: "生成海报", en: "Create poster"), CheinCopy(zh: "海报已生成，长按可保存", en: "Poster ready. Touch and hold to save.")),
        ("arrow.down", CheinCopy(zh: "保存图片", en: "Save image"), CheinCopy(zh: "已保存到相册", en: "Saved to Photos"))
    ]

    var body: some View {
        DiscordSheetFrame(title: CheinCopy(zh: "分享", en: "Share"), full: false) {
            if !CheinData.samplesAllowed {
                // Release and live sessions: the system share sheet and a real copy; the toast-only targets stay in previews.
                let name = CheinCopy(zh: "城瘾", en: "Chein").text(lang)
                CheinShareTargets(title: name, text: name, link: CheinShareLink.link()) {
                    session.show(CheinShareTargets.copied)
                    dismiss()
                }
                .padding(CheinSpace.side)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: CheinSpace.side) {
                        ForEach(items.indices, id: \.self) { index in
                            let item = items[index]
                            VStack(spacing: CheinRadius.s) {
                                DiscordIconButton(systemName: item.0, label: item.1, plate: .glass) {
                                    session.show(item.2)
                                    dismiss()
                                }
                                DiscordText(copy: item.1, style: .caption, color: CheinColor.textSecondary, alignment: .center)
                                    .frame(width: CheinSpace.rowHeight)
                            }
                        }
                    }
                    .padding(CheinSpace.side)
                }
            }
        }
    }
}

struct DiscordSheetFrame<Content: View>: View {
    let title: CheinCopy
    var full: Bool
    @ViewBuilder var content: () -> Content

    @Environment(\.cheinLang) private var lang

    var body: some View {
        CheinTallSheet(title: title.text(lang)) { content() }
            .background(CheinColor.ground.ignoresSafeArea())
            .discordSheetDetents(full: full)
            .overlay(alignment: .bottom) { DiscordToastBar() }
            .preferredColorScheme(.dark)
    }
}

struct DiscordFormCheck: View {
    let isComplete: Bool
    let missing: CheinCopy
    let action: () -> Void

    @Environment(\.cheinLang) private var lang

    var body: some View {
        CheinFormConfirm(isComplete: isComplete, missing: missing.text(lang), action: action)
    }
}
