import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI

// sc-find — full-screen cover (type E): Apple Store "placing an object" (Close · AR | 物体 · help, coaching glyph,
// 需要更多光线 capsule), Best Buy chips over the placed object, CapWords sticker result after collecting (proto
// player.js `find`). The prototype's timed coaching hand-off is a tap here: the plane is "found" when the player taps,
// never on a timer. The object view follows the finger 1:1.

struct L21FindPage: View {
    @State var state: String
    let itemID: String?
    let isRoot: Bool
    @State var consentAsked = false
    @State var consentOpen: Bool
    @State var helpOpen = false
    @State var storyOpen = false
    @State var mapsOpen = false
    @State var following = false
    @State var angle: Double = 0
    @State var dragStart: Double?
    @State var collectTick = 0
    @State var toast: String?
    @EnvironmentObject private var nav: L21Nav
    @Environment(\.cheinLang) private var lang
    @Environment(\.openURL) private var openURL

    init(initial: String, itemID: String? = nil, isRoot: Bool = false) {
        _state = State(initialValue: initial)
        _consentOpen = State(initialValue: initial == "consent")
        self.itemID = itemID
        self.isRoot = isRoot
    }

    private func t(_ zh: String, _ en: String) -> String { lang == .en ? en : zh }
    private var samples: Bool { L21Live.samples("sc-find") }

    private var item: L21Item? {
        switch state {
        case "hidden": L21Sample.item("c9")
        case "ended": L21Sample.item("c2")
        default: L21Sample.item(itemID ?? "c1")
        }
    }

    private var isResult: Bool { state == "collected" || state == "hidden" }

    var body: some View {
        ZStack {
            ground
            if samples, let item {
                layers(item)
            } else {
                VStack(spacing: 0) {
                    topBar(segmented: false)
                    CheinUnavailable()
                    Spacer(minLength: 0)
                }
            }
        }
        .environment(\.cheinPalette, .player)
        .preferredColorScheme(.dark)
        .cheinHaptic(.success, trigger: collectTick)
        .cheinSheet(isPresented: $consentOpen) { L21ConsentSheet { keep in decide(keep: keep) } }
        .cheinSheet(isPresented: $helpOpen) { L21FindHelpSheet() }
        .cheinSheet(isPresented: $storyOpen) {
            if let item { L21StorySheet(item: item) }
        }
        .l21MapsSheet(isPresented: $mapsOpen, title: item?.shop.text(lang) ?? "", query: item?.address.zh ?? "", lang: lang) { openURL($0) }
        .l21Toast($toast)
    }

    @ViewBuilder private var ground: some View {
        if isResult {
            RadialGradient(colors: [CheinPalette.player.raised, CheinColor.d20Ink.opacity(state == "hidden" ? 0.5 : 0), .black],
                           center: .init(x: 0.5, y: 0.36), startRadius: 0, endRadius: 420)
                .ignoresSafeArea()
        } else {
            L21CameraGround(dim: state == "not-here" || state == "ended", stage: state == "object" || !samples)
        }
    }

    private func close() { nav.close(rootCover: isRoot) }

