import CheinDesign
import SwiftUI

enum L19XmasBest {
    static func english(_ source: CheinCopy) -> String {
        table[source.zh] ?? source.en
    }

    private static let table: [String: String] = [
        "15:30 出发，17:00 灯塔边点灯": "Leave at 15:30; the lighthouse lights up at 17:00",
        "16:00 出发，蓝调时刻亮灯": "Leave at 16:00; lights come on at blue hour",
        "16:30 出发，17:30 老建筑亮灯": "Leave at 16:30; the old buildings light up at 17:30",
        "16:30 出发，17:40 天黑亮灯后": "Leave at 16:30; after dark, from 17:40",
        "16:30 出发，海河边看亮灯": "Leave at 16:30; watch the lights come on by the Hai River",
        "17:00 出发，18:00 亮灯后看光影秀": "Leave at 17:00; light show after 18:00",
        "17:00 出发，18:30 亮灯": "Leave at 17:00; lights on at 18:30",
        "17:00 出发，18:30 灯光节开场": "Leave at 17:00; the light festival opens at 18:30",
        "17:00 出发，前地亮灯后转路氹": "Leave at 17:00; after the square lights up, head on to Cotai",
        "17:00 出发，天黑亮灯后逛": "Leave at 17:00; wander once it is dark and lit",
    ]
}

struct L19XmasHUD: View {
    let title: String
    let back: () -> Void

    var body: some View {
        HStack(spacing: CheinSpace.side) {
            CheinBackButton(action: back)
                .background(.ultraThinMaterial, in: Circle())
            Text(title)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinSpace.side / 2)
    }
}

struct L19Knit: View {
    var title: String = ""
    var subtitle: String?
    var showsLabel: Bool = true

    var body: some View {
        ZStack {
            Canvas { context, size in
                let stripe = CheinSpace.side
                let gap = CheinSpace.side / 8
                var x: CGFloat = 0
                var red = true
                while x < size.width {
                    let width = red ? stripe : gap
                    let rect = CGRect(x: x, y: 0, width: width, height: size.height)
                    context.fill(Path(rect), with: .color(red ? CheinColor.sealInk : CheinColor.primaryFill))
                    x += width
                    red.toggle()
                }
                var y = CheinSpace.side
                while y < size.height {
                    let rect = CGRect(x: 0, y: y, width: size.width, height: CheinSpace.side / 4)
                    context.fill(Path(rect), with: .color(CheinColor.primaryFill.opacity(0.85)))
                    y += CheinSpace.rowHeight / 2
                }
            }
            if showsLabel, !title.isEmpty {
                VStack(spacing: CheinSpace.side / 4) {
                    L19Text(text: title, style: .title2, weight: .bold, color: CheinColor.sealInk, align: .center)
                    if let subtitle, !subtitle.isEmpty {
                        L19Text(text: subtitle, style: .footnote, color: CheinColor.primaryText, align: .center)
                    }
                }
                .padding(CheinSpace.side)
                .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.s))
                .padding(CheinSpace.side)
            }
        }
        .clipShape(CheinRadius.continuous(CheinRadius.card))
    }
}

