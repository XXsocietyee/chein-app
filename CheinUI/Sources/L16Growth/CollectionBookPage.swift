import SwiftUI
import CheinDesign
import CheinAssets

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
                    detail: CheinCopy(zh: "完成第一次打卡，就会收到第一枚印章。", en: "Complete your first check-in to get your first stamp."),
                    actionTitle: CheinCopy(zh: "开始漫游", en: "Start roaming")
                ) { bus.push(CheinLink.to("play-hub"), lang: lang) }
            case "error":
                // State gap (create area): the book is the player's own collection; the request can fail.
                L16BadgeWallStateBox(
                    symbol: "exclamationmark.triangle",
                    title: CheinCopy(zh: "加载失败", en: "Couldn't load"),
                    detail: CheinCopy(zh: "收集册没有加载出来，检查网络后重试", en: "Your Collection didn't load. Check your connection and try again."),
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
                counts
                ForEach(Array(ordered.enumerated()), id: \.element.id) { index, item in
                    L16Arrive(index: index) {
                        deckView(item)
                    }
                    // `.lt { margin-bottom: 20px }` above the first deck: 4 pt on top of the page stack gap.
                    .padding(.top, index == 0 ? CheinRadius.xs / 2 : 0)
                }
            default:
                EmptyView()
            }
        }
    }

    /// Reference 12-20: the four deck totals in equal columns above the decks (9 印章 · 6 徽章 · 6 明信片 · 4 角色卡).
    private var counts: some View {
        HStack(alignment: .top, spacing: CheinRadius.s) {
            ForEach(decks) { item in
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(item.names.count)")
                        .font(.chein(.title1, weight: .bold).monospacedDigit())
                        .foregroundStyle(CheinColor.textPrimary)
                    Text(item.title.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinRadius.s)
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
                    .font(.chein(.title3, weight: .bold))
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
        // `.cb-deck { margin-bottom: 22px }` = 6 pt + the page stack gap.
        .padding(.bottom, CheinRadius.xs - 2)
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
            ZStack(alignment: deck.seal ? .bottom : .bottomLeading) {
                if deck.seal {
                    sealFace(name, index: index)
                } else {
                    photoFace(deck: deck, index: index)
                }
                Text(name.text(lang))
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(deck.seal ? CheinColor.textSecondary : CheinColor.textPrimary)
                    .shadow(color: deck.seal ? Color.clear : CheinColor.ground.opacity(0.7), radius: CheinRadius.xs / 2, y: 1)
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(deck.seal ? .center : .leading)
                    .padding(CheinRadius.xs * 0.75)
                    .padding(.bottom, deck.seal ? CheinRadius.s : 0)
            }
            .frame(maxWidth: .infinity)
            .aspectRatio(3.0 / 4.0, contentMode: .fit)
            .clipShape(CheinRadius.continuous(CheinRadius.s))
            .contentShape(CheinRadius.continuous(CheinRadius.s))
        }
        .accessibilityLabel(Text(lang == .en ? "\(deck.one.en) \(name.en)" : "\(deck.one.zh) \(name.zh)"))
    }

    /// Reference 12-20 `.cb-seal`: the dark card surface with a 朱砂方印 (46 % of the card width, slight tilt) above
    /// the centred place name.
    private func sealFace(_ name: CheinCopy, index: Int) -> some View {
        GeometryReader { geo in
            let w = geo.size.width * 0.46
            let tilts: [Double] = [-4, 3, -2, 4, -3]
            ZStack {
                CheinColor.surface
                CheinSeal(String(name.zh.prefix(1)), size: w, rotation: tilts[index % tilts.count])
                    .offset(y: -geo.size.height * 0.08)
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
            .clipShape(CheinRadius.continuous(CheinRadius.s))
            .contentShape(CheinRadius.continuous(CheinRadius.s))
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
