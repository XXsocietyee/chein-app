import CheinDesign
import CheinRoute
import SwiftUI

private extension L19Copy {
    static let officialHunt = CheinCopy(zh: "查看正式寻树路线", en: "View official hunt routes")
}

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
    var intro = false

    var body: some View {
        HStack(spacing: 12) {
            CheinBackButton(action: back)
                .background(.ultraThinMaterial, in: Circle())
                .overlay(Circle().strokeBorder(.white.opacity(0.16), lineWidth: 1))
            Text(title)
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(L19XmasInk.ink)
                .accessibilityAddTraits(.isHeader)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
        }
        .padding(.horizontal, CheinRadius.s)
        // proto.css overrides the inline HUD gradient with a dark, blurred bar.
        .background {
            (intro ? L19LookColor.rgb(31, 33, 47) : L19LookColor.rgb(16, 23, 60))
                .opacity(0.9)
                .background(.ultraThinMaterial)
                .ignoresSafeArea(edges: .top)
        }
    }
}

struct L19Knit: View {
    var title: String = ""
    var subtitle: String?
    var showsLabel: Bool = true

    var body: some View {
        ZStack {
            Canvas { context, size in
                // `.gameplay-knit`: repeating-linear-gradient(90deg, #B8333A 0 14px, #EFE7D6 14px 16px)
                let stripe: CGFloat = 14
                let gap: CGFloat = 2
                var x: CGFloat = 0
                var red = true
                while x < size.width {
                    let width = red ? stripe : gap
                    let rect = CGRect(x: x, y: 0, width: width, height: size.height)
                    context.fill(Path(rect), with: .color(red ? L19XmasInk.knitRed : L19XmasInk.knitCream))
                    x += width
                    red.toggle()
                }
                // `::before`: repeating-linear-gradient(0deg, transparent 0 20px, rgba(239,231,214,.85) 20px 26px, transparent 26px 60px)
                var y: CGFloat = 20
                while y < size.height {
                    let rect = CGRect(x: 0, y: size.height - y - 6, width: size.width, height: 6)
                    context.fill(Path(rect), with: .color(L19XmasInk.knitCream.opacity(0.85)))
                    y += 60
                }
            }
            if showsLabel, !title.isEmpty {
                VStack(spacing: CheinSpace.side / 4) {
                    L19Text(text: title, style: .title2, weight: .heavy, color: L19XmasInk.knitRed, align: .center)
                    if let subtitle, !subtitle.isEmpty {
                        L19Text(text: subtitle, style: .footnote, color: L19XmasInk.bg, align: .center)
                    }
                }
                .padding(CheinSpace.side)
                .background(L19XmasInk.card, in: CheinRadius.continuous(CheinRadius.m))
                .padding(CheinSpace.side)
            }
        }
        .clipShape(CheinRadius.continuous(CheinRadius.card))
        .modifier(L19KnitFlip())
    }
}

struct L19XmasIntro: View {
    @Environment(\.cheinSessionPage) private var sessionPage
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var clearing = false

    var body: some View {
        ZStack {
            film.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 0) {
                L19XmasHUD(title: huntTitle, back: { model.back(quietly: true) }, intro: true)
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        VStack(alignment: .leading, spacing: CheinSpace.side * 3 / 8) {
                            L19Text(text: L19Copy.pickCity.text(lang), style: .title3, weight: .bold, color: L19XmasInk.ink)
                                .frame(minHeight: 28)
                            L19Text(text: L19Proto.text(L19Copy.pickCityDetail, lang), style: .footnote, color: L19XmasInk.mute)
                                .lineSpacing(2)
                                .padding(.vertical, 2)
                        }
                        bodyContent
                        if model.state == "normal" {
                            friends
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.bottom, 40)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .modifier(L19SwipeBack { model.back(quietly: true) })
        .animation(reduceMotion ? nil : CheinMotion.pop, value: clearing)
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
                        model.report(L19Copy.progressCleared, haptic: .success)
                    }
                )
                .transition(.opacity)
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