struct L19XmasIntro: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang
    @State private var clearing = false

    var body: some View {
        ZStack {
            film.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 0) {
                L19XmasHUD(title: huntTitle, back: { model.back(quietly: true) })
                ScrollView {
                    VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                        L19Text(text: L19Copy.pickCity.text(lang), style: .title3, weight: .bold)
                        L19Text(text: L19Proto.text(L19Copy.pickCityDetail, lang), style: .footnote, color: CheinColor.textSecondary)
                        bodyContent
                        if model.state == "normal" {
                            friends
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.bottom, CheinSpace.sectionTop)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .overlay {
            if clearing {
                L19Confirm(
                    title: L19Copy.startOverTitle,
                    message: L19Proto.asCopy(L19Copy.startOverMessage),
                    confirm: L19Copy.startOver,
                    cancel: L19Copy.cancel,
                    onCancel: { clearing = false },
                    onConfirm: {
                        model.xmasResume = false
                        model.xmasStep = 0
                        clearing = false
                        model.report(CheinCopy(zh: "已清除上次进度", en: "Last progress cleared"), haptic: .success)
                    }
                )
            }
        }
    }

    private var huntTitle: String {
        CheinCopy(zh: "圣诞寻树", en: "Christmas Tree Hunt").text(lang)
    }

    /// City cards and 继续 push xmas-hunt. The prototype does not toast.
    private func openHunt(_ id: String, state: String) {
        model.xmasCityID = id
        if state == "normal" { model.xmasRoute = 0 }
        model.go(CheinLink.to("xmas-hunt"), state: state)
    }

    private var film: some View {
        ZStack {
            CheinColor.ground
            LinearGradient(
                colors: [
                    CheinColor.accent.opacity(0.45),
                    CheinColor.ground.opacity(0.86),
                    CheinColor.settingsGround,
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
    }

    @ViewBuilder
    private var bodyContent: some View {
        switch model.state {
        case "loading":
            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: CheinSpace.cardGap),
                    GridItem(.flexible(), spacing: CheinSpace.cardGap),
                ],
                spacing: CheinSpace.cardGap
            ) {
                ForEach(0..<6, id: \.self) { _ in
                    CheinRadius.continuous(CheinRadius.m)
                        .fill(CheinColor.surface)
                        .frame(height: CheinSpace.rowHeight * 2 + CheinSpace.titleToContent)
                }
            }
        case "empty":
            L19Empty(
                title: L19Proto.text(L19Copy.treesOnTheWay, lang),
                detail: L19Proto.text(L19Copy.treesOnTheWayDetail, lang),
                actionTitle: L19Copy.back.text(lang),
                action: { model.back(quietly: true) }
            )
        default:
            if model.xmasResume {
                resumeCard
            }
            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: CheinSpace.cardGap),
                    GridItem(.flexible(), spacing: CheinSpace.cardGap),
                ],
                spacing: CheinSpace.cardGap
            ) {
                ForEach(Array(L19Content.cities.enumerated()), id: \.element.id) { index, city in
                    cityCard(city, index: index)
                }
            }
            L19Text(text: L19Proto.text(L19Copy.credit, lang), style: .caption, color: CheinColor.textSecondary)
                .padding(.top, CheinSpace.side)
        }
    }

    private var resumeCard: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L19Text(text: L19Proto.text(L19Copy.lastReached, lang), style: .caption, weight: .semibold, color: CheinColor.warning)
            L19Text(text: L19Proto.text(L19Copy.lastStop, lang), style: .body, weight: .bold)
            HStack(spacing: CheinSpace.side) {
                CheinButton(L19Copy.startOver.text(lang), kind: .secondary) {
                    clearing = true
                }
                CheinButton(L19Copy.continueWalk.text(lang), haptic: .success) {
                    openHunt("sh", state: "hunting")
                }
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.warning.opacity(0.12), in: CheinRadius.continuous(CheinRadius.card))
    }

    private func cityCard(_ city: L19XmasCity, index: Int) -> some View {
        Button {
            openHunt(city.id, state: "normal")
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Spacer(minLength: 0)
                    if let lit = model.xmasLit[city.id], lit > 0 {
                        Text(CheinCopy(zh: "\(L19Copy.lit.zh) \(lit)", en: "Lit up \(lit)").text(lang))
                            .font(.chein(.caption, weight: .bold))
                            .foregroundStyle(CheinColor.primaryText)
                            .padding(.horizontal, CheinSpace.side / 2)
                            .padding(.vertical, CheinSpace.side / 4)
                            .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.xs))
                    }
                }
                Spacer(minLength: CheinSpace.side)
                L19Text(text: city.name.text(lang), style: .title3, weight: .bold)
                L19Text(
                    text: CheinCopy(
                        zh: "\(city.trees) 棵树 · \(city.routes.count) 条路线",
                        en: "\(city.trees) trees· \(city.routes.count) routes"
                    ).text(lang),
                    style: .caption,
                    color: CheinColor.textPrimary.opacity(0.82)
                )
            }
            .padding(CheinSpace.side)
            .frame(
                maxWidth: .infinity,
                minHeight: CheinSpace.rowHeight * 2 + CheinSpace.titleToContent,
                alignment: .bottomLeading
            )
            .background {
                ZStack {
                    LinearGradient(
                        colors: [cityWash(index).opacity(0.7), CheinColor.ground],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    LinearGradient(
                        colors: [Color.clear, CheinColor.ground.opacity(0.85)],
                        startPoint: .center,
                        endPoint: .bottom
                    )
                }
            }
            .clipShape(CheinRadius.continuous(CheinRadius.m))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(city.name.text(lang)))
    }

    private var friends: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L19Text(text: L19Copy.withFriends.text(lang), style: .title3, weight: .bold)
                .padding(.top, CheinSpace.titleToContent)
            VStack(spacing: 0) {
                CheinRow(L19Proto.text(L19Copy.invite, lang), subtitle: L19Copy.inviteDetail.text(lang)) {
                    model.go(CheinLink.to("journey-landing"))
                }
                Rectangle().fill(CheinColor.textTertiary).frame(height: 1).padding(.horizontal, CheinSpace.side)
                CheinRow(L19Proto.text(L19Copy.inviteEarnings, lang), subtitle: L19Proto.text(L19Copy.inviteEarningsDetail, lang)) {
                    model.go(CheinLink.to("journey-promo"))
                }
            }
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        }
    }

    private func cityWash(_ index: Int) -> Color {
        let colors = [CheinColor.sealInk, CheinColor.accent, CheinColor.warning, CheinColor.success, CheinColor.textSecondary]
        return colors[index % colors.count]
    }
}

