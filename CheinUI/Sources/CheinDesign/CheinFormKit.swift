import SwiftUI
#if os(iOS)
import UIKit
#endif

// Shared form kit (owner 12-19 / 12-20, handoff/FORMS-REVOLUT-1219.md §3 + §5; visual spec = prototype
// `proto/pages/zzzzz-forms-1219g/00-kit.js` on proto/integrated-1218, page `#/forms-kit`).
// The current Revolut form patterns, drawn in our style: capsule filled fields with floating labels, ⓧ clear,
// helper + counter, inline red error after first blur, picker field → search sheet, equal split fields, one-time code,
// keyboard-docked white primary + muted secondary capsule, centred confirm card, small info sheet, permission priming
// and consent page. Every colour comes from `CheinPalette` (player dark / merchant light).
//
// Geometry (proto `.fk-*`): field min 58 pt, capsule, 20 pt inner side; floating label 13 pt at 9 pt from the top,
// value 17 pt; helper row 13 pt, 6 pt under its field, 20 pt inset; fields 12 pt apart; title → subtitle 8 pt →
// first field 24 pt; buttons 54 pt capsules 10 pt apart, docked 16 pt above the keyboard / home indicator.

public enum CheinFormMetrics {
    public static let fieldHeight: CGFloat = 58
    public static let fieldInset: CGFloat = 20
    public static let splitInset: CGFloat = 16
    public static let labelTop: CGFloat = 9
    public static let valueTop: CGFloat = 18
    public static let fieldGap: CGFloat = 12
    public static let helperGap: CGFloat = 6
    public static let titleToSubtitle: CGFloat = 8
    public static let titleToFirstField: CGFloat = 24
    public static let buttonHeight: CGFloat = 54
    public static let buttonGap: CGFloat = 10
    public static let dockTop: CGFloat = 16
    public static let dockBottom: CGFloat = 14
    public static let codeBox: CGFloat = 58
    public static let codeGap: CGFloat = 8
    public static let codeDash: CGFloat = 14
    public static let rowHeight: CGFloat = 56
}

// MARK: - Validation

/// One field's rule. Errors show inline after the first blur (or at once when `CheinTextField.error` is set).
public struct CheinFieldRule: Sendable {
    public enum Pattern: Sendable {
        case mobile, digits, amount, taxID, url, email
        case custom(String)

        fileprivate var regex: String {
            switch self {
            case .mobile: "^1\\d{10}$"
            case .digits: "^\\d+$"
            case .amount: "^\\d+(\\.\\d{1,2})?$"
            case .taxID: "^[0-9A-Z]{15,20}$"
            case .url: "^(https?://)?[\\w-]+(\\.[\\w-]+)+(/\\S*)?$"
            case .email: "^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$"
            case .custom(let value): value
            }
        }

        fileprivate var message: CheinCopy {
            switch self {
            case .mobile: CheinCopy(zh: "请输入 11 位手机号", en: "Enter an 11-digit mobile number")
            case .digits: CheinCopy(zh: "只能填数字", en: "Digits only")
            case .amount: CheinCopy(zh: "金额格式不对", en: "Check the amount")
            case .taxID: CheinCopy(zh: "税号为 15–20 位数字或大写字母", en: "Tax ID is 15–20 digits or capital letters")
            case .url: CheinCopy(zh: "链接格式不对", en: "Check the link")
            case .email: CheinCopy(zh: "邮箱格式不对", en: "Check the email address")
            case .custom: CheinCopy(zh: "格式不对", en: "Check the format")
            }
        }

        /// Mobile numbers and digit codes are compared without spaces.
        fileprivate var stripsSpaces: Bool {
            switch self {
            case .mobile, .digits, .amount, .taxID: true
            default: false
            }
        }
    }

    public var required: Bool
    public var minLength: Int?
    public var maxLength: Int?
    public var pattern: Pattern?
    public var message: CheinCopy?

    public init(required: Bool = true, minLength: Int? = nil, maxLength: Int? = nil, pattern: Pattern? = nil, message: CheinCopy? = nil) {
        self.required = required
        self.minLength = minLength
        self.maxLength = maxLength
        self.pattern = pattern
        self.message = message
    }

    public static let required = CheinFieldRule()
    public static let optional = CheinFieldRule(required: false)
    public static let mobile = CheinFieldRule(pattern: .mobile)

    /// nil when the value passes.
    public func error(for raw: String) -> CheinCopy? {
        var value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if pattern?.stripsSpaces == true { value = value.replacingOccurrences(of: " ", with: "") }
        if value.isEmpty {
            return required ? (message ?? CheinCopy(zh: "必填", en: "Required")) : nil
        }
        if let minLength, value.count < minLength {
            return message ?? CheinCopy(zh: "至少 \(minLength) 个字符", en: "At least \(minLength) characters")
        }
        if let maxLength, value.count > maxLength {
            return CheinCopy(zh: "最多 \(maxLength) 个字符", en: "At most \(maxLength) characters")
        }
        if let pattern, value.range(of: pattern.regex, options: .regularExpression) == nil {
            return message ?? pattern.message
        }
        return nil
    }

    public func isValid(_ value: String) -> Bool { error(for: value) == nil }
}

// MARK: - Keyboard

public enum CheinFieldKeyboard: Sendable {
    case text, name, phone, number, decimal, email, url, address
    /// Codes such as a tax ID: capitals, no autocorrect.
    case capitals
    /// SMS verification code typed into a single field (number pad + autofill).
    case oneTimeCode
    /// The phone number as the user name beside a password (iCloud Keychain).
    case phoneUsername
    /// A password to sign in with, and one the person is choosing now.
    case password, newPassword

    var isPassword: Bool { self == .password || self == .newPassword }

    #if os(iOS)
    var keyboardType: UIKeyboardType {
        switch self {
        case .text, .name, .address: .default
        case .capitals: .asciiCapable
        case .phone, .phoneUsername: .phonePad
        case .password, .newPassword: .default
        case .number, .oneTimeCode: .numberPad
        case .decimal: .decimalPad
        case .email: .emailAddress
        case .url: .URL
        }
    }

    var contentType: UITextContentType? {
        switch self {
        case .name: .name
        case .phone: .telephoneNumber
        case .email: .emailAddress
        case .url: .URL
        case .address: .fullStreetAddress
        case .oneTimeCode: .oneTimeCode
        case .phoneUsername: .username
        case .password: .password
        case .newPassword: .newPassword
        default: nil
        }
    }
    #endif
}

// MARK: - Field chrome

extension CheinPalette {
    /// Resting field fill: the surface on a page, one step up (`raised`) inside a sheet (the sheet is the surface).
    public func fieldRest(inSheet: Bool) -> Color { inSheet ? raised : surface }
    /// Focused field fill: one step lighter than the resting fill.
    public func fieldFocused(inSheet: Bool) -> Color { inSheet ? strong : fieldFocus }
}

/// The ⓧ clear glyph (`fk-clear`): a filled circle with a cut-out cross, drawn so it is not a close button.
public struct CheinClearGlyph: View {
    @Environment(\.cheinPalette) private var palette
    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 18

    public init() {}

    public var body: some View {
        ZStack {
            Circle().fill(palette.textTertiary)
            CheinCross()
                .stroke(palette.surface, style: StrokeStyle(lineWidth: size * 0.12, lineCap: .round))
                .padding(size * 0.31)
        }
        .frame(width: size, height: size)
    }
}

private struct CheinCross: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.move(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        return path
    }
}

/// Filled field shape + fill for rest / focus / error (`.fk-f`, `.foc`, `.err`).
struct CheinFieldFill: ViewModifier {
    @Environment(\.cheinPalette) private var palette
    @Environment(\.cheinSheetDepth) private var depth
    let focused: Bool
    let error: Bool
    let multiline: Bool
    @Environment(\.dynamicTypeSize) private var typeSize
    var onTap: (() -> Void)?

    func body(content: Content) -> some View {
        content.background {
            shape
                .fill(error ? palette.fieldError : (focused ? palette.fieldFocused(inSheet: depth > 0) : palette.fieldRest(inSheet: depth > 0)))
                .contentShape(shape)
                .onTapGesture { onTap?() }
                .accessibilityHidden(true)
        }
        .animation(CheinMotion.glass, value: focused)
        .animation(CheinMotion.glass, value: error)
    }

    private var shape: AnyShape { CheinLargeText.fieldShape(typeSize, multiline: multiline) }
}

/// Helper / counter / error row under a field (`.fk-h`, `.fk-m`).
public struct CheinFieldFooter: View {
    @Environment(\.cheinPalette) private var palette
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    private let helper: String?
    private let error: String?
    private let count: Int?
    private let limit: Int?

    public init(helper: String? = nil, error: String? = nil, count: Int? = nil, limit: Int? = nil) {
        self.helper = helper
        self.error = error
        self.count = count
        self.limit = limit
    }

    var isEmpty: Bool { (helper ?? "").isEmpty && (error ?? "").isEmpty && limit == nil }

    public var body: some View {
        if !isEmpty {
            CheinLargeText.line(typeSize, alignment: .firstTextBaseline, spacing: 12) {
                if let error, !error.isEmpty {
                    Label {
                        Text(error)
                    } icon: {
                        Image(systemName: "info.circle.fill")
                    }
                    .labelStyle(CheinTightLabelStyle())
                    .foregroundStyle(palette.destructive)
                    .accessibilityAddTraits(.isStaticText)
                } else if let helper, !helper.isEmpty {
                    Text(helper).foregroundStyle(palette.textSecondary)
                }
                if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
                if let limit {
                    Text(verbatim: "\(count ?? 0)/\(limit)")
                        .monospacedDigit()
                        .foregroundStyle((count ?? 0) > limit ? palette.destructive : palette.textSecondary)
                        .accessibilityLabel(Text(CheinCopy(zh: "已输入 \(count ?? 0) 字，上限 \(limit) 字", en: "\(count ?? 0) of \(limit) characters").text(lang)))
                }
            }
            .font(.chein(.footnote))
            .padding(.horizontal, CheinFormMetrics.fieldInset)
            .frame(maxWidth: .infinity, alignment: .leading)
            .transition(.opacity)
        }
    }
}

