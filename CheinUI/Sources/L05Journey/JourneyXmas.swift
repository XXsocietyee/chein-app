import SwiftUI
import CheinDesign

struct JourneyXmasPage: View {
    @Binding var state: String
    @Environment(\.l05) private var l05
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var offset: CGFloat = 0
    @State private var risen = false

    private var heroHeight: CGFloat { CheinSpace.rowHeight * 5 + CheinRadius.s }
    private var titleShown: Bool { offset < -(CheinSpace.rowHeight * 3 + CheinRadius.s) }

    var body: some View {
        ZStack(alignment: .top) {
            L05Ground().ignoresSafeArea()
            hero
                .frame(height: heroHeight)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .ignoresSafeArea(edges: .top)
                .allowsHitTesting(false)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Color.clear
                        .frame(height: 0)
                        .background(
                            GeometryReader { proxy in
                                Color.clear.preference(key: XmasScrollKey.self, value: proxy.frame(in: .named("xmas")).minY)
                            }
                        )
                    VStack(alignment: .leading, spacing: CheinRadius.xs) {
                        L05Text(copy: CheinCopy(zh: "选一座城", en: "Pick a city"), style: .title2, weight: .bold)
                        L05Text(
                            copy: CheinCopy(zh: "每座城有好几条路线、好几个起点。大多数树免费看，要买票的会标出来。", en: "Each city has several routes and starting points. Most trees are free to view. Paid ones are marked."),
                            style: .subhead,
                            color: CheinColor.textSecondary
                        )
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.bottom, CheinSpace.side)
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: CheinRadius.s), GridItem(.flexible())], spacing: CheinRadius.s) {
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
                    .padding(.top, CheinSpace.side)
                    .padding(.bottom, CheinSpace.sectionTop + CheinRadius.s)
                }
                .padding(.top, CheinSpace.hit)
            }
            .coordinateSpace(name: "xmas")
            .onPreferenceChange(XmasScrollKey.self) { offset = $0 }
            .onAppear { risen = true }
            nav
        }
    }

    private var hero: some View {
        ZStack {
            if state == "cover-failed" {
                CheinColor.accent.opacity(0.45)
            } else {
                L05Tone.color(2).opacity(0.55)
            }
            LinearGradient(colors: [.clear, CheinColor.ground], startPoint: .top, endPoint: .bottom)
            SnowField()
        }
    }

    private var nav: some View {
        ZStack {
            L05Text(copy: CheinCopy(zh: "圣诞寻树", en: "Christmas Tree Hunt"), style: .title3, weight: .semibold, align: .center)
                .padding(.horizontal, CheinSpace.hit + CheinRadius.s)
                .opacity(titleShown ? 1 : 0)
            HStack {
                L05Back(overImage: true) { l05.back() }
                Spacer(minLength: 0)
            }
        }
        .padding(.horizontal, CheinRadius.xs)
        .frame(minHeight: CheinSpace.hit)
    }

    private func cityCard(_ city: L05City, index: Int) -> some View {
        let knit = index % 5 == 4
        return L05HitButton {
            l05.chooseCity(city.id)
            l05.open(CheinLink.to("journey-xmas-city"))
        } label: {
            ZStack(alignment: .bottomLeading) {
                if knit {
                    KnitFill()
                } else {
                    L05Tone.color(index)
                }
                LinearGradient(colors: [.clear, CheinColor.ground.opacity(0.85)], startPoint: .center, endPoint: .bottom)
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
                    Text(CheinCopy(zh: "已点亮 2", en: "Lit up 2").text(lang))
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(CheinColor.primaryText)
                        .padding(.horizontal, CheinRadius.xs)
                        .padding(.vertical, CheinRadius.xs / 2)
                        .background(CheinColor.warning.opacity(0.9), in: Capsule())
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                        .padding(CheinRadius.s)
                }
            }
            .aspectRatio(1 / 0.92, contentMode: .fit)
            .clipShape(CheinRadius.continuous(CheinRadius.m))
        }
        .opacity(reduce || risen ? 1 : 0)
        .offset(y: reduce || risen ? 0 : CheinSpace.side)
        .animation(reduce ? nil : CheinMotion.push.delay(Double(index) * 0.05), value: risen)
        .accessibilityLabel(Text(lang == .en
            ? "\(city.name.en), \(city.trees.count) trees, \(city.routes.count) routes"
            : "\(city.name.zh)，\(city.trees.count) 棵树，\(city.routes.count) 条路线"))
    }
}

