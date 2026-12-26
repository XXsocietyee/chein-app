import SwiftUI
#if os(iOS)
import UIKit
#endif

// Pop-up presentation kit — owner rule 2026-12-18, from Apple HIG (modality, sheets, alerts, action sheets).
// Every pop-up is exactly one kind, picked by content and task (handoff/LANE-POPUPS-TALL.md §1).
// F (push) is a NavigationStack destination, not a pop-up, so it has no modifier here.

public enum CheinPresentationKind: String, CaseIterable, Sendable {
    /// A — centred alert: a decision needed now (irreversible confirm, payment confirm, blocking error).
    /// Title ≤ 2 lines, short body, ≤ 3 buttons, never scrolls. Information alone is a toast or banner instead.
    case alert
    /// B — action sheet: choices about an action just started (share, report, more, discard). ≤ 6 rows, destructive first.
    case actionSheet
    /// C — medium sheet: one info card, a picker of ≤ 6 options, quick toggles, a one-line input. Drags up to large.
    case medium
    /// D — tall sheet: details, lists over 6 rows, search pickers, forms and compose, member lists, terms. Large only.
    case tall
    /// E — full-screen cover: camera / scan, viewers, results, onboarding, multistep flows. Explicit × only.
    case cover
}

/// Tall-sheet layout values (proto.css "Pop-ups v3 — tall sheet") and the owner 12-18 fills.
/// No glass values: every translucent surface is a system material or system presentation (owner rule 12-18).
public enum CheinPresentationStyle {
    /// `.sh-x` round close and secondary header button.
    public static let buttonFill = CheinPalette.player.systemFillStrong
    /// Field cards inside a sheet: one step lighter than the #1C1C1E sheet; `fieldFocus` while editing.
    public static let fieldFill = CheinPalette.player.raised
    public static let fieldFocus = CheinPalette.player.strong
    /// `.legal-pin` terms and `.tall-sub` subtitle.
    public static let grey = CheinPalette.player.textTertiary
    public static let buttonSize: CGFloat = 36
    public static let headerHeight: CGFloat = 60
    public static let headerTop: CGFloat = 8
    /// Body scroll after which the large title collapses into the inline one.
    public static let titleCollapse: CGFloat = 34
    public static let titleSide: CGFloat = 20
    public static let titleTop: CGFloat = 2
    public static let titleBottom: CGFloat = 14
    public static let subtitleGap: CGFloat = 6
    public static let inlineRise: CGFloat = 6
    /// Gap between full-width pills stacked in a sheet or dock.
    public static let pillGap: CGFloat = 10
    public static let dockGap: CGFloat = 10
    public static let dockBottom: CGFloat = 4
    /// No longer drawn (K3: the dock carries `cheinBottomFade`); kept so code outside the kit still builds.
    public static let dockFade: CGFloat = 22
}

// MARK: - Container (C / D)

private enum CheinSheetDepthKey: EnvironmentKey {
    static let defaultValue = 0
}

private enum CheinSheetHeightKey: EnvironmentKey {
    static var defaultValue: Binding<CGFloat?>? { nil }
}

extension EnvironmentValues {
    /// How many kit sheets sit under this view: 0 on a page, 1 inside a sheet, 2 in a sheet opened from a sheet.
    /// Kit sheet surfaces and field fills read it.
    public var cheinSheetDepth: Int {
        get { self[CheinSheetDepthKey.self] }
        set { self[CheinSheetDepthKey.self] = newValue }
    }

    /// Where the body of a kit sheet reports how tall it is (`cheinSheetBody`). Every kit sheet owns one.
    var cheinSheetHeight: Binding<CGFloat?>? {
        get { self[CheinSheetHeightKey.self] }
        set { self[CheinSheetHeightKey.self] = newValue }
    }
}

extension View {
    /// The container of a sheet's content: detents, grabber, sheet radius and surface.
    /// `.medium` opens at half height and drags to large; `.tall` is large only. Other kinds leave the content as is.
    /// A medium sheet over a page keeps the system sheet background (Liquid Glass on iOS 26). Tall sheets and any
    /// sheet opened from a sheet are solid #1C1C1E; the native stack shrinks the covered sheet and lets it peek above.
    /// A medium sheet whose body is a `cheinSheetBody` is exactly as tall as its bar and content: a short picker or a
    /// few switches do not open at half height with empty space around them.
    public func cheinPresentation(_ kind: CheinPresentationKind) -> some View {
        modifier(CheinSheetContainer(kind: kind))
    }

