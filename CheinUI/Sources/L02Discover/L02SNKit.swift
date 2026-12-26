import SwiftUI
import CheinDesign
import CheinAssets

// Shared building blocks for my-likes / notifications / notify-settings (SavedNotify.swift).
// Revolut-style action sheet + dialog, glass nav bar with scroll edge, state box with busy retry,
// shimmer skeletons, banners, staggered rise, swipe row and settings cells — all from CheinDesign tokens.

// MARK: - Copy

enum L02SNCopy {
    static let saved = CheinCopy(zh: "我的收藏", en: "Saved")
    static let notifications = CheinCopy(zh: "通知", en: "Notifications")
    static let settings = CheinCopy(zh: "通知设置", en: "Notification settings")
    static let more = CheinCopy(zh: "更多", en: "More")
    static let login = CheinCopy(zh: "登录", en: "Sign in")
    static let refreshed = CheinCopy(zh: "已刷新", en: "Up to date")
    static let markAll = CheinCopy(zh: "全部标为已读", en: "Mark all as read")
    static let markedAll = CheinCopy(zh: "已全部标为已读", en: "All marked as read")
    static let markRead = CheinCopy(zh: "标为已读", en: "Mark as read")
    static let markedRead = CheinCopy(zh: "已标为已读", en: "Marked as read")
    static let read = CheinCopy(zh: "已读", en: "Read")
    static let pin = CheinCopy(zh: "置顶", en: "Pin")
    static let pinned = CheinCopy(zh: "已置顶", en: "Pinned")
    static let mute = CheinCopy(zh: "静音", en: "Mute")
    static let muted = CheinCopy(zh: "已静音，@提及仍会提醒", en: "Muted. @mentions still notify you")
    static let deleteNotice = CheinCopy(zh: "删除这条通知", en: "Delete this notification")
    static let unsave = CheinCopy(zh: "取消收藏", en: "Remove from favorites")
    static let unsaved = CheinCopy(zh: "已取消收藏", en: "Removed from saved")
    static let postActions = CheinCopy(zh: "帖文操作", en: "Post actions")
    static let deniedLine = CheinCopy(zh: "系统通知已关闭，下面的提醒都收不到", en: "System notifications are off, so you won't get any reminders below")
}

// MARK: - Tabs (P.ui.seg 'fill': equal-width labels, 36 × 3 pt bar that springs to the selected tab)