    private func topBar(segmented: Bool) -> some View {
        HStack {
            CheinGlassClose { close() }
            Spacer(minLength: 8)
            if segmented {
                CheinSegmentedChoice(t("模式", "Mode"), selection: Binding(
                    get: { state == "object" ? 1 : 0 },
                    set: { state = $0 == 1 ? "object" : "placed" }
                ), options: [(0, "AR"), (1, t("物体", "Object"))])
                .frame(width: 150)
            }
            Spacer(minLength: 8)
            if !isResult {
                L21GlassButton(symbol: "info", label: t("帮助", "Help")) { helpOpen = true }
            } else {
                Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, 8)
    }

    @ViewBuilder private func layers(_ item: L21Item) -> some View {
        switch state {
        case "coaching", "low-light": coaching
        case "object": objectStage(item)
        case "collected", "hidden": result(item)
        case "not-here", "ended": card(item)
        default: placed(item)
        }
    }

    // MARK: coaching

    private var coaching: some View {
        ZStack {
            Button { state = "placed" } label: { Color.clear.contentShape(Rectangle()) }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(t("找到桌面", "Surface found")))
            VStack(spacing: 14) {
                Image(systemName: "move.3d")
                    .font(.chein(.largeTitle, weight: .regular))
                    .imageScale(.large)
                    .accessibilityHidden(true)
                Text(state == "low-light" ? t("光线太暗，靠近灯一点", "Too dark — move closer to a light") : t("继续移动 iPhone", "Keep moving iPhone"))
                    .font(.chein(.body, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .shadow(color: .black.opacity(0.6), radius: 6, y: 1)
            }
            .foregroundStyle(CheinColor.textPrimary)
            .allowsHitTesting(false)
            VStack(spacing: 0) {
                topBar(segmented: true)
                if state == "low-light" { capsule(t("需要更多光线", "More light needed")).padding(.top, 12) }
                Spacer(minLength: 0)
                fine(t("对着桌面或地面慢慢移动", "Move slowly over a table or the floor"))
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.bottom, 30)
            }
        }
    }

    private func capsule(_ text: String) -> some View {
        Text(text)
            .font(.chein(.footnote, weight: .semibold))
            .foregroundStyle(CheinColor.textPrimary)
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(.ultraThinMaterial, in: Capsule())
    }

    private func fine(_ text: String) -> some View {
        Text(text)
            .font(.chein(.footnote))
            .foregroundStyle(CheinColor.textPrimary.opacity(0.7))
            .multilineTextAlignment(.center)
            .l21Wrap()
            .frame(maxWidth: .infinity)
    }

    // MARK: placed (normal / consent / already)

    private func placed(_ item: L21Item) -> some View {
        let already = state == "already"
        return VStack(spacing: 0) {
            topBar(segmented: true)
            Spacer(minLength: 0)
            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    L21GlassButton(symbol: "info", label: t("它的故事", "Its story"), diameter: 40) { storyOpen = true }
                    L21GlassButton(symbol: "sparkles", label: t("转一转", "Turn it"), diameter: 40) { state = "object" }
                    L21GlassButton(symbol: "camera", label: t("拍一张", "Take a photo"), diameter: 40) { toast = t("已存到相册", "Saved to Photos") }
                }
                .padding(.bottom, 14)
                HStack(spacing: 8) {
                    L21Sticker(art: item.art, size: 24)
                    Text(item.name.text(lang) + " · " + item.rarity.label.text(lang))
                        .font(.chein(.subhead, weight: .semibold))
                }
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.leading, 8)
                .padding(.trailing, 12)
                .padding(.vertical, 6)
                .background(.ultraThinMaterial, in: Capsule())
                .padding(.bottom, 12)
                .accessibilityElement(children: .combine)
                L21Sticker(art: item.art, size: 170)
                Ellipse()
                    .fill(RadialGradient(colors: [.black.opacity(0.6), .clear], center: .center, startRadius: 0, endRadius: 75))
                    .frame(width: 150, height: 26)
                    .padding(.top, -10)
                    .accessibilityHidden(true)
            }
            Spacer(minLength: 0)
            VStack(spacing: 10) {
                fine(already ? t("你在 12月18日 已经收下了它", "You collected it on Dec 18") : t("你在店里，可以收下它", "You're in the shop — you can collect it"))
                if already {
                    CheinCapsuleButton(t("看看收藏", "See my collection")) { nav.show("sc-collection") }
                } else {
                    CheinCapsuleButton(t("收下", "Collect"), haptic: .light) { collect() }
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, 30)
        }
    }

    private func collect() {
        guard consentAsked else {
            consentOpen = true
            return
        }
        collectTick += 1
        state = "collected"
    }

    private func decide(keep: Bool) {
        consentAsked = true
        consentOpen = false
        if !keep { toast = t("已收下，没有记录地点", "Collected — no place recorded") }
        collectTick += 1
        state = "collected"
    }

    // MARK: object

    private func objectStage(_ item: L21Item) -> some View {
        VStack(spacing: 0) {
            topBar(segmented: true)
            Spacer(minLength: 0)
            VStack(spacing: 0) {
                L21Sticker(art: item.art, size: 200)
                    .rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
                Ellipse()
                    .fill(RadialGradient(colors: [.black.opacity(0.6), .clear], center: .center, startRadius: 0, endRadius: 75))
                    .frame(width: 150, height: 26)
                    .padding(.top, -10)
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
            .gesture(rotate)
            .accessibilityElement()
            .accessibilityLabel(Text(item.name.text(lang)))
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: angle = min(75, angle + 25)
                case .decrement: angle = max(-75, angle - 25)
                @unknown default: break
                }
            }
            Spacer(minLength: 0)
            VStack(spacing: 10) {
                fine(t("左右拖动转一转", "Drag left or right to turn it"))
                CheinCapsuleButton(t("放回店里", "Put it back")) { state = "placed" }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, 30)
        }
    }

    private var rotate: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                let start = dragStart ?? angle
                if dragStart == nil { dragStart = angle }
                angle = max(-75, min(75, start + value.translation.width * 0.6))
            }
            .onEnded { _ in dragStart = nil }
    }

    // MARK: result

    private func result(_ item: L21Item) -> some View {
        let gold = state == "hidden"
        return ZStack(alignment: .topTrailing) {
            VStack(spacing: 0) {
                topBar(segmented: false)
                Spacer(minLength: 0)
                VStack(spacing: 0) {
                    ZStack {
                        L21Glow(gold: gold)
                        L21Sticker(art: item.art, size: 170)
                    }
                    .frame(height: 220)
                    Text(item.name.text(lang))
                        .font(.chein(.title1, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .padding(.top, 30)
                        .accessibilityAddTraits(.isHeader)
                    Text(item.shop.text(lang) + " · " + t("上海", "Shanghai") + " · " + item.district.text(lang))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                        .padding(.top, 4)
                    if gold {
                        L21Chip.rarity(.hidden, lang: lang).padding(.top, 10)
                    }
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark").accessibilityHidden(true)
                        Text(t("已收进我的城市收藏", "Added to my city collection"))
                        Text(verbatim: "·").accessibilityHidden(true)
                        Text(t("收藏编号 #\(gold ? 4 : (item.number ?? 0))", "Collector no. #\(gold ? 4 : (item.number ?? 0))"))
                    }
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(CheinColor.textPrimary.opacity(0.08), in: Capsule())
                    .padding(.top, 14)
                    .accessibilityElement(children: .combine)
                }
                .padding(.horizontal, 28)
                Spacer(minLength: 0)
                CheinCapsuleButton(t("看看我的收藏", "See my collection")) { nav.show("sc-collection") }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.bottom, 30)
            }
            L21CollectSeal(date: t("12.18 · 上海", "12.18 · Shanghai"))
                .padding(.trailing, 46)
                .padding(.top, 140)
        }
    }

    // MARK: not-here / ended

    private func card(_ item: L21Item) -> some View {
        VStack(spacing: 0) {
            topBar(segmented: true)
            Spacer(minLength: 0)
            if state == "not-here" {
                L21CameraCard(kicker: t("还差一步", "One more step"), kickerTone: CheinPalette.merchant.destructive,
                              title: t("要到店里才能收下", "Collect it in the shop"),
                              message: t("它只在店里出现。你现在离那儿 1.2 公里，可以先看看它。", "It only appears in the shop. You're 1.2 km away — you can look at it first.") + "\n" + item.shop.text(lang)) {
                    HStack(spacing: 10) {
                        CheinCapsuleButton(t("先看看它", "Look first"), kind: .secondary, haptic: .light) {
                            nav.open("sc-item", state: "locked", params: ["id": item.id])
                        }
                        CheinCapsuleButton(t("导航过去", "Directions")) { mapsOpen = true }
                    }
                }
            } else {
                L21CameraCard(kicker: t("限时", "Limited"), kickerTone: CheinPalette.merchant.destructive,
                              title: t("这一期已经结束", "This run has ended"),
                              message: t("「走马灯」12月1日–15日限定 · 下一期会提醒你", "Lantern is Dec 1–15 only · we will remind you next time")) {
                    HStack(spacing: 10) {
                        CheinCapsuleButton(t("看看我的收藏", "My collection"), kind: .secondary, haptic: .light) { nav.show("sc-collection") }
                        CheinCapsuleButton(following ? t("已关注", "Following") : t("关注这家店", "Follow this shop")) {
                            following.toggle()
                            if following { toast = t("已关注豫园灯铺", "Following Yuyuan Lantern Shop") }
                        }
                    }
                }
            }
        }
    }
}