struct CheinTightLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            configuration.icon
            configuration.title
        }
    }
}

// MARK: - Text field

/// Capsule filled field with a floating label (`P.fk.field` / `P.fk.area`).
/// - Empty and idle: the label sits centred at body size. Focused or filled: label 13 pt on top, value below.
/// - ⓧ clears while editing; `limit` shows the "n/50" counter; `rule` validates after the first blur.
public struct CheinTextField<Trailing: View>: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    /// One line of the small label, grown with the text size.
    @ScaledMetric(relativeTo: .footnote) private var labelLine: CGFloat = 18
    @Environment(\.cheinPalette) private var palette
    @Environment(\.cheinLang) private var lang
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let label: String
    @Binding private var text: String
    private let helper: String?
    private let limit: Int?
    private let rule: CheinFieldRule?
    private let externalError: String?
    private let prefix: String?
    private let keyboard: CheinFieldKeyboard
    private let multiline: Bool
    private let secure: Bool
    private let compact: Bool
    private let submitLabel: SubmitLabel
    private let onSubmit: (() -> Void)?
    private let focusBinding: FocusState<Bool>.Binding?
    private let trailing: Trailing

    @FocusState private var ownFocus: Bool
    @State private var touched = false
    /// The floated label as drawn, which takes several lines at the accessibility sizes.
    @State private var labelHeight: CGFloat = 0

    public init(
        _ label: String,
        text: Binding<String>,
        helper: String? = nil,
        limit: Int? = nil,
        rule: CheinFieldRule? = nil,
        error: String? = nil,
        prefix: String? = nil,
        keyboard: CheinFieldKeyboard = .text,
        multiline: Bool = false,
        secure: Bool = false,
        compact: Bool = false,
        submitLabel: SubmitLabel = .next,
        focus: FocusState<Bool>.Binding? = nil,
        onSubmit: (() -> Void)? = nil,
        @ViewBuilder trailing: () -> Trailing
    ) {
        self.label = label
        self._text = text
        self.helper = helper
        self.limit = limit
        self.rule = rule
        self.externalError = error
        self.prefix = prefix
        self.keyboard = keyboard
        self.multiline = multiline
        self.secure = secure
        self.compact = compact
        self.submitLabel = submitLabel
        self.focusBinding = focus
        self.onSubmit = onSubmit
        self.trailing = trailing()
    }

    private var focus: FocusState<Bool>.Binding { focusBinding ?? $ownFocus }
    private var isFocused: Bool { focus.wrappedValue }
    private var floated: Bool { isFocused || !text.isEmpty }
    private var shownError: String? {
        // An empty external error tints the field without a message (split fields share one message below).
        if let externalError { return externalError }
        guard touched, let rule, let copy = rule.error(for: text) else { return nil }
        return copy.text(lang)
    }

    /// Where the value starts. The fixed distance fits the usual sizes; at the accessibility sizes the label is taller
    /// than that and lay under the value, so there the value starts below the grown label.
    private var valueStart: CGFloat {
        if typeSize.isAccessibilitySize, floated, labelHeight > labelLine { return CheinFormMetrics.labelTop + labelHeight }
        if typeSize.isAccessibilitySize { return CheinFormMetrics.labelTop + labelLine }
        return multiline ? 32 : CheinFormMetrics.valueTop + 7
    }

    /// Beside a small action (粘贴) the accessibility sizes leave the value no room, so the action stands under it.
    private var actionBelow: Bool {
        typeSize.isAccessibilitySize && Trailing.self == Optional<CheinFieldAction>.self
    }

    private var inset: CGFloat { compact ? CheinFormMetrics.splitInset : CheinFormMetrics.fieldInset }

    public var body: some View {
        VStack(alignment: .leading, spacing: CheinFormMetrics.helperGap) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: multiline ? .top : .center, spacing: 10) {
                    ZStack(alignment: floated || multiline ? .topLeading : .leading) {
                        Text(label)
                            .font(floated ? .chein(.footnote) : .chein(.body))
                            .foregroundStyle(shownError != nil ? palette.destructive : palette.textSecondary)
                            .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                            .fixedSize(horizontal: false, vertical: true)
                            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { if typeSize.isAccessibilitySize { labelHeight = $0 } }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.top, floated ? CheinFormMetrics.labelTop : (multiline ? 19 : 0))
                            .accessibilityHidden(true)
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            if let prefix, floated {
                                Text(prefix)
                                    .font(.chein(.body, weight: keyboard == .decimal ? .semibold : .regular))
                                    .foregroundStyle(palette.textPrimary)
                            }
                            input
                        }
                        .padding(.top, valueStart)
                        .padding(.bottom, multiline ? 14 : 11)
                        .opacity(floated ? 1 : 0.011)
                    }
                    .frame(minHeight: CheinFormMetrics.fieldHeight, alignment: floated || multiline ? .topLeading : .leading)
                    // A password field has its show / hide button in this place.
                    if isFocused, !text.isEmpty, isEnabled, !keyboard.isPassword {
                        Button {
                            text = ""
                        } label: {
                            CheinClearGlyph()
                                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        // The 44 pt target reaches past its 30 pt place in the row.
                        .padding((30 - CheinHit.minimum) / 2)
                        .padding(.trailing, -6)
                        .padding(.top, multiline ? 14 : 0)
                        .accessibilityLabel(Text(CheinCopy(zh: "清除", en: "Clear").text(lang)))
                        .transition(.opacity)
                    }
                    if !actionBelow { trailing }
                }
                if actionBelow { trailing.padding(.bottom, 11) }
            }
            .padding(.horizontal, inset)
            .modifier(CheinFieldFill(focused: isFocused, error: shownError != nil, multiline: multiline, onTap: { focus.wrappedValue = true }))
            .animation(reduceMotion ? nil : CheinMotion.sheet, value: floated)
            .animation(CheinMotion.glass, value: isFocused && !text.isEmpty)
            .accessibilityElement(children: .contain)

            CheinFieldFooter(helper: helper, error: shownError, count: limit == nil ? nil : text.count, limit: limit)
                .animation(CheinMotion.glass, value: shownError)
        }
        .onChange(of: isFocused) { _, now in
            if !now, !text.isEmpty || rule?.required == true { touched = true }
        }
        .onChange(of: text) { _, value in
            if let limit, value.count > limit + 10 { text = String(value.prefix(limit + 10)) }
        }
    }

    @ViewBuilder private var input: some View {
        Group {
            if secure {
                SecureField("", text: $text)
            } else if multiline {
                TextField("", text: $text, axis: .vertical)
                    .lineLimit(3...8)
            } else {
                TextField("", text: $text)
            }
        }
        .font(.chein(.body))
        .foregroundStyle(palette.textPrimary)
        .tint(palette.accent)
        .focused(focus)
        .submitLabel(submitLabel)
        .onSubmit { onSubmit?() }
        .accessibilityLabel(Text(label))
        .accessibilityHint(Text(shownError ?? helper ?? ""))
        #if os(iOS)
        .keyboardType(keyboard.keyboardType)
        .textContentType(keyboard.contentType)
        .textInputAutocapitalization(keyboard == .capitals ? .characters : (keyboard == .email || keyboard == .url || keyboard.isPassword ? .never : .sentences))
        .autocorrectionDisabled(keyboard != .text && keyboard != .address)
        #endif
    }
}

extension CheinTextField where Trailing == EmptyView {
    public init(
        _ label: String,
        text: Binding<String>,
        helper: String? = nil,
        limit: Int? = nil,
        rule: CheinFieldRule? = nil,
        error: String? = nil,
        prefix: String? = nil,
        keyboard: CheinFieldKeyboard = .text,
        multiline: Bool = false,
        secure: Bool = false,
        compact: Bool = false,
        submitLabel: SubmitLabel = .next,
        focus: FocusState<Bool>.Binding? = nil,
        onSubmit: (() -> Void)? = nil
    ) {
        self.init(
            label, text: text, helper: helper, limit: limit, rule: rule, error: error, prefix: prefix,
            keyboard: keyboard, multiline: multiline, secure: secure, compact: compact, submitLabel: submitLabel,
            focus: focus, onSubmit: onSubmit, trailing: { EmptyView() }
        )
    }
}

/// `CheinTextField` for a password: hidden as typed, with a show / hide button. Never pass it a value that is kept.
public struct CheinPasswordField: View {
    @Environment(\.cheinPalette) private var palette
    @Environment(\.cheinLang) private var lang
    private let label: String
    @Binding private var text: String
    private let isNew: Bool
    private let helper: String?
    private let error: String?
    private let submitLabel: SubmitLabel
    private let onSubmit: () -> Void
    @State private var revealed = false
    @FocusState private var focused: Bool

    public init(_ label: String, text: Binding<String>, isNew: Bool = false, helper: String? = nil, error: String? = nil,
                submitLabel: SubmitLabel = .go, onSubmit: @escaping () -> Void = {}) {
        self.label = label
        self._text = text
        self.isNew = isNew
        self.helper = helper
        self.error = error
        self.submitLabel = submitLabel
        self.onSubmit = onSubmit
    }

