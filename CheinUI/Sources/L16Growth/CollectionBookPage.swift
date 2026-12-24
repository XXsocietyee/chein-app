import SwiftUI
import CheinDesign
import CheinAssets
import CheinRoute

private struct L16CollDeck: Identifiable {
    let id: String
    let title: CheinCopy
    /// Singular noun for card labels ("印章 外滩" / "Stamp The Bund").
    let one: CheinCopy
    let symbol: String
    let names: [CheinCopy]
    let locked: Int
    let seal: Bool
}

/// collection-book · /subpackageMember/pages/profile/collection — stacked decks of seals, badges, postcards and
/// role cards (proto/pages/member/zz-opt.js). `deck` puts the deck the user tapped on 我的 first.
struct CollectionBookPage: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @EnvironmentObject private var bus: L16Bus
    let state: String
    let deck: String?
    @State private var phase: String
    @State private var retrying = false

    private let decks: [L16CollDeck] = [
        L16CollDeck(id: "seal", title: CheinCopy(zh: "印章", en: "Stamps"), one: CheinCopy(zh: "印章", en: "Stamp"), symbol: "seal", names: [
            CheinCopy(zh: "外滩", en: "The Bund"), CheinCopy(zh: "老码头", en: "Old Dock"), CheinCopy(zh: "豫园", en: "Yu Garden"),
            CheinCopy(zh: "武康路", en: "Wukang Rd"), CheinCopy(zh: "外白渡桥", en: "Garden Bridge"), CheinCopy(zh: "思南公馆", en: "Sinan Mansions"),
            CheinCopy(zh: "四行仓库", en: "Four Banks Warehouse"), CheinCopy(zh: "新天地", en: "Xintiandi"), CheinCopy(zh: "田子坊", en: "Tianzifang"),
        ], locked: 3, seal: true),
        L16CollDeck(id: "badge", title: CheinCopy(zh: "徽章", en: "Badges"), one: CheinCopy(zh: "徽章", en: "Badge"), symbol: "medal", names: [
            CheinCopy(zh: "开始在场", en: "Start Being Here"), CheinCopy(zh: "初探", en: "First look"), CheinCopy(zh: "夜行者", en: "Night walker"),
            CheinCopy(zh: "老建筑通", en: "Old building expert"), CheinCopy(zh: "一日三城", en: "Three Cities in a Day"), CheinCopy(zh: "雨中漫游", en: "Rainy roam"),
        ], locked: 4, seal: false),
        L16CollDeck(id: "post", title: CheinCopy(zh: "明信片", en: "Postcards"), one: CheinCopy(zh: "明信片", en: "Postcard"), symbol: "photo", names: [
            CheinCopy(zh: "外滩夜色", en: "Bund at night"), CheinCopy(zh: "苏州河", en: "Suzhou Creek"), CheinCopy(zh: "梧桐区", en: "Plane tree district"),
            CheinCopy(zh: "老码头", en: "Old Dock"), CheinCopy(zh: "豫园灯会", en: "Yu Garden Lantern Festival"), CheinCopy(zh: "北外滩", en: "North Bund"),
        ], locked: 2, seal: false),
        L16CollDeck(id: "char", title: CheinCopy(zh: "角色卡", en: "Role card"), one: CheinCopy(zh: "角色卡", en: "Role card"), symbol: "person.crop.rectangle", names: [
            CheinCopy(zh: "夜行侦探", en: "Night Walk Detective"), CheinCopy(zh: "钟表匠老周", en: "Watchmaker Lao Zhou"),
            CheinCopy(zh: "林小姐", en: "Ms. Lin"), CheinCopy(zh: "邮差阿福", en: "Postman A-Fu"),
        ], locked: 4, seal: false),
    ]

    init(state: String, deck: String?) {
        self.state = state
        self.deck = deck
        _phase = State(initialValue: state)
    }

    private var ordered: [L16CollDeck] {
        guard let deck, decks.contains(where: { $0.id == deck }) else { return decks }
        return decks.filter { $0.id == deck } + decks.filter { $0.id != deck }
    }

    var body: some View {
        L16Page(title: CheinCopy(zh: "收集册", en: "Collection")) {
            switch phase {
            case "loading":
                VStack(spacing: CheinRadius.s) {
                    ForEach(0..<3, id: \.self) { _ in
                        L16BadgeWallShimmer(height: CheinSpace.rowHeight * 2 + CheinSpace.titleToContent + CheinRadius.s)
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .accessibilityElement()
                .accessibilityLabel(Text(CheinCopy(zh: "正在加载", en: "Loading").text(lang)))
            case "empty":
                L16BadgeWallStateBox(
                    symbol: "star",
                    title: CheinCopy(zh: "收集册还是空的", en: "Your Collection is empty"),
                    actionTitle: CheinCopy(zh: "开始漫游", en: "Start roaming")
                ) { bus.push(CheinLink.to("play-hub"), lang: lang) }
            case "error":
                // State gap (create area): the book is the player's own collection; the request can fail.
                L16BadgeWallStateBox(
                    symbol: "exclamationmark.triangle",
                    title: CheinCopy(zh: "加载失败", en: "Couldn’t load"),
                    actionTitle: CheinCopy(zh: "重试", en: "Retry"),
                    busy: retrying
                ) { reload() }
            case "signed-out":
                // State gap (create area): guests have no collection; sign in first.
                L16BadgeWallStateBox(
                    symbol: "person",
                    title: CheinCopy(zh: "登录后查看", en: "Sign in to view"),
                    detail: CheinCopy(zh: "登录后查看你收集的印章和卡片", en: "Sign in to see the stamps and cards you've collected"),
                    actionTitle: CheinCopy(zh: "登录", en: "Sign in")
                ) { bus.push(CheinLink.to("login"), lang: lang) }
            case "normal":
                // Top: the 我的城市收藏 entry (moved here 12-19), then the four deck counts as stat columns.
                // Collectibles sit behind the server switch `collectibles` and the app has no live reader for them
                // (no L21 provider in App): with the switch off there is no entry at all, only the review host shows it.
                if L16CollectiblesEntry.isShown {
                    L16Arrive(index: 0) { cityCollection }
                }
                L16StatGrid(stats: decks.map { L16Stat(value: "\($0.names.count)", label: $0.title.text(lang)) })
                    .padding(.bottom, CheinRadius.xs)
                ForEach(Array(ordered.enumerated()), id: \.element.id) { index, item in
                    L16Arrive(index: index + 1) {
                        deckView(item)
                    }
                }
            default:
                EmptyView()
            }
        }
    }

    /// entries.js `rv-cb`: gold-star tile, title, subtitle, chevron → sc-collection.
    private var cityCollection: some View {
        L16ListCard {
            Button {
                bus.push(CheinLink.to("sc-collection"), lang: lang)
            } label: {
                HStack(spacing: CheinRadius.s + CheinRadius.xs / 4) {
                    L16TintTile(symbol: "star.fill", tint: CheinColor.raised)
                    VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                        Text(CheinCopy(zh: "我的城市收藏", en: "My city collection").text(lang))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                        Text(CheinCopy(zh: "到店在 AR 里找到的招牌收藏品", en: "Signature collectibles found in shops in AR").text(lang))
                            .font(.chein(.subhead))
                            .foregroundStyle(CheinColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.right")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textTertiary)
                        .accessibilityHidden(true)
                }
                .frame(minHeight: L16Metric.rowHeight)
                .padding(.horizontal, L16Metric.rowInset)
                .contentShape(Rectangle())
            }
            .buttonStyle(L16Press())
        }
    }

    private func reload() {
        guard !retrying else { return }
        retrying = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            retrying = false
            phase = "normal"
        }
    }

    private var columnCount: Int {
        if typeSize.isAccessibilitySize { return 1 }
        return typeSize > .large ? 2 : 3
    }

    private func deckView(_ item: L16CollDeck) -> some View {
        // `.cb-deck .hd { margin-bottom: 10px }`
        VStack(alignment: .leading, spacing: CheinRadius.xs + 2) {
            HStack(alignment: .firstTextBaseline) {
                Text(item.title.text(lang))
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: CheinSpace.side)
                Text("\(item.names.count) / \(item.names.count + item.locked)")
                    .font(.chein(.subhead, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(CheinColor.textSecondary)
                    .accessibilityLabel(Text(lang == .en
                        ? "\(item.names.count) collected, \(item.locked) locked"
                        : "已收集 \(item.names.count) 个，未解锁 \(item.locked) 个"))
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CheinRadius.s - CheinRadius.xs / 4), count: columnCount), spacing: CheinRadius.s - CheinRadius.xs / 4) {
                ForEach(item.names.indices, id: \.self) { i in
                    card(item.names[i], deck: item, index: i)
                }
                ForEach(0..<item.locked, id: \.self) { _ in
                    lockedCard()
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(lang == .en
            ? "\(item.title.en), \(item.names.count) collected, \(item.locked) locked"
            : "\(item.title.zh)，已收集 \(item.names.count) 个，未解锁 \(item.locked) 个"))
    }

    private func card(_ name: CheinCopy, deck: L16CollDeck, index: Int) -> some View {
        L16CollCardButton(haptic: deck.seal ? .heavy : .selection) {
            if deck.seal {
                bus.say(CheinCopy(zh: "\(name.zh) · 已盖印", en: "\(name.en) · Stamped"), lang: lang)
            } else {
                bus.say(name, lang: lang)
            }
        } label: {
            ZStack(alignment: .bottomLeading) {
                if deck.seal {
                    sealFace(name, index: index)
                } else {
                    photoFace(deck: deck, index: index)
                    Text(name.text(lang))
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .shadow(color: CheinColor.ground.opacity(0.7), radius: CheinRadius.xs / 2, y: 1)
                        .fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(.leading)
                        .padding(CheinRadius.xs * 0.75)
                }
            }
            .frame(maxWidth: .infinity)
            .aspectRatio(3.0 / 4.0, contentMode: .fit)
            .clipShape(CheinRadius.continuous(CheinRadius.card))
            .contentShape(CheinRadius.continuous(CheinRadius.card))
        }
        .accessibilityLabel(Text(lang == .en ? "\(deck.one.en) \(name.en)" : "\(deck.one.zh) \(name.zh)"))
    }

    /// Direction A seal card: dark card, a 56 pt seal (slight tilt) centred, the place name under it.
    private func sealFace(_ name: CheinCopy, index: Int) -> some View {
        ZStack {
            CheinColor.surface
            VStack(spacing: CheinRadius.s) {
                L16SealTile(glyph: String(name.zh.prefix(1)), size: CheinSpace.fieldHeight - CheinRadius.xs / 4, rotation: [-5, 3, -2, 6][index % 4])
                Text(name.text(lang))
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .padding(.horizontal, CheinRadius.xs / 2)
            }
        }
    }

    /// zz-opt.js `IMG`: photo cards use `background: center/cover` from a fixed list of seven pictures, picked by the
    /// card's position in its deck (`IMG[i % IMG.length]`), with only a text shadow on the caption.
    private static let pictures: [String] = [
        "fe-night.jpg", "shanghai-slice.jpg", "flavor-tour.jpg", "heat-escape.jpg", "midlife-day.jpg", "treasure-hunter.jpg", "city-camera.jpg",
    ]

    private func photoFace(deck: L16CollDeck, index: Int) -> some View {
        let path: String = Self.pictures[index % Self.pictures.count]
        return ZStack {
            CheinColor.surface
            CheinPicture(path)
        }
    }

    /// `.cb-card.locked`: striped placeholder; tapping explains how to unlock.
    private func lockedCard() -> some View {
        L16CollCardButton(haptic: .light) {
            bus.say(CheinCopy(zh: "继续探索解锁", en: "Keep exploring to unlock"), lang: lang)
        } label: {
            ZStack(alignment: .bottomLeading) {
                L16CollHatch()
                Text(CheinCopy(zh: "未解锁", en: "Locked").text(lang))
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
                    .padding(CheinRadius.xs * 0.75)
            }
            .frame(maxWidth: .infinity)
            .aspectRatio(3.0 / 4.0, contentMode: .fit)
            .clipShape(CheinRadius.continuous(CheinRadius.card))
            .contentShape(CheinRadius.continuous(CheinRadius.card))
        }
        .accessibilityLabel(Text(CheinCopy(zh: "未解锁", en: "Locked").text(lang)))
        .accessibilityHint(Text(CheinCopy(zh: "继续探索解锁", en: "Keep exploring to unlock").text(lang)))
    }
}

/// Card button: `.cb-card:active { transform: scale(.95) }` plus a haptic per tap.
private struct L16CollCardButton<Label: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let haptic: CheinHaptic
    private let action: () -> Void
    private let label: () -> Label
    @State private var taps = 0

    init(haptic: CheinHaptic, action: @escaping () -> Void, @ViewBuilder label: @escaping () -> Label) {
        self.haptic = haptic
        self.action = action
        self.label = label
    }

    var body: some View {
        let button = Button {
            taps += 1
            action()
        } label: {
            label()
        }
        .cheinHaptic(haptic, trigger: taps)

        if reduceMotion {
            button.buttonStyle(.plain)
        } else {
            button.buttonStyle(L16BadgeWallPress(scale: 0.95))
        }
    }
}

/// 45° stripes (`repeating-linear-gradient(45deg, …8px, …16px)`).
private struct L16CollHatch: View {
    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(CheinColor.surface))
            let stripe = CheinRadius.xs
            var x = -size.height
            while x < size.width + size.height {
                var path = Path()
                path.move(to: CGPoint(x: x, y: size.height))
                path.addLine(to: CGPoint(x: x + stripe, y: size.height))
                path.addLine(to: CGPoint(x: x + stripe + size.height, y: 0))
                path.addLine(to: CGPoint(x: x + size.height, y: 0))
                path.closeSubpath()
                context.fill(path, with: .color(CheinColor.secondaryFill.opacity(0.35)))
                x += stripe * 2
            }
        }
        .accessibilityHidden(true)
    }
}

/// 我的城市收藏 → sc-collection. Collectibles are not open in 1.0 (server switch `collectibles`, no live provider):
/// Release and live Debug sessions draw no entry; only previews and the offline review host (samples allowed) do.
enum L16CollectiblesEntry {
    static var isShown: Bool { CheinData.samplesAllowed }
}