    /// The bar of a kit sheet: title in the middle, the system Close leading (UI-STANDARD §4.2). The sheet colour fills
    /// the whole sheet, so no strip of glass stays around the content. Apply inside the sheet's navigation container
    /// (`CheinSheetRoot`), on a body that scrolls by itself.
    public func cheinSheetBar(_ title: String, close: @escaping () -> Void) -> some View {
        modifier(CheinSheetBar(title: title, close: close))
    }

    /// A sheet body that is not a list: it starts under the bar, scrolls only when it outgrows the sheet and makes a
    /// medium sheet as tall as its content.
    public func cheinSheetBody() -> some View {
        modifier(CheinSheetBody())
    }
}

private struct CheinSheetBar: ViewModifier {
    let title: String
    let close: () -> Void
    @Environment(\.cheinLang) private var lang

    func body(content: Content) -> some View {
        content
            .background(CheinColor.sheet.ignoresSafeArea())
            .navigationTitle(title)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { closeButton }
            }
    }

    @ViewBuilder private var closeButton: some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            Button(role: .close, action: close)
        } else {
            Button(CheinCopy(zh: "关闭", en: "Close").text(lang), action: close)
                .foregroundStyle(CheinColor.textPrimary)
        }
    }
}

private struct CheinSheetBody: ViewModifier {
    @Environment(\.cheinSheetHeight) private var height
    @State private var bar: CGFloat = 0
    @State private var inner: CGFloat = 0

    func body(content: Content) -> some View {
        ScrollView {
            content
                .frame(maxWidth: .infinity, alignment: .leading)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { inner = $0; report() }
        }
        .scrollBounceBehavior(.basedOnSize)
        .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.top } action: { bar = $0; report() }
    }

    private func report() {
        if inner > 0 { height?.wrappedValue = bar + inner }
    }
}

private struct CheinSheetContainer: ViewModifier {
    let kind: CheinPresentationKind
    @Environment(\.cheinSheetDepth) private var depth
    /// Bar and content of a `cheinSheetBody`, without the bottom safe area; nil keeps half and large.
    @State private var height: CGFloat? = nil

    private var detents: Set<PresentationDetent> {
        if kind == .tall { return [.large] }
        if let height { return [.height(height)] }
        return [.medium, .large]
    }

    func body(content: Content) -> some View {
        switch kind {
        case .medium, .tall:
            let sheet = content
                .environment(\.cheinSheetDepth, depth + 1)
                .environment(\.cheinSheetHeight, $height)
                .presentationDetents(detents)
                .presentationDragIndicator(.visible)
                .presentationCornerRadius(CheinRadius.sheet)
            if kind == .medium && depth == 0 {
                sheet
            } else {
                sheet.presentationBackground { CheinPresentationSurface() }
            }
        case .alert, .actionSheet, .cover:
            content
        }
    }
}

/// Solid sheet surface, #1C1C1E.
public struct CheinPresentationSurface: View {
    public init() {}

    public var body: some View {
        CheinColor.surface
    }
}

// MARK: - Fields in sheets

extension View {
    /// Field card fill: `fieldFill` (#2C2C2E, `fieldFocus` while editing) inside a kit sheet, so it stays visible on
    /// the #1C1C1E sheet; `CheinColor.surface` on a page.
    public func cheinFieldBackground<S: Shape>(_ shape: S, focused: Bool = false) -> some View {
        modifier(CheinFieldBackground(shape: shape, focused: focused))
    }
}

private struct CheinFieldBackground<S: Shape>: ViewModifier {
    let shape: S
    let focused: Bool
    @Environment(\.cheinSheetDepth) private var depth

    func body(content: Content) -> some View {
        content.background(fill, in: shape)
    }

    private var fill: Color {
        guard depth > 0 else { return CheinColor.surface }
        return focused ? CheinPresentationStyle.fieldFocus : CheinPresentationStyle.fieldFill
    }
}

