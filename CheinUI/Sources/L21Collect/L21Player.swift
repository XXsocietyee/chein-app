import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI

// sc-collection (CapWords sticker grid, district chips) and sc-item (IKEA product page) — proto player.js.

extension View {
    func l21LargeTitle(_ large: Bool = true) -> some View {
        #if os(iOS)
        navigationBarTitleDisplayMode(large ? .large : .inline)
        #else
        self
        #endif
    }

    /// The lane's toast: one line above the bottom edge, gone after 1.6 s.
    func l21Toast(_ toast: Binding<String?>) -> some View {
        modifier(L21ToastModifier(toast: toast))
    }
}

private struct L21ToastModifier: ViewModifier {
    @Binding var toast: String?
    @Environment(\.cheinPalette) private var palette

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .bottom) {
                if let toast {
                    Text(toast)
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(palette.textPrimary)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(.regularMaterial, in: Capsule())
                        .padding(.bottom, 40)
                        .transition(.opacity)
                        .accessibilityAddTraits(.isStaticText)
                }
            }
            .animation(CheinMotion.pop, value: toast)
            .task(id: toast) {
                guard toast != nil else { return }
                try? await Task.sleep(for: .milliseconds(1600))
                toast = nil
            }
    }
}

// MARK: - sc-collection

