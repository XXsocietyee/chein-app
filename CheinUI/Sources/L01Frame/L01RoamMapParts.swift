import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI
#if os(iOS)
import UIKit
#endif

// Parts of the 漫游 walking map (`proto/pages/roam-journey/xcx-roam-root.js` `mapScreen`, `topCard`, `pace`).
// Sizes are the prototype's CSS px (= pt); rpx values are converted at 402 / 750.

/// Walking-map colours, all from the design tokens (`.xcx-*` CSS in xcx-roam-root.js).
enum L01RoamWalkTone {
    /// `.xcx-card{background:rgba(28,28,30,.94)}`.
    static let card = CheinColor.surface.opacity(0.94)
    /// `border:1px solid rgba(255,255,255,.08)`.
    static let cardLine = CheinColor.textPrimary.opacity(0.08)
    /// `.xcx-tip{background:rgba(20,20,20,.92);border:1px solid rgba(255,255,255,.14)}`.
    static let tip = CheinColor.ground.opacity(0.92)
    static let tipLine = CheinColor.textPrimary.opacity(0.14)
    /// `.xcx-x{background:rgba(255,255,255,.12)}`.
    static let roundFill = CheinColor.textPrimary.opacity(0.12)
    /// White search pill, bar discs and shop card (`#fff`, ink `#111`).
    static let paper = CheinCityStamp.paper
    static let ink = CheinColor.ground
    /// `.xcx-face` ring (was green).
    static let go = CheinPaper.roamGreen
    /// `.xcx-pact.main` (was green / orange): review 12-23, a grey disc read as switched off, so the main button is a
    /// black disc with a white symbol and a black label on the light map, both when running and when paused.
    static let main = CheinColor.ground
    /// `.xcx-pact b` side labels (更多, 拍照 / 打卡) on the light map: #3A3A3C, about 10:1.
    static let barLabel = CheinColor.strong
    /// `.xcx-risk` (was orange #ffb340): a warning is white, semibold, with the warning symbol.
    static let risk = CheinColor.textPrimary
    /// `.xcx-me` location dot and `.xcx-ac .tag`.
    static let me = CheinPaper.roamBlue
    static let tag = CheinPaper.roamTag
    /// `.xcx-dim{background:rgba(0,0,0,.62)}`.
    static let dim = Color.black.opacity(0.62)
    /// `.xcx-pcard{background:rgba(8,10,13,.56)}` over the blur.
    static let fogCard = Color.black.opacity(0.42)
    /// `.xcx-pcard .track{background:rgba(255,255,255,.22)}`.
    static let track = CheinColor.textPrimary.opacity(0.22)
    /// `.xcx-pin{background:rgba(0,0,0,.72)}`.
    static let pin = Color.black.opacity(0.72)
    /// `.xcx-map.light .fog`: transparent to rgba(255,255,255,.08).
    static let fog = Color.white.opacity(0.08)
}

