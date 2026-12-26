import SwiftUI
#if os(iOS)
import UIKit.UIGestureRecognizerSubclass
#endif

public struct CheinButton: View {
    public enum Kind {
        case primary
        case secondary
    }

    private let title: String
    private let kind: Kind
    private let isEnabled: Bool
    private let isFitted: Bool
    private let disabledReason: String?
    private let haptic: CheinHaptic
    private let identifier: String?
    private let action: () -> Void
    @State private var taps = 0

    /// `fitted`: a capsule as wide as its title plus its sides (`.state-box .btn{width:auto}`), for one action in the
    /// middle of a card. Never `.fixedSize()` on the full-width button: its title has no sides of its own.
    public init(
        _ title: String,
        kind: Kind = .primary,
        enabled: Bool = true,
        fitted: Bool = false,
        disabledReason: String? = nil,
        haptic: CheinHaptic = .medium,
        identifier: String? = nil,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.kind = kind
        self.isEnabled = enabled
        self.isFitted = fitted
        self.disabledReason = disabledReason
        self.haptic = haptic
        self.identifier = identifier
        self.action = action
    }

    public var body: some View {
        VStack(spacing: 6) {
            Button(action: {
                taps += 1
                action()
            }) {
                Text(title)
                    .font(.chein(.body, weight: .semibold))
                    // A title of two lines (large text sizes) stays centred.
                    .multilineTextAlignment(.center)
                    .modifier(CheinCapsuleInset(base: isFitted ? CheinSpace.side + 6 : 0))
                    .frame(maxWidth: isFitted ? nil : .infinity, minHeight: CheinSpace.cta)
            }
            .buttonStyle(CheinButtonPressStyle(kind: kind))
            .disabled(!isEnabled)
            .cheinHaptic(haptic, trigger: taps)
            .modifier(CheinOptionalIdentifier(identifier: identifier))

            if !isEnabled, let disabledReason, !disabledReason.isEmpty {
                Text(disabledReason)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}

extension CheinButton {
    /// A CheinButton that opens the system share sheet at once (`CheinShareNow`): for a 分享 whose own sheet would hold
    /// only 分享到… and 复制链接. `shareTitle`, `text` and `link` are what is shared.
    public static func share(_ title: String, kind: Kind = .primary, shareTitle: String, text: String, link: String?) -> some View {
        CheinShareNow(title: shareTitle, text: text, link: link) {
            Text(title)
                .font(.chein(.body, weight: .semibold))
                .multilineTextAlignment(.center)
                .modifier(CheinCapsuleInset())
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
        }
        .buttonStyle(CheinButtonPressStyle(kind: kind))
    }
}

private struct CheinOptionalIdentifier: ViewModifier {
    var identifier: String?

    func body(content: Content) -> some View {
        if let identifier, !identifier.isEmpty {
            content.accessibilityIdentifier(identifier)
        } else {
            content
        }
    }
}

extension CheinButton {
    /// A disabled CheinButton (capsule and title together, after `.compositingGroup()`) is drawn at this opacity. The
    /// approved HTML dims the finished button (`button:disabled{opacity:.38}` on its lighter ground); on the black
    /// player ground 0.38 left the label at 3.4:1, so the app uses 0.46 (4.6:1, the same grey the HTML shows).
    /// No other fill or colour. test_disabled_button_composited.py keeps the group in front of every use.
    public static let disabledOpacity: Double = 0.46
    /// The press dim of an enabled CheinButton (unchanged).
    public static let pressedOpacity: Double = 0.72

    /// The whole button's opacity: 1 at rest, the style's press dim while pressed, `disabledOpacity` when disabled.
    /// Every kit button style draws its disabled look through this (U10: one rule for every button).
    public static func capsuleOpacity(isEnabled: Bool, isPressed: Bool, pressed: Double = pressedOpacity) -> Double {
        guard isEnabled else { return disabledOpacity }
        return isPressed ? pressed : 1
    }
}

/// The kit's disabled look for a button style that has no state of its own: the whole button at
/// `CheinButton.disabledOpacity` when disabled, nothing at all when enabled. A custom ButtonStyle is not dimmed by
/// the system, so each kit capsule / circle style ends its body with this.
struct CheinDisabledLook: ViewModifier {
    @Environment(\.isEnabled) private var isEnabled

    func body(content: Content) -> some View {
        content.compositingGroup().opacity(CheinButton.capsuleOpacity(isEnabled: isEnabled, isPressed: false))
    }
}

private struct CheinButtonPressStyle: ButtonStyle {
    let kind: CheinButton.Kind

    func makeBody(configuration: Configuration) -> some View {
        // A custom ButtonStyle is not dimmed by the system: the body reads `isEnabled` itself.
        CheinButtonPressBody(label: configuration.label, isPressed: configuration.isPressed, kind: kind)
    }
}

private struct CheinButtonPressBody: View {
    let label: ButtonStyleConfiguration.Label
    let isPressed: Bool
    let kind: CheinButton.Kind

    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        label
            .foregroundStyle(kind == .primary ? CheinColor.primaryText : CheinColor.textPrimary)
            .background(kind == .primary ? CheinColor.primaryFill : CheinColor.raised)
            .clipShape(Capsule())
            .compositingGroup()
            .opacity(CheinButton.capsuleOpacity(isEnabled: isEnabled, isPressed: isPressed))
            .modifier(CheinPressScale(isPressed: isPressed, scale: 0.98, dims: false))
            .animation(CheinMotion.press, value: isPressed)
    }
}

extension EnvironmentValues {
    /// True where the navigation bar shows the system back for this page (NATIVE-RULES R1); `CheinBackButton` then draws nothing.
    @Entry public var cheinSystemBack: Bool = false
}

public struct CheinBackButton: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinSystemBack) private var systemBack
    /// U10d: the chevron takes the page's ink (white on the player side, black on a merchant page).
    @Environment(\.cheinPalette) private var palette
    private let action: () -> Void
    @State private var taps = 0