struct L21CollectionPage: View {
    @State var state: String
    @State var district: Int
    @State var about = false
    @State var toast: String?
    @EnvironmentObject private var nav: L21Nav
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinPalette) private var palette

    init(initial: String) {
        _state = State(initialValue: initial)
        _district = State(initialValue: initial == "district" ? 1 : 0)
    }

    private func t(_ zh: String, _ en: String) -> String { lang == .en ? en : zh }
    private var samples: Bool { L21Live.samples("sc-collection") }
    private var empty: Bool { state == "empty" }

    var body: some View {
        ScrollView {
            content
                .padding(.bottom, 40)
        }
        .background(palette.ground.ignoresSafeArea())
        .navigationTitle(t("我的城市收藏", "My city collection"))
        .l21LargeTitle()
        .toolbar {
            ToolbarItem(placement: .navigation) { L21RootBackButton() }
            ToolbarItem(placement: .primaryAction) {
                Button { about = true } label: {
                    Image(systemName: "info.circle").foregroundStyle(palette.textPrimary)
                }
                .accessibilityLabel(Text(t("收藏品是什么", "What collectibles are")))
            }
        }
        .cheinSheet(isPresented: $about) { L21AboutSheet() }
        .l21Toast($toast)
    }

    @ViewBuilder private var content: some View {
        if !samples {
            CheinUnavailable()
        } else {
            switch state {
            case "loading": skeleton
            case "error":
                L21StateBox(symbol: "exclamationmark.triangle.fill", title: t("加载失败", "Couldn't load"),
                            detail: t("收藏没有加载出来，检查网络后重试", "Your collection didn't load. Check the network and try again."),
                            actionTitle: t("重试", "Try again")) { state = "normal" }
            case "signed-out":
                L21StateBox(symbol: "person.fill", title: t("登录后查看", "Sign in to view"),
                            detail: t("登录后查看你在城市里找到的收藏品", "Sign in to see the collectibles you found in the city"),
                            actionTitle: t("登录", "Sign in")) { nav.open("login") }
            default: collection
            }
        }
    }

    private var skeleton: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 22) {
            ForEach(0..<9, id: \.self) { _ in
                RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous)
                    .fill(palette.surface)
                    .frame(height: 120)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, 18)
        .accessibilityLabel(Text(t("正在加载", "Loading")))
    }

    private var items: [L21Item] { L21Sample.items }
    private var foundCount: Int { empty ? 0 : items.filter(\.isFound).count }

    private var shown: [L21Item] {
        guard district > 0, L21Sample.districts.indices.contains(district) else { return items }
        let name = L21Sample.districts[district].zh
        return items.filter { $0.district.zh == name }
    }

    private var collection: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            chips.padding(.top, 10)
            if empty {
                Text(t("还没有收藏。去附近的店里找找看，到店就能收下", "Nothing yet. Look in shops nearby — you collect them on site."))
                    .font(.chein(.footnote))
                    .foregroundStyle(palette.textSecondary)
                    .multilineTextAlignment(.center)
                    .l21Wrap()
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 22)
                    .padding(.top, 14)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 22) {
                ForEach(shown) { item in
                    L21CollectionCell(item: item, got: !empty && item.isFound) {
                        nav.open("sc-item", state: cellState(item), params: ["id": item.id])
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, 18)
            .padding(.bottom, 30)
            L21Foot(text: t("收藏品不能买卖或转让，只能到店收下", "Collectibles can't be bought, sold or traded — only collected on site."), centered: true)
                .padding(.horizontal, CheinSpace.side)
        }
    }

    private func cellState(_ item: L21Item) -> String {
        let got = !empty && item.isFound
        if got { return item.rarity == .hidden ? "hidden" : (item.rarity == .limited ? "limited" : "normal") }
        return item.rarity == .hidden ? "locked-hidden" : "locked"
    }

    private var header: some View {
        VStack(spacing: 10) {
            HStack {
                Menu {
                    Button(t("上海", "Shanghai")) { toast = t("已在上海", "Already in Shanghai") }
                    Button(t("杭州", "Hangzhou")) { toast = t("杭州 · 已找到 0 / 6", "Hangzhou · 0 / 6 found") }
                    Button(t("纽约", "New York")) { toast = t("纽约 · 已找到 0 / 9", "New York · 0 / 9 found") }
                } label: {
                    HStack(spacing: 4) {
                        Text(t("上海", "Shanghai")).font(.chein(.body, weight: .semibold))
                        Image(systemName: "chevron.down").font(.chein(.caption, weight: .bold))
                    }
                    .foregroundStyle(palette.textPrimary)
                    .frame(minHeight: CheinHit.minimum)
                }
                .accessibilityLabel(Text(t("选择城市，上海", "Choose city, Shanghai")))
                Spacer(minLength: 8)
                (Text(t("已找到 ", "Found ")).foregroundStyle(palette.textSecondary)
                 + Text("\(foundCount)").foregroundStyle(palette.textPrimary).fontWeight(.semibold)
                 + Text(" / \(items.count)").foregroundStyle(palette.textSecondary))
                    .font(.chein(.subhead))
            }
            L21ProgressBar(fraction: items.isEmpty ? 0 : Double(foundCount) / Double(items.count))
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var chips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(L21Sample.districts.indices, id: \.self) { index in
                    L21DistrictChip(title: L21Sample.districts[index].text(lang), selected: index == district) {
                        district = index
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
        .cheinHaptic(.selection, trigger: district)
    }
}

struct L21ProgressBar: View {
    let fraction: Double
    @Environment(\.cheinPalette) private var palette

    var body: some View {
        Capsule()
            .fill(palette.raised)
            .frame(height: 6)
            .overlay {
                Capsule()
                    .fill(palette.textPrimary)
                    .scaleEffect(x: max(0.001, min(1, fraction)), y: 1, anchor: .leading)
            }
            .accessibilityElement()
            .accessibilityLabel(Text("\(Int((fraction * 100).rounded()))%"))
    }
}

struct L21DistrictChip: View {
    let title: String
    let selected: Bool
    let action: () -> Void
    @Environment(\.cheinPalette) private var palette

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.chein(.subhead, weight: .medium))
                .foregroundStyle(selected ? palette.primaryText : palette.textPrimary)
                .padding(.horizontal, 14)
                .frame(minHeight: 34)
                .background(selected ? palette.primaryFill : palette.surface, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.cheinPill)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

struct L21CollectionCell: View {
    let item: L21Item
    let got: Bool
    let action: () -> Void
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinPalette) private var palette

    private func t(_ zh: String, _ en: String) -> String { lang == .en ? en : zh }

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                L21Sticker(art: item.art, size: 84, silhouette: !got)
                    .overlay(alignment: .topTrailing) {
                        if item.rarity != .common {
                            L21Chip.rarity(item.rarity, lang: lang).offset(x: 10, y: -6)
                        }
                    }
                Text(got ? item.name.text(lang) : "？？？")
                    .font(.chein(.subhead, weight: .bold))
                    .foregroundStyle(got ? palette.textPrimary : palette.textSecondary)
                    .multilineTextAlignment(.center)
                    .l21Wrap()
                Text(item.rarity == .hidden && !got ? t("藏在某家店里", "Hidden in a shop") : item.shop.text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(palette.textSecondary)
                    .multilineTextAlignment(.center)
                    .l21Wrap()
                    .padding(.top, -5)
            }
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(.cheinCard)
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(Text(got ? item.name.text(lang) + "，" + item.shop.text(lang) : t("还没找到，", "Not found yet, ") + item.shop.text(lang)))
    }
}

