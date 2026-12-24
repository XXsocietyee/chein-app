import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Sheets and the pin place card over the walking map (`xcx-roam-root.js` `mapScreen` `over`).
/// The prototype's bottom sheets (`.xcx-sheet`) are one system sheet sized to its content: drag indicator, Close
/// leading in `.cancellationAction`, the title as the content header (ref roam@more … roam@reward). Dismissing it
/// (drag or Close) sets the prototype's close target. `place-card` is a centred modal card over a dim.
struct L01RoamMapOverlays: ViewModifier {
    let state: String
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang

    /// The page is re-identified on every state change (`L01FrameShell.page`), so the sheet follows the state.
    private var sheetShown: Binding<Bool> {
        Binding(
            get: { L01RoamSheetKind.sheets.contains(state) },
            set: { shown in
                guard !shown, session.state(for: "roam") == state, let target = L01RoamSheetKind.closeTarget[state] else { return }
                session.setState("roam", target)
            }
        )
    }

    func body(content: Content) -> some View {
        content
            .overlay {
                if state == "place-card" {
                    L01RoamPlaceCard()
                        .transition(.opacity)
                }
            }
            .sheet(isPresented: sheetShown) {
                L01RoamMapSheet(state: state)
                    .environmentObject(session)
                    .environment(\.cheinLang, lang)
                    .cheinOwnsNavigation()
            }
    }
}

/// The map sheet states (`L01RoamStates.mapSheets` minus the place card) and where each one closes to
/// (the prototype `sheet(title, body, close)` third argument).
enum L01RoamSheetKind {
    static let sheets: Set<String> = L01RoamStates.mapSheets.subtracting(["place-card"])
    static let closeTarget: [String: String] = [
        "more": "map", "settings": "more", "clear": "settings", "rules": "map", "topic": "map",
        "checkin": "map", "runner": "map", "reward": "map", "place-card": "map"
    ]
}

// MARK: - Sheet frame

/// `.xcx-sheet` as a system sheet: NavigationStack with Close leading, the 20 pt heavy title as the content header,
/// detent sized to the content (scrolls when it outgrows the screen), solid #1C1C1E surface.
struct L01RoamSheetFrame<Content: View>: View {
    let title: CheinCopy
    let close: () -> Void
    @ViewBuilder let content: () -> Content
    @Environment(\.cheinLang) private var lang
    @State private var height: CGFloat = 320

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    L01Text(title)
                        .font(.chein(.title3, weight: .heavy))
                        .foregroundStyle(CheinColor.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                        .padding(.bottom, CheinRadius.xs)
                    content()
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinSpace.side * 2)
                .frame(maxWidth: .infinity, alignment: .leading)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
            }
            .scrollBounceBehavior(.basedOnSize)
            .background { CheinColor.surface.ignoresSafeArea() }
            .modifier(L01RoamInlineBar())
            .cheinSheetClose(CheinCopy(zh: "关闭", en: "Close").text(lang), action: close)
        }
        .presentationDetents([.height(height + L01RoamSheetMetric.chrome)])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(CheinRadius.sheet)
        .presentationBackground(CheinColor.surface)
    }
}

private struct L01RoamInlineBar: ViewModifier {
    func body(content: Content) -> some View {
        #if os(iOS)
        content.navigationBarTitleDisplayMode(.inline)
        #else
        content
        #endif
    }
}

enum L01RoamSheetMetric {
    /// Inline navigation bar + home indicator above the measured content.
    static let chrome: CGFloat = CheinSpace.hit + CheinSpace.side * 3
    /// `.xcx-drow` min-height 56.
    static let row: CGFloat = 56
    /// `.xcx-cover` 140.
    static let cover: CGFloat = 140
    /// `.xcx-pri` 48 pt pill.
    static let pill: CGFloat = 48
    /// `.xcx-face` 28.
    static let face: CGFloat = 28
    /// `.xcx-stats3 b` 62 rpx.
    static let stat: CGFloat = 33
}

// MARK: - Shared parts

/// `.xcx-drow`: 56 pt row, 16 semibold label, optional value, chevron, hairline under it.
struct L01RoamDrawerRow<Trailing: View>: View {
    let title: CheinCopy
    var chevron = true
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(spacing: CheinRadius.s) {
            L01Text(title)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
            trailing()
            if chevron {
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .accessibilityHidden(true)
            }
        }
        .frame(minHeight: L01RoamSheetMetric.row)
        .contentShape(Rectangle())
        .overlay(alignment: .bottom) {
            Rectangle().fill(CheinColor.separator).frame(height: 1).accessibilityHidden(true)
        }
    }
}