struct L02SNTabs: View {
    let titles: [String]
    @Binding var selection: Int
    var inactiveInk: Color = CheinColor.textTertiary
    @Namespace private var bar
    @State private var taps = 0

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(titles.enumerated()), id: \.offset) { index, title in
                let on: Bool = selection == index
                Button {
                    guard selection != index else { return }
                    taps += 1
                    withAnimation(CheinMotion.pop) { selection = index }
                } label: {
                    Text(title)
                        .font(.chein(.subhead, weight: on ? .bold : .semibold))
                        .foregroundStyle(on ? CheinColor.textPrimary : inactiveInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .padding(.horizontal, CheinRadius.xs / 4)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .overlay(alignment: .bottom) {
                            if on {
                                RoundedRectangle(cornerRadius: CheinRadius.xs / 4, style: .continuous)
                                    .fill(CheinColor.textPrimary)
                                    .frame(width: CheinSpace.sectionTop + CheinRadius.xs - 2, height: 3)
                                    .matchedGeometryEffect(id: "l02sn.tab.bar", in: bar)
                                    .offset(y: 1)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(L02PressStyle())
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(CheinColor.textPrimary.opacity(0.08))
                .frame(height: 1)
                .allowsHitTesting(false)
        }
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .contain)
        .cheinHaptic(.selection, trigger: taps)
    }
}

// MARK: - Glass buttons + nav

struct L02SNGlassButton: View {
    let system: String
    let label: CheinCopy
    var tint: Color = CheinColor.textPrimary
    var haptic: CheinHaptic = .selection
    /// `.glass-btn` is 44 pt; the saved-card actions (`.home-search-fav .ac .glass-btn`) are 40 pt.
    var size: CGFloat = CheinHit.minimum
    /// 分享 with a single choice (live): the system share sheet opens at once with this name, text and link, the same as
    /// the share sheet held; `action` is not called.
    var share: L02SavedShare? = nil
    let action: () -> Void
    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    private var hitPad: CGFloat { max(0, (CheinHit.minimum - size) / 2) }

    var body: some View {
        Group {
            if let share {
                CheinShareNow(title: share.name, text: share.text, link: share.link) { face }
                    .simultaneousGesture(TapGesture().onEnded { taps += 1 })
            } else {
                Button {
                    taps += 1
                    action()
                } label: {
                    face
                }
            }
        }
        .buttonStyle(L02PressStyle(scale: 0.9))
        .accessibilityLabel(Text(label.text(lang)))
        .cheinHaptic(haptic, trigger: taps)
    }

    private var face: some View {
        Image(systemName: system)
            .font(.chein(size < CheinHit.minimum ? .subhead : .body, weight: .semibold))
            .foregroundStyle(tint)
            .frame(width: size, height: size)
            .background(.ultraThinMaterial, in: Circle())
            .overlay(Circle().stroke(CheinColor.secondaryFill, lineWidth: 0.5))
            // A disc smaller than 44 pt keeps its drawn size in the layout but a 44 pt hit area.
            .padding(hitPad)
            .contentShape(Rectangle())
            .padding(-hitPad)
    }
}

/// The page title on the system bar (large on a section root, inline on a detail), the lane back at a stack root
/// (a pushed page has the system back) and the trailing actions.
struct L02SNBar<Trailing: View>: ViewModifier {
    let title: String
    var large = true
    let onBack: () -> Void
    /// The trailing buttons bring their own glass disc (`L02SNGlassButton`, `L02TAGlassButton`): iOS 26 must not put
    /// them in one more capsule (`l02OwnGlass`, as home-feed). A plain button (activity-list ⋯) keeps the bar's glass.
    var ownGlass = false
    /// False while the page has no trailing action right now (official events, live): no item, so no empty disc.
    var showsTrailing = true
    @ViewBuilder var trailing: () -> Trailing
    @Environment(\.l02Pushed) private var pushed
    @Environment(\.cheinPushedPage) private var hostPushed

    /// An item with no content still draws an empty glass circle, so a missing back or trail adds no item.
    func body(content: Content) -> some View {
        content
            .navigationTitle(title)
            .l02TitleMode(large: large)
            .toolbar {
                if !pushed && !hostPushed {
                    ToolbarItem(placement: .l02Lead) { CheinBackButton(action: onBack) }
                }
                if showsTrailing && Trailing.self != EmptyView.self && ownGlass {
                    ToolbarItem(placement: .l02Trail) {
                        HStack(spacing: CheinSpace.cardGap / 2) { trailing() }
                    }
                    .l02OwnGlass()
                }
                if showsTrailing && Trailing.self != EmptyView.self && !ownGlass {
                    ToolbarItem(placement: .l02Trail) {
                        HStack(spacing: CheinSpace.cardGap / 2) { trailing() }
                    }
                }
            }
    }
}

extension View {
    func l02SNBar<Trailing: View>(_ title: String, large: Bool = true, ownGlass: Bool = false, showsTrailing: Bool = true, onBack: @escaping () -> Void, @ViewBuilder trailing: @escaping () -> Trailing) -> some View {
        modifier(L02SNBar(title: title, large: large, onBack: onBack, ownGlass: ownGlass, showsTrailing: showsTrailing, trailing: trailing))
    }

    func l02SNBar(_ title: String, large: Bool = true, onBack: @escaping () -> Void) -> some View {
        l02SNBar(title, large: large, onBack: onBack) { EmptyView() }
    }

    func l02TitleMode(large: Bool) -> some View {
        #if os(iOS)
        navigationBarTitleDisplayMode(large ? .large : .inline)
        #else
        self
        #endif
    }
}

extension ToolbarContent {
    /// Drops the shared iOS 26 glass capsule behind a toolbar item, so a badge past a button's corner is not clipped.
    @ToolbarContentBuilder
    func l02OwnGlass() -> some ToolbarContent {
        if #available(iOS 26.0, macOS 26.0, *) {
            self.sharedBackgroundVisibility(.hidden)
        } else {
            self
        }
    }
}

