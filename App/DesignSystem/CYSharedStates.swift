import SwiftUI
#if canImport(QuestifyCore)
import QuestifyCore
#endif

// MARK: - Shared loading / offline / toast chrome (UI-10)
// Revolut pattern: calm skeletons, a quiet inline offline banner, a short bottom toast.
// Colours come only from CYColor; both light (merchant) and dark (player) schemes are supported.

// MARK: 1. Skeleton block

/// Native r2: a system redacted placeholder line (`.redacted(reason: .placeholder)`), no shimmer of our own.
/// `height` picks the text style the placeholder stands in for; `cornerRadius` is kept for call sites only.
public struct CYSkeletonBlock: View {
    private let cornerRadius: CGFloat
    private let height: CGFloat

    public init(height: CGFloat = 16, cornerRadius: CGFloat = CYRadius.sm) {
        self.height = height
        self.cornerRadius = cornerRadius
    }

    public var body: some View {
        Text(verbatim: "Placeholder placeholder placeholder placeholder placeholder placeholder")
            .font(height >= 18 ? .headline : (height <= 12 ? .footnote : .body))
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
            .redacted(reason: .placeholder)
            .accessibilityHidden(true)
    }
}

// MARK: 2. Loading state

/// k60-states r3 (P42): the page's own skeleton (redacted placeholder rows via `CYSkeletonShapes`), never a spinner.
/// `rows` picks how many placeholder rows; `label` (default 加载中…) is the VoiceOver label of the whole placeholder.
public struct CYLoadingStateView: View {
    private let rows: Int
    private let label: LocalizedStringKey
    @ScaledMetric(relativeTo: .body) private var avatar: CGFloat = 40

    /// `label` is the page's own loading words (default 加载中…); VoiceOver reads them for the placeholder.
    public init(rows: Int = 3, label: LocalizedStringKey = "cy.state.loading") {
        self.rows = max(1, rows)
        self.label = label
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.md) {
            ForEach(0..<rows, id: \.self) { _ in
                HStack(spacing: CYSpacing.md) {
                    Circle()
                        .fill(Color(uiColor: .tertiarySystemFill))
                        .frame(width: avatar, height: avatar)
                    VStack(alignment: .leading, spacing: CYSpacing.xs) {
                        Text(verbatim: "Placeholder title").font(.headline).lineLimit(1)
                        Text(verbatim: "Placeholder subtitle text").font(.subheadline).lineLimit(1)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, CYSpacing.lg)
        .redacted(reason: .placeholder)
        .cySkeletonShimmer()
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(label))
        .accessibilityAddTraits(.updatesFrequently)
    }
}

// MARK: 3. Offline banner

/// Native r2: a `Label(wifi.slash)` footnote plus a borderless retry. No tinted banner fill.
public struct CYOfflineBanner: View {
    private let onRetry: (() -> Void)?

    public init(onRetry: (() -> Void)? = nil) {
        self.onRetry = onRetry
    }

