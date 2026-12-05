import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

/// cloud-1205 monopoly-island: City Monopoly's navigation, guided steps, tips and alerts in the Dynamic Island and on the
/// Lock Screen (`CityIslandActivityAttributes`), after the owner-approved prototype v26 (`mono17.js` / `mono17.css`).
/// Compact: a store-type dot + "N 分钟". Expanded: split-flap minutes, "导航 · <type>", "去 <shop>" / "到了 · <shop>",
/// distance + state, 3-segment progress, a mini route map, and the footer (owner avatar, "<owner>的店",
/// "到了打卡付 N 城币", 结束导航 / 开始走). Alerts, guided steps and tips use the same island; the app picks the mode
/// (alerts > guided steps > navigation > tips, `CityIslandMode.resolve`).
/// The mini map is drawn with simple shapes (no live map in a Live Activity): the route ahead dotted, the walked part a solid
/// glowing line in the type colour, the shop pin with its name, and the player's dot with a static halo.
/// The system island is at most 160 pt tall when expanded, so the prototype's 286 px card is set tighter here.
struct CityIslandLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: CityIslandActivityAttributes.self) { context in
            CityIslandLockScreenView(state: context.state)
                .padding(14)
                .activityBackgroundTint(Color.black)
                .activitySystemActionForegroundColor(.white)
                .environment(\.colorScheme, .dark)
                .widgetURL(QuestWidgetLinks.roam)
        } dynamicIsland: { context in
            let state = context.state
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    if state.mode == .nav, let nav = state.nav {
                        CityIslandFlap(nav: nav)
                    } else if state.mode == .alert, let alert = state.alert {
                        CityIslandAlertIcon(alert: alert)
                    } else if let guide = state.guide {
                        CityIslandGuideMark(guide: guide)
                    }
                }
                DynamicIslandExpandedRegion(.center) {
                    if state.mode == .nav, let nav = state.nav {
                        CityIslandNavHead(nav: nav)
                    } else if state.mode == .alert, let alert = state.alert {
                        CityIslandAlertText(alert: alert)
                    } else if let guide = state.guide {
                        CityIslandGuideText(guide: guide)
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    if state.mode == .alert, let amount = state.alert?.amount {
                        CityIslandAmount(amount: amount)
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    if state.mode == .nav, let nav = state.nav {
                        VStack(spacing: 6) {
                            CityIslandMap(nav: nav).frame(height: 48)
                            CityIslandFooter(nav: nav)
                        }
                    } else if state.mode == .guide || state.mode == .tip, let guide = state.guide {
                        CityIslandGuideButtons(guide: guide, tip: state.mode == .tip)
                    }
                }
            } compactLeading: {
                CityIslandDot(state: state, size: 24)
            } compactTrailing: {
                CityIslandCompactText(state: state)
            } minimal: {
                CityIslandDot(state: state, size: 22)
            }
            .keylineTint(CityIslandColor.accent(state))
            .widgetURL(QuestWidgetLinks.roam)
        }
    }
}

// MARK: Colour

enum CityIslandColor {
    static func hex(_ value: UInt32, opacity: Double = 1) -> Color {
        Color(.sRGB, red: Double((value >> 16) & 0xFF) / 255, green: Double((value >> 8) & 0xFF) / 255,
              blue: Double(value & 0xFF) / 255, opacity: opacity)
    }
    static func ink(_ value: UInt32) -> Color { CityIslandStyle.inkIsDark(value) ? .black : .white }
    /// Prototype text colours: `#F5F5F7`, secondary `rgba(235,235,245,.6)`.
    static let text = hex(0xF5F5F7)
    static let secondary = hex(0xEBEBF5, opacity: 0.6)
    static let mapGround = hex(0x0E0E10)
    static let tile = hex(0x1C1C1E)
    static let button = hex(0x2C2C2E)
    static let coin = hex(0xFFD60A)

    /// The dot colour of the compact island for the current mode.
    static func accentHex(_ state: CityIslandContent) -> UInt32 {
        switch state.mode {
        case .nav: return state.nav?.hex ?? CityIslandStyle.unknownHex
        case .alert: return state.alert?.hex ?? CityIslandStyle.neutralHex
        case .guide, .tip: return CityIslandStyle.guideHex
        }
    }
    static func accent(_ state: CityIslandContent) -> Color { hex(accentHex(state)) }
}