extension ToolbarItemPlacement {
    static var l02Lead: ToolbarItemPlacement {
        #if os(iOS)
        .topBarLeading
        #else
        .navigation
        #endif
    }

    static var l02Trail: ToolbarItemPlacement {
        #if os(iOS)
        .topBarTrailing
        #else
        .primaryAction
        #endif
    }
}

// MARK: - Pills (Revolut pop-up buttons; primary = white pill, no blue text)

enum L02SNPillKind {
    case primary
    case grey
    case danger
    case ghost
}

struct L02SNPill: View {
    let title: String
    var kind: L02SNPillKind = .grey
    var busy = false
    var compact = false
    var haptic: CheinHaptic = .medium
    /// `.state-box .btn{height:44px;padding:0 22px}`
    var boxed = false
    let action: () -> Void
    @State private var taps = 0

    private var minHeight: CGFloat {
        if boxed { return CheinHit.minimum }
        return compact ? CheinHit.minimum - CheinRadius.xs : CheinSpace.cta
    }

    private var fill: Color {
        switch kind {
        case .primary: return CheinColor.primaryFill
        case .ghost: return CheinColor.secondaryFill.opacity(0.5)
        default: return CheinColor.secondaryFill
        }
    }

    private var ink: Color {
        switch kind {
        case .primary: return CheinColor.primaryText
        case .danger: return CheinColor.destructive
        case .ghost: return CheinColor.textSecondary
        case .grey: return CheinColor.textPrimary
        }
    }

    var body: some View {
        Button {
            guard !busy else { return }
            taps += 1
            action()
        } label: {
            ZStack {
                Text(title)
                    .font(.chein(compact ? .subhead : .body, weight: .semibold))
                    .foregroundStyle(ink)
                    .lineLimit(1)
                    .opacity(busy ? 0 : 1)
                if busy {
                    ProgressView().tint(ink)
                }
            }
            .padding(.horizontal, boxed ? CheinSpace.side + CheinRadius.xs - 2 : (compact ? CheinSpace.side : CheinSpace.titleToContent))
            .frame(maxWidth: compact ? nil : CGFloat.infinity, minHeight: minHeight)
            .background(fill, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(L02PressStyle(scale: 0.97))
        .frame(minHeight: CheinHit.minimum)
        .cheinHaptic(haptic, trigger: taps)
        .accessibilityLabel(Text(title))
    }
}

// MARK: - Action sheet (Revolut card: grab, title, pills, ghost cancel; drag down to dismiss)

struct L02SNSheetRow: Identifiable {
    let id = UUID()
    let title: CheinCopy
    var destructive = false
    let action: () -> Void
}

struct L02SNActionSheet: View {
    var title: CheinCopy?
    var message: CheinCopy?
    let rows: [L02SNSheetRow]
    let onClose: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        CheinActionsHost(
            title?.text(lang),
            message: message?.text(lang),
            actions: rows.map { row in
                CheinPopupAction(row.title.text(lang), role: row.destructive ? .destructive : .standard) {
                    onClose()
                    row.action()
                }
            },
            cancel: L02Copy.cancel.text(lang),
            onClose: onClose
        )
    }
}

// MARK: - Dialog (Revolut centred card, stacked pills)

struct L02SNDialog: View {
    let title: CheinCopy
    var message: CheinCopy?
    let ok: CheinCopy
    var cancel: CheinCopy? = L02Copy.cancel
    var danger = false
    let onOK: () -> Void
    var onCancel: () -> Void = {}
    let onClose: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        CheinAlertHost(
            title.text(lang),
            message: message?.text(lang),
            actions: [CheinPopupAction(ok.text(lang), role: danger ? .destructive : .standard) {
                onClose()
                onOK()
            }],
            cancel: cancel?.text(lang),
            showsCancel: cancel != nil,
            onClose: {
                onClose()
                onCancel()
            }
        )
    }
}

// MARK: - State box (P.ui.empty / error / signedOut)