struct JourneyXmasCityPage: View {
    @Binding var state: String
    @Environment(\.l05) private var l05
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var routeIndex = 0
    @State private var book = false
    @State private var ask: L05Ask?
    @State private var bookToast: CheinCopy?
    @State private var dockIn = false
    @State private var glassIn = false
    @State private var flipOn = false

    private var city: L05City { L05Xmas.city(l05.cityID) ?? L05Xmas.cities[0] }
    private var picked: Bool { state == "picked" || state == "chosen" }
    private var route: L05Route { city.routes[min(routeIndex, max(city.routes.count - 1, 0))] }

    private var walkLine: String {
        let count = route.stops.count
        if lang == .en {
            return "Walk \(route.kilometers) km · about \(L05Format.hours(route.minutes, lang)) · \(count) \(count == 1 ? "tree" : "trees")"
        }
        return "走路 \(route.kilometers) 公里 · 约 \(L05Format.hours(route.minutes, lang)) · \(count) 棵树"
    }
    private var navCopy: CheinCopy {
        CheinCopy(zh: "\(city.name.zh) · 圣诞寻树", en: "\(city.name.en) · Christmas Tree Hunt")
    }

    var body: some View {
        Group {
            if state == "notfound" {
                L05Screen(title: CheinCopy(zh: "", en: ""), showsLargeTitle: false) {
                    L05Status(symbol: "mappin", title: CheinCopy(zh: "没有这座城", en: "No such city"), actionTitle: CheinCopy(zh: "返回", en: "Back")) { l05.back() }
                }
            } else {
                mapScreen
            }
        }
        .overlay {
            if book {
                L05SheetHost(full: true, token: "book", onDismiss: { book = false }) {
                    bookSheet
                }
            }
        }
        .l05PopAsk($ask)
        .onAppear { raiseDock() }
        .onChange(of: state) { _, value in
            if value == "chosen" { openFlip() }
        }
    }

    private var mapScreen: some View {
        GeometryReader { geo in
            ZStack(alignment: .top) {
                XmasMap(
                    routeCount: min(city.routes.count, 4),
                    selected: picked ? routeIndex : nil,
                    failed: state == "nomap",
                    pick: pick
                )
                .frame(width: geo.size.width, height: geo.size.height)
                .ignoresSafeArea()
                VStack(spacing: 0) {
                    nav
                    Spacer(minLength: 0)
                    sheet
                        .frame(maxHeight: geo.size.height * 0.62)
                        .padding(.horizontal, CheinRadius.xs)
                        .padding(.bottom, CheinRadius.xs)
                }
                if state == "chosen" { flip }
            }
        }
        .background(CheinColor.ground)
        .accessibilityElement(children: .contain)
    }

    private var nav: some View {
        ZStack {
            L05Text(copy: navCopy, style: .title3, weight: .semibold, align: .center)
                .padding(.horizontal, CheinSpace.hit + CheinRadius.s)
            HStack {
                L05Back(overImage: true) { l05.back() }
                Spacer(minLength: 0)
            }
        }
        .padding(.horizontal, CheinRadius.xs)
        .frame(minHeight: CheinSpace.hit)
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
        .background {
            ZStack {
                CheinRadius.continuous(CheinRadius.l)
                    .fill(.ultraThinMaterial)
                    .opacity(glassIn ? 1 : 0)
                CheinRadius.continuous(CheinRadius.l)
                    .fill(CheinColor.ground.opacity(glassIn ? 0.86 : 0))
            }
            .animation(reduce ? nil : CheinMotion.glass, value: glassIn)
        }
        .overlay {
            CheinRadius.continuous(CheinRadius.l)
                .stroke(CheinColor.textPrimary.opacity(0.14), lineWidth: 0.5)
        }
        .offset(y: dockIn ? 0 : CheinSpace.sectionTop)
        .opacity(dockIn ? 1 : 0)
        .animation(reduce ? nil : CheinMotion.sheet, value: dockIn)
    }