/// `scp-about`: what collectibles are.
struct L21AboutSheet: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss

    private func t(_ zh: String, _ en: String) -> String { lang == .en ? en : zh }

    var body: some View {
        L21RowsSheet(title: t("收藏品是什么", "What collectibles are"), rows: [
            ("mappin.and.ellipse", t("店家扫的真东西", "Real things, scanned by the shop"), t("每一件都是店里真实存在的招牌，到店才能在 AR 里找到", "Each one is a real signature object; you find it in AR in the shop")),
            ("lock", t("不能买卖，不能转让", "Can't be bought, sold or traded"), t("不是数字藏品，没有区块链，也不能花钱得到", "Not an NFT, no blockchain, and money can't get one")),
            ("sparkles", t("限时和隐藏款", "Limited and hidden"), t("限时的只在某些日子出现；隐藏款满足条件才出现，不靠抽奖", "Limited ones appear on some days; hidden ones appear when a condition is met — never by lottery"))
        ], button: t("知道了", "Got it")) { dismiss() }
    }
}

/// A C sheet: title, one group of icon rows, one primary button.
struct L21RowsSheet: View {
    let title: String
    let rows: [(String, String, String)]
    var foot: String? = nil
    let button: String
    let action: () -> Void
    @Environment(\.cheinPalette) private var palette

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text(title)
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(palette.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.bottom, 16)
                L21Group {
                    ForEach(rows.indices, id: \.self) { index in
                        if index > 0 { L21Hairline(inset: 60) }
                        L21Row(title: rows[index].1, subtitle: rows[index].2.isEmpty ? nil : rows[index].2) { L21RowIcon(symbol: rows[index].0) }
                    }
                }
                if let foot { L21Foot(text: foot) }
                CheinCapsuleButton(button, haptic: .light, action: action)
                    .padding(.top, 14)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, 28)
            .padding(.bottom, 14)
        }
        .background(palette.sheet.ignoresSafeArea())
    }
}

// MARK: - sc-item

