import SwiftUI
import CheinDesign
#if os(iOS)
import UIKit.UIGestureRecognizerSubclass
#endif

/// One swipe action behind a 消息 row (`.msgx-acts` buttons, 72 pt each).
struct L06IMListSwipe: Identifiable {
    let id: String
    let title: CheinCopy
    let symbol: String
    let tint: Color
    let run: () -> Void
}

enum L06IMListMetric {
    /// `.msgx-acts button { width: 72px }`
    static let action: CGFloat = CheinHit.minimum + CheinRadius.l
    /// `.msgx-kb` 20 pt badge with a 2.5 pt ring.
    static let kindBadge: CGFloat = CheinRadius.m
    /// `.msgx-dot` 10 pt unread dot.
    static let dot: CGFloat = CheinRadius.s - 2
    /// `.channel-conv .avw` 60 pt avatar.
    static let avatar: CGFloat = 60
    /// `.channel-conv .row { padding: 14px 16px }`
    static let rowInset: CGFloat = 14
    /// `.channel-conv .tx { gap: 4px }`
    static let lineGap: CGFloat = 4
    /// `.channel-conv .tp { gap: 6px }`, also the chip's side padding.
    static let tagGap: CGFloat = 6
    /// `.channel-tag { border-radius: 5px }`
    static let tagRadius: CGFloat = 5
    /// `.badge` 20 pt.
    static let badge: CGFloat = 20
}

/// A 消息 row: tap opens, long-press (0.48 s) opens the full action list, swipe left reveals the actions
/// with the prototype's rubber band (x0.25 past the right edge, x0.3 past the action width) and snaps open past 40 %.
@MainActor
struct L06IMListRow: View {
    let item: L06IMListItem
    let actions: [L06IMListSwipe]
    let isOpen: Bool
    let highlighted: Bool
    let onOpenChange: (Bool) -> Void
    let onTap: () -> Void
    let onHold: () -> Void

    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var offset: CGFloat = 0
    @State private var start: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var axis: Axis?
    @State private var pressing = false
    @GestureState private var legacyDown = false

    private var reveal: CGFloat { CGFloat(actions.count) * L06IMListMetric.action }

