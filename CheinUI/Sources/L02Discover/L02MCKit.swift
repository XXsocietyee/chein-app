import SwiftUI
import CheinDesign

// Shared pieces for search-map and city-picker (prototype: home-search/00-shared.js map + sheets,
// search.js, zz-discover.js, zz-citysheet.js, zz-fix.js; proto.js sheetDrag).

enum L02MCMetric {
    /// Map pin body (prototype 38 pt teardrop).
    static let pin: CGFloat = CheinHit.minimum - CheinRadius.xs * 0.75
    /// "Me" dot (prototype 18 pt) and its pulse ring spread (22 pt).
    static let dot: CGFloat = CheinSpace.side + 2
    static let ring: CGFloat = CheinSpace.titleToContent - 2
    /// How far the base map pans before it stops (prototype ±80).
    static let panLimit: CGFloat = CheinSpace.cta + CheinSpace.sectionTop - 2
    /// A drag this long shows "Search this area" (prototype 24).
    static let areaDrag: CGFloat = CheinSpace.titleToContent
    /// Action-card picture height (prototype 168).
    static let picture: CGFloat = CheinSpace.rowHeight * 2.7
    /// One A–Z index row (prototype 19).
    static let indexRow: CGFloat = CheinSpace.titleToContent * 0.8
    /// Index scrub bubble (prototype 56).
    static let bubble: CGFloat = CheinSpace.cta + 4
}

/// Prototype timings expressed on the shared beat (L02Timing.beat = 1/8 of the undo window).
enum L02MCTiming {
    /// data-busy spinner (900 ms).
    static var busy: UInt64 { L02Timing.beat * 9 / 5 }
    /// Search / area search / filter reload (800–900 ms).
    static var search: UInt64 { L02Timing.beat * 8 / 5 }
    /// city-picker "locating" settles (1300 ms).
    static var locating: UInt64 { L02Timing.beat * 13 / 5 }
    /// Pop after choosing a city (250 ms), filter → loading (200 ms).
    static var short: UInt64 { L02Timing.beat / 2 }
    /// Pin drop stagger: first render 80 ms, area search 60 ms.
    static var drop: UInt64 { L02Timing.beat * 4 / 25 }
    static var redrop: UInt64 { L02Timing.beat * 3 / 25 }
}

enum L02MCCopy {
    static let mapSearch = CheinCopy(zh: "搜索路线、地点等", en: "Search routes, places, etc.")
    static let mapSearchLabel = CheinCopy(zh: "搜索地图", en: "Search map")
    static let filterMap = CheinCopy(zh: "筛选地图结果", en: "Filter map results")
    static let layers = CheinCopy(zh: "地图图层", en: "Map layers")
    static let searchArea = CheinCopy(zh: "搜索这片区域", en: "Search this area")
    static let searching = CheinCopy(zh: "正在搜索…", en: "Searching…")
    static let me = CheinCopy(zh: "我的位置", en: "My location")
    static let locate = CheinCopy(zh: "定位到当前位置", en: "Locate current position")
    static let located = CheinCopy(zh: "已定位到当前位置", en: "Located at current position")
    static let permOff = CheinCopy(zh: "定位权限未开启", en: "Location permission is off")
    static let permAccess = CheinCopy(zh: "打开设置开启定位权限", en: "Open Settings to enable location permission")
    static let askTitle = CheinCopy(zh: "允许城瘾使用你的位置？", en: "Allow Chein to use your location?")
    static let askMsg = CheinCopy(zh: "在系统设置中允许定位后，地图会显示你附近的活动和据点。", en: "After you allow location in system settings, the map shows events and bases near you.")
    static let retryConn = CheinCopy(zh: "重试连接", en: "Retry connection")
    static let nearby = CheinCopy(zh: "附近活动", en: "Nearby events")
    static let loadFail = CheinCopy(zh: "活动加载失败", en: "Couldn't load event")
    static let loadFailTap = CheinCopy(zh: "活动加载失败，点此重试", en: "Couldn't load event. Tap to retry")
    static let retrying = CheinCopy(zh: "正在重试…", en: "Retrying…")
    static let emptyArea = CheinCopy(zh: "这一带还没有活动", en: "No events around here yet")
    static let emptyHint = CheinCopy(zh: "拖动地图或调整筛选再看看", en: "Drag the map or adjust the filters and look again")
    static let listOnly = CheinCopy(zh: "1 个活动只在列表显示", en: "1 event shows in the list only")
    static let openList = CheinCopy(zh: "打开地图结果列表", en: "Open map results list")
    static let results = CheinCopy(zh: "搜索结果", en: "Search results")
    static let loadMore = CheinCopy(zh: "加载更多", en: "Load more")
    static let allLoaded = CheinCopy(zh: "已加载全部结果", en: "All results loaded")
    static let linkedRoute = CheinCopy(zh: "关联主题路线", en: "Linked theme route")
    static let noAddress = CheinCopy(zh: "位置暂未提供", en: "Location not provided yet")
    static let poiDetail = CheinCopy(zh: "查看据点详情", en: "View stronghold details")
    static let eventDetail = CheinCopy(zh: "查看活动详情", en: "View event details")
    static let linkedTheme = CheinCopy(zh: "查看关联主题", en: "View linked themes")
    static let showAll = CheinCopy(zh: "显示全部活动", en: "Show all events")
    static let adjust = CheinCopy(zh: "调整高度", en: "Adjust height")

