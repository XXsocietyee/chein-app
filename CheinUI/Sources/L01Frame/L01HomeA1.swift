import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI

/// 首页 — Direction A 朱印 (`proto/pages/home-search/zzz-a1-1219f.js` over `core/roots.js` home), reference
/// `handoff/parity-ref-1220/home.png`: glass city capsule · 首页 · search + bell; the season passport card (count,
/// 2 × 6 seals, 下一枚); 开始探索 capsule; 我的票夹 row; 推荐主题 stamp rail; 附近 list; 季节限定 (Debug only, owner
/// #52); 发起 list; 发现 主题 / 活动 feed. Live data from `L01FrameData` (home-feed reader, monthly recap, inbox,
/// ticket wallet); the prototype values only render without a provider (previews, CheinHost).
struct HomePage: View {
    let state: String
    @Environment(\.l01Account) private var source
    @Environment(\.cheinLoginHost) private var loginHost
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @AppStorage(L01HomeCity.storageKey) private var previewCity = L01HomeCity.fallback
    @AppStorage("homeIndex.manualCity") private var manualCity = ""
    @State private var citySheet = false
    /// The bar is on a 320 pt screen: beside the title the city button has 112 pt there.
    @State private var narrowBar = false
    /// The city of the device's location, read only when the permission was given already (never asked here).
    @State private var locatedCity: String?
    @State private var taps = 0
    @State private var retries = 0
    @State private var feedTab = 0
    @State private var model = L01HomeModel()
    /// The `privacy` review state: the 隐私保护 consent as a system sheet (prototype `.a1-sheetcard`).
    @State private var privacySheet = false

    /// The city the player chose before; else the located city; else nil (the bar says 选择城市). The review host keeps
    /// its sample city.
    private var cityKey: String? {
        if loginHost.isPreview { return previewCity }
        return L01HomeCity.chosen(manualCity) ?? locatedCity.flatMap(L01HomeCity.chosen)
    }
    private var cityName: String? { cityKey.map { L01HomeCity.short($0, lang) } }
    private var isSample: Bool { L01Live.provider == nil && CheinData.showsSample("home") }
    private var phase: String { isSample ? state : model.phase }

    var body: some View {
        L01Scroll {
            LazyVStack(alignment: .leading, spacing: 0) {
                if phase == "error" {
                    // Prototype home@error (`A1.error`): the bar stays, the feed is replaced by one retry box.
                    L01TabState(
                        symbol: "wifi.slash",
                        title: CheinCopy(zh: "加载失败", en: "Couldn't load"),
                        detail: CheinCopy(zh: "检查网络后重试", en: "Check your connection and retry"),
                        actionTitle: CheinCopy(zh: "重试", en: "Retry")
                    ) { retry() }
                        // `.a1-cuv` starts right under the bar (y 100), 10 pt above the passport card's place.
                        .padding(.top, -10)
                } else if phase == "loading" {
                    L01HomeSkeleton()
                } else {
                    passCard
                        .padding(.bottom, L01A1.gap)
                    exploreButton
                        .padding(.bottom, L01A1.gap + 4)
                    ticketRow
                    recoSection
                    nearbySection
                    if isSample { seasonSection }
                    launchSection
                    discoverSection
                }
            }
            .padding(.horizontal, L01A1.side)
            .padding(.top, L01A1.barGap)
        }
        // Native behaviour 7: the live home reads every part again; the shown page stays while it reads.
        .refreshable { await pullRefresh() }
        .safeAreaInset(edge: .top, spacing: 0) { topBar }
        .background(CheinPaper.ground.ignoresSafeArea())
        .cheinSheet(isPresented: $citySheet, kind: .medium) {
            L01HomeCitySheet(isPresented: $citySheet, located: locatedCity)
                .environmentObject(session)
                .environment(\.cheinLang, lang)
        }
        .sheet(isPresented: $privacySheet) {
            L01HomePrivacySheet { privacySheet = false }
                .environmentObject(session)
                .environment(\.cheinLang, lang)
        }
        .onAppear { if isSample && state == "privacy" { privacySheet = true } }
        // `invite-banner`: 林夏's push banner over home (fixture only — L01 has no live invite source).
        .l01InviteBanner(isActive: isSample && state == "invite-banner")
        .cheinHaptic(.light, trigger: taps)
        .cheinHaptic(.success, trigger: retries)
        // 首页 never waits for a location fix (indoors it can take long): it reads at once without a city and looks for
        // the city beside it. A found city changes `cityKey`, and `onChange(of: cityKey)` reads the page again.
        .task {
            guard !isSample else { return }
            await model.appear(city: cityKey, lang: lang, owner: source.account?.id)
        }
        .task {
            guard !isSample, L01HomeCity.chosen(manualCity) == nil, locatedCity == nil, let data = L01Live.provider,
                  let found = await data.l01LocatedCity(), !Task.isCancelled else { return }
            locatedCity = found
        }
        .onChange(of: cityKey) { _, key in
            guard !isSample else { return }
            Task { await model.load(city: key, lang: lang, owner: source.account?.id) }
        }
        // QA-273: home's counters (印章, 票夹, 未读) belong to the account. When the session expires or another account
        // signs in, read them again instead of keeping the previous account's numbers.
        .onChange(of: source.account?.id) { _, owner in
            guard !isSample else { return }
            Task { await model.load(city: cityKey, lang: lang, owner: owner) }
        }
    }

    private var content: L01HomeContent { isSample ? (state == "cover-missing" ? .coverMissing : .sample) : model.content }

    // MARK: top bar (`.nav` · `.a1-city` · `.t` · search `.glass-btn` · `.a1-bellb` + `.a1-badge`)

    private var topBar: some View {
        // Two equal sides keep the title in the middle and the city button away from it.
        HStack(spacing: 8) {
            Button {
                taps += 1
                // No city yet (none chosen, none located): 选择城市 opens the full city list.
                if cityKey == nil { session.open("city-picker") } else { citySheet = true }
            } label: {
                cityLabel(pin: typeSize < .xLarge)
            }
            .buttonStyle(CheinPaperGlassStyle(.capsule))
            .accessibilityShowsLargeContentViewer { Label { Text(cityName ?? L01HomeCity.choose.text(lang)) } icon: { L01APin(style: .body) } }
            .accessibilityIdentifier("home.city")
            .accessibilityLabel(Text(cityKey.map { CheinCopy(zh: "切换城市：\(L01HomeCity.short($0, .zh))", en: "Switch city: \(L01HomeCity.short($0, .en))") }?.text(lang) ?? L01HomeCity.choose.text(lang)))
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(CheinCopy(zh: "首页", en: "Home").text(lang))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinPaper.ink)
                .cheinBarText()
                .fixedSize()
                .accessibilityAddTraits(.isHeader)
                .accessibilitySortPriority(1)
            HStack(spacing: 8) {
                Button {
                    taps += 1
                    session.open("search")
                } label: {
                    Image(systemName: "magnifyingglass")
                }
                .buttonStyle(CheinPaperGlassStyle())
                .accessibilityShowsLargeContentViewer { Label(CheinCopy(zh: "搜索", en: "Search").text(lang), systemImage: "magnifyingglass") }
                .accessibilityIdentifier("home.search")
                .accessibilityLabel(Text(CheinCopy(zh: "搜索", en: "Search").text(lang)))
                Button {
                    taps += 1
                    session.open("notifications")
                } label: {
                    // `.glass-btn.a1-bellb`: a 44 pt circle like search, the badge on its corner.
                    Image(systemName: "bell")
                }
                .buttonStyle(CheinPaperGlassStyle())
                .accessibilityShowsLargeContentViewer { Label(CheinCopy(zh: "通知", en: "Notifications").text(lang), systemImage: "bell") }
                .overlay(alignment: .topTrailing) {
                    if let unread = content.unread, unread > 0 {
                        Text(verbatim: unread > 99 ? "99+" : "\(unread)")
                            .font(.chein(.caption, weight: .semibold))
                            .monospacedDigit()
                            .cheinBarText()
                            .foregroundStyle(CheinPaper.onAccent)
                            .padding(.horizontal, 5)
                            .frame(minWidth: 18, minHeight: 18)
                            .background(CheinPaper.hot, in: Capsule())
                            .offset(x: 3, y: -4)
                            .accessibilityHidden(true)
                    }
                }
                .accessibilityIdentifier("home.notifications")
                .accessibilityLabel(Text(CheinCopy(zh: "通知", en: "Notifications").text(lang)))
                .accessibilityValue(Text(content.unread.map { CheinCopy(zh: "\($0) 条未读", en: "\($0) unread").text(lang) } ?? ""))
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, 6)
        .onGeometryChange(for: Bool.self) { $0.size.width < 350 } action: { narrowBar = $0 }
    }