    var body: some View {
        interactiveCard
            .cheinRowSwipe(changed: moveRow, ended: finishRow)
            .offset(x: offset)
            .frame(maxWidth: .infinity)
            .background(alignment: .trailing) {
                if offset < 0 {
                    strip
                        .frame(width: -offset, alignment: .trailing)
                        .clipped()
                        .allowsHitTesting(isOpen && axis == nil && offset == -reveal)
                }
            }
            .clipped()
            .overlay {
                Rectangle()
                    .strokeBorder(CheinColor.accent, lineWidth: 1.5)
                    .opacity(highlighted ? 1 : 0)
                    .allowsHitTesting(false)
            }
            .animation(reduce ? nil : CheinMotion.glass, value: highlighted)
            .onChange(of: isOpen) { _, open in
                if !open {
                    if axis == .horizontal { axis = .vertical }
                    if offset != 0 { settle(false) }
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel(Text(accessibilityText))
            .accessibilityAction { onTap() }
            .accessibilityActions {
                ForEach(actions) { action in
                    Button(action.title.text(lang)) { performSwipe(action) }
                }
            }
    }

    private var accessibilityText: String {
        var parts = [item.title.text(lang)]
        if let preview = item.preview { parts.append(preview.text(lang)) }
        parts.append(L06IMListClock.label(item.at).text(lang))
        if item.unread > 0 { parts.append(CheinCopy(zh: "未读", en: "Unread").text(lang)) }
        if item.muted { parts.append(CheinCopy(zh: "已开启免打扰", en: "Muted").text(lang)) }
        if let invite = item.invite { parts.append(invite.status.text(lang)) }
        if let delivery = L06UnservedGate.delivery(item.delivery) { parts.append(delivery.label.text(lang)) }
        return parts.joined(separator: lang == .zh ? "，" : ", ")
    }

    // MARK: swipe actions

    private func performSwipe(_ action: L06IMListSwipe) {
        settle(false)
        action.run()
    }

    private var strip: some View {
        HStack(spacing: 0) {
            ForEach(actions) { action in
                Button {
                    performSwipe(action)
                } label: {
                    VStack(spacing: CheinRadius.xs / 2) {
                        Image(systemName: action.symbol)
                            .font(.chein(.body, weight: .semibold))
                        Text(action.title.text(lang))
                            .font(.chein(.caption, weight: .semibold))
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, CheinRadius.xs / 2)
                    .frame(width: L06IMListMetric.action)
                    .frame(maxHeight: .infinity)
                    .background(action.tint)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L06PressStyle())
                .accessibilityHidden(true)
            }
        }
    }

    // MARK: the row

    @ViewBuilder
    private var interactiveCard: some View {
        #if os(iOS)
        if #available(iOS 18.0, *) {
            card.gesture(L06RowHold(pressing: { pressing = $0 }, tap: tap, hold: hold))
        } else {
            legacyCard
        }
        #else
        legacyCard
        #endif
    }

    private var legacyCard: some View {
        card.gesture(
            LongPressGesture(minimumDuration: 0.48, maximumDistance: CheinRadius.xs)
                .updating($legacyDown) { value, state, _ in state = value }
                .exclusively(before: TapGesture())
                .onEnded { result in
                    switch result {
                    case .first: hold()
                    case .second: tap()
                    }
                }
        )
        .onChange(of: legacyDown) { _, down in pressing = down }
    }

    /// `.channel-conv .row` — full-bleed black row, 14 / 16 padding, 60 pt avatar, 12 pt gap; two lines 4 pt apart:
    /// 17 pt bold title + tags + 13 pt time, then the 15 pt preview + unread badge.
    private var card: some View {
        let stacked = AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
        let heading = typeSize.isAccessibilitySize ? stacked : AnyLayout(HStackLayout(alignment: .center, spacing: L06IMListMetric.tagGap))
        let detail = typeSize.isAccessibilitySize ? stacked : AnyLayout(HStackLayout(alignment: .center, spacing: CheinRadius.xs))
        return HStack(alignment: typeSize.isAccessibilitySize ? .top : .center, spacing: CheinRadius.s) {
            avatar
            VStack(alignment: .leading, spacing: L06IMListMetric.lineGap) {
                heading {
                    L06Label(item.title, style: .body, weight: .bold)
                        .layoutPriority(1)
                    tags
                    if !typeSize.isAccessibilitySize { Spacer(minLength: CheinRadius.xs / 2) }
                    Text(L06IMListClock.label(item.at).text(lang))
                        .font(.chein(.footnote))
                        .monospacedDigit()
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: true)
                }
                // No line: the detail row is left out (the title centres on the avatar, the row keeps its height),
                // unless it carries the unread badge or 已读, which stay where the prototype puts them.
                if item.preview != nil || hasTrailing {
                    detail {
                        previewText
                            .frame(maxWidth: .infinity, alignment: .leading)
                        trailing
                    }
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, L06IMListMetric.rowInset)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.settingsGround)
        .overlay {
            CheinColor.surface
                .opacity(pressing ? 0.6 : 0)
                .allowsHitTesting(false)
        }
        .animation(reduce ? nil : CheinMotion.press, value: pressing)
        .contentShape(Rectangle())
    }

    /// Whether `trailing` draws anything (unread badge, 已读, invite or delivery state).
    private var hasTrailing: Bool {
        switch item.kind {
        case .conv: return item.unread > 0 || L06UnservedGate.showsReadPill(mineLast: item.mineLast, lastRead: item.lastRead)
        case .note: return item.unread > 0
        case .invite, .outvite: return false
        case .sent: return L06UnservedGate.delivery(item.delivery) != nil
        }
    }

    private var previewText: some View {
        let body = Text(item.preview?.text(lang) ?? "").foregroundStyle(CheinColor.textSecondary)
        let line = item.mineLast ? Text(CheinCopy(zh: "你：", en: "You: ").text(lang)).foregroundStyle(CheinColor.textSecondary) + body : body
        return line
            .font(.chein(.subhead))
            .lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
            .truncationMode(.tail)
    }

    /// Title-line chips (`.channel-tag`): 官方 blue, invite status (待确认 / 已接受 / 已拒绝) tinted, 系统 / 已发送 grey.
    @ViewBuilder
    private var tags: some View {
        if item.official {
            pill(CheinCopy(zh: "官方", en: "Official"), tone: .official, symbol: "checkmark.seal.fill")
        }
        if let invite = item.invite {
            // Invite status in the reference: a 6 pt tone dot and the status in secondary ink, no chip.
            HStack(spacing: 4) {
                Circle()
                    .fill(invite.tone.ink)
                    .frame(width: 6, height: 6)
                    .accessibilityHidden(true)
                Text(invite.status.text(lang))
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinColor.textSecondary)
                    .contentTransition(.opacity)
            }
            .fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: true)
        }
        if item.muted {
            Image(systemName: "bell.slash")
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .accessibilityLabel(Text(CheinCopy(zh: "已开启免打扰", en: "Muted").text(lang)))
        }
        if item.system {
            tag(CheinCopy(zh: "系统", en: "System"))
        }
        if item.isSent {
            tag(CheinCopy(zh: "已发送", en: "Sent"), symbol: "paperplane")
        }
    }

    @ViewBuilder
    private var trailing: some View {
        switch item.kind {
        case .conv:
            if item.unread > 0 {
                // `.badge` — 20 pt, 8 pt corners, red (grey when muted), 12 pt semibold white.
                Text(item.unread > 99 ? "99+" : "\(item.unread)")
                    .font(.chein(.caption, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(item.muted ? CheinColor.textPrimary : CheinColor.primaryText)
                    .padding(.horizontal, L06IMListMetric.tagGap)
                    .frame(minWidth: L06IMListMetric.badge, minHeight: L06IMListMetric.badge)
                    .background(item.muted ? CheinColor.swipePin : CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.xs))
                    .fixedSize()
                    .transition(.scale.combined(with: .opacity))
            } else if L06UnservedGate.showsReadPill(mineLast: item.mineLast, lastRead: item.lastRead) {
                pill(CheinCopy(zh: "已读", en: "Read"), tone: .neutral)
            }
        case .note:
            if item.unread > 0 {
                Circle()
                    .fill(CheinColor.primaryFill)
                    .frame(width: L06IMListMetric.dot, height: L06IMListMetric.dot)
                    .accessibilityLabel(Text(CheinCopy(zh: "未读", en: "Unread").text(lang)))
                    .transition(.scale.combined(with: .opacity))
            }
        case .invite, .outvite:
            EmptyView()
        case .sent:
            if let delivery = L06UnservedGate.delivery(item.delivery) {
                pill(delivery.label, tone: delivery.tone, symbol: delivery == .failed ? "exclamationmark.triangle.fill" : nil)
            }
        }
    }

    private func tag(_ copy: CheinCopy, symbol: String? = nil) -> some View {
        HStack(spacing: 3) {
            if let symbol {
                Image(systemName: symbol)
                    .imageScale(.small)
            }
            Text(copy.text(lang))
        }
        .font(.chein(.caption, weight: .semibold))
        .foregroundStyle(CheinColor.textSecondary)
        .padding(.horizontal, L06IMListMetric.tagGap)
        .padding(.vertical, 1)
        .background(CheinColor.secondaryFill, in: CheinRadius.continuous(L06IMListMetric.tagRadius))
        .fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: true)
    }

    private func pill(_ copy: CheinCopy, tone: L06IMListTone, symbol: String? = nil) -> some View {
        HStack(spacing: 3) {
            if let symbol {
                Image(systemName: symbol)
                    .imageScale(.small)
            }
            Text(copy.text(lang))
        }
        .font(.chein(.caption, weight: .semibold))
        .foregroundStyle(tone.ink)
        .padding(.horizontal, L06IMListMetric.tagGap)
        .padding(.vertical, 1)
        .background(tone.fill, in: CheinRadius.continuous(L06IMListMetric.tagRadius))
        .fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: true)
        .contentTransition(.opacity)
    }

    private var avatar: some View {
        face
            .frame(width: L06IMListMetric.avatar, height: L06IMListMetric.avatar)
            .overlay { Circle().strokeBorder(CheinColor.secondaryFill, lineWidth: 0.5) }
            .overlay(alignment: .bottomTrailing) {
                if let badge = item.kindBadge {
                    Image(systemName: badge.symbol)
                        .font(.chein(.caption, weight: .bold))
                        .imageScale(.small)
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: L06IMListMetric.kindBadge, height: L06IMListMetric.kindBadge)
                        .background(badge.tint, in: Circle())
                        .padding(2.5)
                        .background(CheinColor.settingsGround, in: Circle())
                        .offset(x: 3, y: 3)
                }
            }
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private var face: some View {
        switch item.face {
        case .person(let id):
            L06Avatar(id: id, size: L06IMListMetric.avatar)
        case .symbol(let name, let tint):
            ZStack {
                Circle().fill(tint)
                Image(systemName: name)
                    .font(.chein(.body, weight: .semibold))
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .foregroundStyle(CheinColor.textPrimary)
            }
        case .letter(let letter, let tint):
            ZStack {
                Circle().fill(tint)
                Text(letter)
                    .font(.chein(.title3, weight: .bold))
                    // The circle keeps its size, so its letter stops growing before the edge.
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .foregroundStyle(CheinColor.textPrimary)
            }
        }
    }

    // MARK: gestures

    private func tap() {
        if offset != 0 || isOpen {
            settle(false)
            return
        }
        onTap()
    }

    private func hold() {
        pressing = false
        if offset != 0 {
            settle(false)
        }
        onHold()
    }

    private func settle(_ open: Bool) {
        withAnimation(reduce ? nil : CheinMotion.swipeBackCancel) {
            offset = open ? -reveal : 0
        }
        onOpenChange(open)
    }

    private func moveRow(_ translation: CGSize) {
        // A live row has no swipe actions: a swipe must not mark it open, or the next tap only closes it.
        guard !actions.isEmpty else { return }
        let dx = translation.width
        let dy = translation.height
        if axis == nil {
            guard abs(dx) > 10, abs(dx) > abs(dy) * 1.3 else {
                if abs(dy) > 10 { axis = .vertical }
                return
            }
            axis = .horizontal
            start = offset
            pressing = false
            onOpenChange(true)
        }
        guard axis == .horizontal else { return }
        var x = start + dx
        if x > 0 { x *= 0.25 }
        if x < -reveal { x = -reveal + (x + reveal) * 0.3 }
        offset = x
    }

    private func finishRow(cancelled: Bool) {
        defer { axis = nil }
        guard axis == .horizontal else { return }
        if cancelled {
            settle(start < 0 && isOpen)
            return
        }
        settle(offset < -reveal * 0.4)
    }
}