    @ViewBuilder
    private var overview: some View {
        if state == "resume" {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: CheinRadius.s) {
                    resumeText
                    resumeButtons
                }
                VStack(alignment: .leading, spacing: CheinRadius.s) {
                    resumeText
                    resumeButtons
                }
            }
        }
        L05Text(copy: city.blurb, style: .subhead, weight: .bold)
        L05Text(copy: city.best, style: .caption, color: CheinColor.textSecondary)
        ForEach(Array(city.routes.enumerated()), id: \.offset) { index, item in
            routeRow(item, index: index)
        }
        HStack(alignment: .center, spacing: CheinRadius.s) {
            L05HitButton { book = true } label: {
                VStack(spacing: 0) {
                    Text("2 / \(city.trees.count)")
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                    L05Text(copy: CheinCopy(zh: "图鉴", en: "Collection"), style: .caption, color: CheinColor.textSecondary)
                }
                .padding(.horizontal, CheinRadius.s)
                .frame(minWidth: CheinSpace.hit, minHeight: CheinSpace.hit)
                .background(CheinColor.secondaryFill, in: Capsule())
            }
            L05Text(copy: CheinCopy(zh: "点地图上的路线，或下面的一条", en: "Tap a route on the map, or one below"), style: .caption, color: CheinColor.textSecondary)
        }
    }

    private var resumeText: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            L05Text(copy: CheinCopy(zh: "上次走到", en: "Last reached"), style: .caption, color: CheinColor.textTertiary)
            L05Text(copy: resumeCopy, style: .subhead, weight: .semibold)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var resumeButtons: some View {
        HStack(spacing: CheinRadius.xs) {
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

    private var resumeCopy: CheinCopy {
        let first = city.routes[0]
        let tree = city.trees[first.stops[min(1, first.stops.count - 1)]]
        return CheinCopy(zh: "\(first.name.zh) · \(tree.name.zh)", en: "\(first.name.en) · \(tree.name.en)")
    }

    private func routeRow(_ item: L05Route, index: Int) -> some View {
        L05HitButton { pick(index) } label: {
            HStack(alignment: .top, spacing: CheinRadius.s) {
                Text(letter(index))
                    .font(.chein(.footnote, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinSpace.titleToContent + CheinRadius.xs, height: CheinSpace.titleToContent + CheinRadius.xs)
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
            .background(CheinColor.textPrimary.opacity(0.06), in: CheinRadius.continuous(CheinRadius.m))
            .overlay(alignment: .leading) {
                Rectangle()
                    .fill(L05Tone.color(index))
                    .frame(width: CheinRadius.xs / 2)
            }
            .clipShape(CheinRadius.continuous(CheinRadius.m))
        }
        .accessibilityLabel(Text(lang == .en ? "Route \(letter(index)): \(item.name.en)" : "路线 \(letter(index))：\(item.name.zh)"))
    }

    private var detail: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            HStack(alignment: .top, spacing: CheinRadius.s) {
                Text(letter(routeIndex))
                    .font(.chein(.footnote, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinSpace.hit, height: CheinSpace.hit)
                    .background(L05Tone.color(routeIndex), in: Circle())
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    L05Text(copy: route.name, style: .title3, weight: .bold)
                    Text(walkLine)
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
                en: "About \(L05Format.hours(route.story, .en)) of story, longer than the walk. You can sit and listen, pause with “Stop here for today,” and pick it up another day"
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
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(route.stops.enumerated()), id: \.offset) { index, treeIndex in
                    stopRow(index: index, tree: city.trees[treeIndex], last: index == route.stops.count - 1)
                }
            }
            .padding(.top, CheinRadius.xs)
            HStack(spacing: CheinSpace.cardGap) {
                CheinButton(CheinCopy(zh: "返回", en: "Back").text(lang), kind: .secondary) { state = "normal" }
                CheinButton(CheinCopy(zh: "选择这条路线", en: "Choose this route").text(lang)) { state = "chosen" }
            }
        }
    }

    private func stopRow(index: Int, tree: L05Tree, last: Bool) -> some View {
        HStack(alignment: .top, spacing: CheinRadius.s) {
            VStack(spacing: 0) {
                Text("\(index + 1)")
                    .font(.chein(.caption, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
                    .background(L05Tone.color(routeIndex), in: Circle())
                if !last {
                    Rectangle()
                        .fill(CheinColor.textPrimary.opacity(0.15))
                        .frame(width: 2)
                        .frame(maxHeight: .infinity)
                }
            }
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                L05Text(copy: tree.name, style: .subhead, weight: .semibold)
                Text(stopLine(tree))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.bottom, CheinRadius.s)
            Spacer(minLength: 0)
        }
    }

    private func fact(_ copy: CheinCopy, paid: Bool) -> some View {
        L05Text(copy: copy, style: .caption, color: paid ? CheinColor.warning : CheinColor.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CheinRadius.s)
            .padding(.vertical, CheinRadius.xs)
            .background(
                (paid ? CheinColor.warning : CheinColor.textPrimary).opacity(paid ? 0.12 : 0.05),
                in: CheinRadius.continuous(CheinRadius.xs)
            )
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
            ZStack {
                CheinColor.primaryText.opacity(flipOn ? 0.4 : 0).ignoresSafeArea()
                VStack(spacing: CheinRadius.s) {
                    L05Text(copy: route.name, style: .title2, weight: .bold, align: .center)
                    L05Text(
                        copy: CheinCopy(
                            zh: "\(city.name.zh) · \(route.stops.count) 棵树 · 一个狄更斯的圣诞故事",
                            en: "\(city.name.en) · \(route.stops.count) trees · A Dickens Christmas story"
                        ),
                        style: .subhead,
                        align: .center
                    )
                    Text(CheinCopy(zh: "出发", en: "Go").text(lang))
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.primaryText)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinSpace.hit)
                        .background(CheinColor.primaryFill, in: Capsule())
                        .padding(.top, CheinRadius.xs)
                }
                .padding(CheinSpace.side)
                .frame(width: CheinSpace.rowHeight * 4 + CheinSpace.cta, height: CheinSpace.rowHeight * 6 + CheinRadius.xs)
                .background {
                    ZStack {
                        KnitFill()
                        SnowField(count: 16)
                    }
                }
                .clipShape(CheinRadius.continuous(CheinRadius.card))
                .rotation3DEffect(.degrees(flipOn ? 0 : -95), axis: (x: 1, y: 0, z: 0), anchor: .bottom, perspective: 0.5)
                .animation(reduce ? nil : CheinMotion.push, value: flipOn)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .accessibilityLabel(Text(CheinCopy(zh: "出发", en: "Go").text(lang)))
    }

    private func raiseDock() {
        withAnimation(reduce ? nil : CheinMotion.glass) { glassIn = true }
        withAnimation(reduce ? nil : CheinMotion.sheet) { dockIn = true }
        if state == "chosen" { openFlip() }
    }

    private func openFlip() {
        var tx = Transaction()
        tx.disablesAnimations = true
        withTransaction(tx) { flipOn = false }
        withAnimation(reduce ? nil : CheinMotion.push) { flipOn = true }
    }

    private var bookSheet: some View {
        ScrollView {
            VStack(spacing: CheinSpace.cardGap) {
                L05Text(copy: CheinCopy(zh: "\(city.name.zh) · 圣诞树图鉴", en: "\(city.name.en) · Christmas tree Collection"), style: .title3, weight: .bold, align: .center)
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
                            bookToast = CheinCopy(
                                zh: "\(tree.name.zh) · \(lit ? "已点亮" : "还没去过")",
                                en: "\(tree.name.en) · \(lit ? "Lit up" : "Haven't been")"
                            )
                        } label: {
                            VStack(spacing: CheinRadius.xs) {
                                ZStack {
                                    if index % 4 == 3 {
                                        KnitFill()
                                    } else {
                                        L05Tone.color(index)
                                    }
                                }
                                .aspectRatio(1, contentMode: .fit)
                                .grayscale(lit ? 0 : 1)
                                .brightness(lit ? 0 : -0.35)
                                L05Text(copy: tree.name, style: .caption, weight: .semibold, align: .center)
                                L05Text(
                                    copy: lit ? CheinCopy(zh: "已点亮", en: "Lit up") : (tree.paid ? CheinCopy(zh: "需购票", en: "Ticket required") : CheinCopy(zh: "未点亮", en: "Not lit")),
                                    style: .caption,
                                    color: CheinColor.textTertiary,
                                    align: .center
                                )
                            }
                            .padding(.bottom, CheinRadius.xs)
                            .frame(maxWidth: .infinity, minHeight: CheinSpace.hit)
                            .background(CheinColor.textPrimary.opacity(0.06), in: CheinRadius.continuous(CheinRadius.s))
                            .clipShape(CheinRadius.continuous(CheinRadius.s))
                        }
                    }
                }
                CheinButton(CheinCopy(zh: "好", en: "OK").text(lang)) { book = false }
            }
            .padding(CheinSpace.side)
        }
        .background(CheinColor.ground)
        .l05Toast($bookToast)
    }

    private func pick(_ index: Int) {
        routeIndex = index
        state = "picked"
    }

    private func letter(_ index: Int) -> String {
        String(UnicodeScalar(65 + index)!)
    }
}

