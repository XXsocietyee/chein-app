import SwiftUI
import CheinDesign
import CheinRoute

/// Prototype `.rise` stagger (proto.js `stagger`): cards in a pane rise 14 pt with a slight scale, 40 ms apart.
struct L10TopicStoryRise: ViewModifier {
    var index: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .scaleEffect(shown || reduceMotion ? 1 : 0.985)
            .offset(y: shown || reduceMotion ? 0 : CheinRadius.s + CheinRadius.xs / 4)
            .onAppear {
                guard shown == false else { return }
                let step = min(max(index, 0), 9)
                Task { @MainActor in
                    if step > 0 {
                        try? await Task.sleep(nanoseconds: UInt64(step) * 40_000_000)
                    }
                    withAnimation(reduceMotion ? CheinMotion.glass : CheinMotion.pop) { shown = true }
                }
            }
    }
}

extension View {
    func l10TopicStoryRise(_ index: Int) -> some View {
        modifier(L10TopicStoryRise(index: index))
    }
}

/// zz-ix long-press: press-in feedback while held (`.lp-press`), menu after 480 ms, cancels past 8 pt of travel.
struct L10TopicStoryHold: ViewModifier {
    var enabled: Bool
    var onPressing: (Bool) -> Void
    var onHold: () -> Void

    @ViewBuilder
    func body(content: Content) -> some View {
        if enabled {
            content.onLongPressGesture(
                minimumDuration: 0.48,
                maximumDistance: CheinRadius.xs,
                perform: onHold,
                onPressingChanged: onPressing
            )
        } else {
            content
        }
    }
}

/// The lifted clone in the context menu: springs past 1.02 (≈1.035) and settles, with a soft drop shadow.
struct L10TopicStoryLift: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var lifted = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(lifted && !reduceMotion ? 1.02 : 1)
            .shadow(color: CheinPaper.ground.opacity(lifted ? 0.6 : 0), radius: CheinRadius.card, y: CheinRadius.s)
            .onAppear {
                withAnimation(CheinMotion.pop) { lifted = true }
            }
    }
}

/// Default zz-ix menu for a `.pcard`: 分享 / 收藏 / 复制链接 / 预览 / 不感兴趣, label left, icon right.
struct L10TopicStoryMenuItem: Identifiable {
    let key: String
    let title: CheinCopy
    let system: String
    let outcome: CheinCopy?

    var id: String { key }

    static let all: [L10TopicStoryMenuItem] = [
        L10TopicStoryMenuItem(key: "share", title: CheinCopy(zh: "分享", en: "Share"), system: "square.and.arrow.up", outcome: nil),
        L10TopicStoryMenuItem(
            key: "save",
            title: CheinCopy(zh: "收藏", en: "Save"),
            system: "star",
            outcome: CheinCopy(zh: "已收藏，可在 我的 → 收藏 查看", en: "Saved. Find it under Me → Saved.")
        ),
        L10TopicStoryMenuItem(
            key: "link",
            title: CheinCopy(zh: "复制链接", en: "Copy link"),
            system: "doc.on.doc",
            outcome: CheinCopy(zh: "已复制链接", en: "Link copied")
        ),
        L10TopicStoryMenuItem(key: "preview", title: CheinCopy(zh: "预览", en: "Preview"), system: "eye", outcome: nil),
        L10TopicStoryMenuItem(
            key: "mute",
            title: CheinCopy(zh: "不感兴趣", en: "Not interested"),
            system: "xmark",
            outcome: CheinCopy(zh: "将减少类似内容", en: "You'll see less like this")
        )
    ]

    /// The rows on screen. 收藏, 复制链接 and 不感兴趣 only show their toast (nothing is saved, copied or sent), so
    /// Release and live sessions keep 分享 and 预览; previews keep the approved menu.
    static var shown: [L10TopicStoryMenuItem] { shown(samplesAllowed: CheinData.samplesAllowed) }

    static func shown(samplesAllowed: Bool) -> [L10TopicStoryMenuItem] {
        samplesAllowed ? all : all.filter { $0.outcome == nil }
    }
}

/// `B.inlineErr({ net: true })`: the orange network variant with the wifi-off glyph and a mini retry.
struct L10TopicStoryNetError: View {
    let title: CheinCopy
    var detail: CheinCopy?
    var action: CheinCopy?
    var onAction: () -> Void = {}

    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        HStack(alignment: .top, spacing: CheinRadius.xs + CheinRadius.xs / 4) {
            Image(systemName: "wifi.slash")
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.warning)
                .padding(.top, CheinRadius.xs / 4)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                L10Text(copy: title, style: .subhead, weight: .semibold, color: CheinColor.warning)
                if let detail {
                    L10Text(copy: detail, style: .footnote, color: CheinPaper.ink2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let action {
                Button {
                    taps += 1
                    onAction()
                } label: {
                    Text(action.text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink)
                        .padding(.horizontal, CheinRadius.s)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.secondaryFill, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(L10Press())
                .cheinHaptic(.light, trigger: taps)
            }
        }
        .padding(.horizontal, CheinRadius.s + CheinRadius.xs / 4)
        .padding(.vertical, CheinRadius.s)
        .background(CheinColor.warning.opacity(0.12), in: CheinRadius.continuous(CheinRadius.s))
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.s)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isStaticText)
    }
}