extension L01RoamDrawerRow where Trailing == EmptyView {
    init(title: CheinCopy, chevron: Bool = true) {
        self.init(title: title, chevron: chevron) { EmptyView() }
    }
}

/// `.xcx-stats3`: three figures, leading / centred / trailing, grey caption under each.
struct L01RoamStats3: View {
    let items: [(String, CheinCopy)]

    var body: some View {
        HStack(alignment: .bottom, spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                let align: HorizontalAlignment = index == 0 ? .leading : (index == items.count - 1 ? .trailing : .center)
                VStack(alignment: align, spacing: CheinRadius.xs) {
                    Text(item.0)
                        .font(.cheinFigure(L01RoamSheetMetric.stat, weight: .heavy, relativeTo: .largeTitle))
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .foregroundStyle(CheinColor.textPrimary)
                    L01Text(item.1)
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textTertiary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: Alignment(horizontal: align, vertical: .bottom))
                .accessibilityElement(children: .combine)
            }
        }
    }
}

/// `.xcx-kinds b` / `.xcx-chips b`: small chip, white when on.
struct L01RoamChip: View {
    let title: CheinCopy
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            L01Text(title)
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(isOn ? CheinColor.primaryText : CheinColor.textPrimary)
                .padding(.horizontal, CheinRadius.xs)
                .padding(.vertical, CheinRadius.xs / 2)
                .background(isOn ? CheinColor.primaryFill : CheinColor.raised, in: CheinRadius.continuous(CheinRadius.xs))
        }
        .buttonStyle(L01PressStyle())
        .accessibilityAddTraits(isOn ? [.isSelected] : [])
        .cheinHaptic(.selection, trigger: isOn)
    }
}

/// `.xcx-pri` label: the 48 pt white pill.
struct L01RoamPillLabel: View {
    let title: CheinCopy

    var body: some View {
        L01Text(title)
            .font(.chein(.body, weight: .heavy))
            .foregroundStyle(CheinColor.primaryText)
            .frame(maxWidth: .infinity, minHeight: L01RoamSheetMetric.pill)
            .background(CheinColor.primaryFill, in: Capsule())
            .contentShape(Capsule())
    }
}

// MARK: - Sheet bodies

