import SwiftUI
import CheinDesign

struct JourneyXmasPage: View {
    @Binding var state: String
    @Environment(\.l05) private var l05
    @Environment(\.cheinLang) private var lang

    var body: some View {
        L05Screen(title: CheinCopy(zh: "圣诞寻树", en: "Christmas Tree Hunt"), showsLargeTitle: false, overImage: true) {
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    ZStack(alignment: .bottomLeading) {
                        RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous)
                            .fill(state == "cover-failed" ? CheinColor.surface : L05Tone.color(2))
                            .frame(height: CheinSpace.rowHeight * 4)
                            .overlay(alignment: .bottom) {
                                LinearGradient(colors: [Color.clear, CheinColor.ground], startPoint: .top, endPoint: .bottom)
                            }
                        if state != "cover-failed" {
                            snow
                        }
                    }
                    VStack(alignment: .leading, spacing: CheinRadius.xs) {
                        L05Text(copy: CheinCopy(zh: "选一座城", en: "Pick a city"), style: .title2, weight: .bold)
                        L05Text(
                            copy: CheinCopy(zh: "每座城有好几条路线、好几个起点。大多数树免费看，要买票的会标出来。", en: "Each city has several routes and starting points. Most trees are free to view. Paid ones are marked."),
                            style: .subhead,
                            color: CheinColor.textSecondary
                        )
                    }
                    .padding(.horizontal, CheinSpace.side)
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: CheinSpace.cardGap), GridItem(.flexible())], spacing: CheinSpace.cardGap) {
                        ForEach(Array(L05Xmas.cities.enumerated()), id: \.element.id) { index, city in
                            cityCard(city, index: index)
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    L05Text(
                        copy: CheinCopy(zh: "本故事改编自查尔斯·狄更斯《圣诞颂歌》（1843）。", en: "This story is adapted from Charles Dickens' A Christmas Carol (1843)."),
                        style: .caption,
                        color: CheinColor.textTertiary,
                        align: .center
                    )
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.bottom, CheinSpace.sectionTop)
                }
            }
        }
    }

    private func cityCard(_ city: L05City, index: Int) -> some View {
        let knit = index % 5 == 4
        return L05HitButton {
            l05.chooseCity(city.id)
            l05.open(CheinLink.to("journey-xmas-city"))
        } label: {
            ZStack(alignment: .bottomLeading) {
                CheinRadius.continuous(CheinRadius.m)
                    .fill(knit ? CheinColor.sealInk : L05Tone.color(index))
                    .frame(minHeight: CheinSpace.rowHeight * 2 + CheinSpace.sectionTop)
                    .overlay(alignment: .bottom) {
                        LinearGradient(colors: [Color.clear, CheinColor.ground], startPoint: .center, endPoint: .bottom)
                    }
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    L05Text(copy: city.name, style: .title3, weight: .bold)
                    L05Text(
                        copy: CheinCopy(
                            zh: "\(city.trees.count) 棵树 · \(city.routes.count) 条路线",
                            en: "\(city.trees.count) trees · \(city.routes.count) routes"
                        ),
                        style: .caption,
                        color: CheinColor.textSecondary
                    )
                }
                .padding(CheinRadius.s)
                if index == 0 {
                    L05Text(copy: CheinCopy(zh: "已点亮 2", en: "Lit up 2"), style: .caption, weight: .bold, color: CheinColor.primaryText)
                        .padding(.horizontal, CheinRadius.xs)
                        .padding(.vertical, CheinRadius.xs)
                        .background(CheinColor.warning, in: Capsule())
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                        .padding(CheinRadius.xs)
                }
            }
            .clipShape(CheinRadius.continuous(CheinRadius.m))
        }
        .accessibilityLabel(Text(city.name.text(lang)))
    }

    private var snow: some View {
        HStack {
            ForEach(0..<6, id: \.self) { _ in
                Circle()
                    .fill(CheinColor.textPrimary)
                    .frame(width: CheinRadius.xs, height: CheinRadius.xs)
                Spacer(minLength: 0)
            }
        }
        .padding(CheinSpace.side)
    }
}

struct JourneyXmasCityPage: View {
    @Binding var state: String
    @Environment(\.l05) private var l05
    @Environment(\.cheinLang) private var lang
    @State private var routeIndex = 0
    @State private var book = false
    @State private var ask: L05Ask?
    @State private var toast: CheinCopy?

