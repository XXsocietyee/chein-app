import CheinDesign
import SwiftUI

struct L19XmasIntro: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            L19TopBar(title: L19Games.title(for: "xmas-intro"), back: { model.back() })
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    L19Text(text: L19Copy.pickCity.text(lang), style: .title3, weight: .bold)
                    L19Text(text: L19Copy.pickCityDetail.text(lang), style: .footnote, color: CheinColor.textSecondary)
                    bodyContent
                    if model.state == "normal" {
                        L19SectionTitle(text: L19Copy.withFriends.text(lang))
                        CheinRow(L19Copy.invite.text(lang), subtitle: L19Copy.inviteDetail.text(lang)) {
                            model.go("journey-landing", outcome: CheinCopy(zh: "去看同行邀请", en: "Opening the walk invite"))
                        }
                        CheinRow(L19Copy.inviteEarnings.text(lang), subtitle: L19Copy.inviteEarningsDetail.text(lang)) {
                            model.go("journey-promo", outcome: CheinCopy(zh: "去看邀请与收益", en: "Opening invites and earnings"))
                        }
                    }
                }
                .padding(CheinSpace.side)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinColor.ground)
        .cheinGround(.content)
    }

    @ViewBuilder
    private var bodyContent: some View {
        switch model.state {
        case "loading":
            LazyVGrid(columns: [GridItem(.flexible(), spacing: CheinSpace.cardGap), GridItem(.flexible(), spacing: CheinSpace.cardGap)], spacing: CheinSpace.cardGap) {
                ForEach(0..<6, id: \.self) { _ in
                    L19BlockSkeleton(height: CheinSpace.rowHeight * 2)
                }
            }
        case "empty":
            L19Empty(
                title: L19Copy.treesOnTheWay.text(lang),
                detail: L19Copy.treesOnTheWayDetail.text(lang),
                actionTitle: L19Copy.back.text(lang),
                action: { model.back() }
            )
        default:
            if model.xmasResume {
                L19Card {
                    L19Text(text: L19Copy.lastReached.text(lang), style: .caption, weight: .semibold, color: CheinColor.warning)
                    L19Text(text: L19Copy.lastStop.text(lang), style: .body, weight: .bold)
                    HStack(spacing: CheinSpace.side) {
                        CheinButton(L19Copy.startOver.text(lang), kind: .secondary) {
                            model.ask(.clearXmas, title: L19Copy.startOverTitle, message: L19Copy.startOverMessage, confirm: L19Copy.startOver, cancel: L19Copy.cancel)
                        }
                        CheinButton(L19Copy.continueWalk.text(lang), haptic: .success) {
                            model.openXmas(city: "sh", state: "hunting", outcome: CheinCopy(zh: "从第二节接着走", en: "Continuing from part 2"))
                        }
                    }
                }
            }
            LazyVGrid(columns: [GridItem(.flexible(), spacing: CheinSpace.cardGap), GridItem(.flexible(), spacing: CheinSpace.cardGap)], spacing: CheinSpace.cardGap) {
                ForEach(L19Content.cities) { city in
                    Button {
                        model.openXmas(city: city.id, state: "normal", outcome: CheinCopy(zh: "已进入\(city.name.zh)", en: "Entered \(city.name.en)"))
                    } label: {
                        VStack(alignment: .leading, spacing: CheinSpace.side) {
                            if let lit = model.xmasLit[city.id] {
                                L19Text(text: "\(L19Copy.lit.text(lang)) \(lit)", style: .caption, weight: .semibold, color: CheinColor.warning)
                            }
                            Spacer(minLength: 0)
                            L19Text(text: city.name.text(lang), style: .title3, weight: .bold)
                            L19Text(text: lang == .en ? "\(city.trees) \(L19Copy.treesWord.en) · \(city.routes.count) \(L19Copy.routesWord.en)" : "\(city.trees) \(L19Copy.treesWord.zh) · \(city.routes.count) \(L19Copy.routesWord.zh)", style: .caption, color: CheinColor.textSecondary)
                        }
                        .padding(CheinSpace.side)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 2, alignment: .bottomLeading)
                        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                    }
                    .buttonStyle(.plain)
                }
            }
            L19Text(text: L19Copy.credit.text(lang), style: .caption, color: CheinColor.textSecondary)
        }
    }
}

struct L19XmasHunt: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Group {
            if model.state == "not-found" || model.city == nil {
                missing
            } else {
                city
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(CheinColor.ground)
        .task(id: model.state) { await model.flipIfNeeded() }
    }