    /// Prototype film: xm-sh.jpg blurred 3px at 75% saturation under a navy scrim (.6 → .86 at 38% → .95).
    private var film: some View {
        ZStack {
            L19XmasInk.bg
            L19Photo(name: L19XmasArt.cityPhoto("sh"))
                .blur(radius: 3)
                .saturation(0.75)
                .padding(-20)
            LinearGradient(
                stops: [
                    .init(color: L19XmasInk.scrim.opacity(0.6), location: 0),
                    .init(color: L19XmasInk.scrim.opacity(0.86), location: 0.38),
                    .init(color: L19XmasInk.scrim.opacity(0.95), location: 1),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private var bodyContent: some View {
        switch model.state {
        case "loading":
            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: L19XmasArt.gridGap),
                    GridItem(.flexible(), spacing: L19XmasArt.gridGap),
                ],
                spacing: L19XmasArt.gridGap
            ) {
                ForEach(0..<6, id: \.self) { _ in
                    // proto `.r2-skel` city tiles: the solid card fill, not a wash over the night art (12-21 pairs).
                    CheinRadius.continuous(CheinRadius.m)
                        .fill(CheinColor.surface)
                        .frame(height: L19XmasArt.cityHeight)
                }
            }
        case "empty":
            L19Empty(
                title: L19Proto.text(L19Copy.treesOnTheWay, lang),
                detail: L19Proto.text(L19Copy.treesOnTheWayDetail, lang),
                actionTitle: L19Copy.back.text(lang),
                icon: "tree.fill",
                action: { model.back(quietly: true) }
            )
        default:
            if sessionPage != nil {
                L19XmasButton(L19Copy.officialHunt.text(lang)) { model.go("journey-xmas") }
            } else if model.xmasResume {
                resumeCard
            }
            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: L19XmasArt.gridGap),
                    GridItem(.flexible(), spacing: L19XmasArt.gridGap),
                ],
                spacing: L19XmasArt.gridGap
            ) {
                ForEach(Array(L19Content.cities.enumerated()), id: \.element.id) { index, city in
                    cityCard(city, index: index)
                }
            }
            L19Text(text: L19Proto.text(L19Copy.credit, lang), style: .caption, color: L19XmasInk.mute)
                .padding(.top, CheinSpace.side)
        }
    }

    /// One row: 上次走到 (gold kicker) + 北外滩到外滩源 · 第二节, then small 重新开始 (secondary) and 继续 (cream).
    private var resumeCard: some View {
        let layout = typeSize >= .xLarge
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
            : AnyLayout(HStackLayout(spacing: 10))
        return layout {
            VStack(alignment: .leading, spacing: 2) {
                L19Text(text: L19Proto.text(L19Copy.lastReached, lang), style: .caption, weight: .semibold, color: L19XmasInk.gold)
                L19Text(text: L19Proto.text(L19Copy.lastStop, lang), style: .body, weight: .bold, color: L19XmasInk.ink)
                    .lineSpacing(2)
            }
            L19XmasSmallButton(title: L19Copy.startOver.text(lang), primary: false) {
                clearing = true
            }
            L19XmasSmallButton(title: L19Copy.continueWalk.text(lang), primary: true, haptic: .light) {
                openHunt("sh", state: "hunting")
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(L19XmasInk.gold.opacity(0.12), in: CheinRadius.continuous(CheinRadius.card))
    }

    private func cityCard(_ city: L19XmasCity, index: Int) -> some View {
        Button {
            openHunt(city.id, state: "normal")
        } label: {
            let lit = sessionPage == nil ? (model.xmasLit[city.id] ?? 0) : 0
            // The prototype's lit span inherits left/bottom as well as right/top.
            // Keep the cream inset, using navy for readable text over the photo.
            VStack(alignment: .leading, spacing: 0) {
                if lit > 0 {
                    Text(CheinCopy(zh: "\(L19Copy.lit.zh) \(lit)", en: "Lit up \(lit)").text(lang))
                        .font(.chein(.caption, weight: .bold))
                        .foregroundStyle(L19XmasInk.bg)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                }
                Spacer(minLength: 16)
                L19Text(text: city.name.text(lang), style: .title3, weight: .bold, color: lit > 0 ? L19XmasInk.deep : L19XmasInk.ink)
                L19Text(
                    text: CheinCopy(
                        zh: "\(city.trees) 棵树 · \(city.routes.count) 条路线",
                        en: "\(city.trees) \(city.trees == 1 ? "tree" : "trees") · \(city.routes.count) \(city.routes.count == 1 ? "route" : "routes")"
                    ).text(lang),
                    style: .caption,
                    color: lit > 0 ? L19XmasInk.bg : L19XmasInk.ink.opacity(0.82)
                )
            }
            .frame(maxWidth: .infinity, minHeight: L19XmasArt.cityHeight - 21, alignment: .bottomLeading)
            .background(L19XmasInk.cream.opacity(lit > 0 ? 0.82 : 0), in: RoundedRectangle(cornerRadius: 8))
            .padding(EdgeInsets(top: 10, leading: 14, bottom: 11, trailing: 10))
            .background {
                ZStack {
                    L19XmasInk.tile
                    L19Photo(name: L19XmasArt.cityPhoto(city.id))
                    LinearGradient(
                        stops: [
                            .init(color: .clear, location: 0.4),
                            .init(color: L19XmasInk.scrim.opacity(0.85), location: 1),
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }
                .allowsHitTesting(false)
            }
            .clipShape(CheinRadius.continuous(CheinRadius.m))
        }
        .buttonStyle(L19PressStyle())
        .modifier(L19Rise(index: index))
        .accessibilityLabel(Text(city.name.text(lang)))
    }

    /// 和朋友一起走 (17 pt, 26 above / 10 below) and a `.group` of two icon cells: 22 pt card, 6 pt inset, 62 pt rows,
    /// 40 pt round icon wells, no separators, chevron at 45 %. Both push Journey's pages.
    private var friends: some View {
        VStack(alignment: .leading, spacing: 0) {
            L19Text(text: L19Copy.withFriends.text(lang), style: .body, weight: .bold, color: L19XmasInk.ink)
                .padding(.top, CheinSpace.titleToContent + 2 - CheinSpace.cardGap / 2)
                .padding(.bottom, CheinRadius.s - 2)
            VStack(spacing: 0) {
                L19XmasCell(icon: "person.2.fill", title: L19Proto.text(L19Copy.invite, lang), subtitle: L19Copy.inviteDetail.text(lang)) {
                    model.go(CheinLink.to("journey-landing"))
                }
                L19XmasCell(icon: "gift.fill", title: L19Proto.text(L19Copy.inviteEarnings, lang), subtitle: L19Proto.text(L19Copy.inviteEarningsDetail, lang)) {
                    model.go(CheinLink.to("journey-promo"))
                }
            }
            .padding(.vertical, CheinSpace.side * 3 / 8)
            .background(L19XmasInk.ink.opacity(0.07), in: CheinRadius.continuous(CheinRadius.card))
        }
    }
}

fileprivate struct L19XmasCell: View {
    let icon: String
    let title: String
    let subtitle: String
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            HStack(spacing: CheinSpace.side) {
                Image(systemName: icon)
                    .font(.chein(.body))
                    .foregroundStyle(L19XmasInk.ink)
                    .frame(width: 40, height: 40)
                    .background(L19XmasInk.ink.opacity(0.08), in: Circle())
                VStack(alignment: .leading, spacing: 3) {
                    L19Text(text: title, style: .body, weight: .medium, color: L19XmasInk.ink)
                    L19Text(text: subtitle, style: .subhead, color: L19XmasInk.mute)
                }
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(L19XmasInk.ink.opacity(0.45))
            }
            .padding(.horizontal, CheinSpace.side + 2)
            .padding(.vertical, CheinRadius.s)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(L19XmasRowPress())
        .cheinHaptic(.selection, trigger: taps)
    }
}

/// `.cell:active{background:rgba(255,255,255,.06)}`
fileprivate struct L19XmasRowPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(L19XmasInk.ink.opacity(configuration.isPressed ? 0.06 : 0))
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

struct L19XmasHunt: View {
    @Environment(\.cheinSessionPage) private var sessionPage
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var leaving = false
    @State private var cardOn = false
    @State private var shareOn = false
    @State private var stamping = false
    @State private var glassSheet = false

    var body: some View {
        Group {
            if model.state == "not-found" || model.city == nil {
                missing
            } else {
                cityBody
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(L19XmasInk.bg.ignoresSafeArea())
        .modifier(L19SwipeBack(enabled: !cardOn && !shareOn && !leaving && !stamping) { model.back(quietly: true) })
        .animation(reduceMotion ? nil : CheinMotion.pop, value: leaving)
        .animation(reduceMotion ? nil : CheinMotion.sheet, value: cardOn)
        .animation(reduceMotion ? nil : CheinMotion.sheet, value: shareOn)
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
                .transition(.opacity)
            }
        }
        .overlay {
            if cardOn {
                L19MotionSheet(title: L19Copy.card.text(lang), onDismiss: { cardOn = false; shareOn = false }) {
                    VStack(alignment: .leading, spacing: CheinSpace.side) {
                        L19Knit(title: L19Copy.merry.text(lang))
                            .frame(height: 240)
                        HStack(spacing: CheinSpace.side) {
                            L19XmasButton(L19Copy.saveAlbum.text(lang), kind: .secondary) {
                                cardOn = false
                                model.saveImage()
                            }
                            L19XmasButton(L19Copy.sendFriend.text(lang), haptic: .light) {
                                shareOn = true
                            }
                        }
                    }
                } above: {
                    if shareOn { shareSheet }
                }
            } else if shareOn {
                shareSheet
            }
        }
        .overlay {
            if stamping {
                L19SealCeremony(subtitle: cityTitle) {
                    stamping = false
                    model.arriveTree()
                }
                .transition(.opacity)
            }
        }
    }

    private var shareSheet: some View {
        L19MotionSheet(title: L19Copy.share.text(lang), onDismiss: { shareOn = false }) {
            L19ShareBoard { shareOn = false }
        }
    }

    private var missing: some View {
        VStack(spacing: 0) {
            L19XmasHUD(title: huntWord, back: { model.back(quietly: true) })
            ScrollView {
                L19Empty(title: L19Proto.text(L19Copy.noCity, lang), detail: "", actionTitle: L19Copy.back.text(lang), icon: "tree.fill", action: { model.back(quietly: true) })
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(film)
    }

    private var cityBody: some View {
        GeometryReader { geo in
            let fullHeight = geo.size.height + geo.safeAreaInsets.top + geo.safeAreaInsets.bottom
            let bottom = max(18, geo.safeAreaInsets.bottom - 16)
            ZStack(alignment: .top) {
                mapLayer
                    .ignoresSafeArea(.container, edges: .vertical)
                    .accessibilityHidden(model.state == "flip")
                VStack(spacing: 0) {
                    L19XmasHUD(title: cityTitle, back: { model.back(quietly: true) })
                    // Fit short sheets to their content and scroll only past the CSS 62% limit.
                    ViewThatFits(in: .vertical) {
                        sheet.fixedSize(horizontal: false, vertical: true)
                        ScrollView { sheet }
                            .scrollBounceBehavior(.basedOnSize)
                    }
                    .foregroundStyle(L19XmasInk.ink)
                    .padding(.vertical, 16)
                    .padding(.horizontal, 14)
                    .background(L19XmasInk.sheet, in: CheinRadius.continuous(CheinRadius.l))
                    .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.l))
                    .frame(maxHeight: fullHeight * 0.62, alignment: .bottom)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .padding(.horizontal, 10)
                    .padding(.bottom, bottom - geo.safeAreaInsets.bottom)
                    .opacity(glassSheet ? 1 : 0)
                    .onAppear {
                        withAnimation(reduceMotion ? nil : CheinMotion.glass) { glassSheet = true }
                    }
                    .animation(reduceMotion ? nil : CheinMotion.push, value: model.state)
                }
                .accessibilityHidden(model.state == "flip")
                if model.state == "book" { book }
                if model.state == "flip" { flip.ignoresSafeArea(.container, edges: .vertical) }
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

    /// `.gameplay-xm` ground.
    private var film: some View {
        L19XmasInk.bg.ignoresSafeArea()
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
            L19Text(text: L19Proto.text(L19Copy.mapFailed, lang), style: .footnote, color: L19XmasInk.mute, align: .center)
                .padding(CheinSpace.side)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                .padding(.bottom, 200)
                .background(film)
        } else if let city = model.city {
            L19XmasMap(
                city: city,
                selected: selectedRoute,
                lang: lang,
                routeTint: routeTint,
                onRoute: { openRoute($0) },
                onTree: { openTree($0, $1) }
            )
            .background(mapFill)
        }
    }

    /// The map layer's ground `#141d44`.
    private var mapFill: some View {
        L19XmasInk.map.ignoresSafeArea()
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

    private var actionLayout: AnyLayout {
        typeSize >= .xLarge
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
            : AnyLayout(HStackLayout(spacing: 10))
    }

    private func list(_ city: L19XmasCity) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if sessionPage != nil {
                L19XmasButton(L19Copy.officialHunt.text(lang)) { model.go("journey-xmas") }
                    .padding(.bottom, 12)
            } else {
                actionLayout {
                    VStack(alignment: .leading, spacing: CheinSpace.side / 4) {
                        L19Text(text: L19Proto.text(L19Copy.lastReached, lang), style: .caption, weight: .semibold, color: L19XmasInk.gold)
                        L19Text(
                            text: resumeStop(city),
                            style: .footnote,
                            weight: .bold
                        )
                    }
                    L19XmasSmallButton(title: L19Copy.continueWalk.text(lang), primary: true, haptic: .light) {
                        model.show("hunting")
                    }
                }
                .padding(.vertical, 6)
                .padding(.horizontal, CheinRadius.s)
                .background(L19XmasInk.gold.opacity(0.12), in: CheinRadius.continuous(CheinRadius.card))
                .padding(.bottom, 12)
            }
            L19Text(text: city.blurb.text(lang), style: .footnote, weight: .semibold)
                .lineSpacing(2)
                .frame(minHeight: 18)
            L19Text(text: bestLine(city), style: .caption, color: L19XmasInk.mute)
                .padding(.top, 2)
                .padding(.bottom, 12)
            ForEach(Array(city.routes.enumerated()), id: \.offset) { index, route in
                Button { openRoute(index) } label: {
                    // `.gameplay-xmroute`: 4 pt route-colour rule, 10/12 padding, 16 pt corners on white-7 %, 28 pt letter disc
                    HStack(alignment: .center, spacing: 0) {
                        routeTint(index).frame(width: 4)
                        HStack(alignment: .center, spacing: CheinRadius.s - 2) {
                            Text(L19Format.letter(index))
                                .font(.chein(.footnote, weight: .heavy))
                                .foregroundStyle(L19XmasInk.deep)
                                .frame(width: 28, height: 28)
                                .background(routeTint(index), in: Circle())
                            VStack(alignment: .leading, spacing: CheinSpace.side / 4) {
                                L19Text(text: route.name.text(lang), style: .subhead, weight: .semibold)
                                L19Text(
                                    text: routeLine(route, includePaid: true),
                                    style: .caption,
                                    color: L19XmasInk.mute
                                )
                                L19Text(text: fitLine(index), style: .caption, color: L19XmasInk.mint)
                            }
                        }
                        .padding(.vertical, CheinRadius.s - 2)
                        .padding(.horizontal, CheinRadius.s)
                    }
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                    .background(L19XmasInk.ink.opacity(0.07))
                    .clipShape(CheinRadius.continuous(CheinRadius.m))
                    .contentShape(Rectangle())
                }
                .buttonStyle(L19PressStyle())
                .padding(.bottom, 8)
            }
            actionLayout {
                if sessionPage == nil {
                    L19XmasSmallButton(title: collectionCount(got: model.xmasGot, trees: city.trees), primary: false, tall: true) {
                        model.show("book")
                    }
                }
                L19Text(text: L19Proto.text(L19Copy.tapRoute, lang), style: .caption, color: L19XmasInk.mute)
            }
        }
    }

    private func detail(_ route: L19XmasRoute) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .top, spacing: 10) {
                Text(L19Format.letter(model.xmasRoute))
                    .font(.chein(.footnote, weight: .heavy))
                    .foregroundStyle(L19XmasInk.deep)
                    .frame(width: 28, height: 28)
                    .background(routeTint(model.xmasRoute), in: Circle())
                VStack(alignment: .leading, spacing: CheinSpace.side / 4) {
                    L19Text(text: route.name.text(lang), style: .body, weight: .bold)
                    L19Text(text: routeLine(route, includePaid: false), style: .caption, color: L19XmasInk.mute)
                }
            }
            .padding(.bottom, 6)
            L19Text(
                text: CheinCopy(
                    zh: "从 \(route.start.zh) 出发 · \(route.how.zh)",
                    en: "Start at \(route.start.en) · \(route.how.en)"
                ).text(lang),
                style: .footnote
            )
            L19Text(text: L19Proto.text(L19Copy.storyLonger, lang), style: .footnote, color: L19XmasInk.mute)
            if let city = model.city {
                L19Text(
                    text: CheinCopy(
                        zh: "建议：\(city.best.zh)",
                        en: "Suggestion: \(L19XmasBest.english(city.best))"
                    ).text(lang),
                    style: .footnote,
                    color: L19XmasInk.mute
                )
            }
            feeLine(route)
            ForEach(Array(route.stops.enumerated()), id: \.offset) { index, stop in
                HStack(alignment: .top, spacing: 10) {
                    Text("\(index + 1)")
                        .font(.chein(.caption, weight: .bold))
                        .foregroundStyle(L19XmasInk.ink)
                        .frame(width: 22, height: 22)
                        .overlay(Circle().strokeBorder(routeTint(model.xmasRoute), lineWidth: 2))
                    VStack(alignment: .leading, spacing: CheinSpace.side / 4) {
                        L19Text(text: stop.name.text(lang), style: .footnote, weight: .semibold)
                        L19Text(text: addressLine(stop), style: .caption, color: L19XmasInk.mute)
                    }
                }
                .padding(.vertical, 5)
            }
            actionLayout {
                L19XmasButton(L19Copy.back.text(lang), kind: .secondary) {
                    model.show("normal")
                }
                .frame(width: typeSize >= .xLarge ? nil : 96)
                if sessionPage != nil {
                    L19XmasButton(L19Copy.officialHunt.text(lang)) { model.go("journey-xmas") }
                } else {
                    L19XmasButton(L19Copy.chooseRoute.text(lang), haptic: .selection) {
                        model.xmasStep = 0
                        model.show("flip")
                    }
                }
            }
            .padding(.top, 6)
        }
        .lineSpacing(2)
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
                color: L19XmasInk.pink
            )
        }
    }

    private func hunt(_ route: L19XmasRoute) -> some View {
        let index = min(model.xmasStep, max(route.stops.count - 1, 0))
        let stop = route.stops.indices.contains(index) ? route.stops[index] : nil
        return VStack(alignment: .leading, spacing: model.state == "xmas-finale" ? 8 : 4) {
            if model.state == "xmas-finale" {
                L19Text(text: L19Proto.text(L19Copy.theEnd, lang), style: .caption, weight: .semibold, color: L19XmasInk.gold, align: .center)
                L19Text(
                    text: CheinCopy(
                        zh: "这一晚，你们走过 \(route.stops.count) 棵树，拍下 \(route.stops.count) 张",
                        en: "Tonight you passed \(route.stops.count) \(route.stops.count == 1 ? "tree" : "trees") and took \(route.stops.count) \(route.stops.count == 1 ? "photo" : "photos")"
                    ).text(lang),
                    style: .title3,
                    weight: .bold,
                    align: .center
                )
                L19XmasButton(L19Proto.text(L19Copy.makeCard, lang), haptic: .light) {
                    cardOn = true
                }
                actionLayout {
                    L19XmasButton(finaleBook, kind: .secondary) {
                        model.show("book")
                    }
                    L19XmasButton(L19Proto.text(L19Copy.anotherRoute, lang), kind: .secondary) { walkAnother() }
                }
                Button {
                    model.report(CheinCopy(zh: "已参加圣诞抽奖 · 12月25日开奖", en: "Entered the Christmas draw · Winners announced Dec 25"), haptic: .success)
                } label: {
                    Text(L19Proto.text(L19Copy.raffle, lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(L19XmasInk.gold)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                }
                .buttonStyle(L19PressStyle())
                .padding(.top, -8)
            } else if let stop {
                actionLayout {
                    L19Text(
                        text: CheinCopy(
                            zh: "第 \(model.xmasStep + 1) 棵 / 共 \(route.stops.count) 棵",
                            en: "Tree \(model.xmasStep + 1) of \(route.stops.count)"
                        ).text(lang),
                        style: .caption,
                        weight: .semibold,
                        color: L19XmasInk.mute
                    )
                    L19XmasSmallButton(title: L19Copy.enoughToday.text(lang), primary: false) {
                        leaving = true
                    }
                }
                .padding(.top, -4)
                .padding(.bottom, 2)
                if let photo = L19XmasArt.stopPhoto(stop) {
                    L19Photo(name: photo)
                        .frame(maxWidth: .infinity, minHeight: L19XmasArt.stopHeight, maxHeight: L19XmasArt.stopHeight)
                        .clipShape(CheinRadius.continuous(CheinRadius.m))
                        .accessibilityHidden(true)
                        .padding(.bottom, 6)
                        .id(photo)
                        .transition(.opacity.combined(with: .scale(scale: 0.96)))
                }
                L19Text(text: stop.name.text(lang), style: .body, weight: .bold)
                L19Text(text: L19XmasLine.say(stop.say, lang), style: .footnote, color: L19XmasInk.mute)
                L19Text(text: badgeLine(stop), style: .footnote, color: L19XmasInk.gold)
                actionLayout {
                    L19XmasButton(L19Copy.howToWalk.text(lang), kind: .secondary) {
                        model.report(CheinCopy(zh: "已在地图打开步行导航", en: "Walking directions opened in Maps"))
                    }
                    .frame(width: typeSize >= .xLarge ? nil : 96)
                    L19SealHold(
                        title: L19Proto.text(L19Copy.arrived, lang),
                        hint: CheinCopy(zh: "按住盖印", en: "Hold to stamp").text(lang),
                        enabled: !model.busy && !stamping
                    ) {
                        model.report(CheinCopy(zh: "按住按钮盖印", en: "Hold the button to stamp"))
                    } stamp: {
                        stamping = true
                    }
                }
                .padding(.top, 6)
            }
        }
        .lineSpacing(2)
    }

    private var finaleBook: String {
        let name = model.city?.name
        return CheinCopy(
            zh: "\(name?.zh ?? "")\(L19Copy.collection.zh)",
            en: "\(name?.en ?? "") \(L19Copy.collection.en)"
        ).text(lang)
    }

    private var book: some View {
        CheinSheetHost(kind: .medium, onClose: closeBook) {
            ScrollView { bookCard }
                .padding(CheinSpace.side + 2)
                .background(L19XmasInk.book.ignoresSafeArea())
                .environmentObject(model)
        }
    }

    private var bookCard: some View {
        let city = model.city
        let stops = Array((city?.routes.flatMap(\.stops) ?? []).prefix(9))
        return VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                L19Text(
                    text: CheinCopy(
                        zh: "\(city?.name.zh ?? "") · 圣诞树图鉴",
                        en: joined(city?.name.en ?? "", "Christmas tree codex")
                    ).text(lang),
                    style: .body,
                    weight: .bold
                )
                .padding(.trailing, 36)
                L19Text(
                    text: CheinCopy(
                        zh: "\(model.xmasGot) / \(city?.trees ?? 0) 棵已点亮",
                        en: "\(model.xmasGot) / \(city?.trees ?? 0) trees lit"
                    ).text(lang),
                    style: .caption,
                    color: L19XmasInk.mute
                )
            }
            .overlay(alignment: .topTrailing) { L19XmasSheetClose { closeBook() }.offset(x: 8, y: -8) }
            LazyVGrid(
                columns: [GridItem(.flexible(), spacing: CheinSpace.side / 2), GridItem(.flexible(), spacing: CheinSpace.side / 2), GridItem(.flexible(), spacing: CheinSpace.side / 2)],
                spacing: CheinSpace.side / 2
            ) {
                ForEach(Array(stops.enumerated()), id: \.offset) { index, stop in
                    Button {
                        model.report(L19XmasLine.toast(stop.name, stop.say))
                    } label: {
                        VStack(alignment: .leading, spacing: CheinSpace.side / 4) {
                            Group {
                                if let photo = L19XmasArt.stopPhoto(stop) {
                                    L19Photo(name: photo)
                                } else {
                                    L19Knit(showsLabel: false)
                                }
                            }
                            .frame(maxWidth: .infinity, minHeight: L19XmasArt.bookHeight, maxHeight: L19XmasArt.bookHeight)
                            .clipShape(CheinRadius.continuous(CheinRadius.s))
                            .saturation(index < model.xmasGot ? 1 : 0)
                            .brightness(index < model.xmasGot ? 0 : -0.3)
                            L19Text(text: shortName(stop.name.text(lang)), style: .caption, color: L19XmasInk.ink, lines: 1)
                            L19Text(
                                text: index < model.xmasGot ? L19Proto.text(L19Copy.lit, lang) : (stop.free ? L19Proto.text(L19Copy.notLit, lang) : L19Proto.text(L19Copy.needTicket, lang)),
                                style: .caption,
                                color: index < model.xmasGot ? L19XmasInk.mint : (stop.free ? L19XmasInk.mute : L19XmasInk.pink)
                            )
                        }
                    }
                    .buttonStyle(L19PressStyle())
                }
            }
            // plain `.btn.primary` here: the white pill
            CheinButton(L19Copy.ok.text(lang)) { closeBook() }
                .padding(.top, 2)
        }
    }

    private var flip: some View {
        let route = model.xmasRouteValue
        return ZStack {
            L19XmasInk.deep.ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture { beginWalk() }
            VStack(alignment: .leading, spacing: 18) {
                Button(action: beginWalk) {
                    L19Knit(
                        title: L19Proto.text(L19Copy.christmasCarol, lang),
                        subtitle: "\(model.city?.name.text(lang) ?? "") · \(route?.name.text(lang) ?? "")"
                    )
                    .frame(height: 300)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L19PressStyle())
                L19XmasButton(L19Copy.go.text(lang), haptic: .light) { beginWalk() }
                    .modifier(L19Rise(delay: 1.1))
            }
            .padding(24)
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

    private func joined(_ head: String, _ tail: String) -> String {
        "\(head) · \(tail)"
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
        let head = String(stop.address.zh.prefix(20))
        let english: String
        if stop.address.zh.hasPrefix("尖沙咀河内道18号") {
            english = "尖沙咀河内道18号 K11 Art Mall 地下Piazza"
        } else {
            english = stop.address.en
        }
        return CheinCopy(
            zh: head + (stop.free ? "" : " · \(L19Copy.needTicket.zh)"),
            en: english + (stop.free ? "" : " · \(L19Proto.asCopy(L19Copy.needTicket).en)")
        ).text(lang)
    }

    private func openTree(_ route: Int, _ stop: Int) {
        guard let city = model.city, city.routes.indices.contains(route), city.routes[route].stops.indices.contains(stop) else { return }
        let place = city.routes[route].stops[stop]
        model.xmasRoute = route
        model.show("detail")
        model.report(L19XmasLine.toast(place.name, place.say))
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

    /// `RC` route colours A–E.
    private func routeTint(_ index: Int) -> Color {
        L19XmasInk.route(index)
    }
}

private enum L19XmasLine {
    static func say(_ copy: CheinCopy, _ lang: CheinLang) -> String {
        if lang == .en, let line = spoken[copy.zh] { return line }
        return copy.text(lang)
    }
    static func toast(_ name: CheinCopy, _ say: CheinCopy) -> CheinCopy {
        let zh = name.zh + "　" + say.zh
        return CheinCopy(zh: zh, en: tapped[zh] ?? (name.en + "　" + say.en))
    }
    private static let spoken: [String: String] = [
        "大堂茶座立传统彩球大树，二楼可俯拍": "A traditional ornament tree stands in the lobby lounge; shoot down from the second floor",
        "老建筑间的德式木屋市集，有巨树和人造雪": "German-style wooden-cabin market among old buildings, with a giant tree and artificial snow",
        "47楼酒吧里的高大节日树，大堂还有蓝橙雪橇": "A tall holiday tree in the 47th-floor bar, plus a blue-and-orange sleigh in the lobby",
        "冰场中央立7米树，冰蓝牛仔圣诞主题": "A 7 m tree at the center of the rink, ice-blue denim Christmas theme",
        "铜色星光树，旁边是小树木屋村": "Bronze starlight tree, with a small tree cabin village beside it",
        "7米Dior姜饼树，旁边还有小星星树": "A 7 m Dior gingerbread tree with small star trees beside it",
        "海滨圣诞小镇里的12米大树，有市集": "12 m tree in the seaside Christmas town, with a market",
        "大堂里又立起高耸的CHANEL大树，外墙金鹿入夜亮灯": "A tall CHANEL tree is back in the lobby; the golden deer on the facade lights up at night",
        "约2000串水晶垂饰挂成的金色树": "Golden tree hung with about 2,000 strands of crystal pendants",
        "7.5米点唱机树，80年代复古餐厅风": "A 7.5 m jukebox tree in 1980s retro diner style",
        "7.5米Dior树，顶上幸运星配胡桃夹子": "A 7.5 m Dior tree topped with a lucky star, with nutcrackers",
        "大堂8米几何金树，南门花园还有13米金鹿和整点泡泡秀": "8m geometric golden tree in the lobby; a 13m golden deer and an hourly bubble show in the South Gate garden",
        "玻璃天幕下的巨型树和圣诞村": "Giant tree and Christmas village under a glass canopy",
        "三棵复古风圣诞树，像回到2000年": "Three retro Christmas trees, like going back to 2000",
        "发光方块叠成的树，底座是童话城堡": "A tree of stacked glowing cubes on a fairy-tale castle base",
        "市集大树，有旋转木马和小火车": "Market tree, with a carousel and a little train",
        "橱窗里的红球格子树，顺路看": "The red-ball grid tree in the window, worth a look on the way",
        "礼盒造型楼体装置，配星点心愿之树": "Gift-box-shaped building installation with a wish tree of stars",
        "星光巨树，会不定时人工飘雪": "Starlight giant tree, with manual snow now and then",
        "6米声音树，钟铃和管风琴整点报时": "A 6 m sound tree; bells and a pipe organ chime on the hour",
        "紫色水晶折光主题树": "Purple crystal refraction theme tree",
        "8米音乐圣诞树，会旋转": "An 8 m musical Christmas tree that rotates",
        "18米星光圣诞树，星光蜜境主题": "An 18 m starlight Christmas tree with a honey-wonderland theme",
        "往年平安夜院内外有彩灯和圣诞树": "Past years: string lights and Christmas trees inside and outside the courtyard on Christmas Eve",
        "哥特双塔老建筑，门前有没有树以现场为准": "Old Gothic twin-tower building. Whether there's a tree out front depends on the site",
        "往年有带窗户的树和复古小店装饰": "Past years: trees with windows and retro shop decor",
        "往年海边巨树，背景是小青岛灯塔": "Past years: a giant tree by the sea, with the Xiaoqingdao lighthouse behind",
        "往年13米坚果镇树，挂小松鼠": "Past years: a 13m nut tree with little squirrels hanging on it",
        "往年约3000㎡雪松林配雪屋": "Past years: about 3,000 ㎡ of cedar forest with snow houses",
        "往年中庭有彩色大圣诞树和圣诞市集": "Past years: a big colorful Christmas tree and Christmas market in the atrium",
        "往年串灯烛光庭院市集，树未写明": "Past years: a candlelit courtyard market with string lights; tree not specified",
        "往年旧领事馆院里点灯，有木屋市集": "Past years: lights on in the old consulate courtyard, with a log-cabin market",
        "往年礁石海边摆的圣诞树": "Past years: a Christmas tree on the seaside reef",
        "2025年是冰雪小镇主题中庭": "In 2025 the atrium had a snow-town theme",
        "往年点亮星灯热气球圣诞树，就在金街边": "Past years: a hot-air-balloon Christmas tree with star lights, right by Golden Street",
        "罗马式三圆顶老建筑，门前有没有树以现场为准": "Old Romanesque three-dome building; whether there’s a tree out front depends on the site",
        "往年大堂立巨型树，旁边是喷泉": "Past years: a giant tree in the lobby beside a fountain",
        "往年行道树挂彩灯，圣诞树不确定": "Past years: street trees hung with lights; Christmas tree uncertain",
        "往年大堂标志性大树，配手工姜饼屋": "Past years: the lobby's signature big tree with a handmade gingerbread house",
        "往年街区点灯和市集，有没有树以现场为准": "Past years: district lighting and a market; whether there's a tree is subject to on-site conditions",
        "往年北欧小镇风许愿树和生命之树灯": "Past years: a Nordic-town-style wishing tree and tree-of-life lights",
        "往年1F中庭布置圣诞树，2025年配木马": "Past years: a Christmas tree in the 1F atrium, with a wooden horse added in 2025",
        "往年青砖古建和小店门口有圣诞装饰": "Past years: Christmas decor at the blue-brick heritage buildings and shop doorways",
        "往年一家家小店各做各的圣诞装扮": "Past years: each little shop did its own Christmas decor",
        "往年门外立超大淡紫色树和圣诞长廊": "Past years: an oversized pale-purple tree and a Christmas corridor outside the entrance",
        "1919 年的小老建筑，往年平安夜门口热闹，以现场为准": "A small old building from 1919. Past years: lively outside on Christmas Eve; check on site",
        "往年步行街圣诞小木屋会人工下雪": "Past years: Christmas cabins on the pedestrian street with artificial snow",
        "苏式老大堂里的云杉树，往年挂金结铃铛": "A spruce in the Soviet-style grand old hall, hung with gold bows and bells in past years",
        "往年开放街区十字路口立巨型圣诞树": "Past years: a giant Christmas tree at the crossroads of the open district",
        "往年12月初办点灯仪式，有巨型圣诞树": "Held a lighting ceremony in early December in past years, with a giant Christmas tree",
        "往年冬日小镇布景，有巨型星光树": "Past years: a winter town set with a giant starlight tree",
    ]
    private static let tapped: [String: String] = [
        "半岛酒店 · 大堂传统圣诞树　大堂茶座立传统彩球大树，二楼可俯拍": "The Peninsula Hotel· Traditional lobby Christmas tree 　 A traditional ornament tree stands in the lobby lounge; shoot down from the second floor",
        "外滩源 · 德国圣诞市集巨树　老建筑间的德式木屋市集，有巨树和人造雪": "Rockbund· German Christmas market giant tree 　 German-style wooden-cabin market among old buildings, with a giant tree and artificial snow",
        "宝格丽酒店 · 47楼酒吧节日树　47楼酒吧里的高大节日树，大堂还有蓝橙雪橇": "Bulgari Hotel· 47th-floor bar holiday tree 　 A tall holiday tree in the 47th-floor bar, plus a blue-and-orange sleigh in the lobby",
        "皇后像广场 · 22米冬日小镇巨树　22米巨树，配12米蒸汽火车和木屋市集": "Statue Square· 22 m winter-town giant tree 　 A 22 m giant tree with a 12 m steam train and a cabin market",
        "中环街市 · 冰场中央7米树　冰场中央立7米树，冰蓝牛仔圣诞主题": "Central Market· 7 m tree at the center of the ice rink 　 A 7 m tree at the center of the rink, ice-blue denim Christmas theme",
        "大馆 · 检阅广场12米树　12米大树，灯饰做成彩绘玻璃风": "Tai Kwun· 12m tree on the Parade Ground 　 A 12 m tree with stained-glass-style lights",
        "合和商场 · 6米中庭树　3楼中庭6米彩球大树，旁边有雪橇热气球布景": "Hopewell Mall· 6 m atrium tree 　 A 6 m ornament tree in the 3rd-floor atrium, beside a sleigh and hot-air-balloon set",
        "利东街 · 8米星光礼物树　8米红蝴蝶结礼物树，晚上有人造飘雪": "Lee Tung Avenue· 8 m Starlight Gift Tree 　 An 8 m gift tree with red bows, and artificial snow at night",
        "时代广场 · 圣诞老人总部双树　铜色星光树，旁边是小树木屋村": "Times Square· Santa's HQ twin trees 　 Bronze starlight tree, with a small tree cabin village beside it",
        "希慎广场 · 7米Dior姜饼树　7米Dior姜饼树，旁边还有小星星树": "Hysan Place· 7m Dior gingerbread tree 　 A 7 m Dior gingerbread tree with small star trees beside it",
        "西九艺术公园 · 维港边12米树　海滨圣诞小镇里的12米大树，有市集": "West Kowloon Art Park· 12 m tree by Victoria Harbour 　 12 m tree in the seaside Christmas town, with a market",
        "中港城 · 6米港式霓虹树　6米树做成港式霓虹招牌风，有市集": "Zhonggang City· 6 m Hong Kong Neon Tree 　 A 6 m tree styled like Hong Kong neon signs, with a market",
        "海港城 · 8米白色走入式树　8米白色走入式树，配火车站大堂布景": "Harbour City· 8 m white walk-in tree 　 An 8 m white walk-in tree in a train-station-hall set",
        "半岛酒店 · 大堂巨树　大堂里又立起高耸的CHANEL大树，外墙金鹿入夜亮灯": "The Peninsula Hotel· Giant lobby tree 　 A tall CHANEL tree is back in the lobby; the golden deer on the facade lights up at night",
        "K11购物艺术馆 · 金色水晶树　约2000串水晶垂饰挂成的金色树": "K11 Art Mall· Golden Crystal Tree 　 Golden tree hung with about 2,000 strands of crystal pendants",
        "美丽华广场 · 7.5米点唱机树　7.5米点唱机树，80年代复古餐厅风": "Mira Place· 7.5 m jukebox tree 　 A 7.5 m jukebox tree in 1980s retro diner style",
        "尖东百周年花园 · 8米太空提子树　8米太空树，挂行星和防骗吉祥物提子": "Tsim Sha Tsui East Centenary Garden· 8m Space Grape Tree 　 An 8 m space tree hung with planets and anti-scam mascot The Little Grape",
        "银河时尚汇 · 8米Chaumet花园树　8米金色花园树，配法式庭园": "Fashion Walk· 8 m Chaumet Garden tree 　 An 8 m golden garden tree in a French-style garden",
        "澳门银河 · 7.5米Dior树　7.5米Dior树，顶上幸运星配胡桃夹子": "Galaxy Macau· 7.5 m Dior tree 　 A 7.5 m Dior tree topped with a lucky star, with nutcrackers",
        "新濠影汇 · 8米可口可乐冰雪树　8米红白可乐树，配北极熊和人造雪": "Studio City· 8 m Coca-Cola ice-and-snow tree 　 An 8 m red-and-white Coca-Cola tree with polar bears and artificial snow",
        "巴黎人 · 17米倒挂缎结树　17米倒挂树，挂巨型缎带蝴蝶结": "The Parisian· 17m upside-down satin bow tree 　 A 17 m upside-down tree hung with giant satin bows",
        "威尼斯人 · 钟楼前13米金红树　13米大树，金色球饰配红丝绒": "The Venetian· 13m gold-and-red tree in front of the clock tower 　 A 13 m tree with gold baubles and red velvet",
        "新濠天地 · 8米金色几何树　大堂8米几何金树，南门花园还有13米金鹿和整点泡泡秀": "City of Dreams· 8 m golden geometric tree 　 8m geometric golden tree in the lobby; a 13m golden deer and an hourly bubble show in the South Gate garden",
        "美狮美高梅 · 视博广场巨树　玻璃天幕下的巨型树和圣诞村": "MGM Cotai· Spectacle plaza giant tree 　 Giant tree and Christmas village under a glass canopy",
        "葡京人H853 · 复古风圣诞树　三棵复古风圣诞树，像回到2000年": "Lisboeta H853· retro Christmas tree 　 Three retro Christmas trees, like going back to 2000",
        "议事亭前地 · 发光方块童话树　发光方块叠成的树，底座是童话城堡": "Council Pavilion Square· Glowing block fairy-tale tree 　 A tree of stacked glowing cubes on a fairy-tale castle base",
        "塔石广场 · 圣诞市集大树　市集大树，有旋转木马和小火车": "Tashi Square· Christmas market tree 　 Market tree, with a carousel and a little train",
        "雅辰酒店 · 5.5米手绘砖树　5.5米环保树，挂着居民手绘瓷砖": "Yachen Hotel· 5.5 m hand-painted brick tree 　 A 5.5 m eco-friendly tree hung with tiles painted by residents",
        "三里屯南区 · 优衣库橱窗树　橱窗里的红球格子树，顺路看": "Sanlitun South· Uniqlo Window Tree 　 The red-ball grid tree in the window, worth a look on the way",
        "三里屯太古里 · 心愿之树　礼盒造型楼体装置，配星点心愿之树": "Sanlitun Taikoo Li· Wish Tree 　 Gift-box-shaped building installation with a wish tree of stars",
        "宝格丽酒店 · 5米蓝杉　5米科罗拉多蓝杉，挂蓝白礼盒和B字": "Bulgari Hotel· 5m blue spruce 　 A 5 m Colorado blue spruce hung with blue-and-white gift boxes and the letter B",
        "星河COCO Park · 14米屋顶花火树　14米屋顶花火灯光树，夜里像根蜡烛": "Xinghe COCO Park· 14 m rooftop firework tree 　 A 14 m rooftop firework-light tree that looks like a candle at night",
        "卓悦中心 · 6米旋转星光树　6米旋转星光树，旁边是CRYBABY旋转木马": "Zhuoyue Center· 6 m rotating starlight tree 　 A 6 m rotating starlight tree beside a CRYBABY carousel",
        "前海壹方城 · 星光绮境巨树　星光巨树，会不定时人工飘雪": "Qianhai Yifang City· Starlight Wonderland Giant Tree 　 Starlight giant tree, with manual snow now and then",
        "宝安大仟里 · 14米星愿树　14米大树，前面是北欧雪国小木屋": "Bao'an Daqianli· 14m Wishing Tree 　 A 14 m tree with a Nordic snow cabin in front",
        "太古汇 · 6米声林星愿树　6米声音树，钟铃和管风琴整点报时": "Taikoo Hui· 6m Sound Forest Wishing Tree 　 A 6 m sound tree; bells and a pipe organ chime on the hour",
        "天德广场 · 九紫天德树　紫色水晶折光主题树": "Tiande Plaza· Nine Purple Tiande Tree 　 Purple crystal refraction theme tree",
        "环贸ICD · 8米音乐旋转树　8米音乐圣诞树，会旋转": "Huanmao ICD· 8 m musical rotating tree 　 An 8 m musical Christmas tree that rotates",
        "光环购物公园 · 16米万灯星愿树　16米树由10万颗星灯组成，旁有市集": "Halo Shopping Park· 16 m Thousand-Lights Wish Tree 　 A 16 m tree made of 100,000 star lights, with a market beside it",
        "SM广场 · 18米星光树　18米星光圣诞树，星光蜜境主题": "SM Plaza· 18 m Starlight Tree 　 An 18 m starlight Christmas tree with a honey-wonderland theme",
        "江苏路老钟楼 · 平安夜彩灯树　往年平安夜院内外有彩灯和圣诞树": "Jiangsu Road old clock tower· Christmas Eve light tree 　 Past years: string lights and Christmas trees inside and outside the courtyard on Christmas Eve",
        "浙江路 · 哥特双塔广场　哥特双塔老建筑，门前有没有树以现场为准": "Zhejiang Road· Gothic Twin Towers Plaza 　 Old Gothic twin-tower building. Whether there's a tree out front depends on the site",
        "银鱼巷 · 带窗户的圣诞树　往年有带窗户的树和复古小店装饰": "Yinyu Lane· Christmas tree with windows 　 Past years: trees with windows and retro shop decor",
        "小青岛爵士小镇 · 灯塔下巨树　往年海边巨树，背景是小青岛灯塔": "Xiaoqingdao Jazz Town· Giant tree under the lighthouse 　 Past years: a giant tree by the sea, with the Xiaoqingdao lighthouse behind",
        "青岛万象城 · 13米坚果镇树　往年13米坚果镇树，挂小松鼠": "Qingdao MIXC· 13 m Nut Town tree 　 Past years: a 13m nut tree with little squirrels hanging on it",
        "万象城外广场 · 雪屋树林　往年约3000㎡雪松林配雪屋": "Outside MixC· Snow Cabin Grove 　 Past years: about 3,000 ㎡ of cedar forest with snow houses",
        "海天MALL · 中庭圣诞树与市集　往年中庭有彩色大圣诞树和圣诞市集": "Haitian MALL· Atrium Christmas tree and market 　 Past years: a big colorful Christmas tree and Christmas market in the atrium",
        "遇见米兰 · 星星市集庭院　往年串灯烛光庭院市集，树未写明": "Meet Milan· Star Market courtyard 　 Past years: a candlelit courtyard market with string lights; tree not specified",
        "冬日小镇 · 领事馆旧址点灯　往年旧领事馆院里点灯，有木屋市集": "Winter Town· Lighting up the old consulate 　 Past years: lights on in the old consulate courtyard, with a log-cabin market",
        "Sof Cafe · 海边圣诞树　往年礁石海边摆的圣诞树": "Sof Cafe· Seaside Christmas Tree 　 Past years: a Christmas tree on the seaside reef",
        "恒隆广场 · 中庭圣诞树　2025年是冰雪小镇主题中庭": "Hang Lung Plaza· Atrium Christmas tree 　 In 2025 the atrium had a snow-town theme",
        "天津四季酒店 · 热气球星灯树　往年点亮星灯热气球圣诞树，就在金街边": "Four Seasons Hotel Tianjin· Hot-air Balloon Star Light Tree 　 Past years: a hot-air-balloon Christmas tree with star lights, right by Golden Street",
        "西开 · 三圆顶老建筑广场　罗马式三圆顶老建筑，门前有没有树以现场为准": "Xikai· three-dome old building plaza 　 Old Romanesque three-dome building; whether there’s a tree out front depends on the site",
        "瑞吉金融街 · 喷泉大堂巨树　往年大堂立巨型树，旁边是喷泉": "St. Regis Financial Street· giant tree in the fountain lobby 　 Past years: a giant tree in the lobby beside a fountain",
        "民园广场 · 五大道冬日灯树　往年行道树挂彩灯，圣诞树不确定": "Minyuan Square· Five Avenues winter light tree 　 Past years: street trees hung with lights; Christmas tree uncertain",
        "丽思卡尔顿 · 姜饼屋大堂树　往年大堂标志性大树，配手工姜饼屋": "The Ritz-Carlton· Gingerbread House Lobby Tree 　 Past years: the lobby's signature big tree with a handmade gingerbread house",
        "意风区 · 冬令时点灯　往年街区点灯和市集，有没有树以现场为准": "Italian Style Town· Winter-hours lighting 　 Past years: district lighting and a market; whether there's a tree is subject to on-site conditions",
        "津湾广场 · 北欧许愿树　往年北欧小镇风许愿树和生命之树灯": "Tianjin Bay Plaza· Nordic wishing tree 　 Past years: a Nordic-town-style wishing tree and tree-of-life lights",
        "西安SKP · 中庭圣诞树　往年1F中庭布置圣诞树，2025年配木马": "Xi’an SKP· atrium Christmas tree 　 Past years: a Christmas tree in the 1F atrium, with a wooden horse added in 2025",
        "湘子庙街 · 古建配圣诞　往年青砖古建和小店门口有圣诞装饰": "Xiangzi Temple Street· old buildings with Christmas 　 Past years: Christmas decor at the blue-brick heritage buildings and shop doorways",
        "德福巷 · 小店圣诞装扮　往年一家家小店各做各的圣诞装扮": "Defu Lane· Shop Christmas decor 　 Past years: each little shop did its own Christmas decor",
        "中大国际 · 南大街淡紫圣诞树　往年门外立超大淡紫色树和圣诞长廊": "Zhongda International· Lavender Christmas Tree on South Main Street 　 Past years: an oversized pale-purple tree and a Christmas corridor outside the entrance",
        "南新街老建筑 · 集贤巷　1919 年的小老建筑，往年平安夜门口热闹，以现场为准": "Nanxin Street old buildings· Jixian Lane 　 A small old building from 1919. Past years: lively outside on Christmas Eve; check on site",
        "民乐园 · 会下雪的圣诞小木屋　往年步行街圣诞小木屋会人工下雪": "Minyuan· Snowing Christmas cabins 　 Past years: Christmas cabins on the pedestrian street with artificial snow",
        "索菲特传奇 · 人民大厦大堂树　苏式老大堂里的云杉树，往年挂金结铃铛": "Sofitel Legend· People’s Grand lobby tree 　 A spruce in the Soviet-style grand old hall, hung with gold bows and bells in past years",
        "西安万象天地 · 街区巨型圣诞树　往年开放街区十字路口立巨型圣诞树": "Xi’an Wanxiang Tiandi· giant district Christmas tree 　 Past years: a giant Christmas tree at the crossroads of the open district",
        "西安万丽酒店 · 点灯大树　往年12月初办点灯仪式，有巨型圣诞树": "Xi’an Renaissance Hotel· lighting-ceremony tree 　 Held a lighting ceremony in early December in past years, with a giant Christmas tree",
        "西安万象城 · 巨型星光树　往年冬日小镇布景，有巨型星光树": "Xi’an MixC· giant starlight tree 　 Past years: a winter town set with a giant starlight tree",
    ]
}

private enum L19XmasGeo {
    static func route(_ city: String, _ id: String) -> (path: [CGPoint], stops: [CGPoint])? {
        table[city]?[id]
    }
    private static let table: [String: [String: (path: [CGPoint], stops: [CGPoint])]] = [
        "sh": [
            "sh-d": (path: [CGPoint(x:121.48476,y:31.24325),CGPoint(x:121.4847,y:31.24325),CGPoint(x:121.4846,y:31.24269),CGPoint(x:121.48381,y:31.24269),CGPoint(x:121.48388,y:31.24283),CGPoint(x:121.48356,y:31.24484),CGPoint(x:121.48158,y:31.24463),CGPoint(x:121.48136,y:31.24541),CGPoint(x:121.48127,y:31.24538),CGPoint(x:121.48114,y:31.24634),CGPoint(x:121.48054,y:31.24607),CGPoint(x:121.47973,y:31.24556),CGPoint(x:121.47819,y:31.24412),CGPoint(x:121.47784,y:31.24504)], stops: [CGPoint(x:121.48476,y:31.24326),CGPoint(x:121.4837,y:31.2436),CGPoint(x:121.477579,y:31.244987)]),
        ],
        "hk": [
            "hk-a": (path: [CGPoint(x:114.16015,y:22.28187),CGPoint(x:114.15991,y:22.28193),CGPoint(x:114.15981,y:22.2816),CGPoint(x:114.15967,y:22.2816),CGPoint(x:114.15963,y:22.28147),CGPoint(x:114.15799,y:22.28189),CGPoint(x:114.15784,y:22.2818),CGPoint(x:114.15636,y:22.28367),CGPoint(x:114.1559,y:22.28413),CGPoint(x:114.15557,y:22.2839),CGPoint(x:114.15545,y:22.28405),CGPoint(x:114.15557,y:22.2839),CGPoint(x:114.15515,y:22.2836),CGPoint(x:114.15552,y:22.28313),CGPoint(x:114.15464,y:22.282),CGPoint(x:114.15452,y:22.28186),CGPoint(x:114.15444,y:22.28188),CGPoint(x:114.15429,y:22.28134),CGPoint(x:114.15402,y:22.28144),CGPoint(x:114.15391,y:22.28118),CGPoint(x:114.154,y:22.28114)], stops: [CGPoint(x:114.160117,y:22.281775),CGPoint(x:114.155419,y:22.284027),CGPoint(x:114.154009,y:22.281156)]),
            "hk-b": (path: [CGPoint(x:114.17165,y:22.27465),CGPoint(x:114.1718,y:22.27458),CGPoint(x:114.17191,y:22.27478),CGPoint(x:114.17181,y:22.27484),CGPoint(x:114.1719,y:22.27498),CGPoint(x:114.17198,y:22.27493),CGPoint(x:114.17253,y:22.27599),CGPoint(x:114.17249,y:22.27641),CGPoint(x:114.17487,y:22.27667),CGPoint(x:114.17496,y:22.27661),CGPoint(x:114.17503,y:22.27669),CGPoint(x:114.17543,y:22.27673),CGPoint(x:114.17542,y:22.27683),CGPoint(x:114.17644,y:22.27693),CGPoint(x:114.17763,y:22.27741),CGPoint(x:114.17829,y:22.27783),CGPoint(x:114.17893,y:22.27786),CGPoint(x:114.18061,y:22.27832),CGPoint(x:114.18063,y:22.2784),CGPoint(x:114.18102,y:22.27839),CGPoint(x:114.18103,y:22.27853),CGPoint(x:114.18161,y:22.27845),CGPoint(x:114.18182,y:22.27853),CGPoint(x:114.18202,y:22.27833),CGPoint(x:114.18241,y:22.27838),CGPoint(x:114.18247,y:22.27875),CGPoint(x:114.18279,y:22.27889),CGPoint(x:114.18294,y:22.27886),CGPoint(x:114.18303,y:22.27894),CGPoint(x:114.18299,y:22.27903),CGPoint(x:114.18351,y:22.2792),CGPoint(x:114.18335,y:22.2797),CGPoint(x:114.18377,y:22.27978)], stops: [CGPoint(x:114.171643,y:22.27463),CGPoint(x:114.172418,y:22.275775),CGPoint(x:114.182106,y:22.278358),CGPoint(x:114.183765,y:22.279806)]),
            "hk-c": (path: [CGPoint(x:114.15452,y:22.30125),CGPoint(x:114.15475,y:22.30121),CGPoint(x:114.15623,y:22.30095),CGPoint(x:114.15666,y:22.30071),CGPoint(x:114.15806,y:22.30145),CGPoint(x:114.15849,y:22.3017),CGPoint(x:114.15928,y:22.30228),CGPoint(x:114.15953,y:22.30264),CGPoint(x:114.16035,y:22.30235),CGPoint(x:114.16339,y:22.3026),CGPoint(x:114.16372,y:22.30302),CGPoint(x:114.16469,y:22.30284),CGPoint(x:114.16485,y:22.30279),CGPoint(x:114.16498,y:22.30277),CGPoint(x:114.16574,y:22.30271),CGPoint(x:114.1662,y:22.30251),CGPoint(x:114.16708,y:22.30253),CGPoint(x:114.16747,y:22.30203),CGPoint(x:114.16781,y:22.30185),CGPoint(x:114.16804,y:22.30042),CGPoint(x:114.16763,y:22.30028),CGPoint(x:114.16781,y:22.3001),CGPoint(x:114.1678,y:22.30011),CGPoint(x:114.16771,y:22.29996),CGPoint(x:114.16784,y:22.30012),CGPoint(x:114.16781,y:22.3001),CGPoint(x:114.16763,y:22.30028),CGPoint(x:114.16804,y:22.30042),CGPoint(x:114.16825,y:22.30023),CGPoint(x:114.16826,y:22.29548),CGPoint(x:114.16807,y:22.29552),CGPoint(x:114.16758,y:22.29535)], stops: [CGPoint(x:114.154556,y:22.301195),CGPoint(x:114.167708,y:22.299968),CGPoint(x:114.167605,y:22.295224)]),
            "hk-d": (path: [CGPoint(x:114.17179,y:22.295),CGPoint(x:114.1719,y:22.29501),CGPoint(x:114.17191,y:22.29485),CGPoint(x:114.17223,y:22.29489),CGPoint(x:114.17213,y:22.29629),CGPoint(x:114.1722,y:22.29649),CGPoint(x:114.17236,y:22.29649),CGPoint(x:114.17232,y:22.29702),CGPoint(x:114.17296,y:22.29708),CGPoint(x:114.17293,y:22.29764),CGPoint(x:114.17304,y:22.29773),CGPoint(x:114.17324,y:22.29754),CGPoint(x:114.1735,y:22.29781),CGPoint(x:114.17364,y:22.29769),CGPoint(x:114.1735,y:22.29781),CGPoint(x:114.17324,y:22.29754),CGPoint(x:114.17304,y:22.29773),CGPoint(x:114.17299,y:22.29764),CGPoint(x:114.17228,y:22.29761),CGPoint(x:114.17211,y:22.30049),CGPoint(x:114.17465,y:22.30097),CGPoint(x:114.17504,y:22.30118),CGPoint(x:114.17615,y:22.30079),CGPoint(x:114.17608,y:22.30058),CGPoint(x:114.17599,y:22.30054),CGPoint(x:114.17604,y:22.30041),CGPoint(x:114.17581,y:22.29961),CGPoint(x:114.17565,y:22.29955),CGPoint(x:114.17577,y:22.29939),CGPoint(x:114.17635,y:22.29934),CGPoint(x:114.17655,y:22.29912)], stops: [CGPoint(x:114.171788,y:22.295066),CGPoint(x:114.173593,y:22.297641),CGPoint(x:114.172583,y:22.30088),CGPoint(x:114.176489,y:22.299077)]),
        ],
        "mo": [
            "mo-c": (path: [CGPoint(x:113.55338,y:22.14798),CGPoint(x:113.55378,y:22.14734),CGPoint(x:113.55261,y:22.1465),CGPoint(x:113.55284,y:22.14621),CGPoint(x:113.55403,y:22.1461),CGPoint(x:113.55553,y:22.14598),CGPoint(x:113.55604,y:22.14545),CGPoint(x:113.55721,y:22.14282),CGPoint(x:113.55771,y:22.14218),CGPoint(x:113.55775,y:22.14063),CGPoint(x:113.55948,y:22.14022),CGPoint(x:113.55997,y:22.13994),CGPoint(x:113.55993,y:22.14032),CGPoint(x:113.55997,y:22.13994),CGPoint(x:113.5603,y:22.13941),CGPoint(x:113.56063,y:22.13949),CGPoint(x:113.56206,y:22.13964),CGPoint(x:113.56277,y:22.13967),CGPoint(x:113.56272,y:22.14059),CGPoint(x:113.56285,y:22.14127),CGPoint(x:113.56318,y:22.14148),CGPoint(x:113.5634,y:22.14222),CGPoint(x:113.56328,y:22.14272),CGPoint(x:113.56262,y:22.1428),CGPoint(x:113.56238,y:22.14306),CGPoint(x:113.5623,y:22.14362),CGPoint(x:113.56243,y:22.14416),CGPoint(x:113.5633,y:22.14423),CGPoint(x:113.56022,y:22.14449),CGPoint(x:113.55981,y:22.14475),CGPoint(x:113.56033,y:22.14655)], stops: [CGPoint(x:113.553795,y:22.148483),CGPoint(x:113.554569,y:22.147445),CGPoint(x:113.560719,y:22.141021),CGPoint(x:113.561681,y:22.143631),CGPoint(x:113.560165,y:22.146716)]),
            "mo-d": (path: [CGPoint(x:113.56639,y:22.14827),CGPoint(x:113.56723,y:22.14825),CGPoint(x:113.56768,y:22.14806),CGPoint(x:113.56794,y:22.14784),CGPoint(x:113.56884,y:22.14779),CGPoint(x:113.56883,y:22.14769),CGPoint(x:113.56905,y:22.14761),CGPoint(x:113.56912,y:22.14694),CGPoint(x:113.56901,y:22.14699),CGPoint(x:113.56892,y:22.14689),CGPoint(x:113.56892,y:22.14609),CGPoint(x:113.56856,y:22.14573),CGPoint(x:113.56835,y:22.14519),CGPoint(x:113.56848,y:22.14425),CGPoint(x:113.56877,y:22.14397),CGPoint(x:113.56864,y:22.14314),CGPoint(x:113.56883,y:22.14312),CGPoint(x:113.56881,y:22.14299),CGPoint(x:113.56893,y:22.14298),CGPoint(x:113.56887,y:22.14251),CGPoint(x:113.57194,y:22.1425),CGPoint(x:113.57219,y:22.1424),CGPoint(x:113.57219,y:22.14224),CGPoint(x:113.57233,y:22.14224),CGPoint(x:113.57235,y:22.14189),CGPoint(x:113.57266,y:22.14107),CGPoint(x:113.57249,y:22.14019),CGPoint(x:113.57254,y:22.14003),CGPoint(x:113.5727,y:22.14003)], stops: [CGPoint(x:113.566413,y:22.149179),CGPoint(x:113.568009,y:22.14588),CGPoint(x:113.573313,y:22.140326)]),
            "mo-e": (path: [CGPoint(x:113.53995,y:22.19387),CGPoint(x:113.54055,y:22.19442),CGPoint(x:113.54051,y:22.19457),CGPoint(x:113.54094,y:22.19467),CGPoint(x:113.54148,y:22.19445),CGPoint(x:113.54201,y:22.19448),CGPoint(x:113.54289,y:22.19461),CGPoint(x:113.5441,y:22.19495),CGPoint(x:113.54442,y:22.1951),CGPoint(x:113.54471,y:22.19493),CGPoint(x:113.5453,y:22.19582),CGPoint(x:113.54664,y:22.19751),CGPoint(x:113.54679,y:22.1974),CGPoint(x:113.5469,y:22.19755),CGPoint(x:113.54681,y:22.19764),CGPoint(x:113.54717,y:22.1981),CGPoint(x:113.54681,y:22.19764),CGPoint(x:113.5469,y:22.19755),CGPoint(x:113.54684,y:22.19747),CGPoint(x:113.547,y:22.19736),CGPoint(x:113.54695,y:22.1973),CGPoint(x:113.54757,y:22.19691),CGPoint(x:113.54754,y:22.19685),CGPoint(x:113.5476,y:22.19689),CGPoint(x:113.54749,y:22.19675),CGPoint(x:113.54839,y:22.19588),CGPoint(x:113.54834,y:22.19584),CGPoint(x:113.54873,y:22.19553),CGPoint(x:113.54903,y:22.19541),CGPoint(x:113.54911,y:22.19503),CGPoint(x:113.54923,y:22.195),CGPoint(x:113.54908,y:22.19491),CGPoint(x:113.54901,y:22.19462),CGPoint(x:113.54889,y:22.19454),CGPoint(x:113.54954,y:22.19365),CGPoint(x:113.5498,y:22.19386),CGPoint(x:113.55048,y:22.1923),CGPoint(x:113.55087,y:22.19235),CGPoint(x:113.55158,y:22.19262),CGPoint(x:113.55188,y:22.19208),CGPoint(x:113.5529,y:22.19251),CGPoint(x:113.55308,y:22.19236),CGPoint(x:113.55315,y:22.19239),CGPoint(x:113.55335,y:22.19266)], stops: [CGPoint(x:113.53999,y:22.193827),CGPoint(x:113.547134,y:22.198116),CGPoint(x:113.553599,y:22.192503)]),
        ],
        "bj": [
            "bj-c": (path: [CGPoint(x:116.44639,y:39.93324),CGPoint(x:116.44639,y:39.93451),CGPoint(x:116.44791,y:39.93451),CGPoint(x:116.44795,y:39.93657),CGPoint(x:116.44819,y:39.93657),CGPoint(x:116.44822,y:39.93743),CGPoint(x:116.4493,y:39.93743),CGPoint(x:116.4493,y:39.94565),CGPoint(x:116.45167,y:39.94608)], stops: [CGPoint(x:116.446777,y:39.933242),CGPoint(x:116.4483,y:39.93713),CGPoint(x:116.45157,y:39.94647)]),
        ],
        "sz": [
            "sz-b": (path: [CGPoint(x:114.04963,y:22.5367),CGPoint(x:114.04958,y:22.53713),CGPoint(x:114.04977,y:22.53732),CGPoint(x:114.05134,y:22.53735),CGPoint(x:114.05134,y:22.53751),CGPoint(x:114.05261,y:22.53753),CGPoint(x:114.05261,y:22.53765),CGPoint(x:114.05317,y:22.53766),CGPoint(x:114.05324,y:22.53772),CGPoint(x:114.05346,y:22.53772),CGPoint(x:114.05348,y:22.53767),CGPoint(x:114.05769,y:22.53769),CGPoint(x:114.05784,y:22.53785),CGPoint(x:114.05783,y:22.53929),CGPoint(x:114.05775,y:22.53937),CGPoint(x:114.05784,y:22.5395),CGPoint(x:114.06017,y:22.53957),CGPoint(x:114.06016,y:22.5397),CGPoint(x:114.06045,y:22.53971),CGPoint(x:114.06044,y:22.54031)], stops: [CGPoint(x:114.048865,y:22.536388),CGPoint(x:114.059962,y:22.540302)]),
            "sz-d": (path: [CGPoint(x:113.88321,y:22.55499),CGPoint(x:113.88303,y:22.55484),CGPoint(x:113.8825,y:22.55547),CGPoint(x:113.88169,y:22.5556),CGPoint(x:113.88096,y:22.556),CGPoint(x:113.88103,y:22.55611),CGPoint(x:113.88067,y:22.55646),CGPoint(x:113.8819,y:22.55752),CGPoint(x:113.88192,y:22.55773),CGPoint(x:113.87918,y:22.56045),CGPoint(x:113.87909,y:22.56045),CGPoint(x:113.8791,y:22.56057),CGPoint(x:113.87929,y:22.56073),CGPoint(x:113.87899,y:22.56101),CGPoint(x:113.879,y:22.56116),CGPoint(x:113.87892,y:22.56116),CGPoint(x:113.87684,y:22.56314),CGPoint(x:113.87684,y:22.56322),CGPoint(x:113.87668,y:22.56321),CGPoint(x:113.87644,y:22.56345),CGPoint(x:113.87644,y:22.56358),CGPoint(x:113.8763,y:22.56361),CGPoint(x:113.87529,y:22.56446),CGPoint(x:113.8744,y:22.56521),CGPoint(x:113.87436,y:22.56532),CGPoint(x:113.87425,y:22.56531),CGPoint(x:113.87408,y:22.56544),CGPoint(x:113.87408,y:22.56552),CGPoint(x:113.87071,y:22.56813),CGPoint(x:113.87069,y:22.56827),CGPoint(x:113.87059,y:22.56828),CGPoint(x:113.86882,y:22.56963),CGPoint(x:113.8665,y:22.57153)], stops: [CGPoint(x:113.883461,y:22.555341),CGPoint(x:113.86701,y:22.572047)]),
        ],
        "gz": [
            "gz-c": (path: [CGPoint(x:113.32715,y:23.1363),CGPoint(x:113.32814,y:23.13636),CGPoint(x:113.32831,y:23.13698),CGPoint(x:113.32846,y:23.13649),CGPoint(x:113.32832,y:23.13618),CGPoint(x:113.32853,y:23.13605),CGPoint(x:113.32854,y:23.13559),CGPoint(x:113.32839,y:23.13552),CGPoint(x:113.32855,y:23.13524),CGPoint(x:113.32842,y:23.13443),CGPoint(x:113.32829,y:23.13429),CGPoint(x:113.32834,y:23.13389),CGPoint(x:113.32794,y:23.13102),CGPoint(x:113.32766,y:23.12995),CGPoint(x:113.32781,y:23.12975),CGPoint(x:113.32792,y:23.12974),CGPoint(x:113.32793,y:23.12983),CGPoint(x:113.32785,y:23.12983),CGPoint(x:113.32779,y:23.12888),CGPoint(x:113.32766,y:23.12888),CGPoint(x:113.32784,y:23.12578),CGPoint(x:113.32768,y:23.12563),CGPoint(x:113.32766,y:23.12514),CGPoint(x:113.32789,y:23.12497),CGPoint(x:113.32792,y:23.12396),CGPoint(x:113.3278,y:23.12299),CGPoint(x:113.32788,y:23.12283),CGPoint(x:113.32792,y:23.12173),CGPoint(x:113.32789,y:23.12161),CGPoint(x:113.3277,y:23.12145),CGPoint(x:113.32787,y:23.12128),CGPoint(x:113.32787,y:23.12073),CGPoint(x:113.32778,y:23.12065),CGPoint(x:113.32793,y:23.1204),CGPoint(x:113.32797,y:23.11957),CGPoint(x:113.3278,y:23.11945),CGPoint(x:113.32779,y:23.11925),CGPoint(x:113.32798,y:23.11912),CGPoint(x:113.32802,y:23.11786),CGPoint(x:113.32813,y:23.11772),CGPoint(x:113.32814,y:23.11714),CGPoint(x:113.32805,y:23.11714),CGPoint(x:113.32806,y:23.11651),CGPoint(x:113.32798,y:23.11641),CGPoint(x:113.32753,y:23.11641),CGPoint(x:113.32726,y:23.11655)], stops: [CGPoint(x:113.327121,y:23.136919),CGPoint(x:113.327373,y:23.116841)]),
        ],
        "cd": [
            "cd-f": (path: [CGPoint(x:104.11292,y:30.63304),CGPoint(x:104.11338,y:30.63266),CGPoint(x:104.11351,y:30.63278),CGPoint(x:104.11464,y:30.63473),CGPoint(x:104.11254,y:30.6358),CGPoint(x:104.10543,y:30.64218),CGPoint(x:104.10683,y:30.64432),CGPoint(x:104.10707,y:30.6446),CGPoint(x:104.10764,y:30.64481),CGPoint(x:104.108,y:30.64512),CGPoint(x:104.10802,y:30.6454),CGPoint(x:104.10827,y:30.64576),CGPoint(x:104.1084,y:30.64576),CGPoint(x:104.10854,y:30.64606),CGPoint(x:104.10855,y:30.64638),CGPoint(x:104.10844,y:30.64677),CGPoint(x:104.10853,y:30.64713),CGPoint(x:104.11103,y:30.65118),CGPoint(x:104.11224,y:30.65335),CGPoint(x:104.11238,y:30.65379),CGPoint(x:104.11246,y:30.65411),CGPoint(x:104.11257,y:30.6597),CGPoint(x:104.11251,y:30.66157),CGPoint(x:104.11202,y:30.66303),CGPoint(x:104.11128,y:30.6648),CGPoint(x:104.11141,y:30.66484),CGPoint(x:104.1108,y:30.6663),CGPoint(x:104.11156,y:30.66654),CGPoint(x:104.11173,y:30.66666),CGPoint(x:104.11246,y:30.66759),CGPoint(x:104.11178,y:30.66795),CGPoint(x:104.11216,y:30.6685),CGPoint(x:104.11229,y:30.66882),CGPoint(x:104.11235,y:30.66925),CGPoint(x:104.11224,y:30.66923),CGPoint(x:104.11204,y:30.66894)], stops: [CGPoint(x:104.112569,y:30.63273),CGPoint(x:104.108961,y:30.637999),CGPoint(x:104.1118,y:30.669)]),
        ],
        "qd": [
            "qd-b": (path: [CGPoint(x:120.323,y:36.06504),CGPoint(x:120.32266,y:36.06566),CGPoint(x:120.32235,y:36.06582),CGPoint(x:120.31975,y:36.06867),CGPoint(x:120.31869,y:36.06886),CGPoint(x:120.31554,y:36.06699),CGPoint(x:120.31592,y:36.06775),CGPoint(x:120.31592,y:36.06775),CGPoint(x:120.31506,y:36.06794),CGPoint(x:120.31449,y:36.06777),CGPoint(x:120.31113,y:36.06759),CGPoint(x:120.30978,y:36.06781),CGPoint(x:120.3093,y:36.0665),CGPoint(x:120.30987,y:36.06618),CGPoint(x:120.31374,y:36.0656),CGPoint(x:120.31409,y:36.0628),CGPoint(x:120.31451,y:36.06204),CGPoint(x:120.31482,y:36.06204),CGPoint(x:120.31525,y:36.06202),CGPoint(x:120.31883,y:36.06158),CGPoint(x:120.3215,y:36.06079),CGPoint(x:120.32203,y:36.06025),CGPoint(x:120.32225,y:36.0593),CGPoint(x:120.32274,y:36.0584),CGPoint(x:120.32356,y:36.05788),CGPoint(x:120.32513,y:36.05779),CGPoint(x:120.32598,y:36.05487),CGPoint(x:120.32666,y:36.05471),CGPoint(x:120.32709,y:36.05456),CGPoint(x:120.32687,y:36.05423),CGPoint(x:120.32539,y:36.05376),CGPoint(x:120.32492,y:36.05331)], stops: [CGPoint(x:120.32312,y:36.06503),CGPoint(x:120.31565,y:36.06801),CGPoint(x:120.30939,y:36.06701),CGPoint(x:120.32492,y:36.05331)]),
            "qd-c": (path: [CGPoint(x:120.37172,y:36.06701),CGPoint(x:120.37155,y:36.06807),CGPoint(x:120.37181,y:36.06807),CGPoint(x:120.37292,y:36.06833),CGPoint(x:120.37458,y:36.06563),CGPoint(x:120.37307,y:36.06514),CGPoint(x:120.37184,y:36.06444),CGPoint(x:120.37278,y:36.06326),CGPoint(x:120.37119,y:36.06239),CGPoint(x:120.37126,y:36.0623),CGPoint(x:120.37015,y:36.06173),CGPoint(x:120.36888,y:36.0606),CGPoint(x:120.36643,y:36.05866),CGPoint(x:120.3641,y:36.05723),CGPoint(x:120.3643,y:36.05701),CGPoint(x:120.36341,y:36.05648),CGPoint(x:120.36323,y:36.05669),CGPoint(x:120.36115,y:36.0554),CGPoint(x:120.36164,y:36.05488),CGPoint(x:120.35865,y:36.05207),CGPoint(x:120.3578,y:36.05276),CGPoint(x:120.35592,y:36.05097),CGPoint(x:120.35556,y:36.0508),CGPoint(x:120.35582,y:36.0505)], stops: [CGPoint(x:120.37237,y:36.06707),CGPoint(x:120.3735,y:36.0662),CGPoint(x:120.364257,y:36.056569),CGPoint(x:120.359,y:36.0525),CGPoint(x:120.3572,y:36.0524),CGPoint(x:120.356,y:36.0506)]),
        ],
        "tj": [
            "tj-a": (path: [CGPoint(x:117.19378,y:39.1263),CGPoint(x:117.19519,y:39.12581),CGPoint(x:117.19038,y:39.12009),CGPoint(x:117.19273,y:39.11922),CGPoint(x:117.19259,y:39.11906),CGPoint(x:117.19234,y:39.1191),CGPoint(x:117.19128,y:39.11783),CGPoint(x:117.18939,y:39.11832),CGPoint(x:117.18922,y:39.118),CGPoint(x:117.18858,y:39.11812),CGPoint(x:117.18789,y:39.11732),CGPoint(x:117.18771,y:39.11739),CGPoint(x:117.18746,y:39.11712),CGPoint(x:117.18771,y:39.11739),CGPoint(x:117.18789,y:39.11732),CGPoint(x:117.18858,y:39.11812),CGPoint(x:117.18922,y:39.118),CGPoint(x:117.18939,y:39.11832),CGPoint(x:117.18892,y:39.1185),CGPoint(x:117.19038,y:39.12009),CGPoint(x:117.19594,y:39.12666),CGPoint(x:117.19486,y:39.12728),CGPoint(x:117.19551,y:39.12795),CGPoint(x:117.19552,y:39.12807),CGPoint(x:117.19455,y:39.12807),CGPoint(x:117.1936,y:39.12793),CGPoint(x:117.19379,y:39.12818),CGPoint(x:117.19364,y:39.12832),CGPoint(x:117.19298,y:39.12802),CGPoint(x:117.19247,y:39.1279),CGPoint(x:117.19171,y:39.12791),CGPoint(x:117.19116,y:39.12806)], stops: [CGPoint(x:117.194,y:39.12673),CGPoint(x:117.191946,y:39.119142),CGPoint(x:117.18761,y:39.11704),CGPoint(x:117.19133,y:39.12834)]),
            "tj-b": (path: [CGPoint(x:117.19863,y:39.11151),CGPoint(x:117.19869,y:39.11152),CGPoint(x:117.19855,y:39.11201),CGPoint(x:117.19772,y:39.11411),CGPoint(x:117.19709,y:39.11467),CGPoint(x:117.19693,y:39.11645),CGPoint(x:117.19677,y:39.11646),CGPoint(x:117.19666,y:39.11691),CGPoint(x:117.19584,y:39.11694),CGPoint(x:117.19441,y:39.11715),CGPoint(x:117.19207,y:39.11762),CGPoint(x:117.19192,y:39.11775),CGPoint(x:117.19176,y:39.11771),CGPoint(x:117.19146,y:39.11784),CGPoint(x:117.19128,y:39.11783),CGPoint(x:117.19226,y:39.11899),CGPoint(x:117.19128,y:39.11783),CGPoint(x:117.19146,y:39.11784),CGPoint(x:117.19176,y:39.11771),CGPoint(x:117.19192,y:39.11775),CGPoint(x:117.19207,y:39.11762),CGPoint(x:117.19276,y:39.11747),CGPoint(x:117.19584,y:39.11694),CGPoint(x:117.19705,y:39.11694),CGPoint(x:117.19815,y:39.11685),CGPoint(x:117.19854,y:39.11693),CGPoint(x:117.19881,y:39.11689),CGPoint(x:117.19899,y:39.11705),CGPoint(x:117.20084,y:39.11769),CGPoint(x:117.20661,y:39.11957),CGPoint(x:117.20724,y:39.11992),CGPoint(x:117.20762,y:39.11971),CGPoint(x:117.20778,y:39.11946),CGPoint(x:117.20815,y:39.11967),CGPoint(x:117.20829,y:39.11953),CGPoint(x:117.20901,y:39.11991)], stops: [CGPoint(x:117.19869,y:39.11132),CGPoint(x:117.191946,y:39.119142),CGPoint(x:117.20878,y:39.12018)]),
            "tj-c": (path: [CGPoint(x:117.19378,y:39.1263),CGPoint(x:117.19077,y:39.12723),CGPoint(x:117.19125,y:39.12785),CGPoint(x:117.19216,y:39.12772),CGPoint(x:117.19302,y:39.12783),CGPoint(x:117.19366,y:39.12796),CGPoint(x:117.19379,y:39.12815),CGPoint(x:117.19374,y:39.12829),CGPoint(x:117.19356,y:39.12831),CGPoint(x:117.19282,y:39.12797),CGPoint(x:117.19222,y:39.12787),CGPoint(x:117.19154,y:39.12794),CGPoint(x:117.19094,y:39.12815),CGPoint(x:117.19032,y:39.12868),CGPoint(x:117.18955,y:39.13009),CGPoint(x:117.18894,y:39.13086),CGPoint(x:117.18824,y:39.13027),CGPoint(x:117.18798,y:39.13044),CGPoint(x:117.18694,y:39.13157),CGPoint(x:117.18945,y:39.13276),CGPoint(x:117.19037,y:39.13407),CGPoint(x:117.19215,y:39.13348),CGPoint(x:117.19219,y:39.13331),CGPoint(x:117.19232,y:39.13325),CGPoint(x:117.19151,y:39.13121),CGPoint(x:117.19385,y:39.13061),CGPoint(x:117.19383,y:39.1305),CGPoint(x:117.19426,y:39.13038),CGPoint(x:117.19517,y:39.13027),CGPoint(x:117.19593,y:39.13039),CGPoint(x:117.19681,y:39.13066),CGPoint(x:117.19784,y:39.1311),CGPoint(x:117.19963,y:39.13204),CGPoint(x:117.20036,y:39.13125),CGPoint(x:117.20119,y:39.13153),CGPoint(x:117.20303,y:39.13182)], stops: [CGPoint(x:117.194,y:39.12673),CGPoint(x:117.19133,y:39.12834),CGPoint(x:117.19236,y:39.13343),CGPoint(x:117.20301,y:39.13193)]),
        ],
        "xa": [
            "xa-a": (path: [CGPoint(x:108.94413,y:34.24987),CGPoint(x:108.94249,y:34.24988),CGPoint(x:108.94255,y:34.25017),CGPoint(x:108.94269,y:34.25032),CGPoint(x:108.94234,y:34.25027),CGPoint(x:108.94188,y:34.25034),CGPoint(x:108.94152,y:34.25068),CGPoint(x:108.94151,y:34.25382),CGPoint(x:108.94158,y:34.25405),CGPoint(x:108.9415,y:34.25413),CGPoint(x:108.94151,y:34.25453),CGPoint(x:108.94035,y:34.25445),CGPoint(x:108.94027,y:34.25436),CGPoint(x:108.93935,y:34.25405),CGPoint(x:108.93837,y:34.25402),CGPoint(x:108.93935,y:34.25405),CGPoint(x:108.94027,y:34.25436),CGPoint(x:108.94035,y:34.25445),CGPoint(x:108.93944,y:34.25454),CGPoint(x:108.93926,y:34.25468),CGPoint(x:108.9393,y:34.25533),CGPoint(x:108.93926,y:34.25468),CGPoint(x:108.93944,y:34.25454),CGPoint(x:108.94035,y:34.25445),CGPoint(x:108.94208,y:34.25453),CGPoint(x:108.94218,y:34.25474),CGPoint(x:108.94218,y:34.25585),CGPoint(x:108.94152,y:34.25586)], stops: [CGPoint(x:108.94413,y:34.24927),CGPoint(x:108.93837,y:34.25402),CGPoint(x:108.9393,y:34.25533),CGPoint(x:108.94152,y:34.2556)]),
            "xa-b": (path: [CGPoint(x:108.94152,y:34.25586),CGPoint(x:108.94218,y:34.25585),CGPoint(x:108.94218,y:34.25474),CGPoint(x:108.94208,y:34.25453),CGPoint(x:108.94035,y:34.25445),CGPoint(x:108.94027,y:34.25436),CGPoint(x:108.93935,y:34.25405),CGPoint(x:108.93837,y:34.25402),CGPoint(x:108.93935,y:34.25405),CGPoint(x:108.94027,y:34.25436),CGPoint(x:108.94035,y:34.25445),CGPoint(x:108.93944,y:34.25454),CGPoint(x:108.93926,y:34.25468),CGPoint(x:108.93934,y:34.2561),CGPoint(x:108.93911,y:34.25646),CGPoint(x:108.93902,y:34.25705),CGPoint(x:108.94206,y:34.25706),CGPoint(x:108.94205,y:34.25771),CGPoint(x:108.94249,y:34.25771),CGPoint(x:108.94249,y:34.2576),CGPoint(x:108.94275,y:34.2576),CGPoint(x:108.94275,y:34.25769),CGPoint(x:108.94543,y:34.25752),CGPoint(x:108.94542,y:34.2595),CGPoint(x:108.94556,y:34.2595),CGPoint(x:108.94557,y:34.2609),CGPoint(x:108.94731,y:34.2609),CGPoint(x:108.94731,y:34.26105),CGPoint(x:108.94746,y:34.26098),CGPoint(x:108.94926,y:34.26101),CGPoint(x:108.94929,y:34.26229),CGPoint(x:108.94861,y:34.2623),CGPoint(x:108.94929,y:34.26229),CGPoint(x:108.94931,y:34.26328),CGPoint(x:108.94966,y:34.26332),CGPoint(x:108.94967,y:34.26498),CGPoint(x:108.95038,y:34.26511),CGPoint(x:108.95117,y:34.26576),CGPoint(x:108.95598,y:34.26574),CGPoint(x:108.95598,y:34.26604),CGPoint(x:108.9572,y:34.26603),CGPoint(x:108.95412,y:34.26604),CGPoint(x:108.95412,y:34.26632),CGPoint(x:108.95481,y:34.2668),CGPoint(x:108.9551,y:34.2668),CGPoint(x:108.9551,y:34.26664)], stops: [CGPoint(x:108.94152,y:34.2556),CGPoint(x:108.93837,y:34.25402),CGPoint(x:108.9393,y:34.25533),CGPoint(x:108.94861,y:34.26229),CGPoint(x:108.95721,y:34.26671),CGPoint(x:108.955,y:34.26642)]),
            "xa-c": (path: [CGPoint(x:108.94695,y:34.19966),CGPoint(x:108.94884,y:34.19965),CGPoint(x:108.9488,y:34.19682),CGPoint(x:108.94932,y:34.1968),CGPoint(x:108.94931,y:34.1959),CGPoint(x:108.94873,y:34.1959),CGPoint(x:108.94873,y:34.19547),CGPoint(x:108.94478,y:34.19548),CGPoint(x:108.94283,y:34.1953),CGPoint(x:108.94341,y:34.19766)], stops: [CGPoint(x:108.94697,y:34.2009),CGPoint(x:108.94981,y:34.19633),CGPoint(x:108.94459,y:34.19761)]),
        ],
    ]
}

private struct L19KnitFlip: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var open = false

    func body(content: Content) -> some View {
        content
            .rotation3DEffect(.degrees(open || reduceMotion ? 0 : -90), axis: (x: 1, y: 0, z: 0), anchor: .bottom, perspective: 0.6)
            .opacity(open || reduceMotion ? 1 : 0)
            .onAppear {
                withAnimation(reduceMotion ? nil : CheinMotion.push) { open = true }
            }
    }
}

struct L19SealHold: View {
    let title: String
    let hint: String
    var enabled: Bool = true
    let release: () -> Void
    let stamp: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var holding = false
    @State private var progress: CGFloat = 0
    @State private var task: Task<Void, Never>?

    var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 4)) : AnyLayout(HStackLayout(spacing: 6))
        return layout {
            if lang == .zh {
                Text(title)
                    .font(.chein(.body, weight: .semibold))
            }
            HStack(spacing: 5) {
                Circle().strokeBorder(lineWidth: 2).frame(width: 18, height: 18).opacity(0.75)
                Text(hint)
                    .font(.chein(.footnote, weight: .semibold))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .opacity(0.85)
        }
        .foregroundStyle(L19XmasInk.bg)
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
        .background(L19XmasInk.cream, in: Capsule())
        .overlay(Capsule().strokeBorder(L19XmasInk.knitRed.opacity(0.6), lineWidth: 2))
        .overlay {
            Capsule()
                .trim(from: 0, to: progress)
                .stroke(CheinColor.sealInk, lineWidth: CheinSpace.side / 8)
        }
        .scaleEffect(holding ? 0.97 : 1)
        .opacity(enabled ? 1 : 0.35)
        .animation(CheinMotion.press, value: holding)
        .contentShape(Capsule())
        .gesture(hold)
        .accessibilityElement(children: .ignore)
        .accessibilityAction { if enabled && task == nil { stamp() } }
        .accessibilityLabel(Text("\(title)，\(hint)"))
        .accessibilityAddTraits(.isButton)
    }

    private var hold: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { _ in
                guard enabled, task == nil else { return }
                holding = true
                progress = 0
                task = Task { @MainActor in
                    let steps = 12
                    let slice = 600_000_000 / UInt64(steps)
                    for step in 1...steps {
                        try? await Task.sleep(nanoseconds: slice)
                        if Task.isCancelled { return }
                        progress = CGFloat(step) / CGFloat(steps)
                    }
                    holding = false
                    task = nil
                    stamp()
                    progress = 0
                }
            }
            .onEnded { _ in
                let running = task
                task?.cancel()
                task = nil
                let finished = progress >= 1
                holding = false
                if !finished, running != nil {
                    withAnimation(reduceMotion ? nil : CheinMotion.press) { progress = 0 }
                    release()
                }
            }
    }
}

