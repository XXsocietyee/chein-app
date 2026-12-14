import CheinDesign
import SwiftUI

// poi-challenge: official place challenge — photo proof → quiz → medal, one screen at a time.
// The too-far pill and every error copy are kept (`proto/pages/gameplay/poi-challenge.js`).

struct PoiChallengePage: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L20Session
    @State private var retryTask: Task<Void, Never>?
    @State private var retried = 0

    @ViewBuilder var body: some View {
        PlayScreen(navTitle: "") {
            Group {
                switch session.state {
                case "loading":
                    FidADetailSkeleton()
                        .padding(.top, CheinSpace.rowHeight + CheinSpace.titleToContent * 2)
                case "missing-param":
                    VStack(spacing: CheinSpace.cardGap / 2) {
                        Txt("挑战暂时打不开", style: .title3, weight: .bold, align: .center).frame(maxWidth: .infinity)
                        Txt("没有找到这个地点", role: .secondary, align: .center).frame(maxWidth: .infinity)
                        mapBack
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, PlayMeasure.tile + CheinRadius.xs)
                case "error":
                    failure(system: "exclamationmark.triangle", detail: "这个地点的挑战暂未开放")
                case "offline":
                    failure(system: "wifi.slash", detail: "网络异常，请重试")
                case "done", "repeat":
                    medal
                case "quiz":
                    QuizKit(
                        lead: "官方地点挑战",
                        title: "抬头看看步高里牌楼正上方，这座里弄建成于哪一年？",
                        options: [
                            ("1925", false, "早了几年。"),
                            ("1930", true, "1930 年的红瓦牌楼至今稳稳立在梧桐树影里。"),
                            ("1937", false, "晚了几年。"),
                            ("1943", false, "这是永嘉路改名那年。")
                        ],
                        hints: ["牌楼正中上方刻着四位数字。"],
                        onContinue: { session.setState("done") }
                    )
                    .padding(.horizontal, CheinSpace.side)
                default:
                    photo
                }
            }
            .id(session.state)
            .transition(.opacity)
        } bottom: {
            if session.state == "too-far" {
                tooFar
                    .padding(.bottom, CheinSpace.sectionTop - CheinSpace.side)
                    .fidARise()
            }
        }
        .animation(CheinMotion.glass, value: session.state)
    }

    /// `ui.error` box: 重试 runs busy for 0.9 s, plays success, then reopens the photo step.
    private func failure(system: String, detail: String) -> some View {
        VStack(spacing: CheinSpace.cardGap / 2) {
            Image(systemName: system)
                .font(.chein(.title2, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
            Txt("挑战暂时打不开", style: .title3, weight: .bold, align: .center)
                .frame(maxWidth: .infinity)
            Txt(detail, role: .secondary, align: .center)
                .frame(maxWidth: .infinity)
            FidABusyButton(title: "重试", busy: retryTask != nil) {
                guard retryTask == nil else { return }
                let failedState = session.state
                retryTask = Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 900_000_000)
                    guard !Task.isCancelled else { return }
                    retryTask = nil
                    guard session.pageID == "poi-challenge", session.state == failedState else { return }
                    retried += 1
                    session.setState("photo")
                }
            }
            .padding(.top, CheinSpace.cardGap / 2)
            mapBack
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, PlayMeasure.tile - CheinSpace.cardGap)
        .cheinHaptic(.success, trigger: retried)
        .onDisappear { cancelRetry() }
    }

    private func cancelRetry() {
        retryTask?.cancel()
        retryTask = nil
    }

    /// `返回地图`: a plain secondary-ink text button, full width, 44 pt.
    private var mapBack: some View {
        Tap(action: {
            cancelRetry()
            session.back()
        }, haptic: .light) {
            Txt("返回地图", role: .secondary, align: .center)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
        }
    }

    private var photo: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap / 2) {
            Txt("建国西路 170 弄", style: .footnote, weight: .semibold, role: .tertiary)
            PhotoKit(
                title: "步高里牌楼",
                note: "拍下你到达这里的样子",
                requirement: "画面包含牌楼或「步高里」三个字",
                onContinue: { session.setState("quiz") }
            )
        }
        .padding(.horizontal, CheinSpace.side)
    }

    /// Sticky pill 30 pt above the bottom: 还差 230 米 + 导航.
    private var tooFar: some View {
        HStack(spacing: CheinSpace.cardGap / 2) {
            Txt("还差 230 米", style: .subhead, weight: .semibold)
            Tap(action: { session.report("已在地图打开步行导航") }, haptic: .light) {
                Text(L20Copy.s("导航").text(lang))
                    .font(.chein(.subhead, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .underline()
                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
            }
        }
        .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 4)
        .frame(minHeight: CheinHit.minimum)
        .background(CheinColor.surface, in: Capsule())
        .shadow(color: CheinColor.ground.opacity(0.5), radius: CheinSpace.cardGap, y: CheinRadius.xs)
        .frame(maxWidth: .infinity)
    }

    private var medal: some View {
        let again = session.state == "repeat"
        return VStack(spacing: CheinSpace.cardGap / 2) {
            ZStack {
                Circle()
                    .fill(RadialGradient(colors: [CheinColor.primaryFill, CheinColor.warning], center: UnitPoint(x: 0.35, y: 0.3), startRadius: 0, endRadius: PlayMeasure.medal))
                    .shadow(color: CheinColor.warning.opacity(0.4), radius: CheinSpace.sectionTop, y: CheinSpace.side + CheinRadius.xs / 2)
                Image(systemName: "medal.fill")
                    .resizable()
                    .scaledToFit()
                    .frame(width: CheinSpace.rowHeight + CheinSpace.titleToContent + CheinRadius.xs / 2, height: CheinSpace.rowHeight + CheinSpace.titleToContent + CheinRadius.xs / 2)
                    .foregroundStyle(CheinColor.primaryText)
            }
            .frame(width: PlayMeasure.medal, height: PlayMeasure.medal)
            .frame(maxWidth: .infinity)
            .padding(.vertical, CheinSpace.side + CheinRadius.xs / 2)
            .fidARise()
            .accessibilityHidden(true)
            Txt("步高里 · 1930", style: .footnote, weight: .semibold, role: .tertiary, align: .center)
                .frame(maxWidth: .infinity)
            Txt(again ? "这枚勋章已经收藏过" : "地点挑战完成", style: .title1, weight: .bold, align: .center)
                .frame(maxWidth: .infinity)
                .accessibilityAddTraits(.isHeader)
            Txt(again ? "再完成一次不会重复发放" : "勋章已放进徽章墙", role: .secondary, align: .center)
                .frame(maxWidth: .infinity)
            Color.clear.frame(height: CheinSpace.sectionTop + CheinRadius.xs + CheinRadius.xs / 4)
            PButton("写一张城市签") { session.open(CheinLink.to("city-stamp")) }
            PButton("查看徽章墙", kind: .secondary) { session.open(CheinLink.to("badges")) }
                .padding(.top, CheinSpace.cardGap / 2)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side + CheinRadius.xs / 2)
    }
}