/// `CheinField` with the sheet-aware fill: use it for text fields inside sheets.
public struct CheinSheetField: View {
    private let title: String
    @Binding private var text: String
    @FocusState private var focused: Bool

    public init(_ title: String, text: Binding<String>) {
        self.title = title
        self._text = text
    }

    public var body: some View {
        CheinTextField(title, text: $text, focus: $focused)
    }
}

// MARK: - Unsaved input guard

private enum CheinRequestDismissKey: EnvironmentKey {
    static let defaultValue: (@MainActor @Sendable () -> Void)? = nil
}

extension EnvironmentValues {
    /// Inside a guarded sheet: close it, asking 放弃修改 / 保存草稿 / 继续编辑 first while it holds unsaved input.
    /// A sheet's own × should call this instead of `dismiss`.
    public var cheinRequestDismiss: (@MainActor @Sendable () -> Void)? {
        get { self[CheinRequestDismissKey.self] }
        set { self[CheinRequestDismissKey.self] = newValue }
    }
}

extension View {
    /// Apply to a sheet's content, inside `cheinPresentation`. While `isDirty`, swipe-down and × first show the system
    /// action sheet 放弃修改 (destructive) / 保存草稿 (only with `onSaveDraft`) / 继续编辑.
    public func cheinDirtyGuard(_ isDirty: Binding<Bool>, onSaveDraft: (() -> Void)? = nil) -> some View {
        modifier(CheinDirtyGuard(isDirty: isDirty, onSaveDraft: onSaveDraft))
    }
}

private struct CheinDirtyGuard: ViewModifier {
    @Binding var isDirty: Bool
    let onSaveDraft: (() -> Void)?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.cheinLang) private var lang
    @State private var asking = false

    func body(content: Content) -> some View {
        content
            .interactiveDismissDisabled(isDirty)
            .environment(\.cheinRequestDismiss, { request() })
            #if os(iOS)
            .background { CheinDismissAttempt { if isDirty { asking = true } } }
            #endif
            .cheinActions(
                isPresented: $asking,
                actions: choices,
                cancel: CheinCopy(zh: "继续编辑", en: "Continue editing").text(lang)
            )
    }

    private var choices: [CheinPopupAction] {
        var list = [CheinPopupAction(CheinCopy(zh: "放弃修改", en: "Discard changes").text(lang), role: .destructive) {
            isDirty = false
            dismiss()
        }]
        if let onSaveDraft {
            list.append(CheinPopupAction(CheinCopy(zh: "保存草稿", en: "Save draft").text(lang)) {
                onSaveDraft()
                isDirty = false
                dismiss()
            })
        }
        return list
    }

    private func request() {
        if isDirty {
            asking = true
        } else {
            dismiss()
        }
    }
}

#if os(iOS)
/// SwiftUI reports no blocked swipe-down; this listens for `presentationControllerDidAttemptToDismiss`
/// and forwards every other delegate call to SwiftUI's own delegate.
private struct CheinDismissAttempt: UIViewControllerRepresentable {
    let onAttempt: () -> Void

    func makeUIViewController(context: Context) -> Listener {
        Listener()
    }

    func updateUIViewController(_ controller: Listener, context: Context) {
        controller.onAttempt = onAttempt
        controller.install()
    }

    final class Listener: UIViewController {
        var onAttempt: () -> Void = {}
        private var relay: Relay?

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            install()
        }

        func install() {
            guard viewIfLoaded?.window != nil else { return }
            var root: UIViewController = self
            while let parent = root.parent { root = parent }
            guard root.presentingViewController != nil, let presentation = root.presentationController else { return }
            if let relay, presentation.delegate === relay {
                relay.onAttempt = onAttempt
                return
            }
            let relay = Relay(original: presentation.delegate, onAttempt: onAttempt)
            presentation.delegate = relay
            self.relay = relay
        }
    }

    final class Relay: NSObject, UIAdaptivePresentationControllerDelegate {
        let original: UIAdaptivePresentationControllerDelegate?
        var onAttempt: () -> Void

        init(original: UIAdaptivePresentationControllerDelegate?, onAttempt: @escaping () -> Void) {
            self.original = original
            self.onAttempt = onAttempt
        }

        func presentationControllerDidAttemptToDismiss(_ presentationController: UIPresentationController) {
            onAttempt()
            MainActor.assumeIsolated {
                original?.presentationControllerDidAttemptToDismiss?(presentationController)
            }
        }

        override func responds(to aSelector: Selector!) -> Bool {
            super.responds(to: aSelector) || (original?.responds(to: aSelector) ?? false)
        }

        override func forwardingTarget(for aSelector: Selector!) -> Any? {
            original?.responds(to: aSelector) == true ? original : nil
        }
    }
}
#endif

