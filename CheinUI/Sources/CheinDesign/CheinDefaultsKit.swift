import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

// U10b (12-20) — UI-STANDARD-1220 §2.1 "Native is not default". Skins for the system controls that otherwise show
// default iOS styling (system blue, grey grouped lists, rounded-rect fields, bordered buttons, green/blue switches).
// Every piece is a system control underneath (TextField, Toggle, ButtonStyle, List), so focus, keyboard, autofill,
// press states, swipe actions, selection and accessibility stay native. Checked by
// Tests/ContractChecks/check_default_styling.py (ratchet: counts only go down).

// MARK: - Role tokens that resolve by appearance

extension CheinPalette {
    /// The palette for a view: the merchant set when the page says so (`.cheinMerchantSide()`), otherwise by the
    /// appearance the role fixed (player dark, merchant light). Lets App-target screens that never set
    /// `\.cheinPalette` still pick the right side.
    public static func resolved(_ environment: CheinPalette, scheme: ColorScheme) -> CheinPalette {
        environment.side == .merchant || scheme == .light ? .merchant : .player
    }

    /// One colour per role that resolves at draw time: the player value in dark appearance, the merchant value in
    /// light. Same values as the `AccentColor` asset; used for the app-wide `.tint` and wherever code used
    /// `Color.accentColor` / `Color.blue`.
    public static func roleColor(_ role: KeyPath<CheinPalette, Color>) -> Color {
        let dark = player[keyPath: role]
        let light = merchant[keyPath: role]
        #if canImport(UIKit)
        return Color(uiColor: UIColor { $0.userInterfaceStyle == .light ? UIColor(light) : UIColor(dark) })
        #else
        return dark
        #endif
    }

    /// `--accent` for either side (player #FFFFFF on dark, merchant #000000 on light). A control tinted with it that
    /// fills itself with the tint (`.borderedProminent`, a selected chip) must draw its label in `primaryText`.
    public static let roleAccent: Color = roleColor(\.accent)
}

extension View {
    /// The app-wide tint: our accent token, never system blue. Apply once at each root (WindowGroup content);
    /// merchant pages get the merchant accent through `.cheinMerchantSide()`. It also sets the kit switch: the tint is
    /// white on the player side since U10, so a plain `Toggle` would draw its white knob on a white track. A switch
    /// with its own style keeps it; a `Toggle` inside a `Menu` should say `.toggleStyle(.automatic)`.
    public func cheinAccentTint() -> some View {
        tint(CheinPalette.roleAccent)
            .toggleStyle(.chein)
    }
}

// MARK: - CheinCapsuleField

/// The capsule text field (FORMS-REVOLUT §3/§5): filled pill, floating label, trailing clear while editing, inline
/// error under the field. A system `TextField` inside, so focus, keyboard, autofill and dictation stay native.
/// This is the short form of `CheinTextField` for call sites replacing `.textFieldStyle(.roundedBorder)`.
public struct CheinCapsuleField: View {
    private let label: String
    @Binding private var text: String
    private let helper: String?
    private let error: String?
    private let rule: CheinFieldRule?
    private let keyboard: CheinFieldKeyboard
    private let secure: Bool
    private let submitLabel: SubmitLabel
    private let focus: FocusState<Bool>.Binding?
    private let onSubmit: (() -> Void)?

    public init(
        _ label: String,
        text: Binding<String>,
        helper: String? = nil,
        error: String? = nil,
        rule: CheinFieldRule? = nil,
        keyboard: CheinFieldKeyboard = .text,
        secure: Bool = false,
        submitLabel: SubmitLabel = .next,
        focus: FocusState<Bool>.Binding? = nil,
        onSubmit: (() -> Void)? = nil
    ) {
        self.label = label
        self._text = text
        self.helper = helper
        self.error = error
        self.rule = rule
        self.keyboard = keyboard
        self.secure = secure
        self.submitLabel = submitLabel
        self.focus = focus
        self.onSubmit = onSubmit
    }

    public var body: some View {
        CheinTextField(
            label, text: $text, helper: helper, rule: rule, error: error, keyboard: keyboard, secure: secure,
            submitLabel: submitLabel, focus: focus, onSubmit: onSubmit
        )
    }
}

// MARK: - CheinToggleStyle