    public init(action: @escaping () -> Void) {
        self.action = action
    }

    public var body: some View {
        if !systemBack { button }
    }

    private var button: some View {
        Button(action: {
            taps += 1
            action()
        }) {
            Image(systemName: "chevron.left")
                .font(.chein(.body, weight: .semibold))
                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(palette.textPrimary)
        #if os(iOS)
        .accessibilityShowsLargeContentViewer()
        #endif
        .accessibilityLabel(Text(CheinCopy(zh: "返回", en: "Back").text(lang)))
        .accessibilityIdentifier("nav.back")
        .cheinHaptic(.selection, trigger: taps)
    }
}

public struct CheinGlassClose: View {
    @Environment(\.cheinLang) private var lang
    private let action: () -> Void
    @State private var taps = 0

    public init(action: @escaping () -> Void) {
        self.action = action
    }

    public var body: some View {
        Button(action: {
            taps += 1
            action()
        }) {
            Image(systemName: "xmark")
                .font(.system(size: 15, weight: .bold))
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(CheinColor.textPrimary)
        .background(.ultraThinMaterial, in: Circle())
        .accessibilityLabel(Text(CheinCopy(zh: "关闭", en: "Close").text(lang)))
        .cheinHaptic(.light, trigger: taps)
    }
}

public struct CheinRow: View {
    private let title: String
    private let subtitle: String?
    private let value: String?
    private let action: (() -> Void)?
    @Environment(\.dynamicTypeSize) private var typeSize

    public init(_ title: String, subtitle: String? = nil, value: String? = nil, action: (() -> Void)? = nil) {
        self.title = title
        self.subtitle = subtitle
        self.value = value
        self.action = action
    }

    public var body: some View {
        if let action {
            Button(action: action) { row }
                .buttonStyle(.plain)
        } else {
            // Nothing to press: the disabled button only draws its shade, VoiceOver reads one plain text, not "dimmed".
            Button(action: {}) { row }
                .buttonStyle(.plain)
                .disabled(true)
                .accessibilityRepresentation { row.accessibilityElement(children: .combine) }
        }
    }

    private var row: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                if let subtitle {
                    Text(subtitle)
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                }
                // Beside the title there is no room for a value at accessibility sizes.
                if typeSize.isAccessibilitySize { valueText }
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: typeSize.isAccessibilitySize ? .infinity : nil, alignment: .leading)
            if !typeSize.isAccessibilitySize {
                Spacer(minLength: 8)
                valueText
            }
            if action != nil {
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
                    .accessibilityHidden(true)
            }
        }
        .frame(minHeight: CheinSpace.rowHeight)
        .padding(.horizontal, CheinSpace.side)
        .contentShape(Rectangle())
    }

    @ViewBuilder private var valueText: some View {
        if let value {
            Text(value)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
        }
    }
}