struct L19SealCeremony: View {
    let subtitle: String
    let onDone: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.cheinLang) private var lang
    @State private var landed = false
    @State private var flown = false
    @State private var heavy = 0

    var body: some View {
        ZStack {
            CheinColor.ground.opacity(landed ? 0.62 : 0).ignoresSafeArea()
            VStack(spacing: CheinSpace.side) {
                ZStack {
                    CheinRadius.continuous(CheinRadius.l)
                        .fill(CheinColor.primaryFill)
                        .frame(width: CheinSpace.rowHeight * 3, height: CheinSpace.rowHeight * 3)
                        .rotationEffect(.degrees(-3))
                        .opacity(landed ? 1 : 0)
                    CheinRadius.continuous(CheinRadius.card)
                        .fill(CheinColor.sealInk)
                        .frame(width: CheinSpace.rowHeight * 2 + CheinSpace.side, height: CheinSpace.rowHeight * 2 + CheinSpace.side)
                    Text("樹")
                        .font(.chein(.largeTitle, weight: .bold))
                        .foregroundStyle(CheinColor.primaryFill)
                    VStack {
                        Spacer()
                        Text(CheinCopy(zh: "圣诞", en: "Christmas").text(lang))
                            .font(.chein(.caption, weight: .bold))
                            .foregroundStyle(CheinColor.primaryFill)
                    }
                    .padding(.bottom, CheinSpace.side)
                    .frame(width: CheinSpace.rowHeight * 2, height: CheinSpace.rowHeight * 2)
                }
                .scaleEffect(flown ? 0.16 : (landed ? 1 : 1.4))
                .rotationEffect(.degrees(landed ? -2 : -8))
                .opacity(flown ? 0 : (landed ? 1 : 0))
                L19Text(text: CheinCopy(zh: "到站，盖印", en: "Arrive and stamp").text(lang), style: .title3, weight: .bold, color: CheinColor.primaryFill, align: .center)
                    .opacity(landed && !flown ? 1 : 0)
                L19Text(text: subtitle, style: .footnote, color: CheinColor.primaryFill.opacity(0.75), align: .center)
                    .opacity(landed && !flown ? 1 : 0)
            }
            .padding(CheinSpace.side)
        }
        .cheinHaptic(.heavy, trigger: heavy)
        .onAppear {
            withAnimation(reduceMotion ? nil : CheinMotion.pop) { landed = true }
            heavy += 1
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: reduceMotion ? 200_000_000 : 1_250_000_000)
                withAnimation(reduceMotion ? nil : CheinMotion.push) { flown = true }
                try? await Task.sleep(nanoseconds: reduceMotion ? 0 : 620_000_000)
                onDone()
            }
        }
        .accessibilityLabel(Text(CheinCopy(zh: "到站，盖印", en: "Arrive and stamp").text(lang)))
    }
}