enum L01RoamWalkMetric {
    /// `.xcx-search` 44 pt, 14 pt corners; `.xcx-top` 12 pt under it, `.xcx-tip` 62 pt under it.
    static let search: CGFloat = 44
    /// `state === 'search'` bottom sheet: Cancel bar, the field and 这附近没有搜到 (no keyboard until the field is tapped).
    static let searchSheet: CGFloat = 164
    static let searchRadius: CGFloat = 14
    static let topGap: CGFloat = 12
    static let tipGap: CGFloat = 62
    static let topSide: CGFloat = 12
    /// `.xcx-card` 16 pt corners.
    static let cardRadius: CGFloat = 16
    /// `.xcx-x` 32 pt disc.
    static let round: CGFloat = 32
    /// `.xcx-pcard` 23 rpx sides, 38 rpx corners.
    static let fogSide: CGFloat = 12
    static let fogRadius: CGFloat = 20
    static let track: CGFloat = 4
    static let pill: CGFloat = 28
    /// `.xcx-pact i` 108 rpx, `.main i` 123 rpx, 123 rpx apart.
    static let disc: CGFloat = 58
    static let mainDisc: CGFloat = 66
    static let barGap: CGFloat = 60
    /// `.xcx-live .xcx-ac` 420 × 200 rpx, 27 rpx corners; `.xcx-visit` 206 pt tall.
    static let liveWidth: CGFloat = 225
    static let liveHeight: CGFloat = 107
    static let acRadius: CGFloat = 14
    static let visitHeight: CGFloat = 206
    /// `.xcx-shop img` 72 pt, `.xcx-shop` 18 pt corners.
    static let shopPhoto: CGFloat = 72
    static let shopRadius: CGFloat = 18
    /// `.xcx-face` 28 pt, `.xcx-team` 48 pt square.
    static let face: CGFloat = 28
    static let thumb: CGFloat = 48
    /// `.xcx-me` 14 pt dot with a 3 pt white ring, at 58 % / 42 %.
    static let me: CGFloat = 14
    static let meRing: CGFloat = 3
    /// `.xcx-pin` 32 pt.
    static let pinHeight: CGFloat = 32
    /// `.xcx-quote i` 3 pt bar.
    static let quoteBar: CGFloat = 3
    /// The 3 s long press that ends the roam (`aria-label="…长按 3 秒结束本次漫游"`), shown after a short hold.
    static let holdShow: UInt64 = 400_000_000
    static let holdRest: UInt64 = 2_600_000_000
}

// MARK: - Map art

/// `.xcx-map.light`: `assets/gameplay/map-9914601-light.jpg` (center / cover) under the light fog and the blue dot.
struct L01RoamMapArt: View {
    var body: some View {
        ZStack {
            CheinColor.settingsGround
            CheinPicture("gameplay/map-9914601-light.jpg")
            RadialGradient(
                colors: [Color.clear, L01RoamWalkTone.fog],
                center: UnitPoint(x: 0.58, y: 0.46),
                startRadius: 90,
                endRadius: 220
            )
            Color.clear
                .overlay {
                    Circle()
                        .fill(CheinPaper.location)
                        .frame(width: L01RoamWalkMetric.me, height: L01RoamWalkMetric.me)
                        .padding(L01RoamWalkMetric.meRing)
                        .background(L01RoamWalkTone.paper, in: Circle())
                }
                .visualEffect { content, proxy in
                    content.offset(x: proxy.size.width * 0.08, y: proxy.size.height * -0.08)
                }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Cards

/// `.xcx-card` box.
private struct L01RoamCardBox: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 14)
            .padding(.top, 14)
            .padding(.bottom, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(L01RoamWalkTone.card, in: CheinRadius.continuous(L01RoamWalkMetric.cardRadius))
            .overlay(CheinRadius.continuous(L01RoamWalkMetric.cardRadius).strokeBorder(L01RoamWalkTone.cardLine, lineWidth: 1))
    }
}

/// `topCard(state)`: the card under the search pill for nearby / event / footprint / prompt / multi / visit.
struct L01RoamTopCard: View {
    let state: String
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang

    static let states: Set<String> = ["nearby", "event", "event-paused", "footprint", "prompt", "multi", "visit", "visit-ok"]

    private func close() { session.setState("roam", "map") }

    var body: some View {
        switch state {
        case "nearby": nearby
        case "event", "event-paused": event
        case "footprint": footprint
        case "prompt": prompt
        case "multi": multi
        default: visit
        }
    }

    private func kicker(_ copy: CheinCopy) -> some View {
        L01Text(copy)
            .font(.chein(.caption))
            .foregroundStyle(CheinColor.textSecondary)
    }

    private func title(_ copy: CheinCopy) -> some View {
        L01Text(copy)
            .font(.chein(.body, weight: .bold))
            .foregroundStyle(CheinColor.textPrimary)
    }