// MARK: - A · B

/// One button of the A alert or B action sheet.
public struct CheinPopupAction: Identifiable {
    public enum Role: Sendable {
        case standard
        case destructive
    }

    public let id = UUID()
    public let title: String
    public let role: Role
    public let action: () -> Void

    public init(_ title: String, role: Role = .standard, action: @escaping () -> Void = {}) {
        self.title = title
        self.role = role
        self.action = action
    }

    fileprivate var button: some View {
        Button(title, role: role == .destructive ? .destructive : nil, action: action)
    }
}

extension View {
    /// A — the system centred alert (iOS draws its own Liquid Glass and dims a sheet under it), for a decision needed
    /// now. At most 2 actions plus Cancel. Information alone belongs in a toast or banner.
    public func cheinAlert(
        _ title: String,
        message: String? = nil,
        isPresented: Binding<Bool>,
        actions: [CheinPopupAction],
        cancel: String? = nil,
        showsCancel: Bool = true
    ) -> some View {
        modifier(CheinSystemPopup(
            kind: .alert,
            title: title,
            message: message,
            isPresented: isPresented,
            actions: Array(actions.prefix(2)),
            cancel: showsCancel ? cancel : nil,
            showsCancel: showsCancel
        ))
    }

    /// B — the system action sheet (`confirmationDialog`), for choices about an action just started (≤ 6; more is a
    /// D list). Destructive rows move to the top; Cancel is added last.
    public func cheinActions(
        _ title: String? = nil,
        message: String? = nil,
        isPresented: Binding<Bool>,
        actions: [CheinPopupAction],
        cancel: String? = nil
    ) -> some View {
        modifier(CheinSystemPopup(
            kind: .actionSheet,
            title: title,
            message: message,
            isPresented: isPresented,
            actions: actions.filter { $0.role == .destructive } + actions.filter { $0.role != .destructive },
            cancel: cancel,
            showsCancel: true
        ))
    }
}

private struct CheinSystemPopup: ViewModifier {
    let kind: CheinPresentationKind
    let title: String?
    let message: String?
    @Binding var isPresented: Bool
    let actions: [CheinPopupAction]
    let cancel: String?
    let showsCancel: Bool
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize

    func body(content: Content) -> some View {
        if kind == .alert {
            content.alert(title ?? "", isPresented: $isPresented) { buttons } message: { messageText }
        } else {
            // QA-564: on iOS 26 the dialog is a narrow bubble at its control; at the accessibility text sizes its words
            // break after two characters. There the same choices are a sheet over the whole width.
            content.confirmationDialog(
                title ?? "",
                isPresented: Binding(get: { isPresented && !typeSize.isAccessibilitySize }, set: { isPresented = $0 }),
                titleVisibility: (title ?? "").isEmpty ? .hidden : .visible
            ) { buttons } message: { messageText }
            .modifier(CheinLargeTextActions(
                title: title,
                message: message,
                isPresented: $isPresented,
                actions: actions,
                cancel: cancel ?? CheinCopy(zh: "取消", en: "Cancel").text(lang)
            ))
        }
    }

    @ViewBuilder
    private var buttons: some View {
        ForEach(actions) { $0.button }
        if showsCancel {
            Button(cancel ?? CheinCopy(zh: "取消", en: "Cancel").text(lang), role: .cancel) {}
        }
    }

    @ViewBuilder
    private var messageText: some View {
        if let message, !message.isEmpty {
            Text(message)
        }
    }
}

/// B at the accessibility text sizes: a system list in a sheet, with the title, the message, every choice and Cancel.
/// A choice runs when the sheet has left the screen, so it can open the next menu, alert or sheet.
private struct CheinLargeTextActions: ViewModifier {
    let title: String?
    let message: String?
    @Binding var isPresented: Bool
    let actions: [CheinPopupAction]
    let cancel: String
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var open = false
    @State private var chosen: (() -> Void)?