// MARK: Compact / minimal

/// Compact leading and minimal: the coloured dot with the mode's glyph (turn arrow / bulb).
struct CityIslandDot: View {
    let state: CityIslandContent
    let size: CGFloat
    var body: some View {
        let value = CityIslandColor.accentHex(state)
        Image(systemName: state.mode == .nav ? "arrow.turn.up.right" : "lightbulb.fill")
            .font(.system(size: size * 0.5, weight: .bold))
            .foregroundStyle(CityIslandColor.ink(value))
            .frame(width: size, height: size)
            .background(Circle().fill(CityIslandColor.hex(value)))
            .accessibilityHidden(true)
    }
}

/// Compact trailing: "N 分钟" / "到了" (nav), the alert's amount or 新消息, "引导 1/3" or 提示.
struct CityIslandCompactText: View {
    let state: CityIslandContent
    var body: some View {
        Group {
            switch state.mode {
            case .nav:
                if let nav = state.nav {
                    if nav.arrived {
                        Text("cityIsland.arrived")
                    } else if let minutes = nav.minutes {
                        Text("cityIsland.minutes \(minutes)").contentTransition(.numericText(countsDown: true))
                    } else {
                        Text(verbatim: "—")
                    }
                }
            case .alert:
                if let amount = state.alert?.amount { Text(verbatim: amount) } else { Text("cityIsland.alert.new") }
            case .guide:
                if let step = state.guide?.step { Text("cityIsland.guide.step \(step)") } else { Text("cityIsland.tip") }
            case .tip:
                Text("cityIsland.tip")
            }
        }
        .font(.system(size: 14, weight: .bold, design: .rounded))
        .foregroundStyle(state.mode == .alert ? CityIslandColor.accent(state) : CityIslandColor.text)
        .lineLimit(1)
        .accessibilityLabel(CityIslandA11y.compact(state))
    }
}

enum CityIslandA11y {
    static func compact(_ state: CityIslandContent) -> Text {
        switch state.mode {
        case .nav:
            guard let nav = state.nav else { return Text(verbatim: "") }
            return Text("cityIsland.a11y.nav \(nav.shopName)")
        case .alert: return Text(verbatim: state.alert?.title ?? "")
        case .guide, .tip: return Text("cityIsland.tip")
        }
    }
}

// MARK: Navigation (expanded / Lock Screen)

/// The split-flap minutes: two dark tiles with a hairline across the middle and 分钟 under them.
struct CityIslandFlap: View {
    let nav: CityIslandNav
    var compactHeight = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        let digits = Array(nav.flapDigits)
        VStack(spacing: 3) {
            HStack(spacing: 4) {
                ForEach(0..<2, id: \.self) { index in
                    tile(String(digits[min(index, digits.count - 1)]))
                }
            }
            Text("cityIsland.flap.unit")
                .font(.system(size: 9, weight: .semibold, design: .monospaced))
                .tracking(2)
                .foregroundStyle(CityIslandColor.hex(0xEBEBF5, opacity: 0.5))
        }
        .padding(.horizontal, 6)
        .padding(.top, 6)
        .padding(.bottom, 4)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(CityIslandColor.tile))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color.white.opacity(0.06), lineWidth: 1))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(nav.minutes.map { Text("cityIsland.minutes \($0)") } ?? Text(verbatim: "—"))
    }

    private func tile(_ digit: String) -> some View {
        Text(verbatim: digit)
            .font(.system(size: compactHeight ? 24 : 30, weight: .heavy, design: .rounded))
            .foregroundStyle(CityIslandColor.text)
            .contentTransition(reduceMotion ? .identity : .numericText(countsDown: true))
            .frame(width: compactHeight ? 26 : 32, height: compactHeight ? 34 : 42)
            .background(RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(LinearGradient(colors: [CityIslandColor.hex(0x2E2E31), CityIslandColor.hex(0x232326)],
                                     startPoint: .top, endPoint: .bottom)))
            .overlay(Rectangle().fill(Color.black.opacity(0.55)).frame(height: 1))
            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
    }
}