    static let chooseCity = CheinCopy(zh: "选择城市", en: "Choose a city")
    static let searchCity = CheinCopy(zh: "搜索城市", en: "Search cities")
    static let current = CheinCopy(zh: "当前定位", en: "Current location")
    static let recent = CheinCopy(zh: "最近访问", en: "Recent")
    static let hot = CheinCopy(zh: "热门城市", en: "Popular cities")
    static let locating = CheinCopy(zh: "定位中…", en: "Locating…")
    static let use = CheinCopy(zh: "使用", en: "Use")
    static let relocate = CheinCopy(zh: "重新定位", en: "Locate me")
    static let retryLocate = CheinCopy(zh: "重试定位", en: "Retry location")
    static let locateFail = CheinCopy(zh: "暂时无法获取当前位置", en: "Can't get your current location")
    static let needPerm = CheinCopy(zh: "需要定位权限", en: "Location permission needed")
    static let needPermMsg = CheinCopy(zh: "无法获取位置。请确认已开启手机定位，并在设置中允许城瘾使用位置信息。", en: "Couldn't get your location. Make sure Location Services is on and allow Chein to use your location in Settings.")
    static let noCity = CheinCopy(zh: "没有找到这个城市", en: "Couldn't find this city")
    static let noCityOpen = CheinCopy(zh: "目前开通了 20 座城市，更多城市即将上线", en: "20 cities are open now, more coming soon")
    static let noCityTry = CheinCopy(zh: "城瘾目前在 40 多个城市开放，换个关键词试试", en: "Chein is open in 40+ cities. Try another keyword")
    static let index = CheinCopy(zh: "字母索引", en: "Alphabetical index")
    static let allCities = CheinCopy(zh: "全部城市", en: "All cities")
}

// MARK: - Sheet with the prototype's drag physics

enum L02MCDetent {
    case fit
    case medium
    case full
}

/// Clear-glass bottom sheet: grabber + title, follows the finger 1:1, rubber-bands upward,
/// snaps on projected position (dismiss past 45 %, medium → large on a flick up), scrim fades with it.
struct L02MCSheet<Content: View>: View {
    let title: String
    var detent: L02MCDetent = .medium
    var sunk = false
    var closeToken = 0
    let onClose: () -> Void
    @ViewBuilder var content: () -> Content
    @Environment(\.cheinLang) private var lang
    @State private var shown = false
    @State private var large = false
    @State private var drag: CGFloat = 0
    @State private var measured: CGFloat = 0
    @State private var closing = false
    @State private var closeTaps = 0
    @State private var detentTaps = 0