    func body(content: Content) -> some View {
        content
            .onChange(of: isPresented && typeSize.isAccessibilitySize, initial: true) { _, wanted in
                open = wanted
            }
            .sheet(isPresented: $open, onDismiss: finish) {
                List {
                    Section {
                        // By place: a page that draws again makes new actions with new ids.
                        ForEach(Array(actions.enumerated()), id: \.offset) { _, item in
                            Button(role: item.role == .destructive ? .destructive : nil) {
                                guard chosen == nil else { return }
                                chosen = item.action
                                open = false
                            } label: {
                                Text(item.title)
                                    .foregroundStyle(item.role == .destructive ? CheinColor.destructive : CheinColor.textPrimary)
                                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                            }
                        }
                    } header: {
                        header
                    }
                    Section {
                        Button(role: .cancel) { open = false } label: {
                            Text(cancel)
                                .foregroundStyle(CheinColor.textPrimary)
                                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                        }
                    }
                }
                .cheinListSkin()
                .cheinPresentation(.medium)
            }
    }

    @ViewBuilder
    private var header: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            if let title, !title.isEmpty {
                Text(title)
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .accessibilityAddTraits(.isHeader)
            }
            if let message, !message.isEmpty {
                Text(message)
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
            }
        }
        .textCase(nil)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func finish() {
        let action = chosen
        chosen = nil
        action?()
        // Only now: a hosted menu leaves the page as soon as it is told that its pop-up is closed.
        if isPresented { isPresented = false }
    }
}

// MARK: - C · D sheets

extension View {
    /// C (`.medium`, default) or D (`.tall`) around content that already has its own header.
    /// For the full tall look (round ×, collapsing title, dock) use `cheinTallSheet` or wrap in `CheinTallSheet`.
    public func cheinSheet<Content: View>(
        isPresented: Binding<Bool>,
        kind: CheinPresentationKind = .medium,
        isDirty: Binding<Bool> = .constant(false),
        onSaveDraft: (() -> Void)? = nil,
        onDismiss: (() -> Void)? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        sheet(isPresented: isPresented, onDismiss: onDismiss) {
            content()
                .cheinDirtyGuard(isDirty, onSaveDraft: onSaveDraft)
                .cheinPresentation(kind)
        }
    }

    public func cheinSheet<Item: Identifiable, Content: View>(
        item: Binding<Item?>,
        kind: CheinPresentationKind = .medium,
        isDirty: Binding<Bool> = .constant(false),
        onSaveDraft: (() -> Void)? = nil,
        onDismiss: (() -> Void)? = nil,
        @ViewBuilder content: @escaping (Item) -> Content
    ) -> some View {
        sheet(item: item, onDismiss: onDismiss) { value in
            content(value)
                .cheinDirtyGuard(isDirty, onSaveDraft: onSaveDraft)
                .cheinPresentation(kind)
        }
    }

    /// D — Apple large page sheet, Revolut full height: round × top-right, large left title that collapses inline
    /// on scroll, scrolling body, and a pinned dock (grey `legal` above the white primary pill).
    public func cheinTallSheet<Content: View, Dock: View>(
        isPresented: Binding<Bool>,
        title: String,
        subtitle: String? = nil,
        legal: Text? = nil,
        isDirty: Binding<Bool> = .constant(false),
        onSaveDraft: (() -> Void)? = nil,
        onDismiss: (() -> Void)? = nil,
        @ViewBuilder content: @escaping () -> Content,
        @ViewBuilder dock: @escaping () -> Dock
    ) -> some View {
        cheinSheet(isPresented: isPresented, kind: .tall, isDirty: isDirty, onSaveDraft: onSaveDraft, onDismiss: onDismiss) {
            CheinTallSheet(title: title, subtitle: subtitle, legal: legal, content: content, dock: dock)
        }
    }

    public func cheinTallSheet<Content: View>(
        isPresented: Binding<Bool>,
        title: String,
        subtitle: String? = nil,
        isDirty: Binding<Bool> = .constant(false),
        onSaveDraft: (() -> Void)? = nil,
        onDismiss: (() -> Void)? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        cheinSheet(isPresented: isPresented, kind: .tall, isDirty: isDirty, onSaveDraft: onSaveDraft, onDismiss: onDismiss) {
            CheinTallSheet(title: title, subtitle: subtitle, content: content)
        }
    }
}