    private var city: L05City { L05Xmas.city(l05.cityID) ?? L05Xmas.cities[0] }
    private var picked: Bool { state == "picked" || state == "chosen" }
    private var route: L05Route { city.routes[min(routeIndex, city.routes.count - 1)] }

    var body: some View {
        Group {
            if state == "notfound" {
                L05Screen(title: CheinCopy(zh: "圣诞寻树", en: "Christmas Tree Hunt"), showsLargeTitle: false) {
                    L05Status(symbol: "mappin", title: CheinCopy(zh: "没有这座城", en: "No such city"), actionTitle: CheinCopy(zh: "返回", en: "Back")) { l05.back() }
                }
            } else {
                mapScreen
            }
        }
        .sheet(isPresented: $book) { bookSheet.l05Detent(full: true) }
        .l05AskOverlay($ask)
        .l05Toast($toast)
    }

    private var mapScreen: some View {
        ZStack(alignment: .topLeading) {
            map
            VStack {
                Spacer(minLength: 0)
                sheet
                    .padding(CheinRadius.xs)
            }
            L05Back(overImage: true) { l05.back() }
                .padding(.leading, CheinRadius.xs)
                .padding(.top, CheinSpace.side)
            if state == "chosen" { flip }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(CheinColor.ground)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(navTitle))
    }

    private var navTitle: String {
        lang == .en ? "\(city.name.en) · Christmas Tree Hunt" : "\(city.name.zh) · 圣诞寻树"
    }

    private var map: some View {
        ZStack {
            CheinColor.surface
            if state == "nomap" {
                L05Text(
                    copy: CheinCopy(zh: "地图加载失败，仍可直接选路线出发", en: "Couldn't load the map. You can still pick a route and start."),
                    style: .subhead,
                    color: CheinColor.textSecondary,
                    align: .center
                )
                .padding(CheinSpace.side)
            } else {
                VStack(spacing: CheinSpace.cardGap) {
                    Capsule()
                        .fill(CheinColor.accent.opacity(0.35))
                        .frame(height: CheinSpace.side)
                        .padding(.horizontal, CheinSpace.sectionTop)
                    HStack(spacing: CheinSpace.cardGap) {
                        ForEach(Array(city.routes.enumerated()), id: \.offset) { index, item in
                            let dim = picked && routeIndex != index
                            L05HitButton { pick(index) } label: {
                                Text(letter(index))
                                    .font(.chein(.body, weight: .bold))
                                    .foregroundStyle(CheinColor.primaryText)
                                    .frame(width: CheinSpace.hit, height: CheinSpace.hit)
                                    .background(L05Tone.color(index), in: Circle())
                                    .opacity(dim ? 0.35 : 1)
                            }
                            .accessibilityLabel(Text(item.name.text(lang)))
                        }
                    }
                }
            }
        }
        .ignoresSafeArea()
    }

