import CheinDesign
import Combine
import SwiftUI

struct TemplateRoot: View {
    let state: String
    @EnvironmentObject private var session: L01Session

    var body: some View {
        L01Scroll {
            VStack(alignment: .leading, spacing: CheinSpace.sectionTop) {
                L01RootChrome(title: CheinCopy(zh: "模板", en: "Templates")) {
                    L01IconButton(system: "magnifyingglass", label: CheinCopy(zh: "搜索", en: "Search")) { session.open("search") }
                }
                L01FolderTabs(
                    titles: [CheinCopy(zh: "主题", en: "Themes"), CheinCopy(zh: "玩法", en: "Games")],
                    counts: [L01Fixtures.topics.count, L01Fixtures.gameBadgeCount],
                    index: $session.templateTab
                )
                if state == "loading" {
                    L01Skeleton()
                } else if state == "empty" {
                    L01Empty(
                        title: CheinCopy(zh: "还没有可用的模板", en: "No templates available yet"),
                        detail: CheinCopy(zh: "换个分类看看，或者自己发布一个", en: "Try another category, or publish your own"),
                        actionTitle: CheinCopy(zh: "发布模板", en: "Publish")
                    ) { session.menu = session.publishMenu() }
                } else {
                    carousel
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: CheinSpace.cardGap) {
                            ForEach(L01Fixtures.templateChips.indices, id: \.self) { i in
                                CheinChip(L01Fixtures.templateChips[i].text(chipLang), isOn: session.templateChip == i) {
                                    session.templateChip = i
                                }
                            }
                        }
                        .padding(.horizontal, CheinSpace.side)
                    }
                    .cheinHaptic(.selection, trigger: session.templateChip)
                    if session.templateTab == 0 { themeLists } else { gameList }
                }
            }
        }
        .onAppear { session.startCarousel() }
    }

    @Environment(\.cheinLang) private var chipLang

    private var allow: [String]? { L01Fixtures.templateAllow[min(session.templateChip, L01Fixtures.templateAllow.count - 1)] }

    private func matches(_ id: String) -> Bool {
        guard let allow else { return true }
        return allow.contains(id)
    }

    private var carousel: some View {
        let cards = Array(L01Fixtures.topics.prefix(3))
        return VStack(spacing: CheinSpace.cardGap) {
            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: CheinSpace.cardGap) {
                        ForEach(cards.indices, id: \.self) { i in
                            let topic = cards[i]
                            L01Hold(make: { session.cardHoldMenu(page: "template-detail") }) {
                            Button { session.consumeTap { session.open("template-detail", fromCard: true) } } label: {
                                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                                    Spacer(minLength: 0)
                                    L01Text(topic.tag)
                                        .font(.chein(.caption, weight: .semibold))
                                        .foregroundStyle(CheinColor.primaryText)
                                        .padding(.horizontal, CheinSpace.side)
                                        .frame(minHeight: CheinHit.minimum)
                                        .background(CheinColor.success, in: Capsule())
                                    L01Text(topic.title).font(.chein(.title3, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                                    L01Text(topic.meta).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                                }
                                .frame(minHeight: CheinSpace.rowHeight * 3, alignment: .bottomLeading)
                                .padding(CheinSpace.side)
                                .containerRelativeFrame(.horizontal) { length, _ in length - CheinSpace.rowHeight }
                                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                            }
                            .buttonStyle(L01PressStyle())
                            .id(i)
                            }
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                }
                .onChange(of: session.carousel) { _, index in
                    withAnimation(CheinMotion.push) { proxy.scrollTo(index, anchor: .leading) }
                }
                .simultaneousGesture(DragGesture(minimumDistance: 0).onChanged { _ in session.holdCarousel() })
            }
            HStack(spacing: CheinSpace.cardGap) {
                ForEach(cards.indices, id: \.self) { i in
                    Circle()
                        .fill(i == session.carousel ? CheinColor.textPrimary : CheinColor.textTertiary)
                        .frame(width: CheinRadius.xs, height: CheinRadius.xs)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(cards.indices.contains(session.carousel) ? cards[session.carousel].title.text(chipLang) : ""))
        }
    }

    private var themeLists: some View {
        let all = Array(L01Fixtures.topics.prefix(5)).filter { matches($0.id) }
        let quick = Array(L01Fixtures.topics.dropFirst(3)).filter { matches($0.id) }
        return VStack(alignment: .leading, spacing: CheinSpace.side) {
            if all.isEmpty && quick.isEmpty { filterEmpty }
            if !all.isEmpty {
                L01SectionHead(title: CheinCopy(zh: "全部主题", en: "All themes"), actionTitle: CheinCopy(zh: "更多", en: "More")) {
                    session.open("topic-list")
                }
                ForEach(all) { row($0) }
            }
            if !quick.isEmpty {
                L01SectionHead(title: CheinCopy(zh: "两小时内玩完", en: "Done playing within two hours"))
                ForEach(quick) { row($0) }
            }
        }
    }

    private var gameList: some View {
        let games = (Array(L01Fixtures.topics.dropFirst(5)) + Array(L01Fixtures.topics.prefix(2))).filter { matches($0.id) }
        return VStack(alignment: .leading, spacing: CheinSpace.side) {
            if games.isEmpty { filterEmpty }
            else {
                L01SectionHead(title: CheinCopy(zh: "全部玩法", en: "All games"))
                ForEach(games) { row($0) }
            }
        }
    }

    private var filterEmpty: some View {
        L01Empty(
            title: CheinCopy(zh: "这个分类还没有模板", en: "No templates in this category yet"),
            detail: CheinCopy(zh: "换个分类看看，或者自己发布一个", en: "Try another category, or publish your own")
        )
    }

    private func row(_ topic: L01Fixtures.Topic) -> some View {
        L01Hold(make: { session.cardHoldMenu(page: "template-detail") }) {
        Button { session.consumeTap { session.open("template-detail", fromCard: true) } } label: {
            HStack(alignment: .top, spacing: CheinSpace.side) {
                RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous)
                    .fill(CheinColor.secondaryFill)
                    .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    L01Text(topic.title).font(.chein(.body, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                    L01Text(topic.sub).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                    L01Text(topic.tag).font(.chein(.caption, weight: .semibold)).foregroundStyle(CheinColor.success)
                    L01Text(topic.meta).font(.chein(.caption)).foregroundStyle(CheinColor.textTertiary)
                }
                Spacer(minLength: CheinSpace.side)
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinSpace.rowHeight)
        }
        .buttonStyle(L01PressStyle())
        }
    }
}


