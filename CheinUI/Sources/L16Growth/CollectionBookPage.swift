import SwiftUI
import CheinDesign

private struct CollectionDeck: Identifiable {
    let id: String
    let title: CheinCopy
    let names: [CheinCopy]
    let locked: Int
    let seal: Bool
}

struct CollectionBookPage: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var bus: L16Bus
    let state: String
    let deck: String?
    @State private var phase: String

    private let decks: [CollectionDeck] = [
        CollectionDeck(id: "seal", title: CheinCopy(zh: "印章", en: "Stamps"), names: [
            CheinCopy(zh: "外滩", en: "The Bund"), CheinCopy(zh: "老码头", en: "Old Dock"), CheinCopy(zh: "豫园", en: "Yu Garden"),
            CheinCopy(zh: "武康路", en: "Wukang Rd"), CheinCopy(zh: "外白渡桥", en: "Garden Bridge"), CheinCopy(zh: "思南公馆", en: "Sinan Mansions"),
            CheinCopy(zh: "四行仓库", en: "Four Banks Warehouse"), CheinCopy(zh: "新天地", en: "Xintiandi"), CheinCopy(zh: "田子坊", en: "Tianzifang"),
        ], locked: 3, seal: true),
        CollectionDeck(id: "badge", title: CheinCopy(zh: "徽章", en: "Badges"), names: [
            CheinCopy(zh: "开始在场", en: "Start Being Here"), CheinCopy(zh: "初探", en: "First look"), CheinCopy(zh: "夜行者", en: "Night walker"),
            CheinCopy(zh: "老建筑通", en: "Old building expert"), CheinCopy(zh: "一日三城", en: "Three Cities in a Day"), CheinCopy(zh: "雨中漫游", en: "Rainy roam"),
        ], locked: 4, seal: false),
        CollectionDeck(id: "post", title: CheinCopy(zh: "明信片", en: "Postcards"), names: [
            CheinCopy(zh: "外滩夜色", en: "Bund at night"), CheinCopy(zh: "苏州河", en: "Suzhou Creek"), CheinCopy(zh: "梧桐区", en: "Plane tree district"),
            CheinCopy(zh: "老码头", en: "Old Dock"), CheinCopy(zh: "豫园灯会", en: "Yu Garden Lantern Festival"), CheinCopy(zh: "北外滩", en: "North Bund"),
        ], locked: 2, seal: false),
        CollectionDeck(id: "char", title: CheinCopy(zh: "角色卡", en: "Role card"), names: [
            CheinCopy(zh: "夜行侦探", en: "Night Walk Detective"), CheinCopy(zh: "钟表匠老周", en: "Watchmaker Lao Zhou"),
            CheinCopy(zh: "林小姐", en: "Ms. Lin"), CheinCopy(zh: "邮差阿福", en: "Postman A-Fu"),
        ], locked: 4, seal: false),
    ]

    init(state: String, deck: String?) {
        self.state = state
        self.deck = deck
        _phase = State(initialValue: state)
    }

    private var ordered: [CollectionDeck] {
        guard let deck, decks.contains(where: { $0.id == deck }) else { return decks }
        return decks.filter { $0.id == deck } + decks.filter { $0.id != deck }
    }

    var body: some View {
        L16Page(title: CheinCopy(zh: "收集册", en: "Collection")) {
            switch phase {
            case "loading":
                L16Skeleton(rows: 3)
            case "empty":
                L16Status(
                    symbol: "star",
                    title: CheinCopy(zh: "收集册还是空的", en: "Your Collection is empty"),
                    detail: CheinCopy(zh: "完成第一次打卡，就会收到第一枚印章。", en: "Complete your first check-in to get your first stamp."),
                    actionTitle: CheinCopy(zh: "开始漫游", en: "Start roaming")
                ) { bus.push(CheinLink.to("play-hub"), lang: lang) }
            case "normal":
                ForEach(ordered) { item in
                    deckView(item)
                }
            default:
                EmptyView()
            }
        }
        .l16EdgeBack()
    }

    private func deckView(_ item: CollectionDeck) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            HStack(alignment: .firstTextBaseline) {
                Text(item.title.text(lang))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: CheinSpace.side)
                Text("\(item.names.count) / \(item.names.count + item.locked)")
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CheinRadius.s), count: 3), spacing: CheinRadius.s) {
                ForEach(item.names.indices, id: \.self) { i in
                    card(item.names[i], deck: item, index: i, locked: false)
                }
                ForEach(0..<item.locked, id: \.self) { _ in
                    card(CheinCopy(zh: "未解锁", en: "Locked"), deck: item, index: 0, locked: true)
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(CheinCopy(
            zh: "\(item.title.zh)，已收集 \(item.names.count) 个，未解锁 \(item.locked) 个",
            en: "\(item.title.en), \(CheinCopy(zh: "已收集", en: "Collected").en) \(item.names.count)\(CheinCopy(zh: "个", en: " items").en), \(CheinCopy(zh: "未解锁", en: "Locked").en) \(item.locked)\(CheinCopy(zh: "个", en: " items").en)"
        ).text(lang)))
    }

    private struct LockedHatch: View {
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
                    context.fill(path, with: .color(CheinColor.secondaryFill))
                    x += stripe * 2
                }
            }
        }
    }

    private func wash(_ index: Int) -> Color {
        let tones = [CheinColor.accent, CheinColor.success, CheinColor.warning, CheinColor.sealInk, CheinColor.textSecondary]
        return tones[index % tones.count]
    }

    private func card(_ name: CheinCopy, deck: CollectionDeck, index: Int, locked: Bool) -> some View {
        L16HitButton(haptic: deck.seal && !locked ? .heavy : .selection) {
            if locked {
                bus.say(CheinCopy(zh: "继续探索解锁", en: "Keep exploring to unlock"), lang: lang)
            } else if deck.seal {
                bus.say(CheinCopy(zh: "\(name.zh) · 已盖印", en: "\(name.en) · Stamped"), lang: lang)
            } else {
                bus.say(name, lang: lang)
            }
        } label: {
            ZStack(alignment: .bottomLeading) {
                if deck.seal && !locked {
                    CheinColor.primaryFill
                    Text(String(name.zh.prefix(1)))
                        .font(.chein(.title2, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: CheinSpace.fieldHeight, height: CheinSpace.fieldHeight)
                        .background(CheinColor.sealInk, in: CheinRadius.continuous(CheinRadius.xs))
                        .rotationEffect(.degrees(-6))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .accessibilityHidden(true)
                } else if locked {
                    LockedHatch()
                } else {
                    wash(index)
                }
                Text(locked ? CheinCopy(zh: "未解锁", en: "Locked").text(lang) : name.text(lang))
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(deck.seal && !locked ? CheinColor.primaryText : (locked ? CheinColor.textTertiary : CheinColor.textPrimary))
                    .shadow(color: (deck.seal || locked) ? CheinColor.ground.opacity(0) : CheinColor.ground.opacity(0.7), radius: 4, y: 1)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(CheinRadius.xs)
            }
            .aspectRatio(3.0 / 4.0, contentMode: .fit)
            .frame(maxWidth: .infinity)
            .clipShape(CheinRadius.continuous(CheinRadius.s))
        }
        .accessibilityLabel(Text(locked
            ? CheinCopy(zh: "未解锁", en: "Locked").text(lang)
            : (deck.seal
                ? CheinCopy(zh: "印章 \(name.zh)", en: "Stamps \(name.en)").text(lang)
                : CheinCopy(zh: "\(deck.title.zh) \(name.zh)", en: "\(deck.title.en) \(name.en)").text(lang))))
    }
}