    private var sheet: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                if picked {
                    detail
                } else {
                    overview
                }
            }
            .padding(CheinSpace.side)
        }
        .frame(maxHeight: CheinSpace.rowHeight * 6)
        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.l))
    }

    @ViewBuilder
    private var overview: some View {
        if state == "resume" {
            HStack(spacing: CheinRadius.s) {
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    L05Text(copy: CheinCopy(zh: "上次走到", en: "Last reached"), style: .caption, color: CheinColor.textTertiary)
                    L05Text(copy: resumeCopy, style: .subhead, weight: .semibold)
                }
                CheinButton(CheinCopy(zh: "重新开始", en: "Start over").text(lang), kind: .secondary) {
                    ask = L05Ask(
                        title: CheinCopy(zh: "重新开始？", en: "Start over?"),
                        message: CheinCopy(zh: "上次的进度会清空", en: "Your last progress will be cleared"),
                        confirm: CheinCopy(zh: "重新开始", en: "Start over"),
                        destructive: true
                    ) { state = "normal" }
                }
                CheinButton(CheinCopy(zh: "继续", en: "Continue").text(lang)) {
                    l05.open(CheinLink.to("xmas-hunt"))
                }
            }
        }
        L05Text(copy: city.blurb, style: .subhead, weight: .bold)
        L05Text(copy: city.best, style: .caption, color: CheinColor.textSecondary)
        ForEach(Array(city.routes.enumerated()), id: \.offset) { index, item in
            L05HitButton { pick(index) } label: {
                HStack(alignment: .top, spacing: CheinRadius.s) {
                    Text(letter(index))
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.primaryText)
                        .frame(width: CheinSpace.hit, height: CheinSpace.hit)
                        .background(L05Tone.color(index), in: Circle())
                    VStack(alignment: .leading, spacing: CheinRadius.xs) {
                        L05Text(copy: item.name, style: .body, weight: .semibold)
                        Text(L05Format.routeLine(item, lang))
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                        L05Text(copy: item.fit, style: .caption, color: CheinColor.accent)
                    }
                    Spacer(minLength: 0)
                }
                .padding(CheinRadius.s)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.hit, alignment: .leading)
                .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.m))
            }
        }
        HStack(spacing: CheinRadius.s) {
            L05HitButton { book = true } label: {
                VStack(spacing: 0) {
                    Text("2 / \(city.trees.count)")
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                    L05Text(copy: CheinCopy(zh: "图鉴", en: "Collection"), style: .caption, color: CheinColor.textSecondary)
                }
                .frame(minWidth: CheinSpace.hit, minHeight: CheinSpace.hit)
                .padding(.horizontal, CheinRadius.s)
                .background(CheinColor.secondaryFill, in: Capsule())
            }
            L05Text(copy: CheinCopy(zh: "点地图上的路线，或下面的一条", en: "Tap a route on the map, or one below"), style: .caption, color: CheinColor.textSecondary)
        }
    }

    private var resumeCopy: CheinCopy {
        let first = city.routes[0]
        let tree = city.trees[first.stops[min(1, first.stops.count - 1)]]
        return CheinCopy(zh: "\(first.name.zh) · \(tree.name.zh)", en: "\(first.name.en) · \(tree.name.en)")
    }

    private var detail: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            HStack(alignment: .top, spacing: CheinRadius.s) {
                Text(letter(routeIndex))
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.primaryText)
                    .frame(width: CheinSpace.hit, height: CheinSpace.hit)
                    .background(L05Tone.color(routeIndex), in: Circle())
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    L05Text(copy: route.name, style: .title3, weight: .bold)
                    Text(lang == .en
                         ? "Walk \(route.kilometers) km · about \(L05Format.hours(route.minutes, lang)) · \(route.stops.count) trees"
                         : "走路 \(route.kilometers) 公里 · 约 \(L05Format.hours(route.minutes, lang)) · \(route.stops.count) 棵树")
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            L05Text(
                copy: CheinCopy(zh: "从 \(route.from.zh) 出发", en: "Start from \(route.from.en)"),
                style: .subhead
            )
            fact(CheinCopy(
                zh: "故事约 \(L05Format.hours(route.story, .zh))，比走路长，可以坐下来听；中途可「今天先到这儿」，改天接着走",
                en: "About \(L05Format.hours(route.story, .en)) of story, longer than a walk. You can sit and listen, pause with \"Stop here for today,\" and pick it up another day"
            ), paid: false)
            if route.rests > 0 {
                fact(CheinCopy(
                    zh: "\(route.rests) 处可以歇脚、上洗手间、暖和一下",
                    en: "\(route.rests) places where you can rest, use the restroom, and warm up"
                ), paid: false)
            }
            fact(CheinCopy(zh: "建议：\(city.best.zh)", en: "Tip: \(city.best.en)"), paid: false)
            if !route.paid.isEmpty {
                fact(CheinCopy(
                    zh: "收费：" + route.paid.map(\.zh).joined(separator: "；"),
                    en: "Fee: " + route.paid.map(\.en).joined(separator: "; ")
                ), paid: true)
            }
            ForEach(Array(route.stops.enumerated()), id: \.offset) { index, treeIndex in
                let tree = city.trees[treeIndex]
                HStack(alignment: .top, spacing: CheinRadius.s) {
                    Text("\(index + 1)")
                        .font(.chein(.caption, weight: .bold))
                        .foregroundStyle(CheinColor.primaryText)
                        .frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
                        .background(L05Tone.color(routeIndex), in: Circle())
                    VStack(alignment: .leading, spacing: CheinRadius.xs) {
                        L05Text(copy: tree.name, style: .subhead, weight: .semibold)
                        Text(stopLine(tree))
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            HStack(spacing: CheinSpace.cardGap) {
                CheinButton(CheinCopy(zh: "返回", en: "Back").text(lang), kind: .secondary) { state = "normal" }
                CheinButton(CheinCopy(zh: "选择这条路线", en: "Choose this route").text(lang)) { state = "chosen" }
            }
        }
    }

    private func fact(_ copy: CheinCopy, paid: Bool) -> some View {
        L05Text(copy: copy, style: .caption, color: paid ? CheinColor.warning : CheinColor.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(CheinRadius.s)
            .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.xs))
    }

    private func stopLine(_ tree: L05Tree) -> String {
        let address = L05Format.prefix(tree.address, lang)
        if tree.paid {
            return lang == .en ? "\(address) · Ticket required" : "\(address) · 需购票"
        }
        return address
    }

    private var flip: some View {
        L05HitButton { l05.open(CheinLink.to("xmas-hunt")) } label: {
            VStack(spacing: CheinSpace.cardGap) {
                L05Text(copy: route.name, style: .title2, weight: .bold, align: .center)
                L05Text(
                    copy: CheinCopy(
                        zh: "\(city.name.zh) · \(route.stops.count) 棵树 · 一个狄更斯的圣诞故事",
                        en: "\(city.name.en) · \(route.stops.count) trees · A Dickens Christmas story"
                    ),
                    style: .subhead,
                    align: .center
                )
                L05Text(copy: CheinCopy(zh: "出发", en: "Go"), style: .body, weight: .bold, color: CheinColor.primaryText)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinSpace.hit)
                    .background(CheinColor.primaryFill, in: Capsule())
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 4)
            .background(CheinColor.sealInk, in: CheinRadius.continuous(CheinRadius.card))
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(CheinColor.ground.opacity(0.4))
        }
        .accessibilityLabel(Text(CheinCopy(zh: "出发", en: "Go").text(lang)))
    }

    private var bookSheet: some View {
        ScrollView {
            VStack(spacing: CheinSpace.cardGap) {
                L05Text(copy: CheinCopy(zh: "\(city.name.zh) · 圣诞树图鉴", en: "\(city.name.en) · Christmas tree codex"), style: .title3, weight: .bold, align: .center)
                    .frame(maxWidth: .infinity)
                L05Text(
                    copy: CheinCopy(zh: "2 / \(city.trees.count) 棵已点亮", en: "2 / \(city.trees.count) trees lit"),
                    style: .subhead,
                    color: CheinColor.textSecondary,
                    align: .center
                )
                .frame(maxWidth: .infinity)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CheinRadius.xs), count: 3), spacing: CheinRadius.xs) {
                    ForEach(Array(city.trees.enumerated()), id: \.offset) { index, tree in
                        let lit = index < 2
                        L05HitButton {
                            toast = CheinCopy(
                                zh: "\(tree.name.zh) · \(lit ? "已点亮" : "还没去过")",
                                en: "\(tree.name.en) · \(lit ? "Lit up" : "Haven't been")"
                            )
                        } label: {
                            VStack(spacing: CheinRadius.xs) {
                                CheinRadius.continuous(CheinRadius.s)
                                    .fill(lit ? L05Tone.color(index) : CheinColor.surface)
                                    .frame(height: CheinSpace.rowHeight)
                                L05Text(copy: tree.name, style: .caption, weight: .semibold, align: .center)
                                L05Text(
                                    copy: lit ? CheinCopy(zh: "已点亮", en: "Lit up") : (tree.paid ? CheinCopy(zh: "需购票", en: "Ticket required") : CheinCopy(zh: "未点亮", en: "Not lit")),
                                    style: .caption,
                                    color: CheinColor.textTertiary,
                                    align: .center
                                )
                            }
                            .padding(CheinRadius.xs)
                            .frame(maxWidth: .infinity, minHeight: CheinSpace.hit)
                            .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
                        }
                    }
                }
                CheinButton(CheinCopy(zh: "好", en: "OK").text(lang)) { book = false }
            }
            .padding(CheinSpace.side)
        }
        .background(CheinColor.ground)
        .l05Toast($toast)
    }

    private func pick(_ index: Int) {
        routeIndex = index
        state = "picked"
    }

    private func letter(_ index: Int) -> String {
        String(UnicodeScalar(65 + index) ?? "A")
    }
}
