import CheinDesign
import SwiftUI
import CheinRoute

struct L19ThemePicker: View {
    /// orient-world (城市定向 · 主题世界, proto core/zz-games.js `def('orient-world', 'orient')`): the same hero + strips
    /// with the world bar (back · 主题 · 组件库), 开始导航 on the hero and 更多 instead of the game grid.
    var world = false
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .title2) private var heroTitle: CGFloat = 24
    @State private var selections = 0
    @Environment(\.cheinSessionPage) private var sessionPage

    private var stateBox: Bool { model.state == "empty" || model.state == "error" }
    private var row: AnyLayout {
        typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(spacing: 8))
    }

    private var themes: [L19Theme] { L19Content.themes }
    private var selected: L19Theme { L19Content.theme(model.selectedTheme) }

    var body: some View {
        VStack(spacing: 0) {
            CheinPageRow(title: world ? screenTitle("theme-picker") : "") {
                Button(L19Copy.library.text(lang)) { model.go(CheinLink.to("play-kit")) }
                    .foregroundStyle(CheinColor.textPrimary)
            } row: {
                HStack(spacing: 12) {
                    CheinBackButton { model.back(quietly: true) }
                    if world {
                        Text(screenTitle("theme-picker"))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .accessibilityAddTraits(.isHeader)
                    }
                    Spacer()
                    Button { model.go(CheinLink.to("play-kit")) } label: {
                        Text(L19Copy.library.text(lang))
                            .font(.chein(.subhead, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .padding(.horizontal, 10)
                            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                            .background(CheinColor.surface.opacity(0.55), in: Capsule())
                            .overlay(Capsule().strokeBorder(CheinColor.textPrimary.opacity(0.16), lineWidth: 0.5))
                    }
                    .buttonStyle(L19Press())
                }
                .padding(.leading, CheinRadius.xs)
                .padding(.trailing, CheinSpace.side)
            }
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        Color.clear.frame(height: 0).id("theme-top")
                        if !world {
                            L19Text(text: screenTitle("theme-picker"), style: .largeTitle, weight: .bold)
                                .accessibilityAddTraits(.isHeader)
                                .padding(.horizontal, CheinSpace.side)
                                .padding(.bottom, stateBox ? 0 : CheinSpace.titleToContent)
                        }
                        if model.state == "offline" {
                            L19Banner(text: L19Proto.text(L19Copy.offline, lang), tone: CheinColor.destructive, icon: "wifi.slash")
                                .padding(.horizontal, CheinSpace.side)
                                .padding(.bottom, L19PickerMetric.heroGap)
                        }
                        content
                            .padding(.horizontal, stateBox ? 0 : CheinSpace.side)
                    }
                    .padding(.bottom, CheinSpace.sectionTop)
                }
                .onChange(of: model.selectedTheme) { _, _ in
                    guard model.pageID == "theme-picker" || model.pageID == "orient-world" else { return }
                    if reduceMotion || model.look.reduceMotion {
                        proxy.scrollTo("theme-top", anchor: .top)
                    } else {
                        withAnimation(CheinMotion.push) {
                            proxy.scrollTo("theme-top", anchor: .top)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { CheinAmbientGround() }
        .modifier(L19SwipeBack { model.back(quietly: true) })
    }

    @ViewBuilder
    private var content: some View {
        switch model.state {
        case "loading":
            // `.pad.gap12`: a 380 pt hero block and four 56 pt strips, 12 pt apart
            VStack(spacing: L19PickerMetric.heroGap) {
                skeleton(height: L19PickerMetric.heroSkeleton, radius: CheinRadius.l)
                ForEach(0..<4, id: \.self) { _ in
                    skeleton(height: L19PickerMetric.strip, radius: CheinRadius.m)
                }
            }
        case "empty":
            L19Empty(
                title: L19Copy.noThemes.text(lang),
                detail: L19Copy.noThemesDetail.text(lang),
                actionTitle: L19Copy.changeCity.text(lang),
                icon: "point.topleft.down.to.point.bottomright.curvepath"
            ) {
                model.go(CheinLink.to("city-picker"))
            }
        case "error":
            errorBody
        default:
            hero(selected, index: model.selectedTheme)
                .id("hero-\(model.selectedTheme)")
                .padding(.bottom, L19PickerMetric.heroGap)
            ForEach(Array(themes.enumerated()), id: \.offset) { index, theme in
                if index != model.selectedTheme {
                    strip(
                        title: theme.name.text(lang),
                        detail: meta(theme),
                        photo: cover(of: theme)
                    ) {
                        select(index)
                    }
                    .padding(.bottom, L19PickerMetric.stripGap)
                }
            }
            if world {
                worldMore
            } else {
                games
            }
        }
    }

    /// `··· 更多`: the full theme list.
    private var worldMore: some View {
        Button { model.go(CheinLink.to("theme-picker")) } label: {
            Label(CheinCopy(zh: "更多", en: "More").text(lang), systemImage: "ellipsis")
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinHit.minimum)
                .background(CheinColor.surface.opacity(0.55), in: Capsule())
                .overlay(Capsule().strokeBorder(CheinColor.textPrimary.opacity(0.16), lineWidth: 0.5))
        }
        .buttonStyle(L19Press())
        .padding(.top, L19PickerMetric.heroGap)
    }

    @ViewBuilder
    private var games: some View {
        Group {
            sectionTitle(L19Copy.cityGames.text(lang))
            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: L19PickerMetric.tileGap),
                    GridItem(.flexible(), spacing: L19PickerMetric.tileGap),
                ],
                spacing: L19PickerMetric.tileGap
            ) {
                gameTile(
                    title: screenTitle("xmas-intro"),
                    detail: L19Copy.xmasBlurb.text(lang),
                    photo: "xm-sh"
                ) {
                    model.go(CheinLink.to("xmas-intro"))
                }
                // The three city games only where they may run (TestFlight, Debug): never a way to 暂未开放.
                if model.cityGameAllowed {
                gameTile(
                    title: screenTitle("monopoly"),
                    detail: L19Proto.text(L19Copy.monopolyBlurb, lang),
                    photo: "cover-9914301"
                ) {
                    model.go(CheinLink.to("monopoly"))
                }
                gameTile(
                    title: screenTitle("city-fog"),
                    detail: L19Proto.text(L19Copy.fogBlurb, lang),
                    photo: "map-9914601-dark"
                ) {
                    model.go(CheinLink.to("city-fog"))
                }
                gameTile(
                    title: screenTitle("orienteering"),
                    detail: L19Proto.text(L19Copy.orientBlurb, lang),
                    photo: "map-9914601-light"
                ) {
                    model.go(CheinLink.to("orienteering"))
                }
                }
            }
            .padding(.bottom, L19PickerMetric.stripGap)
            sectionTitle(L19Copy.freeExplore.text(lang))
            strip(
                title: L19Copy.nearbyFinds.text(lang),
                detail: L19Copy.cardPack.text(lang),
                photo: "cover-9914301"
            ) {
                model.packOpen = false
                model.go(CheinLink.to("play-session"), state: "free")
            }
            .padding(.bottom, L19PickerMetric.stripGap)
            strip(
                title: L19Copy.perks.text(lang),
                detail: L19Proto.text(L19Copy.perksDetail, lang),
                photo: "cover-9914001"
            ) {
                model.go(CheinLink.to("free-explore"))
            }
            .padding(.bottom, L19PickerMetric.stripGap)
        }
    }

    /// `ui.error({ title: '主题没加载出来' })`: warn disc, the shared network line, a primary 重试 that goes busy then normal.
    private var errorBody: some View {
        L19Empty(
            title: L19Proto.text(L19Copy.themeFailed, lang),
            detail: L19Proto.text(L19Copy.networkBlip, lang),
            actionTitle: L19Copy.retry.text(lang),
            icon: "exclamationmark.triangle.fill",
            busy: model.busy
        ) {
            retryThemes()
        }
    }

    private func retryThemes() {
        guard !model.busy else { return }
        model.busy = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            guard model.pageID == "theme-picker", model.state == "error" else {
                model.busy = false
                return
            }
            model.busy = false
            model.show("normal")
        }
    }

    private func hero(_ theme: L19Theme, index: Int) -> some View {
        VStack(spacing: 0) {
            Button {
                model.go(CheinLink.to("template-detail"), params: ["id": theme.id])
            } label: {
            VStack(alignment: .leading, spacing: 0) {
                Text(heroNumber(index))
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary.opacity(0.8))
                    .fontDesign(.monospaced)
                    .tracking(1.2)
                Spacer(minLength: CheinSpace.side)
                let heading = typeSize.isAccessibilitySize ? row : AnyLayout(HStackLayout(alignment: .bottom, spacing: 4))
                heading {
                    Text(theme.name.text(lang))
                        .font(.system(size: heroTitle, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text(meta(theme))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textPrimary.opacity(0.85))
                        .multilineTextAlignment(.trailing)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.bottom, 4)
                        .layoutPriority(1)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, 12)
            .padding(.bottom, 14)
            .frame(maxWidth: .infinity, minHeight: L19PickerMetric.hero, alignment: .bottom)
            .background { scene(cover(of: theme), fade: .hero) }
            .clipped()
            .contentShape(Rectangle())
            }
            .buttonStyle(L19PressStyle())
            .accessibilityLabel(Text(theme.name.text(lang)))
            .overlay(alignment: .topTrailing) {
                if world {
                    Button { startNav(index) } label: {
                        Text(L19Copy.startNav.text(lang))
                            .font(.chein(.body, weight: .bold))
                            .foregroundStyle(CheinColor.primaryText)
                            .padding(.horizontal, CheinSpace.side)
                            .frame(minHeight: CheinHit.minimum)
                            .background(CheinColor.primaryFill, in: Capsule())
                    }
                    .buttonStyle(L19PressStyle())
                    .padding(CheinSpace.side / 2)
                }
            }

            VStack(alignment: .leading, spacing: L19PickerMetric.heroGap) {
                L19Text(text: theme.subtitle.text(lang), style: .footnote, color: CheinColor.textPrimary.opacity(0.8))
                    .lineSpacing(5)
                    .padding(.vertical, 2)
                let numberFont = Font.system(size: heroTitle, weight: .bold).width(.condensed).monospacedDigit()
                row {
                    centeredStat("\(theme.minutes)", L19Proto.text(L19Copy.minutes, lang), font: numberFont)
                    Spacer(minLength: 0)
                    centeredStat(theme.kilometers, L19Copy.kilometers.text(lang), font: numberFont)
                    Spacer(minLength: 0)
                    centeredStat("\(theme.playable.count)", L19Proto.text(L19Copy.chapters, lang), font: numberFont)
                    Spacer(minLength: 0)
                    Button {
                        editLook(index)
                    } label: {
                        centeredStat(
                            L19LookTable.familyName(theme.family).text(lang),
                            "\(L19Copy.appearance.text(lang)) ›",
                            font: .chein(.title3, weight: .bold)
                        )
                    }
                    .buttonStyle(L19PressStyle())
                }
            }
            .padding(.top, 14)
            .padding([.horizontal, .bottom], CheinSpace.side)

            dash
            row {
                VStack(alignment: .leading, spacing: CheinSpace.side / 4) {
                    L19Text(
                        text: sessionPage == nil ? liveLine(theme.live) : CheinCopy(zh: "本地试玩", en: "Local game").text(lang),
                        style: .caption,
                        weight: .semibold,
                        color: CheinColor.success
                    )
                    L19Text(
                        text: "\(L19Copy.walkingRoute.text(lang)) · \(theme.city.text(lang))",
                        style: .footnote,
                        color: CheinColor.textSecondary
                    )
                }
                Button {
                    selections += 1
                    pick(index)
                } label: {
                    Text(L19Copy.choose.text(lang))
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinColor.primaryText)
                        .padding(.horizontal, 18)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.primaryFill, in: Capsule())
                }
                .buttonStyle(L19PressStyle())
                .layoutPriority(1)
                .cheinHaptic(.selection, trigger: selections)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, L19PickerMetric.heroGap)
        }
        // r4 skin `.gameplay-themecard` body is --r4-card (the player surface token), not neutral grey.
        .background(CheinColor.surface)
        .clipShape(CheinRadius.continuous(CheinRadius.l))
        .modifier(L19Rise())
    }

    private func centeredStat(_ value: String, _ label: String, font: Font) -> some View {
        VStack(spacing: 4) {
            Text(value).font(font)
            Text(label)
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textPrimary.opacity(0.67))
        }
        .multilineTextAlignment(.center)
        .foregroundStyle(CheinColor.textPrimary)
        .frame(minHeight: CheinHit.minimum)
    }

    private func strip(title: String, detail: String, photo: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            row {
                Text(title)
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(detail)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.trailing)
                    .fixedSize(horizontal: false, vertical: true)
                    .layoutPriority(1)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinSpace.side / 2)
            .frame(maxWidth: .infinity, minHeight: L19PickerMetric.strip, alignment: .leading)
            .contentShape(Rectangle())
            .background { scene(photo, fade: .strip) }
            .clipShape(CheinRadius.continuous(CheinRadius.m))
        }
        .buttonStyle(L19PressStyle())
        .modifier(L19Rise())
    }

    private func gameTile(title: String, detail: String, photo: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: CheinSpace.side / 4) {
                Spacer(minLength: 0)
                L19Text(text: title, style: .body, weight: .bold)
                L19Text(text: detail, style: .caption, color: CheinColor.textPrimary.opacity(0.8))
            }
            .padding(CheinSpace.side)
            .frame(
                maxWidth: .infinity,
                minHeight: L19PickerMetric.tile,
                alignment: .bottomLeading
            )
            .background { scene(photo, fade: .tile) }
            .clipShape(CheinRadius.continuous(CheinRadius.card))
        }
        .buttonStyle(L19PressStyle())
        .modifier(L19Rise())
    }

    private func cover(of theme: L19Theme) -> String {
        "cover-\(theme.id)"
    }

    /// Photo under a scrim: hero `transparent 45% → .7`, tile `transparent 35% → .78`, strip `.75 → .25` left to right.
    private func scene(_ photo: String, fade: L19PickerFade) -> some View {
        ZStack {
            L19Photo(name: photo)
            switch fade {
            case .hero:
                LinearGradient(
                    stops: [
                        .init(color: .clear, location: 0.45),
                        .init(color: CheinColor.settingsGround.opacity(0.7), location: 1),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            case .tile:
                LinearGradient(
                    stops: [
                        .init(color: .clear, location: 0.35),
                        .init(color: CheinColor.settingsGround.opacity(0.78), location: 1),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            case .strip:
                LinearGradient(
                    colors: [CheinColor.settingsGround.opacity(0.75), CheinColor.settingsGround.opacity(0.25)],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            }
        }
        .allowsHitTesting(false)
    }

    /// Selecting a strip only changes which theme is open. The prototype does not toast.
    private func select(_ index: Int) {
        model.selectedTheme = index
    }

    /// Appearance opens the editor for that theme. The prototype pushes with no toast.
    private func editLook(_ index: Int) {
        let theme = L19Content.theme(index)
        model.themeIndex = index
        model.selectedTheme = index
        model.authorLook = L19Look.author(for: theme)
        model.look = model.authorLook
        model.go(CheinLink.to("theme-editor"))
    }

    /// 开始导航 (zz-games.js `pinStart`): the turn-by-turn page for this theme's route (orient key).
    private func startNav(_ index: Int) {
        let theme = L19Content.theme(index)
        model.themeIndex = index
        model.selectedTheme = index
        model.go(CheinLink.to("play-nav"), params: ["theme": theme.id, "tn": "orient"])
    }

    /// 选择 pushes play-session in the intro state. The prototype does not toast.
    private func pick(_ index: Int) {
        let theme = L19Content.theme(index)
        model.themeIndex = index
        model.selectedTheme = index
        model.authorLook = L19Look.author(for: theme)
        model.look = model.authorLook
        if sessionPage != nil, let saved = L19Look.saved(for: theme.id) { model.look = saved }
        model.resetPlay()
        model.go(CheinLink.to("play-session"), state: "intro", params: ["theme": theme.id])
    }

    /// `● 11 人正在玩这条线` rewrites to `● 11 people are playing this route`.
    private func liveLine(_ count: Int) -> String {
        if lang == .en { return "● \(count) people are playing this route" }
        return "● \(L19Format.people(count, lang))"
    }

    private func meta(_ theme: L19Theme) -> String {
        "\(theme.city.text(lang)) · \(L19LookTable.familyName(theme.family).text(lang))"
    }

    /// Prototype writes `No.00${i + 1}`, so the fifth theme is No.005 and a tenth would be No.0010.
    private func heroNumber(_ index: Int) -> String {
        "No.00\(index + 1)"
    }

    private func sectionTitle(_ text: String) -> some View {
        // `.sec{margin:24px 0 12px}`
        L19Text(text: text, style: .title3, weight: .bold)
            .padding(.top, CheinSpace.titleToContent - L19PickerMetric.stripGap)
            .padding(.bottom, L19PickerMetric.heroGap)
    }

    private func skeleton(height: CGFloat, radius: CGFloat) -> some View {
        CheinRadius.continuous(radius)
            .fill(CheinColor.textPrimary.opacity(0.05))
            .frame(maxWidth: .infinity, minHeight: height)
    }

    private var dash: some View {
        GeometryReader { geo in
            Path { path in
                path.move(to: .zero)
                path.addLine(to: CGPoint(x: geo.size.width, y: 0))
            }
            // `.ft` border-top: 1px dashed rgba(255,255,255,.18)
            .stroke(
                CheinColor.textPrimary.opacity(0.18),
                style: StrokeStyle(lineWidth: 1, dash: [3, 3])
            )
        }
        .frame(height: 1)
    }

    private func screenTitle(_ id: String) -> String {
        switch id {
        case "theme-picker":
            return CheinCopy(zh: "主题", en: "Themes").text(lang)
        case "xmas-intro":
            return CheinCopy(zh: "圣诞寻树", en: "Christmas Tree Hunt").text(lang)
        case "monopoly":
            return CheinCopy(zh: "城市大富翁", en: "City Monopoly").text(lang)
        case "city-fog":
            return CheinCopy(zh: "城市迷雾", en: "City Fog").text(lang)
        case "orienteering":
            return CheinCopy(zh: "城市定向", en: "City Orienteering").text(lang)
        default:
            return L19Games.title(for: id)
        }
    }
}

fileprivate enum L19PickerFade {
    case hero
    case tile
    case strip
}

/// Card heights and gaps from the prototype CSS: hero 200, tile 150, strip 56; themecard margin 12, strip margin 8,
/// grid gap 11, loading hero block 380.
fileprivate enum L19PickerMetric {
    static let hero: CGFloat = 200
    static let tile: CGFloat = 150
    static let strip: CGFloat = 56
    static let heroGap: CGFloat = CheinRadius.s
    static let stripGap: CGFloat = CheinRadius.xs
    static let tileGap: CGFloat = CheinRadius.s - 1
    static let heroSkeleton: CGFloat = 380
}