    /// The city on one line; with large text or on a narrow screen the pin goes first, with both the chevron too, then the
    /// name gets smaller, so "Guangzhou" stays whole. Not `ViewThatFits`:
    /// it measured the label with the pin and then drew the one without it, in a capsule too wide for it.
    private func cityLabel(pin: Bool) -> some View {
        HStack(spacing: 6) {
            if !narrowBar {
                if pin { L01APin(style: .footnote) } // the HTML's filled drop pin, as on onb-hero
            }
            Text(cityName ?? L01HomeCity.chooseShort.text(lang))
                .font(.chein(.body, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            if pin || !narrowBar { Image(systemName: "chevron.down").font(.chein(.caption, weight: .semibold)) }
        }
    }

    // MARK: passport card (`.a1-pass`)

    private var signedOut: Bool { source.profileState(state) == "signed-out" }

    private var passCard: some View {
        var pass = content.pass
        if signedOut {
            // `A1.passport({ signedOut })`: 0 stamped, every seal an outline, 登录后开始收集, tap → 登录.
            pass.count = 0
            pass.seals = pass.seals.map { L01HomeSeal(glyph: $0.glyph, stamped: false) }
            pass.distance = nil
        }
        let out = signedOut
        return Button {
            taps += 1
            // A season book card (冬季 · 老城, with a total) opens that book (proto zzz-a1-roots-1219f.js `push: 'stamp-set'`);
            // the live card shows the album's stamps and opens the roam passport; without stamps its one action is 漫游.
            if out {
                session.open("login")
            } else if pass.total != nil {
                session.open("stamp-set")
            } else if pass.hasStamps {
                session.open("roam-passport")
            } else {
                session.select(tab: .roam)
            }
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                let kicker = typeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
                    : AnyLayout(HStackLayout(spacing: 8))
                kicker {
                    Text(pass.kicker).font(.chein(.footnote, weight: .semibold))
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text(CheinCopy(zh: "印章册", en: "Stamp book").text(lang)).font(.chein(.footnote, weight: .semibold))
                }
                .foregroundStyle(CheinPaper.ink2)
                // The figure is over 140 pt at the largest text: alone on its line there, and never broken between digits.
                let figure = typeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
                    : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 8))
                figure {
                    Text(pass.count.map { "\($0)" } ?? "—")
                        .font(.cheinDisplay(64, relativeTo: .largeTitle))
                        .monospacedDigit()
                        .lineLimit(typeSize.isAccessibilitySize ? 1 : nil)
                        .minimumScaleFactor(typeSize.isAccessibilitySize ? 0.5 : 1)
                        // `.a1-pass-n b` has line-height 1: 64 pt, where the system font takes 76.
                        .padding(.vertical, typeSize.isAccessibilitySize ? 0 : -6)
                        .foregroundStyle(CheinPaper.ink)
                    Text(pass.total.map { "/ \($0) " + CheinCopy(zh: "枚", en: "stamps").text(lang) } ?? CheinCopy(zh: "枚", en: "stamps").text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink2)
                }
                .padding(.top, 6)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 6), spacing: 12) {
                    ForEach(Array(pass.seals.enumerated()), id: \.offset) { index, seal in
                        // `.a1-seal` (z 38): drawn heavy (L01A1Seal); the paper seal read thin next to the reference (parity 12-20).
                        L01A1Seal(glyph: seal.glyph, size: 38, rotation: seal.stamped ? L01A1.tilt(index) : 0, off: !seal.stamped, grid: true)
                    }
                }
                .padding(.top, 16)
                .padding(.horizontal, 4)
                Rectangle().fill(CheinPaper.line).frame(height: 0.5).padding(.top, 18)
                HStack(spacing: 8) {
                    Text(out ? CheinCopy(zh: "登录后开始收集", en: "Sign in to start collecting").text(lang)
                         : pass.next.map { CheinCopy(zh: "下一枚 · ", en: "Next · ").text(lang) + $0 } ?? CheinCopy(zh: "去漫游收集印章", en: "Roam to collect stamps").text(lang))
                        .font(.chein(.subhead, weight: .medium))
                        .foregroundStyle(CheinPaper.ink)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if let distance = pass.distance {
                        Text(distance).font(.chein(.subhead, weight: .medium)).foregroundStyle(CheinPaper.ink2)
                    }
                    Image(systemName: "chevron.right")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink3)
                        .accessibilityHidden(true)
                }
                .padding(.top, 15)
            }
            .padding([.horizontal, .top], 20)
            .padding(.bottom, 18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                RoundedRectangle(cornerRadius: CheinRadius.fieldArea, style: .continuous)
                    .fill(CheinPaper.card)
                    .overlay(
                        EllipticalGradient(colors: [CheinPaper.seal.opacity(0.2), CheinPaper.seal.opacity(0)],
                                           center: .topTrailing, startRadiusFraction: 0, endRadiusFraction: 0.75)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: CheinRadius.fieldArea, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: CheinRadius.fieldArea, style: .continuous).strokeBorder(CheinPaper.line, lineWidth: 0.5))
            }
            .contentShape(RoundedRectangle(cornerRadius: CheinRadius.fieldArea, style: .continuous))
        }
        .buttonStyle(L01PressStyle(scale: 0.97))
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("home.passport")
        .accessibilityLabel(Text(pass.kicker + "，" + (pass.count.map { "\($0)" } ?? "—") + (pass.total.map { " / \($0)" } ?? "") + CheinCopy(zh: " 枚印章", en: " stamps").text(lang)))
        // The hint names the page the tap opens (stamp-set with a season total, else the roam passport, 登录 when signed out).
        .accessibilityHint(Text((signedOut
            ? CheinCopy(zh: "登录", en: "Signs in")
            : content.pass.total != nil
                ? CheinCopy(zh: "打开印章册", en: "Opens the stamp book")
                : content.pass.hasStamps
                    ? CheinCopy(zh: "打开漫游护照", en: "Opens the roam passport")
                    : CheinCopy(zh: "打开漫游", en: "Opens Roam")).text(lang)))
    }

    // MARK: 开始探索 (`.a1-cta`) and 我的票夹 (`.a1-list .a1-row`)

    private var exploreButton: some View {
        Button {
            taps += 1
            if signedOut { session.open("login") } else { session.select(tab: .roam) }
        } label: {
            if signedOut {
                // Signed out the one primary is 登录 (`A1.cta('登录')`), no icon.
                Text(CheinCopy(zh: "登录", en: "Sign in").text(lang))
                    .frame(minHeight: CheinSealMetric.cta)
            } else {
                Label(CheinCopy(zh: "开始探索", en: "Start exploring").text(lang), systemImage: "safari")
                    .labelStyle(L01A1CenteredLabel())
                    .frame(minHeight: CheinSealMetric.cta)
            }
        }
        // `.a1-cta` is 54 pt; the kit's dock capsule alone is 52, so the label carries the height.
        .buttonStyle(CheinDockButtonStyle(.primary))
        .accessibilityIdentifier(signedOut ? "home.signInPrimary" : "home.explore")
    }

    private var ticketRow: some View {
        L01A1Group {
            if signedOut {
                // Signed out: 先逛逛 · 不登录也能看主题和活动 → 漫游 (the primary above already signs in).
                CheinPaperA1Row(
                    lead: .icon("safari", tint: CheinSealTone.tileStone),
                    title: CheinCopy(zh: "先逛逛", en: "Browse first").text(lang),
                    sub: CheinCopy(zh: "不登录也能看主题和活动", en: "Themes and events without an account").text(lang),
                    dense: true
                ) {
                    taps += 1
                    session.select(tab: .roam)
                }
                .accessibilityIdentifier("home.browse")
            } else {
                L01A1Row(
                    tile: "ticket.fill",
                    tint: CheinPaper.seal,
                    title: CheinCopy(zh: "我的票夹", en: "My ticket wallet").text(lang),
                    value: content.tickets.map { CheinCopy(zh: "\($0) 张待使用", en: "\($0) to use").text(lang) },
                    titleWeight: .regular
                ) {
                    taps += 1
                    session.open("ticket-wallet")
                }
                .accessibilityIdentifier("home.tickets")
            }
        }
    }

    // MARK: 推荐主题 (`.a1-rail .a1-tcard`)

    @ViewBuilder
    private var recoSection: some View {
        // No heading over nothing: an empty live list leaves the whole section out. One that was not read says so.
        let unread = content.reco.isEmpty && failed([.recommended])
        if !content.reco.isEmpty || phase == "loading" || unread {
            L01A1Head(title: CheinCopy(zh: "推荐主题", en: "Featured themes").text(lang),
                      more: CheinCopy(zh: "全部", en: "All").text(lang), identifier: "home.menu.topic-list") { session.open("topic-list") }
                .padding(.top, L01A1.firstSection)
            if unread {
                sectionLine([.recommended])
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    Group {
                        if typeSize.isAccessibilitySize {
                            // Whole titles make cards of different heights. A lazy rail is only as tall as the cards
                            // it has drawn, so a longer title further on would be cut.
                            HStack(alignment: .top, spacing: 14) { stampCards }
                        } else {
                            LazyHStack(alignment: .top, spacing: 14) { stampCards }
                        }
                    }
                    .padding(.horizontal, L01A1.side)
                    .padding(.top, 4)
                    .padding(.bottom, 8)
                }
                .padding(.horizontal, -L01A1.side)
                .padding(.top, 12)
            }
        }
    }

    private func failed(_ sections: [L01HomeSection]) -> Bool {
        !isSample && sections.contains { model.sectionFailed.contains($0) }
    }

    /// In the place of a section that was not read: the feed's short line, a tap reads that section again.
    @ViewBuilder
    private func sectionLine(_ sections: [L01HomeSection]) -> some View {
        Group {
            if sections.contains(where: { model.sectionReading.contains($0) }) {
                HStack(spacing: 8) {
                    ProgressView().tint(CheinPaper.ink2)
                    Text(CheinCopy(zh: "正在加载", en: "Loading").text(lang))
                }
            } else {
                Button { Task { await model.retrySections(sections) } } label: {
                    Text(CheinCopy(zh: "加载失败，轻点重试", en: "Couldn't load. Tap to retry").text(lang))
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity, minHeight: 53)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L01HomeFadeStyle())
            }
        }
        .font(.chein(.subhead))
        .foregroundStyle(CheinPaper.ink2)
        .frame(maxWidth: .infinity, minHeight: 53)
        .padding(.top, 12)
    }

    private var stampCards: some View {
        ForEach(content.reco.isEmpty ? L01HomeContent.placeholders : content.reco, id: \.listID) { card in
            stampCard(card)
        }
    }

    private func stampCard(_ card: L01LiveHomeCard) -> some View {
        Button { openCard(card) } label: {
            VStack(alignment: .leading, spacing: 0) {
                CheinPaperStamp(border: 6, hole: 2.8, pitch: 8) {
                    L01LivePicture(card.cover(sample: isSample), sample: card.localCover, title: card.title)
                        .frame(width: L01A1.stampWidth - 12, height: L01A1.stampHeight - 12)
                        .background(CheinPaper.well)
                }
                CheinPaperDot(L01A1.kind(card, lang), tint: card.beta ? CheinPaper.warn : CheinPaper.hot)
                    .padding(.top, 12)
                Text(card.title)
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                    .fixedSize(horizontal: false, vertical: typeSize.isAccessibilitySize)
                    .padding(.top, 4)
                Text(L01A1.meta(card, lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinPaper.ink2)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                    .fixedSize(horizontal: false, vertical: typeSize.isAccessibilitySize)
                    .padding(.top, 2)
            }
            .frame(width: L01A1.stampWidth, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(L01PressStyle(scale: 0.97))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }

    // MARK: 附近 (`.a1-list` rows, 56 pt thumbs)

    @ViewBuilder
    private var nearbySection: some View {
        let unread = failed([.nearby, .upcoming])
        if !content.nearbyRows.isEmpty || unread {
            L01A1Head(title: CheinCopy(zh: "附近", en: "Nearby").text(lang),
                      more: CheinCopy(zh: "官方活动", en: "Official events").text(lang), identifier: "home.menu.activity-list") { session.open("activity-list") }
                .padding(.top, L01A1.section)
        }
        if !content.nearbyRows.isEmpty {
            L01A1Group {
                ForEach(Array(content.nearbyRows.enumerated()), id: \.element.listID) { index, card in
                    if index > 0 { L01A1Divider(inset: 86) }
                    Button { openCard(card) } label: {
                        HStack(spacing: 14) {
                            L01LivePicture(card.cover(sample: isSample), sample: card.localCover, title: card.title)
                                .frame(width: 56, height: 56)
                                .background(CheinPaper.well)
                                .clipShape(RoundedRectangle(cornerRadius: CheinRadius.s, style: .continuous))
                            VStack(alignment: .leading, spacing: 3) {
                                Text(card.title)
                                    .font(.chein(.body, weight: .semibold))
                                    .foregroundStyle(CheinPaper.ink)
                                if card.isActivity, !card.time.isEmpty {
                                    CheinPaperDot(L01A1.time(card, lang), tint: CheinPaper.warn, font: .chein(.subhead))
                                } else {
                                    Text(L01A1.kind(card, lang))
                                        .font(.chein(.subhead))
                                        .foregroundStyle(CheinPaper.ink2)
                                }
                                if typeSize.isAccessibilitySize { nearbyDistance(card) }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            if !typeSize.isAccessibilitySize { nearbyDistance(card) }
                            Image(systemName: "chevron.right")
                                .font(.chein(.footnote, weight: .semibold))
                                .foregroundStyle(CheinPaper.ink3)
                                .accessibilityHidden(true)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .frame(minHeight: 76)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(L01A1RowPress())
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isButton)
                }
            }
            .padding(.top, 12)
        }
        if unread { sectionLine([.nearby, .upcoming]) }
    }

    /// Beside the title; under it at accessibility sizes, where the title needs the whole width.
    @ViewBuilder
    private func nearbyDistance(_ card: L01LiveHomeCard) -> some View {
        if let distance = card.distance {
            Text(distance).font(.chein(.subhead)).foregroundStyle(CheinPaper.ink2)
        }
    }

    // MARK: 季节限定 (`.a1-season` + `.a1-cities`) — Debug / review host only (owner #52)

    private var seasonSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            L01A1Head(title: CheinCopy(zh: "季节限定", en: "Seasonal").text(lang), more: nil, action: nil)
                .padding(.top, L01A1.section)
            Button { session.open("xmas-intro") } label: {
                ZStack(alignment: .bottomLeading) {
                    CheinPicture("home-search/fog.jpg")
                        .frame(maxWidth: .infinity, minHeight: 300, maxHeight: 300)
                        .clipped()
                    LinearGradient(colors: [.clear, CheinPaper.ground.opacity(0.85)], startPoint: .center, endPoint: .bottom)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(verbatim: "12月20日 – 12月26日").font(.chein(.footnote, weight: .semibold)).foregroundStyle(CheinPaper.ink.opacity(0.85))
                        Text(CheinCopy(zh: "圣诞颂歌", en: "Christmas Carol").text(lang))
                            .font(.chein(.title1, weight: .heavy))
                            .foregroundStyle(CheinPaper.ink)
                        Text(CheinCopy(zh: "3 座城 · 28 棵树", en: "3 cities · 28 trees").text(lang)).font(.chein(.subhead)).foregroundStyle(CheinPaper.ink.opacity(0.85))
                    }
                    .padding(20)
                }
                .overlay(alignment: .topTrailing) { L01A1Seal(glyph: "颂", size: 50, rotation: 4).padding(16) }
                .clipShape(RoundedRectangle(cornerRadius: CheinRadius.fieldArea, style: .continuous))
            }
            .buttonStyle(L01PressStyle(scale: 0.97))
            .padding(.top, 13)
            HStack(spacing: 10) {
                ForEach([("上海", "12", "fe-night.jpg"), ("北京", "9", "city-camera.jpg"), ("广州", "7", "home-search/fog.jpg")], id: \.0) { city in
                    Button { session.open("xmas-intro") } label: {
                        HStack(spacing: 10) {
                            CheinPicture(city.2).frame(width: 40, height: 40).clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(verbatim: city.0).font(.chein(.subhead, weight: .semibold)).foregroundStyle(CheinPaper.ink)
                                Text(verbatim: "\(city.1) 棵树").font(.chein(.footnote)).foregroundStyle(CheinPaper.ink2)
                            }
                        }
                        .padding(8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(CheinPaper.card, in: RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous))
                    }
                    .buttonStyle(L01PressStyle(scale: 0.97))
                }
            }
            .padding(.top, 14)
        }
    }

    // MARK: 发起 (`.a1-list` with tiles)

    private var launchSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            L01A1Head(title: CheinCopy(zh: "发起", en: "Start something").text(lang), more: nil, action: nil)
                .padding(.top, L01A1.section)
            L01A1Group {
                L01A1Row(tile: "doc.badge.plus", tint: CheinPaper.seal,
                         title: CheinCopy(zh: "发布城市主题", en: "Publish a city theme").text(lang),
                         sub: CheinCopy(zh: "地点 + 玩法 + 故事", en: "Places + games + story").text(lang)) {
                    session.switchRoot("template", nil, nil)
                }
                // club-links-1224: no row where a club can neither be created nor applied for, as on 俱乐部.
                if L01Live.clubHostingOpen {
                    L01A1Divider(inset: 86)
                    L01A1Row(tile: "person.2.fill", tint: CheinPaper.tileGreen,
                             title: CheinCopy(zh: "创建俱乐部", en: "Create a club").text(lang),
                             sub: CheinCopy(zh: "带同好走城市", en: "Walk the city together").text(lang)) {
                        session.open("club-apply")
                    }
                }
                if loginHost.isPreview {
                    L01A1Divider(inset: 86)
                    L01A1Row(tile: "storefront.fill", tint: CheinPaper.tileOchre,
                             title: CheinCopy(zh: "成为商家", en: "Become a merchant").text(lang),
                             sub: CheinCopy(zh: "让你的店成为一站", en: "Make your shop a stop").text(lang)) {
                        session.open("merchant-intro")
                    }
                }
            }
            .padding(.top, 12)
        }
    }

    // MARK: 发现 (`.cyt-segmented` 主题 / 活动 + `.a1-fcard`)

    private var discoverSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            L01A1Head(title: CheinCopy(zh: "发现", en: "Discover").text(lang), more: nil, action: nil)
                .padding(.top, L01A1.section)
            CheinPaperSegmented([CheinCopy(zh: "主题", en: "Themes").text(lang), CheinCopy(zh: "活动", en: "Events").text(lang)], selection: $feedTab)
                .padding(.top, 12)
                .onChange(of: feedTab) { _, tab in
                    guard !isSample else { return }
                    model.shownTab = tab
                    Task { await model.loadFeed(tab, more: false) }
                }
            let cards = isSample ? L01HomeContent.sampleFeed(feedTab) : model.feeds[feedTab]
            LazyVStack(spacing: 28) {
                ForEach(cards) { card in feedCard(card) }
            }
            .padding(.top, 20)
            feedFooter(cards.isEmpty)
        }
    }

    private func feedCard(_ card: L01LiveHomeCard) -> some View {
        Button { openCard(card) } label: {
            VStack(alignment: .leading, spacing: 0) {
                L01LivePicture(card.cover(sample: isSample), sample: card.localCover, title: card.title)
                    .frame(maxWidth: .infinity, minHeight: 210, maxHeight: 210)
                    .background(CheinPaper.well)
                    .clipShape(RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous))
                VStack(alignment: .leading, spacing: 4) {
                    Text(L01A1.kind(card, lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinPaper.hot)
                    Text(card.title)
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinPaper.ink)
                        .multilineTextAlignment(.leading)
                    L01A1MetaLine(price: L01A1.price(card, lang), parts: L01A1.feedParts(card, lang))
                        .padding(.top, 4)
                }
                .padding(.horizontal, 2)
                .padding(.top, 17)
                .padding(.bottom, 2)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(L01PressStyle(scale: 0.97))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .onAppear {
            guard !isSample, card.id == model.feeds[feedTab].last?.id else { return }
            Task { await model.loadFeed(feedTab, more: true) }
        }
    }

    @ViewBuilder
    private func feedFooter(_ empty: Bool) -> some View {
        Group {
            if !isSample && model.feedFailed[feedTab] {
                if empty { feedRetryLine } else { feedMoreFailed }
            } else if isSample || model.feedMore[feedTab] || (empty && !model.feedRead[feedTab]) {
                // `.a1-loadrow`
                HStack(spacing: 10) {
                    ProgressView().tint(CheinPaper.ink2)
                    Text(CheinCopy(zh: "正在加载", en: "Loading").text(lang))
                }
                .padding(.top, 4)
                .accessibilityElement(children: .combine)
            } else if empty {
                Text(CheinCopy(zh: "暂时没有内容", en: "Nothing here yet").text(lang))
                    .padding(.top, 4)
            } else {
                // `.a1-endrow`
                Text(CheinCopy(zh: "没有更多了", en: "No more").text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinPaper.ink3)
                    .padding(.top, 4)
            }
        }
        .font(.chein(.subhead))
        .foregroundStyle(CheinPaper.ink2)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
    }

    /// The first page did not come back.
    private var feedRetryLine: some View {
        Button { Task { await model.retryFeed(feedTab) } } label: {
            Text(CheinCopy(zh: "加载失败，轻点重试", en: "Couldn't load. Tap to retry").text(lang))
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(L01HomeFadeStyle())
    }

    /// home-feed `load-more-error`: one dense row in its own card under the feed.
    private var feedMoreFailed: some View {
        let title = feedTab == 0
            ? CheinCopy(zh: "更多主题加载失败", en: "Couldn't load more themes")
            : CheinCopy(zh: "更多活动加载失败", en: "Couldn't load more events")
        return L01A1Group {
            CheinPaperA1Row(
                lead: .icon("wifi.slash", tint: CheinPaper.warnTint),
                title: title.text(lang),
                sub: CheinCopy(zh: "点按重试", en: "Tap to retry").text(lang),
                dense: true
            ) { Task { await model.retryFeed(feedTab) } }
        }
        .accessibilityIdentifier("home.feed.retryMore")
    }

    // MARK: actions

    private func openCard(_ card: L01LiveHomeCard) {
        taps += 1
        session.open(card.isActivity ? "activity-detail" : "topic-detail", params: isSample ? [:] : ["id": card.id])
    }

    /// System pull to refresh. The review host has nothing to read. A read that fails keeps the page and says so once.
    private func pullRefresh() async {
        guard !isSample else { return }
        model.shownTab = feedTab
        // nil (cancelled or overtaken) says nothing.
        if await model.refresh(city: cityKey, lang: lang, owner: source.account?.id) == false { session.toast(L01HomeRefreshCopy.failed) }
    }

    private func retry() {
        retries += 1
        if isSample {
            session.setState("home", "normal")
        } else {
            Task { await model.load(city: cityKey, lang: lang, owner: source.account?.id) }
        }
    }
}

enum L01HomeRefreshCopy {
    static let failed = L01PullKeep.refreshFailed
}

// MARK: - live model

@MainActor
@Observable
final class L01HomeModel {
    var phase = "loading"
    var content = L01HomeContent.empty
    var feeds: [[L01LiveHomeCard]] = [[], []]
    var feedMore: [Bool] = [false, false]
    var feedFailed: [Bool] = [false, false]
    /// A tab whose first page has answered. Until then an empty list is still loading, never 暂时没有内容.
    private(set) var feedRead: [Bool] = [false, false]
    /// Sections without rows whose read did not come back: the page says so in their place, with a retry.
    private(set) var sectionFailed: Set<L01HomeSection> = []
    /// Sections that such a retry reads right now.
    private(set) var sectionReading: Set<L01HomeSection> = []
    private var nextPage = [1, 1]
    private var busy = [false, false]
    /// The feed tab on screen (`HomePage.feedTab`); a pull reads the tab shown when its feed part starts.
    var shownTab = 0
    /// A tab whose cards are from before the last pull: still shown, read again when it is next shown.
    private var stale = [false, false]
    /// The newest `load`: an older read that answers later (the first read without a city, then the located city's
    /// read) never writes over a newer one.
    private var generation = 0
    /// Counts the times `load` emptied the feeds: a feed page asked for before that never lands in the new lists, and
    /// does not keep the new read from starting.
    private var feedEpoch = 0
    /// Whose counts and which city `content` holds.
    private var shownOwner: Int?
    private var shownCity: String?
    /// Where the page reads; the tests hand in a scripted provider.
    @ObservationIgnored private let source: @MainActor () -> (any L01FrameData)?

    init(source: @escaping @MainActor () -> (any L01FrameData)? = { L01Live.provider }) {
        self.source = source
    }

    /// Pull to refresh (native behaviour 7): every part is read again while the page stays as it is. A read that fails
    /// keeps what is shown and answers false, so the page says 加载失败 once. From the error box it is a plain retry.
    /// nil: the read was cancelled or overtaken by a newer one (another city, page left); nothing is said then.
    func refresh(city: String?, lang: CheinLang, owner: Int?) async -> Bool? {
        // Another city than the shown one, whose first read has not answered yet: never keep the shown city's rows for it.
        guard phase == "normal", city == shownCity else {
            await load(city: city, lang: lang, owner: owner)
            return true
        }
        return await load(city: city, lang: lang, owner: owner, keepShown: true)
    }

    /// The page is on screen (first time, or a page over it was closed). The same person's home of the same city stays
    /// with its feeds, so the player finds the card again; only the sections and counts are read beside it.
    func appear(city: String?, lang: CheinLang, owner: Int?) async {
        guard phase == "normal", owner == shownOwner, city == shownCity else {
            await load(city: city, lang: lang, owner: owner)
            return
        }
        await load(city: city, lang: lang, owner: owner, keepShown: true, keepFeed: true)
        if !feedRead[shownTab], !Task.isCancelled { await loadFeed(shownTab, more: false) }
    }

    /// `keepShown`: a pull to refresh; a section, count or the pass that did not come back keeps what was shown, and
    /// the feed of the tab shown when the feed part starts is replaced only by a page that came back.
    /// `keepFeed`: the feeds are not read. `owner`: the signed-in account (nil for a guest); the counts and stamps of
    /// another one leave the page at once.
    /// `city`: the key of the 首页 city (上海市); the sections are read for it, the card names it in `lang`.
    /// true: it came back; false: it failed; nil: cancelled or overtaken by a newer read.
    @discardableResult
    func load(city: String?, lang: CheinLang, owner: Int?, keepShown: Bool = false, keepFeed: Bool = false) async -> Bool? {
        generation &+= 1
        let mine = generation
        guard let data = source() else {
            phase = "error"
            return false
        }
        if owner != shownOwner {
            shownOwner = owner
            content.unread = nil
            content.tickets = nil
            content.pass = L01HomeContent.empty.pass
        }
        if content == .empty { phase = "loading" }
        // QA-197: on a signed-in cold launch the first reads can run before the session is ready (the provider answers
        // `.loading`) or be cancelled by it. Wait for readiness instead of showing the error box until 重试. The read that
        // confirms the sign-in ends after 30 s; stopping before it showed a signed-in player the signed-out page.
        var waits = 0
        while !data.l01HomeReady, waits < 140 {
            if Task.isCancelled { return nil }
            waits += 1
            try? await Task.sleep(nanoseconds: 250_000_000)
        }
        if Task.isCancelled { return nil }
        let keyword = city.map { L01HomeCity.short($0, .zh) }
        async let reco = data.l01HomeSection(.recommended, city: keyword)
        async let near = data.l01HomeSection(.nearby, city: keyword)
        async let soon = data.l01HomeSection(.upcoming, city: keyword)
        async let month = data.l01Month()
        async let counts = data.l01HomeCounts()
        async let seals = data.l01StampSeals(limit: 12)
        let (recoLoad, nearLoad, soonLoad, monthLoad, countValue) = await (reco, near, soon, month, counts)
        let sealsLoad = await seals
        if Task.isCancelled || mine != generation { return nil }
        var next = L01HomeContent.empty
        if case .loaded(let rows) = recoLoad { next.reco = rows }
        if case .loaded(let rows) = nearLoad { next.nearby = rows }
        if case .loaded(let rows) = soonLoad { next.upcoming = rows }
        next.unread = countValue.unread
        next.tickets = countValue.tickets
        next.pass = L01HomeContent.pass(month: monthLoad, seals: sealsLoad,
                                        city: city.map { L01HomeCity.short($0, lang) }, lang: lang)
        // A section that answered `.loading` (cancelled or not yet authorised) is not a failure.
        // Without a city the themes of 附近 were not asked.
        let failed = L01PullKeep.isFailed(recoLoad) && L01PullKeep.isFailed(soonLoad) && (city == nil || L01PullKeep.isFailed(nearLoad))
        // Not read is not empty. `.loading` here is a read that a session change cut off: nothing reads on.
        let answers: [(L01HomeSection, CheinLoad<[L01LiveHomeCard]>)] = [(.recommended, recoLoad), (.nearby, nearLoad), (.upcoming, soonLoad)]
        let missed = answers.filter { !L01HomeContent.cameBack($0.1) }.map(\.0)
        if keepShown {
            if failed { return false }
            shownCity = city
            var sealsFailed = false
            if case .failed = sealsLoad { sealsFailed = true }
            content = L01HomeContent.refreshed(content, with: next, reco: recoLoad, nearby: nearLoad, upcoming: soonLoad,
                                               passFailed: sealsFailed)
            // Rows from before stay; the pull says that they are not new.
            sectionFailed = Set(missed.filter { content.rows($0).isEmpty })
            if !keepFeed { await refreshFeed(data: data) }
            return !answers.contains { L01PullKeep.isFailed($0.1) }
        }
        content = next
        sectionFailed = Set(missed)
        shownCity = city
        phase = failed ? "error" : "normal"
        startFeedsOver()
        // The tab on screen reads (活动 stays selected over a reload); the other one when it is next shown.
        await loadFeed(shownTab, more: false)
        return !failed
    }

    /// 加载失败，轻点重试 in the place of a section: only the ones that failed are read again.
    func retrySections(_ sections: [L01HomeSection]) async {
        guard let data = source() else { return }
        let mine = generation
        let city = shownCity
        let keyword = city.map { L01HomeCity.short($0, .zh) }
        for section in sections where sectionFailed.contains(section) && !sectionReading.contains(section) {
            sectionReading.insert(section)
            let result = await data.l01HomeSection(section, city: keyword)
            sectionReading.remove(section)
            // The page was read again meanwhile (another city, a pull): that answer counts.
            // So does the answer of a city that was on its way when this retry began.
            guard mine == generation, city == shownCity else { return }
            guard L01HomeContent.cameBack(result) else { continue }
            if case .loaded(let rows) = result { content.set(rows, for: section) }
            sectionFailed.remove(section)
        }
    }

    private func startFeedsOver() {
        feedEpoch &+= 1
        nextPage = [1, 1]
        feeds = [[], []]
        feedMore = [false, false]
        feedFailed = [false, false]
        feedRead = [false, false]
        stale = [false, false]
        busy = [false, false]
    }

    /// The first page of the feed shown when this part starts; a page that did not come back keeps the cards on
    /// screen. The other tab keeps its cards and is only marked stale: it reads again when it is next shown, or at
    /// once when the player switched to it while this page read.
    private func refreshFeed(data: any L01FrameData) async {
        let tab = shownTab
        guard feeds.indices.contains(tab), !busy[tab] else { return }
        busy[tab] = true
        let epoch = feedEpoch
        let result = await data.l01HomeFeed(activities: tab == 1, page: 1)
        guard epoch == feedEpoch else { return }
        busy[tab] = false
        // A newer `load` that keeps the feeds (back from an event) asked for no page of its own while this one read, so
        // the answer counts for it too. One that starts the feeds over moved `feedEpoch`.
        switch result {
        case .loaded(let page):
            feeds[tab] = page.cards
            nextPage[tab] = 2
            feedMore[tab] = page.hasMore
            feedFailed[tab] = false
            feedRead[tab] = true
            stale[tab] = false
        case .empty:
            feeds[tab] = []
            feedMore[tab] = false
            feedFailed[tab] = false
            feedRead[tab] = true
            stale[tab] = false
        case .failed, .loading:
            // Nothing was ever read here: 重试, not a spinner without a read.
            if !feedRead[tab] { feedFailed[tab] = true }
            return
        }
        let other = 1 - tab
        stale[other] = true
        if shownTab == other { await loadFeed(other, more: false) }
    }

    /// 重试 under the feed: the page that failed, so the first page while the list is empty or from before a pull.
    func retryFeed(_ tab: Int) async {
        await loadFeed(tab, more: !feeds[tab].isEmpty && !stale[tab])
    }

    func loadFeed(_ tab: Int, more: Bool) async {
        guard let data = source(), !busy[tab] else { return }
        if !more && !feeds[tab].isEmpty && !stale[tab] { return }
        if more && !feedMore[tab] { return }
        busy[tab] = true
        feedFailed[tab] = false
        let epoch = feedEpoch
        var number = more ? nextPage[tab] : 1
        while true {
            let result = await data.l01HomeFeed(activities: tab == 1, page: number)
            guard epoch == feedEpoch else { return }
            switch result {
            case .loaded(let page):
                let known: Set<String> = more ? Set(feeds[tab].map(\.id)) : []
                let fresh = page.cards.filter { !known.contains($0.id) }
                // A first page (also a stale tab read again) replaces the list in one step, so it never shows empty.
                feeds[tab] = more ? feeds[tab] + fresh : fresh
                feedRead[tab] = true
                stale[tab] = false
                number += 1
                nextPage[tab] = number
                feedMore[tab] = page.hasMore
                // A page with only known cards adds no last card that could ask for the next one: read on.
                if more, fresh.isEmpty, page.hasMore, !Task.isCancelled { continue }
            case .empty:
                if !more { feeds[tab] = [] }
                feedRead[tab] = true
                stale[tab] = false
                feedMore[tab] = false
            case .failed:
                feedFailed[tab] = true
            case .loading:
                // Cancelled by a session change, or a pull that ended early: 重试 instead of a spinner without a read.
                // Leaving the page does the same; `appear` reads an unread tab again.
                if !Task.isCancelled || !feedRead[tab] { feedFailed[tab] = true }
            }
            break
        }
        busy[tab] = false
    }
}

// MARK: - content (live mapping + prototype sample)

struct L01HomeSeal: Equatable {
    let glyph: String
    let stamped: Bool
}

struct L01HomePass: Equatable {
    var kicker: String
    /// nil when no stamp count was read: the card shows "—", never a 0 it does not know.
    var count: Int?
    var total: Int?
    var seals: [L01HomeSeal]
    var next: String?
    var distance: String?

    /// True when the card has at least one stamped seal (it opens the passport; otherwise its one action is 漫游).
    var hasStamps: Bool { seals.contains { $0.stamped } }
}

struct L01HomeContent: Equatable {
    var pass: L01HomePass
    var unread: Int?
    var tickets: Int?
    var reco: [L01LiveHomeCard]
    var nearby: [L01LiveHomeCard]
    /// Events that open soon, shown as the last rows of 附近.
    var upcoming: [L01LiveHomeCard] = []

    /// 附近 as the approved page lists it: the themes, then the upcoming events; at most four of each.
    var nearbyRows: [L01LiveHomeCard] { Array(nearby.prefix(4)) + Array(upcoming.prefix(4)) }

    func rows(_ section: L01HomeSection) -> [L01LiveHomeCard] {
        switch section {
        case .recommended: reco
        case .nearby: nearby
        case .upcoming: upcoming
        }
    }

    mutating func set(_ rows: [L01LiveHomeCard], for section: L01HomeSection) {
        switch section {
        case .recommended: reco = rows
        case .nearby: nearby = rows
        case .upcoming: upcoming = rows
        }
    }

    /// Native behaviour 7: the content after a pull to refresh. A section that did not come back (failed or still
    /// loading) keeps its shown rows; a count the server did not send keeps the shown one; a pass whose stamps failed
    /// to read keeps the shown pass.
    static func refreshed(_ shown: L01HomeContent, with next: L01HomeContent, reco: CheinLoad<[L01LiveHomeCard]>,
                          nearby: CheinLoad<[L01LiveHomeCard]>, upcoming: CheinLoad<[L01LiveHomeCard]> = .empty,
                          passFailed: Bool) -> L01HomeContent {
        var result = next
        if !Self.cameBack(reco) { result.reco = shown.reco }
        if !Self.cameBack(nearby) { result.nearby = shown.nearby }
        if !Self.cameBack(upcoming) { result.upcoming = shown.upcoming }
        result.unread = next.unread ?? shown.unread
        result.tickets = next.tickets ?? shown.tickets
        if passFailed { result.pass = shown.pass }
        return result
    }

    static func cameBack(_ load: CheinLoad<[L01LiveHomeCard]>) -> Bool {
        switch load {
        case .loaded, .empty: return true
        case .loading, .failed: return false
        }
    }

    static let empty = L01HomeContent(
        pass: L01HomePass(kicker: " ", count: nil, total: nil, seals: Array(repeating: L01HomeSeal(glyph: "印", stamped: false), count: 6)),
        unread: nil, tickets: nil, reco: [], nearby: []
    )

    /// Live card (decision 2, 12-24): only stamps the player really has, from the passport's album (newest first, at
    /// most 12), and the album total as the count. No 下一枚: there is no source for the next stamp, so the bottom line
    /// is 去漫游收集印章. No stamps, or a read that failed, is the empty card: every seal an outline (count 0 when the
    /// album said 0, "—" when it was not read). The kicker is this month and the city.
    static func pass(month: CheinLoad<L01LiveMonth>, seals: CheinLoad<L01LiveStampSeals>, city: String?, lang: CheinLang) -> L01HomePass {
        var pass = empty.pass
        switch seals {
        case .loaded(let value):
            pass.count = value.total
            var rows: [L01HomeSeal] = value.captions.prefix(12).map { caption in
                let glyph = caption.trimmingCharacters(in: .whitespacesAndNewlines).first.map(String.init) ?? "印"
                return L01HomeSeal(glyph: glyph, stamped: true)
            }
            let lines = max(1, Int((Double(rows.count) / 6).rounded(.up)))
            while rows.count < lines * 6 { rows.append(L01HomeSeal(glyph: "印", stamped: false)) }
            pass.seals = rows
        case .empty:
            pass.count = 0
        case .failed, .loading:
            break
        }
        if case .loaded(let value) = month {
            if let city {
                pass.kicker = CheinCopy(zh: "\(value.month)月 · \(city)", en: "\(value.month)/\(value.year) · \(city)").text(lang)
            } else {
                pass.kicker = CheinCopy(zh: "\(value.month)月", en: "\(value.month)/\(value.year)").text(lang)
            }
        } else {
            pass.kicker = city ?? " "
        }
        return pass
    }

    /// Redacted stand-ins while 推荐主题 loads (layout only, no copy shown).
    static let placeholders: [L01LiveHomeCard] = (0..<3).map {
        L01LiveHomeCard(id: "placeholder-\($0)", isActivity: false, title: "推荐主题名称", eyebrow: "主题", place: "城市")
    }

    /// Review state: the sample home when its covers have no picture (no address, and an address that cannot load).
    static let coverMissing: L01HomeContent = {
        var content = sample
        content.reco = sample.reco.enumerated().map { index, card in
            L01LiveHomeCard(id: "no-cover-\(index)", isActivity: false, title: card.title, place: card.place,
                            coverURL: index == 0 ? nil : "https://picture.invalid/\(index).jpg",
                            beta: card.beta, productType: card.productType, stops: card.stops)
        }
        content.nearby = sample.nearby.enumerated().map { index, card in
            L01LiveHomeCard(id: "no-cover-near-\(index)", isActivity: card.isActivity, title: card.title, time: card.time,
                            distance: card.distance, productType: card.productType)
        }
        return content
    }()

    /// Prototype values (`zzz-a1-1219f.js` home) for previews and the review host only.
    static let sample = L01HomeContent(
        pass: L01HomePass(
            kicker: "冬季 · 老城", count: 5, total: 12,
            seals: ["园", "庙", "门", "文", "渡", "铺", "浜", "南", "阁", "香", "乔", "书"].enumerated().map {
                L01HomeSeal(glyph: $0.element, stamped: [0, 1, 3, 4, 5].contains($0.offset))
            },
            next: "老西门", distance: "1.2 km"
        ),
        unread: 3, tickets: 2,
        reco: [
            L01LiveHomeCard(id: "flavor-tour", isActivity: false, title: "街头寻味猎人", place: "上海", productType: 2, stops: 4),
            L01LiveHomeCard(id: "shanghai-slice", isActivity: false, title: "苏州河胶片计划", place: "上海", beta: true, stops: 4),
            L01LiveHomeCard(id: "heat-escape", isActivity: false, title: "高温末日逃生", place: "浦东", productType: 2, stops: 4),
            L01LiveHomeCard(id: "treasure-hunter", isActivity: false, title: "反预制人生实验", place: "上海", productType: 2, stops: 5)
        ],
        nearby: [
            L01LiveHomeCard(id: "flavor-tour", isActivity: false, title: "街头寻味猎人", distance: "1.2 km", productType: 2),
            L01LiveHomeCard(id: "shanghai-slice", isActivity: false, title: "苏州河胶片计划", distance: "2.8 km", productType: 2),
            L01LiveHomeCard(id: "midlife-day", isActivity: false, title: "中年的一天", distance: "3.5 km", productType: 1),
            L01LiveHomeCard(id: "treasure-hunter", isActivity: true, title: "寻宝猎人 · 豫园站", time: "3 天后开始")
        ]
    )

    static func sampleFeed(_ tab: Int) -> [L01LiveHomeCard] {
        if tab == 1 {
            return [
                L01LiveHomeCard(id: "fe-night", isActivity: true, title: "外滩夜行 · 冬夜篇", eyebrow: "官方活动", price: 0, time: "12月20日 19:30", place: "黄浦区 · 外滩"),
                L01LiveHomeCard(id: "treasure-hunter", isActivity: true, title: "寻宝猎人 · 豫园站", eyebrow: "城市定向", price: 29, time: "12月23日 14:00", place: "黄浦区 · 豫园")
            ]
        }
        return [
            L01LiveHomeCard(id: "flavor-tour", isActivity: false, title: "街头寻味猎人", price: 39, place: "黄浦区 · 云南南路", productType: 2),
            L01LiveHomeCard(id: "shanghai-slice", isActivity: false, title: "苏州河胶片计划", price: 49, place: "静安区 · 苏州河", productType: 2),
            L01LiveHomeCard(id: "heat-escape", isActivity: false, title: "高温末日逃生", price: 59, time: "12月13日 10:00", place: "浦东新区 · 陆家嘴", productType: 1),
            L01LiveHomeCard(id: "midlife-day", isActivity: false, title: "中年的一天", eyebrow: "城市剧情", price: 39, place: "徐汇区 · 武康路")
        ]
    }
}

extension L01LiveHomeCard {
    /// 附近 and 推荐主题 can hold an activity and a topic with the same server number: the list needs both apart.
    var listID: String { (isActivity ? "activity-" : "topic-") + id }
    /// QA-404: sample cards draw `localCover`; live cards (and their loading stand-ins) only their own cover.
    /// A sample card without a bundled picture (the "cover-missing" review state) is drawn like a live one.
    func cover(sample: Bool) -> L01Cover { sample && !localCover.isEmpty ? .sample : .live(url: coverURL) }

    /// Bundled prototype cover of a sample card (sample ids are the picture names).
    var localCover: String {
        ["flavor-tour", "shanghai-slice", "heat-escape", "treasure-hunter", "midlife-day", "fe-night"].contains(id) ? id + ".jpg" : ""
    }
}

// MARK: - A1 metrics and copy helpers

enum L01A1 {
    /// `.a1-sec` side margin, the page margin of the kit.
    static let side = CheinPaperMetric.side
    static let gap: CGFloat = 16
    /// Section rhythm: 32 pt between a block and the next `.a1-head`.
    static let section: CGFloat = 32
    /// `data-sec="reco"` in 首页 (`embedded`): 36 pt under the ticket row.
    static let firstSection: CGFloat = 36
    /// Nav row → passport card: 11 pt in the reference (was 16 with the bar's own 6 pt bottom).
    static let barGap: CGFloat = 5
    static let stampWidth: CGFloat = 228
    static let stampHeight: CGFloat = 270

    /// Stamped seals sit askew by the prototype's `ROT` table (zzz-a1-roots-1219f.js), the same angle per slot.
    static func tilt(_ index: Int) -> Double { [-6, 4, -3, 7, -4, 3, -7, 5, -2, 6, -5, 2][index % 12] }

    static func kind(_ card: L01LiveHomeCard, _ lang: CheinLang) -> String {
        if card.beta { return CheinCopy(zh: "Beta 试玩", en: "Beta").text(lang) }
        switch card.productType {
        case 1: return CheinCopy(zh: "城市定向", en: "City Orienteering").text(lang)
        case 2: return CheinCopy(zh: "自由探索", en: "Free Explore").text(lang)
        default:
            if !card.eyebrow.isEmpty { return card.eyebrow }
            return card.isActivity ? CheinCopy(zh: "活动", en: "Event").text(lang) : CheinCopy(zh: "主题", en: "Theme").text(lang)
        }
    }

    /// The start time in the language on screen: 12月20日 19:30 / Dec 20, 19:30; an upcoming event says how long until it.
    static func time(_ card: L01LiveHomeCard, _ lang: CheinLang) -> String {
        if let opensAt = card.opensAt { return opens(opensAt).text(lang) }
        return L01Live.startCopy(card.time).text(lang)
    }

    /// MP `fmtRemain` (whole days, under a day whole hours and at least one, then 已开始) in the words of the approved page.
    static func opens(_ start: Date, now: Date = Date()) -> CheinCopy {
        let left = start.timeIntervalSince(now)
        guard left > 0 else { return CheinCopy(zh: "已开始", en: "Started") }
        let days = Int(left / 86_400)
        if days >= 1 { return CheinCopy(zh: "\(days) 天后开始", en: days == 1 ? "Starts in 1 day" : "Starts in \(days) days") }
        let hours = max(1, Int(left / 3_600))
        return CheinCopy(zh: "\(hours) 小时后开始", en: hours == 1 ? "Starts in 1 hour" : "Starts in \(hours) hours")
    }

    /// `.a1-tcard .m`: 城市 · N 个据点.
    static func meta(_ card: L01LiveHomeCard, _ lang: CheinLang) -> String {
        var parts: [String] = []
        if !card.place.isEmpty { parts.append(card.place) }
        if let stops = card.stops, stops > 0 { parts.append(CheinCopy(zh: "\(stops) 个据点", en: stops == 1 ? "1 stop" : "\(stops) stops").text(lang)) }
        if !card.time.isEmpty { parts.append(time(card, lang)) }
        return parts.joined(separator: " · ")
    }

    static func price(_ card: L01LiveHomeCard, _ lang: CheinLang) -> String? {
        guard let price = card.price, CheinRoutePrice.shows(price, isEvent: card.isActivity) else { return nil }
        return price == 0 ? CheinCopy(zh: "免费", en: "Free").text(lang) : CheinCopy(zh: "¥\(price) 起", en: "From ¥\(price)").text(lang)
    }

    /// `.a1-fcard .r` after the price: time (or 长期开放) · place.
    static func feedParts(_ card: L01LiveHomeCard, _ lang: CheinLang) -> [String] {
        var parts = [card.time.isEmpty ? CheinCopy(zh: "长期开放", en: "Always open").text(lang) : time(card, lang)]
        if !card.place.isEmpty { parts.append(card.place) }
        return parts
    }
}

/// home@loading (zzz-a1-roots-1219f.js): the passport block, the button bar and a shelf of two cards running off the edge.
struct L01HomeSkeleton: View {
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            block(300, radius: CheinRadius.fieldArea)
            block(CheinSealMetric.cta, radius: CheinSealMetric.cta / 2)
                .padding(.top, L01A1.gap)
            HStack(spacing: 14) {
                block(300, width: L01A1.stampWidth, radius: 14)
                block(300, width: L01A1.stampWidth, radius: 14)
            }
            .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
            .clipped()
            .padding(.trailing, -L01A1.side)
            .padding(.top, L01A1.firstSection)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(CheinCopy(zh: "正在加载", en: "Loading").text(lang)))
    }

    private func block(_ height: CGFloat, width: CGFloat? = nil, radius: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(CheinPaper.card)
            .frame(width: width, height: height)
            .l01ClubsShimmer()
    }
}