#if os(iOS)
@available(iOS 18.0, *)
private struct L06RowHold: UIGestureRecognizerRepresentable {
    let pressing: (Bool) -> Void
    let tap: () -> Void
    let hold: () -> Void

    final class Recognizer: UIGestureRecognizer {
        private static let delay = 0.48
        private var origin = CGPoint.zero
        private var began: TimeInterval = 0
        private var timer: Task<Void, Never>?
        var pressing: (Bool) -> Void = { _ in }
        enum Action { case tap, hold }
        private var action: Action?

        func takeAction() -> Action? {
            defer { action = nil }
            return action
        }

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
            guard numberOfTouches == 1, let touch = touches.first else {
                cancelPress()
                return
            }
            origin = touch.location(in: nil)
            began = touch.timestamp
            action = nil
            pressing(true)
            timer = Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(Recognizer.delay))
                guard !Task.isCancelled, let self, self.state == .possible else { return }
                self.action = .hold
                self.state = .began
            }
        }

        private func distance(_ touch: UITouch) -> CGFloat {
            let point = touch.location(in: nil)
            return hypot(point.x - origin.x, point.y - origin.y)
        }

        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
            guard state == .possible, let touch = touches.first else { return }
            if distance(touch) > CheinRadius.xs { cancelPress() }
        }

        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
            timer?.cancel()
            if state == .possible {
                guard let touch = touches.first, distance(touch) <= CheinRadius.xs else {
                    state = .failed
                    return
                }
                // A busy main thread can deliver touch-up before the hold timer runs.
                action = touch.timestamp - began < Self.delay ? .tap : .hold
                state = .ended
            } else if state == .began || state == .changed {
                state = .ended
            }
        }

        private func cancelPress() {
            timer?.cancel()
            state = state == .possible ? .failed : .cancelled
        }

        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
            cancelPress()
        }

        override func reset() {
            timer?.cancel()
            timer = nil
            action = nil
            super.reset()
            pressing(false)
        }
    }

    func makeUIGestureRecognizer(context: Context) -> Recognizer {
        let recognizer = Recognizer(target: nil, action: nil)
        recognizer.pressing = pressing
        return recognizer
    }

    func handleUIGestureRecognizerAction(_ recognizer: Recognizer, context: Context) {
        guard recognizer.state == .began || recognizer.state == .ended else { return }
        switch recognizer.takeAction() {
        case .tap: tap()
        case .hold: hold()
        case nil: break
        }
    }
}
#endif