private struct L01RoamMapSheet: View {
    let state: String
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.openURL) private var openURL
    @AppStorage("l01.roam.fog") private var fogOn = true
    @AppStorage("l01.roam.mapStyle") private var mapStyle = 1
    @AppStorage("l01.roam.reduceMotion") private var reduceMotion = false
    @AppStorage("l01.roam.shareNearby") private var shareNearby = true
    @State private var clearing = false
    @State private var taps = 0

    private func go(_ next: String) {
        taps += 1
        session.setState("roam", next)
    }

    /// Leave the sheet first so it does not stay over the pushed page.
    private func push(_ page: String) {
        taps += 1
        session.setState("roam", "map")
        session.open(page)
    }

    private func close() {
        go(L01RoamSheetKind.closeTarget[state] ?? "map")
    }

    private var title: CheinCopy {
        switch state {
        case "more": CheinCopy(zh: "更多", en: "More")
        case "settings": CheinCopy(zh: "设置", en: "Settings")
        case "clear": CheinCopy(zh: "清空本机缓存", en: "Clear local cache")
        case "rules": CheinCopy(zh: "怎么玩", en: "How to play")
        case "topic": CheinCopy(zh: "外滩夜行", en: "The Bund at Night")
        case "checkin": CheinCopy(zh: "外滩源 1 号", en: "No. 1 Waitanyuan")
        case "runner": CheinCopy(zh: "阿柚", en: "Ayou")
        default: CheinCopy(zh: "首次发现", en: "First discovery")
        }
    }

    var body: some View {
        L01RoamSheetFrame(title: title, close: close) {
            switch state {
            case "more": more
            case "settings": settings
            case "clear": clear
            case "rules": rules
            case "topic": topic
            case "checkin": checkin
            case "runner": runner
            default: reward
            }
        }
        .cheinHaptic(.selection, trigger: taps)
    }

    // MARK: more

    private var more: some View {
        VStack(spacing: 0) {
            Button { go("multi") } label: { L01RoamDrawerRow(title: CheinCopy(zh: "附近正在走的人", en: "People walking nearby")) }
            Button { go("rules") } label: { L01RoamDrawerRow(title: CheinCopy(zh: "玩法说明", en: "How it works")) }
            Button { go("settings") } label: { L01RoamDrawerRow(title: CheinCopy(zh: "设置", en: "Settings")) }
        }
        .buttonStyle(.cheinRow)
    }

    // MARK: settings

    private func toggleRow(_ title: CheinCopy, _ isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            L01Text(title)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
        }
        .toggleStyle(.chein)
        .frame(minHeight: L01RoamSheetMetric.row)
        .overlay(alignment: .bottom) {
            Rectangle().fill(CheinColor.separator).frame(height: 1).accessibilityHidden(true)
        }
    }

    private func systemRow(_ title: CheinCopy, value: CheinCopy) -> some View {
        Button {
            taps += 1
            #if canImport(UIKit)
            if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            #endif
        } label: {
            L01RoamDrawerRow(title: title) {
                L01Text(value)
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
            }
        }
        .accessibilityHint(Text(CheinCopy(zh: "去系统设置", en: "Opens system Settings").text(lang)))
    }

    private static let mapStyles = [
        CheinCopy(zh: "白", en: "Light"), CheinCopy(zh: "黑", en: "Dark"),
        CheinCopy(zh: "纸本", en: "Paper"), CheinCopy(zh: "2077", en: "2077")
    ]

    private var settings: some View {
        VStack(spacing: 0) {
            toggleRow(CheinCopy(zh: "迷雾", en: "Fog"), $fogOn)
            L01RoamDrawerRow(title: CheinCopy(zh: "地图样式", en: "Map style"), chevron: false) {
                HStack(spacing: 6) {
                    ForEach(Self.mapStyles.indices, id: \.self) { index in
                        L01RoamChip(title: Self.mapStyles[index], isOn: mapStyle == index) { mapStyle = index }
                    }
                }
            }
            toggleRow(CheinCopy(zh: "减少动态效果", en: "Reduce motion"), $reduceMotion)
            toggleRow(CheinCopy(zh: "附近的人位置分享", en: "Share location with people nearby"), $shareNearby)
            Group {
                systemRow(CheinCopy(zh: "位置权限", en: "Location access"), value: CheinCopy(zh: "开", en: "On"))
                systemRow(CheinCopy(zh: "后台持续定位", en: "Background location"), value: CheinCopy(zh: "关", en: "Off"))
                systemRow(CheinCopy(zh: "到点提醒", en: "Arrival reminders"), value: CheinCopy(zh: "开", en: "On"))
                Button { go("clear") } label: { L01RoamDrawerRow(title: CheinCopy(zh: "清空本机缓存", en: "Clear local cache")) }
            }
            .buttonStyle(.cheinRow)
        }
    }

    // MARK: clear

    private var clear: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L01Text(CheinCopy(zh: "清掉本机的迷雾、足迹和漫游记录 · 已上传的记录保留", en: "Clears the fog, footprints and roam records on this device · uploaded records are kept"))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textPrimary)
            HStack(spacing: CheinPresentationStyle.pillGap) {
                L01Button(title: CheinCopy(zh: "先不清", en: "Not now"), enabled: !clearing, haptic: .light) { go("settings") }
                L01Button(title: clearing ? CheinCopy(zh: "清空中…", en: "Clearing…") : CheinCopy(zh: "清空", en: "Clear"), enabled: !clearing) {
                    clearing = true
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 700_000_000)
                        clearing = false
                        guard session.state(for: "roam") == "clear" else { return }
                        session.setState("roam", "map")
                        session.toast(CheinCopy(zh: "已清空本机缓存", en: "Local cache cleared"))
                    }
                }
            }
        }
        .padding(.top, CheinRadius.xs)
    }

    // MARK: rules

    private func rule(_ title: CheinCopy, _ detail: CheinCopy) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            L01Text(title)
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
            L01Text(detail)
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
        }
        .padding(.vertical, CheinRadius.xs)
        .accessibilityElement(children: .combine)
    }

    private var rules: some View {
        VStack(alignment: .leading, spacing: 0) {
            L01Text(CheinCopy(zh: "走近就点亮，别的都不用管", en: "Walk close and it lights up. Nothing else to do."))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.vertical, CheinRadius.s)
            rule(CheinCopy(zh: "走近店铺 55 米", en: "Within 55 m of a shop"), CheinCopy(zh: "这家店自动点亮，周围的雾跟着开一圈", en: "The shop lights up and the fog around it clears"))
            rule(CheinCopy(zh: "点亮过的地方能拍照", en: "Lit places can be photographed"), CheinCopy(zh: "照片和一句话投进信箱，换一张别人留的", en: "Drop a photo and a line in the mailbox, get one someone else left"))
            rule(CheinCopy(zh: "别人点亮的地盘贴他自己的颜色", en: "Others' ground shows in their colour"), CheinCopy(zh: "你的是绿的，同一片区能看见谁在走", en: "Yours is green; you can see who's walking the same area"))
            L01Text(CheinCopy(zh: "关掉定位就不记录，已经记下的不会丢。", en: "Turn off location and nothing is recorded; what's already saved stays."))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .padding(.top, CheinRadius.xs)
        }
    }

    // MARK: topic

    private var topic: some View {
        VStack(alignment: .leading, spacing: 0) {
            L01Text(CheinCopy(zh: "自由探索", en: "Free explore"))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textPrimary)
            L01Text(CheinCopy(zh: "沿外滩把没走过的一段走完。", en: "Walk the stretch of the Bund you haven't covered yet."))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.top, CheinRadius.s)
            L01RoamStats3(items: [
                ("4", CheinCopy(zh: "个点", en: "stops")),
                ("2.1", CheinCopy(zh: "公里", en: "km")),
                ("1h", CheinCopy(zh: "预计", en: "est."))
            ])
            .padding(.vertical, CheinRadius.s)
            Button { push("topic-detail") } label: { L01RoamPillLabel(title: CheinCopy(zh: "查看详情", en: "View details")) }
                .buttonStyle(.cheinPill)
                .padding(.top, CheinRadius.xs)
        }
    }

    // MARK: checkin

    private var checkin: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Both rows open the stamp cameras: they and their line follow `CheinCityStampGate.isOpen`.
            if CheinCityStampGate.isOpen {
                L01Text(CheinCopy(zh: "打完卡，这里还能做两件事", en: "Checked in. Two more things to do here"))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .padding(.vertical, CheinRadius.xs)
                Button { push("p3-stamp-camera") } label: { L01RoamDrawerRow(title: CheinCopy(zh: "城市贴纸", en: "City sticker")) }
                Button { push("city-stamp") } label: { L01RoamDrawerRow(title: CheinCopy(zh: "今日城市签", en: "Today's city stamp")) }
            }
        }
        .buttonStyle(.cheinRow)
    }

    // MARK: runner

    private var runner: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: CheinRadius.xs) {
                L01Avatar(path: L01Pictures.meAvatar, size: L01RoamSheetMetric.face)
                    .overlay { Circle().stroke(CheinColor.success, lineWidth: 2) }
                VStack(alignment: .leading, spacing: 0) {
                    L01Text(CheinCopy(zh: "阿柚", en: "Ayou"))
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                    L01Text(CheinCopy(zh: "正在附近漫游 · 刚出发", en: "Roaming nearby · just set out"))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                }
            }
            .padding(.vertical, CheinRadius.xs)
            .accessibilityElement(children: .combine)
            L01RoamStats3(items: [
                ("12%", CheinCopy(zh: "地盘", en: "ground")),
                ("2", CheinCopy(zh: "探店", en: "shops")),
                ("18:00", CheinCopy(zh: "在走", en: "walking"))
            ])
            L01Text(CheinCopy(zh: "TA 点亮的店", en: "Shops they lit"))
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.top, CheinRadius.s)
            Button { push("friend-profile") } label: { L01RoamPillLabel(title: CheinCopy(zh: "看 TA 的漫游", en: "See their roam")) }
                .buttonStyle(.cheinPill)
                .padding(.top, CheinSpace.side)
        }
    }

    // MARK: reward

    private func gift(_ title: CheinCopy, _ detail: CheinCopy, toast: CheinCopy) -> some View {
        Button {
            taps += 1
            session.setState("roam", "map")
            session.toast(toast)
        } label: {
            L01RoamDrawerRow(title: title, chevron: false) {
                L01Text(detail)
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
            }
        }
        .buttonStyle(.cheinRow)
    }

    private var reward: some View {
        VStack(alignment: .leading, spacing: 0) {
            CheinPicture("flavor-tour.jpg")
                .frame(maxWidth: .infinity)
                .frame(height: L01RoamSheetMetric.cover)
                .clipShape(CheinRadius.continuous(CheinRadius.m - 2))
                .accessibilityHidden(true)
            L01Text(CheinCopy(zh: "外滩源 1 号", en: "No. 1 Waitanyuan"))
                .font(.chein(.title3, weight: .heavy))
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.top, CheinSpace.side)
            L01Text(CheinCopy(zh: "选一份见面礼", en: "Pick a welcome gift"))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.vertical, CheinRadius.s)
            HStack(spacing: CheinRadius.xs) {
                gift(CheinCopy(zh: "领优惠券", en: "Get a coupon"), CheinCopy(zh: "到店有礼", en: "In-store gift"), toast: CheinCopy(zh: "已领取优惠券", en: "Coupon claimed"))
                gift(CheinCopy(zh: "做微任务", en: "Do a micro-task"), CheinCopy(zh: "赚探索值", en: "Earn points"), toast: CheinCopy(zh: "已接微任务", en: "Micro-task accepted"))
            }
            Button { go("map") } label: {
                L01Text(CheinCopy(zh: "先继续走", en: "Keep walking"))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.hit)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.cheinRow)
            .padding(.top, CheinRadius.xs)
        }
    }
}