/// `.a1-head`: 22 pt bold section title with an optional `全部 ›` link.
struct L01A1Head: View {
    let title: String
    let more: String?
    var identifier: String? = nil
    let action: (() -> Void)?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 8))
        layout {
            Text(title)
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinPaper.ink)
                .accessibilityAddTraits(.isHeader)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let more, let action {
                Button(action: action) {
                    HStack(spacing: 4) {
                        Text(more)
                        Image(systemName: "chevron.right").font(.chein(.caption, weight: .semibold)).accessibilityHidden(true)
                    }
                    .font(.chein(.subhead, weight: .medium))
                    .foregroundStyle(CheinPaper.ink2)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L01HomeFadeStyle())
                // `.a1-more` is 32 pt high; the touch target stays 44.
                .padding(.vertical, typeSize.isAccessibilitySize ? 0 : -6)
                .accessibilityIdentifier(identifier ?? "")
            }
        }
    }
}

/// `.a1-list`: rows on the paper card, 20 pt radius.
struct L01A1Group<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0) { content() }
            .background(CheinPaper.card, in: RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous))
            .clipShape(RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous))
    }
}

struct L01A1Divider: View {
    let inset: CGFloat

    var body: some View {
        Rectangle().fill(CheinPaper.line).frame(height: 0.5).padding(.leading, inset).accessibilityHidden(true)
    }
}