private struct XmasScrollKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

struct SnowField: View {
    var count: Int = 24
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        TimelineView(.animation(minimumInterval: reduce ? 10 : 1.0 / 30.0, paused: reduce)) { timeline in
            Canvas { context, size in
                let time = timeline.date.timeIntervalSinceReferenceDate
                let flake = CheinRadius.xs / 2
                for index in 0..<count {
                    let duration = 5.0 + Double(index % 6)
                    let progress = ((time + Double(index) * 0.6).truncatingRemainder(dividingBy: duration)) / duration
                    let x = size.width * CGFloat((index * 41) % 100) / 100
                    let y = reduce ? size.height * 0.35 : CGFloat(progress) * (size.height + flake * 4) - flake * 2
                    let rect = CGRect(x: x, y: y, width: flake, height: flake)
                    let alpha = 0.4 + Double(index % 4) / 6
                    context.fill(Path(ellipseIn: rect), with: .color(CheinColor.textPrimary.opacity(alpha)))
                }
            }
        }
        .allowsHitTesting(false)
    }
}

struct KnitFill: View {
    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(CheinColor.sealInk))
            let stripe = CheinRadius.s
            var start = -size.height
            while start < size.width + size.height {
                var path = Path()
                path.move(to: CGPoint(x: start, y: 0))
                path.addLine(to: CGPoint(x: start + stripe, y: 0))
                path.addLine(to: CGPoint(x: start + stripe + size.height, y: size.height))
                path.addLine(to: CGPoint(x: start + size.height, y: size.height))
                path.closeSubpath()
                context.fill(path, with: .color(CheinColor.ground.opacity(0.28)))
                start += stripe * 2
            }
        }
    }
}