struct L02SNStateBox: View {
    let symbol: String
    let title: String
    var detail: String?
    var actionTitle: String?
    var primary = true
    var busy = false
    var action: (() -> Void)?

    // `.state-box{margin:28px 16px;padding:32px 22px;border-radius:22px;gap:14px}`, `.ico` 56 pt
    var body: some View {
        VStack(spacing: CheinRadius.s + 2) {
            L02HaloTile(symbol: symbol)
            Text(title)
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .l02Wrap()
            if let detail, !detail.isEmpty {
                Text(detail)
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .l02Wrap()
            }
            if let actionTitle, let action {
                L02SNPill(title: actionTitle, kind: primary ? .primary : .grey, busy: busy, compact: true, boxed: true, action: action)
                    .padding(.top, CheinRadius.xs + 2)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, CheinSpace.sectionTop + 2)
        .padding(.horizontal, CheinSpace.side + CheinRadius.xs - 2)
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinSpace.sectionTop - 2)
        .transition(.opacity.combined(with: .scale(scale: 0.96)))
    }
}

// MARK: - Banner (.banner / .banner.err)

struct L02SNBanner: View {
    let symbol: String
    let text: String
    var error = true
    var actionTitle: String?
    var action: (() -> Void)?
    var busy = false

    private var ink: Color { error ? CheinColor.destructive : CheinColor.warning }

    var body: some View {
        HStack(spacing: CheinRadius.xs) {
            Image(systemName: symbol)
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(ink)
                .accessibilityHidden(true)
            Text(text)
                .font(.chein(.footnote))
                .foregroundStyle(ink)
                .l02Wrap()
                .frame(maxWidth: .infinity, alignment: .leading)
            if let actionTitle, let action {
                if busy {
                    ProgressView().tint(ink).frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                } else {
                    L02TextButton(title: actionTitle, action: action)
                }
            }
        }
        .padding(.horizontal, CheinSpace.side - CheinRadius.xs / 4)
        .padding(.vertical, actionTitle == nil ? CheinRadius.s : 0)
        .background(ink.opacity(0.14), in: CheinRadius.continuous(CheinRadius.s))
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isStaticText)
    }
}

// MARK: - Skeleton shimmer (.sk)

struct L02SNShimmer: View {
    var height: CGFloat = CheinSpace.rowHeight
    var radius: CGFloat = CheinRadius.m
    var circle = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var glow = false

    var body: some View {
        Group {
            if circle {
                Circle().fill(CheinColor.surface)
            } else {
                RoundedRectangle(cornerRadius: radius, style: .continuous).fill(CheinColor.surface)
            }
        }
        .frame(height: height)
        .opacity(glow ? 0.55 : 1)
        .animation(reduceMotion ? nil : CheinMotion.push.repeatForever(autoreverses: true), value: glow)
        .onAppear { glow = true }
        .accessibilityHidden(true)
    }
}

// MARK: - Staggered rise (rise keyframe, i * 50 ms)

@MainActor
struct L02SNRise: @preconcurrency ViewModifier {
    let index: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var on = false

    /// Only the first rows rise in. The list is lazy, so a later row appears while the player scrolls: it shows at once
    /// (no opacity, no offset, no delay), never a gap.
    static let entering = 9

    private var shown: Bool { on || reduceMotion || index >= Self.entering }

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown ? 0 : CheinSpace.cardGap + CheinRadius.xs / 4)
            .onAppear {
                guard !on, index < Self.entering else { return }
                Task {
                    try? await Task.sleep(nanoseconds: UInt64(index) * (L02Timing.beat / 10))
                    withAnimation(CheinMotion.pop) { on = true }
                }
            }
    }
}

extension View {
    func l02SNRise(_ index: Int) -> some View { modifier(L02SNRise(index: index)) }
}

// MARK: - Placeholder art (no bundled photos in the package)

struct L02SNArt: View {
    let seed: Int
    var symbol = "photo"

    private var colors: [Color] {
        let pool: [Color] = [CheinColor.accent, CheinColor.textSecondary, CheinColor.success, CheinColor.warning]
        let a = pool[abs(seed) % pool.count]
        let b = pool[abs(seed + 1) % pool.count]
        return [a.opacity(0.55), b.opacity(0.25), CheinColor.surface]
    }

