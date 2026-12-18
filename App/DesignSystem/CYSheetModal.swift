import SwiftUI

/// Bottom-sheet detents. Native iOS restyle r1: `half` and `full` are the system `.medium` / `.large` detents;
/// `peek` (30%) stays a fraction because the system has no smaller standard detent.
public enum CYSheetDetent: Sendable, Hashable {
    case peek
    case half
    case full

    public var presentationDetent: PresentationDetent {
        switch self {
        case .peek: return .fraction(0.30)
        case .half: return .medium
        case .full: return .large
        }
    }
}

/// Sheet content container, pre-G11 name. It sits in the native sheet like `CYSheet` and still shows a ✕ when
/// given `onClose` (its call sites rely on it); new code uses `CYSheet`, which has none.
public struct CYSheetContainer<Content: View>: View {
    private let title: String?
    private let closeIdentifier: String?
    private let onClose: (() -> Void)?
    private let content: Content

    @Environment(\.cyPalette) private var palette
    @Environment(\.dismiss) private var dismiss

    public init(
        title: String? = nil,
        closeIdentifier: String? = nil,
        onClose: (() -> Void)? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.closeIdentifier = closeIdentifier
        self.onClose = onClose
        self.content = content()
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Room for the system drag indicator.
            Color.clear
                .frame(height: CYSpacing.xl)
                .accessibilityHidden(true)

            if title != nil || onClose != nil {
                HStack(spacing: CYSpacing.md) {
                    if let title {
                        Text(verbatim: title)
                            .cyText(.sheetTitle)
                            .foregroundStyle(palette.textPrimary)
                            .accessibilityAddTraits(.isHeader)
                            .pageTemplateReadingOrder(2)
                    }
                    Spacer(minLength: CYSpacing.sm)
                    if let onClose {
                        CYPopCloseButton(action: onClose)
                            .modifier(CYOptionalAccessibilityIdentifier(identifier: closeIdentifier))
                        .pageTemplateControl(label: Text("action.close"), traits: .isButton)
                        .pageTemplateReadingOrder(1)
                    }
                }
                .padding(.horizontal, CYSpacing.lg)
                .padding(.bottom, CYSpacing.md)
            }

            content
                .padding(.horizontal, CYSpacing.lg)
                .padding(.bottom, CYSpacing.lg)
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        // Native first (§7): the system sheet (Liquid Glass on iOS 26), or the look surface in theme play.
        .cyNativeSheetSurface()
    }
}

/// Domain-styled sheet presentation: system detents (`.medium` / `.large`), visible drag indicator, system corners and
/// background in the role appearance (native-ios-r1 §3.4).
public extension View {
    func cyDomainSheet(
        detents: [CYSheetDetent] = [.half, .full],
        selection: Binding<PresentationDetent>? = nil
    ) -> some View {
        let mapped = Set(detents.map(\.presentationDetent))
        return self
            .modifier(CYDomainSheetDetentsModifier(detents: mapped, selection: selection))
            .presentationDragIndicator(.visible)
            .roleThemedPresentation()
    }
}

public extension View {
    /// The one sheet chrome (native restyle r1, spec §3.4). Apply to the sheet's root (usually a `NavigationStack`
    /// with an inline title and 取消 / 完成 toolbar items): system detents, visible drag indicator, system corners and
    /// background in the role's appearance.
    func cySheet(
        detents: Set<PresentationDetent> = [.medium, .large],
        selection: Binding<PresentationDetent>? = nil
    ) -> some View {
        modifier(CYDomainSheetDetentsModifier(detents: detents, selection: selection))
            .presentationDragIndicator(.visible)
            .roleThemedPresentation()
    }
}

private struct CYDomainSheetDetentsModifier: ViewModifier {
    let detents: Set<PresentationDetent>
    let selection: Binding<PresentationDetent>?

    @ViewBuilder
    func body(content: Content) -> some View {
        if let selection {
            content.presentationDetents(detents, selection: selection)
        } else {
            content.presentationDetents(detents)
        }
    }
}

public enum CYSheetModalTokens {
    public struct SheetResolved {
        public let background: Color
        public let handle: Color
        public let title: Color
        public let card: Color
        public let divider: Color
    }