// MARK: - Place card

/// `place-card`: the pin's place card, a centred modal card over the `.xcx-dim` (tap outside → map).
private struct L01RoamPlaceCard: View {
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.openURL) private var openURL
    @State private var taps = 0

    private let name = CheinCopy(zh: "山阴路", en: "Shanyin Road")
    private let address = CheinCopy(zh: "上海市虹口区山阴路", en: "Shanyin Road, Hongkou District, Shanghai")

    private var mapsURL: URL? {
        var parts = URLComponents(string: "https://maps.apple.com/")
        parts?.queryItems = [
            URLQueryItem(name: "q", value: name.zh),
            URLQueryItem(name: "address", value: address.zh)
        ]
        return parts?.url
    }

    private func close() {
        taps += 1
        session.setState("roam", "map")
    }

    var body: some View {
        ZStack {
            Button(action: close) {
                Color.black.opacity(0.62)
                    .ignoresSafeArea()
            }
            .buttonStyle(L01PressStyle(scale: 1))
            .accessibilityLabel(Text(CheinCopy(zh: "关闭地点卡", en: "Close place card").text(lang)))

            VStack(alignment: .leading, spacing: 0) {
                CheinPicture("shanghai-slice.jpg")
                    .frame(maxWidth: .infinity)
                    .frame(height: L01RoamSheetMetric.cover)
                    .clipShape(CheinRadius.continuous(CheinRadius.m - 2))
                    .accessibilityHidden(true)
                L01Text(name)
                    .font(.chein(.title3, weight: .heavy))
                    .foregroundStyle(CheinColor.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, CheinRadius.s)
                L01Text(address)
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.top, CheinSpace.side)
                HStack(spacing: CheinRadius.xs) {
                    Button {
                        taps += 1
                        if let mapsURL { openURL(mapsURL) }
                    } label: {
                        L01RoamPillLabel(title: CheinCopy(zh: "导航", en: "Directions"))
                    }
                    .buttonStyle(.cheinPill)
                    if let mapsURL {
                        ShareLink(item: mapsURL, subject: Text(name.text(lang)), message: Text(address.text(lang))) {
                            L01RoamPillLabel(title: CheinCopy(zh: "分享", en: "Share"))
                        }
                        .buttonStyle(.cheinPill)
                    }
                }
                .padding(.top, CheinSpace.side + CheinRadius.xs)
            }
            .padding(CheinSpace.side + 4)
            .padding(.bottom, CheinSpace.sectionTop * 2)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m + 2))
            .padding(.horizontal, CheinSpace.side)
            .accessibilityElement(children: .contain)
            .accessibilityAddTraits(.isModal)
        }
        .cheinHaptic(.light, trigger: taps)
    }
}

#if DEBUG
#Preview("漫游 · 更多") {
    L01FrameShell(page: "roam", state: "more")
        .environment(\.cheinLoginHost, .preview)
        .preferredColorScheme(.dark)
}

#Preview("漫游 · 地点卡") {
    L01FrameShell(page: "roam", state: "place-card")
        .environment(\.cheinLoginHost, .preview)
        .preferredColorScheme(.dark)
}
#endif