/// The system switch in the approved HTML's two states (owner review on #900): on = white track and black knob, off =
/// dark track and light knob; the merchant side the other way round. On iOS it is `CheinSwitch` (a `UISwitch`), so drag,
/// haptic and VoiceOver "switch button" stay the system's; macOS keeps the tinted SwiftUI switch.
public struct CheinToggleStyle: ToggleStyle {
    /// Whether a tap on the label or on the empty part of the row toggles the switch too (QA-433). A consent
    /// (`switchOnly`) toggles on the switch alone.
    private let rowToggles: Bool

    public init() {
        self.rowToggles = true
    }

    /// `rowToggles: false`: only the switch itself toggles (a consent: the usage data row, a safety notice).
    public init(rowToggles: Bool) {
        self.rowToggles = rowToggles
    }

    public func makeBody(configuration: Configuration) -> some View {
        CheinToggleBody(configuration: configuration, rowToggles: rowToggles)
    }
}

private struct CheinToggleBody: View {
    let configuration: ToggleStyleConfiguration
    let rowToggles: Bool
    @Environment(\.cheinPalette) private var palette
    @Environment(\.colorScheme) private var scheme
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        #if os(iOS)
        // The system control (UISwitch) in the HTML's two states; VoiceOver reads the real Toggle. LabeledContent
        // lays the label out like the system switch does and hides it under `.labelsHidden()`.
        LabeledContent {
            CheinSwitch(isOn: configuration.$isOn)
        } label: {
            rowLabel
        }
        .accessibilityRepresentation {
            Toggle(configuration).toggleStyle(.switch)
        }
        #else
        Toggle(configuration)
            .toggleStyle(.switch)
            .tint(CheinPalette.resolved(palette, scheme: scheme).switchOn)
        #endif
    }

    /// The label over the whole empty part of the row: a tap there toggles (a link or button inside the label keeps its
    /// own tap, a disabled toggle does nothing). The switch itself is not under this tap, so it never toggles twice.
    @ViewBuilder private var rowLabel: some View {
        if rowToggles {
            configuration.label
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
                .onTapGesture {
                    guard isEnabled else { return }
                    configuration.isOn.toggle()
                }
        } else {
            configuration.label
        }
    }
}

extension ToggleStyle where Self == CheinToggleStyle {
    /// `.toggleStyle(.chein)` — system switch in our token colour; a tap on the row toggles it too.
    public static var chein: CheinToggleStyle { CheinToggleStyle() }
    /// `.toggleStyle(.cheinSwitchOnly)` — the same switch, toggled on the switch alone (a consent).
    public static var cheinSwitchOnly: CheinToggleStyle { CheinToggleStyle(rowToggles: false) }
}

// MARK: - CheinButtonStyle

/// Our button skins as a `ButtonStyle` (replaces `.bordered` / `.borderedProminent`): press state, hit target and
/// accessibility are the system's. Primary = the one white capsule (`--fk-pri`), secondary = the muted capsule
/// (`--fk-sec`), text = an accent text action with no fill. `fullWidth` makes the docked full-width form button;
/// otherwise the button keeps its intrinsic size (same footprint as the bordered style it replaces).
public struct CheinButtonStyle: ButtonStyle {
    public enum Kind: Sendable, Equatable { case primary, secondary, text }

    private let kind: Kind
    private let fullWidth: Bool

    public init(_ kind: Kind = .primary, fullWidth: Bool = false) {
        self.kind = kind
        self.fullWidth = fullWidth
    }

    public func makeBody(configuration: Configuration) -> some View {
        CheinButtonBody(label: configuration.label, isPressed: configuration.isPressed, kind: kind, fullWidth: fullWidth)
    }
}

private struct CheinButtonBody: View {
    let label: ButtonStyleConfiguration.Label
    let isPressed: Bool
    let kind: CheinButtonStyle.Kind
    let fullWidth: Bool