    var body: some View {
        GeometryReader { geo in
            let room = max(geo.size.height, 1)
            ZStack(alignment: .bottom) {
                scrim(room)
                panel(room)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        }
        .cheinHaptic(.light, trigger: closeTaps)
        .cheinHaptic(.selection, trigger: detentTaps)
        .onAppear { withAnimation(CheinMotion.sheet) { shown = true } }
        .onChange(of: closeToken) { dismiss() }
    }

    private func scrim(_ room: CGFloat) -> some View {
        let height = max(measured, 1)
        let fade = max(0, 1 - max(drag, 0) / height)
        return CheinColor.ground
            .opacity(shown ? 0.5 * fade : 0)
            .ignoresSafeArea()
            .onTapGesture { dismiss() }
    }

    private func panelHeight(_ room: CGFloat) -> CGFloat? {
        switch detent {
        case .fit: return nil
        case .full: return room - CheinSpace.cta
        case .medium: return large ? room - CheinSpace.cta : room * 0.6
        }
    }

    private func panel(_ room: CGFloat) -> some View {
        let rest = max(measured, room * 0.6)
        return VStack(spacing: 0) {
            grabber
            Text(title)
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .l02Wrap()
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, CheinHit.minimum)
                .padding(.bottom, CheinSpace.cardGap)
                .contentShape(Rectangle())
                .gesture(pull)
                .accessibilityAddTraits(.isHeader)
            if detent == .fit {
                content()
            } else {
                ScrollView { content() }
                    .scrollDismissesKeyboard(.interactively)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: panelHeight(room), alignment: .top)
        .background {
            UnevenRoundedRectangle(topLeadingRadius: CheinRadius.sheet, topTrailingRadius: CheinRadius.sheet, style: .continuous)
                .fill(.ultraThinMaterial)
                .ignoresSafeArea(edges: .bottom)
        }
        .background(
            GeometryReader { box in
                Color.clear
                    .onAppear { measured = box.size.height }
                    .onChange(of: box.size.height) { measured = box.size.height }
            }
        )
        .scaleEffect(sunk ? 0.92 : 1, anchor: .bottom)
        .opacity(sunk ? 0.7 : 1)
        .offset(y: shown ? drag : rest + CheinSpace.sectionTop)
        .animation(CheinMotion.sheet, value: sunk)
        .animation(CheinMotion.sheet, value: large)
        .allowsHitTesting(!sunk && !closing)
    }

    private var grabber: some View {
        Button {
            guard detent == .medium else { return }
            detentTaps += 1
            withAnimation(CheinMotion.sheet) { large.toggle() }
        } label: {
            Capsule()
                .fill(CheinColor.textTertiary)
                .frame(width: CheinSpace.sectionTop + CheinSpace.cardGap / 2, height: CheinRadius.xs / 2)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.titleToContent)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .simultaneousGesture(pull)
        .accessibilityLabel(Text(L02MCCopy.adjust.l02(lang)))
    }

    private var pull: some Gesture {
        DragGesture(minimumDistance: CheinRadius.xs * 0.75, coordinateSpace: .global)
            .onChanged { value in
                var tx = Transaction()
                tx.disablesAnimations = true
                withTransaction(tx) {
                    let raw = value.translation.height
                    drag = raw < 0 ? -CGFloat(pow(Double(-raw), 0.7)) : raw
                }
            }
            .onEnded { value in
                let height = max(measured, 1)
                let projected = drag + value.velocity.height * 0.2
                if projected > height * 0.45 {
                    closeTaps += 1
                    dismiss()
                    return
                }
                if projected < -CheinHit.minimum, detent == .medium, !large {
                    detentTaps += 1
                    withAnimation(CheinMotion.sheet) { large = true }
                }
                withAnimation(CheinMotion.swipeBackCancel) { drag = 0 }
            }
    }

    private func dismiss() {
        guard !closing else { return }
        closing = true
        withAnimation(CheinMotion.sheet) {
            shown = false
            drag = 0
        }
        Task {
            try? await Task.sleep(nanoseconds: L02Timing.beat / 2)
            onClose()
        }
    }
}

// MARK: - Busy pill (data-busy: spinner, then the outcome + success haptic)

struct L02MCBusyPill: View {
    let title: String
    var primary = false
    var small = false
    var wide = false
    var wait: UInt64 = L02MCTiming.busy
    let done: () -> Void
    @State private var busy = false
    @State private var taps = 0
    @State private var finished = 0

    private var ink: Color { primary ? CheinColor.primaryText : CheinColor.textPrimary }