    public var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: CYSpacing.md) {
                bannerLabel
                retryButton
            }
            VStack(alignment: .leading, spacing: CYSpacing.xs) {
                bannerLabel
                retryButton
            }
        }
        .padding(.horizontal, CYSpacing.lg)
        .padding(.vertical, CYSpacing.xs)
        .accessibilityElement(children: .combine)
    }

    private var bannerLabel: some View {
        Label {
            Text("cy.state.offline.title")
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        } icon: {
            Image(systemName: "wifi.slash")
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
    }

    @ViewBuilder
    private var retryButton: some View {
        if let onRetry {
            Button(action: onRetry) {
                Text("cy.state.offline.retry")
                    .frame(minHeight: CYSpacing.minTouchTarget)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .font(.footnote)
        }
    }
}

/// Inline validation or recoverable section error banner (`dangerSoft` surface + `dangerText` icon + optional retry).
public struct CYInlineError: View {
    private let message: LocalizedStringKey?
    private let verbatim: String?
    private let text: Text?
    private let retryTitle: LocalizedStringKey?
    private let retryText: Text?
    private let retryIdentifier: String?
    private let onRetry: (() -> Void)?
    public init(
        _ message: LocalizedStringKey,
        retryTitle: LocalizedStringKey? = "cy.state.offline.retry",
        onRetry: (() -> Void)? = nil
    ) {
        self.message = message
        self.verbatim = nil
        self.text = nil
        self.retryTitle = retryTitle
        self.retryText = nil
        self.retryIdentifier = nil
        self.onRetry = onRetry
    }

    /// ds-consistency r3 run 68: a message from another strings table (e.g. MpFresh) and a stable id on the retry
    /// button, so section failures that UI tests tap use the kit look too.
    public init(
        text message: Text,
        retryTitle: LocalizedStringKey? = "cy.state.offline.retry",
        retryText: Text? = nil,
        retryIdentifier: String? = nil,
        onRetry: (() -> Void)? = nil
    ) {
        self.message = nil
        self.verbatim = nil
        self.text = message
        self.retryTitle = retryTitle
        self.retryText = retryText
        self.retryIdentifier = retryIdentifier
        self.onRetry = onRetry
    }

    public init(
        verbatim message: String,
        retryTitle: LocalizedStringKey? = "cy.state.offline.retry",
        onRetry: (() -> Void)? = nil
    ) {
        self.message = nil
        self.verbatim = message
        self.text = nil
        self.retryTitle = retryTitle
        self.retryText = nil
        self.retryIdentifier = nil
        self.onRetry = onRetry
    }

    public var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: CYSpacing.md) {
                errorLabel
                retryButton
            }
            VStack(alignment: .leading, spacing: CYSpacing.sm) {
                errorLabel
                retryButton
            }
        }
        .accessibilityElement(children: onRetry == nil ? .combine : .contain)
    }

    /// mp-states r3: a retryable load failure while the device has no path reads as offline (MP `cy-offline-banner`
    /// signal): secondary `wifi.slash` plus 当前离线，联网后再试一次 under the caller's own message. Validation errors
    /// (no retry) keep the red look.
    private var showsOffline: Bool {
        onRetry != nil && !SharedNetworkReachabilityState.shared.isOnline
    }

    /// Native r2: a `Label(exclamationmark.circle)` footnote in the system red, no tinted box.
    private var errorLabel: some View {
        Label {
            VStack(alignment: .leading, spacing: CYSpacing.xs) {
                Group {
                    if let text {
                        text
                    } else if let verbatim {
                        Text(verbatim: verbatim)
                    } else if let message {
                        Text(message)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                if showsOffline {
                    Text("cy.error.offlineDetail")
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        } icon: {
            Image(systemName: showsOffline ? "wifi.slash" : "exclamationmark.circle")
                .accessibilityHidden(true)
        }
        .font(.footnote)
        .foregroundStyle(showsOffline ? CYColor.textSecondary : CYColor.dangerText)
    }

    /// A retry title from another strings table (`retryText`) wins over the `Localizable` key.
    private var retryLabel: Text? {
        if let retryText { return retryText }
        if let retryTitle { return Text(retryTitle) }
        return nil
    }

    @ViewBuilder
    private var retryButton: some View {
        if let retryLabel, let onRetry {
            Button(action: onRetry) {
                retryLabel
                    .frame(minHeight: CYSpacing.minTouchTarget)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .font(.footnote)
            .accessibilityIdentifier(retryIdentifier ?? "")
        }
    }
}

/// A section that failed to load (MP `cy-inline-error` on a rail, card or list section) when the caller owns the
/// retry `Button` (its own action, identifier, disabled state or hidden retry). Draws exactly the `CYInlineError`
/// look — one section-error look in the kit: the red `exclamationmark.circle` footnote, then a borderless footnote
/// retry with a 44 pt row, side by side when it fits, stacked otherwise. A page-level failure is a
/// `ContentUnavailableView` (`CYStateActions`).
struct CYSectionFailure<Message: View, Actions: View>: View {
    /// ds-consistency r3 run 69: the offline variant is the kit offline look (`CYOfflineBanner` / `CYOfflineStrip`):
    /// secondary `wifi.slash` footnote, same borderless retry. Not an error, so not red.
    private let offline: Bool
    /// ds-consistency r3 run 70: optional secondary footnote under the message (MP cy-inline-error `sub`),
    /// e.g. "the rows you already have are kept". Secondary colour in both looks.
    private let detail: Text?
    private let message: () -> Message
    private let actions: () -> Actions

    init(
        offline: Bool = false,
        detail: Text? = nil,
        @ViewBuilder message: @escaping () -> Message,
        @ViewBuilder actions: @escaping () -> Actions
    ) {
        self.offline = offline
        self.detail = detail
        self.message = message
        self.actions = actions
    }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: CYSpacing.md) {
                failureLabel
                retry
            }
            VStack(alignment: .leading, spacing: CYSpacing.sm) {
                failureLabel
                retry
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
    }

    /// mp-states r3: a section that failed while the device has no path takes the offline look too (MP
    /// `cy-offline-banner` signal), without each caller threading reachability through its phase.
    private var showsOffline: Bool {
        offline || !SharedNetworkReachabilityState.shared.isOnline
    }

    /// The caller's `sub` line wins; offline with no `sub` adds 当前离线，联网后再试一次.
    private var detailText: Text? {
        if let detail { return detail }
        if showsOffline { return Text("cy.error.offlineDetail") }
        return nil
    }

    private var failureLabel: some View {
        Label {
            VStack(alignment: .leading, spacing: CYSpacing.xs) {
                message()
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let detailText {
                    detailText
                        .foregroundStyle(CYColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        } icon: {
            Image(systemName: showsOffline ? "wifi.slash" : "exclamationmark.circle")
                .accessibilityHidden(true)
        }
        .font(.footnote)
        .foregroundStyle(showsOffline ? CYColor.textSecondary : CYColor.dangerText)
    }

    private var retry: some View {
        actions()
            .buttonStyle(.borderless)
            .font(.footnote)
            .frame(minHeight: CYSpacing.minTouchTarget)
    }
}

// MARK: 4. Toast

public enum CYToastTone: Sendable, Hashable {
    case info
    case success
    case warning
    case undoable

    var systemImage: String {
        switch self {
        case .info: return "info.circle.fill"
        case .success: return "checkmark.circle.fill"
        case .warning: return "exclamationmark.triangle.fill"
        case .undoable: return "arrow.uturn.backward.circle.fill"
        }
    }

    var iconColor: Color {
        switch self {
        case .info: return .secondary
        case .success: return .green
        case .warning: return .orange
        case .undoable: return CYColor.brand
        }
    }
}

/// Floating pill toast (`cy-toast`; also named `CYToast`). `undoTitle` + `onUndo` is `toast.undo`.
public struct CYToastPill: View {
    private let messageKey: LocalizedStringKey?
    private let verbatim: String?
    private let tone: CYToastTone
    private let undoTitle: LocalizedStringKey?
    private let onUndo: (() -> Void)?

    public init(
        _ message: LocalizedStringKey,
        tone: CYToastTone = .info,
        undoTitle: LocalizedStringKey? = nil,
        onUndo: (() -> Void)? = nil
    ) {
        self.messageKey = message
        self.verbatim = nil
        self.tone = tone
        self.undoTitle = undoTitle
        self.onUndo = onUndo
    }

    public init(
        verbatim message: String,
        tone: CYToastTone = .info,
        undoTitle: LocalizedStringKey? = nil,
        onUndo: (() -> Void)? = nil
    ) {
        self.messageKey = nil
        self.verbatim = message
        self.tone = tone
        self.undoTitle = undoTitle
        self.onUndo = onUndo
    }

    public var body: some View {
        HStack(spacing: CYSpacing.sm) {
            Image(systemName: tone.systemImage)
                .font(.callout)
                .foregroundStyle(tone.iconColor)
                .accessibilityHidden(true)

            Group {
                if let verbatim {
                    Text(verbatim: verbatim)
                } else if let messageKey {
                    Text(messageKey)
                }
            }
            .font(.subheadline)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)

            if let undoTitle, let onUndo {
                Button(action: onUndo) {
                    Text(undoTitle)
                }
                .buttonStyle(CYDSButtonStyle(kind: .text, fullWidth: false))
            }
        }
        .padding(.horizontal, CYSpacing.lg)
        .padding(.vertical, CYSpacing.s2_5)
        .frame(maxWidth: 300)
        // G11 toast: a raised pill of the scheme (no shadow, no blur).
        .foregroundStyle(CYDS.Tone.text)
        .background(CYDS.Tone.raised, in: Capsule())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.updatesFrequently)
    }
}

/// Native r2 M4: with `nativeR2.island` on, every `cyToast` is a thin shim over `IslandCenter` (a `.status`
/// island at the top). The binding is handed to the island and cleared, exactly as the bottom pill cleared it.
/// Flag off: the pill below, which grows from the same top area (`enter` in, `exit` out).
private struct CYToastModifier: ViewModifier {
    @Binding var message: LocalizedStringKey?
    let tone: CYToastTone
    let undoTitle: LocalizedStringKey?
    let duration: Double
    let onUndo: (() -> Void)?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @ViewBuilder func body(content: Content) -> some View {
        if IslandCenter.isEnabled {
            content.onChange(of: message, initial: true) { _, next in
                guard let next else { return }
                CYToastIslandBridge.post(.localized(next), tone: tone, undoTitle: undoTitle, duration: duration, onUndo: onUndo)
                message = nil
            }
        } else {
            pill(content: content)
        }
    }

    private func pill(content: Content) -> some View {
        content.overlay(alignment: .top) {
            if let message {
                CYToastPill(message, tone: tone, undoTitle: undoTitle, onUndo: onUndo.map { action in
                    {
                        action()
                        self.message = nil
                    }
                })
                .padding(.horizontal, CYSpacing.pageHorizontal)
                .padding(.top, CYSpacing.sm)
                .transition(.cyIsland(reduceMotion: reduceMotion))
                .task(id: messageKeyId(message)) {
                    try? await Task.sleep(nanoseconds: UInt64(duration * 1_000_000_000))
                    guard !Task.isCancelled else { return }
                    withAnimation(CYMotion.token(.exit, reduceMotion: reduceMotion)) {
                        self.message = nil
                    }
                }
            }
        }
        // cloud-1209 springs item 7: in on the soft spring, out unchanged (the `exit` token, no rebound).
        .animation(message == nil ? CYMotion.token(.exit, reduceMotion: reduceMotion)
                                  : CYMotion.Strength.soft.resolved(reduceMotion: reduceMotion), value: message != nil)
    }

    private func messageKeyId(_ key: LocalizedStringKey) -> String {
        String(describing: key)
    }
}

private struct CYToastVerbatimModifier: ViewModifier {
    @Binding var message: String?
    let tone: CYToastTone
    let undoTitle: LocalizedStringKey?
    let duration: Double
    let onUndo: (() -> Void)?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @ViewBuilder func body(content: Content) -> some View {
        if IslandCenter.isEnabled {
            content.onChange(of: message, initial: true) { _, next in
                guard let next else { return }
                CYToastIslandBridge.post(.verbatim(next), tone: tone, undoTitle: undoTitle, duration: duration, onUndo: onUndo)
                message = nil
            }
        } else {
            pill(content: content)
        }
    }

    private func pill(content: Content) -> some View {
        content.overlay(alignment: .top) {
            if let message {
                CYToastPill(verbatim: message, tone: tone, undoTitle: undoTitle, onUndo: onUndo.map { action in
                    {
                        action()
                        self.message = nil
                    }
                })
                .padding(.horizontal, CYSpacing.pageHorizontal)
                .padding(.top, CYSpacing.sm)
                .transition(.cyIsland(reduceMotion: reduceMotion))
                .task(id: message) {
                    try? await Task.sleep(nanoseconds: UInt64(duration * 1_000_000_000))
                    guard !Task.isCancelled else { return }
                    withAnimation(CYMotion.token(.exit, reduceMotion: reduceMotion)) {
                        self.message = nil
                    }
                }
            }
        }
        // cloud-1209 springs item 7: in on the soft spring, out unchanged (the `exit` token, no rebound).
        .animation(message == nil ? CYMotion.token(.exit, reduceMotion: reduceMotion)
                                  : CYMotion.Strength.soft.resolved(reduceMotion: reduceMotion), value: message != nil)
    }
}

public extension View {
    /// Shows a short toast that grows out of the Dynamic Island area while `message` is non-nil, then clears it.
    func cyToast(message: Binding<LocalizedStringKey?>, duration: Double = 2.5) -> some View {
        modifier(CYToastModifier(message: message, tone: .info, undoTitle: nil, duration: duration, onUndo: nil))
    }

    /// Shows a toned floating pill toast with optional undo action.
    func cyToast(
        message: Binding<LocalizedStringKey?>,
        tone: CYToastTone = .info,
        undoTitle: LocalizedStringKey? = nil,
        duration: Double = 2.5,
        onUndo: (() -> Void)? = nil
    ) -> some View {
        modifier(CYToastModifier(message: message, tone: tone, undoTitle: undoTitle, duration: duration, onUndo: onUndo))
    }

    /// Shows a toned floating pill toast for an already localized runtime string.
    func cyToast(
        verbatimMessage: Binding<String?>,
        tone: CYToastTone = .info,
        undoTitle: LocalizedStringKey? = nil,
        duration: Double = 2.5,
        onUndo: (() -> Void)? = nil
    ) -> some View {
        modifier(CYToastVerbatimModifier(message: verbatimMessage, tone: tone, undoTitle: undoTitle, duration: duration, onUndo: onUndo))
    }
}

// MARK: - Empty illustration

/// Mini-program empty art. Generic is the `cy/empty` background plus figure (the tray slot).
/// Ticket and no-data are the other two shared empty illustrations.
struct CYEmptyIllustration: View {
    enum Kind { case generic, ticket, noData }

    var kind: Kind = .generic
    var size: CGFloat = 132

    var body: some View {
        ZStack {
            switch kind {
            case .generic:
                MPAsset.EmptyState.emptyStateBg
                    .resizable()
                    .scaledToFit()
                MPAsset.EmptyState.emptyStateFigure
                    .resizable()
                    .scaledToFit()
                    .padding(size * 0.08)
            case .ticket:
                MPAsset.EmptyState.iconTicketEmpty
                    .resizable()
                    .scaledToFit()
                    .padding(size * 0.18)
            case .noData:
                MPAsset.EmptyState.noData
                    .resizable()
                    .scaledToFit()
            }
        }
        .frame(width: size * 1.2, height: size * 1.1)
        .accessibilityHidden(true)
    }

    /// Symbol → illustration. `nil` keeps the themed state art (search stays the magnifier).
    static func kind(matching symbol: String) -> Kind? {
        switch symbol {
        case "tray": return .generic
        case "sparkles": return .noData
        case "ticket", "ticket.fill": return .ticket
        default: return nil
        }
    }
}

// MARK: - Previews (synthetic, preview-only)

#Preview("Shared states") {
    VStack(spacing: CYSpacing.lg) {
        CYOfflineBanner(onRetry: {})
        CYLoadingStateView(rows: 2)
        Spacer()
    }
}