    var body: some View {
        ZStack {
            CheinColor.surface
            LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
            Image(systemName: symbol)
                .font(.chein(.title2))
                .foregroundStyle(CheinColor.textTertiary)
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Swipe row (zz-ix.js swipeable: drag right → 已读 (84 pt); drag left → 置顶 · 静音 · 删除 (3 × 72 pt);
// a left swipe past 62 % of the row deletes, the red action stretching across the row first)

/// Fills for the swipe actions: the mute grey and the pin grey (U10: neutral greys under a white glyph).
struct L02SNFill: View {
    enum Kind {
        case purple
        case grey
    }

    let kind: Kind

    var body: some View {
        switch kind {
        case .purple:
            CheinColor.swipeMute
        case .grey:
            CheinColor.swipePin
        }
    }
}

struct L02SNSwipe<Content: View>: View {
    let onRead: () -> Void
    var onPin: (() -> Void)?
    var onMute: (() -> Void)?
    let onDelete: () -> Void
    @ViewBuilder var content: () -> Content
    @Environment(\.cheinLang) private var lang
    @State private var offset: CGFloat = 0
    @State private var base: CGFloat = 0
    @State private var locked = false
    @State private var width: CGFloat = 0
    @State private var full = false
    @State private var readTaps = 0
    @State private var pinTaps = 0
    @State private var muteTaps = 0
    @State private var deleteTaps = 0
    @State private var armTaps = 0

    /// `.sw-wrap .b{width:72px}`
    private var button: CGFloat { CheinSpace.fieldHeight + CheinRadius.s + 2 }
    /// left reveal (`to = 84`) and rubber-band start (90)
    private var readReveal: CGFloat { button + CheinRadius.s }
    private var rubber: CGFloat { readReveal + CheinRadius.xs - 2 }
    /// right reveal (`to = -216`, or one button when only delete is offered)
    private var trailingReveal: CGFloat { button * CGFloat(trailingCount) }
    private var trailingCount: Int { 1 + (onPin == nil ? 0 : 1) + (onMute == nil ? 0 : 1) }
    /// `x < -60` / `x > 60` snap thresholds
    private var snap: CGFloat { CheinSpace.fieldHeight + 2 }

    var body: some View {
        content()
            .background(CheinColor.ground)
            .offset(x: offset)
            .overlay {
                if offset != 0 {
                    Color.clear
                        .contentShape(Rectangle())
                        .cheinScrimButton { settle(0) }
                }
            }
            .background { actions }
            .clipped()
        .background {
            GeometryReader { geo in
                Color.clear
                    .onAppear { width = geo.size.width }
                    .onChange(of: geo.size.width) { _, next in width = next }
            }
        }
        .simultaneousGesture(drag)
        .cheinHaptic(.selection, trigger: readTaps)
        .cheinHaptic(.light, trigger: pinTaps)
        .cheinHaptic(.selection, trigger: muteTaps)
        .cheinHaptic(.medium, trigger: deleteTaps)
        .cheinHaptic(.light, trigger: armTaps)
        .accessibilityAction(named: Text(L02SNCopy.markRead.text(lang))) { onRead() }
        // An action the row does not offer is not offered to VoiceOver either.
        .modifier(L02SNOptionalAction(name: L02SNCopy.pin.text(lang), action: onPin))
        .modifier(L02SNOptionalAction(name: L02SNCopy.mute.text(lang), action: onMute))
        .accessibilityAction(named: Text(L02Copy.delete.text(lang))) { commitDelete() }
    }

    private var actions: some View {
        HStack(spacing: 0) {
            if offset > 0 {
                Button {
                    readTaps += 1
                    settle(0)
                    onRead()
                } label: {
                    actionFace(L02SNCopy.read, "checkmark", AnyView(CheinColor.accent))
                        .frame(width: max(readReveal, offset))
                }
                .buttonStyle(.plain)
            }
            Spacer(minLength: 0)
            if offset < 0 {
                if full {
                    deleteButton
                        .frame(width: max(trailingReveal, -offset))
                        .transition(.opacity)
                } else {
                    if let onPin {
                        Button {
                            pinTaps += 1
                            settle(0)
                            onPin()
                        } label: {
                            actionFace(L02SNCopy.pin, "pin.fill", AnyView(L02SNFill(kind: .grey)))
                                .frame(width: button)
                        }
                        .buttonStyle(.plain)
                    }
                    if let onMute {
                        Button {
                            muteTaps += 1
                            settle(0)
                            onMute()
                        } label: {
                            actionFace(L02SNCopy.mute, "bell.slash.fill", AnyView(L02SNFill(kind: .purple)))
                                .frame(width: button)
                        }
                        .buttonStyle(.plain)
                    }
                    deleteButton
                        .frame(width: max(button, -offset - button * CGFloat(trailingCount - 1)))
                }
            }
        }
        .animation(CheinMotion.glass, value: full)
    }

    private var deleteButton: some View {
        Button { commitDelete() } label: {
            actionFace(L02Copy.delete, "trash.fill", AnyView(CheinColor.swipeDelete), trailing: full)
        }
        .buttonStyle(.plain)
    }

    private func actionFace(_ title: CheinCopy, _ symbol: String, _ fill: AnyView, trailing: Bool = false) -> some View {
        VStack(spacing: CheinRadius.xs / 2) {
            Image(systemName: symbol)
                .font(.chein(.body, weight: .semibold))
            Text(title.text(lang))
                .font(.chein(.caption, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .foregroundStyle(CheinColor.textPrimary)
        // `.sw-full .b.red{align-items:flex-end;padding-right:24px}`
        .padding(.trailing, trailing ? CheinSpace.titleToContent : 0)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: trailing ? .trailing : .center)
        .background(fill)
        .contentShape(Rectangle())
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: CheinRadius.s)
            .onChanged { value in
                let dx: CGFloat = value.translation.width
                let dy: CGFloat = value.translation.height
                if !locked {
                    guard abs(dx) > CheinRadius.xs + 2, abs(dx) > abs(dy) * 1.4 else { return }
                    locked = true
                }
                var x: CGFloat = base + dx
                if x > rubber { x = rubber + (x - rubber) * 0.3 }
                let past: Bool = width > 0 && x < -width * 0.62
                if past != full {
                    full = past
                    armTaps += 1
                }
                var tx = Transaction()
                tx.disablesAnimations = true
                withTransaction(tx) { offset = x }
            }
            .onEnded { _ in
                guard locked else { return }
                locked = false
                if full {
                    full = false
                    commitDelete()
                    return
                }
                if offset < -snap {
                    settle(-trailingReveal)
                } else if offset > snap {
                    settle(readReveal)
                } else {
                    settle(0)
                }
            }
    }

    private func settle(_ to: CGFloat) {
        base = to
        withAnimation(CheinMotion.swipeBackCancel) { offset = to }
    }

    private func commitDelete() {
        deleteTaps += 1
        base = 0
        withAnimation(CheinMotion.swipeBackFinish) { offset = -max(width, CheinSpace.rowHeight * 6) }
        Task {
            try? await Task.sleep(nanoseconds: L02Timing.beat / 3)
            onDelete()
            full = false
            offset = 0
        }
    }
}

// MARK: - Settings cells (.group / .cell, Revolut rhythm from the proto.css token block: 62 pt rows, 12 × 18 padding,
// 16 pt gap, 40 pt round icon wells, no separators; groups are 22 pt cards with 6 pt inner padding)

/// `.group{margin:0 16px 16px;border-radius:22px;padding:6px 0}`
struct L02SNGroup<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0, content: content)
            .padding(.vertical, CheinRadius.xs - 2)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.cardGap)
    }
}

/// `.group-title{margin:30px 20px 12px;font:600 15px;color:var(--ink2)}`
struct L02SNGroupTitle: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.chein(.subhead, weight: .semibold))
            .foregroundStyle(CheinColor.textSecondary)
            .l02Wrap()
            .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 2)
            .padding(.top, CheinSpace.sectionTop - CheinSpace.cardGap)
            .padding(.bottom, CheinRadius.s)
            .accessibilityAddTraits(.isHeader)
    }
}

