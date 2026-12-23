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
    private let topInset: CGFloat
    private let onStart: () -> Void, onResume: () -> Void
    private let onGreet: (() -> Void)?

    @Environment(\.storySkin) private var skin
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .largeTitle) private var typeScale: CGFloat = 1
    @State private var touched = 0

    /// `firstStop`、`onGreet` 不给就不画那一行、那个按钮。`topInset` 是安全区以下留给返回按钮的高。
    public init(title: String, subtitle: String, kicker: String, cover: URL?, facts: [StoryFact], canResume: Bool,
                firstStop: StoryFirstStop? = nil, pet: Pet = .peng, topInset: CGFloat = 56,
                onGreet: (() -> Void)? = nil, onStart: @escaping () -> Void, onResume: @escaping () -> Void) {
        self.title = title; self.subtitle = subtitle; self.kicker = kicker; self.cover = cover
        self.facts = StoryFact.shown(facts); self.canResume = canResume
        self.firstStop = firstStop; self.pet = pet; self.topInset = topInset
        self.onGreet = onGreet; self.onStart = onStart; self.onResume = onResume
    }

    private var actions: [StoryFrontAction] { StoryFrontAction.list(canResume: canResume, canGreet: onGreet != nil) }
    private var pinned: [StoryFrontAction] { StoryFrontAction.pinned(actions, largeType: typeSize.isAccessibilitySize) }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                words.padding(.horizontal, StoryFrontLayout.side)
                if let cover { picture(cover).padding(.top, 20) }
                let rest = Array(actions.dropFirst(pinned.count))
                if !rest.isEmpty { buttons(rest).padding(.top, 20) }
            }
            .padding(.top, topInset)
            .padding(.bottom, 20)
            .frame(maxWidth: StoryFrontLayout.maxWidth, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            buttons(pinned)
                .padding(.top, 20)
                .padding(.bottom, 8)
                .frame(maxWidth: StoryFrontLayout.maxWidth)
                .frame(maxWidth: .infinity)
                .background {
                    LinearGradient(stops: [.init(color: skin.ground.opacity(0), location: 0), .init(color: skin.ground, location: 0.2)],
                                   startPoint: .top, endPoint: .bottom)
                        .ignoresSafeArea()
                }
        }
        .background { StoryFrontBackdrop().ignoresSafeArea() }
        .simultaneousGesture(TapGesture().onEnded { touched += 1 })
        .accessibilityIdentifier("story.front")
    }

    @ViewBuilder private var words: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !kicker.isEmpty {
                Text(kicker)
                    .font(.chein(.caption, weight: .semibold))
                    .tracking(2.6)
                    .foregroundStyle(skin.inkSoft)
                    .padding(.bottom, 14)
            }
            Text(title)
                .font(skin.title(StoryFrontLayout.titleSize(skin.look) * typeScale, weight: .regular))
                .foregroundStyle(skin.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if !subtitle.isEmpty {
                Text(subtitle)
                    .font(skin.look == .paper ? skin.body(15) : .chein(.subhead))
                    .lineSpacing(6)
                    .foregroundStyle(skin.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 14)
            }
            if !facts.isEmpty {
                // 一行放得下就并排，放不下就一行一个。
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 20) { ForEach(facts) { fact($0) } }
                    VStack(alignment: .leading, spacing: 12) { ForEach(facts) { fact($0) } }
                }
                .padding(.top, 22)
            }
            if let firstStop, !StoryFrontText.clean(firstStop.name).isEmpty { first(firstStop).padding(.top, 24) }
        }
        .shadow(color: skin.look == .survival || skin.look == .cyber ? skin.ground.opacity(0.7) : .clear, radius: 7)
    }

    private func fact(_ fact: StoryFact) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(fact.number ?? "")
                .font(.chein(.title2, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(skin.ink)
            Text(fact.unit.text(lang))
                .font(.chein(.caption, weight: .semibold))
                .foregroundStyle(skin.inkSoft)
        }
        .fixedSize()
        .accessibilityElement(children: .combine)
    }

    private func first(_ stop: StoryFirstStop) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: "mappin.and.ellipse")
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(skin.accent)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(CheinCopy(zh: "第一站 · \(stop.name)", en: "First stop · \(stop.name)").text(lang))
                    .font(.chein(.subhead, weight: .bold))
                    .foregroundStyle(skin.ink)
                if !stop.address.isEmpty {
                    Text(stop.address)
                        .font(.chein(.footnote))
                        .foregroundStyle(skin.inkSoft)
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
                    case .greet: onGreet?()
                    }
                }
                .accessibilityIdentifier("story.front.\(String(describing: action))")
            }
        }
        .padding(.horizontal, StoryFrontLayout.actionSide)
    }
}