/// Eyebrow "• 导航 · 餐厅", title "去 <shop>" / "到了 · <shop>", the coloured distance line and the 3-segment progress.
struct CityIslandNavHead: View {
    let nav: CityIslandNav
    var body: some View {
        let tint = CityIslandColor.hex(nav.hex)
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 5) {
                Circle().fill(tint).frame(width: 6, height: 6)
                if let type = nav.type {
                    Text("cityIsland.eyebrow \(Text(LocalizedStringKey(type.labelKey)))")
                } else {
                    Text("cityIsland.eyebrow.plain")
                }
            }
            .font(.system(size: 11, weight: .regular))
            .foregroundStyle(CityIslandColor.secondary)
            Group {
                if nav.arrived { Text("cityIsland.title.arrived \(nav.shopName)") } else { Text("cityIsland.title.go \(nav.shopName)") }
            }
            .font(.system(size: 17, weight: .semibold))
            .foregroundStyle(CityIslandColor.text)
            .lineLimit(1)
            Group {
                if nav.arrived {
                    Text("cityIsland.sub.door")
                } else if nav.walking {
                    Text("cityIsland.sub.walking \(CityIslandText.distance(nav.distanceMeters))")
                } else {
                    Text("cityIsland.sub.idle \(CityIslandText.distance(nav.distanceMeters))")
                }
            }
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(tint)
            .brightness(0.1)
            .lineLimit(1)
            HStack(spacing: 4) {
                ForEach(0..<3, id: \.self) { index in
                    Capsule().fill(Color.white.opacity(0.14))
                        .overlay(alignment: .leading) {
                            Capsule().fill(tint).scaleEffect(x: nav.segmentFill(index), y: 1, anchor: .leading)
                        }
                        .frame(height: 3)
                }
            }
            .padding(.top, 3)
            .accessibilityElement(children: .ignore)
            .accessibilityValue(Text(verbatim: "\(Int((nav.progress * 100).rounded()))%"))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// The mini route map in simple shapes (prototype `islandMap`).
struct CityIslandMap: View {
    let nav: CityIslandNav
    static let labelWidth: CGFloat = 110
    var body: some View {
        let tint = CityIslandColor.hex(nav.hex)
        let walked = Array(nav.route.prefix(max(0, nav.walkedIndex) + 1)) + (nav.me.map { [$0] } ?? [])
        let showsWalked = nav.walkedIndex > 0 || nav.walking
        ZStack {
            RoundedRectangle(cornerRadius: 14, style: .continuous).fill(CityIslandColor.mapGround)
            CityIslandRouteShape(points: nav.route)
                .stroke(CityIslandColor.hex(0xF5F5F7, opacity: 0.55),
                        style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round, dash: [1, 6]))
            if showsWalked, walked.count > 1 {
                CityIslandRouteShape(points: walked)
                    .stroke(tint.opacity(0.22), style: StrokeStyle(lineWidth: 9, lineCap: .round, lineJoin: .round))
                CityIslandRouteShape(points: walked)
                    .stroke(tint, style: StrokeStyle(lineWidth: 3.4, lineCap: .round, lineJoin: .round))
            }
            if let destination = nav.destination {
                CityIslandMarker(point: destination) {
                    ZStack {
                        Circle().fill(CityIslandColor.text).frame(width: 14, height: 14)
                        Circle().fill(CityIslandColor.mapGround).frame(width: 6, height: 6)
                    }
                }
                // Prototype: the label sits 12 pt left of the pin when the shop is right of centre, else right of it.
                let left = destination.x > 0.5
                CityIslandMarker(point: destination, dx: left ? -(12 + Self.labelWidth / 2) : 12 + Self.labelWidth / 2) {
                    Text(verbatim: nav.shopName)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(CityIslandColor.text)
                        .lineLimit(1)
                        .padding(.horizontal, 7)
                        .frame(height: 18)
                        .background(Capsule().fill(CityIslandColor.tile))
                        .overlay(Capsule().strokeBorder(Color.white.opacity(0.14), lineWidth: 1))
                        .frame(maxWidth: Self.labelWidth, alignment: left ? .trailing : .leading)
                        .frame(width: Self.labelWidth, alignment: left ? .trailing : .leading)
                }
            }
            if let me = nav.me {
                CityIslandMarker(point: me) {
                    ZStack {
                        Circle().fill(tint.opacity(0.2)).frame(width: 26, height: 26)
                        Circle().fill(CityIslandColor.text).frame(width: 16, height: 16)
                        Circle().fill(tint).frame(width: 11, height: 11)
                    }
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("cityIsland.map"))
    }
}

/// A polyline through 0…1 points scaled to the frame.
struct CityIslandRouteShape: Shape {
    let points: [CityIslandPoint]
    func path(in rect: CGRect) -> Path {
        var path = Path()
        guard let first = points.first else { return path }
        path.move(to: CGPoint(x: rect.minX + first.x * rect.width, y: rect.minY + first.y * rect.height))
        for point in points.dropFirst() {
            path.addLine(to: CGPoint(x: rect.minX + point.x * rect.width, y: rect.minY + point.y * rect.height))
        }
        return path
    }
}

/// Places `content` centred on a 0…1 point, shifted by `dx` points (the shop label sits beside its pin).
struct CityIslandMarker<Content: View>: View {
    let point: CityIslandPoint
    var dx: CGFloat = 0
    @ViewBuilder let content: Content
    var body: some View {
        GeometryReader { proxy in
            content.position(x: point.x * proxy.size.width + dx, y: point.y * proxy.size.height)
        }
    }
}

/// Owner avatar, "<owner>的店" over "到了打卡付 N 城币", then 结束导航 and the round 开始走.
struct CityIslandFooter: View {
    let nav: CityIslandNav
    var buttonSize: CGFloat = 40
    var body: some View {
        HStack(spacing: 10) {
            CityIslandAvatar(nav: nav, size: 32)
            VStack(alignment: .leading, spacing: 1) {
                ownerLine.font(.system(size: 14, weight: .semibold)).foregroundStyle(CityIslandColor.text)
                footLine.font(.system(size: 11)).foregroundStyle(CityIslandColor.secondary)
            }
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            Button(intent: CityIslandActionIntent(.endRoute)) {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(CityIslandColor.text)
                    .frame(width: buttonSize, height: buttonSize)
                    .background(Circle().fill(CityIslandColor.button))
                    .overlay(Circle().strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("cityIsland.action.end"))
            Button(intent: CityIslandActionIntent(.startWalk)) {
                Image(systemName: "figure.walk")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(CityIslandColor.ink(nav.hex))
                    .frame(width: buttonSize, height: buttonSize)
                    .background(Circle().fill(CityIslandColor.hex(nav.hex)))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("cityIsland.action.walk"))
        }
    }

    @ViewBuilder private var ownerLine: some View {
        switch nav.owner {
        case .house: Text("cityIsland.owner.house")
        case .mine: Text("cityIsland.owner.mine")
        case .other: Text("cityIsland.owner.other \(nav.ownerName ?? "—")")
        }
    }

    @ViewBuilder private var footLine: some View {
        if nav.isChance {
            Text("cityIsland.foot.chance")
        } else {
            switch nav.owner {
            case .house: Text("cityIsland.foot.claim")
            case .mine: Text("cityIsland.foot.mine")
            case .other:
                if let price = nav.visitPrice { Text("cityIsland.foot.pay \(price)") } else { Text(verbatim: "—") }
            }
        }
    }
}

/// The holder's initial on their colour; 空 on grey for a shop nobody holds (prototype `avatar()` / `gav`).
struct CityIslandAvatar: View {
    let nav: CityIslandNav
    let size: CGFloat
    var body: some View {
        let fill = nav.owner == .house ? CityIslandStyle.neutralHex : (nav.ownerHex ?? CityIslandStyle.neutralHex)
        Group {
            if nav.owner == .house {
                Text("cityIsland.owner.house.mark")
            } else {
                Text(verbatim: nav.ownerMark ?? String((nav.ownerName ?? "—").prefix(1)))
            }
        }
        .font(.system(size: size * 0.42, weight: .bold))
        .foregroundStyle(CityIslandColor.ink(fill))
        .frame(width: size, height: size)
        .background(Circle().fill(CityIslandColor.hex(fill)))
        .accessibilityHidden(true)
    }
}

// MARK: Alerts

struct CityIslandAlertIcon: View {
    let alert: CityIslandAlert
    var body: some View {
        let fill = alert.hex ?? CityIslandStyle.neutralHex
        Group {
            if let mark = alert.mark {
                Text(verbatim: mark).font(.system(size: 18, weight: .bold))
            } else {
                Image(systemName: alert.symbol ?? "bell.fill").font(.system(size: 18, weight: .semibold))
            }
        }
        .foregroundStyle(CityIslandColor.ink(fill))
        .frame(width: 44, height: 44)
        .background(Circle().fill(CityIslandColor.hex(fill)))
        .accessibilityHidden(true)
    }
}

struct CityIslandAlertText: View {
    let alert: CityIslandAlert
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: alert.title)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(CityIslandColor.text)
            if let subtitle = alert.subtitle {
                Text(verbatim: subtitle).font(.system(size: 12)).foregroundStyle(CityIslandColor.hex(0xEBEBF5, opacity: 0.62))
            }
        }
        .lineLimit(1)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

struct CityIslandAmount: View {
    let amount: String
    var body: some View {
        Text(verbatim: amount)
            .font(.system(size: 20, weight: .heavy, design: .rounded))
            .foregroundStyle(CityIslandColor.coin)
            .lineLimit(1)
    }
}

// MARK: Guided steps and tips

/// "1/3" for a guided step, the bulb for a tip.
struct CityIslandGuideMark: View {
    let guide: CityIslandGuide
    var body: some View {
        Group {
            if let step = guide.step {
                Text(verbatim: step).font(.system(size: 13, weight: .heavy, design: .rounded))
            } else {
                Image(systemName: "lightbulb.fill").font(.system(size: 18, weight: .semibold))
            }
        }
        .foregroundStyle(Color.black)
        .frame(width: 40, height: 40)
        .background(Circle().fill(CityIslandColor.hex(CityIslandStyle.guideHex)))
        .accessibilityHidden(true)
    }
}

struct CityIslandGuideText: View {
    let guide: CityIslandGuide
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: guide.title).font(.system(size: 15, weight: .semibold)).foregroundStyle(CityIslandColor.text)
                .lineLimit(1)
            if let subtitle = guide.subtitle {
                Text(verbatim: subtitle).font(.system(size: 12)).foregroundStyle(CityIslandColor.secondary).lineLimit(2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// The step's primary (带我过去 / 知道了) and 跳过; a tip only has its close.
struct CityIslandGuideButtons: View {
    let guide: CityIslandGuide
    let tip: Bool
    var body: some View {
        HStack(spacing: 8) {
            if tip {
                Spacer(minLength: 0)
                Button(intent: CityIslandActionIntent(.guideDone)) {
                    Image(systemName: "xmark").font(.system(size: 13, weight: .bold))
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(CityIslandColor.button))
                }
                .buttonStyle(.plain)
                .foregroundStyle(CityIslandColor.text)
                .accessibilityLabel(Text("cityIsland.close"))
            } else {
                if let primary = guide.primary {
                    Button(intent: CityIslandActionIntent(primary == .takeMe ? .guideTakeMe : .guideDone)) {
                        Group {
                            if primary == .takeMe { Text("cityIsland.guide.takeMe") } else { Text("cityIsland.guide.gotIt") }
                        }
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Color.black)
                        .frame(maxWidth: .infinity)
                        .frame(height: 40)
                        .background(Capsule().fill(CityIslandColor.text))
                    }
                    .buttonStyle(.plain)
                }
                if guide.primary != .gotIt {
                    Button(intent: CityIslandActionIntent(.guideDone)) {
                        Text("cityIsland.guide.skip")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(CityIslandColor.secondary)
                            .frame(minWidth: 56)
                            .frame(height: 40)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

// MARK: Lock Screen

/// Same content as the expanded island, at the Lock Screen's width (also ≤ 160 pt tall).
struct CityIslandLockScreenView: View {
    let state: CityIslandContent
    var body: some View {
        switch state.mode {
        case .nav:
            if let nav = state.nav {
                VStack(spacing: 8) {
                    HStack(alignment: .center, spacing: 12) {
                        CityIslandFlap(nav: nav)
                        CityIslandNavHead(nav: nav)
                    }
                    CityIslandMap(nav: nav).frame(height: 40)
                    CityIslandFooter(nav: nav, buttonSize: 36)
                }
            }
        case .alert:
            if let alert = state.alert {
                HStack(spacing: 12) {
                    CityIslandAlertIcon(alert: alert)
                    CityIslandAlertText(alert: alert)
                    if let amount = alert.amount { CityIslandAmount(amount: amount) }
                }
            }
        case .guide, .tip:
            if let guide = state.guide {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 12) {
                        CityIslandGuideMark(guide: guide)
                        CityIslandGuideText(guide: guide)
                    }
                    CityIslandGuideButtons(guide: guide, tip: state.mode == .tip)
                }
            }
        }
    }
}
