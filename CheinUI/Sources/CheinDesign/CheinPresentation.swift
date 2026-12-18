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

/// Values defined by the HTML tall sheet (proto.css, "Pop-ups v3 — tall sheet").
public enum CheinPresentationStyle {
    /// `.sh-x` round close and secondary header button.
    public static let buttonFill = Color(red: 44 / 255, green: 44 / 255, blue: 46 / 255)
    /// `.legal-pin` terms and `.tall-sub` subtitle.
    public static let grey = Color(red: 142 / 255, green: 142 / 255, blue: 147 / 255)
    /// `.sheet` glass of the medium sheet (C).
    public static let glass = Color(red: 30 / 255, green: 30 / 255, blue: 34 / 255)
    public static let glassOpacity = 0.66
    /// `.sheet.tall` surface (D) over the same blur.
    public static let surfaceOpacity = 0.94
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
}

// MARK: - Container (C / D)

extension View {
    /// The container of a sheet's content: detents, grabber, sheet radius and surface.
    /// `.medium` opens at half height and drags to large; `.tall` is large only. Other kinds leave the content as is.
    @ViewBuilder
    public func cheinPresentation(_ kind: CheinPresentationKind) -> some View {
        switch kind {
        case .medium, .tall:
            presentationDetents(kind == .tall ? [.large] : [.medium, .large])
                .presentationDragIndicator(.visible)
                .presentationCornerRadius(CheinRadius.sheet)
                .presentationBackground {
                    if kind == .tall {
                        CheinPresentationSurface()
                    } else {
                        CheinPresentationSurface(fill: CheinPresentationStyle.glass, opacity: CheinPresentationStyle.glassOpacity)
                    }
                }
        case .alert, .actionSheet, .cover:
            self
        }
    }
}

/// Sheet surface: a tint over blur, solid #1C1C1E under Reduce Transparency.
public struct CheinPresentationSurface: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    private let fill: Color
    private let opacity: Double

    public init(fill: Color = CheinColor.surface, opacity: Double = CheinPresentationStyle.surfaceOpacity) {
        self.fill = fill
        self.opacity = opacity
    }

    public var body: some View {
        if reduceTransparency {
            CheinColor.surface
        } else {
            ZStack {
                Rectangle().fill(.ultraThinMaterial)
                fill.opacity(opacity)
            }
        }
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
    /// Apply to a sheet's content. While `isDirty`, swipe-down and × first show the action sheet
    /// 放弃修改 (destructive) / 保存草稿 (only with `onSaveDraft`) / 继续编辑.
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
            .confirmationDialog(
                CheinCopy(zh: "放弃修改", en: "Discard changes").text(lang),
                isPresented: $asking,
                titleVisibility: .hidden
            ) {
                Button(CheinCopy(zh: "放弃修改", en: "Discard changes").text(lang), role: .destructive) {
                    isDirty = false
                    dismiss()
                }
                if let onSaveDraft {
                    Button(CheinCopy(zh: "保存草稿", en: "Save draft").text(lang)) {
                        onSaveDraft()
                        isDirty = false
                        dismiss()
                    }
                }
                Button(CheinCopy(zh: "继续编辑", en: "Continue editing").text(lang), role: .cancel) {}
            }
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

extension View {
    /// A — the system alert. On iOS 26 it already renders as Liquid Glass; SwiftUI offers no styling hook, so it is
    /// used as is. Use only for a decision; information alone belongs in a toast or banner.
    public func cheinAlert<Actions: View, Message: View>(
        _ title: String,
        isPresented: Binding<Bool>,
        @ViewBuilder actions: () -> Actions,
        @ViewBuilder message: () -> Message
    ) -> some View {
        alert(title, isPresented: isPresented, actions: actions, message: message)
    }

    public func cheinAlert<Actions: View>(
        _ title: String,
        isPresented: Binding<Bool>,
        @ViewBuilder actions: () -> Actions
    ) -> some View {
        alert(title, isPresented: isPresented, actions: actions)
    }

    /// B — the system action sheet. List the destructive row first; Cancel is added at the bottom by the system.
    public func cheinActions<Actions: View>(
        _ title: String,
        isPresented: Binding<Bool>,
        showsTitle: Bool = false,
        @ViewBuilder actions: () -> Actions
    ) -> some View {
        confirmationDialog(title, isPresented: isPresented, titleVisibility: showsTitle ? .visible : .hidden, actions: actions)
    }

    public func cheinActions<Actions: View, Message: View>(
        _ title: String,
        isPresented: Binding<Bool>,
        showsTitle: Bool = true,
        @ViewBuilder actions: () -> Actions,
        @ViewBuilder message: () -> Message
    ) -> some View {
        confirmationDialog(
            title,
            isPresented: isPresented,
            titleVisibility: showsTitle ? .visible : .hidden,
            actions: actions,
            message: message
        )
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
                .cheinPresentation(kind)
                .cheinDirtyGuard(isDirty, onSaveDraft: onSaveDraft)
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
                .cheinPresentation(kind)
                .cheinDirtyGuard(isDirty, onSaveDraft: onSaveDraft)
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
                CheinPresentationSurface(opacity: CheinPresentationStyle.headerOpacity)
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
        .cheinAlert("退出俱乐部？", isPresented: $alert) {
            Button("退出", role: .destructive) {}
            Button("取消", role: .cancel) {}
        } message: {
            Text("退出后需要重新申请才能加入。")
        }
        .cheinActions("更多", isPresented: $actions) {
            Button("举报", role: .destructive) {}
            Button("分享") {}
        }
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
                ForEach(0..<24, id: \.self) { index in
                    CheinRow("第 \(index + 1) 站", subtitle: "到店礼 · 一杯咖啡")
                }
            }
        } dock: {
            CheinButton("立即报名") { tall = false }
        }
        .cheinTallSheet(
            isPresented: $compose,
            title: "申诉这次判定",
            isDirty: $dirty,
            onSaveDraft: {}
        ) {
            CheinField("原因", text: $note)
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
