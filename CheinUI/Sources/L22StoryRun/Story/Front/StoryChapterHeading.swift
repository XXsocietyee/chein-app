import CheinDesign
import SRCore
import SRStory
import SwiftUI

/// 章节标题（.chh）和下面那条路线（chapterRoute）。
///
/// 换章时标题从上一章末尾那行字走过来：两边都用 `storyHeadingMove(chapter.id, in:)`，
/// 由 A2-a 用 `withAnimation(StoryHeadingMove.animation)` 换页触发。
public struct StoryChapterHeading: View {
    private let chapter: StoryChapter
    private let topicTitle: String
    private let titleSpace: Namespace.ID?
    private let showsRoute: Bool, enters: Bool
    private let firstStopNumber: Int
    private let minutes: Int?

    @Environment(\.storySkin) private var skin
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .title2) private var titleSize: CGFloat = 24
    @ScaledMetric(relativeTo: .caption) private var kickerSize: CGFloat = 12
    @State private var shown = false

    /// `showsRoute: false` 时只画标题；原型把路线放在第一段后面，那就单独用 `StoryChapterRoute`。
    /// `enters: true` 是第一次进来、没有上一章可走的时候：标题自己浮出来。
    public init(chapter: StoryChapter, topicTitle: String, titleSpace: Namespace.ID? = nil, showsRoute: Bool = true,
                firstStopNumber: Int = 1, minutes: Int? = nil, enters: Bool = false) {
        self.chapter = chapter; self.topicTitle = topicTitle; self.titleSpace = titleSpace; self.showsRoute = showsRoute
        self.firstStopNumber = firstStopNumber; self.minutes = minutes; self.enters = enters
    }

    private var hidden: Bool { enters && !shown && !reduceMotion }

    public var body: some View {
        let mark = StoryFrontText.chapter(chapter.number).text(lang), name = StoryFrontText.clean(chapter.name)
        VStack(alignment: .leading, spacing: 26) {
            VStack(alignment: .leading, spacing: 10) {
                // 没有章名时章号就是标题，只写一遍。
                let above = name.isEmpty ? StoryFrontText.clean(topicTitle) : StoryFrontText.headingKicker(chapter.number, topic: topicTitle).text(lang)
                if !above.isEmpty {
                    Text(above)
                        .font(skin.title(kickerSize, weight: .bold))
                        .tracking(2.88)
                        .foregroundStyle(skin.accent)
                }
                Text(name.isEmpty ? mark : name)
                    .font(skin.title(titleSize, weight: .bold))
                    .foregroundStyle(skin.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .storyHeadingMove(chapter.id, in: reduceMotion ? nil : titleSpace)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            .opacity(hidden ? 0 : 1)
            .blur(radius: hidden ? 8 : 0)
            .animation(reduceMotion ? nil : StoryGateTimeline.ease.animation(1.1), value: shown)
            .offset(y: hidden ? 10 : 0)
            .animation(reduceMotion ? nil : .timingCurve(0.2, 0.8, 0.2, 1, duration: 1.2), value: shown)
            if showsRoute { StoryChapterRoute(chapter: chapter, firstStopNumber: firstStopNumber, minutes: minutes) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onAppear {
            guard enters, !shown else { return }
            withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 1.1).delay(0.2)) { shown = true }
        }
    }
}

public extension View {
    /// 标题走位用的同一个编号。`space` 为 nil 时什么都不加。
    @ViewBuilder func storyHeadingMove(_ chapterID: String, in space: Namespace.ID?, isSource: Bool = true) -> some View {
        if let space {
            matchedGeometryEffect(id: StoryHeadingMove.id(chapterID), in: space, properties: .position, anchor: .topLeading, isSource: isSource)
        } else {
            self
        }
    }
}

/// 本章要走的几站：做完的打勾，现在该去的实底粗字，后面的是淡的。没有站就什么都不画。
public struct StoryChapterRoute: View {
    private let marks: [StoryRouteMark]
    private let minutes: Int?
    @Environment(\.storySkin) private var skin
    @Environment(\.cheinLang) private var lang
    @ScaledMetric(relativeTo: .footnote) private var disc: CGFloat = 22

    public init(chapter: StoryChapter, firstStopNumber: Int = 1, minutes: Int? = nil) {
        marks = StoryRouteMark.marks(chapter, firstNumber: firstStopNumber); self.minutes = minutes
    }

    /// 正文只讲到现在这一站时，直接给这一章的全部站。
    public init(stops: [StoryStop], firstStopNumber: Int = 1, minutes: Int? = nil) {
        marks = StoryRouteMark.marks(stops, firstNumber: firstStopNumber); self.minutes = minutes
    }

    public var body: some View {
        if let line = StoryFrontText.route(stops: marks.count, minutes: minutes) {
            VStack(alignment: .leading, spacing: 6) {
                Text(line.text(lang))
                    .font(.chein(.caption, weight: .bold))
                    .tracking(1.6)
                    .foregroundStyle(skin.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, 4)
                ForEach(marks) { row($0) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func row(_ mark: StoryRouteMark) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Group {
                if mark.state == .done { Image(systemName: "checkmark") } else { Text(String(mark.number)).monospacedDigit() }
            }
            .font(.chein(.caption, weight: .heavy))
            .foregroundStyle(mark.state == .ahead ? skin.ink : skin.ground)
            .padding(3)
            .frame(minWidth: disc, minHeight: disc)
            .background(fill(mark.state), in: Circle())
            Text(mark.name)
                .font(.chein(.footnote, weight: mark.state == .now ? .bold : .medium))
                .foregroundStyle(mark.state == .now ? skin.ink : skin.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken(mark))
    }

    private func fill(_ state: StoryRouteMark.State) -> Color {
        switch state {
        case .done: skin.inkSoft
        case .now: skin.accent
        case .ahead: skin.ink.opacity(0.1)
        }
    }

    private func spoken(_ mark: StoryRouteMark) -> String {
        let state: CheinCopy? = switch mark.state {
        case .done: CheinCopy(zh: "，已完成", en: ", done")
        case .now: CheinCopy(zh: "，现在去这里", en: ", go here now")
        case .ahead: nil
        }
        return CheinCopy(zh: "第 \(mark.number) 站，\(mark.name)", en: "Stop \(mark.number), \(mark.name)").text(lang) + (state?.text(lang) ?? "")
    }
}