    public var body: some View {
        CheinTextField(
            label, text: $text, helper: helper, error: error, keyboard: isNew ? .newPassword : .password, secure: !revealed,
            submitLabel: submitLabel, focus: $focused, onSubmit: onSubmit
        ) {
            Button(action: reveal) {
                Image(systemName: revealed ? "eye.slash" : "eye")
                    .font(.chein(.body))
                    .foregroundStyle(palette.textSecondary)
                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.trailing, -10)
            .accessibilityLabel(Text((revealed ? CheinCopy(zh: "隐藏密码", en: "Hide password") : CheinCopy(zh: "显示密码", en: "Show password")).text(lang)))
            .accessibilityIdentifier("auth.password.reveal")
        }
        .onChange(of: text) { _, value in if value.isEmpty { revealed = false } }
    }

    /// The hidden and the shown field are different views, so the keyboard has to be asked back.
    private func reveal() {
        let wasFocused = focused
        revealed.toggle()
        guard wasFocused else { return }
        Task { @MainActor in focused = true }
    }
}

/// Small action inside a field (`.fk-act`, e.g. 获取验证码).
public struct CheinFieldAction: View {
    @Environment(\.cheinPalette) private var palette
    @Environment(\.isEnabled) private var isEnabled
    private let title: String
    private let action: () -> Void

    public init(_ title: String, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Text(title)
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(isEnabled ? palette.textPrimary : palette.textTertiary)
                .padding(.horizontal, 14)
                .frame(minHeight: 34)
                .background(palette.secondaryButton, in: Capsule())
                .frame(minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Picker field + search sheet

public struct CheinPickerOption: Identifiable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let code: String?

    public init(id: String? = nil, title: String, code: String? = nil) {
        self.id = id ?? title
        self.title = title
        self.code = code
    }
}

/// Field-shaped button with a trailing chevron (`P.fk.pick`). Opens `CheinSearchSheet`.
public struct CheinPickerField: View {
    @Environment(\.cheinPalette) private var palette
    @Environment(\.cheinSheetDepth) private var depth
    @Environment(\.dynamicTypeSize) private var typeSize
    private let label: String
    private let value: String?
    private let code: String?
    private let helper: String?
    private let error: String?
    private let compact: Bool
    private let action: () -> Void

    public init(_ label: String, value: String?, code: String? = nil, helper: String? = nil, error: String? = nil, compact: Bool = false, action: @escaping () -> Void) {
        self.label = label
        self.value = value
        self.code = code
        self.helper = helper
        self.error = error
        self.compact = compact
        self.action = action
    }

    private var filled: Bool { !(value ?? "").isEmpty }

    public var body: some View {
        VStack(alignment: .leading, spacing: CheinFormMetrics.helperGap) {
            Button(action: action) {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(label)
                            .font(filled ? .chein(.footnote) : .chein(.body))
                            .foregroundStyle(error != nil ? palette.destructive : palette.textSecondary)
                        if let value, filled {
                            Text(value)
                                .font(.chein(.body))
                                .foregroundStyle(palette.textPrimary)
                        }
                        if typeSize.isAccessibilitySize { codeText }
                    }
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if !typeSize.isAccessibilitySize { codeText }
                    Image(systemName: "chevron.right")
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(palette.textTertiary)
                        .accessibilityHidden(true)
                }
                .padding(.horizontal, compact ? CheinFormMetrics.splitInset : CheinFormMetrics.fieldInset)
                .padding(.vertical, 8)
                .frame(minHeight: CheinFormMetrics.fieldHeight)
                .background(error != nil ? palette.fieldError : palette.fieldRest(inSheet: depth > 0), in: CheinLargeText.fieldShape(typeSize))
                .contentShape(CheinLargeText.fieldShape(typeSize))
            }
            .buttonStyle(CheinFieldPressStyle())
            .accessibilityLabel(Text(label))
            .accessibilityValue(Text([value, filled ? code : nil].compactMap { $0 }.joined(separator: ", ")))
            .accessibilityAddTraits(.isButton)
            CheinFieldFooter(helper: helper, error: error)
        }
    }

    @ViewBuilder private var codeText: some View {
        if let code, filled {
            Text(code)
                .font(.chein(.subhead))
                .foregroundStyle(palette.textSecondary)
        }
    }
}

private struct CheinFieldPressStyle: ButtonStyle {
    @Environment(\.cheinPalette) private var palette
    @Environment(\.dynamicTypeSize) private var typeSize

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .overlay {
                CheinLargeText.fieldShape(typeSize)
                    .fill(palette.textPrimary.opacity(configuration.isPressed ? 0.06 : 0))
                    .allowsHitTesting(false)
            }
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

/// Large search sheet (Kit D): search pill + Close in the bar, rows in one rounded group with the trailing secondary
/// code and a check on the selected row; "没有结果" when the query matches nothing.
public struct CheinSearchSheet: View {
    @Environment(\.cheinPalette) private var palette
    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    private let title: String
    private let options: [CheinPickerOption]
    private let selectedID: String?
    private let searchable: Bool
    private let onPick: (CheinPickerOption) -> Void
    @State private var query = ""
    @State private var picks = 0

    public init(title: String, options: [CheinPickerOption], selectedID: String?, searchable: Bool = true, onPick: @escaping (CheinPickerOption) -> Void) {
        self.title = title
        self.options = options
        self.selectedID = selectedID
        self.searchable = searchable
        self.onPick = onPick
    }

    private var shown: [CheinPickerOption] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return options }
        return options.filter { ($0.title + " " + ($0.code ?? "")).lowercased().contains(q) }
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    Text(title)
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(palette.textSecondary)
                        .padding(.horizontal, 16)
                        .accessibilityAddTraits(.isHeader)
                    if shown.isEmpty {
                        Text(CheinCopy(zh: "没有结果 · 换个关键词", en: "No results · try another word").text(lang))
                            .font(.chein(.subhead))
                            .foregroundStyle(palette.textSecondary)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 16)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(palette.surface, in: CheinRadius.continuous(CheinRadius.card))
                    } else {
                        LazyVStack(spacing: 0) {
                            ForEach(Array(shown.enumerated()), id: \.element.id) { index, option in
                                row(option, first: index == 0)
                            }
                        }
                        .background(palette.surface, in: CheinRadius.continuous(CheinRadius.card))
                        .clipShape(CheinRadius.continuous(CheinRadius.card))
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinSpace.side)
            }
            .scrollDismissesKeyboard(.immediately)
            .background(palette.sheet.ignoresSafeArea())
            .navigationTitle(title)
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .modifier(CheinOptionalSearch(enabled: searchable, query: $query, prompt: CheinCopy(zh: "搜索\(title)", en: "Search \(title)").text(lang)))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .cancel) { dismiss() } label: {
                        Image(systemName: "xmark")
                    }
                    .accessibilityLabel(Text(CheinCopy(zh: "关闭", en: "Close").text(lang)))
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(CheinRadius.sheet)
        .cheinHaptic(.selection, trigger: picks)
    }

    private func row(_ option: CheinPickerOption, first: Bool) -> some View {
        Button {
            picks += 1
            onPick(option)
            dismiss()
        } label: {
            HStack(spacing: 12) {
                CheinLargeText.line(typeSize, spacing: 12) {
                    Text(option.title)
                        .font(.chein(.body))
                        .foregroundStyle(palette.textPrimary)
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if let code = option.code {
                        Text(code)
                            .font(.chein(.subhead))
                            .monospacedDigit()
                            .foregroundStyle(palette.textSecondary)
                    }
                }
                Image(systemName: "checkmark")
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(palette.accent)
                    .opacity(option.id == selectedID ? 1 : 0)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 18)
            .frame(minHeight: CheinFormMetrics.rowHeight)
            .contentShape(Rectangle())
            .overlay(alignment: .top) {
                if !first {
                    Rectangle().fill(palette.separator).frame(height: 0.5).padding(.leading, 18)
                }
            }
        }
        .buttonStyle(CheinRowPressStyle())
        .accessibilityAddTraits(option.id == selectedID ? [.isSelected] : [])
    }
}

private struct CheinOptionalSearch: ViewModifier {
    let enabled: Bool
    @Binding var query: String
    let prompt: String

    @ViewBuilder
    func body(content: Content) -> some View {
        if enabled {
            #if os(iOS)
            content.searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: Text(prompt))
            #else
            content.searchable(text: $query, prompt: Text(prompt))
            #endif
        } else {
            content
        }
    }
}

struct CheinRowPressStyle: ButtonStyle {
    @Environment(\.cheinPalette) private var palette

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(palette.raised.opacity(configuration.isPressed ? 1 : 0))
    }
}

// MARK: - Split fields

/// Equal-width columns 12 pt apart (`P.fk.split`): 月 / 日 / 年, 省 / 市 / 区, first / last name.
public struct CheinSplitFields: Layout {
    public var spacing: CGFloat

    public init(spacing: CGFloat = CheinFormMetrics.fieldGap) {
        self.spacing = spacing
    }

    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard !subviews.isEmpty else { return .zero }
        let width = proposal.width ?? 320
        let column = columnWidth(width, count: subviews.count)
        let height = subviews.map { $0.sizeThatFits(ProposedViewSize(width: column, height: proposal.height)).height }.max() ?? 0
        return CGSize(width: width, height: height)
    }

    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let column = columnWidth(bounds.width, count: subviews.count)
        for (index, subview) in subviews.enumerated() {
            let x = bounds.minX + CGFloat(index) * (column + spacing)
            subview.place(at: CGPoint(x: x, y: bounds.minY), anchor: .topLeading, proposal: ProposedViewSize(width: column, height: bounds.height))
        }
    }

    private func columnWidth(_ width: CGFloat, count: Int) -> CGFloat {
        max(0, (width - spacing * CGFloat(count - 1)) / CGFloat(count))
    }
}