/// `.scp-seal`: the round 收 stamp that lands on the result.
struct L21CollectSeal: View {
    let date: String
    @State var landed = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 4) {
            Text(verbatim: "收").font(.chein(.title2, weight: .bold))
            Text(date).font(.chein(.caption, weight: .bold)).lineLimit(1).minimumScaleFactor(0.6)
        }
        .foregroundStyle(CheinColor.sealInk)
        .frame(width: 92, height: 92)
        .background(CheinColor.sealInk.opacity(0.06), in: Circle())
        .overlay(Circle().strokeBorder(CheinColor.sealInk, lineWidth: 3))
        .rotationEffect(.degrees(-14))
        .scaleEffect(landed || reduceMotion ? 1 : 2.2)
        .opacity(landed || reduceMotion ? 1 : 0)
        .accessibilityHidden(true)
        .onAppear {
            withAnimation(.spring(response: 0.36, dampingFraction: 0.6).delay(0.35)) { landed = true }
        }
    }
}

/// `sc-consent`: a separate consent before the first collect; the find record can be deleted any time.
struct L21ConsentSheet: View {
    let decide: (Bool) -> Void
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinPalette) private var palette

    private func t(_ zh: String, _ en: String) -> String { lang == .en ? en : zh }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text(t("记下你在哪儿找到的", "Record where you found it"))
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(palette.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.bottom, 16)
                L21Group {
                    L21Row(title: t("只在你收下时记一次", "Recorded once, when you collect"), subtitle: t("记下店名和时间，不会在后台一直定位", "The shop and time — no background location")) { L21RowIcon(symbol: "mappin.and.ellipse") }
                    L21Hairline(inset: 60)
                    L21Row(title: t("只有你自己看得到", "Only you can see it"), subtitle: t("收藏详情里的「哪天找到的」就来自这条记录", "\"When you found it\" on the item comes from this record")) { L21RowIcon(symbol: "lock") }
                    L21Hairline(inset: 60)
                    L21Row(title: t("随时可以删", "Delete any time"), subtitle: t("在「设置 · 隐私与定位 · 找到记录」里删一条或全部", "In Settings · Privacy & location · Find records, delete one or all")) { L21RowIcon(symbol: "trash") }
                }
                L21Foot(text: t("不记也能收下，只是收藏里不会显示你是哪天找到的。确认你在店里只用一次定位，不会存下来", "You can collect without it; the item just won't show when you found it. Checking that you're in the shop uses location once and isn't stored."))
                Text(lang == .en ? "You can turn this off or delete find records in Settings any time." : "这是一项单独同意：用于在你的城市收藏里显示找到地点和时间（《个人信息保护法》）")
                    .font(.chein(.caption))
                    .foregroundStyle(palette.textTertiary)
                    .l21Wrap()
                    .padding(.top, 14)
                VStack(spacing: CheinFormMetrics.buttonGap) {
                    CheinCapsuleButton(t("同意并继续", "Agree and continue")) { decide(true) }
                    CheinCapsuleButton(t("只收下，不记地点", "Collect without recording"), kind: .secondary, haptic: .light) { decide(false) }
                }
                .padding(.top, 12)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, 28)
            .padding(.bottom, 14)
        }
        .background(palette.sheet.ignoresSafeArea())
    }
}

