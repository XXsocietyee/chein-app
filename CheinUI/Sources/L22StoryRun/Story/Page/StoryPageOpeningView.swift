import SRCore
import SRSkins
import SRStory
import SwiftUI

/// 一章打开时要先知道的两样：往下挪多少、等多久。字在画出来以前就排一遍，所以第一帧就在对的地方。
struct StoryPageIntro {
    var lift = 0.0, hold = 0.0

    @MainActor init(kicker: String, name: String, first: String?, skin: StorySkin, layout: StoryPageLayout, unit: Double, cache: StoryTypeCache) {
        func lines(_ text: String, _ size: Double, _ tracking: Double) -> Int {
            let style = StoryTypeStyle(text: text, fontName: skin.bodyFont, size: size * unit, bold: true, tracking: tracking * unit, lineHeight: size * unit, ink: skin.ink)
            return max(1, cache.typeset(style, width: layout.column).plan.lines.count)
        }
        let head = Double(lines(kicker, StoryChapterName.kickerSize, StoryChapterName.kickerTracking)) * StoryChapterName.kickerLine
            + Double(lines(name, StoryChapterName.nameSize, 0)) * StoryChapterName.nameLine
        var bottom = layout.titleTop + head * unit + StoryChapterName.gap, writing = 0.0
        if let first {
            let m = StoryTextMetrics(look: skin.look, pal: skin.pal), size = m.size * unit
            let style = StoryTypeStyle(text: first, fontName: skin.bodyFont, size: size, bold: false, tracking: m.tracking * size, lineHeight: m.lineHeight(scale: unit), ink: skin.ink)
            let plan = cache.typeset(style, width: layout.column).plan
            bottom += StoryChapterName.after + m.height(lines: plan.lines.count, scale: unit)
            writing = StoryTextTimeline(look: skin.look, plan: plan, speed: StoryTextPace.opening.speed(look: skin.look, count: plan.chars.count)).total + 0.2
        }
        lift = StoryPageOpening.lift(top: layout.titleTop, bottom: bottom, height: layout.height)
        hold = StoryPageOpening.hold(isLight: skin.isLight, writing: writing)
    }
}

extension Animation {
    fileprivate static func story(_ c: (Double, Double, Double, Double), _ seconds: Double) -> Animation {
        .timingCurve(c.0, c.1, c.2, c.3, duration: seconds)
    }
    static var storyRise: Animation { story(StoryPageOpening.riseCurve, StoryPageOpening.rise) }
    static var storyTitle: Animation { story(StoryPageOpening.softCurve, StoryPageOpening.titleSeconds).delay(StoryPageOpening.wait(isLight: false)) }
}

/// 章名和第一句以外的行：先藏着，这一页走上去时一样接一样出来。
struct StoryPageRest: ViewModifier {
    let raised: Bool, index: Int
    @Environment(\.accessibilityReduceMotion) private var reduced
    func body(content: Content) -> some View {
        content
            .opacity(raised ? 0 : 1)
            .offset(y: raised ? StoryPageOpening.restRise : 0)
            .animation(raised || reduced ? nil : .story(StoryPageOpening.softCurve, StoryPageOpening.restSeconds).delay(StoryPageOpening.restDelay(index)), value: raised)
            .allowsHitTesting(!raised)
    }
}

/// 顶栏、红印、宠物、「边走边听」：最后才出来。返回键看不见的时候也点得到。
struct StoryPageAround: ViewModifier {
    let raised: Bool
    @Environment(\.accessibilityReduceMotion) private var reduced
    func body(content: Content) -> some View {
        content
            .opacity(raised ? 0 : 1)
            .animation(raised || reduced ? nil : .easeInOut(duration: StoryPageOpening.barSeconds).delay(StoryPageOpening.barDelay), value: raised)
    }
}

/// 掷骰的场地铺开时，顶栏后面的一条淡影。平时没有。
struct StoryPageShadeView: View {
    let isOn: Bool
    @Environment(\.storySkin) private var skin

    var body: some View {
        let shade = StoryPageShade(skin.base), tone = shade.isBlack ? StoryPaint.dark : StoryPaint.light
        if shade.amount > 0 {
            LinearGradient(stops: [.init(color: tone.opacity(shade.amount), location: StoryPageShade.solid / StoryPageShade.end), .init(color: tone.opacity(0), location: 1)],
                           startPoint: .top, endPoint: .bottom)
                .frame(height: StoryPageShade.end)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .ignoresSafeArea()
                .opacity(isOn ? 1 : 0)
                .animation(.easeInOut(duration: isOn ? StoryPageShade.fadeIn : StoryPageShade.fadeOut), value: isOn)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}