/// Birth date as 月 / 日 / 年 (or Year / Month / Day order in Chinese: 年 / 月 / 日), auto-advancing focus.
public struct CheinDateFields: View {
    @Environment(\.cheinLang) private var lang
    @Binding private var year: String
    @Binding private var month: String
    @Binding private var day: String
    private let helper: String?
    private let error: String?
    @FocusState private var yearFocus: Bool
    @FocusState private var monthFocus: Bool
    @FocusState private var dayFocus: Bool

    public init(year: Binding<String>, month: Binding<String>, day: Binding<String>, helper: String? = nil, error: String? = nil) {
        self._year = year
        self._month = month
        self._day = day
        self.helper = helper
        self.error = error
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: CheinFormMetrics.helperGap) {
            CheinSplitFields {
                CheinTextField(CheinCopy(zh: "年", en: "Year").text(lang), text: digits($year, 4), error: error == nil ? nil : "", keyboard: .number, compact: true, focus: $yearFocus)
                CheinTextField(CheinCopy(zh: "月", en: "Month").text(lang), text: digits($month, 2), error: error == nil ? nil : "", keyboard: .number, compact: true, focus: $monthFocus)
                CheinTextField(CheinCopy(zh: "日", en: "Day").text(lang), text: digits($day, 2), error: error == nil ? nil : "", keyboard: .number, compact: true, submitLabel: .done, focus: $dayFocus)
            }
            CheinFieldFooter(helper: helper, error: error)
        }
        .onChange(of: year) { _, value in if value.count == 4 { monthFocus = true } }
        .onChange(of: month) { _, value in if value.count == 2 { dayFocus = true } }
    }

    private func digits(_ binding: Binding<String>, _ limit: Int) -> Binding<String> {
        Binding(
            get: { binding.wrappedValue },
            set: { binding.wrappedValue = String($0.filter(\.isNumber).prefix(limit)) }
        )
    }
}

// MARK: - One-time code

/// Six boxes in two groups of three with a dash (`P.fk.otp`); one hidden system field drives them so SMS autofill
/// (`.oneTimeCode`) and paste work, and focus advances by itself.
public struct CheinOneTimeCode: View {
    @Environment(\.cheinPalette) private var palette
    @Environment(\.cheinSheetDepth) private var depth
    @Environment(\.cheinLang) private var lang
    @Binding private var code: String
    private let length: Int
    private let error: String?
    private let onComplete: ((String) -> Void)?
    @FocusState private var focused: Bool
    @ScaledMetric(relativeTo: .title2) private var boxHeight: CGFloat = CheinFormMetrics.codeBox

    public init(code: Binding<String>, length: Int = 6, error: String? = nil, onComplete: ((String) -> Void)? = nil) {
        self._code = code
        self.length = length
        self.error = error
        self.onComplete = onComplete
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: CheinFormMetrics.helperGap) {
            ZStack {
                TextField("", text: Binding(
                    get: { code },
                    set: { code = String($0.filter(\.isNumber).prefix(length)) }
                ))
                .focused($focused)
                .foregroundStyle(Color.clear)
                .tint(Color.clear)
                .frame(maxWidth: .infinity, minHeight: boxHeight)
                .accessibilityLabel(Text(CheinCopy(zh: "\(length) 位验证码", en: "\(length)-digit code").text(lang)))
                .accessibilityValue(Text(code))
                #if os(iOS)
                .keyboardType(.numberPad)
                .textContentType(.oneTimeCode)
                #endif
                boxes
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
            .onAppear { focused = true }
            CheinFieldFooter(error: error)
        }
        .onChange(of: code) { _, value in
            if value.count == length { onComplete?(value) }
        }
    }

    private var boxes: some View {
        let half = length / 2
        return HStack(spacing: CheinFormMetrics.codeGap) {
            CheinSplitFields(spacing: CheinFormMetrics.codeGap) {
                ForEach(0..<half, id: \.self) { box($0) }
            }
            Capsule()
                .fill(palette.textTertiary)
                .frame(width: CheinFormMetrics.codeDash, height: 2)
            CheinSplitFields(spacing: CheinFormMetrics.codeGap) {
                ForEach(half..<length, id: \.self) { box($0) }
            }
        }
    }

    private func box(_ index: Int) -> some View {
        let chars = Array(code)
        let current = focused && index == min(chars.count, length - 1)
        let shape = CheinRadius.continuous(CheinRadius.codeBox)
        return Text(index < chars.count ? String(chars[index]) : " ")
            .font(.chein(.title2, weight: .semibold))
            .foregroundStyle(error != nil ? palette.destructive : palette.textPrimary)
            .frame(maxWidth: .infinity, minHeight: boxHeight)
            .background(error != nil ? palette.fieldError : (current ? palette.fieldFocused(inSheet: depth > 0) : palette.fieldRest(inSheet: depth > 0)), in: shape)
            .overlay { if current && error == nil { shape.strokeBorder(palette.textSecondary, lineWidth: 1.5) } }
            .animation(CheinMotion.glass, value: current)
    }
}

/// "没收到？ · 重新发送 00:57" (`.fk-rs`). Either counts down by itself from `seconds`, or shows a live cooldown the
/// caller owns (`remaining`, e.g. the server's next-SMS time).
public struct CheinResendRow: View {
    @Environment(\.cheinPalette) private var palette
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    private let hint: String?
    private let seconds: Int
    private let remaining: Int?
    private let isSending: Bool
    private let onResend: () -> Void
    @State private var deadline: Date

    public init(hint: String? = nil, seconds: Int = 60, onResend: @escaping () -> Void) {
        self.hint = hint
        self.seconds = seconds
        self.remaining = nil
        self.isSending = false
        self.onResend = onResend
        _deadline = State(initialValue: Date().addingTimeInterval(TimeInterval(seconds)))
    }

    public init(hint: String? = nil, remaining: Int, isSending: Bool = false, onResend: @escaping () -> Void) {
        self.hint = hint
        self.seconds = 0
        self.remaining = remaining
        self.isSending = isSending
        self.onResend = onResend
        _deadline = State(initialValue: Date())
    }

    public var body: some View {
        if let remaining {
            row(left: remaining)
        } else {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                row(left: max(0, Int(deadline.timeIntervalSince(context.date).rounded(.up))))
            }
        }
    }

    private func row(left: Int) -> some View {
        CheinLargeText.line(typeSize, stacked: 0) {
            if let hint { Text(hint).foregroundStyle(palette.textSecondary) }
            if !typeSize.isAccessibilitySize { Spacer(minLength: 8) }
            Button {
                if remaining == nil { deadline = Date().addingTimeInterval(TimeInterval(seconds)) }
                onResend()
            } label: {
                ZStack {
                    Text(left > 0
                        ? CheinCopy(zh: "重新发送 \(Self.clock(left))", en: "Resend \(Self.clock(left))").text(lang)
                        : CheinCopy(zh: "重新发送", en: "Resend").text(lang))
                        .font(.chein(.subhead, weight: left > 0 ? .regular : .semibold))
                        .monospacedDigit()
                        .foregroundStyle(left > 0 ? palette.textTertiary : palette.textPrimary)
                        .opacity(isSending ? 0 : 1)
                    if isSending { ProgressView().tint(palette.textSecondary) }
                }
                .frame(minHeight: CheinHit.minimum)
            }
            .buttonStyle(.plain)
            .disabled(left > 0 || isSending)
        }
        .font(.chein(.subhead))
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 4)
    }

    static func clock(_ seconds: Int) -> String {
        String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }
}

/// Round glass circle for the help action top-right (`fk-help`), the same look as the system toolbar circles.
public struct CheinHelpButton: View {
    @Environment(\.cheinLang) private var lang
    private let action: () -> Void

    public init(action: @escaping () -> Void) { self.action = action }

    public var body: some View {
        CheinRoundButton(systemName: "questionmark", label: CheinCopy(zh: "帮助", en: "Help").text(lang), action: action)
    }
}

// MARK: - Toggle row and segmented choice

/// A switch row in the field capsule (`P.fk.toggle`).
public struct CheinToggleField: View {
    @Environment(\.cheinPalette) private var palette
    @Environment(\.cheinSheetDepth) private var depth
    @Environment(\.dynamicTypeSize) private var typeSize
    private let title: String
    private let subtitle: String?
    @Binding private var isOn: Bool

    public init(_ title: String, subtitle: String? = nil, isOn: Binding<Bool>) {
        self.title = title
        self.subtitle = subtitle
        self._isOn = isOn
    }

    public var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.chein(.body)).foregroundStyle(palette.textPrimary)
                if let subtitle {
                    Text(subtitle).font(.chein(.footnote)).foregroundStyle(palette.textSecondary)
                }
            }
        }
        .toggleStyle(.chein)
        .padding(.leading, CheinFormMetrics.fieldInset)
        .padding(.trailing, 12)
        .padding(.vertical, 8)
        .frame(minHeight: CheinFormMetrics.fieldHeight)
        .background(palette.fieldRest(inSheet: depth > 0), in: CheinLargeText.fieldShape(typeSize))
        .cheinHaptic(.selection, trigger: isOn)
    }
}

/// Full-width segmented choice (个人 / 单位): the system segmented control.
public struct CheinSegmentedChoice<Value: Hashable>: View {
    private let title: String
    @Binding private var selection: Value
    private let options: [(Value, String)]

    public init(_ title: String, selection: Binding<Value>, options: [(Value, String)]) {
        self.title = title
        self._selection = selection
        self.options = options
    }