struct L02SNCellIcon: View {
    let system: String

    var body: some View {
        Image(systemName: system)
            .font(.chein(.body, weight: .semibold))
            .foregroundStyle(CheinColor.textPrimary)
            .frame(width: CheinHit.minimum - CheinRadius.xs / 2, height: CheinHit.minimum - CheinRadius.xs / 2)
            .background(CheinColor.raised, in: Circle())
            .accessibilityHidden(true)
    }
}

struct L02SNCellText: View {
    let title: String
    var sub: String?

    var body: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs / 2 - 1) {
            Text(title)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .l02Wrap()
            if let sub, !sub.isEmpty {
                Text(sub)
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textTertiary)
                    .l02Wrap()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct L02SNToggleCell: View {
    let title: String
    var sub: String?
    var symbol: String?
    @Binding var isOn: Bool
    var locked = false
    var onLocked: () -> Void = {}

    var body: some View {
        HStack(spacing: CheinSpace.side) {
            if let symbol { L02SNCellIcon(system: symbol) }
            L02SNCellText(title: title, sub: sub)
            Toggle(title, isOn: $isOn)
                .labelsHidden()
                // a1-skin-1219f.js `.toggle.on`: the kit switch (grey `switchOn` track since U10, the white knob stays visible).
                .toggleStyle(CheinToggleStyle())
                .allowsHitTesting(!locked)
                .opacity(locked ? 0.45 : 1)
        }
        .padding(.horizontal, CheinSpace.side + 2)
        .padding(.vertical, CheinRadius.s)
        .frame(minHeight: CheinSpace.rowHeight)
        .contentShape(Rectangle())
        .onTapGesture {
            if locked { onLocked() }
        }
        .cheinHaptic(.selection, trigger: isOn)
        .accessibilityElement(children: .combine)
    }
}

struct L02SNValueCell: View {
    let title: String
    var symbol: String?
    let value: String
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            HStack(spacing: CheinSpace.side) {
                if let symbol { L02SNCellIcon(system: symbol) }
                L02SNCellText(title: title)
                Text(value)
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textTertiary)
                    .multilineTextAlignment(.trailing)
                    .l02Wrap()
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, CheinSpace.side + 2)
            .padding(.vertical, CheinRadius.s)
            .frame(minHeight: CheinSpace.rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(L02SNCellPress())
        .cheinHaptic(.selection, trigger: taps)
    }
}

