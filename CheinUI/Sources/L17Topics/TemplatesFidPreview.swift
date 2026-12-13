import SwiftUI
import CheinDesign

/// topic-preview · theme-entry layout (proto zz-opt.js §4 over template.js):
/// full-bleed Ken Burns cover with a chapter tint that cross-fades, "上海 · 主题模板 · N 章" + the current chapter,
/// the stacked chapter deck (tap / swipe to send the front card down, long-press to lift + flip it), pager dots,
/// pill + big title + subtitle + two CTAs, then the info block with staggered rises.
struct L17TopicPreview: View {
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject private var reading = L17Reading.shared
    @State private var index = 0
    @State private var flip: Int?
    @State private var theme = L17TplHandoff.theme()

    private var deck: [L17Chapter] { L17Data.chapters }
    private var chapters: [L17Chapter] { L17Data.slicedChapters(nodeBudget: min(theme.games, 6)) }
    private var stops: [L17Node] { chapters.flatMap(\.nodes) }

    var body: some View {
        Group {
            switch session.pageState {
            case "loading":
                VStack(spacing: 0) {
                    L17TplBareNav()
                    L17TplSkeleton()
                        .padding(.top, L17Metric.inset)
                    Spacer(minLength: 0)
                }
            case "error":
                VStack(spacing: L17Metric.stack) {
                    L17TplBareNav()
                    Spacer(minLength: 0)
                    L17Icon(name: "exclamationmark.triangle", style: .title2, color: CheinColor.warning)
                    L17Text(L17Copy("主题模板加载失败", "Theme templates failed to load"), style: .body, weight: .semibold, alignment: .center)
                    L17TplBusyButton(title: L17Copy("重试", "Try again"), kind: .secondary) {
                        withAnimation(reduceMotion ? nil : CheinMotion.push) { session.pageState = "normal" }
                    }
                    .padding(.horizontal, L17Metric.block)
                    Spacer(minLength: 0)
                }
            case "missing-param":
                VStack(spacing: 0) {
                    L17TplBareNav()
                    Spacer(minLength: 0)
                    L17BrokenLink { session.back() }
                    Spacer(minLength: 0)
                }
            default:
                ZStack {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 0) {
                            hero
                            info
                        }
                    }
                    if let flip {
                        L17TplFlipCard(
                            chapters: deck,
                            index: flip,
                            onClose: { self.flip = nil },
                            onStart: {
                                self.flip = nil
                                session.go("play-session")
                            }
                        )
                        .zIndex(10)
                        .transition(.identity)
                    }
                }
            }
        }
        .l17Chrome($session)
        .environment(\.dynamicTypeSize, reading.size)
    }

    // MARK: hero

    private var currentKey: CheinCopy {
        guard !deck.isEmpty else { return L17Copy("", "") }
        return L17TplStory.split(deck[index % deck.count].title).key
    }

    private var hero: some View {
        ZStack(alignment: .top) {
            backdrop
            VStack(spacing: 0) {
                HStack {
                    L17BackButton()
                    Spacer()
                }
                .padding(.horizontal, L17Metric.tight)
                VStack(spacing: L17Metric.tight / 2) {
                    L17Text(L17Copy("上海 · 主题模板 · \(deck.count) 章", "Shanghai · Theme templates · \(deck.count) chapters"), style: .caption, weight: .semibold, color: CheinColor.textSecondary, alignment: .center)
                        .tracking(1.5)
                    L17Text(currentKey, style: .title3, weight: .semibold, alignment: .center)
                        .id(index)
                        .transition(.opacity.combined(with: .offset(y: L17Metric.tight / 2)))
                }
                .frame(maxWidth: .infinity)
                .padding(.top, CheinSpace.sectionTop + L17Metric.tight)
                .animation(reduceMotion ? nil : CheinMotion.push, value: index)
                .accessibilityElement(children: .combine)
                L17TplWelcomeDeck(chapters: deck, current: $index) { lifted in
                    flip = lifted
                }
                .padding(.top, CheinSpace.sectionTop + L17Metric.block + L17Metric.stack)
                textBlock
                    .padding(.horizontal, CheinSpace.titleToContent)
                    .padding(.top, L17Metric.block)
                    .padding(.bottom, CheinSpace.sectionTop)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(minHeight: L17Metric.poster + L17Metric.cover * 2 + CheinSpace.sectionTop)
    }

    private var backdrop: some View {
        GeometryReader { geo in
            ZStack {
                L17Mark(symbol: theme.symbol, picture: theme.cover)
                    .modifier(L17KenBurns())
                ZStack {
                    ForEach(Array(deck.enumerated()), id: \.element.id) { offset, chapter in
                        L17Mark(symbol: L17TplStory.symbol(chapter), picture: chapter.cover)
                            .scaleEffect(1.3)
                            .blur(radius: CheinSpace.sectionTop + L17Metric.stack)
                            .saturation(1.3)
                            .opacity(offset == index % max(deck.count, 1) ? 0.55 : 0)
                    }
                }
                .animation(reduceMotion ? nil : CheinMotion.sheet.speed(0.5), value: index)
                LinearGradient(
                    stops: [
                        .init(color: CheinColor.ground.opacity(0.35), location: 0),
                        .init(color: CheinColor.ground.opacity(0.05), location: 0.22),
                        .init(color: .clear, location: 0.45),
                        .init(color: CheinColor.ground.opacity(0.55), location: 0.68),
                        .init(color: CheinColor.ground.opacity(0.92), location: 1)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var textBlock: some View {
        VStack(alignment: .leading, spacing: L17Metric.tight) {
            L17Text(L17Copy("主题模板 · 可直接套用", "Theme templates · Ready to use"), style: .caption, weight: .semibold)
                .padding(.horizontal, L17Metric.stack)
                .frame(minHeight: CheinSpace.titleToContent)
                .background(.ultraThinMaterial, in: Capsule())
                .l17TplRise(0.15)
            L17Text(theme.title, style: .largeTitle, weight: .bold)
                .l17TplRise(0.2)
            L17Text(theme.subtitle, style: .subhead, color: CheinColor.textSecondary)
                .l17TplRise(0.25)
            HStack(spacing: L17Metric.stack - 2) {
                CheinButton(L17Copy("查看详情", "View details").text(lang), kind: .secondary) {
                    L17TplHandoff.themeID = theme.id
                    session.go("topic-template-detail", params: ["id": theme.id])
                }
                L17TplBusyButton(title: L17Copy("用这个模板", "Use this template")) {
                    L17TplHandoff.themeID = theme.id
                    session.go("publish-topic", params: ["fromTemplate": theme.id])
                }
            }
            .padding(.top, L17Metric.tight - 2)
            .l17TplRise(0.6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: info

    private var info: some View {
        VStack(alignment: .leading, spacing: 0) {
            L17Text(theme.title, style: .title1, weight: .heavy)
                .l17TplRise(0.25)
            VStack(alignment: .leading, spacing: L17Metric.stack - 1) {
                ForEach(Array(checks.enumerated()), id: \.offset) { offset, item in
                    HStack(alignment: .center, spacing: L17Metric.stack - 2) {
                        L17Icon(name: "checkmark", style: .body, color: CheinColor.success)
                        L17Text(item, style: .subhead)
                    }
                    .l17TplRise(0.35 + Double(offset) * 0.08)
                }
            }
            .padding(.top, L17Metric.inset + 1)
            VStack(alignment: .leading, spacing: L17Metric.stack - 1) {
                L17Text(intro, style: .subhead, color: CheinColor.textSecondary)
                    .lineLimit(4)
                ForEach(Array(chapters.enumerated()), id: \.element.id) { offset, chapter in
                    Button(action: { flip = offset }) {
                        VStack(alignment: .leading, spacing: 2) {
                            L17Text(chapter.title, style: .subhead, weight: .bold)
                            L17Text(chapter.story, style: .footnote, color: CheinColor.textSecondary)
                                .lineLimit(2)
                        }
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(L17PressStyle())
                    .accessibilityHint(Text(L17Copy("展开章节卡", "Opens the chapter card").text(lang)))
                }
            }
            .padding(.top, L17Metric.inset + 3)
        }
        .padding(.horizontal, L17Metric.inset + 5)
        .padding(.top, L17Metric.block - 2)
        .padding(.bottom, CheinSpace.sectionTop + L17Metric.stack)
    }

    private var checks: [CheinCopy] {
        let durZH = L17Minutes.zh(theme.minutes)
        let durEN = L17Minutes.en(theme.minutes)
        if theme.productType == 1 {
            return [
                L17Copy("\(chapters.count) 章节 · \(stops.count) 节点", "\(chapters.count) chapters · \(stops.count) stops"),
                L17Copy("约 \(durZH)", "About \(durEN)"),
                L17Copy("勋章「年轮收藏家」", "Badge “Tree Ring Collector”")
            ]
        }
        if stops.count <= 1 {
            return [L17Copy("1 个玩法", "1 game"), L17Copy("约 \(durZH)", "About \(durEN)")]
        }
        let heads = chapters.map { chapter -> CheinCopy in
            let zh = chapter.title.zh.split(separator: " ").first.map(String.init) ?? chapter.title.zh
            let en = chapter.title.en.split(separator: "·").first.map { $0.trimmingCharacters(in: .whitespaces) } ?? chapter.title.en
            return L17Copy(zh, en)
        }
        let each = max(1, Int((Double(theme.minutes) / Double(max(stops.count, 1))).rounded()))
        return [
            L17Copy(heads.map(\.zh).joined(separator: " / "), heads.map(\.en).joined(separator: " / ")),
            L17Copy("\(stops.count) 个小玩法", "\(stops.count) small games"),
            L17Copy("首局约 \(L17Minutes.zh(each))", "First round about \(L17Minutes.en(each))")
        ]
    }

    private var intro: CheinCopy {
        L17Copy(
            "\(theme.subtitle.zh)。跟着线索走完 \(chapters.count) 章，每一站都有一个小玩法等你完成；走到最后，就能拼出这座城市藏起来的答案。",
            "\(theme.subtitle.en). Follow the clues through \(chapters.count) chapters. Each stop has a small game waiting, and the last one spells out the answer the city hid."
        )
    }
}