/// `scp-help`: how to find it.
struct L21FindHelpSheet: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss

    private func t(_ zh: String, _ en: String) -> String { lang == .en ? en : zh }

    var body: some View {
        L21RowsSheet(title: t("怎么找到它", "How to find it"), rows: [
            ("camera", t("对着桌面或地面慢慢移动", "Move slowly over a table or the floor"), t("找到平面后它会自己出现", "It appears once a surface is found")),
            ("sparkles", t("光线暗时靠近灯", "In low light, move closer to a lamp"), t("太暗的话手机认不出平面", "In the dark the phone can't see surfaces")),
            ("mappin.and.ellipse", t("要在店里才能收下", "Collect it in the shop"), t("只确认一次你在店里，不会一直定位", "We check once that you're there — no tracking"))
        ], button: t("知道了", "Got it")) { dismiss() }
    }
}

/// `scp-story`: the item's story with its shop.
struct L21StorySheet: View {
    let item: L21Item
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinPalette) private var palette
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text(item.name.text(lang))
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(palette.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                L21Chip.rarity(item.rarity, lang: lang).padding(.top, 12)
                Text(item.story.text(lang))
                    .font(.chein(.body))
                    .foregroundStyle(palette.textPrimary)
                    .lineSpacing(5)
                    .l21Wrap()
                    .padding(.top, 12)
                    .padding(.bottom, 14)
                L21Group {
                    L21Row(title: item.shop.text(lang), subtitle: item.address.text(lang)) {
                        CheinPicture(L21Sample.shopPicture)
                            .frame(width: 40, height: 40)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                }
                CheinCapsuleButton(CheinCopy(zh: "知道了", en: "Got it").text(lang), haptic: .light) { dismiss() }
                    .padding(.top, 14)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, 28)
            .padding(.bottom, 14)
        }
        .background(palette.sheet.ignoresSafeArea())
    }
}

#if DEBUG
private struct L21FindPreview: View {
    let state: String
    var body: some View { L21FindPage(initial: state).environmentObject(L21Nav()) }
}

#Preview("sc-find coaching") { L21FindPreview(state: "coaching") }
#Preview("sc-find low-light") { L21FindPreview(state: "low-light") }
#Preview("sc-find placed") { L21FindPreview(state: "placed") }
#Preview("sc-find object") { L21FindPreview(state: "object") }
#Preview("sc-find consent") { L21FindPreview(state: "consent") }
#Preview("sc-find collected") { L21FindPreview(state: "collected") }
#Preview("sc-find hidden") { L21FindPreview(state: "hidden") }
#Preview("sc-find already") { L21FindPreview(state: "already") }
#Preview("sc-find not-here") { L21FindPreview(state: "not-here") }
#Preview("sc-find ended") { L21FindPreview(state: "ended") }
#endif