private struct L19XmasMap: View {
    let city: L19XmasCity
    let selected: Int?
    let lang: CheinLang
    let routeTint: (Int) -> Color
    let onRoute: (Int) -> Void
    let onTree: (Int, Int) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drawn: CGFloat = 0

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            ZStack {
                Canvas { context, canvasSize in
                    drawGrid(context, canvasSize)
                    drawRiver(context, canvasSize)
                }
                ForEach(city.routes.indices, id: \.self) { index in
                    let line = routePath(index, size)
                    let scale = min(size.width, 400) / 400
                    // xmas.js keeps the casing visible while animating the colored polyline.
                    Button { onRoute(index) } label: {
                        line.stroke(L19XmasInk.routeCase.opacity(opacity(index)),
                                    style: StrokeStyle(lineWidth: 10 * scale, lineCap: .round, lineJoin: .round))
                            .contentShape(line.strokedPath(StrokeStyle(lineWidth: 24 * scale)))
                    }
                    .buttonStyle(L19PressStyle())
                    .accessibilityHidden(true)
                    line.trim(from: 0, to: selected == index ? drawn : 1)
                        .stroke(routeTint(index).opacity(opacity(index)),
                                style: StrokeStyle(lineWidth: 6 * scale, lineCap: .round, lineJoin: .round))
                        .allowsHitTesting(false)
                }
                ForEach(Array(city.routes.enumerated()), id: \.offset) { index, route in
                    let start = startPoint(route: index, count: max(route.stops.count, 1), size: size)
                    // start marker: r10 route-colour disc, navy 11 pt heavy letter, 16/18 units up-left of the first tree
                    Button { onRoute(index) } label: {
                        Text(L19Format.letter(index))
                            .font(.system(size: 11, weight: .heavy))
                            .foregroundStyle(L19XmasInk.deep)
                            .frame(width: 20, height: 20)
                            .background(routeTint(index), in: Circle())
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(L19PressStyle())
                    .position(start)
                    .accessibilityLabel(Text(route.name.text(lang)))
                    ForEach(Array(route.stops.enumerated()), id: \.offset) { stopIndex, stop in
                        let point = stopPoint(route: index, stop: stopIndex, count: route.stops.count, size: size)
                        Button { onTree(index, stopIndex) } label: {
                            // tree pin: r6 #F4F6FC (r11 route colour + number when its route is open), 2 pt #101633 ring
                            ZStack {
                                Circle()
                                    .fill(selected == index ? routeTint(index) : L19XmasInk.ink)
                                    .overlay(Circle().strokeBorder(L19XmasInk.deep, lineWidth: 2))
                                    // SVG strokes centre on r: outer diameter 2r + 2 (14, or 24 when open)
                                    .frame(width: selected == index ? 24 : 14, height: selected == index ? 24 : 14)
                                if selected == index {
                                    Text("\(stopIndex + 1)")
                                        .font(.system(size: 11, weight: .heavy))
                                        .foregroundStyle(L19XmasInk.deep)
                                }
                            }
                            .opacity(selected == nil || selected == index ? 1 : 0.35)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(L19PressStyle())
                        .position(point)
                        .accessibilityLabel(Text(stop.name.text(lang)))
                    }
                }
            }
        }
        .onAppear { reveal() }
        .onChange(of: selected) { _, _ in reveal() }
    }