    public var body: some View {
        Picker(title, selection: $selection) {
            ForEach(options.indices, id: \.self) { index in
                Text(options[index].1).tag(options[index].0)
            }
        }
        .pickerStyle(.segmented)
        .controlSize(.large)
        .cheinHaptic(.selection, trigger: selection)
    }
}

// MARK: - Buttons

/// Full-width capsule button (`.fk-btn`): white primary, muted secondary, destructive; disabled = the same capsule drawn
/// at `CheinButton.disabledOpacity`; loading = spinner in place of the label and no second tap.
public struct CheinCapsuleButton: View {
    public enum Kind: Sendable { case primary, secondary, destructive }

    @Environment(\.cheinPalette) private var palette
    @Environment(\.cheinLang) private var lang
    @Environment(\.isEnabled) private var isEnabled
    private let title: String
    private let kind: Kind
    private let isLoading: Bool
    private let systemImage: String?
    private let haptic: CheinHaptic
    private let action: () -> Void
    @State private var taps = 0
    @ScaledMetric(relativeTo: .body) private var height: CGFloat = CheinFormMetrics.buttonHeight

    public init(_ title: String, kind: Kind = .primary, isLoading: Bool = false, systemImage: String? = nil, haptic: CheinHaptic = .medium, action: @escaping () -> Void) {
        self.title = title
        self.kind = kind
        self.isLoading = isLoading
        self.systemImage = systemImage
        self.haptic = haptic
        self.action = action
    }

    private var fill: Color {
        switch kind {
        case .primary: palette.primaryFill
        case .secondary: palette.secondaryButton
        case .destructive: palette.destructive.opacity(0.16)
        }
    }

    private var ink: Color {
        switch kind {
        case .primary: palette.primaryText
        case .secondary: palette.textPrimary
        case .destructive: palette.destructive
        }
    }

    public var body: some View {
        Button {
            guard !isLoading else { return }
            taps += 1
            action()
        } label: {
            ZStack {
                HStack(spacing: 8) {
                    if let systemImage { Image(systemName: systemImage) }
                    Text(title)
                }
                .font(.chein(.body, weight: .semibold))
                .multilineTextAlignment(.center)
                .modifier(CheinCapsuleInset())
                .opacity(isLoading ? 0 : 1)
                if isLoading {
                    ProgressView()
                        .tint(ink)
                        .accessibilityHidden(true)
                }
            }
            .foregroundStyle(ink)
            .frame(maxWidth: .infinity, minHeight: height)
            .background(fill, in: Capsule(style: .continuous))
            .contentShape(Capsule(style: .continuous))
            // U10: disabled keeps the enabled colours and draws the whole capsule at `CheinButton.disabledOpacity`.
            .compositingGroup()
            .opacity(CheinButton.capsuleOpacity(isEnabled: isEnabled, isPressed: false))
        }
        .buttonStyle(CheinCapsulePressStyle())
        .allowsHitTesting(!isLoading)
        .cheinHaptic(haptic, trigger: taps)
        .accessibilityLabel(Text(title))
        .accessibilityValue(isLoading ? Text(CheinCopy(zh: "正在处理", en: "In progress").text(lang)) : Text(""))
        .animation(CheinMotion.glass, value: isLoading)
        .animation(CheinMotion.glass, value: isEnabled)
        // QA-315: a primary capsule is the dock's main button (the one that stays pinned at accessibility sizes).
        .cheinFormDockRole(kind == .primary ? .main : .other)
    }
}

private struct CheinCapsulePressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .modifier(CheinPressScale(isPressed: configuration.isPressed, scale: 0.97))
    }
}

/// One legal line under the dock buttons (`.fk-legal`), links as `[用户协议](chein://legal/terms)` markdown.
/// The links are underlined, as `.fk-legal a` in the prototype kit; a line without links is unchanged.
public struct CheinLegalLine: View {
    @Environment(\.cheinPalette) private var palette
    private let text: AttributedString

    public init(_ markdown: String) {
        self.text = CheinLegalLine.underliningLinks((try? AttributedString(markdown: markdown)) ?? AttributedString(markdown))
    }

    /// Every run that carries a link gets a solid underline (`.fk-legal a`, `.legal-pin .link`).
    public static func underliningLinks(_ source: AttributedString) -> AttributedString {
        var result = source
        let linked = source.runs.filter { $0.link != nil }.map(\.range)
        for range in linked {
            result[range].underlineStyle = Text.LineStyle(pattern: .solid)
        }
        return result
    }

    public var body: some View {
        Text(text)
            .font(.chein(.caption))
            .foregroundStyle(palette.textTertiary)
            .tint(palette.textSecondary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 8)
    }
}

extension View {
    /// Bottom-docked actions (`P.fk.dock`): full width between the 16 pt margins, 10 pt apart, above the home indicator
    /// and — through `safeAreaInset` — above the keyboard while it is up.
    ///
    /// QA-315: at accessibility text sizes only the main button stays pinned (the first primary
    /// `CheinCapsuleButton`, else the first view); the other dock views move to a `CheinFormDockSlot()` at the end of
    /// the page's scrolling content, in the same order. When even the main button would take too much of the visible
    /// height (small phone, keyboard up) the whole dock moves there. A page without a slot keeps the dock at the
    /// bottom in its own scroll box, capped to part of the screen. See `CheinFormDockRule`. Below accessibility sizes
    /// nothing changes.
    public func cheinFormDock<Dock: View>(@ViewBuilder _ dock: () -> Dock) -> some View {
        modifier(CheinFormDockModifier(dock: dock()))
    }

    /// Marks a dock view as the main button (`.main`) or not. `CheinCapsuleButton` marks itself: primary → `.main`.
    /// Only read on iOS 18 / macOS 15 and later (container values); earlier systems never split the dock.
    public func cheinFormDockRole(_ role: CheinFormDockRole) -> some View {
        modifier(CheinFormDockRoleTag(role: role))
    }
}

// MARK: - Dock placement (QA-315)

/// What a dock view is to the placement rule.
public enum CheinFormDockRole: Sendable, Equatable {
    case main, other
}

/// Where the dock's views go.
public enum CheinFormDockPlacement: Sendable, Equatable {
    /// The whole dock pinned above the home indicator / keyboard. Every size below accessibility.
    case pinned
    /// Only the main button pinned; every other dock view at the end of the scrolling content, same order.
    case mainPinned
    /// Nothing pinned: the whole dock at the end of the scrolling content, same order.
    case scrolls
    /// The page has no `CheinFormDockSlot`: the dock stays at the bottom, main button first, in its own scroll box no
    /// taller than `maxHeight` (dock padding included).
    case boxed(maxHeight: CGFloat)
}

/// The plain rule that decides what is pinned (QA-315). No SwiftUI state: tested in `CheinAppTests`.
public enum CheinFormDockRule {
    /// The pinned main button, with the dock's top and bottom padding, may take at most this share of the height
    /// the page can show (between the top bar and the keyboard or home indicator). Above it the whole dock scrolls.
    public static let pinnedShare: CGFloat = 0.3
    /// A boxed dock (page without a slot) may take at most this share of the visible height…
    public static let boxedShare: CGFloat = 0.4
    /// …but never less than one 44 pt tap target plus the dock padding.
    public static let boxedFloor: CGFloat = 44 + CheinFormMetrics.dockTop + CheinFormMetrics.dockBottom

    /// - Parameters:
    ///   - isAccessibilitySize: `DynamicTypeSize.isAccessibilitySize`. False → `.pinned`, always (nothing changes).
    ///   - hasSlot: the scrolling content has a `CheinFormDockSlot()` under this dock.
    ///   - canSplit: the system can pick single dock views (iOS 18 / macOS 15 `Group(subviews:)`).
    ///   - visibleHeight: the page's visible height now (shrinks while the keyboard is up); nil or ≤ 0 = not measured.
    ///   - mainHeight: the main button's measured height; nil = not measured yet (54 pt is assumed).
    public static func placement(
        isAccessibilitySize: Bool,
        hasSlot: Bool,
        canSplit: Bool,
        visibleHeight: CGFloat?,
        mainHeight: CGFloat?
    ) -> CheinFormDockPlacement {
        guard isAccessibilitySize else { return .pinned }
        let visible = visibleHeight.flatMap { $0 > 0 ? $0 : nil }
        guard hasSlot else {
            guard let visible else { return .boxed(maxHeight: .infinity) }
            return .boxed(maxHeight: max(boxedFloor, (visible * boxedShare).rounded(.down)))
        }
        guard canSplit else { return .scrolls }
        guard let visible else { return .mainPinned }
        let needed = (mainHeight ?? CheinFormMetrics.buttonHeight) + CheinFormMetrics.dockTop + CheinFormMetrics.dockBottom
        return needed <= visible * pinnedShare ? .mainPinned : .scrolls
    }

    /// Which dock view is the main button: the first `.main`, else the first view; nil for an empty dock.
    public static func mainIndex(_ roles: [CheinFormDockRole]) -> Int? {
        guard !roles.isEmpty else { return nil }
        return roles.firstIndex(of: .main) ?? 0
    }
}

/// Put this once at the end of a form's scrolling content (after the last field, inside the side margins). Below
/// accessibility sizes it draws nothing; at accessibility sizes it shows the dock views that are not pinned.
/// `CheinFormPage` and `CheinPermissionPriming` already have it.
public struct CheinFormDockSlot: View {
    @Environment(\.cheinFormDockSpill) private var spill

    public init() {}

    public var body: some View {
        spilled
            .preference(key: CheinFormDockSlotKey.self, value: spill != nil)
    }

    @ViewBuilder private var spilled: some View {
        switch spill?.placement {
        case .mainPinned?:
            column(spill?.rest)
        case .scrolls?:
            column(spill?.all)
        default:
            // Not EmptyView: the presence preference must reach the dock even when nothing spills.
            Color.clear.frame(height: 0).accessibilityHidden(true)
        }
    }