struct L19XmasHunt: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang
    @State private var leaving = false

    var body: some View {
        Group {
            if model.state == "not-found" || model.city == nil {
                missing
            } else {
                cityBody
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(CheinColor.ground)
        .task(id: model.state) { await model.flipIfNeeded() }
        .overlay {
            if leaving {
                L19Confirm(
                    title: L19Copy.enoughTitle,
                    message: L19Proto.asCopy(L19Copy.enoughMessage),
                    confirm: L19Copy.saveAndLeave,
                    cancel: L19Copy.cancel,
                    onCancel: { leaving = false },
                    onConfirm: {
                        leaving = false
                        model.back(quietly: true)
                    }
                )
            }
        }
    }

    private var missing: some View {
        VStack(spacing: 0) {
            L19XmasHUD(title: huntWord, back: { model.back(quietly: true) })
            L19Empty(title: L19Proto.text(L19Copy.noCity, lang), detail: "", actionTitle: L19Copy.back.text(lang), action: { model.back(quietly: true) })
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(film)
    }

    private var cityBody: some View {
        GeometryReader { geo in
            ZStack(alignment: .top) {
                mapLayer
                VStack(spacing: 0) {
                    LinearGradient(
                        colors: [CheinColor.ground.opacity(0.9), Color.clear],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: CheinSpace.rowHeight * 2)
                    .allowsHitTesting(false)
                    Spacer(minLength: 0)
                }
                .allowsHitTesting(false)
                VStack(spacing: 0) {
                    L19XmasHUD(title: cityTitle, back: { model.back(quietly: true) })
                    Color.clear.allowsHitTesting(false)
                    ScrollView {
                        sheet
                    }
                    .padding(CheinSpace.side)
                    .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.l))
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.bottom, CheinSpace.side)
                    .frame(maxHeight: geo.size.height * 0.62, alignment: .bottom)
                }
                if model.state == "book" { book }
                if model.state == "flip" { flip }
            }
        }
    }

    private var huntWord: String {
        CheinCopy(zh: "圣诞寻树", en: "Christmas Tree Hunt").text(lang)
    }

    private var cityTitle: String {
        let name = model.city?.name
        return CheinCopy(
            zh: "\(name?.zh ?? "") · 圣诞寻树",
            en: joined(name?.en ?? "", "Christmas Tree Hunt")
        ).text(lang)
    }

    private var film: some View {
        LinearGradient(
            colors: [CheinColor.accent.opacity(0.35), CheinColor.ground],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    /// Highlight the chosen route except on the open map and the failed map.
    private var selectedRoute: Int? {
        switch model.state {
        case "normal", "map-failed": return nil
        default: return model.xmasRoute
        }
    }

    @ViewBuilder
    private var mapLayer: some View {
        if model.state == "map-failed" {
            L19Text(text: L19Proto.text(L19Copy.mapFailed, lang), style: .footnote, color: CheinColor.textSecondary, align: .center)
                .padding(CheinSpace.side)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                .padding(.bottom, CheinSpace.rowHeight * 3)
                .background(mapFill)
        } else if let city = model.city {
            L19XmasMap(
                city: city,
                selected: selectedRoute,
                lang: lang,
                routeTint: routeTint,
                onRoute: { openRoute($0) },
                onTree: { model.toastTree($0, $1) }
            )
            .background(mapFill)
        }
    }

    private var mapFill: some View {
        ZStack {
            CheinColor.ground
            LinearGradient(
                colors: [CheinColor.accent.opacity(0.28), CheinColor.ground],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .ignoresSafeArea()
    }

    @ViewBuilder
    private var sheet: some View {
        if model.state == "detail", let route = model.xmasRouteValue {
            detail(route)
        } else if model.state == "hunting" || model.state == "xmas-finale", let route = model.xmasRouteValue {
            hunt(route)
        } else if let city = model.city {
            list(city)
        }
    }

    private func list(_ city: L19XmasCity) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            HStack(alignment: .center, spacing: CheinSpace.side) {
                VStack(alignment: .leading, spacing: CheinSpace.side / 4) {
                    L19Text(text: L19Proto.text(L19Copy.lastReached, lang), style: .caption, weight: .semibold, color: CheinColor.warning)
                    L19Text(
                        text: resumeStop(city),
                        style: .footnote,
                        weight: .bold
                    )
                }
                CheinButton(L19Copy.continueWalk.text(lang), haptic: .success) {
                    model.show("hunting")
                }
                .frame(maxWidth: CheinSpace.rowHeight * 2)
            }
            .padding(CheinSpace.side)
            .background(CheinColor.warning.opacity(0.12), in: CheinRadius.continuous(CheinRadius.m))
            L19Text(text: city.blurb.text(lang), style: .footnote, weight: .semibold)
            L19Text(text: bestLine(city), style: .caption, color: CheinColor.textSecondary)
            ForEach(Array(city.routes.enumerated()), id: \.offset) { index, route in
                Button { openRoute(index) } label: {
                    HStack(alignment: .top, spacing: 0) {
                        routeTint(index).frame(width: CheinSpace.side / 4)
                        HStack(alignment: .top, spacing: CheinSpace.side) {
                            Text(L19Format.letter(index))
                                .font(.chein(.body, weight: .bold))
                                .foregroundStyle(CheinColor.primaryText)
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                .background(routeTint(index), in: Circle())
                            VStack(alignment: .leading, spacing: CheinSpace.side / 4) {
                                L19Text(text: route.name.text(lang), style: .body, weight: .semibold)
                                L19Text(
                                    text: routeLine(route, includePaid: true),
                                    style: .caption,
                                    color: CheinColor.textSecondary
                                )
                                L19Text(text: fitLine(index), style: .caption, color: CheinColor.success)
                            }
                        }
                        .padding(CheinSpace.side)
                    }
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                }
                .buttonStyle(.plain)
            }
            HStack(alignment: .center, spacing: CheinSpace.side) {
                CheinButton(collectionCount(got: model.xmasGot, trees: city.trees), kind: .secondary) {
                    model.show("book")
                }
                L19Text(text: L19Proto.text(L19Copy.tapRoute, lang), style: .caption, color: CheinColor.textSecondary)
            }
        }
    }

    private func detail(_ route: L19XmasRoute) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            HStack(alignment: .top, spacing: CheinSpace.side) {
                Text(L19Format.letter(model.xmasRoute))
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.primaryText)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .background(routeTint(model.xmasRoute), in: Circle())
                VStack(alignment: .leading, spacing: CheinSpace.side / 4) {
                    L19Text(text: route.name.text(lang), style: .body, weight: .bold)
                    L19Text(text: routeLine(route, includePaid: false), style: .caption, color: CheinColor.textSecondary)
                }
            }
            L19Text(
                text: CheinCopy(
                    zh: "从 \(route.start.zh) 出发 · \(route.how.zh)",
                    en: "从 \(route.start.en) Start· \(route.how.en)"
                ).text(lang),
                style: .footnote
            )
            L19Text(text: L19Proto.text(L19Copy.storyLonger, lang), style: .footnote, color: CheinColor.textSecondary)
            if let city = model.city {
                L19Text(
                    text: CheinCopy(
                        zh: "建议：\(city.best.zh)",
                        en: "Suggestion: \(L19XmasBest.english(city.best))"
                    ).text(lang),
                    style: .footnote,
                    color: CheinColor.textSecondary
                )
            }
            feeLine(route)
            ForEach(Array(route.stops.enumerated()), id: \.offset) { index, stop in
                HStack(alignment: .top, spacing: CheinSpace.side) {
                    Text("\(index + 1)")
                        .font(.chein(.caption, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(
                            width: CheinSpace.side + CheinSpace.side / 2,
                            height: CheinSpace.side + CheinSpace.side / 2
                        )
                        .overlay(Circle().stroke(routeTint(model.xmasRoute), lineWidth: CheinSpace.side / 8))
                    VStack(alignment: .leading, spacing: CheinSpace.side / 4) {
                        L19Text(text: stop.name.text(lang), style: .footnote, weight: .semibold)
                        L19Text(text: addressLine(stop), style: .caption, color: CheinColor.textSecondary)
                    }
                }
            }
            HStack(spacing: CheinSpace.side) {
                CheinButton(L19Copy.back.text(lang), kind: .secondary) {
                    model.show("normal")
                }
                CheinButton(L19Copy.chooseRoute.text(lang), haptic: .success) {
                    model.xmasStep = 0
                    model.show("flip")
                }
            }
        }
    }

    @ViewBuilder
    private func feeLine(_ route: L19XmasRoute) -> some View {
        let paid = route.stops.filter { !$0.free }
        if !paid.isEmpty {
            L19Text(
                text: CheinCopy(
                    zh: "收费：\(paid.map(\.fee.zh).joined(separator: "；"))",
                    en: "Fee: \(paid.map(\.fee.en).joined(separator: " ； "))"
                ).text(lang),
                style: .footnote,
                color: CheinColor.sealInk
            )
        }
    }

    private func hunt(_ route: L19XmasRoute) -> some View {
        let index = min(model.xmasStep, max(route.stops.count - 1, 0))
        let stop = route.stops.indices.contains(index) ? route.stops[index] : nil
        return VStack(alignment: .leading, spacing: CheinSpace.side) {
            if model.state == "xmas-finale" {
                L19Text(text: L19Proto.text(L19Copy.theEnd, lang), style: .caption, weight: .semibold, color: CheinColor.warning, align: .center)
                L19Text(
                    text: CheinCopy(
                        zh: "这一晚，你们走过 \(route.stops.count) 棵树，拍下 \(route.stops.count) 张",
                        en: "On this night, you walked through \(route.stops.count) trees, photograph \(route.stops.count) 张"
                    ).text(lang),
                    style: .title3,
                    weight: .bold,
                    align: .center
                )
                CheinButton(L19Proto.text(L19Copy.makeCard, lang), haptic: .success) {
                    model.sheet = .card
                    model.pulse()
                }
                HStack(spacing: CheinSpace.side) {
                    CheinButton(finaleBook, kind: .secondary) {
                        model.show("book")
                    }
                    CheinButton(L19Proto.text(L19Copy.anotherRoute, lang), kind: .secondary) { walkAnother() }
                }
                Button {
                    model.report(CheinCopy(zh: "已参加圣诞抽奖 · 12月25日开奖", en: "Entered the Christmas draw · Winners announced Dec 25"), haptic: .success)
                } label: {
                    Text(L19Proto.text(L19Copy.raffle, lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.warning)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                }
                .buttonStyle(.plain)
            } else if let stop {
                HStack(alignment: .center, spacing: CheinSpace.side) {
                    L19Text(
                        text: CheinCopy(
                            zh: "第 \(model.xmasStep + 1) 棵 / 共 \(route.stops.count) 棵",
                            en: "第 \(model.xmasStep + 1) trees / total \(route.stops.count) 棵"
                        ).text(lang),
                        style: .caption,
                        color: CheinColor.textSecondary
                    )
                    Button {
                        leaving = true
                    } label: {
                        Text(L19Copy.enoughToday.text(lang))
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, CheinSpace.side)
                            .frame(minHeight: CheinHit.minimum)
                            .background(CheinColor.secondaryFill, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
                L19Text(text: stop.name.text(lang), style: .body, weight: .bold)
                L19Text(text: stop.say.text(lang), style: .footnote, color: CheinColor.textSecondary)
                L19Text(text: badgeLine(stop), style: .footnote, color: CheinColor.warning)
                HStack(spacing: CheinSpace.side) {
                    CheinButton(L19Copy.howToWalk.text(lang), kind: .secondary) {
                        model.report(CheinCopy(zh: "已在地图打开步行导航", en: "Walking directions opened in Maps"))
                    }
                    CheinButton(L19Proto.text(L19Copy.arrived, lang), enabled: !model.busy, haptic: .success) { arrive() }
                }
            }
        }
    }

    private var finaleBook: String {
        let name = model.city?.name
        return CheinCopy(
            zh: "\(name?.zh ?? "")\(L19Copy.collection.zh)",
            en: "\(name?.en ?? "") \(L19Copy.collection.en)"
        ).text(lang)
    }

    private var book: some View {
        let city = model.city
        let stops = Array((city?.routes.flatMap(\.stops) ?? []).prefix(9))
        return ZStack {
            CheinColor.settingsGround.opacity(0.6).ignoresSafeArea()
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                HStack(alignment: .top, spacing: CheinSpace.side) {
                    L19Text(
                        text: CheinCopy(
                            zh: "\(city?.name.zh ?? "") · 圣诞树图鉴",
                            en: joined(city?.name.en ?? "", "Christmas tree codex")
                        ).text(lang),
                        style: .body,
                        weight: .bold
                    )
                    CheinGlassClose { closeBook() }
                }
                L19Text(
                    text: CheinCopy(
                        zh: "\(model.xmasGot) / \(city?.trees ?? 0) 棵已点亮",
                        en: "\(model.xmasGot) / \(city?.trees ?? 0) trees lit"
                    ).text(lang),
                    style: .caption,
                    color: CheinColor.textSecondary
                )
                LazyVGrid(
                    columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())],
                    spacing: CheinSpace.side
                ) {
                    ForEach(Array(stops.enumerated()), id: \.offset) { index, stop in
                        Button {
                            model.report(CheinCopy(zh: "\(stop.name.zh)　\(stop.say.zh)", en: "\(stop.name.en) — \(stop.say.en)"))
                        } label: {
                            VStack(alignment: .leading, spacing: CheinSpace.side / 4) {
                                L19Knit(showsLabel: false)
                                    .frame(height: CheinSpace.rowHeight + CheinSpace.side)
                                    .saturation(index < model.xmasGot ? 1 : 0)
                                    .brightness(index < model.xmasGot ? 0 : -0.3)
                                L19Text(text: shortName(stop.name.text(lang)), style: .caption)
                                L19Text(
                                    text: index < model.xmasGot ? L19Proto.text(L19Copy.lit, lang) : (stop.free ? L19Proto.text(L19Copy.notLit, lang) : L19Proto.text(L19Copy.needTicket, lang)),
                                    style: .caption,
                                    color: index < model.xmasGot ? CheinColor.success : (stop.free ? CheinColor.textSecondary : CheinColor.sealInk)
                                )
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                CheinButton(L19Copy.ok.text(lang)) { closeBook() }
            }
            .padding(CheinSpace.side)
            .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.l))
            .padding(CheinSpace.side)
        }
    }

    private var flip: some View {
        let route = model.xmasRouteValue
        return ZStack {
            CheinColor.settingsGround.ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture { beginWalk() }
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L19Knit(
                    title: L19Proto.text(L19Copy.christmasCarol, lang),
                    subtitle: "\(model.city?.name.text(lang) ?? "") · \(route?.name.text(lang) ?? "")"
                )
                .frame(minHeight: CheinSpace.rowHeight * 4)
                .contentShape(Rectangle())
                .onTapGesture { beginWalk() }
                CheinButton(L19Copy.go.text(lang), haptic: .success) { beginWalk() }
            }
            .padding(CheinSpace.side)
        }
    }

    private func closeBook() {
        model.show("normal")
    }

    /// A route tap opens detail. The prototype does not toast.
    private func openRoute(_ index: Int) {
        model.xmasRoute = index
        model.show("detail")
    }

    /// 出发 starts the walk. The prototype does not toast.
    private func beginWalk() {
        model.xmasStep = 0
        model.show("hunting")
    }

    /// 再走一条 advances the route and returns to the list. The prototype does not toast.
    private func walkAnother() {
        let count = model.city?.routes.count ?? 1
        model.xmasRoute = (model.xmasRoute + 1) % max(count, 1)
        model.xmasStep = 0
        model.show("normal")
    }

    /// 我已到达 waits, then toasts 拍好了 · 收进图鉴 and advances.
    private func arrive() {
        guard !model.busy else { return }
        model.busy = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 800_000_000)
            model.busy = false
            guard model.pageID == "xmas-hunt", model.state == "hunting" else { return }
            model.xmasGot += 1
            model.xmasLit[model.xmasCityID, default: 0] += 1
            model.xmasStep += 1
            let count = model.xmasRouteValue?.stops.count ?? 0
            model.show(model.xmasStep >= count ? "xmas-finale" : "hunting")
            model.report(CheinCopy(zh: "拍好了 · 收进图鉴", en: "Got it · Added to collection"), haptic: .success)
        }
    }

    private func fitLine(_ index: Int) -> String {
        let copy: CheinCopy
        switch index % 4 {
        case 0:
            copy = CheinCopy(zh: "路最短 · 适合带老人小孩", en: "Shortest route · Good for seniors and kids")
        case 1:
            copy = CheinCopy(zh: "室内多 · 好歇脚", en: "Mostly indoor · Good for resting")
        case 2:
            copy = CheinCopy(zh: "边逛边走", en: "Stroll and wander")
        default:
            copy = CheinCopy(zh: "夜景最好", en: "Best at night")
        }
        return copy.text(lang)
    }

    private func bestLine(_ city: L19XmasCity) -> String {
        lang == .en ? L19XmasBest.english(city.best) : city.best.zh
    }

    /// Prototype English drops the space before each middot.
    private func joined(_ head: String, _ tail: String) -> String {
        let tight = head.replacingOccurrences(of: " · ", with: "· ")
        return "\(tight)· \(tail)"
    }

    private func resumeStop(_ city: L19XmasCity) -> String {
        let name = city.routes.first?.name
        return CheinCopy(
            zh: "\(name?.zh ?? "") · 第二节",
            en: joined(name?.en ?? "", "Section 2")
        ).text(lang)
    }

    /// List rows include the paid suffix. The detail distance line does not; fees sit on their own line.
    private func routeLine(_ route: L19XmasRoute, includePaid: Bool) -> String {
        let feePlaces = CheinCopy(zh: "处收费", en: " places charge a fee")
        if lang == .zh {
            var line = "走路 \(route.kilometers) 公里 · 约 \(route.minutes) 分钟 · \(route.stops.count) 棵树"
            if includePaid, route.paid > 0 {
                line += " · 含 \(route.paid) \(feePlaces.zh)"
            }
            return line
        }
        var line = "Walk \(route.kilometers) km· about \(route.minutes) min· \(route.stops.count) trees"
        if includePaid, route.paid == 1 {
            line += "· 1 paid stop"
        } else if includePaid, route.paid > 1 {
            line += "· \(route.paid) paid stops"
        }
        return line
    }

    private func collectionCount(got: Int, trees: Int) -> String {
        CheinCopy(
            zh: "\(got) / \(trees) \(L19Copy.collection.zh)",
            en: "\(got) / \(trees) \(L19Copy.collection.en)"
        ).text(lang)
    }

    private func addressLine(_ stop: L19XmasStop) -> String {
        CheinCopy(
            zh: stop.address.zh + (stop.free ? "" : " · \(L19Copy.needTicket.zh)"),
            en: stop.address.en + (stop.free ? "" : " · \(L19Proto.asCopy(L19Copy.needTicket).en)")
        ).text(lang)
    }

    private func badgeLine(_ stop: L19XmasStop) -> String {
        CheinCopy(
            zh: "拍下这里，得徽章「\(shortName(stop.name.zh))」",
            en: "Photograph this spot to earn the badge \"\(shortName(stop.name.en))\""
        ).text(lang)
    }

    private func shortName(_ name: String) -> String {
        if let range = name.range(of: " · ") {
            return String(name[..<range.lowerBound])
        }
        return name
    }

    private func routeTint(_ index: Int) -> Color {
        switch index % 5 {
        case 0: return CheinColor.sealInk
        case 1: return CheinColor.success
        case 2: return CheinColor.warning
        case 3: return CheinColor.accent
        default: return CheinColor.textSecondary
        }
    }
}

