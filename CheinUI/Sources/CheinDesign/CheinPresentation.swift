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

/// Values defined by the HTML pop-ups (proto.css "Pop-ups v3 — tall sheet" and the owner 12-18 review fixes).
public enum CheinPresentationStyle {
    /// `.sh-x` round close and secondary header button.
    public static let buttonFill = Color(red: 44 / 255, green: 44 / 255, blue: 46 / 255)
    /// Field cards inside a sheet: one step lighter than the #1C1C1E sheet; `fieldFocus` while editing.
    public static let fieldFill = Color(red: 44 / 255, green: 44 / 255, blue: 46 / 255)
    public static let fieldFocus = Color(red: 58 / 255, green: 58 / 255, blue: 60 / 255)
    /// `.legal-pin` terms and `.tall-sub` subtitle.
    public static let grey = Color(red: 142 / 255, green: 142 / 255, blue: 147 / 255)
    /// `.sheet` glass of a medium sheet (C) opened from a page. Stacked and tall sheets are solid `CheinColor.surface`.
    public static let glass = Color(red: 30 / 255, green: 30 / 255, blue: 34 / 255)
    public static let glassOpacity = 0.66
    public static let headerOpacity = 0.9
    public static let hairline = Color.white.opacity(0.1)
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
    public static let dockGap: CGFloat = 10
    public static let dockBottom: CGFloat = 4
    public static let dockFade: CGFloat = 22

    // A alert / B action card: light frosted glass so the page shows through.
    public static let cardGlassTop = Color(red: 120 / 255, green: 120 / 255, blue: 128 / 255).opacity(0.26)
    public static let cardGlassBottom = Color(red: 60 / 255, green: 60 / 255, blue: 67 / 255).opacity(0.22)
    public static let cardEdge = Color.white.opacity(0.18)
    public static let cardHighlight = Color.white.opacity(0.28)
    public static let cardShadow = Color.black.opacity(0.28)
    public static let cardShadowRadius: CGFloat = 30
    public static let cardShadowY: CGFloat = 24
    /// `.rv-btn` grey pill, `.rv-btn.sec` cancel pill on the glass card, `.rv-grab`.
    public static let pillFill = Color(red: 72 / 255, green: 72 / 255, blue: 76 / 255)
    public static let cancelFill = Color.white.opacity(0.16)
    public static let cardGrab = Color.white.opacity(0.22)
    public static let pillHeight: CGFloat = 54
    public static let pillGap: CGFloat = 10
    public static let alertSide: CGFloat = 18
    public static let alertInsetTop: CGFloat = 30
    public static let alertInset: CGFloat = 22
    public static let cardSide: CGFloat = 10
    public static let cardInsetTop: CGFloat = 10
    public static let cardInset: CGFloat = 18
    public static let grabSize = CGSize(width: 40, height: 5)
    public static let grabGap: CGFloat = 14
    public static let titleGap: CGFloat = 8
    public static let actionsTop: CGFloat = 18
    /// Scrim under A / B over a page; over a sheet it is darker, so the sheet dims too (`.sheet` brightness .55).
    public static let scrimPage = 0.18
    public static let scrimSheet = 0.45
    public static let alertGrow: CGFloat = 1.08
}

// MARK: - Container (C / D)

private enum CheinSheetDepthKey: EnvironmentKey {
    static let defaultValue = 0
}

extension EnvironmentValues {
    /// How many kit sheets sit under this view: 0 on a page, 1 inside a sheet, 2 in a sheet opened from a sheet.
    /// Kit surfaces, field fills and the alert scrim read it.
    public var cheinSheetDepth: Int {
        get { self[CheinSheetDepthKey.self] }
        set { self[CheinSheetDepthKey.self] = newValue }
    }
}

