import SwiftUI
import CheinDesign

/// play-circle — the old 商圈探索 entry. Prototype (`gameplay/play-merchant.js`):
/// - missing-param: `ui.empty` 120 pt down — hairline 22 pt box, 56 pt raised icon disc, 20 pt bold title, auto-width white pill 返回首页;
/// - loading: the same `.state-box` holding a 44 pt secondary busy pill and 正在准备自由探索;
/// - normal: amber `.banner` (旧版商圈探索已合并…) + primary 打开自由探索; after 1.2 s, if the page is still on top,
///   it pushes play-session in its `free` state.
struct PlayCirclePage: View {
    @EnvironmentObject private var session: L20Session

    @ViewBuilder var body: some View {
        PlayScreen(largeTitle: "自由探索") {
            switch session.state {
            case "missing-param":
                L20Fid5CircleBox {
                    L20Fid5CircleIcon(system: "exclamationmark.triangle")
                    Txt("探索链接不完整", style: .title3, weight: .bold, align: .center)
                        .frame(maxWidth: .infinity)
                    L20Fid5CirclePill(zh: "返回首页") {
                        session.open(CheinLink.to("home"))
                    }
                    .padding(.top, CheinSpace.cardGap / 2 + 2)
                }
                .padding(.top, CheinSpace.sectionTop * 4)
                .transition(.opacity)
            case "loading":
                L20Fid5CircleBox {
                    L20Fid5CircleBusy()
                    Txt("正在准备自由探索", style: .title3, weight: .bold, align: .center)
                        .frame(maxWidth: .infinity)
                }
                .transition(.opacity)
                .accessibilityElement(children: .combine)
            case "normal":
                VStack(alignment: .leading, spacing: CheinSpace.titleToContent) {
                    Banner(zh: "旧版商圈探索已合并到「自由探索」，正在跳转…", role: .warning, system: "info.circle")
                        .padding(.horizontal, CheinSpace.side)
                    PButton("打开自由探索") { session.open(CheinLink.to("play-session"), state: "free") }
                }
                .padding(.horizontal, CheinSpace.side)
                .transition(.opacity)
            default:
                EmptyView()
            }
        }
        .animation(CheinMotion.push, value: session.state)
        .task(id: session.state) {
            guard session.pageID == "play-circle", session.state == "normal" else { return }
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            if Task.isCancelled { return }
            // `GP.top() === root`: only redirect while this page is still the top screen.
            guard session.pageID == "play-circle", session.state == "normal", session.sheet == nil, session.dialog == nil else { return }
            session.open(CheinLink.to("play-session"), state: "free")
        }
    }
}

/// `.state-box`: 16 pt side margins, 32/22 pt padding, 22 pt radius, hairline border, 14 pt gaps.
fileprivate struct L20Fid5CircleBox<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    @ViewBuilder var body: some View {
        VStack(spacing: CheinSpace.cardGap - 2) {
            content
        }
        .padding(.vertical, CheinSpace.side * 2)
        .padding(.horizontal, CheinSpace.side + 6)
        .frame(maxWidth: .infinity)
        .overlay(
            CheinRadius.continuous(CheinRadius.card)
                .strokeBorder(CheinColor.textPrimary.opacity(0.1), lineWidth: 0.5)
        )
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinSpace.titleToContent + 4)
    }
}

/// `.state-box .ico`: 56 pt raised disc with a 26 pt glyph.
fileprivate struct L20Fid5CircleIcon: View {
    let system: String

    @ViewBuilder var body: some View {
        Image(systemName: system)
            .font(.chein(.title2, weight: .semibold))
            .foregroundStyle(CheinColor.textPrimary)
            .frame(width: CheinHit.minimum + 12, height: CheinHit.minimum + 12)
            .background(CheinColor.secondaryFill, in: Circle())
            .padding(.bottom, 2)
            .accessibilityHidden(true)
    }
}

/// `.btn.busy.secondary.small` 44 pt wide: a secondary capsule with a spinner.
fileprivate struct L20Fid5CircleBusy: View {
    @ViewBuilder var body: some View {
        ProgressView()
            .controlSize(.small)
            .tint(CheinColor.textPrimary)
            .frame(width: CheinHit.minimum, height: CheinHit.minimum - 8)
            .background(CheinColor.secondaryFill, in: Capsule())
    }
}

/// `.state-box .btn`: auto-width white pill, 22 pt side padding, 44 pt tall, press scale + medium haptic.
fileprivate struct L20Fid5CirclePill: View {
    @Environment(\.cheinLang) private var lang
    let zh: String
    let action: () -> Void
    @State private var taps = 0

    @ViewBuilder var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Text(L20Copy.s(zh).text(lang))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.primaryText)
                .padding(.horizontal, CheinSpace.side + 6)
                .frame(minHeight: CheinHit.minimum)
                .background(CheinColor.primaryFill, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(L20Fid5CirclePress())
        .cheinHaptic(.medium, trigger: taps)
    }
}

fileprivate struct L20Fid5CirclePress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

/// English for play-circle, straight from `proto/i18n.js` (older lane overrides had drifted).
enum L20ENFid5 {
    static let extra: [String: String] = [
        "自由探索": "Free Explore",
        "探索链接不完整": "Exploration link is incomplete",
        "返回首页": "Back to home",
        "正在准备自由探索": "Preparing Free Explore",
        "旧版商圈探索已合并到「自由探索」，正在跳转…": "Old district exploration has merged into \"Free Explore.\" Redirecting…",
        "打开自由探索": "Open Free Explore"
    ]
}