/// The D layout. Present it with `.cheinTallSheet`, or inside `.cheinSheet(…, kind: .tall)` for item sheets.
public struct CheinTallSheet<Lead: View, Content: View, Dock: View>: View {
    private let title: String
    private let subtitle: String?
    private let legal: Text?
    private let lead: Lead
    private let content: Content
    private let dock: Dock

    @Environment(\.dismiss) private var dismiss
    @Environment(\.cheinRequestDismiss) private var requestDismiss
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var restY: CGFloat?
    @State private var collapsed = false
    /// The height the sheet can show now (it shrinks while the keyboard is up).
    @State private var visibleHeight: CGFloat?

    private static var space: String { "chein.tall" }

    public init(
        title: String,
        subtitle: String? = nil,
        legal: Text? = nil,
        @ViewBuilder lead: () -> Lead,
        @ViewBuilder content: () -> Content,
        @ViewBuilder dock: () -> Dock
    ) {
        self.title = title
        self.subtitle = subtitle
        self.legal = legal
        self.lead = lead()
        self.content = content()
        self.dock = dock()
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                titleBlock
                    .onGeometryChange(for: CGFloat.self) { $0.frame(in: .named(Self.space)).minY } action: { track($0) }
                content
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .coordinateSpace(.named(Self.space))
        .safeAreaInset(edge: .top, spacing: 0) { header }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            // QA-150: inside a stack an absent dock takes no height.
            VStack(spacing: 0) {
                if hasDock { dockBlock }
            }
        }
        .background {
            if typeSize.isAccessibilitySize, hasDock {
                GeometryReader { proxy in
                    Color.clear
                        .onAppear { visibleHeight = proxy.size.height }
                        .onChange(of: proxy.size.height) { _, height in visibleHeight = height }
                }
                .accessibilityHidden(true)
            }
        }
    }

    private var hasDock: Bool {
        Dock.self != EmptyView.self || legal != nil
    }

    private func track(_ y: CGFloat) {
        guard let restY else {
            restY = y
            return
        }
        let next = y < restY - CheinPresentationStyle.titleCollapse
        guard next != collapsed else { return }
        withAnimation(reduceMotion ? nil : CheinMotion.glass) { collapsed = next }
    }

    private var header: some View {
        let inset = CheinSpace.side - (CheinHit.minimum - CheinPresentationStyle.buttonSize) / 2
        return ZStack {
            Text(title)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .lineLimit(1)
                .cheinBarText()
                .padding(.horizontal, CheinHit.minimum + inset)
                .opacity(collapsed ? 1 : 0)
                .offset(y: collapsed || reduceMotion ? 0 : CheinPresentationStyle.inlineRise)
                .accessibilityHidden(!collapsed)
            HStack(spacing: 0) {
                lead
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                Spacer(minLength: 0)
                CheinRoundButton(systemName: "xmark", label: CheinCopy(zh: "关闭", en: "Close").text(lang)) {
                    if let requestDismiss {
                        requestDismiss()
                    } else {
                        dismiss()
                    }
                }
            }
            .padding(.horizontal, inset)
        }
        .padding(.top, CheinPresentationStyle.headerTop)
        .frame(height: CheinPresentationStyle.headerHeight)
        .frame(maxWidth: .infinity)
        .background {
            if collapsed {
                Rectangle()
                    .fill(.bar)
                    .overlay(alignment: .bottom) { Divider() }
                    .transition(.opacity)
            }
        }
    }

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: CheinPresentationStyle.subtitleGap) {
            Text(title)
                .font(.chein(.title1, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
            if let subtitle {
                Text(subtitle)
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinPresentationStyle.grey)
            }
        }
        .opacity(collapsed ? 0 : 1)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, CheinPresentationStyle.titleSide)
        .padding(.top, CheinPresentationStyle.titleTop)
        .padding(.bottom, CheinPresentationStyle.titleBottom)
    }

    /// At the accessibility sizes the dock takes at most the share of the sheet that `cheinFormDock` gives a boxed dock
    /// and scrolls by itself, so the content above keeps its room.
    private var dockMaxHeight: CGFloat {
        let placement = CheinFormDockRule.placement(
            isAccessibilitySize: true,
            hasSlot: false,
            canSplit: false,
            visibleHeight: visibleHeight,
            mainHeight: nil
        )
        guard case .boxed(let height) = placement else { return .infinity }
        return max(0, height - CheinPresentationStyle.dockGap - CheinPresentationStyle.dockBottom)
    }

    private var dockStack: some View {
        VStack(spacing: CheinPresentationStyle.dockGap) {
            if let legal {
                legal
                    .font(.chein(.caption))
                    .foregroundStyle(CheinPresentationStyle.grey)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
            }
            dock
        }
    }

    @ViewBuilder private var fittedDock: some View {
        if typeSize.isAccessibilitySize {
            ViewThatFits(in: .vertical) {
                dockStack
                ScrollView { dockStack }
                    .scrollBounceBehavior(.basedOnSize)
            }
            .modifier(CheinFormDockCapModifier(maxHeight: dockMaxHeight))
        } else {
            dockStack
        }
    }

    private var dockBlock: some View {
        fittedDock
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinPresentationStyle.dockGap)
            .padding(.bottom, CheinPresentationStyle.dockBottom)
            // K3: the kit fade on the sheet's own ground. Its band is part of the inset, so the last row scrolls clear of
            // it (the old 22 pt gradient hung above the bar and over the last row).
            .cheinBottomFade(overlapping: CheinPresentationStyle.dockGap, ground: CheinColor.surface)
    }
}