extension View {
    /// The container of a sheet's content: detents, grabber, sheet radius and surface.
    /// `.medium` opens at half height and drags to large; `.tall` is large only. Other kinds leave the content as is.
    /// A sheet opened from a sheet uses the native stack (the covered sheet shrinks and peeks above, dimmed) and is
    /// always solid, so two translucent sheets never overlap.
    public func cheinPresentation(_ kind: CheinPresentationKind) -> some View {
        modifier(CheinSheetContainer(kind: kind))
    }
}

private struct CheinSheetContainer: ViewModifier {
    let kind: CheinPresentationKind
    @Environment(\.cheinSheetDepth) private var depth

    func body(content: Content) -> some View {
        switch kind {
        case .medium, .tall:
            content
                .environment(\.cheinSheetDepth, depth + 1)
                .presentationDetents(kind == .tall ? [.large] : [.medium, .large])
                .presentationDragIndicator(.visible)
                .presentationCornerRadius(CheinRadius.sheet)
                .presentationBackground { CheinPresentationSurface(glass: kind == .medium && depth == 0) }
        case .alert, .actionSheet, .cover:
            content
        }
    }
}

/// Sheet surface: solid #1C1C1E, or the `.sheet` glass for a medium sheet over a page.
/// Reduce Transparency is always solid.
public struct CheinPresentationSurface: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    private let glass: Bool
    private let opacity: Double

    public init(glass: Bool = false, opacity: Double = CheinPresentationStyle.glassOpacity) {
        self.glass = glass
        self.opacity = opacity
    }

    public var body: some View {
        if glass && !reduceTransparency {
            ZStack {
                Rectangle().fill(.ultraThinMaterial)
                CheinPresentationStyle.glass.opacity(opacity)
            }
        } else {
            CheinColor.surface
        }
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
        TextField(title, text: $text)
            .focused($focused)
            .font(.chein(.body))
            .foregroundStyle(CheinColor.textPrimary)
            .frame(minHeight: CheinSpace.fieldHeight)
            .padding(.horizontal, CheinSpace.side)
            .cheinFieldBackground(CheinRadius.continuous(CheinRadius.m), focused: focused)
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
    /// Apply to a sheet's content, inside `cheinPresentation`. While `isDirty`, swipe-down and × first show the action
    /// card 放弃修改 (destructive) / 保存草稿 (only with `onSaveDraft`) / 继续编辑.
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

/// One pill on the A alert or B action card.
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
}

extension View {
    /// A — centred frosted-glass alert, for a decision needed now. The first action is the white primary pill (red text
    /// when destructive), any second one grey, Cancel last; all full width, stacked. Tapping outside does nothing.
    /// Information alone belongs in a toast or banner. Over a sheet it dims the sheet as well.
    public func cheinAlert(
        _ title: String,
        message: String? = nil,
        isPresented: Binding<Bool>,
        actions: [CheinPopupAction],
        cancel: String? = nil,
        showsCancel: Bool = true
    ) -> some View {
        modifier(CheinPopupHost(
            isPresented: isPresented,
            placement: .center,
            title: title,
            message: message,
            actions: Array(actions.prefix(2)),
            cancel: cancel,
            showsCancel: showsCancel
        ))
    }

    /// B — frosted-glass action card at the bottom, for choices about an action just started (≤ 6; more is a D list).
    /// Destructive rows move to the top in red; Cancel is the last pill. A single non-destructive choice is the white
    /// primary. Tapping outside cancels.
    public func cheinActions(
        _ title: String? = nil,
        message: String? = nil,
        isPresented: Binding<Bool>,
        actions: [CheinPopupAction],
        cancel: String? = nil
    ) -> some View {
        modifier(CheinPopupHost(
            isPresented: isPresented,
            placement: .bottom,
            title: title,
            message: message,
            actions: actions.filter { $0.role == .destructive } + actions.filter { $0.role != .destructive },
            cancel: cancel,
            showsCancel: true
        ))
    }
}

private enum CheinPopupPlacement {
    case center
    case bottom
}