public struct CheinField: View {
    private let title: String
    @Binding private var text: String

    public init(_ title: String, text: Binding<String>) {
        self.title = title
        self._text = text
    }

    /// The shared kit field (capsule, floating label, ⓧ clear) — one field look app-wide.
    public var body: some View {
        CheinTextField(title, text: $text)
    }
}

public struct CheinFormConfirm: View {
    @Environment(\.cheinLang) private var lang
    private let isComplete: Bool
    private let missing: String
    private let actionLabel: String?
    private let action: () -> Void
    @State private var note: String?
    @State private var taps = 0

    public init(isComplete: Bool, missing: String, actionLabel: String? = nil, action: @escaping () -> Void) {
        self.isComplete = isComplete
        self.missing = missing
        self.actionLabel = actionLabel
        self.action = action
    }

    public var body: some View {
        VStack(spacing: 8) {
            Button(action: {
                taps += 1
                if isComplete {
                    note = nil
                    action()
                } else {
                    note = missing
                }
            }) {
                Image(systemName: "checkmark")
                    .font(.system(size: 17, weight: .bold))
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            // U10: accent is white on the player side, so the check on it is `primaryText` (black), not white.
            .foregroundStyle(CheinColor.primaryText)
            .background(CheinColor.accent, in: Circle())
            .opacity(isComplete ? 1 : 0.35)
            .cheinHaptic(isComplete ? .success : .warning, trigger: taps)
            .accessibilityLabel(Text(actionLabel ?? CheinCopy(zh: "确认", en: "Confirm").text(lang)))

            if let note {
                Text(note)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
            }
        }
    }
}

public struct CheinChip: View {
    private let title: String
    private let isOn: Bool
    private let action: () -> Void