private enum XmasGeo {
    static let width: CGFloat = 400
    static let height: CGFloat = 800
    static let columns = 4
    static let rows = 6
    static let paths: [[(Int, Int)]] = [
        [(4, 1), (4, 2), (3, 2), (3, 3), (2, 3)],
        [(2, 2), (2, 3), (3, 3), (4, 3), (4, 2)],
        [(5, 2), (4, 2), (4, 1), (3, 1), (3, 2), (2, 2)],
        [(3, 1), (3, 2), (4, 2)]
    ]

    static func vertex(column: Int, row: Int) -> CGPoint {
        let edge = column == 0 || column == columns || row == 0 || row == rows
        let jx = edge ? 0.0 : Double((column * 37 + row * 91) % 23 - 11) * 2.2
        let jy = edge ? 0.0 : Double((column * 53 + row * 29) % 19 - 9) * 2.4
        let x = Double(column) * Double(width) / Double(columns) + jx
        let y = Double(row) * Double(height) / Double(rows) + jy
        return CGPoint(x: x.rounded(), y: y.rounded())
    }

    static func route(_ index: Int) -> [CGPoint] {
        guard index < paths.count else { return [] }
        return paths[index].map { vertex(column: $0.1, row: $0.0) }
    }
}

private struct MapRibbon: Shape {
    var points: [CGPoint]

    func path(in rect: CGRect) -> Path {
        var path = Path()
        guard let first = points.first else { return path }
        path.move(to: first)
        for point in points.dropFirst() {
            path.addLine(to: point)
        }
        return path
    }
}

private struct RibbonHit: Shape {
    var points: [CGPoint]
    var width: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        guard points.count > 1 else { return path }
        let half = width / 2
        for index in points.indices.dropLast() {
            let start = points[index]
            let end = points[index + 1]
            let dx = end.x - start.x
            let dy = end.y - start.y
            let length = max(hypot(dx, dy), 1)
            let nx = -dy / length * half
            let ny = dx / length * half
            path.move(to: CGPoint(x: start.x + nx, y: start.y + ny))
            path.addLine(to: CGPoint(x: end.x + nx, y: end.y + ny))
            path.addLine(to: CGPoint(x: end.x - nx, y: end.y - ny))
            path.addLine(to: CGPoint(x: start.x - nx, y: start.y - ny))
            path.closeSubpath()
        }
        return path
    }
}