    private var missing: some View {
        VStack(spacing: 0) {
            L19TopBar(title: L19Games.title(for: "xmas-hunt"), back: { model.back() })
            L19Empty(title: L19Copy.noCity.text(lang), detail: "", actionTitle: L19Copy.back.text(lang), action: { model.back() })
        }
    }

    private var city: some View {
        let name = model.city?.name.text(lang) ?? ""
        return ZStack {
            VStack(spacing: 0) {
                ZStack(alignment: .topLeading) {
                    map
                        .frame(height: CheinSpace.rowHeight * 5)
                    L19TopBar(title: "\(name) · \(L19Games.title(for: "xmas-hunt"))", back: { model.back() })
                }
                ScrollView { sheet.padding(CheinSpace.side) }
                    .background(CheinColor.surface)
            }
            if model.state == "book" { book }
            if model.state == "flip" { flip }
        }
    }

    @ViewBuilder
    private var map: some View {
        if model.state == "map-failed" {
            L19Text(text: L19Copy.mapFailed.text(lang), style: .footnote, color: CheinColor.textSecondary, align: .center)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(CheinColor.ground)
        } else if let city = model.city {
            let selected: Int? = (model.state == "normal" || model.state == "book" || model.state == "flip" || model.state == "map-failed") ? nil : model.xmasRoute
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    ForEach(Array(city.routes.enumerated()), id: \.offset) { index, route in
                        VStack(alignment: .leading, spacing: CheinSpace.side) {
                            Button { model.openXmasRoute(index) } label: {
                                HStack(spacing: CheinSpace.side) {
                                    Text(L19Format.letter(index))
                                        .font(.chein(.body, weight: .bold))
                                        .foregroundStyle(CheinColor.primaryText)
                                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                        .background(routeColor(index), in: Circle())
                                    Capsule()
                                        .fill(routeColor(index))
                                        .frame(height: CheinSpace.side)
                                }
                            }
                            .buttonStyle(.plain)
                            HStack(spacing: CheinSpace.side) {
                                ForEach(Array(route.stops.enumerated()), id: \.offset) { stopIndex, _ in
                                    Button {
                                        model.toastTree(index, stopIndex)
                                    } label: {
                                        Text("\(stopIndex + 1)")
                                            .font(.chein(.caption, weight: .bold))
                                            .foregroundStyle(CheinColor.primaryText)
                                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                            .background(selected == index ? routeColor(index) : CheinColor.primaryFill, in: Circle())
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }
                .padding(CheinSpace.side)
                .padding(.top, CheinSpace.rowHeight)
            }
            .background(CheinColor.ground)
        }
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
            L19Card {
                L19Text(text: L19Copy.lastReached.text(lang), style: .caption, weight: .semibold, color: CheinColor.warning)
                L19Text(text: "\(city.routes.first?.name.text(lang) ?? "") · \(L19Copy.partTwo.text(lang))", style: .footnote, weight: .bold)
                CheinButton(L19Copy.continueWalk.text(lang), haptic: .success) {
                    model.show("hunting")
                    model.report(CheinCopy(zh: "接着走", en: "Continuing the walk"))
                }
            }
            L19Text(text: city.blurb.text(lang), style: .footnote, weight: .semibold)
            L19Text(text: city.best.text(lang), style: .caption, color: CheinColor.textSecondary)
            ForEach(Array(city.routes.enumerated()), id: \.offset) { index, route in
                Button { model.openXmasRoute(index) } label: {
                    HStack(alignment: .top, spacing: CheinSpace.side) {
                        Text(L19Format.letter(index))
                            .font(.chein(.body, weight: .bold))
                            .foregroundStyle(CheinColor.primaryText)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            .background(routeColor(index), in: Circle())
                        VStack(alignment: .leading, spacing: CheinSpace.side) {
                            L19Text(text: route.name.text(lang), style: .body, weight: .semibold)
                            L19Text(text: L19Format.routeMeta(route, lang) + L19Format.paidLine(route.paid, lang), style: .caption, color: CheinColor.textSecondary)
                            L19Text(text: L19Format.fit(index, lang), style: .caption, color: CheinColor.success)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                }
                .buttonStyle(.plain)
            }
            HStack(alignment: .center, spacing: CheinSpace.side) {
                CheinButton(lang == .en ? "\(model.xmasGot) / \(city.trees) \(L19Copy.collection.en)" : "\(model.xmasGot) / \(city.trees) \(L19Copy.collection.zh)", kind: .secondary) {
                    model.show("book")
                    model.report(CheinCopy(zh: "图鉴翻开了", en: "The collection is open"))
                }
                L19Text(text: L19Copy.tapRoute.text(lang), style: .caption, color: CheinColor.textSecondary)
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
                    .background(routeColor(model.xmasRoute), in: Circle())
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    L19Text(text: route.name.text(lang), style: .body, weight: .bold)
                    L19Text(text: L19Format.routeMeta(route, lang), style: .caption, color: CheinColor.textSecondary)
                }
            }
            L19Text(text: "\(L19Copy.fromWord.text(lang)) \(route.start.text(lang)) · \(route.how.text(lang))", style: .footnote)
            L19Text(text: L19Copy.storyLonger.text(lang), style: .footnote, color: CheinColor.textSecondary)
            L19Text(text: "\(L19Copy.suggest.text(lang)): \(model.city?.best.text(lang) ?? "")", style: .footnote, color: CheinColor.textSecondary)
            let fees = route.stops.filter { !$0.free && !$0.fee.text(lang).isEmpty }.map { $0.fee.text(lang) }
            if !fees.isEmpty {
                L19Text(text: fees.joined(separator: lang == .en ? "; " : "；"), style: .footnote, color: CheinColor.destructive)
            }
            ForEach(Array(route.stops.enumerated()), id: \.offset) { index, stop in
                HStack(alignment: .top, spacing: CheinSpace.side) {
                    Text("\(index + 1)")
                        .font(.chein(.caption, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .background(Circle().stroke(routeColor(model.xmasRoute)))
                    VStack(alignment: .leading, spacing: CheinSpace.side) {
                        L19Text(text: stop.name.text(lang), style: .footnote, weight: .semibold)
                        L19Text(text: stop.address.text(lang) + (stop.free ? "" : " · \(L19Copy.needTicket.text(lang))"), style: .caption, color: CheinColor.textSecondary)
                    }
                }
            }
            HStack(spacing: CheinSpace.side) {
                CheinButton(L19Copy.back.text(lang), kind: .secondary) {
                    model.show("normal")
                    model.report(L19Copy.wentBack)
                }
                CheinButton(L19Copy.chooseRoute.text(lang), haptic: .success) {
                    model.xmasStep = 0
                    model.show("flip")
                    model.report(CheinCopy(zh: "这条路线选好了", en: "This route is chosen"))
                }
            }
        }
    }

    private func hunt(_ route: L19XmasRoute) -> some View {
        let index = min(model.xmasStep, max(route.stops.count - 1, 0))
        let stop = route.stops.indices.contains(index) ? route.stops[index] : nil
        return VStack(alignment: .leading, spacing: CheinSpace.side) {
            if model.state == "xmas-finale" {
                L19Text(text: L19Copy.theEnd.text(lang), style: .caption, weight: .semibold, color: CheinColor.warning, align: .center)
                L19Text(text: lang == .en ? "Tonight you passed \(route.stops.count) trees and took \(route.stops.count) photos" : "这一晚，你们走过 \(route.stops.count) 棵树，拍下 \(route.stops.count) 张", style: .title3, weight: .bold, align: .center)
                CheinButton(L19Copy.makeCard.text(lang), haptic: .success) {
                    model.sheet = .card
                    model.pulse()
                }
                HStack(spacing: CheinSpace.side) {
                    CheinButton(lang == .en ? "\(model.city?.name.en ?? "") \(L19Copy.collection.en)" : "\(model.city?.name.zh ?? "")\(L19Copy.collection.zh)", kind: .secondary) {
                        model.show("book")
                        model.report(CheinCopy(zh: "图鉴翻开了", en: "The collection is open"))
                    }
                    CheinButton(L19Copy.anotherRoute.text(lang), kind: .secondary) { model.anotherRoute() }
                }
                Button {
                    model.report(L19Copy.raffleDone, haptic: .success)
                } label: {
                    Text(L19Copy.raffle.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.warning)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                }
                .buttonStyle(.plain)
            } else if let stop {
                HStack(alignment: .center, spacing: CheinSpace.side) {
                    L19Text(text: lang == .en ? "Tree \(model.xmasStep + 1) of \(route.stops.count)" : "第 \(model.xmasStep + 1) 棵 / 共 \(route.stops.count) 棵", style: .caption, color: CheinColor.textSecondary)
                    CheinButton(L19Copy.enoughToday.text(lang), kind: .secondary) {
                        model.ask(.leaveHunt, title: L19Copy.enoughTitle, message: L19Copy.enoughMessage, confirm: L19Copy.saveAndLeave, cancel: L19Copy.cancel)
                    }
                }
                CheinRadius.continuous(CheinRadius.m).fill(CheinColor.ground).frame(height: CheinSpace.rowHeight * 2)
                L19Text(text: stop.name.text(lang), style: .body, weight: .bold)
                L19Text(text: stop.say.text(lang), style: .footnote, color: CheinColor.textSecondary)
                L19Text(text: "\(L19Copy.badgeFor.text(lang))「\(stop.name.text(lang).split(separator: "·").first.map(String.init)?.trimmingCharacters(in: .whitespaces) ?? stop.name.text(lang))」", style: .footnote, color: CheinColor.warning)
                HStack(spacing: CheinSpace.side) {
                    CheinButton(L19Copy.howToWalk.text(lang), kind: .secondary) { model.report(L19Copy.openedMaps) }
                    CheinButton(L19Copy.arrived.text(lang), enabled: !model.busy, haptic: .success) { model.arriveTree() }
                }
            }
        }
    }

    private var book: some View {
        let city = model.city
        let stops = city?.routes.flatMap(\.stops).prefix(9) ?? []
        return ZStack {
            CheinColor.settingsGround.ignoresSafeArea()
            L19Card {
                HStack {
                    L19Text(text: "\(city?.name.text(lang) ?? "") · \(L19Copy.collection.text(lang))", style: .body, weight: .bold)
                    Spacer()
                    CheinGlassClose {
                        model.show("normal")
                        model.report(CheinCopy(zh: "合上了图鉴", en: "Closed the collection"))
                    }
                }
                L19Text(text: lang == .en ? "\(model.xmasGot) / \(city?.trees ?? 0) lit" : "\(model.xmasGot) / \(city?.trees ?? 0) 棵已点亮", style: .caption, color: CheinColor.textSecondary)
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: CheinSpace.side) {
                    ForEach(Array(stops.enumerated()), id: \.offset) { index, stop in
                        Button {
                            model.report(CheinCopy(zh: "\(stop.name.zh)　\(stop.say.zh)", en: "\(stop.name.en) — \(stop.say.en)"))
                        } label: {
                            VStack(alignment: .leading, spacing: CheinSpace.side) {
                                CheinRadius.continuous(CheinRadius.s)
                                    .fill(index < model.xmasGot ? CheinColor.surface : CheinColor.ground)
                                    .frame(height: CheinSpace.rowHeight)
                                L19Text(text: stop.name.text(lang), style: .caption)
                                L19Text(
                                    text: index < model.xmasGot ? L19Copy.lit.text(lang) : (stop.free ? L19Copy.notLit.text(lang) : L19Copy.needTicket.text(lang)),
                                    style: .caption,
                                    color: index < model.xmasGot ? CheinColor.success : (stop.free ? CheinColor.textSecondary : CheinColor.destructive)
                                )
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                CheinButton(L19Copy.ok.text(lang)) {
                    model.show("normal")
                    model.report(CheinCopy(zh: "合上了图鉴", en: "Closed the collection"))
                }
            }
            .padding(CheinSpace.side)
        }
    }

    private var flip: some View {
        let route = model.xmasRouteValue
        return ZStack {
            CheinColor.settingsGround.ignoresSafeArea()
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L19Card(fill: CheinColor.primaryFill) {
                    L19Text(text: L19Copy.christmasCarol.text(lang), style: .title2, weight: .bold, color: CheinColor.destructive, align: .center)
                    L19Text(text: "\(model.city?.name.text(lang) ?? "") · \(route?.name.text(lang) ?? "")", style: .footnote, color: CheinColor.primaryText, align: .center)
                }
                CheinButton(L19Copy.go.text(lang), haptic: .success) { model.startHunt() }
            }
            .padding(CheinSpace.side)
        }
    }

    private func routeColor(_ index: Int) -> Color {
        switch index % 5 {
        case 0: return CheinColor.sealInk
        case 1: return CheinColor.success
        case 2: return CheinColor.warning
        case 3: return CheinColor.accent
        default: return CheinColor.textSecondary
        }
    }
}