/// `.a1-row`: 30 pt tinted tile, title (+ subtitle), trailing value and chevron.
struct L01A1Row: View {
    let tile: String
    let tint: Color
    let title: String
    var sub: String? = nil
    var value: String? = nil
    var titleWeight: Font.Weight = .semibold
    let action: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: tile)
                    .font(.chein(.footnote, weight: .semibold))
                    .cheinBarText()
                    .foregroundStyle(CheinPaper.onSeal)
                    .frame(width: 30, height: 30)
                    .background(tint, in: RoundedRectangle(cornerRadius: CheinRadius.xs, style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.chein(.body, weight: titleWeight)).foregroundStyle(CheinPaper.ink)
                    if let sub { Text(sub).font(.chein(.subhead)).foregroundStyle(CheinPaper.ink2) }
                    if typeSize.isAccessibilitySize { trailingValue }
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                if !typeSize.isAccessibilitySize { trailingValue }
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink3)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(minHeight: sub == nil ? 56 : 72)
            .contentShape(Rectangle())
        }
        .buttonStyle(L01A1RowPress())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }

    @ViewBuilder private var trailingValue: some View {
        if let value { Text(value).font(.chein(.subhead)).foregroundStyle(CheinPaper.ink2) }
    }
}

/// `.a1-pressable` row highlight (`--a1-press`).
struct L01A1RowPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(configuration.isPressed ? CheinPaper.press : .clear)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