private struct L19XmasMap: View {
    let city: L19XmasCity
    let selected: Int?
    let lang: CheinLang
    let routeTint: (Int) -> Color
    let onRoute: (Int) -> Void
    let onTree: (Int, Int) -> Void

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            ZStack {
                Canvas { context, canvasSize in
                    drawGrid(context, canvasSize)
                    drawRiver(context, canvasSize)
                    for index in city.routes.indices {
                        drawRoute(context, canvasSize, index)
                    }
                }
                ForEach(Array(city.routes.enumerated()), id: \.offset) { index, route in
                    let start = stopPoint(route: index, stop: 0, count: max(route.stops.count, 1), size: size)
                    Button { onRoute(index) } label: {
                        Text(L19Format.letter(index))
                            .font(.chein(.caption, weight: .bold))
                            .foregroundStyle(CheinColor.primaryText)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            .background(routeTint(index).opacity(opacity(index)), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .position(x: start.x - CheinSpace.side, y: max(CheinSpace.rowHeight, start.y - CheinSpace.side))
                    .accessibilityLabel(Text(route.name.text(lang)))
                    ForEach(Array(route.stops.enumerated()), id: \.offset) { stopIndex, stop in
                        let point = stopPoint(route: index, stop: stopIndex, count: route.stops.count, size: size)
                        Button { onTree(index, stopIndex) } label: {
                            ZStack {
                                Circle()
                                    .fill(selected == index ? routeTint(index) : CheinColor.primaryFill)
                                    .frame(
                                        width: selected == index ? CheinSpace.side + CheinSpace.side / 2 : CheinSpace.side / 2,
                                        height: selected == index ? CheinSpace.side + CheinSpace.side / 2 : CheinSpace.side / 2
                                    )
                                    .opacity(opacity(index))
                                if selected == index {
                                    Text("\(stopIndex + 1)")
                                        .font(.chein(.caption, weight: .bold))
                                        .foregroundStyle(CheinColor.primaryText)
                                }
                            }
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        }
                        .buttonStyle(.plain)
                        .position(point)
                        .accessibilityLabel(Text(stop.name.text(lang)))
                    }
                }
            }
        }
    }