    private func column(_ views: AnyView?) -> some View {
        VStack(spacing: CheinFormMetrics.buttonGap) {
            views
        }
        .frame(maxWidth: .infinity)
        .padding(.top, CheinFormMetrics.dockTop)
    }
}

struct CheinFormDockSpill {
    let placement: CheinFormDockPlacement
    /// Every dock view but the main button (`.mainPinned`).
    let rest: AnyView
    /// The whole dock, main button measured (`.scrolls`).
    let all: AnyView
}

private struct CheinFormDockSpillKey: EnvironmentKey {
    static let defaultValue: CheinFormDockSpill? = nil
}

extension EnvironmentValues {
    var cheinFormDockSpill: CheinFormDockSpill? {
        get { self[CheinFormDockSpillKey.self] }
        set { self[CheinFormDockSpillKey.self] = newValue }
    }
}

private struct CheinFormDockSlotKey: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

private struct CheinFormDockMainHeightKey: PreferenceKey {
    static let defaultValue: CGFloat? = nil
    static func reduce(value: inout CGFloat?, nextValue: () -> CGFloat?) {
        if let next = nextValue() { value = max(value ?? 0, next) }
    }
}

@available(iOS 18.0, macOS 15.0, *)
private struct CheinFormDockRoleKey: ContainerValueKey {
    static let defaultValue: CheinFormDockRole = .other
}

@available(iOS 18.0, macOS 15.0, *)
extension ContainerValues {
    fileprivate var cheinFormDockRole: CheinFormDockRole {
        get { self[CheinFormDockRoleKey.self] }
        set { self[CheinFormDockRoleKey.self] = newValue }
    }
}

private struct CheinFormDockRoleTag: ViewModifier {
    let role: CheinFormDockRole

    @ViewBuilder func body(content: Content) -> some View {
        if #available(iOS 18.0, macOS 15.0, *) {
            content.containerValue(\.cheinFormDockRole, role)
        } else {
            content
        }
    }
}

private struct CheinFormDockMeasure: ViewModifier {
    func body(content: Content) -> some View {
        content.background {
            GeometryReader { proxy in
                Color.clear.preference(key: CheinFormDockMainHeightKey.self, value: proxy.size.height)
            }
        }
    }
}

private enum CheinFormDockPart { case main, rest, all }

/// One part of the dock. Splitting needs iOS 18 / macOS 15; before that only `.all` is ever asked for
/// (`canSplit` false → never `.mainPinned`), and `.main` falls back to the whole dock.
private struct CheinFormDockPartView<Dock: View>: View {
    let dock: Dock
    let part: CheinFormDockPart

    var body: some View {
        if #available(iOS 18.0, macOS 15.0, *) {
            CheinFormDockSplit(dock: dock, part: part)
        } else if part != .rest {
            dock
        }
    }
}

@available(iOS 18.0, macOS 15.0, *)
private struct CheinFormDockSplit<Dock: View>: View {
    let dock: Dock
    let part: CheinFormDockPart

    var body: some View {
        Group(subviews: dock) { subviews in
            let mainID = CheinFormDockRule.mainIndex(subviews.map { $0.containerValues.cheinFormDockRole }).map { subviews[$0].id }
            ForEach(subviews) { subview in
                if subview.id == mainID {
                    if part != .rest { subview.modifier(CheinFormDockMeasure()) }
                } else if part != .main {
                    subview
                }
            }
        }
    }
}

/// Proposes at most `maxHeight` to the boxed dock and takes the size it picks (a `frame(maxHeight:)` would always
/// grow to the cap, even for a short dock).
private struct CheinFormDockCap: Layout {
    let maxHeight: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let child = subviews.first else { return .zero }
        return child.sizeThatFits(ProposedViewSize(width: proposal.width, height: min(proposal.height ?? maxHeight, maxHeight)))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(width: bounds.width, height: bounds.height))
    }
}

private struct CheinFormDockCapModifier: ViewModifier {
    let maxHeight: CGFloat

    func body(content: Content) -> some View {
        CheinFormDockCap(maxHeight: maxHeight) { content }
    }
}

private struct CheinFormDockModifier<Dock: View>: ViewModifier {
    @Environment(\.dynamicTypeSize) private var typeSize
    let dock: Dock
    @State private var hasSlot = false
    @State private var visibleHeight: CGFloat?
    @State private var mainHeight: CGFloat?

    private var canSplit: Bool {
        if #available(iOS 18.0, macOS 15.0, *) { return true }
        return false
    }

    func body(content: Content) -> some View {
        let placement = CheinFormDockRule.placement(
            isAccessibilitySize: typeSize.isAccessibilitySize,
            hasSlot: hasSlot,
            canSplit: canSplit,
            visibleHeight: visibleHeight,
            mainHeight: mainHeight
        )
        content
            .environment(\.cheinFormDockSpill, CheinFormDockSpill(
                placement: placement,
                rest: AnyView(CheinFormDockPartView(dock: dock, part: .rest)),
                all: AnyView(CheinFormDockPartView(dock: dock, part: .all))
            ))
            .onPreferenceChange(CheinFormDockSlotKey.self) { hasSlot = $0 }
            // A slot belongs to the nearest dock only.
            .transformPreference(CheinFormDockSlotKey.self) { $0 = false }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                bar(placement)
            }
            .onPreferenceChange(CheinFormDockMainHeightKey.self) { height in
                if let height, height > 0 { mainHeight = height }
            }
            .transformPreference(CheinFormDockMainHeightKey.self) { $0 = nil }
            .background {
                // The height the page can show right now: shrinks while the keyboard is up.
                GeometryReader { proxy in
                    Color.clear
                        .onAppear { visibleHeight = proxy.size.height }
                        .onChange(of: proxy.size.height) { _, height in visibleHeight = height }
                }
                .accessibilityHidden(true)
            }
    }

    @ViewBuilder private func bar(_ placement: CheinFormDockPlacement) -> some View {
        switch placement {
        case .pinned:
            chrome { dock }
        case .mainPinned:
            chrome { CheinFormDockPartView(dock: dock, part: .main) }
        case .scrolls:
            EmptyView()
        case .boxed(let maxHeight):
            let inner = max(0, maxHeight - CheinFormMetrics.dockTop - CheinFormMetrics.dockBottom)
            chrome {
                ViewThatFits(in: .vertical) {
                    VStack(spacing: CheinFormMetrics.buttonGap) { dock }
                    ScrollView {
                        VStack(spacing: CheinFormMetrics.buttonGap) { dock }
                    }
                    .scrollBounceBehavior(.basedOnSize)
                }
                .modifier(CheinFormDockCapModifier(maxHeight: inner))
            }
        }
    }

    /// The dock's padding and fade, unchanged from before QA-315.
    private func chrome<Inner: View>(@ViewBuilder _ inner: () -> Inner) -> some View {
        VStack(spacing: CheinFormMetrics.buttonGap) {
            inner()
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinFormMetrics.dockTop)
        .padding(.bottom, CheinFormMetrics.dockBottom)
        .cheinBottomFade(overlapping: CheinFormMetrics.dockTop)
    }
}

// MARK: - Bottom bar fade

/// The soft edge above a bottom button bar (`.cta`: transparent into the page ground over the bar's top 36 pt, solid
/// below). Put it on the bar itself, after the bar's own padding, and place the bar with
/// `.safeAreaInset(edge: .bottom, spacing: 0)`: the fade band is part of the bar's layout, so the last content can
/// scroll fully above it and a focused field is kept above it too. The ground follows `cheinPalette` (merchant pages
/// fade into the light ground). Not hit-testable and not a VoiceOver element: taps on the band reach the content.
public enum CheinBottomFade {
    /// `.cta` gradient: `linear-gradient(transparent, var(--bg) 36%)` over a 100 pt bar.
    public static let height: CGFloat = 36

    /// The band the fade adds above a bar whose own top padding is `barTop`: the fade covers that padding first.
    public static func band(overlapping barTop: CGFloat) -> CGFloat {
        max(0, height - max(0, barTop))
    }
}

public extension View {
    /// The kit fade behind a bottom bar. `barTop` is the bar's own top padding (empty space the fade may cover).
    /// `overlaysContent`: for a bar that is a `VStack` sibling after its scroll view (not a safe-area inset), the band
    /// is drawn over the scroll view's last `band` points instead of taking room; that scroll content must end in at
    /// least `CheinBottomFade.band(overlapping:)` of padding so its last line can scroll clear of the fade.
    /// `ground`: nil follows `cheinPalette.ground`; a sheet drawn on another ground (the kit sheets on
    /// `CheinColor.surface`) passes that ground, so the fade does not show as a band of another colour.
    func cheinBottomFade(overlapping barTop: CGFloat = 0, overlaysContent: Bool = false, ground: Color? = nil) -> some View {
        modifier(CheinBottomFadeModifier(barTop: barTop, overlaysContent: overlaysContent, ground: ground))
    }
}

private struct CheinBottomFadeModifier: ViewModifier {
    @Environment(\.cheinPalette) private var palette
    let barTop: CGFloat
    let overlaysContent: Bool
    let ground: Color?

    func body(content: Content) -> some View {
        let band = CheinBottomFade.band(overlapping: barTop)
        let fill = ground ?? palette.ground
        content
            .padding(.top, band)
            .background {
                VStack(spacing: 0) {
                    LinearGradient(colors: [fill.opacity(0), fill], startPoint: .top, endPoint: .bottom)
                        .frame(height: CheinBottomFade.height)
                    fill
                }
                .ignoresSafeArea(edges: .bottom)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
            .padding(.top, overlaysContent ? -band : 0)
    }
}

// MARK: - Form page

/// The soft grey seal glow near the bottom of full-screen flows only (login, onboarding) — `.screen.fk-glow`.
public struct CheinFlowGlow: View {
    @Environment(\.cheinPalette) private var palette