    /// `内山书店`: name + › (back to the map), the distance line with ×, the shop row and its sub-line.
    private var nearby: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center, spacing: 8) {
                title(CheinCopy(zh: "内山书店", en: "Uchiyama Bookstore"))
                Spacer(minLength: 0)
                Button(action: close) {
                    Image(systemName: "chevron.right")
                        .font(.chein(.footnote, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: L01RoamWalkMetric.round, height: L01RoamWalkMetric.round)
                        .background(L01RoamWalkTone.roundFill, in: Circle())
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L01PressStyle(scale: 0.9))
                .accessibilityLabel(Text(CheinCopy(zh: "还差 180 米才能打卡，走近后再试", en: "180 m to go before you can check in. Walk closer and try again.").text(lang)))
            }
            HStack(alignment: .center, spacing: 8) {
                L01Text(CheinCopy(
                    zh: "书店 · 260米  还差 180 米才能打卡  未集 · 附近已集 1/4",
                    en: "Bookstore · 260 m  180 m to check in  Not collected · 1/4 nearby"
                ))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                Spacer(minLength: 0)
                CheinGlassClose(action: close)
                    .accessibilityLabel(Text(CheinCopy(zh: "关闭附近商家提示", en: "Close the nearby shop tip").text(lang)))
            }
            HStack(spacing: 10) {
                CheinRadius.continuous(10)
                    .fill(L01RoamWalkTone.roundFill)
                    .frame(width: L01RoamWalkMetric.thumb, height: L01RoamWalkMetric.thumb)
                    .accessibilityHidden(true)
                title(CheinCopy(zh: "内山书店", en: "Uchiyama Bookstore"))
                Spacer(minLength: 0)
            }
            .padding(.top, 2)
            HStack(spacing: 6) {
                Circle()
                    .fill(CheinColor.textPrimary)
                    .frame(width: 6, height: 6)
                    .accessibilityHidden(true)
                L01Text(CheinCopy(zh: "1927·鲁迅与内山纪念书局", en: "1927 · Lu Xun & Uchiyama Memorial Bookstore"))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
            }
        }
        .modifier(L01RoamCardBox())
    }

    /// `官方活动 · 到达验证 / 圣诞颂歌`, the hint (or the paused risk line) and two task rows.
    private var event: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    kicker(CheinCopy(zh: "官方活动 · 到达验证", en: "Official event · Arrival check"))
                    title(CheinCopy(zh: "圣诞颂歌", en: "Christmas Carol"))
                }
                Spacer(minLength: 0)
                CheinGlassClose(action: close)
                    .accessibilityLabel(Text(CheinCopy(zh: "关闭官方活动提示", en: "Close the official event tip").text(lang)))
            }
            if state == "event-paused" {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .accessibilityHidden(true)
                    L01Text(CheinCopy(zh: "活动暂停：等待运营处理", en: "Event paused: waiting for the organisers"))
                }
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(L01RoamWalkTone.risk)
                .padding(.top, 6)
            } else {
                L01Text(CheinCopy(zh: "报名后的到达才计入活动", en: "Only arrivals after signing up count"))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .padding(.top, 8)
            }
            HStack(spacing: 8) {
                title(CheinCopy(zh: "走到山阴路", en: "Walk to Shanyin Road"))
                Spacer(minLength: 0)
                Button {
                    session.toast(CheinCopy(zh: "先移动建立会话", en: "Move first to start the session"))
                } label: {
                    L01Text(CheinCopy(zh: "先移动建立会话", en: "Move first to start the session"))
                        .font(.chein(.footnote, weight: .bold))
                        .foregroundStyle(L01RoamWalkTone.ink)
                        .padding(.horizontal, 10)
                        .frame(minHeight: L01RoamWalkMetric.round)
                        .background(L01RoamWalkTone.paper, in: Capsule())
                        .frame(minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L01PressStyle())
            }
            .padding(.top, 4)
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 0) {
                    title(CheinCopy(zh: "到达指定路口", en: "Reach the marked crossing"))
                    L01Text(CheinCopy(zh: "集一枚城市签", en: "Collect a city stamp"))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textSecondary)
                }
                Spacer(minLength: 0)
                L01Text(CheinCopy(zh: "自动同步", en: "Syncs automatically"))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
            }
            .padding(.top, 6)
        }
        .modifier(L01RoamCardBox())
    }

    private var footprint: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center, spacing: 8) {
                kicker(CheinCopy(zh: "足迹边缘", en: "Footprint edge"))
                Spacer(minLength: 0)
                CheinGlassClose(action: close)
                    .accessibilityLabel(Text(CheinCopy(zh: "关闭足迹提示", en: "Close the footprint tip").text(lang)))
            }
            L01Text(CheinCopy(zh: "这附近有你走过的路", en: "You've walked a street near here"))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textPrimary)
        }
        .modifier(L01RoamCardBox())
    }

    private var prompt: some View {
        VStack(alignment: .leading, spacing: 6) {
            kicker(CheinCopy(zh: "漫游提示", en: "Roam tip"))
            L01Text(CheinCopy(zh: "沿马路慢慢走，雾会自己散开", en: "Walk slowly along the street and the fog clears by itself"))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textPrimary)
        }
        .modifier(L01RoamCardBox())
    }

    /// `附近正在走的人`: two walkers with their share of the district.
    private var multi: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    kicker(CheinCopy(zh: "附近正在走的人", en: "People walking nearby"))
                    title(CheinCopy(zh: "这片街区有 2 个人在点亮", en: "2 people are lighting up this district"))
                }
                Spacer(minLength: 0)
                CheinGlassClose(action: close)
            }
            who(face: AnyView(CheinPicture(L01Pictures.meAvatar)), name: CheinCopy(zh: "阿柚", en: "Ayou"), share: "12%")
            who(face: AnyView(Text(verbatim: "林").font(.chein(.caption, weight: .bold)).foregroundStyle(CheinColor.textPrimary).frame(maxWidth: .infinity, maxHeight: .infinity).background(CheinColor.raised)),
                name: CheinCopy(zh: "林深", en: "Lin Shen"), share: "4%")
        }
        .modifier(L01RoamCardBox())
    }

    /// `.xcx-who`: 28 pt face in a green ring, name, share.
    private func who(face: AnyView, name: CheinCopy, share: String) -> some View {
        HStack(spacing: 8) {
            face
                .frame(width: L01RoamWalkMetric.face, height: L01RoamWalkMetric.face)
                .clipShape(Circle())
                .overlay(Circle().strokeBorder(L01RoamWalkTone.go, lineWidth: 2))
                .accessibilityHidden(true)
            title(name)
            Spacer(minLength: 0)
            Text(verbatim: share)
                .font(.chein(.body))
                .monospacedDigit()
                .foregroundStyle(CheinColor.textPrimary)
        }
        .padding(.vertical, 8)
        .accessibilityElement(children: .combine)
    }

    /// `.xcx-ac` over #111: 街道 tag and 40M, 山阴路, 到了这一站, then 正在确认打卡 / 打卡成功.
    private var visit: some View {
        VStack(alignment: .leading, spacing: 4) {
            Spacer(minLength: 0)
            HStack {
                L01Text(CheinCopy(zh: "街道", en: "Street"))
                    .font(.chein(.caption, weight: .bold))
                    .foregroundStyle(L01RoamWalkTone.ink)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(L01RoamWalkTone.tag, in: CheinRadius.continuous(6))
                Spacer(minLength: 0)
                Text(verbatim: "40M")
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textPrimary)
            }
            L01Text(CheinCopy(zh: "山阴路", en: "Shanyin Road"))
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
            L01Text(CheinCopy(zh: "到了这一站", en: "You've reached this stop"))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
            L01Text(state == "visit-ok"
                ? CheinCopy(zh: "打卡成功 · 可拍照留邮票", en: "Checked in · take a photo for a stamp")
                : CheinCopy(zh: "正在确认打卡", en: "Confirming your check-in"))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, minHeight: L01RoamWalkMetric.visitHeight, maxHeight: L01RoamWalkMetric.visitHeight, alignment: .bottomLeading)
        .background(
            LinearGradient(colors: [CheinColor.ground, CheinColor.ground.opacity(0.92)], startPoint: .top, endPoint: .bottom),
            in: CheinRadius.continuous(L01RoamWalkMetric.acRadius)
        )
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Main button long press