    private func opacity(_ index: Int) -> Double {
        if selected == nil || selected == index { return 1 }
        return 0.35
    }

    private func drawGrid(_ context: GraphicsContext, _ size: CGSize) {
        var path = Path()
        let step = CheinSpace.rowHeight
        var y = step
        while y < size.height {
            path.move(to: CGPoint(x: 0, y: y))
            path.addLine(to: CGPoint(x: size.width, y: y - CheinSpace.side))
            y += step
        }
        var x = step
        while x < size.width {
            path.move(to: CGPoint(x: x, y: 0))
            path.addLine(to: CGPoint(x: x + CheinSpace.side, y: size.height))
            x += step
        }
        context.stroke(path, with: .color(CheinColor.textPrimary.opacity(0.08)), lineWidth: CheinSpace.side / 8)
    }

    private func drawRiver(_ context: GraphicsContext, _ size: CGSize) {
        var river = Path()
        river.move(to: CGPoint(x: 0, y: size.height * 0.22))
        river.addQuadCurve(
            to: CGPoint(x: size.width, y: size.height * 0.18),
            control: CGPoint(x: size.width * 0.45, y: size.height * 0.1)
        )
        context.stroke(
            river,
            with: .color(CheinColor.accent.opacity(0.55)),
            style: StrokeStyle(lineWidth: CheinSpace.side + CheinSpace.side / 2, lineCap: .round)
        )
    }