struct TemplatePage: View {
    let state: String
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @StateObject private var deck = L01Deck()

    var body: some View {
        L01Scroll {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                HStack {
                    Spacer()
                    L01IconButton(system: "magnifyingglass", label: CheinCopy(zh: "搜索", en: "Search")) { session.open(CheinLink.to("search")) }
                }
                .padding(.horizontal, CheinSpace.side)
                L01Segments(
                    titles: [
                        CheinCopy(zh: "主题 \(L01Fixtures.topics.count)", en: "Themes \(L01Fixtures.topics.count)"),
                        CheinCopy(zh: "玩法 \(L01Fixtures.gameBadgeCount)", en: "Games \(L01Fixtures.gameBadgeCount)")
                    ],
                    index: $session.templateTab
                )
                if state == "loading" {
                    L01Skeleton()
                } else if state == "empty" {
                    L01Empty(
                        title: CheinCopy(zh: "还没有可用的模板", en: "No templates available yet"),
                        detail: CheinCopy(zh: "换个分类看看，或者自己发布一个", en: "Try another category, or publish your own"),
                        actionTitle: CheinCopy(zh: "发布模板", en: "Publish")
                    ) { publishMenu() }
                } else {
                    carousel
                    L01Segments(titles: L01Fixtures.templateChips, index: $session.templateChip)
                    if session.templateTab == 0 { themeLists } else { gameList }
                }
            }
        }
        .onAppear { session.startCarousel() }
        .overlay { L01DeckHost(deck: deck) }
    }

    private var allow: [String]? { L01Fixtures.templateAllow[min(session.templateChip, L01Fixtures.templateAllow.count - 1)] }

    private func matches(_ id: String) -> Bool {
        guard let allow else { return true }
        return allow.contains(id)
    }

    private var carousel: some View {
        let cards = Array(L01Fixtures.topics.prefix(3))
        return VStack(spacing: CheinSpace.cardGap) {
            if cards.indices.contains(session.carousel) {
                let topic = cards[session.carousel]
                Button { session.open(CheinLink.to("template-detail")) } label: {
                    VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                        L01Text(topic.tag)
                            .font(.chein(.caption, weight: .semibold))
                            .foregroundStyle(CheinColor.primaryText)
                            .padding(.horizontal, CheinSpace.side)
                            .frame(minHeight: CheinHit.minimum)
                            .background(CheinColor.success, in: Capsule())
                        L01Text(topic.title).font(.chein(.title3, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                        L01Text(topic.meta).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                    }
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 3, alignment: .bottomLeading)
                    .padding(CheinSpace.side)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                }
                .buttonStyle(L01RootMinePressStyle())
                .padding(.horizontal, CheinSpace.side)
                .animation(CheinMotion.push, value: session.carousel)
            }
            HStack(spacing: CheinSpace.cardGap) {
                ForEach(cards.indices, id: \.self) { i in
                    Circle()
                        .fill(i == session.carousel ? CheinColor.textPrimary : CheinColor.textTertiary)
                        .frame(width: CheinRadius.xs, height: CheinRadius.xs)
                }
            }
        }
    }

    private var themeLists: some View {
        let all = Array(L01Fixtures.topics.prefix(5)).filter { matches($0.id) }
        let quick = Array(L01Fixtures.topics.dropFirst(3)).filter { matches($0.id) }
        return VStack(alignment: .leading, spacing: CheinSpace.side) {
            if all.isEmpty && quick.isEmpty { filterEmpty }
            if !all.isEmpty {
                L01SectionHead(title: CheinCopy(zh: "全部主题", en: "All themes"), actionTitle: CheinCopy(zh: "更多", en: "More")) {
                    session.open(CheinLink.to("topic-list"))
                }
                ForEach(all) { row($0) }
            }
            if !quick.isEmpty {
                L01SectionHead(title: CheinCopy(zh: "两小时内玩完", en: "Done playing within two hours"))
                ForEach(quick) { row($0) }
            }
        }
    }

    private var gameList: some View {
        let games = (Array(L01Fixtures.topics.dropFirst(5)) + Array(L01Fixtures.topics.prefix(2))).filter { matches($0.id) }
        return VStack(alignment: .leading, spacing: CheinSpace.side) {
            if games.isEmpty { filterEmpty }
            else {
                L01SectionHead(title: CheinCopy(zh: "全部玩法", en: "All games"))
                ForEach(games) { row($0) }
            }
        }
    }

    private var filterEmpty: some View {
        L01Empty(
            title: CheinCopy(zh: "这个分类还没有模板", en: "No templates in this category yet"),
            detail: CheinCopy(zh: "换个分类看看，或者自己发布一个", en: "Try another category, or publish your own")
        )
    }

    private func row(_ topic: L01Fixtures.Topic) -> some View {
        Button { session.open(CheinLink.to("template-detail")) } label: {
            HStack(alignment: .top, spacing: CheinSpace.side) {
                RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous)
                    .fill(CheinColor.secondaryFill)
                    .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    L01Text(topic.title).font(.chein(.body, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                    L01Text(topic.sub).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                    L01Text(topic.tag).font(.chein(.caption, weight: .semibold)).foregroundStyle(CheinColor.success)
                    L01Text(topic.meta).font(.chein(.caption)).foregroundStyle(CheinColor.textTertiary)
                }
                Spacer(minLength: CheinSpace.side)
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinSpace.rowHeight)
        }
        .buttonStyle(L01RootMinePressStyle())
    }

    private func publishMenu() {
        deck.menu = L01Menu(
            title: CheinCopy(zh: "发布模板", en: "Publish"),
            message: CheinCopy(zh: "选择你要发布的内容", en: "What would you like to publish?"),
            items: [
                L01MenuItem(title: CheinCopy(zh: "发布主题", en: "Publish theme")) { session.open(CheinLink.to("publish-topic")) },
                L01MenuItem(title: CheinCopy(zh: "发布玩法模板", en: "Publish game")) { session.open(CheinLink.to("publish-template")) }
            ]
        )
    }
}