struct L02SNCellPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(CheinColor.secondaryFill.opacity(configuration.isPressed ? 0.6 : 0))
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

struct L02SNSeparator: View {
    var inset: CGFloat = CheinSpace.side

    var body: some View {
        Rectangle()
            .fill(CheinColor.secondaryFill)
            .frame(height: 0.5)
            .padding(.leading, inset)
            .accessibilityHidden(true)
    }
}

/// A named VoiceOver action only when there is something to run.
private struct L02SNOptionalAction: ViewModifier {
    let name: String
    let action: (() -> Void)?

    @ViewBuilder
    func body(content: Content) -> some View {
        if let action {
            content.accessibilityAction(named: Text(name), action)
        } else {
            content
        }
    }
}

// MARK: - Face

/// A real person's picture: their own server picture, else the first letter of the name on a raised disc
/// (as im-list `U3ImListFace` draws a conversation without a picture). Never the sample avatar.
struct L02SNFace: View {
    let name: String
    let url: String?
    let size: CGFloat

    var body: some View {
        Group {
            if let link = L02LivePicture.link(url) {
                CheinRemotePicture(url: link) { _ in letter }
            } else {
                letter
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        // u3-allin-1226: a fixed letter circle caps its letter at .xxxLarge.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .accessibilityHidden(true)
    }

    private var letter: some View {
        ZStack {
            Circle().fill(CheinPaper.raised)
            Text(Self.initial(name))
                .font(.chein(.subhead, weight: .bold))
                .foregroundStyle(CheinPaper.ink)
                .minimumScaleFactor(0.6)
        }
    }

    /// The first character of the trimmed name, upper-cased; empty for a blank name.
    static func initial(_ name: String) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let first = trimmed.first else { return "" }
        return String(first).uppercased()
    }
}