extension CheinTallSheet where Lead == EmptyView {
    public init(
        title: String,
        subtitle: String? = nil,
        legal: Text? = nil,
        @ViewBuilder content: () -> Content,
        @ViewBuilder dock: () -> Dock
    ) {
        self.init(title: title, subtitle: subtitle, legal: legal, lead: { EmptyView() }, content: content, dock: dock)
    }
}

extension CheinTallSheet where Lead == EmptyView, Dock == EmptyView {
    public init(title: String, subtitle: String? = nil, @ViewBuilder content: () -> Content) {
        self.init(title: title, subtitle: subtitle, legal: nil, lead: { EmptyView() }, content: content, dock: { EmptyView() })
    }
}

/// The tall sheet's 36 pt round header button (× on the right, an optional … / share on the left), 44 pt hit area.
public struct CheinRoundButton: View {
    private let systemName: String
    private let label: String
    private let action: () -> Void

    public init(systemName: String, label: String, action: @escaping () -> Void) {
        self.systemName = systemName
        self.label = label
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinPresentationStyle.buttonSize, height: CheinPresentationStyle.buttonSize)
                .background(CheinPresentationStyle.buttonFill, in: Circle())
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(.cheinPill)
        .accessibilityLabel(Text(label))
    }
}

// MARK: - E cover

extension View {
    /// E — full screen, no swipe dismiss. `showsClose` adds the glass × top-left; pass `false` when the content
    /// already draws its own.
    public func cheinCover<Content: View>(
        isPresented: Binding<Bool>,
        showsClose: Bool = true,
        onDismiss: (() -> Void)? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        #if os(iOS)
        fullScreenCover(isPresented: isPresented, onDismiss: onDismiss) {
            CheinCoverFrame(showsClose: showsClose, content: content())
        }
        #else
        sheet(isPresented: isPresented, onDismiss: onDismiss) {
            CheinCoverFrame(showsClose: showsClose, content: content())
        }
        #endif
    }

    public func cheinCover<Item: Identifiable, Content: View>(
        item: Binding<Item?>,
        showsClose: Bool = true,
        onDismiss: (() -> Void)? = nil,
        @ViewBuilder content: @escaping (Item) -> Content
    ) -> some View {
        #if os(iOS)
        fullScreenCover(item: item, onDismiss: onDismiss) { value in
            CheinCoverFrame(showsClose: showsClose, content: content(value))
        }
        #else
        sheet(item: item, onDismiss: onDismiss) { value in
            CheinCoverFrame(showsClose: showsClose, content: content(value))
        }
        #endif
    }
}