    @Environment(\.cheinPalette) private var environmentPalette
    @Environment(\.colorScheme) private var scheme
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.controlSize) private var controlSize
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .body) private var fullHeight: CGFloat = CheinFormMetrics.buttonHeight

    private var palette: CheinPalette { CheinPalette.resolved(environmentPalette, scheme: scheme) }

    private var fill: Color {
        switch kind {
        case .primary: palette.primaryFill
        case .secondary: palette.secondaryButton
        case .text: .clear
        }
    }

    private var ink: Color {
        switch kind {
        case .primary: palette.primaryText
        case .secondary: palette.textPrimary
        case .text: palette.accent
        }
    }

    /// Same padding as the system bordered style per control size, so swapping the style does not move layout.
    private var padding: EdgeInsets {
        switch controlSize {
        case .mini: EdgeInsets(top: 3, leading: 8, bottom: 3, trailing: 8)
        case .small: EdgeInsets(top: 5, leading: 10, bottom: 5, trailing: 10)
        case .large, .extraLarge: EdgeInsets(top: 14, leading: 20, bottom: 14, trailing: 20)
        default: EdgeInsets(top: 7, leading: 12, bottom: 7, trailing: 12)
        }
    }

    /// What `padding` lacks at the accessibility sizes, where a title of several lines must stay inside the round ends.
    private var roundEnds: CGFloat {
        guard kind != .text, typeSize.isAccessibilitySize else { return 0 }
        return max(0, CheinFormMetrics.fieldInset - padding.leading)
    }

    var body: some View {
        label
            .font(.chein(fullWidth ? .body : .subhead, weight: .semibold))
            .foregroundStyle(ink)
            .tint(ink)
            .padding(kind == .text && !fullWidth ? EdgeInsets() : padding)
            .padding(.horizontal, roundEnds)
            .frame(maxWidth: fullWidth ? .infinity : nil, minHeight: fullWidth ? fullHeight : nil)
            .background(fill, in: Capsule(style: .continuous))
            // A button without a full width is drawn 20 to 34 pt tall: its target reaches past it, the layout stays.
            .contentShape(CheinHitArea())
            // U10: disabled keeps the enabled colours and draws the whole button at `CheinButton.disabledOpacity`.
            .compositingGroup()
            .opacity(CheinButton.capsuleOpacity(isEnabled: isEnabled, isPressed: isPressed, pressed: 0.82))
            .scaleEffect(isPressed && !reduceMotion ? 0.97 : 1)
            .animation(CheinMotion.press, value: isPressed)
    }
}

extension ButtonStyle where Self == CheinButtonStyle {
    /// White capsule (player) / ink capsule (merchant): the one primary action.
    public static var cheinPrimary: CheinButtonStyle { CheinButtonStyle(.primary) }
    /// Muted capsule under or beside the primary.
    public static var cheinSecondary: CheinButtonStyle { CheinButtonStyle(.secondary) }
    /// Plain text action in our accent (replaces blue borderless text buttons and Links).
    public static var cheinText: CheinButtonStyle { CheinButtonStyle(.text) }
}

// MARK: - CheinListCardRow

/// Rows of a skinned `List` (seam rule §2.1): our card behind each row, 16 pt side margin, hidden separators.
/// Apply to each row, or once to a `ForEach` / `Section` (row traits apply to every row inside). The list itself
/// takes `.cheinListCardRows()`. Because it stays a `List`, swipe actions, selection, edit mode, reordering and
/// VoiceOver rotor keep working.
public struct CheinListCardRow: ViewModifier {
    @Environment(\.cheinPalette) private var environmentPalette
    @Environment(\.colorScheme) private var scheme
    private let radius: CGFloat

    public init(radius: CGFloat = CheinRadius.m) {
        self.radius = radius
    }

    public func body(content: Content) -> some View {
        content
            .listRowInsets(EdgeInsets(top: 12, leading: CheinSpace.side * 2, bottom: 12, trailing: CheinSpace.side * 2))
            .listRowSeparator(.hidden)
            .listSectionSeparator(.hidden)
            .listRowBackground(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(CheinPalette.resolved(environmentPalette, scheme: scheme).surface)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.vertical, 4)
            )
    }
}

private struct CheinListCardContainer: ViewModifier {
    @Environment(\.cheinPalette) private var environmentPalette
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        let palette = CheinPalette.resolved(environmentPalette, scheme: scheme)
        content
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(palette.ground)
            .tint(palette.accent)
    }
}

/// Skin for an existing `List` / `Form` that must keep its layout (inset grouped stays inset grouped): hides the
/// default grey grouped content background and puts our ground and accent behind it. Rows keep their style; move a
/// screen to `.cheinListCardRows()` + `.cheinListCardRow()` when it adopts the card look from the HTML.
private struct CheinListSkin: ViewModifier {
    @Environment(\.cheinPalette) private var environmentPalette
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        let palette = CheinPalette.resolved(environmentPalette, scheme: scheme)
        content
            .scrollContentBackground(.hidden)
            .background(palette.ground)
            .tint(palette.accent)
    }
}