    private func reveal() {
        drawn = reduceMotion ? 1 : 0
        withAnimation(reduceMotion ? nil : CheinMotion.push) { drawn = 1 }
    }

    /// Route lines dim to .3 when another route is open (trees dim to .35).
    private func opacity(_ index: Int) -> Double {
        if selected == nil || selected == index { return 1 }
        return 0.3
    }

    /// The prototype map is a 400-unit `viewBox` (meet) placed 70 pt from the top, 400 pt tall.
    private func unit(_ x: CGFloat, _ y: CGFloat, _ size: CGSize) -> CGPoint {
        let side = min(size.width, 400)
        let originX = (size.width - side) / 2
        let originY: CGFloat = 70 + (400 - side) / 2
        return CGPoint(x: originX + x / 400 * side, y: originY + y / 400 * side)
    }

    /// `<g stroke="rgba(255,255,255,.05)" stroke-width="2">` — five slanted lines each way at 60/130/200/270/340.
    private func drawGrid(_ context: GraphicsContext, _ size: CGSize) {
        var path = Path()
        for v in [60, 130, 200, 270, 340] as [CGFloat] {
            path.move(to: unit(0, v, size))
            path.addLine(to: unit(400, v - 20, size))
            path.move(to: unit(v, 0, size))
            path.addLine(to: unit(v + 15, 400, size))
        }
        context.stroke(path, with: .color(Color.white.opacity(0.05)), lineWidth: 2)
    }