    public struct ModalResolved {
        public let overlay: Color
        public let panel: Color
        public let consequenceBackground: Color
        public let consequenceIcon: Color
        public let confirmVariant: CYButtonVariant
        public let shadow: Color
    }

    static func sheet(in palette: CYDomainPalette) -> SheetResolved {
        SheetResolved(
            background: palette.sheetGlass,
            handle: palette.sheetHandle,
            title: palette.textPrimary,
            card: palette.sheetCard,
            divider: palette.borderSubtle
        )
    }

    static func optionRowForeground(isDanger: Bool, in palette: CYDomainPalette) -> Color {
        isDanger ? palette.danger : palette.textPrimary
    }

    static func modal(isDestructive: Bool, in palette: CYDomainPalette) -> ModalResolved {
        ModalResolved(
            overlay: palette.overlay,
            panel: palette.modalPanel,
            consequenceBackground: palette.sheetCard,
            consequenceIcon: isDestructive ? palette.danger : palette.textSecondary,
            confirmVariant: isDestructive ? .danger : .primary,
            shadow: palette.floatShadowColor
        )
    }
}

/// Returns a raw accessibility identifier without altering its value.
public func cyAccessibilityID(id: String) -> String { id }

/// Option row item for `CYOptionSheet` (`56pt` tall row, 0.5pt divider, radio/check/danger).
public struct CYOptionSheetItem<ID: Hashable>: Identifiable {
    public let id: ID
    public let title: String
    public let subtitle: String?
    public let systemImage: String?
    public let isDanger: Bool
    public let identifier: String?

    public init(
        id: ID,
        title: String,
        subtitle: String? = nil,
        systemImage: String? = nil,
        isDanger: Bool = false,
        identifier: String? = nil
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.systemImage = systemImage
        self.isDanger = isDanger
        self.identifier = identifier
    }
}

private struct CYOptionDialogBindingKey: EnvironmentKey {
    static let defaultValue: Binding<Bool>? = nil
}

extension EnvironmentValues {
    /// Set by `cyOptionSheetDialog`: an option sheet below draws as the system action sheet bound to it.
    var cyOptionDialogBinding: Binding<Bool>? {
        get { self[CYOptionDialogBindingKey.self] }
        set { self[CYOptionDialogBindingKey.self] = newValue }
    }
}

extension View {
    /// A–F rule: a list of choices is the system action sheet (`confirmationDialog`). Drop-in for `.cySheet` around a
    /// `CYOptionSheet` / `MemberOptionSheet`: the content stays in the hierarchy (so it reads the locale) and its
    /// option sheet renders as `confirmationDialog`.
    func cyOptionSheetDialog<Content: View>(
        isPresented: Binding<Bool>,
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        background {
            if isPresented.wrappedValue {
                content().environment(\.cyOptionDialogBinding, isPresented)
            }
        }
    }

    func cyOptionSheetDialog<Item: Identifiable, Content: View>(
        item: Binding<Item?>,
        @ViewBuilder content: @escaping (Item) -> Content
    ) -> some View {
        let shown = Binding(get: { item.wrappedValue != nil }, set: { if !$0 { item.wrappedValue = nil } })
        return background {
            if let value = item.wrappedValue {
                content(value).environment(\.cyOptionDialogBinding, shown)
            }
        }
    }
}

/// The system action sheet for an option list: one button per item (red when `isDanger`), then Cancel.
struct CYOptionDialogAnchor<ID: Hashable>: View {
    let title: String
    let items: [CYOptionSheetItem<ID>]
    let isPresented: Binding<Bool>
    let onSelect: (ID) -> Void
    let onClose: () -> Void

    var body: some View {
        Color.clear.frame(width: 0, height: 0)
            .confirmationDialog(Text(verbatim: title), isPresented: isPresented, titleVisibility: title.isEmpty ? .hidden : .visible) {
                ForEach(items) { item in
                    let button = Button(role: item.isDanger ? .destructive : nil) { onSelect(item.id) } label: { Text(verbatim: item.title) }
                    if let identifier = item.identifier { button.accessibilityIdentifier(identifier) } else { button }
                }
                Button("action.cancel", role: .cancel, action: onClose)
            }
    }
}