extension View {
    /// Keep the list's own style, replace the default grey content background with our ground and the tint with
    /// our accent. See `CheinListSkin`.
    public func cheinListSkin() -> some View {
        modifier(CheinListSkin())
    }

    /// Row: card background, 16 pt margins, no separator. See `CheinListCardRow`.
    public func cheinListCardRow(radius: CGFloat = CheinRadius.m) -> some View {
        modifier(CheinListCardRow(radius: radius))
    }

    /// List / Form container: plain list, hidden grey content background, our ground and accent.
    public func cheinListCardRows() -> some View {
        modifier(CheinListCardContainer())
    }
}

// MARK: - Previews

private struct CheinDefaultsKitPreview: View {
    @State private var name = ""
    @State private var phone = "1380000"
    @State private var notify = true
    @State private var items = ["Shanghai 上海", "Hangzhou 杭州", "Suzhou 苏州"]

    var body: some View {
        NavigationStack {
            List {
                Section {
                    CheinCapsuleField("昵称", text: $name, helper: "选填")
                    CheinCapsuleField("手机号", text: $phone, error: "请输入 11 位手机号", keyboard: .phone)
                }
                .cheinListCardRow()
                Section {
                    Toggle("消息通知", isOn: $notify).toggleStyle(.chein)
                    HStack {
                        Button("保存") {}.buttonStyle(.cheinPrimary)
                        Button("取消") {}.buttonStyle(.cheinSecondary)
                        Button("了解更多") {}.buttonStyle(.cheinText)
                    }
                    Button("继续") {}.buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
                }
                .cheinListCardRow()
                Section {
                    ForEach(items, id: \.self) { item in
                        Text(item).font(.chein(.body))
                            .swipeActions { Button("删除", role: .destructive) { items.removeAll { $0 == item } } }
                    }
                }
                .cheinListCardRow()
            }
            .cheinListCardRows()
            .navigationTitle("Kit")
        }
        .cheinAccentTint()
    }
}

#Preview("Defaults kit · player") {
    CheinDefaultsKitPreview()
        .preferredColorScheme(.dark)
}

#Preview("Defaults kit · merchant") {
    CheinDefaultsKitPreview()
        .cheinMerchantSide()
}

#Preview("CheinCapsuleField") {
    VStack(spacing: CheinFormMetrics.fieldGap) {
        CheinCapsuleField("真实姓名", text: .constant(""))
        CheinCapsuleField("昵称", text: .constant("城瘾玩家"), helper: "选填")
        CheinCapsuleField("身份证号", text: .constant("1101"), error: "至少 15 位", keyboard: .capitals)
    }
    .padding(CheinSpace.side)
    .background(CheinColor.ground)
    .preferredColorScheme(.dark)
}

#Preview("CheinToggleStyle") {
    VStack {
        Toggle("位置共享", isOn: .constant(true)).toggleStyle(.chein)
        Toggle("消息通知", isOn: .constant(false)).toggleStyle(.chein)
    }
        .padding(CheinSpace.side)
        .background(CheinColor.ground)
        .preferredColorScheme(.dark)
}

#Preview("CheinButtonStyle") {
    VStack(spacing: CheinFormMetrics.buttonGap) {
        Button("确认") {}.buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
        Button("返回") {}.buttonStyle(CheinButtonStyle(.secondary, fullWidth: true))
        HStack { Button("保存") {}.buttonStyle(.cheinPrimary); Button("编辑") {}.buttonStyle(.cheinSecondary) }
        Button("查看规则") {}.buttonStyle(.cheinText)
        Button("不可用") {}.buttonStyle(.cheinPrimary).disabled(true)
    }
    .padding(CheinSpace.side)
    .background(CheinColor.ground)
    .preferredColorScheme(.dark)
}

private struct CheinListCardRowPreview: View {
    @State private var rows = ["行程 A", "行程 B", "行程 C"]
    @State private var selection: String?

    var body: some View {
        List(selection: $selection) {
            ForEach(rows, id: \.self) { row in
                Text(row).font(.chein(.body))
                    .swipeActions { Button("删除", role: .destructive) { rows.removeAll { $0 == row } } }
            }
            .cheinListCardRow()
        }
        .cheinListCardRows()
    }
}

#Preview("CheinListCardRow") {
    CheinListCardRowPreview()
        .preferredColorScheme(.dark)
}