    public init() {}

    public var body: some View {
        palette.ground
            .overlay(alignment: .bottom) {
                // radial-gradient(120% 46% at 50% 108%, seal .28 → 0 at 70%)
                EllipticalGradient(
                    colors: [palette.seal.opacity(0.28), palette.seal.opacity(0)],
                    center: UnitPoint(x: 0.5, y: 1.21),
                    startRadiusFraction: 0,
                    endRadiusFraction: 0.84
                )
                .containerRelativeFrame(.vertical) { height, _ in height * 0.38 }
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// Large left title, optional one-line grey subtitle (`.fk .lt` + `.fk-sub`).
public struct CheinFormHeader: View {
    @Environment(\.cheinPalette) private var palette
    private let title: String
    private let subtitle: String?

    public init(_ title: String, subtitle: String? = nil) {
        self.title = title
        self.subtitle = subtitle
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: CheinFormMetrics.titleToSubtitle) {
            Text(title)
                .font(.chein(.largeTitle, weight: .bold))
                .foregroundStyle(palette.textPrimary)
                .accessibilityAddTraits(.isHeader)
            if let subtitle, !subtitle.isEmpty {
                Text(subtitle)
                    .font(.chein(.subhead))
                    .foregroundStyle(palette.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// Small group title above a run of fields (`.fk-gt`).
public struct CheinFormGroupTitle: View {
    @Environment(\.cheinPalette) private var palette
    private let title: String

    public init(_ title: String) { self.title = title }

    public var body: some View {
        Text(title)
            .font(.chein(.footnote, weight: .semibold))
            .foregroundStyle(palette.textSecondary)
            .padding(.horizontal, CheinFormMetrics.fieldInset)
            .padding(.top, CheinFormMetrics.fieldGap)
            .padding(.bottom, -4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}

/// Info note card inside a form (`.fk-note`).
public struct CheinFormNote: View {
    @Environment(\.cheinPalette) private var palette
    private let text: String

    public init(_ text: String) { self.text = text }

    public var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "info.circle.fill")
                .foregroundStyle(palette.textTertiary)
                .accessibilityHidden(true)
            Text(text)
                .foregroundStyle(palette.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .font(.chein(.footnote))
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(palette.surface, in: CheinRadius.continuous(CheinRadius.card))
    }
}

/// Scrolling form page: header, fields 12 pt apart, docked actions. Use inside the page's NavigationStack so the
/// system back / help glass circles stay in the toolbar.
public struct CheinFormPage<Fields: View, Dock: View>: View {
    @Environment(\.cheinPalette) private var palette
    private let title: String
    private let subtitle: String?
    private let glow: Bool
    private let fields: Fields
    private let dock: Dock

    public init(
        _ title: String,
        subtitle: String? = nil,
        glow: Bool = false,
        @ViewBuilder fields: () -> Fields,
        @ViewBuilder dock: () -> Dock
    ) {
        self.title = title
        self.subtitle = subtitle
        self.glow = glow
        self.fields = fields()
        self.dock = dock()
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                CheinFormHeader(title, subtitle: subtitle)
                VStack(alignment: .leading, spacing: CheinFormMetrics.fieldGap) {
                    fields
                }
                .padding(.top, CheinFormMetrics.titleToFirstField)
                CheinFormDockSlot()
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, 2)
            .padding(.bottom, CheinSpace.side)
        }
        .scrollDismissesKeyboard(.interactively)
        .background {
            if glow { CheinFlowGlow() } else { palette.ground.ignoresSafeArea() }
        }
        .cheinFormDock { dock }
    }
}

extension CheinFormPage where Dock == EmptyView {
    public init(_ title: String, subtitle: String? = nil, glow: Bool = false, @ViewBuilder fields: () -> Fields) {
        self.init(title, subtitle: subtitle, glow: glow, fields: fields, dock: { EmptyView() })
    }
}

// MARK: - Confirm card (named exception: confirms the value being sent)

public struct CheinConfirmSpec: Sendable {
    public var title: String
    public var value: String
    public var badge: String?
    public var legal: String
    public var confirm: String
    public var back: String
    /// UI-test identifier on the confirm button.
    public var confirmID: String?

    public init(title: String, value: String, badge: String? = nil, legal: String, confirm: String, back: String, confirmID: String? = nil) {
        self.title = title
        self.value = value
        self.badge = badge
        self.legal = legal
        self.confirm = confirm
        self.back = back
        self.confirmID = confirmID
    }
}

extension View {
    /// Centred glass card over the dimmed page (`P.fk.confirm`): key value large, one legal line, white 确认 + grey 返回.
    public func cheinConfirmCard(isPresented: Binding<Bool>, spec: CheinConfirmSpec, onConfirm: @escaping () -> Void) -> some View {
        modifier(CheinConfirmCardModifier(isPresented: isPresented, spec: spec, onConfirm: onConfirm))
    }
}

private struct CheinConfirmCardModifier: ViewModifier {
    @Environment(\.cheinPalette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Binding var isPresented: Bool
    let spec: CheinConfirmSpec
    let onConfirm: () -> Void

    func body(content: Content) -> some View {
        content.overlay {
            ZStack {
                if isPresented {
                    Color.black.opacity(0.46)
                        .ignoresSafeArea()
                        .onTapGesture { isPresented = false }
                        .accessibilityHidden(true)
                        .transition(.opacity)
                    fittedCard
                        .transition(reduceMotion ? .opacity : .scale(scale: 0.92).combined(with: .opacity))
                }
            }
            .animation(CheinMotion.pop, value: isPresented)
        }
    }

    /// At the accessibility sizes the card may be taller than the page: then it scrolls.
    @ViewBuilder private var fittedCard: some View {
        if typeSize.isAccessibilitySize {
            ViewThatFits(in: .vertical) {
                card
                ScrollView { card }
            }
        } else {
            card
        }
    }

    private var card: some View {
        VStack(spacing: 10) {
            Text(spec.title)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(palette.textSecondary)
            CheinLargeText.line(typeSize, spacing: 10) {
                if let badge = spec.badge {
                    Text(badge)
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(palette.textSecondary)
                        .frame(minWidth: 28, minHeight: 28)
                        .background(palette.secondaryButton, in: typeSize.isAccessibilitySize ? AnyShape(Capsule()) : AnyShape(Circle()))
                }
                Text(spec.value)
                    .font(.chein(.title1, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(palette.textPrimary)
                    .minimumScaleFactor(0.6)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
            }
            .padding(.top, 4)
            .padding(.bottom, 2)
            Text(spec.legal)
                .font(.chein(.footnote))
                .foregroundStyle(palette.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.bottom, 8)
            CheinCapsuleButton(spec.confirm, haptic: .success) {
                isPresented = false
                onConfirm()
            }
            .accessibilityIdentifier(spec.confirmID ?? "form.confirm")
            CheinCapsuleButton(spec.back, kind: .secondary, haptic: .light) {
                isPresented = false
            }
        }
        .padding(.horizontal, 22)
        .padding(.top, 28)
        .padding(.bottom, 22)
        .background {
            let shape = CheinRadius.continuous(CheinRadius.confirmCard)
            if reduceTransparency {
                shape.fill(palette.surface)
            } else {
                shape.fill(.ultraThinMaterial)
                    .overlay(shape.fill(palette.glass))
                    .overlay(shape.strokeBorder(Color.white.opacity(0.14), lineWidth: 0.5))
            }
        }
        .shadow(color: .black.opacity(0.4), radius: 30, y: 20)
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }
}

// MARK: - Info sheet

extension View {
    /// Small bottom sheet (`P.fk.info`): title, one or two lines, one 知道了 button.
    public func cheinInfoSheet(isPresented: Binding<Bool>, title: String, message: String, button: String) -> some View {
        sheet(isPresented: isPresented) {
            CheinInfoSheetBody(title: title, message: message, button: button)
        }
    }
}

private struct CheinInfoSheetBody: View {
    @Environment(\.cheinPalette) private var palette
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    let title: String
    let message: String
    let button: String
    @State private var height: CGFloat = 240

    var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                // The words may be taller than the screen; the button stays within reach.
                ScrollView { content }.scrollBounceBehavior(.basedOnSize)
            } else {
                content
            }
        }
        .presentationDetents([.height(height)])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(CheinRadius.sheet)
        .presentationBackground(palette.surface)
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(palette.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Text(message)
                .font(.chein(.subhead))
                .foregroundStyle(palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 10)
            CheinCapsuleButton(button, haptic: .light) { dismiss() }
        }
        .padding(.horizontal, 22)
        .padding(.top, 28)
        .padding(.bottom, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
    }
}

// MARK: - Permission priming

/// Full-screen priming before a system permission prompt (`P.fk.priming`): illustration, title, one line,
/// 开启 (opens the system prompt) / 暂不.
public struct CheinPermissionPriming: View {
    @Environment(\.cheinPalette) private var palette
    private let systemImage: String
    private let title: String
    private let message: String
    private let allow: String
    private let later: String
    private let onAllow: () -> Void
    private let onLater: () -> Void
    @ScaledMetric(relativeTo: .largeTitle) private var art: CGFloat = 168

    public init(systemImage: String, title: String, message: String, allow: String, later: String, onAllow: @escaping () -> Void, onLater: @escaping () -> Void) {
        self.systemImage = systemImage
        self.title = title
        self.message = message
        self.allow = allow
        self.later = later
        self.onAllow = onAllow
        self.onLater = onLater
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                CheinRadius.continuous(44)
                    .fill(
                        RadialGradient(
                            colors: [palette.side == .player ? palette.strong : palette.raised, palette.surface],
                            center: UnitPoint(x: 0.5, y: 0.3),
                            startRadius: 0,
                            endRadius: art * 0.8
                        )
                    )
                    .frame(width: art, height: art)
                    .overlay {
                        Image(systemName: systemImage)
                            .font(.system(.largeTitle).weight(.semibold))
                            .imageScale(.large)
                            .scaleEffect(1.5)
                            .foregroundStyle(palette.accent)
                    }
                    .padding(.top, 60)
                    .padding(.bottom, 28)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.chein(.title1, weight: .bold))
                    .foregroundStyle(palette.textPrimary)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                Text(message)
                    .font(.chein(.body))
                    .foregroundStyle(palette.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.top, 10)
                    .frame(maxWidth: 320)
                CheinFormDockSlot()
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, CheinSpace.side)
        }
        .background(CheinFlowGlow())
        .cheinFormDock {
            CheinCapsuleButton(allow, haptic: .medium, action: onAllow)
            CheinCapsuleButton(later, kind: .secondary, haptic: .light, action: onLater)
        }
    }
}

// MARK: - Consent page

public struct CheinConsentItem: Identifiable, Sendable {
    public let id: String
    public let systemImage: String
    public let tint: Color
    public let title: String
    public let body: String

    public init(id: String? = nil, systemImage: String, tint: Color, title: String, body: String) {
        self.id = id ?? title
        self.systemImage = systemImage
        self.tint = tint
        self.title = title
        self.body = body
    }
}

public struct CheinConsentDocument: Identifiable, Sendable {
    public let id: String
    public let title: String

    public init(id: String, title: String) {
        self.id = id
        self.title = title
    }
}

/// Consent page (`P.fk.consent`): one grouped card of icon + title + body items, a grouped list of document rows with
/// chevrons, one legal line above the bottom primary 同意并继续.
public struct CheinConsentPage: View {
    @Environment(\.cheinPalette) private var palette
    private let title: String
    private let subtitle: String?
    private let items: [CheinConsentItem]
    private let documents: [CheinConsentDocument]
    private let legal: String
    private let agree: String
    private let decline: String?
    private let isLoading: Bool
    private let onDocument: (CheinConsentDocument) -> Void
    private let onAgree: () -> Void
    private let onDecline: (() -> Void)?

    public init(
        title: String,
        subtitle: String? = nil,
        items: [CheinConsentItem],
        documents: [CheinConsentDocument],
        legal: String,
        agree: String,
        decline: String? = nil,
        isLoading: Bool = false,
        onDocument: @escaping (CheinConsentDocument) -> Void,
        onAgree: @escaping () -> Void,
        onDecline: (() -> Void)? = nil
    ) {
        self.title = title
        self.subtitle = subtitle
        self.items = items
        self.documents = documents
        self.legal = legal
        self.agree = agree
        self.decline = decline
        self.isLoading = isLoading
        self.onDocument = onDocument
        self.onAgree = onAgree
        self.onDecline = onDecline
    }

    public var body: some View {
        CheinFormPage(title, subtitle: subtitle) {
            VStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    HStack(alignment: .top, spacing: 14) {
                        Image(systemName: item.systemImage)
                            .font(.chein(.subhead, weight: .semibold))
                            .cheinBarText()
                            .foregroundStyle(Color.white)
                            .frame(width: 30, height: 30)
                            .background(item.tint, in: CheinRadius.continuous(CheinRadius.xs))
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(item.title)
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(palette.textPrimary)
                            Text(item.body)
                                .font(.chein(.subhead))
                                .foregroundStyle(palette.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 16)
                    .overlay(alignment: .top) {
                        if index > 0 { Rectangle().fill(palette.separator).frame(height: 0.5).padding(.leading, 62) }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .background(palette.surface, in: CheinRadius.continuous(CheinRadius.card))
            if !documents.isEmpty {
                VStack(spacing: 0) {
                    ForEach(Array(documents.enumerated()), id: \.element.id) { index, document in
                        Button {
                            onDocument(document)
                        } label: {
                            HStack(spacing: 12) {
                                Text(document.title)
                                    .font(.chein(.body))
                                    .foregroundStyle(palette.textPrimary)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                Image(systemName: "chevron.right")
                                    .font(.chein(.footnote, weight: .semibold))
                                    .foregroundStyle(palette.textTertiary)
                                    .accessibilityHidden(true)
                            }
                            .padding(.horizontal, 18)
                            .frame(minHeight: 52)
                            .contentShape(Rectangle())
                            .overlay(alignment: .top) {
                                if index > 0 { Rectangle().fill(palette.separator).frame(height: 0.5).padding(.leading, 18) }
                            }
                        }
                        .buttonStyle(CheinRowPressStyle())
                    }
                }
                .background(palette.surface, in: CheinRadius.continuous(CheinRadius.card))
                .clipShape(CheinRadius.continuous(CheinRadius.card))
            }
        } dock: {
            CheinLegalLine(legal)
            CheinCapsuleButton(agree, isLoading: isLoading, haptic: .success, action: onAgree)
            if let decline, let onDecline {
                CheinCapsuleButton(decline, kind: .secondary, haptic: .light, action: onDecline)
            }
        }
    }
}

// MARK: - Previews (sample data only here)

#if DEBUG
private struct CheinFormKitPreview: View {
    @State private var phone = "138 0000 0000"
    @State private var name = ""
    @State private var note = "周末下午可以"
    @State private var code = "1234"
    @State private var year = ""
    @State private var month = ""
    @State private var day = ""
    @State private var city: CheinPickerOption?
    @State private var picking = false
    @State private var confirming = false
    @State private var info = false
    @State private var kind = 0
    @State private var reminders = true

    var body: some View {
        NavigationStack {
            CheinFormPage("表单组件", subtitle: "Revolut 模式 · 我们的样式") {
                CheinTextField("手机号", text: $phone, helper: "我们会发送 6 位验证码", rule: .mobile, prefix: "+86", keyboard: .phone)
                CheinTextField("姓名", text: $name, helper: "选填", limit: 20)
                CheinTextField("备注", text: $note, limit: 50, multiline: true)
                CheinTextField("邀请码", text: .constant("AB"), rule: CheinFieldRule(minLength: 3), error: "至少 3 个字符")
                CheinPickerField("城市", value: city?.title, code: city?.code) { picking = true }
                CheinDateFields(year: $year, month: $month, day: $day, helper: "用于确认年龄")
                CheinSegmentedChoice("抬头类型", selection: $kind, options: [(0, "个人"), (1, "单位")])
                CheinToggleField("活动提醒", subtitle: "开始前 1 小时", isOn: $reminders)
                CheinOneTimeCode(code: $code)
                CheinResendRow(hint: "没有收到？", seconds: 57) {}
                CheinFormNote("提交后 1–3 个工作日内处理。")
            } dock: {
                CheinCapsuleButton("继续") { confirming = true }
                CheinCapsuleButton("说明", kind: .secondary) { info = true }
            }
            .sheet(isPresented: $picking) {
                CheinSearchSheet(
                    title: "城市",
                    options: [CheinPickerOption(title: "上海", code: "021"), CheinPickerOption(title: "北京", code: "010"), CheinPickerOption(title: "杭州", code: "0571")],
                    selectedID: city?.id
                ) { city = $0 }
            }
            .cheinConfirmCard(isPresented: $confirming, spec: CheinConfirmSpec(title: "确认手机号", value: "138 0000 0000", badge: "+86", legal: "验证码将发送到这个号码。", confirm: "确认", back: "返回")) {}
            .cheinInfoSheet(isPresented: $info, title: "为什么需要验证", message: "我们用验证码确认这个号码属于你。", button: "知道了")
        }
    }
}

#Preview("Form kit · player") {
    CheinFormKitPreview()
        .preferredColorScheme(.dark)
}

#Preview("Form kit · merchant") {
    CheinFormKitPreview()
        .cheinMerchantSide()
}

#Preview("Priming") {
    CheinPermissionPriming(systemImage: "bell.fill", title: "开启通知", message: "活动开始、队友集合和票券变动时提醒你。", allow: "开启通知", later: "暂不", onAllow: {}, onLater: {})
        .preferredColorScheme(.dark)
}

#Preview("Consent") {
    NavigationStack {
        CheinConsentPage(
            title: "开始之前",
            subtitle: "请阅读并同意以下内容",
            items: [
                CheinConsentItem(systemImage: "location.fill", tint: CheinPalette.player.seal, title: "位置", body: "漫游和打卡时使用你的位置。"),
                CheinConsentItem(systemImage: "shield.fill", tint: CheinPalette.player.strong, title: "隐私", body: "我们只保存完成活动需要的信息。")
            ],
            documents: [CheinConsentDocument(id: "terms", title: "用户协议"), CheinConsentDocument(id: "privacy", title: "隐私政策")],
            legal: "点击“同意并继续”即表示你已阅读并同意上述文件。",
            agree: "同意并继续",
            onDocument: { _ in },
            onAgree: {}
        )
    }
    .preferredColorScheme(.dark)
}
#endif

extension Text {
    /// A field prompt in the palette's placeholder colour (`--ph`, 4.5:1 or more on the field): pass it as `prompt:` to
    /// a lane `TextField`, whose own placeholder is the system's fainter grey. Merchant pages pass `.merchant`.
    /// A `TextEditor` has no prompt: draw this text over it while it is empty.
    public static func cheinPrompt(_ text: String, palette: CheinPalette = .player) -> Text {
        Text(verbatim: text).foregroundStyle(palette.placeholder)
    }
}