private struct CheinCoverFrame<Content: View>: View {
    let showsClose: Bool
    let content: Content
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        content
            .overlay(alignment: .topLeading) {
                if showsClose {
                    CheinGlassClose { dismiss() }
                        .padding(.leading, CheinSpace.side)
                }
            }
            .interactiveDismissDisabled()
    }
}

// MARK: - Previews

#if DEBUG
private struct CheinPresentationGallery: View {
    @State private var alert = false
    @State private var actions = false
    @State private var medium = false
    @State private var tall = false
    @State private var compose = false
    @State private var cover = false
    @State private var dirty = false
    @State private var note = ""
    @State private var stacked = false
    @State private var stackedAlert = false

    var body: some View {
        VStack(spacing: CheinSpace.cardGap) {
            CheinButton("A · 退出俱乐部", kind: .secondary) { alert = true }
            CheinButton("B · 分享 / 举报", kind: .secondary) { actions = true }
            CheinButton("C · 退改规则", kind: .secondary) { medium = true }
            CheinButton("D · 活动详情", kind: .secondary) { tall = true }
            CheinButton("D · 申诉（未保存守卫）", kind: .secondary) { compose = true }
            CheinButton("E · 核销", kind: .secondary) { cover = true }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(CheinColor.ground)
        .cheinAlert(
            "退出俱乐部？",
            message: "退出后需要重新申请才能加入。",
            isPresented: $alert,
            actions: [CheinPopupAction("退出", role: .destructive)]
        )
        .cheinActions(isPresented: $actions, actions: [
            CheinPopupAction("分享"),
            CheinPopupAction("举报", role: .destructive),
        ])
        .cheinSheet(isPresented: $medium) {
            CheinTallSheet(title: "退改规则") {
                Text("开场前 24 小时可免费退改。")
                    .foregroundStyle(CheinColor.textSecondary)
                    .padding(.horizontal, CheinPresentationStyle.titleSide)
            } dock: {
                CheinButton("知道了") { medium = false }
            }
        }
        .cheinTallSheet(
            isPresented: $tall,
            title: "城市定向 · 外滩夜游",
            subtitle: "俱乐部发起 · 需要领队",
            legal: Text("报名即表示同意《活动规则》和《退改规则》")
        ) {
            VStack(spacing: 0) {
                VStack(spacing: CheinPresentationStyle.pillGap) {
                    CheinButton("选择场次（弹层叠弹层）", kind: .secondary) { stacked = true }
                    CheinButton("取消报名（弹窗压在弹层上）", kind: .secondary) { stackedAlert = true }
                }
                .padding(.horizontal, CheinSpace.side)
                ForEach(0..<24, id: \.self) { index in
                    CheinRow("第 \(index + 1) 站", subtitle: "到店礼 · 一杯咖啡")
                }
            }
            .cheinSheet(isPresented: $stacked) {
                CheinTallSheet(title: "选择场次") {
                    CheinSheetField("搜索场次", text: $note)
                        .padding(.horizontal, CheinSpace.side)
                }
            }
            .cheinAlert(
                "取消报名？",
                message: "名额会释放给候补的人。",
                isPresented: $stackedAlert,
                actions: [CheinPopupAction("取消报名", role: .destructive)],
                cancel: "再想想"
            )
        } dock: {
            CheinButton("立即报名") { tall = false }
        }
        .cheinTallSheet(
            isPresented: $compose,
            title: "申诉这次判定",
            isDirty: $dirty,
            onSaveDraft: {}
        ) {
            CheinSheetField("原因", text: $note)
                .padding(.horizontal, CheinSpace.side)
                .onChange(of: note) { _, value in dirty = !value.isEmpty }
        } dock: {
            CheinButton("提交", enabled: !note.isEmpty) { compose = false }
        }
        .cheinCover(isPresented: $cover) {
            CheinColor.ground.ignoresSafeArea()
        }
    }
}

#Preview("Pop-up kinds A–E") {
    CheinPresentationGallery()
        .preferredColorScheme(.dark)
}

#Preview("Tall sheet layout") {
    CheinTallSheet(title: "成员列表", subtitle: "32 人") {
        ForEach(0..<12, id: \.self) { index in
            CheinRow("成员 \(index + 1)")
        }
    } dock: {
        CheinButton("邀请成员") {}
    }
    .background(CheinPresentationSurface())
    .preferredColorScheme(.dark)
}
#endif