/// Bottom action/picker option sheet rendered inside `CYSheetContainer`; under `cyOptionSheetDialog`, the system
/// action sheet.
public struct CYOptionSheet<ID: Hashable>: View {
    private let title: String
    private let items: [CYOptionSheetItem<ID>]
    private let selectedID: ID?
    private let onSelect: (ID) -> Void
    private let onClose: () -> Void
    private let closeIdentifier: String?

    @Environment(\.cyPalette) private var palette
    @Environment(\.cyOptionDialogBinding) private var dialogBinding

    public init(
        title: String,
        items: [CYOptionSheetItem<ID>],
        selectedID: ID? = nil,
        closeIdentifier: String? = nil,
        onSelect: @escaping (ID) -> Void,
        onClose: @escaping () -> Void
    ) {
        self.title = title
        self.items = items
        self.selectedID = selectedID
        self.closeIdentifier = closeIdentifier
        self.onSelect = onSelect
        self.onClose = onClose
    }

    public var body: some View {
        if let dialogBinding {
            CYOptionDialogAnchor(title: title, items: items, isPresented: dialogBinding, onSelect: onSelect, onClose: onClose)
        } else {
            sheetBody
        }
    }

    @ViewBuilder private var sheetBody: some View {
        // Older action list drawn in a sheet (no ✕, Cancel closes it). New code uses the native
        // `.cyOptionDialog(...)` (`confirmationDialog`) or `CYOptionMenu` (`Menu`), per §7.
        CYSheet(verbatim: title) {
            let sheetTokens = CYSheetModalTokens.sheet(in: palette)
            VStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    let isSelected = item.id == selectedID
                    let rowColor = CYSheetModalTokens.optionRowForeground(isDanger: item.isDanger, in: palette)
                    Button {
                        onSelect(item.id)
                    } label: {
                        HStack(spacing: CYSpacing.md) {
                            if let systemImage = item.systemImage {
                                Image(systemName: systemImage)
                                    .font(.system(.body, weight: .semibold))
                                    .foregroundStyle(rowColor)
                                    .frame(width: 24)
                                    .accessibilityHidden(true)
                            }
                            VStack(alignment: .leading, spacing: CYSpacing.xxs) {
                                Text(verbatim: item.title)
                                    .cyText(.cardTitle)
                                    .foregroundStyle(rowColor)
                                    .fixedSize(horizontal: false, vertical: true)
                                if let subtitle = item.subtitle {
                                    Text(verbatim: subtitle)
                                        .cyText(.meta)
                                        .foregroundStyle(palette.textTertiary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                            Spacer(minLength: CYSpacing.sm)
                            if isSelected {
                                Image(systemName: "checkmark")
                                    .font(.system(.subheadline, weight: .bold))
                                    .foregroundStyle(palette.textPrimary)
                                    .accessibilityHidden(true)
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(CYListRowButtonStyle())
                    .pageTemplateControl(
                        label: item.subtitle.map { Text(verbatim: item.title) + Text(verbatim: ", ") + Text(verbatim: $0) } ?? Text(verbatim: item.title),
                        traits: isSelected ? [.isButton, .isSelected] : .isButton
                    )
                    .cyOptionalAccessibilityIdentifier(item.identifier)

                    if index < items.count - 1 {
                        Rectangle()
                            .fill(sheetTokens.divider)
                            .frame(height: 0.5)
                    }
                }
            }
        } footer: {
            CYButton("action.cancel", variant: .secondary, action: onClose)
                .modifier(CYOptionalAccessibilityIdentifier(identifier: closeIdentifier))
        }
    }
}

/// Centered scrim dialog (`maxWidth: 320pt`, `CYRadius.lg` 16pt radius, `modalPanel`, `bgOverlay` scrim).
/// Supports standard confirmation and 3-part destructive layout (consequences + lighter alt + solid danger button).
public struct CYModal: View {
    private let title: String
    private let message: String
    private let consequences: [CYConfirmConsequence]
    private let cancelTitle: String?
    private let confirmTitle: String
    private let lighterAlternativeTitle: String?
    private let showCancel: Bool
    private let isDestructive: Bool
    private let isConfirmLoading: Bool
    private let confirmIdentifier: String?
    private let cancelIdentifier: String?
    private let titleIdentifier: String?
    private let lighterAlternativeIdentifier: String?
    private let onCancel: () -> Void
    private let onLighterAlternative: (() -> Void)?
    private let onConfirm: () -> Void

    @Environment(\.cyPalette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    public init(
        title: String,
        message: String,
        consequences: [CYConfirmConsequence] = [],
        cancelTitle: String? = "取消",
        confirmTitle: String = "确认",
        lighterAlternativeTitle: String? = nil,
        showCancel: Bool = true,
        isDestructive: Bool = false,
        isConfirmLoading: Bool = false,
        confirmIdentifier: String? = nil,
        cancelIdentifier: String? = nil,
        titleIdentifier: String? = nil,
        lighterAlternativeIdentifier: String? = nil,
        onCancel: @escaping () -> Void,
        onLighterAlternative: (() -> Void)? = nil,
        onConfirm: @escaping () -> Void
    ) {
        self.title = title
        self.message = message
        self.consequences = consequences
        self.cancelTitle = cancelTitle
        self.confirmTitle = confirmTitle
        self.lighterAlternativeTitle = lighterAlternativeTitle
        self.showCancel = showCancel
        self.isDestructive = isDestructive
        self.isConfirmLoading = isConfirmLoading
        self.confirmIdentifier = confirmIdentifier
        self.cancelIdentifier = cancelIdentifier
        self.titleIdentifier = titleIdentifier
        self.lighterAlternativeIdentifier = lighterAlternativeIdentifier
        self.onCancel = onCancel
        self.onLighterAlternative = onLighterAlternative
        self.onConfirm = onConfirm
    }

    public var body: some View {
        let modalTokens = CYSheetModalTokens.modal(isDestructive: isDestructive, in: palette)
        ZStack {
            modalTokens.overlay
                .ignoresSafeArea()
                .onTapGesture(perform: onCancel)
                .accessibilityHidden(true)

            panelCard
                .padding(.horizontal, CYSpacing.xxxl)
                .transition(reduceMotion ? .opacity : .scale(scale: 0.96).combined(with: .opacity))
                // G6-a11y: an overlay panel is not a system sheet, so VoiceOver must be told to stay inside it and
                // the two-finger Z scrub must cancel it the way tapping the scrim does.
                .accessibilityElement(children: .contain)
                .accessibilityAddTraits(.isModal)
                .accessibilityAction(.escape, onCancel)
        }
    }

    /// Standalone modal panel (Revolut iOS 26 style: centered bold title, concise body, stacked 52pt pills, no ✕).
    public var panelCard: some View {
        let modalTokens = CYSheetModalTokens.modal(isDestructive: isDestructive, in: palette)
        return VStack(alignment: .center, spacing: CYSpacing.lg) {
            // A caller that passes an empty title (MP `modal.show({ title: '' })`) paints no heading.
            if !title.isEmpty {
                Text(verbatim: title)
                    .cyText(.sectionTitle)
                    .foregroundStyle(palette.textPrimary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .cyOptionalAccessibilityIdentifier(titleIdentifier)
                    .pageTemplateReadingOrder(1)
            }

            if !message.isEmpty {
                Text(verbatim: message)
                    .cyText(.bodyCompact)
                    .foregroundStyle(palette.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if !consequences.isEmpty {
                VStack(alignment: .leading, spacing: CYSpacing.s2_5) {
                    ForEach(consequences) { item in
                        HStack(alignment: .top, spacing: CYSpacing.sm) {
                            Image(systemName: item.systemImage)
                                .font(CYTypography.caption.weight(.semibold))
                                .foregroundStyle(modalTokens.consequenceIcon)
                                .frame(width: 20, alignment: .center)
                                .accessibilityHidden(true)
                            Text(verbatim: item.text)
                                .cyText(.meta)
                                .foregroundStyle(palette.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .padding(CYSpacing.md)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous).fill(modalTokens.consequenceBackground))
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isStaticText)
            }

            if let lighterAlternativeTitle, let onLighterAlternative {
                Button(action: onLighterAlternative) {
                    Text(verbatim: lighterAlternativeTitle)
                        .cyText(.label, weight: .semibold)
                        .foregroundStyle(palette.info)
                        .frame(maxWidth: .infinity, minHeight: CYSpacing.minTouchTarget)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .buttonStyle(CYGhostButtonStyle(isFullWidth: true, size: .sm))
                .cyOptionalAccessibilityIdentifier(lighterAlternativeIdentifier)
            }

            VStack(spacing: CYSpacing.sm) {
                modalConfirmButton
                if showCancel, let cancelTitle {
                    modalCancelButton(cancelTitle)
                }
            }
        }
        .padding(CYSpacing.xl)
        .frame(maxWidth: 340, alignment: .center)
        // G11 / Revolut iOS 26: translucent glass or theme-look pop-up surface.
        .cyPopSurface(.modal)
    }

    @ViewBuilder private func identified<V: View>(_ identifier: String?, @ViewBuilder content: () -> V) -> some View {
        if let identifier { content().accessibilityIdentifier(identifier) } else { content() }
    }

    @ViewBuilder private func modalCancelButton(_ cancelTitle: String) -> some View {
        identified(cancelIdentifier) {
            Button(action: onCancel) {
                Text(verbatim: cancelTitle)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .buttonStyle(CYSecondaryButtonStyle(isFullWidth: true))
        }
        .pageTemplateControl(label: Text(verbatim: cancelTitle), traits: .isButton)
        .pageTemplateReadingOrder(2)
    }

    @ViewBuilder private var modalConfirmButton: some View {
        if isDestructive {
            identified(confirmIdentifier) {
                Button(role: .destructive, action: onConfirm) {
                    Text(verbatim: confirmTitle)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .buttonStyle(CYDestructiveButtonStyle(isFullWidth: true, isLoading: isConfirmLoading))
            }
            .pageTemplateControl(label: Text(verbatim: confirmTitle), traits: .isButton)
            .pageTemplateReadingOrder(1)
        } else {
            identified(confirmIdentifier) {
                Button(action: onConfirm) {
                    Text(verbatim: confirmTitle)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .buttonStyle(CYPrimaryButtonStyle(isFullWidth: true, isLoading: isConfirmLoading))
            }
            .pageTemplateControl(label: Text(verbatim: confirmTitle), traits: .isButton)
            .pageTemplateReadingOrder(1)
        }
    }
}

/// Centered prompt modal matching `utils/modal.js` editable input dialogs (`overlay`, `modalPanel`, inline validation).
public struct CYPromptModal: View {
    private let title: String
    private let message: String?
    @Binding private var text: String
    private let placeholder: String
    private let validationMessage: String?
    private let cancelTitle: String
    private let confirmTitle: String
    private let isDestructive: Bool
    private let isConfirmLoading: Bool
    private let cancelIdentifier: String?
    private let confirmIdentifier: String?
    private let onCancel: () -> Void
    private let onConfirm: () -> Void

    @Environment(\.cyPalette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        title: String,
        message: String? = nil,
        text: Binding<String>,
        placeholder: String = "",
        validationMessage: String? = nil,
        cancelTitle: String = "取消",
        confirmTitle: String = "确认",
        isDestructive: Bool = false,
        isConfirmLoading: Bool = false,
        cancelIdentifier: String? = nil,
        confirmIdentifier: String? = nil,
        onCancel: @escaping () -> Void,
        onConfirm: @escaping () -> Void
    ) {
        self.title = title
        self.message = message
        self._text = text
        self.placeholder = placeholder
        self.validationMessage = validationMessage
        self.cancelTitle = cancelTitle
        self.confirmTitle = confirmTitle
        self.isDestructive = isDestructive
        self.isConfirmLoading = isConfirmLoading
        self.cancelIdentifier = cancelIdentifier
        self.confirmIdentifier = confirmIdentifier
        self.onCancel = onCancel
        self.onConfirm = onConfirm
    }

    public var body: some View {
        ZStack {
            palette.overlay
                .ignoresSafeArea()
                .onTapGesture(perform: onCancel)
                .accessibilityHidden(true)

            panelCard
                .padding(.horizontal, CYSpacing.xxxl)
                .transition(reduceMotion ? .opacity : .scale(scale: 0.96).combined(with: .opacity))
                // G6-a11y: an overlay panel is not a system sheet, so VoiceOver must be told to stay inside it and
                // the two-finger Z scrub must cancel it the way tapping the scrim does.
                .accessibilityElement(children: .contain)
                .accessibilityAddTraits(.isModal)
                .accessibilityAction(.escape, onCancel)
        }
        // Content-fitting: the panel moves to its new height, still centred, when the validation line comes or
        // goes. Reduce Motion: at once.
        .animation(reduceMotion ? nil : CYMotion.smooth, value: validationMessage)
    }

    public var panelCard: some View {
        VStack(alignment: .leading, spacing: CYSpacing.lg) {
            HStack(alignment: .top, spacing: CYSpacing.sm) {
                Text(verbatim: title)
                    .cyText(.sectionTitle)
                    .foregroundStyle(palette.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: CYSpacing.sm)
                Button(action: onCancel) {
                    Image(systemName: "xmark")
                        .font(CYTypography.caption.weight(.semibold))
                        .foregroundStyle(palette.textSecondary)
                        .frame(width: 28, height: 28)
                        .background(Circle().fill(palette.bgSurfaceSubtle))
                        .frame(width: CYSpacing.minTouchTarget, height: CYSpacing.minTouchTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .offset(x: 8, y: -8)
                .accessibilityLabel(Text("action.close"))
            }

            if let message, !message.isEmpty {
                Text(verbatim: message)
                    .cyText(.bodyCompact)
                    .foregroundStyle(palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(alignment: .leading, spacing: CYSpacing.xs) {
                TextField(text: $text, prompt: Text(verbatim: placeholder).foregroundStyle(palette.textSecondary)) {
                    Text(verbatim: title)
                }
                .cyText(.bodyCompact)
                .foregroundStyle(palette.textPrimary)
                .padding(.horizontal, CYSpacing.md)
                .padding(.vertical, CYSpacing.s2_5)
                .frame(minHeight: CYSpacing.minTouchTarget)
                .background(RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous).fill(palette.sheetCard))

                if let validationMessage, !validationMessage.isEmpty {
                    Text(verbatim: validationMessage)
                        .cyText(.meta)
                        .foregroundStyle(palette.danger)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            ViewThatFits(in: .horizontal) {
                HStack(spacing: CYSpacing.md) {
                    cancelButton
                    confirmButton
                }
                VStack(spacing: CYSpacing.sm) {
                    confirmButton
                    cancelButton
                }
            }
        }
        .padding(CYSpacing.xl)
        .frame(maxWidth: 320, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: CYRadius.lg, style: .continuous).fill(palette.modalPanel))
        .shadow(color: palette.floatShadowColor, radius: 20, x: 0, y: 10)
    }

    private var cancelButton: some View {
        Button(action: onCancel) {
            Text(verbatim: cancelTitle)
                .fixedSize(horizontal: false, vertical: true)
        }
        .buttonStyle(CYSecondaryButtonStyle(isFullWidth: true))
        .cyOptionalAccessibilityIdentifier(cancelIdentifier)
    }

    @ViewBuilder
    private var confirmButton: some View {
        if isDestructive {
            Button(role: .destructive, action: onConfirm) {
                Text(verbatim: confirmTitle)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .buttonStyle(CYDestructiveButtonStyle(isFullWidth: true, isLoading: isConfirmLoading))
            .cyOptionalAccessibilityIdentifier(confirmIdentifier)
        } else {
            Button(action: onConfirm) {
                Text(verbatim: confirmTitle)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .buttonStyle(CYPrimaryButtonStyle(isFullWidth: true, isLoading: isConfirmLoading))
            .cyOptionalAccessibilityIdentifier(confirmIdentifier)
        }
    }
}

private struct CYModalOverlayModifier<ModalContent: View>: ViewModifier {
    let isPresented: Bool
    let modalContent: () -> ModalContent
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .overlay {
                if isPresented {
                    modalContent()
                }
            }
            .animation(reduceMotion ? nil : CYMotion.fade, value: isPresented)
    }
}

private extension View {
    @ViewBuilder
    func cyOptionalAccessibilityIdentifier(_ identifier: String?) -> some View {
        if let identifier {
            accessibilityIdentifier(identifier)
        } else {
            self
        }
    }
}

public extension View {
    /// Presents a DesignSystem modal panel (`CYModal`, `CYPromptModal`) over the view with reduced-motion support.
    func cyModalOverlay<ModalContent: View>(
        isPresented: Bool,
        @ViewBuilder content: @escaping () -> ModalContent
    ) -> some View {
        modifier(CYModalOverlayModifier(isPresented: isPresented, modalContent: content))
    }
}
