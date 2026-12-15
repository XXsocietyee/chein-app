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
            .clipShape(CheinRadius.continuous(CheinRadius.s))
            .overlay {
                CheinRadius.continuous(CheinRadius.s)
                    .stroke(CheinColor.accent, lineWidth: 1.5)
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
        var parts = [item.title.text(lang), item.preview.text(lang), L06IMListClock.label(item.at).text(lang)]
        if item.unread > 0 { parts.append(CheinCopy(zh: "未读", en: "Unread").text(lang)) }
        if item.muted { parts.append(CheinCopy(zh: "已开启免打扰", en: "Do Not Disturb on").text(lang)) }
        if let invite = item.invite { parts.append(invite.status.text(lang)) }
        if let delivery = item.delivery { parts.append(delivery.label.text(lang)) }
        return parts.joined(separator: "，")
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

    private var card: some View {
        let stacked = AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
        let heading = typeSize.isAccessibilitySize ? stacked : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: CheinRadius.xs * 0.75))
        let detail = typeSize.isAccessibilitySize ? stacked : AnyLayout(HStackLayout(alignment: .center, spacing: CheinRadius.xs))
        return HStack(alignment: typeSize.isAccessibilitySize ? .top : .center, spacing: CheinRadius.s) {
            avatar
                .dynamicTypeSize(typeSize.isAccessibilitySize ? .xLarge : typeSize)
            VStack(alignment: .leading, spacing: 2) {
                heading {
                    L06Label(item.title, style: .subhead, weight: .semibold)
                        .layoutPriority(1)
                    tags
                    if !typeSize.isAccessibilitySize { Spacer(minLength: CheinRadius.xs / 2) }
                    Text(L06IMListClock.label(item.at).text(lang))
                        .font(.chein(.caption))
                        .monospacedDigit()
                        .foregroundStyle(CheinColor.textTertiary)
                        .fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: true)
                }
                detail {
                    previewText
                        .frame(maxWidth: .infinity, alignment: .leading)
                    trailing
                }
            }
        }
        .padding(.horizontal, CheinRadius.xs)
        .padding(.vertical, CheinRadius.xs + 1)
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight + 2, alignment: .leading)
        .background(CheinColor.surface)
        .overlay {
            CheinColor.secondaryFill
                .opacity(pressing ? 0.45 : 0)
                .allowsHitTesting(false)
        }
        .animation(reduce ? nil : CheinMotion.press, value: pressing)
        .contentShape(Rectangle())
    }

    private var previewText: some View {
        let ink = item.unread > 0 ? CheinColor.textSecondary : CheinColor.textTertiary
        let body = Text(item.preview.text(lang)).foregroundStyle(ink)
        let line = item.mineLast ? Text(CheinCopy(zh: "你：", en: "You: ").text(lang)).foregroundStyle(CheinColor.textSecondary) + body : body
        return line
            .font(.chein(.footnote))
            .lineLimit(2)
            .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder
    private var tags: some View {
        if item.official {
            tag(CheinCopy(zh: "官方", en: "Official"))
        }
        if item.muted {
            Image(systemName: "bell.slash")
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textTertiary)
                .accessibilityLabel(Text(CheinCopy(zh: "已开启免打扰", en: "Do Not Disturb on").text(lang)))
        }
        if item.system {
            tag(CheinCopy(zh: "系统", en: "System"))
        }
        if item.kind == .invite {
            tag(CheinCopy(zh: "邀请", en: "Invite"))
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
                Text(item.unread > 99 ? "99+" : "\(item.unread)")
                    .font(.chein(.caption, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, CheinRadius.xs * 0.75)
                    .frame(minWidth: CheinRadius.m + 4, minHeight: CheinRadius.m + 4)
                    .background(item.muted ? CheinColor.secondaryFill : CheinColor.accent, in: Capsule())
                    .fixedSize()
                    .transition(.scale.combined(with: .opacity))
            } else if item.mineLast, item.lastRead {
                pill(CheinCopy(zh: "已读", en: "Read"), tone: .neutral)
            }
        case .note:
            if item.unread > 0 {
                Circle()
                    .fill(CheinColor.accent)
                    .frame(width: L06IMListMetric.dot, height: L06IMListMetric.dot)
                    .accessibilityLabel(Text(CheinCopy(zh: "未读", en: "Unread").text(lang)))
                    .transition(.scale.combined(with: .opacity))
            }
        case .invite, .outvite:
            if let invite = item.invite {
                pill(invite.status, tone: invite.tone)
            }
        case .sent:
            if let delivery = item.delivery {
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
        .padding(.horizontal, CheinRadius.xs * 0.75)
        .padding(.vertical, 1)
        .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.xs * 0.625))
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
        .padding(.horizontal, CheinRadius.xs * 0.75)
        .padding(.vertical, 1)
        .background(tone.fill, in: CheinRadius.continuous(CheinRadius.xs * 0.625))
        .fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: true)
        .contentTransition(.opacity)
    }

    private var avatar: some View {
        face
            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
            .overlay(alignment: .bottomTrailing) {
                if let badge = item.kindBadge {
                    Image(systemName: badge.symbol)
                        .font(.chein(.caption, weight: .bold))
                        .imageScale(.small)
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: L06IMListMetric.kindBadge, height: L06IMListMetric.kindBadge)
                        .background(badge.tint, in: Circle())
                        .padding(2.5)
                        .background(CheinColor.surface, in: Circle())
                        .offset(x: 3, y: 3)
                }
            }
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private var face: some View {
        switch item.face {
        case .person(let id):
            L06Avatar(id: id)
        case .symbol(let name, let tint):
            ZStack {
                Circle().fill(tint)
                Image(systemName: name)
                    .font(.chein(.title3, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
            }
        case .letter(let letter, let tint):
            ZStack {
                Circle().fill(tint)
                Text(letter)
                    .font(.chein(.body, weight: .bold))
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