/// `.a1-cta`: symbol + label centred in the dock capsule.
struct L01A1CenteredLabel: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 8) {
            configuration.icon.font(.chein(.subhead, weight: .semibold))
            configuration.title
        }
    }
}

/// `.a1-fcard .r`: bold price, then grey parts joined with ·.
struct L01A1MetaLine: View {
    let price: String?
    let parts: [String]
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        (priceText + Text(parts.joined(separator: " · ")).foregroundColor(CheinPaper.ink2))
            .font(.chein(.subhead))
            .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
    }

    private var priceText: Text {
        guard let price else { return Text("") }
        return Text(price).fontWeight(.semibold).foregroundColor(CheinPaper.ink) + Text(" · ").foregroundColor(CheinPaper.ink2)
    }
}

#Preview("首页 · A1") {
    L01FrameShell(page: "home", state: "normal")
        .environment(\.cheinLoginHost, .preview)
        .preferredColorScheme(.dark)
}

#Preview("首页 · loading") {
    L01FrameShell(page: "home", state: "loading")
        .environment(\.cheinLoginHost, .preview)
        .preferredColorScheme(.dark)
}


/// `home@privacy`: 隐私保护 — three facts, the legal line, 同意并继续 / 不同意 (zzz-a1-roots-1219f.js `.a1-sheetcard`),
/// on a system sheet sized to its content so drag-to-dismiss and VoiceOver stay native.
struct L01HomePrivacySheet: View {
    let done: () -> Void
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var agreed = 0