/// `ui.skeleton('detail')`: 260 pt hero, title + subtitle bars, two 120 pt blocks; pulses unless Reduce Motion.
struct FidADetailSkeleton: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var dim = false

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap * 0.75) {
            Rectangle().fill(CheinColor.surface)
                .frame(height: PlayMeasure.tile + CheinSpace.rowHeight + CheinRadius.xs * 2)
            VStack(alignment: .leading, spacing: CheinSpace.cardGap * 0.75) {
                GeometryReader { proxy in
                    VStack(alignment: .leading, spacing: CheinSpace.cardGap * 0.75) {
                        bar.frame(width: proxy.size.width * 0.7, height: CheinSpace.titleToContent + CheinRadius.xs / 2)
                        bar.frame(width: proxy.size.width * 0.5, height: CheinSpace.side)
                    }
                }
                .frame(height: CheinSpace.titleToContent + CheinSpace.side + CheinSpace.cardGap)
                bar.frame(height: CheinSpace.rowHeight * 2 - CheinRadius.xs / 2)
                bar.frame(height: CheinSpace.rowHeight * 2 - CheinRadius.xs / 2)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.cardGap / 4)
        }
        .opacity(dim ? 0.55 : 1)
        .onAppear {
            guard !reduce else { return }
            withAnimation(CheinMotion.sheet.speed(0.3).repeatForever(autoreverses: true)) { dim = true }
        }
        .accessibilityElement()
        .accessibilityLabel(Text(L20Copy.s("正在加载").text(lang)))
    }

    private var bar: some View {
        CheinRadius.continuous(CheinRadius.s).fill(CheinColor.surface)
    }
}