private struct XmasMap: View {
    let routeCount: Int
    let selected: Int?
    let failed: Bool
    var pick: (Int) -> Void
    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        GeometryReader { geo in
            let scale = max(geo.size.width / XmasGeo.width, geo.size.height / XmasGeo.height)
            let origin = CGPoint(
                x: (geo.size.width - XmasGeo.width * scale) / 2,
                y: (geo.size.height - XmasGeo.height * scale) / 2
            )
            ZStack(alignment: .topLeading) {
                Canvas { context, _ in
                    context.fill(Path(CGRect(origin: .zero, size: geo.size)), with: .color(CheinColor.surface))
                    for row in 0..<XmasGeo.rows {
                        for column in 0..<XmasGeo.columns {
                            var path = Path()
                            let corners = [
                                XmasGeo.vertex(column: column, row: row),
                                XmasGeo.vertex(column: column + 1, row: row),
                                XmasGeo.vertex(column: column + 1, row: row + 1),
                                XmasGeo.vertex(column: column, row: row + 1)
                            ].map { placed($0, scale: scale, origin: origin) }
                            path.addLines(corners)
                            path.closeSubpath()
                            context.fill(path, with: .color(CheinColor.ground.opacity(0.92)))
                            context.stroke(path, with: .color(CheinColor.surface), lineWidth: 5 * scale)
                        }
                    }
                    var river = Path()
                    river.move(to: placed(CGPoint(x: -10, y: 318), scale: scale, origin: origin))
                    river.addCurve(
                        to: placed(CGPoint(x: 210, y: 352), scale: scale, origin: origin),
                        control1: placed(CGPoint(x: 80, y: 300), scale: scale, origin: origin),
                        control2: placed(CGPoint(x: 140, y: 360), scale: scale, origin: origin)
                    )
                    river.addCurve(
                        to: placed(CGPoint(x: 410, y: 330), scale: scale, origin: origin),
                        control1: placed(CGPoint(x: 280, y: 344), scale: scale, origin: origin),
                        control2: placed(CGPoint(x: 330, y: 300), scale: scale, origin: origin)
                    )
                    context.stroke(river, with: .color(CheinColor.accent.opacity(0.55)), style: StrokeStyle(lineWidth: 24 * scale, lineCap: .round))
                }
                .allowsHitTesting(false)
                if failed {
                    L05Text(
                        copy: CheinCopy(zh: "地图加载失败，仍可直接选路线出发", en: "Couldn't load the map. You can still pick a route and start."),
                        style: .subhead,
                        color: CheinColor.textSecondary,
                        align: .center
                    )
                    .padding(CheinSpace.side)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ForEach(0..<routeCount, id: \.self) { index in
                        let points = XmasGeo.route(index).map { placed($0, scale: scale, origin: origin) }
                        let dim = selected != nil && selected != index
                        Button {
                            taps += 1
                            pick(index)
                        } label: {
                            ZStack {
                                RibbonHit(points: points, width: CheinSpace.hit)
                                    .fill(CheinColor.textPrimary.opacity(0.001))
                                MapRibbon(points: points)
                                    .stroke(L05Tone.color(index), style: StrokeStyle(lineWidth: max(CheinRadius.xs, 7 * scale), lineCap: .round, lineJoin: .round))
                            }
                            .frame(width: geo.size.width, height: geo.size.height)
                            .contentShape(RibbonHit(points: points, width: CheinSpace.hit))
                            .opacity(dim ? 0.25 : 1)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text(lang == .en ? "Route \(letter(index))" : "路线 \(letter(index))"))
                    }
                    ForEach(0..<routeCount, id: \.self) { index in
                        let start = XmasGeo.route(index).first ?? .zero
                        let point = placed(start, scale: scale, origin: origin)
                        let dim = selected != nil && selected != index
                        Button {
                            taps += 1
                            pick(index)
                        } label: {
                            Text(letter(index))
                                .font(.chein(.footnote, weight: .bold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .frame(width: CheinSpace.hit, height: CheinSpace.hit)
                                .background(L05Tone.color(index), in: Circle())
                                .opacity(dim ? 0.25 : 1)
                        }
                        .buttonStyle(.plain)
                        .offset(x: point.x - CheinSpace.hit / 2, y: point.y - CheinSpace.hit / 2)
                        .accessibilityLabel(Text(lang == .en ? "Route \(letter(index))" : "路线 \(letter(index))"))
                    }
                    CheinColor.accent.opacity(0.35)
                        .blendMode(.multiply)
                        .allowsHitTesting(false)
                }
            }
            .cheinHaptic(.selection, trigger: taps)
            .accessibilityLabel(Text(lang == .en ? "City map" : "城市地图"))
        }
    }

    private func placed(_ point: CGPoint, scale: CGFloat, origin: CGPoint) -> CGPoint {
        CGPoint(x: origin.x + point.x * scale, y: origin.y + point.y * scale)
    }

    private func letter(_ index: Int) -> String {
        String(UnicodeScalar(65 + index)!)
    }
}