    private func t(_ zh: String, _ en: String) -> String { CheinCopy(zh: zh, en: en).text(lang) }

    var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                // Taller than half the screen, and than all of it at the largest text: the page scrolls.
                ScrollView { page }
                    .presentationDetents([.large])
            } else {
                page
                    .presentationDetents([.medium])
            }
        }
        .presentationDragIndicator(.visible)
        .presentationBackground(CheinPaper.card)
        .cheinHaptic(.success, trigger: agreed)
    }

    private var page: some View {
        // The two links stand under each other at accessibility sizes, so their names stay whole.
        let legal = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 4))
            : AnyLayout(HStackLayout(spacing: 4))
        return VStack(alignment: .leading, spacing: 0) {
            Text(t("隐私保护", "Privacy"))
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinPaper.ink)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, 24)
                .padding(.bottom, 14)
            CheinPaperList(radius: CheinPaperMetric.a1Radius) {
                CheinPaperA1Row(lead: .icon("mappin", tint: CheinSealTone.tileJade), title: t("位置用于城市、附近、打卡、玩法和漫游", "Location is for your city, nearby, check-ins, play and roams"),
                                dense: true, chevron: false)
                CheinPaperA1Row(lead: .icon("lock.fill", tint: CheinSealTone.tileStone), title: t("只在用到时收集", "Collected only when used"),
                                dense: true, chevron: false, divider: true)
                CheinPaperA1Row(lead: .icon("gearshape.fill", tint: CheinPaper.tintSlate), title: t("随时在设置里撤回", "Withdraw any time in Settings"),
                                dense: true, divider: true) { session.open("privacy") }
            }
            .padding(.horizontal, -CheinPaper.side)
            legal {
                Text(t("继续即表示同意", "By continuing you agree to"))
                Button(t("《用户服务协议》", "Terms")) { session.open("legal") }
                Text(t("和", "and"))
                Button(t("《隐私保护指引》", "Privacy Policy")) { session.open("legal") }
            }
            .font(.chein(.footnote))
            .foregroundStyle(CheinPaper.ink2)
            .tint(CheinPaper.coral)
            .buttonStyle(.borderless)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            CheinSealPrimaryButton(t("同意并继续", "Agree and continue")) {
                agreed += 1
                done()
            }
            Button(t("不同意", "Disagree"), action: done)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinPaper.ink)
                .frame(maxWidth: .infinity, minHeight: 50)
                .background(CheinPaper.raised, in: Capsule())
                .buttonStyle(CheinSealPressStyle())
                .padding(.top, 10)
        }
        .padding(.horizontal, CheinPaper.side)
        .padding(.bottom, 20)
    }
}
