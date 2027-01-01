import CheinAssets
import CheinDesign
import SRCore
import SRStory
import SwiftUI

/// 出发画面（showBrief）。没有的数据不画。返回按钮在顶栏，不在这里。
public struct StoryFrontView: View {
    private let title: String, subtitle: String, kicker: String
    private let cover: URL?
    private let facts: [StoryFact]
    private let canResume: Bool
    private let firstStop: StoryFirstStop?
    private let pet: Pet
    private let topInset: CGFloat?
    private let greeting: CheinCopy?
    private let onStart: () -> Void, onResume: () -> Void
    private let onGreet: (() -> Void)?

    @Environment(\.storySkin) private var skin
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .largeTitle) private var typeScale: CGFloat = 1
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .subheadline) private var textScale: CGFloat = 1
    @State private var touched = 0
    @State private var entered = false
    @State private var greeted = false

    /// `firstStop` 不给就不画那一行；`onGreet`、`greeting` 都不给就没有「先听宠物说两句」。
    /// 给了 `greeting`（宠物要说的话，`{pet}` 换成它的名字），那张卡由这里自己弹；没给就只回调 `onGreet`。
    /// `topInset` 是安全区以下留给返回按钮的高，不给就照网页。
    public init(title: String, subtitle: String, kicker: String, cover: URL?, facts: [StoryFact], canResume: Bool,
                firstStop: StoryFirstStop? = nil, pet: Pet = .peng, topInset: CGFloat? = nil, greeting: CheinCopy? = nil,
                onGreet: (() -> Void)? = nil, onStart: @escaping () -> Void, onResume: @escaping () -> Void) {
        self.title = title; self.subtitle = subtitle; self.kicker = kicker; self.cover = cover
        self.facts = StoryFact.shown(facts); self.canResume = canResume
        self.firstStop = firstStop; self.pet = pet; self.topInset = topInset; self.greeting = greeting
        self.onGreet = onGreet; self.onStart = onStart; self.onResume = onResume
    }

    private var actions: [StoryFrontAction] { StoryFrontAction.list(canResume: canResume, canGreet: onGreet != nil || greeting != nil) }
    private var pinned: [StoryFrontAction] { StoryFrontAction.pinned(actions, largeType: typeSize.isAccessibilitySize) }

    public var body: some View {
        VStack(spacing: 0) {
            page
            buttons(pinned)
                .padding(.top, 8)
                .padding(.bottom, 6)
                .frame(maxWidth: StoryFrontLayout.maxWidth)
                .frame(maxWidth: .infinity)
        }
        .background { SkinBackdrop(skin: skin.base, reducedMotion: reduceMotion || greeted) }
        .accessibilityHidden(greeted)
        .simultaneousGesture(TapGesture().onEnded { touched += 1 })
        .overlay {
            if greeted, let greeting {
                StoryGreetCard(pet: pet, words: greeting, onStart: { greeted = false; onStart() }, onClose: { greeted = false })
            }
        }
        .opacity(entered || reduceMotion ? 1 : 0)
        .onAppear {
            withAnimation(StoryGateTimeline.ease.animation(StoryFrontLayout.enter)) { entered = true }
        }
        .accessibilityIdentifier("story.front")
    }

    /// 放不下就滚；底边化开，不和按钮叠。
    private var page: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                words.padding(.horizontal, StoryFrontLayout.side)
                if let cover { picture(cover).padding(.top, 20) }
                let rest = Array(actions.dropFirst(pinned.count))
                if !rest.isEmpty { buttons(rest).padding(.top, 20) }
            }
            .padding(.top, topInset ?? CGFloat(StoryFrontLayout.top(largeType: typeSize.isAccessibilitySize)))
            .padding(.bottom, 20)
            .frame(maxWidth: StoryFrontLayout.maxWidth, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .mask {
            VStack(spacing: 0) {
                StoryPaint.dark.ignoresSafeArea(edges: .top)
                LinearGradient(colors: [StoryPaint.dark, StoryPaint.dark.opacity(0)], startPoint: .top, endPoint: .bottom).frame(height: 16)
            }
        }
    }

    @ViewBuilder private var words: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !kicker.isEmpty {
                Text(kicker)
                    .font(.chein(.caption, weight: .semibold))
                    .tracking(2.64)
                    .foregroundStyle(skin.mute)
                    .padding(.bottom, 11)
            }
            Text(title)
                .font(skin.title(StoryFrontLayout.titleSize(skin.look) * typeScale, weight: .regular))
                .tracking(StoryFrontLayout.titleSize(skin.look) * 0.01)
                .foregroundStyle(skin.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if !subtitle.isEmpty {
                Text(subtitle)
                    .font(skin.title(15 * textScale, weight: .regular))
                    .lineSpacing(8)
                    .foregroundStyle(skin.mute)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: typeSize.isAccessibilitySize ? nil : 300, alignment: .leading)
                    .padding(.top, 16)
            }
            if !facts.isEmpty {
                // 一行放得下就并排，放不下就一行一个。
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 16) { ForEach(facts) { fact($0) } }
                    VStack(alignment: .leading, spacing: 12) { ForEach(facts) { fact($0) } }
                }
                .padding(.top, 24)
            }
            if let firstStop, !StoryFrontText.clean(firstStop.name).isEmpty { first(firstStop).padding(.top, 26) }
        }
    }

    private func fact(_ fact: StoryFact) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(fact.number ?? "")
                .font(.chein(.title2, weight: .bold))
                .monospacedDigit()
                .tracking(0.72)
                .foregroundStyle(skin.ink)
            Text(fact.unit.text(lang))
                .font(.chein(.caption, weight: .semibold))
                .tracking(0.72)
                .foregroundStyle(skin.mute)
        }
        .fixedSize()
        .accessibilityElement(children: .combine)
    }

    private func first(_ stop: StoryFirstStop) -> some View {
        HStack(alignment: .top, spacing: 10) {
            StoryPinIcon(color: skin.accent)
                .frame(width: 22 * textScale, height: 22 * textScale)
            VStack(alignment: .leading, spacing: 9) {
                Text(CheinCopy(zh: "第一站 · \(stop.name)", en: "First stop · \(stop.name)").text(lang))
                    .font(.chein(.subhead, weight: .bold))
                    .foregroundStyle(skin.ink)
                if !stop.address.isEmpty {
                    Text(stop.address)
                        .font(.system(size: textScale * 12.5))
                        .foregroundStyle(skin.mute)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    /// 封面上下化进底里；下不来就收起，不留空框。
    private func picture(_ url: URL) -> some View {
        CheinAsyncImage(url: url) { phase in
            if phase.error == nil {
                Color.clear
                    .aspectRatio(StoryFrontLayout.coverAspect, contentMode: .fit)
                    .overlay { phase.image?.resizable().scaledToFill() }
                    .clipped()
                    .mask {
                        LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.18),
                                               .init(color: .black, location: 0.72), .init(color: .clear, location: 1)],
                                       startPoint: .top, endPoint: .bottom)
                    }
            }
        }
        .accessibilityHidden(true)
    }

    private func buttons(_ list: [StoryFrontAction]) -> some View {
        VStack(spacing: 8) {
            ForEach(list, id: \.self) { action in
                StoryFrontButton(label: action.words(pet).text(lang), primary: action == actions.first, touched: touched) {
                    switch action {
                    case .start: onStart()
                    case .resume: onResume()
                    case .greet:
                        if greeting != nil { greeted = true }
                        onGreet?()
                    }
                }
                .accessibilityIdentifier("story.front.\(String(describing: action))")
            }
        }
        .padding(.horizontal, StoryFrontLayout.actionSide)
    }
}