    var body: some View {
        Button {
            guard !busy else { return }
            taps += 1
            busy = true
            Task {
                try? await Task.sleep(nanoseconds: wait)
                busy = false
                finished += 1
                done()
            }
        } label: {
            ZStack {
                Text(title)
                    .lineLimit(1)
                    .opacity(busy ? 0 : 1)
                if busy {
                    ProgressView()
                        .tint(ink)
                        .controlSize(.small)
                }
            }
            .font(.chein(small ? .footnote : .body, weight: .semibold))
            .foregroundStyle(ink)
            .padding(.horizontal, CheinSpace.side)
            .frame(maxWidth: wide ? .infinity : nil, minHeight: small ? CheinSpace.sectionTop + 2 : CheinSpace.cta)
            .background(primary ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
            .frame(minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L02PressStyle())
        .cheinHaptic(.medium, trigger: taps)
        .cheinHaptic(.success, trigger: finished)
        .accessibilityLabel(Text(title))
    }
}

/// Small static pill (btn small): white when `primary`, grey otherwise; 44 pt hit area.
struct L02MCSmallPill: View {
    let title: String
    var primary = false
    var haptic: CheinHaptic = .medium
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Text(title)
                .font(.chein(.footnote, weight: .semibold))
                .lineLimit(1)
                .foregroundStyle(primary ? CheinColor.primaryText : CheinColor.textPrimary)
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinSpace.sectionTop + 2)
                .background(primary ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
                .frame(minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(L02PressStyle())
        .cheinHaptic(haptic, trigger: taps)
    }
}

// MARK: - Map pieces

/// The prototype's fake map (H.mapSvg): river, creek, two parks, a street grid, two arterials and street names.
struct L02MCBaseMap: View {
    let lang: CheinLang

    private static let box = CGSize(width: 560, height: 1050)

    var body: some View {
        Canvas { ctx, size in
            let box = Self.box
            let scale = max(size.width / box.width, size.height / box.height)
            ctx.translateBy(x: (size.width - box.width * scale) / 2, y: (size.height - box.height * scale) / 2)
            ctx.scaleBy(x: scale, y: scale)
            ctx.fill(Path(CGRect(origin: .zero, size: box)), with: .color(CheinColor.ground))
            ctx.fill(Self.creek, with: .color(CheinColor.accent.opacity(0.22)))
            ctx.fill(Self.river, with: .color(CheinColor.accent.opacity(0.22)))
            ctx.fill(Path(ellipseIn: CGRect(x: 100, y: 572, width: 140, height: 96)), with: .color(CheinColor.success.opacity(0.14)))
            ctx.fill(Path(ellipseIn: CGRect(x: 298, y: 784, width: 104, height: 72)), with: .color(CheinColor.success.opacity(0.14)))
            ctx.stroke(Self.streets, with: .color(CheinColor.surface), style: StrokeStyle(lineWidth: 10, lineCap: .round))
            ctx.stroke(Self.arterials, with: .color(CheinColor.secondaryFill), style: StrokeStyle(lineWidth: 16, lineCap: .round))
            for label in Self.labels {
                let text = Text(label.0.l02(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                var layer = ctx
                layer.translateBy(x: label.1.x, y: label.1.y)
                if label.2 != 0 { layer.rotate(by: .degrees(label.2)) }
                layer.draw(text, at: .zero, anchor: .bottomLeading)
            }
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    private static let labels: [(CheinCopy, CGPoint, Double)] = [
        (CheinCopy(zh: "苏州河", en: "Suzhou Creek"), CGPoint(x: 300, y: 320), 0),
        (CheinCopy(zh: "黄浦江", en: "Huangpu River"), CGPoint(x: 440, y: 470), 80),
        (CheinCopy(zh: "复兴公园", en: "Fuxing Park"), CGPoint(x: 130, y: 660), 0),
        (CheinCopy(zh: "延安中路", en: "Yan'an Middle Road"), CGPoint(x: 40, y: 550), 0),
        (CheinCopy(zh: "北京西路", en: "West Beijing Road"), CGPoint(x: 270, y: 150), 0),
        (CheinCopy(zh: "人民路", en: "Renmin Road"), CGPoint(x: 390, y: 690), 0),
        (CheinCopy(zh: "淮海中路", en: "Huaihai Middle Road"), CGPoint(x: 128, y: 890), 0)
    ]

    private static var creek: Path {
        var p = Path()
        p.move(to: CGPoint(x: 0, y: 330))
        p.addCurve(to: CGPoint(x: 300, y: 330), control1: CGPoint(x: 120, y: 300), control2: CGPoint(x: 210, y: 360))
        p.addCurve(to: CGPoint(x: 560, y: 300), control1: CGPoint(x: 390, y: 300), control2: CGPoint(x: 470, y: 260))
        p.addLine(to: CGPoint(x: 560, y: 340))
        p.addCurve(to: CGPoint(x: 300, y: 372), control1: CGPoint(x: 470, y: 300), control2: CGPoint(x: 400, y: 380))
        p.addCurve(to: CGPoint(x: 0, y: 372), control1: CGPoint(x: 200, y: 364), control2: CGPoint(x: 120, y: 340))
        p.closeSubpath()
        return p
    }

    private static var river: Path {
        var p = Path()
        p.move(to: CGPoint(x: 410, y: 0))
        p.addCurve(to: CGPoint(x: 470, y: 520), control1: CGPoint(x: 400, y: 160), control2: CGPoint(x: 430, y: 330))
        p.addCurve(to: CGPoint(x: 500, y: 1050), control1: CGPoint(x: 510, y: 710), control2: CGPoint(x: 520, y: 860))
        p.addLine(to: CGPoint(x: 540, y: 1050))
        p.addCurve(to: CGPoint(x: 500, y: 520), control1: CGPoint(x: 560, y: 860), control2: CGPoint(x: 510, y: 680))
        p.addCurve(to: CGPoint(x: 450, y: 0), control1: CGPoint(x: 490, y: 360), control2: CGPoint(x: 440, y: 160))
        p.closeSubpath()
        return p
    }

    private static var streets: Path {
        var p = Path()
        for y in [160.0, 480, 700, 900] {
            p.move(to: CGPoint(x: 0, y: y))
            p.addLine(to: CGPoint(x: 560, y: y))
        }
        for x in [120.0, 260, 380] {
            p.move(to: CGPoint(x: x, y: 0))
            p.addLine(to: CGPoint(x: x, y: 1050))
        }
        p.move(to: CGPoint(x: 0, y: 260))
        p.addLine(to: CGPoint(x: 560, y: 600))
        p.move(to: CGPoint(x: 60, y: 1050))
        p.addLine(to: CGPoint(x: 520, y: 0))
        return p
    }

    private static var arterials: Path {
        var p = Path()
        p.move(to: CGPoint(x: 0, y: 560))
        p.addCurve(to: CGPoint(x: 560, y: 520), control1: CGPoint(x: 180, y: 540), control2: CGPoint(x: 300, y: 600))
        p.move(to: CGPoint(x: 200, y: 0))
        p.addCurve(to: CGPoint(x: 240, y: 1050), control1: CGPoint(x: 220, y: 300), control2: CGPoint(x: 180, y: 700))
        return p
    }
}

/// Blue "me" dot with the prototype's 2 s pulse ring (box-shadow 0 → 22 pt over 70 % of the cycle).
struct L02MCMeDot: View {
    var body: some View {
        TimelineView(.animation) { timeline in
            let period = CheinUndo.window / 2
            let phase = timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: period) / period
            let grow = CGFloat(min(1, phase / 0.7))
            ZStack {
                Circle()
                    .fill(CheinColor.accent.opacity(0.5 * Double(1 - grow)))
                    .frame(width: L02MCMetric.dot + L02MCMetric.ring * 2 * grow, height: L02MCMetric.dot + L02MCMetric.ring * 2 * grow)
                Circle()
                    .fill(CheinColor.accent)
                    .frame(width: L02MCMetric.dot, height: L02MCMetric.dot)
                    .overlay(Circle().stroke(CheinColor.primaryFill, lineWidth: 3))
            }
            .frame(width: L02MCMetric.dot + L02MCMetric.ring * 2, height: L02MCMetric.dot + L02MCMetric.ring * 2)
        }
        .allowsHitTesting(false)
    }
}

/// Teardrop pin (border-radius 50% 50% 50% 4px, rotated −45°): white for events, orange for merchants.
/// Drops in from above with the spring, staggered; the selected pin grows to 1.25×.
struct L02MCPin: View {
    let merchant: Bool
    let selected: Bool
    let index: Int
    let stagger: UInt64
    let token: Int
    let label: String
    let action: () -> Void
    @State private var landed = false
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Image(systemName: merchant ? "storefront.fill" : "flag.fill")
                .font(.chein(.subhead, weight: .bold))
                .foregroundStyle(CheinColor.primaryText)
                .frame(width: L02MCMetric.pin, height: L02MCMetric.pin)
                .background {
                    UnevenRoundedRectangle(
                        topLeadingRadius: L02MCMetric.pin / 2,
                        bottomLeadingRadius: CheinRadius.xs / 2,
                        bottomTrailingRadius: L02MCMetric.pin / 2,
                        topTrailingRadius: L02MCMetric.pin / 2,
                        style: .continuous
                    )
                    .fill(merchant ? CheinColor.warning : CheinColor.primaryFill)
                    .rotationEffect(.degrees(-45))
                    .shadow(color: CheinColor.ground.opacity(0.45), radius: CheinRadius.xs - 1, y: CheinRadius.xs - 2)
                }
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(L02PressStyle(scale: 0.9))
        .scaleEffect(selected ? 1.25 : 1, anchor: .bottom)
        .animation(CheinMotion.pop, value: selected)
        .offset(y: landed ? 0 : -L02MCMetric.pin * 0.6)
        .opacity(landed ? 1 : 0)
        .cheinHaptic(.selection, trigger: taps)
        .accessibilityLabel(Text(label))
        .task(id: token) {
            var tx = Transaction()
            tx.disablesAnimations = true
            withTransaction(tx) { landed = false }
            try? await Task.sleep(nanoseconds: UInt64(index) * stagger)
            withAnimation(CheinMotion.pop) { landed = true }
        }
    }
}

/// H.actItem: picture with category chip and tags, name, linked-route note, address (opens the address sheet), time.
struct L02MCActCard: View {
    let point: L02MapPoint
    let onOpen: () -> Void
    let onAddress: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            picture
                .contentShape(Rectangle())
                .onTapGesture(perform: onOpen)
            VStack(alignment: .leading, spacing: 0) {
                Text(point.name.l02(lang))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l02Wrap()
                if !point.topicID.isEmpty {
                    Text(L02MCCopy.linkedRoute.l02(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.accent)
                        .l02Wrap()
                        .padding(.top, CheinRadius.xs / 2)
                }
                Button(action: onAddress) {
                    meta("mappin", point.address.zh.isEmpty ? L02MCCopy.noAddress.l02(lang) : point.address.l02(lang))
                        .frame(minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L02PressStyle(scale: 0.98))
                .accessibilityHint(Text(CheinCopy(zh: "在地图中打开", en: "Open in map").l02(lang)))
                meta("clock", "\(point.start) - \(point.end)")
            }
            .padding(.horizontal, CheinRadius.s + 2)
            .padding(.top, CheinRadius.s)
            .padding(.bottom, CheinRadius.s + 2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .onTapGesture(perform: onOpen)
        }
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .clipShape(CheinRadius.continuous(CheinRadius.m))
        .accessibilityElement(children: .contain)
    }

    private var tint: Color { point.merchant ? CheinColor.warning : (point.id == "a1" ? CheinColor.accent : CheinColor.sealInk) }

    private var picture: some View {
        ZStack(alignment: .topLeading) {
            LinearGradient(colors: [tint.opacity(0.55), CheinColor.surface], startPoint: .topTrailing, endPoint: .bottomLeading)
            Image(systemName: point.merchant ? "cup.and.saucer" : "flag.checkered")
                .font(.chein(.largeTitle))
                .foregroundStyle(CheinColor.textTertiary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityHidden(true)
            chip(point.label.l02(lang))
                .padding(CheinRadius.s - 2)
            HStack(spacing: CheinRadius.xs - 2) {
                ForEach(point.tags, id: \.zh) { tag in chip(tag.l02(lang)) }
            }
            .padding(CheinRadius.s - 2)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
        }
        .frame(maxWidth: .infinity)
        .frame(height: L02MCMetric.picture)
        .clipped()
        .accessibilityLabel(Text(point.name.l02(lang)))
        .accessibilityAddTraits(.isButton)
    }

    private func chip(_ text: String) -> some View {
        Text(text)
            .font(.chein(.caption, weight: .semibold))
            .foregroundStyle(CheinColor.textPrimary)
            .lineLimit(1)
            .padding(.horizontal, CheinRadius.s - 2)
            .padding(.vertical, CheinRadius.xs / 2)
            .background(.ultraThinMaterial, in: Capsule())
    }

    private func meta(_ icon: String, _ text: String) -> some View {
        HStack(spacing: CheinRadius.xs - 2) {
            Image(systemName: icon)
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .accessibilityHidden(true)
            Text(text)
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .l02Wrap()
                .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
        }
        .padding(.top, CheinRadius.xs)
    }
}

// MARK: - Compact city sheet (owner 12-12 #25, zz-citysheet.js)

/// The compact city switcher every city button opens: current location, recent, hot cities, then 全部城市 → city-picker.
/// Present it as an overlay; it animates itself in and out and calls `onClose` when gone.
struct L02MCCitySheet: View {
    let onClose: () -> Void
    @EnvironmentObject private var session: L02Session
    @Environment(\.cheinLang) private var lang
    @State private var recent: [String] = L02City.recentSeed
    @State private var closeToken = 0
    @State private var openAll = false
    @State private var taps = 0

    var body: some View {
        L02MCSheet(title: L02Copy.switchCity.l02(lang), detent: .fit, closeToken: closeToken, onClose: finish) {
            VStack(alignment: .leading, spacing: 0) {
                locationRow
                let rec = recent.filter { $0 != session.city.zh }.prefix(3)
                if !rec.isEmpty {
                    header(L02MCCopy.recent)
                    grid(Array(rec))
                }
                header(L02MCCopy.hot)
                grid(L02City.hot)
                CheinButton(L02MCCopy.allCities.l02(lang), kind: .secondary, haptic: .light) {
                    openAll = true
                    closeToken += 1
                }
                .padding(.top, CheinSpace.side + 2)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.titleToContent)
        }
        .cheinHaptic(.selection, trigger: taps)
    }

    private var locationRow: some View {
        Button { pick(L02City.shanghai) } label: {
            HStack(spacing: CheinRadius.s) {
                Image(systemName: "location.fill")
                    .foregroundStyle(CheinColor.textPrimary)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(L02City.shanghai.name.l02(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                    Text(L02MCCopy.current.l02(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textTertiary)
                }
                Spacer(minLength: CheinSpace.side)
                if session.city.zh == L02City.shanghai.zh {
                    Image(systemName: "checkmark")
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
            .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.m))
            .contentShape(Rectangle())
        }
        .buttonStyle(L02PressStyle(scale: 0.98))
    }

    private func header(_ copy: CheinCopy) -> some View {
        Text(copy.l02(lang))
            .font(.chein(.footnote, weight: .semibold))
            .foregroundStyle(CheinColor.textTertiary)
            .padding(.top, CheinSpace.side + 2)
            .padding(.bottom, CheinRadius.s - 2)
            .padding(.horizontal, 2)
    }

    private func grid(_ ids: [String]) -> some View {
        let cities = ids.compactMap { id in L02City.all.first { $0.zh == id } }
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CheinRadius.s - 2), count: 3), spacing: CheinRadius.s - 2) {
            ForEach(cities) { city in
                Button { pick(city) } label: {
                    Text(city.short(lang))
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(city.zh == session.city.zh ? CheinColor.primaryText : CheinColor.textPrimary)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .background(city.zh == session.city.zh ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
                }
                .buttonStyle(L02PressStyle())
                .accessibilityAddTraits(city.zh == session.city.zh ? .isSelected : [])
            }
        }
    }

    private func pick(_ city: L02City) {
        taps += 1
        recent = [city.zh] + recent.filter { $0 != city.zh }
        if recent.count > 4 { recent = Array(recent.prefix(4)) }
        session.city = city
        session.say(CheinCopy(zh: "已切换到\(city.short(.zh))", en: "Switched to \(city.en)"), lang)
        closeToken += 1
    }

    private func finish() {
        onClose()
        if openAll { session.open(CheinLink.to("city-picker")) }
    }
}