/// Reports the press of the main bar button so a 3 s hold can end the roam while a tap still pauses / resumes.
struct L01RoamHoldStyle: ButtonStyle {
    let onPress: (Bool) -> Void

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { _, pressed in onPress(pressed) }
    }
}

// MARK: - 地点卡 (pace) sheet

/// `pace(state)`: 山阴路 place info in a non-dimming medium sheet; 资料来源 expands; 确认到点 / 导航;
/// pace-done shows 已到达, pace-err the risk line and 重试.
struct L01RoamPaceSheet: View {
    let state: String
    let setState: (String) -> Void
    let navigate: () -> Void
    let toast: (CheinCopy) -> Void
    @Environment(\.cheinLang) private var lang

    static let states: Set<String> = ["pace", "pace-far", "pace-done", "pace-err", "pace-sources"]

    private var far: Bool { state == "pace" || state == "pace-sources" || state == "pace-far" }
    private var open: Bool { state == "pace-sources" }
    private var done: Bool { state == "pace-done" }
    private var err: Bool { state == "pace-err" }

    private func line(_ copy: CheinCopy) -> some View {
        L01Text(copy)
            .font(.chein(.body))
            .foregroundStyle(CheinColor.textPrimary)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    L01Text(CheinCopy(zh: "山阴路", en: "Shanyin Road"))
                        .font(.chein(.title3, weight: .heavy))
                        .foregroundStyle(CheinColor.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    line(CheinCopy(zh: "街道 · 120米", en: "Street · 120 m"))
                    line(CheinCopy(zh: "上海市虹口区山阴路", en: "Shanyin Road, Hongkou District, Shanghai"))
                    line(CheinCopy(zh: "鲁迅曾经住过的马路。", en: "The street where Lu Xun once lived."))
                    HStack(spacing: 8) {
                        Capsule()
                            .fill(CheinColor.textPrimary)
                            .frame(width: L01RoamWalkMetric.quoteBar)
                            .frame(minHeight: CheinSpace.side)
                            .accessibilityHidden(true)
                        L01Text(CheinCopy(zh: "文学散步的起点。", en: "Where the literary walk begins."))
                            .font(.chein(.subhead))
                            .foregroundStyle(CheinColor.textPrimary)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    Button {
                        setState(open ? "pace" : "pace-sources")
                    } label: {
                        HStack {
                            L01Text(CheinCopy(zh: "资料来源", en: "Sources"))
                            Spacer(minLength: 0)
                            L01Text(open ? CheinCopy(zh: "收起", en: "Hide") : CheinCopy(zh: "展开", en: "Show"))
                        }
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                        .frame(minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(L01PressStyle(scale: 1))
                    .accessibilityValue(Text(open ? CheinCopy(zh: "已展开", en: "Expanded").text(lang) : CheinCopy(zh: "已收起", en: "Collapsed").text(lang)))
                    // The sample source has no link, so the copy row stays in previews only.
                    if open && CheinData.samplesAllowed {
                        Button {
                            toast(CheinCopy(zh: "已复制资料链接", en: "Source link copied"))
                        } label: {
                            L01Text(CheinCopy(zh: "来源 1", en: "Source 1"))
                                .font(.chein(.subhead))
                                .foregroundStyle(CheinPaper.roamBlue)
                                .frame(minHeight: CheinHit.minimum, alignment: .leading)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(L01PressStyle(scale: 1))
                        L01Text(CheinCopy(zh: "城瘾地点目录", en: "Chein place directory"))
                            .font(.chein(.subhead, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                    }
                    if far && !done && !err {
                        L01Text(CheinCopy(zh: "靠近后可确认地点", en: "Get closer to confirm the place"))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                    }
                    if done {
                        CheinCapsuleButton(CheinCopy(zh: "已到达", en: "Arrived").text(lang)) {}
                            .disabled(true)
                            .padding(.top, 4)
                    } else {
                        HStack(spacing: 10) {
                            CheinCapsuleButton(CheinCopy(zh: "确认到点", en: "Confirm arrival").text(lang)) {
                                setState("pace-done")
                            }
                            CheinCapsuleButton(CheinCopy(zh: "导航", en: "Directions").text(lang), kind: .secondary, action: navigate)
                        }
                        .padding(.top, 4)
                    }
                    if err {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .accessibilityHidden(true)
                            L01Text(CheinCopy(zh: "先移动一小段，建立本次漫游记录后再确认地点。", en: "Walk a little first to start this roam's record, then confirm the place."))
                        }
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(L01RoamWalkTone.risk)
                        CheinCapsuleButton(CheinCopy(zh: "重试", en: "Retry").text(lang)) {
                            setState("pace")
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinSpace.sectionTop)
            }
            .background(CheinPresentationSurface().ignoresSafeArea())
            .cheinSheetClose(CheinCopy(zh: "关闭", en: "Close").text(lang)) { setState("map") }
        }
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
        .presentationBackgroundInteraction(.enabled(upThrough: .medium))
        .presentationBackground { CheinPresentationSurface() }
    }
}

// MARK: - 输入地址 sheet

/// `state === 'search'`: the address field and 这附近没有搜到.
struct L01RoamSearchSheet: View {
    let close: () -> Void
    @Environment(\.cheinLang) private var lang
    @State private var query = ""
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            VStack(spacing: CheinRadius.s) {
                CheinTextField(
                    CheinCopy(zh: "路名、门牌号或店名", en: "Street, house number or shop").text(lang),
                    text: $query,
                    keyboard: .address,
                    submitLabel: .search,
                    focus: $focused
                )
                L01Text(CheinCopy(zh: "这附近没有搜到", en: "Nothing found near here"))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.xs / 2)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(CheinPresentationSurface().ignoresSafeArea())
            .cheinSheetClose(CheinCopy(zh: "取消", en: "Cancel").text(lang), action: close)
        }
        .presentationDetents([.height(L01RoamWalkMetric.searchSheet)])
        .presentationDragIndicator(.visible)
        .presentationBackground { CheinPresentationSurface() }
    }
}

// MARK: - 取景 (cam)

/// `state === 'cam'`: the system camera (UIImagePickerController) in a full-screen cover when this device has one.
/// Without a camera the screen draws `L01RoamCamFallback` over the map instead (no cover).
struct L01RoamCamCover: ViewModifier {
    @Binding var isPresented: Bool
    let shot: (Bool) -> Void

    @ViewBuilder
    func body(content: Content) -> some View {
        #if os(iOS)
        content.fullScreenCover(isPresented: $isPresented) {
            OnbStampCameraPicker { image in shot(image != nil) }
                .ignoresSafeArea()
        }
        #else
        content
        #endif
    }
}

/// `.xcx-cam`: dark rounded viewfinder between the search pill and the bar, close top-left, 正在打开相机 centred,
/// a 64 pt white-ring shutter near its bottom.
struct L01RoamCamFallback: View {
    let close: () -> Void
    let shoot: () -> Void
    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        ZStack(alignment: .bottom) {
            CheinRadius.continuous(22)
                .fill(CheinColor.surface)
            L01Text(CheinCopy(zh: "正在打开相机", en: "Opening the camera"))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            Button {
                taps += 1
                shoot()
            } label: {
                Circle()
                    .strokeBorder(L01RoamWalkTone.paper, lineWidth: 4)
                    .frame(width: 64, height: 64)
                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                    .contentShape(Circle())
            }
            .buttonStyle(L01PressStyle(scale: 0.9))
            .accessibilityLabel(Text(CheinCopy(zh: "拍照", en: "Take photo").text(lang)))
            .padding(.bottom, 18)
        }
        .overlay(alignment: .topLeading) {
            CheinGlassClose(action: close)
                .accessibilityLabel(Text(CheinCopy(zh: "关闭取景框", en: "Close the viewfinder").text(lang)))
                .padding(CheinRadius.xs)
        }
        .cheinHaptic(.medium, trigger: taps)
    }
}