    /// `M-10 120 C120 160 240 60 410 110`, #2a3a7a, 26 wide, opacity .7.
    private func drawRiver(_ context: GraphicsContext, _ size: CGSize) {
        var river = Path()
        river.move(to: unit(-10, 120, size))
        river.addCurve(to: unit(410, 110, size), control1: unit(120, 160, size), control2: unit(240, 60, size))
        let scale = min(size.width, 400) / 400
        context.stroke(river, with: .color(L19XmasInk.water.opacity(0.7)), lineWidth: 26 * scale)
    }

    private func routePath(_ index: Int, _ size: CGSize) -> Path {
        var path = Path()
        var points = routePoints(index, size)
        if points.isEmpty {
            let samples = 8
            for step in 0..<samples {
                let t = CGFloat(step) / CGFloat(samples - 1)
                points.append(curve(route: index, t: 0.08 + 0.84 * t, size: size))
            }
        }
        for (step, point) in points.enumerated() {
            if step == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        return path
    }

    private func startPoint(route: Int, count: Int, size: CGSize) -> CGPoint {
        let first = stopPoint(route: route, stop: 0, count: count, size: size)
        let scale = min(size.width, 400) / 400
        return CGPoint(x: first.x - 16 * scale, y: first.y - 18 * scale)
    }

    private func stopPoint(route: Int, stop: Int, count: Int, size: CGSize) -> CGPoint {
        if let geo = placed(route), stop < geo.stops.count {
            return project(geo.stops[stop], size)
        }
        let t: CGFloat
        if count <= 1 {
            t = 0.5
        } else {
            t = 0.12 + 0.76 * CGFloat(stop) / CGFloat(count - 1)
        }
        return curve(route: route, t: t, size: size)
    }

    private func routePoints(_ index: Int, _ size: CGSize) -> [CGPoint] {
        guard let geo = placed(index) else { return [] }
        return geo.path.map { project($0, size) }
    }

    private func placed(_ index: Int) -> (path: [CGPoint], stops: [CGPoint])? {
        guard city.routes.indices.contains(index) else { return nil }
        let route = city.routes[index]
        return L19XmasGeo.route(city.id, route.id)
    }

    /// Same fit as the prototype city map: a 400-unit square, routes scaled into the middle 300.
    private func project(_ point: CGPoint, _ size: CGSize) -> CGPoint {
        let box = CheinSpace.side * 25
        let span = max(bounds.width, bounds.height, 0.002)
        let scale = (box * 0.75) / span
        let vx = box * 0.125 + (point.x - bounds.minX) * scale + (box * 0.75 - bounds.width * scale) / 2
        let vy = box * 0.825 - (point.y - bounds.minY) * scale - (box * 0.75 - bounds.height * scale) / 2
        return unit(vx / box * 400, vy / box * 400, size)
    }

    private var bounds: CGRect {
        var points: [CGPoint] = []
        for route in city.routes {
            guard let geo = L19XmasGeo.route(city.id, route.id) else { continue }
            points.append(contentsOf: geo.path)
            points.append(contentsOf: geo.stops)
        }
        guard let first = points.first else { return CGRect(x: 0, y: 0, width: 0.002, height: 0.002) }
        var minX = first.x, maxX = first.x, minY = first.y, maxY = first.y
        for point in points {
            minX = min(minX, point.x)
            maxX = max(maxX, point.x)
            minY = min(minY, point.y)
            maxY = max(maxY, point.y)
        }
        return CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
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

/// Photos the prototype data ships (src/data/xmas/trees.json → assets/gameplay/xm-*.jpg), and their CSS heights.
fileprivate enum L19XmasArt {
    static let cityHeight: CGFloat = 150
    static let gridGap: CGFloat = 11
    static let stopHeight: CGFloat = 120
    static let bookHeight: CGFloat = 84

    static func cityPhoto(_ id: String) -> String {
        "xm-\(id)"
    }

    /// Only the three Shanghai route A trees carry an `img` in the prototype data.
    static func stopPhoto(_ stop: L19XmasStop) -> String? {
        switch stop.name.zh {
        case "半岛酒店 · 大堂传统圣诞树": return "xm-sh-peninsula"
        case "外滩源 · 德国圣诞市集巨树": return "xm-sh-rockbund"
        case "宝格丽酒店 · 47楼酒吧节日树": return "xm-sh-bulgari"
        default: return nil
        }
    }
}

/// The Christmas pages' buttons: primary = cream pill with navy ink (`background:var(--xm-cream);color:#1A2550`),
/// secondary = white-12 % pill (`background:rgba(255,255,255,.12)`). Same press + haptic contract as CheinButton.
struct L19XmasButton: View {
    enum Kind { case primary, secondary }

    let title: String
    var kind: Kind = .primary
    var haptic: CheinHaptic = .medium
    var busy: Bool = false
    let action: () -> Void
    @State private var taps = 0

    init(_ title: String, kind: Kind = .primary, haptic: CheinHaptic = .medium, busy: Bool = false, action: @escaping () -> Void) {
        self.title = title
        self.kind = kind
        self.haptic = haptic
        self.busy = busy
        self.action = action
    }

    var body: some View {
        Button {
            guard !busy else { return }
            taps += 1
            action()
        } label: {
            ZStack {
                Text(title)
                    .font(.chein(.body, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .opacity(busy ? 0 : 1)
                if busy {
                    ProgressView().tint(kind == .primary ? L19XmasInk.bg : L19XmasInk.ink)
                }
            }
            .foregroundStyle(kind == .primary ? L19XmasInk.bg : L19XmasInk.ink)
            .padding(.horizontal, CheinSpace.side / 2)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
            .background(kind == .primary ? L19XmasInk.cream : L19XmasInk.ink.opacity(0.12), in: Capsule())
        }
        .buttonStyle(L19PressStyle())
        .cheinHaptic(haptic, trigger: taps)
        .accessibilityLabel(Text(title))
    }
}

/// `.btn.small`: 36 pt pill (44 pt hit), 18 pt in, 13 pt semibold; xmas primary = cream / navy, secondary = white-12 %.
struct L19XmasSmallButton: View {
    let title: String
    var primary: Bool = true
    var tall = false
    var haptic: CheinHaptic = .light
    let action: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Text(title)
                .font(.chein(.footnote, weight: .semibold))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: typeSize < .xLarge, vertical: true)
                .foregroundStyle(primary ? L19XmasInk.bg : L19XmasInk.ink)
                .padding(.horizontal, 18)
                .frame(minHeight: tall ? CheinHit.minimum : 36)
                .background(primary ? L19XmasInk.cream : L19XmasInk.ink.opacity(0.12), in: Capsule())
                .overlay { if !primary { Capsule().strokeBorder(L19XmasInk.ink.opacity(0.16)) } }
                .frame(minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(L19PressStyle())
        .cheinHaptic(haptic, trigger: taps)
    }
}

/// `.gameplay-sheetx`: 30 pt white-12 % disc with a 14 pt xmark (44 pt hit).
struct L19XmasSheetClose: View {
    let action: () -> Void
    @State private var taps = 0
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Image(systemName: "xmark")
                .font(.chein(.caption, weight: .bold))
                .foregroundStyle(L19XmasInk.ink)
                .frame(width: 30, height: 30)
                .background(L19XmasInk.ink.opacity(0.12), in: Circle())
                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(L19PressStyle())
        .cheinHaptic(.light, trigger: taps)
        .accessibilityLabel(Text(L19Copy.close.text(lang)))
    }
}