struct L21ItemPage: View {
    let state: String
    let itemID: String?
    @State var confirmDelete = false
    @State var maps = false
    @State var toast: String?
    @EnvironmentObject private var nav: L21Nav
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinPalette) private var palette
    @Environment(\.openURL) private var openURL

    private func t(_ zh: String, _ en: String) -> String { lang == .en ? en : zh }
    private var samples: Bool { L21Live.samples("sc-item") }
    private var locked: Bool { state == "locked" || state == "locked-hidden" }

    private static let stateItems = ["normal": "c1", "hidden": "c9", "limited": "c2", "locked": "c8", "locked-hidden": "c9"]

    private var item: L21Item? { L21Sample.item(itemID ?? Self.stateItems[state]) }

    var body: some View {
        ScrollView {
            if samples, let item {
                page(item)
            } else {
                CheinUnavailable()
            }
        }
        .background(palette.ground.ignoresSafeArea())
        .navigationTitle("")
        .l21LargeTitle(false)
        .toolbar {
            ToolbarItem(placement: .navigation) { L21RootBackButton() }
            if samples {
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button(t("删除找到记录", "Delete find record"), role: .destructive) { confirmDelete = true }
                        Button(t("举报问题", "Report a problem")) { nav.open("report") }
                    } label: {
                        Image(systemName: "ellipsis").foregroundStyle(palette.textPrimary)
                    }
                    .accessibilityLabel(Text(t("更多", "More")))
                }
            }
        }
        .cheinAlert(t("删除这条找到记录？", "Delete this find record?"),
                    message: t("收藏品还在，只是不再显示你是哪天、在哪找到的", "The collectible stays; it just no longer shows when and where you found it."),
                    isPresented: $confirmDelete,
                    actions: [CheinPopupAction(t("删除", "Delete"), role: .destructive) { toast = t("已删除找到记录", "Find record deleted") }])
        .l21Toast($toast)
    }

    private func page(_ item: L21Item) -> some View {
        let hidden = item.rarity == .hidden
        let foundAt: CheinCopy? = state == "hidden" ? CheinCopy(zh: "12月18日 20:31", en: "Dec 18 20:31") : item.found
        let number: Int? = state == "hidden" ? 4 : item.number
        return VStack(alignment: .leading, spacing: 0) {
            hero(item, gold: hidden && !locked)
            VStack(alignment: .leading, spacing: 0) {
                Text(locked ? "？？？" : item.name.text(lang))
                    .font(.chein(.title1, weight: .bold))
                    .foregroundStyle(palette.textPrimary)
                    .l21Wrap()
                    .accessibilityAddTraits(.isHeader)
                HStack(spacing: 6) {
                    L21Chip.rarity(item.rarity, window: item.window, lang: lang)
                    if !locked { L21Chip(title: t("已收下", "Collected"), tone: .green) }
                }
                .padding(.top, 10)
                story(item)
                    .padding(.top, 14)
                if !(locked && hidden) { whereGroup(item) }
                if !locked, let foundAt { whenGroup(foundAt, number: number) }
                L21Foot(text: t("收藏品不能买卖或转让", "Collectibles can't be bought, sold or traded"))
                    .padding(.top, 12)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, 18)
            .padding(.bottom, 48)
        }
        .l21MapsSheet(isPresented: $maps, title: item.shop.text(lang), query: item.address.zh, lang: lang) { openURL($0) }
    }

    private func hero(_ item: L21Item, gold: Bool) -> some View {
        ZStack(alignment: .bottom) {
            RadialGradient(colors: [palette.raised, palette.ground], center: .init(x: 0.5, y: 0.45), startRadius: 0, endRadius: 300)
            ZStack {
                if !locked { L21Glow(gold: gold) }
                L21Sticker(art: item.art, size: 190, silhouette: locked)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            if !locked {
                HStack(spacing: 10) {
                    L21HeroPill(symbol: "camera.fill", title: t("在 AR 里看看", "View in AR")) {
                        nav.open("sc-find", state: "already", params: ["id": item.id])
                    }
                    L21HeroPill(symbol: "sparkles", title: t("转一转", "Turn it")) {
                        nav.open("sc-find", state: "object", params: ["id": item.id])
                    }
                }
                .padding(.bottom, 16)
            }
        }
        .frame(height: 320)
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder private func story(_ item: L21Item) -> some View {
        if locked {
            VStack(alignment: .leading, spacing: 4) {
                if item.rarity == .hidden, let hint = item.hint {
                    Text(hint.text(lang)).l21Wrap()
                }
                Text(t("找到后才能看到它的故事", "Find it to read its story")).l21Wrap()
            }
            .font(.chein(.body))
            .foregroundStyle(palette.textSecondary)
        } else {
            Text(item.story.text(lang))
                .font(.chein(.body))
                .foregroundStyle(palette.textPrimary)
                .lineSpacing(5)
                .l21Wrap()
        }
    }

    private func whereGroup(_ item: L21Item) -> some View {
        let isShop = item.shop.zh == "河畔咖啡"
        return VStack(alignment: .leading, spacing: 0) {
            L21Label(text: locked ? t("在哪能找到", "Where to find it") : t("在哪找到的", "Where you found it"))
            L21Group {
                if isShop {
                    L21Row(title: item.shop.text(lang), subtitle: item.address.text(lang), action: { nav.open("poi-detail", params: ["id": "m1"]) }) {
                        CheinPicture(L21Sample.shopPicture)
                            .frame(width: 40, height: 40)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                } else {
                    L21Row(title: item.shop.text(lang), subtitle: item.address.text(lang)) { L21RowIcon(symbol: "mappin") }
                }
                L21Hairline(inset: 60)
                L21Row(title: t("导航过去", "Directions"), action: { maps = true }) { L21RowIcon(symbol: "map") }
            }
        }
    }

    private func whenGroup(_ found: CheinCopy, number: Int?) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            L21Label(text: t("哪天找到的", "When you found it"))
            L21Group {
                L21Row(title: found.text(lang), subtitle: number.map { t("收藏编号 #\($0)", "Collector no. #\($0)") }) {
                    L21RowIcon(symbol: "calendar")
                }
            }
            L21Foot(text: t("只有你自己看得到。可以在右上角「…」里删掉这条找到记录", "Only you can see this. Delete the find record from … at the top right."))
        }
    }
}