    public init(_ title: String, isOn: Bool, action: @escaping () -> Void) {
        self.title = title
        self.isOn = isOn
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Text(title)
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(isOn ? CheinColor.primaryText : CheinColor.textPrimary)
                .padding(.horizontal, 14)
                .frame(minHeight: CheinHit.minimum)
                .background(isOn ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

public struct CheinThreadPost: View {
    private let name: String
    private let bodyText: String
    private let meta: String

    public init(name: String, body: String, meta: String) {
        self.name = name
        self.bodyText = body
        self.meta = meta
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(name)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
            Text(bodyText)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text(meta)
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
    }
}

public struct CheinMiniPlayer: View {
    private let title: String
    private let chapter: String

    public init(title: String, chapter: String) {
        self.title = title
        self.chapter = chapter
    }

    public var body: some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(CheinColor.secondaryFill)
                .frame(width: 42, height: 42)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .lineLimit(1)
                Text(chapter)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .frame(height: 56)
        .background(.ultraThinMaterial, in: Capsule())
    }
}

public enum CheinTab: String, CaseIterable, Identifiable, Sendable {
    case home
    case roam
    case clubs
    case posts

    public var id: String { rawValue }

    public var title: CheinCopy {
        switch self {
        case .home: CheinCopy(zh: "首页", en: "Home")
        case .roam: CheinCopy(zh: "漫游", en: "Roam")
        case .clubs: CheinCopy(zh: "俱乐部", en: "Clubs")
        case .posts: CheinCopy(zh: "帖文", en: "Posts")
        }
    }
}

public struct CheinDock: View {
    @Binding private var selection: CheinTab
    private let lang: CheinLang
    @State private var taps = 0

    public init(selection: Binding<CheinTab>, lang: CheinLang) {
        self._selection = selection
        self.lang = lang
    }

    public var body: some View {
        HStack(spacing: 0) {
            ForEach(CheinTab.allCases) { tab in
                Button(action: {
                    selection = tab
                    taps += 1
                }) {
                    Text(tab.title.text(lang))
                        .font(.chein(.caption, weight: selection == tab ? .bold : .medium))
                        .foregroundStyle(selection == tab ? CheinColor.textPrimary : CheinColor.textSecondary)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 8)
        .background(.ultraThinMaterial, in: Capsule())
        .cheinHaptic(.selection, trigger: taps)
    }
}

#Preview("Button") {
    VStack(spacing: 16) {
        CheinButton("继续") {}
        CheinButton("报名已截止", enabled: false, disabledReason: "这一场已经停止报名") {}
        CheinFormConfirm(isComplete: false, missing: "还差昵称") {}
    }
    .padding()
    .cheinGround(.content)
}

#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

public extension View {
    func cheinWithdrawalContact(isPresented: Binding<Bool>) -> some View {
        modifier(CheinWithdrawalContact(isPresented: isPresented))
    }
}

private struct CheinWithdrawalContact: ViewModifier {
    @Environment(\.cheinLang) private var lang
    @Binding var isPresented: Bool
    func body(content: Content) -> some View {
        var raw = Bundle.main.infoDictionary?["CheinSupportWeChat"] as? String
        #if DEBUG
        raw = raw ?? ProcessInfo.processInfo.environment["CHEIN_SUPPORT_WECHAT"]
        #endif
        let id = raw?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let valid = id.wholeMatch(of: #/[A-Za-z0-9_-]+/#) != nil &&
            id.lowercased().wholeMatch(of: #/x+|[-_]+|.*placeholder.*|todo|tbd|null|none|change_?me|replace_?.*|your_.*|chein_?support_?wechat/#) == nil
        return content.alert(CheinCopy(zh: "平台客服微信号", en: "Chein support WeChat ID").text(lang), isPresented: $isPresented) {
            Button(CheinCopy(zh: "返回", en: "Back").text(lang), role: .cancel) {}
            Button(CheinCopy(zh: "复制", en: "Copy").text(lang)) {
                guard valid else { return }
                #if os(iOS)
                UIPasteboard.general.string = id
                #elseif os(macOS)
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(id, forType: .string)
                #endif
            }.disabled(!valid)
        } message: {
            Text(verbatim: valid ? id : CheinCopy(zh: "客服微信号暂不可用", en: "Support WeChat ID is unavailable right now").text(lang))
        }
    }
}

public extension View {
    /// Yield vertical movement before the row competes with its enclosing scroll view.
    func cheinRowSwipe(changed: @escaping (CGSize) -> Void, ended: @escaping (Bool) -> Void) -> some View {
        modifier(CheinRowSwipe(changed: changed, ended: ended))
    }
}

private struct CheinRowSwipe: ViewModifier {
    let changed: (CGSize) -> Void
    let ended: (Bool) -> Void
    @GestureState private var tracking = false

    func body(content: Content) -> some View {
#if os(iOS)
        if #available(iOS 18.0, *) {
            content.gesture(Pan(changed: changed, ended: ended))
        } else {
            legacy(content)
        }
#else
        legacy(content)
#endif
    }

    private func legacy(_ content: Content) -> some View {
        content.simultaneousGesture(
            DragGesture(minimumDistance: 10, coordinateSpace: .global)
                .updating($tracking) { _, active, _ in active = true }
                .onChanged { changed($0.translation) }
                .onEnded { _ in ended(false) }
        )
        .onChange(of: tracking) { _, active in
            if !active { ended(true) }
        }
    }

#if os(iOS)
    @available(iOS 18.0, *)
    private struct Pan: UIGestureRecognizerRepresentable {
        let changed: (CGSize) -> Void
        let ended: (Bool) -> Void

        final class Recognizer: UIGestureRecognizer {
            private var origin = CGPoint.zero
            private(set) var delta = CGSize.zero

            override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
                guard numberOfTouches == 1, let touch = touches.first else {
                    state = state == .possible ? .failed : .cancelled
                    return
                }
                origin = touch.location(in: nil)
                delta = .zero
            }

            override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
                guard let point = touches.first?.location(in: nil) else { return }
                let dx = point.x - origin.x
                let dy = point.y - origin.y
                delta = CGSize(width: dx, height: dy)
                if state == .possible {
                    guard max(abs(dx), abs(dy)) > 10 else { return }
                    guard abs(dx) > abs(dy) * 1.3 else {
                        state = .failed
                        return
                    }
                    state = .began
                } else {
                    state = .changed
                }
            }

            override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
                state = state == .possible ? .failed : .ended
            }

            override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
                state = state == .possible ? .failed : .cancelled
            }
        }

        func makeUIGestureRecognizer(context: Context) -> Recognizer {
            Recognizer(target: nil, action: nil)
        }

        func handleUIGestureRecognizerAction(_ recognizer: Recognizer, context: Context) {
            switch recognizer.state {
            case .began, .changed: changed(recognizer.delta)
            case .ended: ended(false)
            case .cancelled: ended(true)
            default: break
            }
        }
    }
#endif
}
