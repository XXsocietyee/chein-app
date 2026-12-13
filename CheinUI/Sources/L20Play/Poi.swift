import CheinDesign
import SwiftUI

struct PoiChallengePage: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L20Session

    @ViewBuilder var body: some View {
        PlayScreen(navTitle: "") {
            switch session.state {
            case "loading":
                SkeletonBlock()
            case "missing-param":
                VStack(spacing: CheinSpace.cardGap) {
                    Txt("挑战暂时打不开", weight: .bold, align: .center).frame(maxWidth: .infinity)
                    Txt("没有找到这个地点", role: .secondary, align: .center).frame(maxWidth: .infinity)
                    mapBack
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.rowHeight * 3)
            case "error":
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    StateBox(system: "exclamationmark.triangle", title: "挑战暂时打不开", detail: "这个地点的挑战暂未开放", action: "重试") {
                        session.setState("photo")
                    }
                    mapBack
                }
                .padding(.horizontal, CheinSpace.side)
            case "offline":
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    StateBox(system: "wifi.slash", title: "挑战暂时打不开", detail: "网络异常，请重试", action: "重试") {
                        session.setState("photo")
                    }
                    mapBack
                }
                .padding(.horizontal, CheinSpace.side)
            case "done", "repeat":
                medal
            case "photo", "too-far":
                photo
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
        } bottom: {
            if session.state == "too-far" {
                HStack(spacing: CheinSpace.cardGap) {
                    Txt("还差 230 米", weight: .semibold)
                    Tap(action: { session.report("已在地图打开步行导航") }, haptic: .light) {
                        Text(L20Copy.s("导航").text(lang))
                            .font(.chein(.body, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(minHeight: CheinHit.minimum)
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .background(CheinColor.surface, in: Capsule())
            }
        }
        .modifier(LaneSwipeBack())
    }

    private var mapBack: some View {
        Tap(action: { session.back() }, haptic: .light) {
            Txt("返回地图", role: .secondary, align: .center)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
        }
    }

    private var photo: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            Txt("建国西路 170 弄", style: .footnote, weight: .semibold, role: .secondary)
            PhotoKit(
                title: "步高里牌楼",
                note: "拍下你到达这里的样子",
                requirement: "画面包含牌楼或「步高里」三个字",
                onContinue: { session.setState("quiz") }
            )
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var medal: some View {
        let again = session.state == "repeat"
        return VStack(spacing: CheinSpace.cardGap) {
            ZStack {
                Circle()
                    .fill(RadialGradient(colors: [CheinColor.primaryFill, CheinColor.warning], center: UnitPoint(x: 0.35, y: 0.3), startRadius: 0, endRadius: PlayMeasure.medal))
                    .shadow(color: CheinColor.warning.opacity(0.45), radius: CheinSpace.side, y: CheinSpace.cardGap)
                Image(systemName: "medal.fill")
                    .font(.chein(.largeTitle))
                    .foregroundStyle(CheinColor.primaryText)
            }
            .frame(width: PlayMeasure.medal, height: PlayMeasure.medal)
            .frame(maxWidth: .infinity)
            Txt("步高里 · 1930", style: .footnote, weight: .bold, role: .secondary, align: .center)
                .frame(maxWidth: .infinity)
            Txt(again ? "这枚勋章已经收藏过" : "地点挑战完成", style: .title2, weight: .bold, align: .center)
                .frame(maxWidth: .infinity)
            Txt(again ? "再完成一次不会重复发放" : "勋章已放进徽章墙", role: .secondary, align: .center)
                .frame(maxWidth: .infinity)
            PButton("写一张城市签") { session.open(CheinLink.to("city-stamp")) }
            PButton("查看徽章墙", kind: .secondary) { session.open(CheinLink.to("badges")) }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.sectionTop)
    }
}
