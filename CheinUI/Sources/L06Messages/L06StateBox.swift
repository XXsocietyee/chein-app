import SwiftUI
import CheinDesign
import CheinRoute

/// The second line of a failed state on the channel, chat, post and people pages (ui-3 with review, 12-24 11:07):
/// one sentence, used by every L06 error state. The discover pages keep their own line (`A1.error`).
enum L06StateCopy {
    static let network = CheinCopy(zh: "网络异常，请稍后重试", en: "Network error. Please try again later.")
}

/// The lane's one state box (proto.js `ui.empty / ui.error / ui.signedOut / ui.noPermission`, STATE-SPEC):
/// no card, a 64 pt icon tile with two ring halos, a bold 20 pt title, an optional grey detail and at most ONE
/// auto-width primary capsule. Every L06 state box (chat, channel, people, post) renders through this view.
@MainActor
struct L06StateBox: View {
    let icon: String?
    let title: CheinCopy
    var detail: CheinCopy?
    var actionTitle: CheinCopy?
    var busy = false
    /// Title-only row for in-list "no results" (search); no tile, tighter padding.
    var compact = false
    var action: (() -> Void)?
    @Environment(\.cheinLang) private var lang

    init(
        icon: String?,
        title: CheinCopy,
        detail: CheinCopy? = nil,
        actionTitle: CheinCopy? = nil,
        busy: Bool = false,
        compact: Bool = false,
        action: (() -> Void)? = nil
    ) {
        self.icon = icon
        self.title = title
        self.detail = detail
        self.actionTitle = actionTitle
        self.busy = busy
        self.compact = compact
        self.action = action
    }

    private static let tileSize: CGFloat = 64
    private static let innerRing: CGFloat = 104
    private static let outerRing: CGFloat = 148

    var body: some View {
        VStack(spacing: 0) {
            if let icon, !compact {
                iconTile(icon)
                    .padding(.bottom, CheinRadius.card - 2) // margin 10 + gap 8
            }
            L06Label(title, style: compact ? .subhead : .title3, weight: .bold, alignment: .center)
            if let detail {
                L06Label(detail, style: .subhead, color: CheinColor.textSecondary, alignment: .center)
                    .frame(maxWidth: 260) // max-width 28ch
                    .padding(.top, CheinRadius.xs)
            }
            if let actionTitle, let action {
                Button(action: action) {
                    ZStack {
                        L06Label(actionTitle, weight: .semibold, color: CheinColor.primaryText, alignment: .center)
                            .opacity(busy ? 0 : 1)
                        if busy {
                            ProgressView().tint(CheinColor.primaryText)
                        }
                    }
                    .padding(.horizontal, CheinRadius.card + 2)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.primaryFill, in: Capsule())
                    .contentShape(Capsule())
                }
                .buttonStyle(L06ChannelViewsPressStyle())
                .disabled(busy)
                .padding(.top, CheinRadius.card + 2) // margin 14 + gap 8
                .accessibilityLabel(Text(actionTitle.text(lang)))
            }
        }
        .padding(.horizontal, CheinRadius.card)
        .padding(.vertical, compact ? CheinRadius.m : CheinRadius.l)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, compact ? CheinRadius.xs : CheinRadius.l)
        .transition(.opacity.combined(with: .scale(scale: 0.96)))
    }

    private func iconTile(_ icon: String) -> some View {
        Image(systemName: icon)
            .symbolVariant(.fill)
            .font(.chein(.title3, weight: .semibold))
            .foregroundStyle(CheinColor.textPrimary)
            .frame(width: Self.tileSize, height: Self.tileSize)
            .background(
                LinearGradient(colors: [CheinColor.raised, CheinColor.sheet], startPoint: .top, endPoint: .bottom),
                in: CheinRadius.continuous(CheinRadius.card)
            )
            .overlay(CheinRadius.continuous(CheinRadius.card).strokeBorder(Color.white.opacity(0.14), lineWidth: 0.5))
            .shadow(color: Color.black.opacity(0.4), radius: 12, y: 8)
            .background {
                ZStack {
                    Circle().stroke(Color.white.opacity(0.07), lineWidth: 1)
                        .frame(width: Self.innerRing, height: Self.innerRing)
                    Circle().stroke(Color.white.opacity(0.035), lineWidth: 1)
                        .frame(width: Self.outerRing, height: Self.outerRing)
                }
                .allowsHitTesting(false)
            }
            .accessibilityHidden(true)
    }
}

/// `ui.offline()` banner: red 14 % capsule with wifi.slash over cached content. QA-598: not under the app's own 当前离线
/// bar, which says the same.
@MainActor
struct L06OfflineBanner: View {
    var text = CheinCopy(zh: "网络未连接，显示的是上次缓存的内容", en: "You're offline. Showing saved content")
    @Environment(\.cheinTopBanner) private var appOfflineBar

    var body: some View {
        if appOfflineBar == nil { bar }
    }

    private var bar: some View {
        HStack(spacing: CheinRadius.xs) {
            Image(systemName: "wifi.slash")
                .font(.chein(.subhead, weight: .semibold))
                .accessibilityHidden(true)
            L06Label(text, style: .footnote, color: CheinColor.textSecondary)
            Spacer(minLength: 0)
        }
        .foregroundStyle(CheinColor.textSecondary)
        .padding(.vertical, CheinRadius.s)
        .padding(.horizontal, CheinSpace.bannerInset)
        .background(CheinColor.textPrimary.opacity(0.05), in: CheinRadius.continuous(CheinRadius.s))
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinRadius.s)
        .accessibilityElement(children: .combine)
    }
}

/// `ui.skeleton('list')`: five rows of a leading block (60 pt circle on im-list) and two lines (80 % / 55 %).
@MainActor
struct L06ListSkeleton: View {
    var rows = 5
    var lead: CGFloat = 60
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            ForEach(0..<rows, id: \.self) { _ in
                HStack(spacing: CheinRadius.s) {
                    Circle().fill(CheinColor.surface)
                        .frame(width: lead, height: lead)
                    VStack(alignment: .leading, spacing: CheinRadius.xs) {
                        line(height: CheinRadius.m, share: 0.8)
                        line(height: CheinRadius.s, share: 0.55)
                    }
                    Spacer(minLength: 0)
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.s)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(CheinCopy(zh: "正在加载", en: "Loading").text(lang)))
    }

    private func line(height: CGFloat, share: CGFloat) -> some View {
        let inset = CheinSpace.side * 2 + lead + CheinRadius.s
        return Capsule().fill(CheinColor.surface)
            .frame(height: height)
            .containerRelativeFrame(.horizontal) { length, _ in max(0, length - inset) * share }
    }
}