/// Hosts the card in a clear full-screen cover (no slide), so it sits above sheets and the dock.
/// The tapped action runs after the cover is gone, so it may dismiss or present.
private struct CheinPopupHost: ViewModifier {
    @Binding var isPresented: Bool
    let placement: CheinPopupPlacement
    let title: String?
    let message: String?
    let actions: [CheinPopupAction]
    let cancel: String?
    let showsCancel: Bool

    @Environment(\.cheinSheetDepth) private var depth
    @Environment(\.cheinLang) private var lang
    @State private var hosting = false
    @State private var pending: (() -> Void)?

    func body(content: Content) -> some View {
        content
            .onChange(of: isPresented, initial: true) { _, on in
                guard on, !hosting else { return }
                withTransaction(\.disablesAnimations, true) { hosting = true }
            }
            #if os(iOS)
            .fullScreenCover(isPresented: $hosting, onDismiss: finish) { stage }
            #else
            .overlay { if hosting { stage } }
            #endif
    }

    private var stage: some View {
        CheinPopupStage(
            isPresented: $isPresented,
            placement: placement,
            title: title,
            message: message,
            actions: actions,
            cancel: showsCancel ? (cancel ?? CheinCopy(zh: "取消", en: "Cancel").text(lang)) : nil,
            scrim: depth > 0 ? CheinPresentationStyle.scrimSheet : CheinPresentationStyle.scrimPage
        ) { then in
            pending = then
            withTransaction(\.disablesAnimations, true) { hosting = false }
            #if !os(iOS)
            finish()
            #endif
        }
        .environment(\.cheinLang, lang)
        .environment(\.colorScheme, .dark)
        .presentationBackground(.clear)
    }

    private func finish() {
        isPresented = false
        let then = pending
        pending = nil
        then?()
    }
}

private struct CheinPopupStage: View {
    @Binding var isPresented: Bool
    let placement: CheinPopupPlacement
    let title: String?
    let message: String?
    let actions: [CheinPopupAction]
    let cancel: String?
    let scrim: Double
    let close: ((() -> Void)?) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false
    @State private var closing = false

    private typealias Style = CheinPresentationStyle

    var body: some View {
        ZStack(alignment: placement == .center ? .center : .bottom) {
            Color.black
                .opacity(shown ? scrim : 0)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture { if placement == .bottom { leave(nil) } }
                .accessibilityHidden(true)
            if shown {
                card
                    .padding(.horizontal, placement == .center ? Style.alertSide : Style.cardSide)
                    .padding(.bottom, placement == .center ? 0 : Style.cardSide)
                    .ignoresSafeArea(edges: placement == .center ? [] : .bottom)
                    .transition(transition)
            }
        }
        .onAppear { withAnimation(motion) { shown = true } }
        .onChange(of: isPresented) { _, on in
            if !on { leave(nil) }
        }
        .accessibilityAction(.escape) { if cancel != nil { leave(nil) } }
    }

    private var motion: Animation {
        if reduceMotion { return .easeOut(duration: 0.2) }
        return placement == .center ? CheinMotion.pop : CheinMotion.sheet
    }

    private var transition: AnyTransition {
        if reduceMotion { return .opacity }
        return placement == .center
            ? .opacity.combined(with: .scale(scale: Style.alertGrow))
            : .move(edge: .bottom).combined(with: .opacity)
    }

    private func leave(_ then: (() -> Void)?) {
        guard !closing else { return }
        closing = true
        withAnimation(motion) { shown = false } completion: { close(then) }
    }