/// `.sc-hero .pills button`.
struct L21HeroPill: View {
    let symbol: String
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.horizontal, 16)
                .frame(minHeight: 38)
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().strokeBorder(CheinColor.textPrimary.opacity(0.22), lineWidth: 0.5))
        }
        .buttonStyle(.cheinPill)
    }
}

#if DEBUG
private struct L21PreviewStack<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View {
        NavigationStack { content }
            .environmentObject(L21Nav())
            .preferredColorScheme(.dark)
    }
}

#Preview("sc-collection normal") { L21PreviewStack { L21CollectionPage(initial: "normal") } }
#Preview("sc-collection district") { L21PreviewStack { L21CollectionPage(initial: "district") } }
#Preview("sc-collection empty") { L21PreviewStack { L21CollectionPage(initial: "empty") } }
#Preview("sc-collection loading") { L21PreviewStack { L21CollectionPage(initial: "loading") } }
#Preview("sc-collection error") { L21PreviewStack { L21CollectionPage(initial: "error") } }
#Preview("sc-collection signed-out") { L21PreviewStack { L21CollectionPage(initial: "signed-out") } }
#Preview("sc-item normal") { L21PreviewStack { L21ItemPage(state: "normal", itemID: nil) } }
#Preview("sc-item hidden") { L21PreviewStack { L21ItemPage(state: "hidden", itemID: nil) } }
#Preview("sc-item limited") { L21PreviewStack { L21ItemPage(state: "limited", itemID: nil) } }
#Preview("sc-item locked") { L21PreviewStack { L21ItemPage(state: "locked", itemID: nil) } }
#Preview("sc-item locked-hidden") { L21PreviewStack { L21ItemPage(state: "locked-hidden", itemID: nil) } }
#endif

/// The leading back at the lane's root (opened as a route from another lane or a link): a pushed page has the system
/// back instead, so this draws nothing there.
struct L21RootBackButton: View {
    @Environment(\.cheinPushedPage) private var pushed
    @EnvironmentObject private var nav: L21Nav

    var body: some View {
        if !pushed {
            CheinBackButton { nav.back() }
        }
    }
}