    private func drawRoute(_ context: GraphicsContext, _ size: CGSize, _ index: Int) {
        var path = Path()
        let samples = 8
        for step in 0..<samples {
            let t = CGFloat(step) / CGFloat(samples - 1)
            let point = curve(route: index, t: 0.08 + 0.84 * t, size: size)
            if step == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        let shown = opacity(index)
        context.stroke(
            path,
            with: .color(CheinColor.ground.opacity(shown)),
            style: StrokeStyle(lineWidth: CheinSpace.side * 0.7, lineCap: .round, lineJoin: .round)
        )
        context.stroke(
            path,
            with: .color(routeTint(index).opacity(shown)),
            style: StrokeStyle(lineWidth: CheinSpace.side * 0.4, lineCap: .round, lineJoin: .round)
        )
    }

    private func stopPoint(route: Int, stop: Int, count: Int, size: CGSize) -> CGPoint {
        let t: CGFloat
        if count <= 1 {
            t = 0.5
        } else {
            t = 0.12 + 0.76 * CGFloat(stop) / CGFloat(count - 1)
        }
        return curve(route: route, t: t, size: size)
    }

    private func curve(route: Int, t: CGFloat, size: CGSize) -> CGPoint {
        let insetX = CheinSpace.side * 2
        let top = CheinSpace.rowHeight + CheinSpace.side
        let usable = max(size.height * 0.42 - top, CheinSpace.rowHeight)
        let lanes = max(city.routes.count, 1)
        let band = usable / CGFloat(lanes)
        let y0 = top + band * (CGFloat(route) + 0.5)
        let phase = t + CGFloat(route) * 0.17
        let unit = phase - phase.rounded(.down)
        let wave = (4 * unit * (1 - unit) - 0.5) * band * 0.56
        let x = insetX + max(size.width - insetX * 2, 1) * t
        return CGPoint(x: x, y: y0 + wave)
    }
}