    private var card: some View {
        VStack(spacing: 0) {
            if placement == .bottom {
                Capsule()
                    .fill(Style.cardGrab)
                    .frame(width: Style.grabSize.width, height: Style.grabSize.height)
                    .padding(.bottom, Style.grabGap)
                    .accessibilityHidden(true)
            }
            if let title, !title.isEmpty {
                Text(title)
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .accessibilityAddTraits(.isHeader)
            }
            if let message, !message.isEmpty {
                Text(message)
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .padding(.top, title == nil ? 0 : Style.titleGap)
            }
            VStack(spacing: Style.pillGap) {
                ForEach(Array(actions.enumerated()), id: \.element.id) { index, item in
                    CheinPopupPill(title: item.title, look: look(index), destructive: item.role == .destructive) {
                        leave(item.action)
                    }
                }
                if let cancel {
                    CheinPopupPill(title: cancel, look: .cancel, destructive: false) { leave(nil) }
                }
            }
            .padding(.top, title == nil && message == nil ? 0 : Style.actionsTop)
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, placement == .center ? Style.alertInset : Style.cardInset)
        .padding(.top, placement == .center ? Style.alertInsetTop : Style.cardInsetTop)
        .padding(.bottom, placement == .center ? Style.alertInset : Style.cardInset)
        .background { CheinPopupGlass() }
        .clipShape(CheinRadius.continuous(CheinRadius.sheet))
        .overlay {
            CheinRadius.continuous(CheinRadius.sheet).strokeBorder(Style.cardEdge, lineWidth: 0.5)
        }
        .overlay {
            CheinRadius.continuous(CheinRadius.sheet)
                .strokeBorder(LinearGradient(colors: [Style.cardHighlight, .clear], startPoint: .top, endPoint: .center), lineWidth: 1)
                .allowsHitTesting(false)
        }
        .shadow(color: Style.cardShadow, radius: Style.cardShadowRadius, y: Style.cardShadowY)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }

    private func look(_ index: Int) -> CheinPopupPill.Look {
        switch placement {
        case .center: return index == 0 ? .primary : .standard
        case .bottom: return actions.count == 1 && actions[0].role != .destructive ? .primary : .standard
        }
    }
}

private struct CheinPopupPill: View {
    enum Look {
        case primary
        case standard
        case cancel
    }

    let title: String
    let look: Look
    let destructive: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(ink)
                .frame(maxWidth: .infinity, minHeight: CheinPresentationStyle.pillHeight)
                .background(fill, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.cheinPill)
    }

    private var ink: Color {
        if destructive { return CheinColor.destructive }
        return look == .primary ? CheinColor.primaryText : CheinColor.textPrimary
    }

    private var fill: Color {
        switch look {
        case .primary: return CheinColor.primaryFill
        case .standard: return CheinPresentationStyle.pillFill
        case .cancel: return CheinPresentationStyle.cancelFill
        }
    }
}

/// Light frosted glass of the A / B card; solid #1C1C1E under Reduce Transparency.
private struct CheinPopupGlass: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        if reduceTransparency {
            CheinColor.surface
        } else {
            ZStack {
                Rectangle().fill(.ultraThinMaterial)
                LinearGradient(
                    colors: [CheinPresentationStyle.cardGlassTop, CheinPresentationStyle.cardGlassBottom],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
        }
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
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @State private var restY: CGFloat?
    @State private var collapsed = false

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
            if hasDock { dockBlock }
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
                CheinPresentationSurface(glass: true, opacity: CheinPresentationStyle.headerOpacity)
                    .overlay(alignment: .bottom) {
                        CheinPresentationStyle.hairline.frame(height: 0.5)
                    }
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

    private var dockBlock: some View {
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
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinPresentationStyle.dockGap)
        .padding(.bottom, CheinPresentationStyle.dockBottom)
        .background {
            CheinColor.surface
                .ignoresSafeArea(edges: .bottom)
                .overlay(alignment: .top) {
                    LinearGradient(colors: [CheinColor.surface.opacity(0), CheinColor.surface], startPoint: .top, endPoint: .bottom)
                        .frame(height: CheinPresentationStyle.dockFade)
                        .offset(y: -CheinPresentationStyle.dockFade)
                        .allowsHitTesting(false)
                }
        }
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
