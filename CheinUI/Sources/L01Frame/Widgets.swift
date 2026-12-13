import CheinDesign
import SwiftUI

struct WidgetsGalleryPage: View {
    let state: String
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @State private var eventAt = Date().addingTimeInterval((9 * 60 + 49) * 60 + 12)
    @State private var roamStart: Date?
    @State private var interestTick = 0
    @State private var standbyOpen = false
    @State private var standbyLanded = false
    @StateObject private var deck = L01Deck()

    private let skies = ["dawn", "day", "dusk", "night"]
    private let looks = ["default", "dark", "clear", "tinted"]

    var body: some View {
        L01Scroll {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L01PushedHeader(title: CheinCopy(zh: "小组件", en: "Widgets")) {
                    Button {
                        session.widgetNotes.toggle()
                    } label: {
                        Text(CheinCopy(zh: "标注", en: "Notes").text(lang))
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(session.widgetNotes ? CheinColor.primaryText : CheinColor.textPrimary)
                            .padding(.horizontal, CheinSpace.side)
                            .frame(minHeight: CheinHit.minimum)
                            .background(session.widgetNotes ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
                    }
                    .buttonStyle(L01RootMinePressStyle())
                    .accessibilityAddTraits(session.widgetNotes ? .isSelected : [])
                }
                L01Text(CheinCopy(zh: "天色", en: "Sky"))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textSecondary)
                    .padding(.horizontal, CheinSpace.side)
                L01Text(CheinCopy(zh: "跟随日出日落自动切换", en: "Follows sunrise and sunset"))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                    .padding(.horizontal, CheinSpace.side)
                L01Segments(
                    titles: [
                        CheinCopy(zh: "黎明", en: "Dawn"),
                        CheinCopy(zh: "白天", en: "Day"),
                        CheinCopy(zh: "黄昏", en: "Dusk"),
                        CheinCopy(zh: "夜晚", en: "Night")
                    ],
                    index: skyIndex
                )
                L01Text(CheinCopy(zh: "外观 · iOS 26", en: "Appearance · iOS 26"))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textSecondary)
                    .padding(.horizontal, CheinSpace.side)
                L01Segments(
                    titles: [
                        CheinCopy(zh: "默认", en: "Default"),
                        CheinCopy(zh: "深色", en: "Dark"),
                        CheinCopy(zh: "透明", en: "Clear"),
                        CheinCopy(zh: "着色", en: "Tinted")
                    ],
                    index: lookIndex
                )
                home
                lock
                standby
                control
            }
        }
        .background(skyWash.ignoresSafeArea())
        .accessibilityAction {
            deck.ask = nil
            deck.menu = nil
            standbyOpen = false
            standbyLanded = false
        }
        .overlay { L01DeckHost(deck: deck) }
        .overlay { standbyZoom }
        .onAppear {
            switch state {
            case "dawn", "dusk", "night": session.widgetSky = state
            case "clear", "tinted": session.widgetLook = state
            case "annotated": session.widgetNotes = true
            case "normal":
                session.widgetSky = "day"
                session.widgetLook = "default"
            default: break
            }
            if session.widgetRoaming, roamStart == nil { roamStart = Date() }
        }
    }

    private var skyIndex: Binding<Int> {
        Binding(
            get: { skies.firstIndex(of: session.widgetSky) ?? 1 },
            set: { session.widgetSky = skies[$0] }
        )
    }

    private var lookIndex: Binding<Int> {
        Binding(
            get: { looks.firstIndex(of: session.widgetLook) ?? 0 },
            set: { session.widgetLook = looks[$0] }
        )
    }

    private var skyWash: Color {
        switch session.widgetSky {
        case "dawn": CheinColor.warning.opacity(0.35)
        case "dusk": CheinColor.sealInk.opacity(0.35)
        case "night": CheinColor.accent.opacity(0.28)
        default: CheinColor.accent.opacity(0.12)
        }
    }

    private var home: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            sectionHead(
                CheinCopy(zh: "主屏幕", en: "Home Screen"),
                CheinCopy(zh: "小 170×170 · 中 364×170 · 大 364×382 · 圆角 22", en: "Small 170×170 · Medium 364×170 · Large 364×382 · Radius 22"),
                done: true
            )
            HStack(alignment: .top, spacing: CheinSpace.cardGap) {
                slot("city", CheinCopy(zh: "城市进度", en: "City progress"), CheinCopy(zh: "小", en: "Small"), page: "roam-passport", ann: cityAnn) { cityWidget }
                slot("streak", CheinCopy(zh: "连续探索", en: "Streak"), CheinCopy(zh: "小", en: "Small"), page: "growth", ann: streakAnn) { streakWidget }
            }
            .padding(.horizontal, CheinSpace.side)
            eventSlot
                .padding(.horizontal, CheinSpace.side)
            appRow
            slot("passport", CheinCopy(zh: "漫游护照", en: "Roam Passport"), CheinCopy(zh: "大", en: "Large"), page: "p3-stamp-album", ann: passportAnn) { passportWidget }
                .padding(.horizontal, CheinSpace.side)
            HStack(spacing: CheinSpace.cardGap) {
                Image(systemName: "magnifyingglass")
                L01Text(CheinCopy(zh: "搜索", en: "Search"))
            }
            .font(.chein(.footnote))
            .foregroundStyle(CheinColor.textSecondary)
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            .background(CheinColor.secondaryFill, in: Capsule())
            .padding(.horizontal, CheinSpace.side)
            .accessibilityHidden(true)
            HStack(spacing: CheinSpace.side) {
                ForEach(["phone.fill", "safari", "message.fill", "music.note"], id: \.self) { symbol in
                    Image(systemName: symbol)
                        .font(.chein(.title3))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                        .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.m))
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, CheinSpace.side)
            .accessibilityHidden(true)
        }
    }

    private var cityWidget: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            HStack {
                Label(CheinCopy(zh: "徐汇", en: "Xuhui").text(lang), systemImage: "mappin")
                    .font(.chein(.caption, weight: .semibold))
                Spacer()
                Image(systemName: "hexagon.fill")
            }
            .foregroundStyle(CheinColor.textPrimary)
            ZStack {
                Circle().stroke(CheinColor.textTertiary, lineWidth: CheinRadius.xs)
                Circle()
                    .trim(from: 0, to: 0.174)
                    .stroke(CheinColor.textPrimary, style: StrokeStyle(lineWidth: CheinRadius.xs, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                HStack(alignment: .firstTextBaseline, spacing: 0) {
                    Text("17.4").font(.chein(.title3, weight: .bold))
                    Text("%").font(.chein(.caption, weight: .bold))
                }
                .foregroundStyle(CheinColor.textPrimary)
            }
            .frame(width: CheinSpace.rowHeight + CheinSpace.side, height: CheinSpace.rowHeight + CheinSpace.side)
            .frame(maxWidth: .infinity)
            HStack {
                L01Text(CheinCopy(zh: "上海", en: "Shanghai"))
                Spacer()
                L01Text(CheinCopy(zh: "本周 +2.1%", en: "+2.1% wk"))
            }
            .font(.chein(.caption, weight: .semibold))
            .foregroundStyle(CheinColor.textSecondary)
        }
    }

    private var streakWidget: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            HStack {
                Label(CheinCopy(zh: "连续探索", en: "Streak").text(lang), systemImage: "flame.fill")
                    .font(.chein(.caption, weight: .semibold))
                Spacer()
                Image(systemName: "hexagon.fill")
            }
            .foregroundStyle(CheinColor.textPrimary)
            HStack(alignment: .firstTextBaseline, spacing: CheinSpace.cardGap) {
                Text("5").font(.chein(.largeTitle, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                L01Text(CheinCopy(zh: "天", en: "days")).font(.chein(.body)).foregroundStyle(CheinColor.textSecondary)
            }
            L01Text(CheinCopy(zh: "最长 12 天", en: "Best: 12 days"))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textTertiary)
            HStack(spacing: CheinRadius.xs) {
                ForEach(0..<7, id: \.self) { i in
                    VStack(spacing: CheinRadius.xs / 2) {
                        Circle()
                            .fill(i < 5 ? CheinColor.warning : CheinColor.secondaryFill)
                            .frame(width: CheinRadius.s, height: CheinRadius.s)
                            .overlay {
                                if i == 4 { Circle().stroke(CheinColor.textPrimary, lineWidth: 1) }
                            }
                        Text((lang == .en ? ["M", "T", "W", "T", "F", "S", "S"] : ["一", "二", "三", "四", "五", "六", "日"])[i])
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.textTertiary)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
    }

    private var eventSlot: some View {
        let key = "event"
        let name = CheinCopy(zh: "下一场活动", en: "Next event")
        let family = CheinCopy(zh: "中", en: "Medium")
        return slotShell(key, name, family, ann: eventAnn) {
            L01PressHold(tap: {
                guard !session.jiggling else { return }
                session.open(CheinLink.to("dc-event"))
            }, hold: {
                widgetMenu(key, name, family)
            }) {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                Label(CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club").text(lang), systemImage: "person.2.fill")
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinColor.textSecondary)
                L01Text(CheinCopy(zh: "周五夜行", en: "Friday Night Walk"))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                L01Text(CheinCopy(zh: "今晚 19:30 · 老码头集合", en: "Tonight 19:30 · Meet at Old Dock"))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    VStack(alignment: .leading, spacing: 0) {
                        L01Text(CheinCopy(zh: "距开始", en: "Starts in"))
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.textTertiary)
                        Text(countdown(context.date))
                            .font(.chein(.title2, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                    }
                }
                HStack {
                    Text("\(session.interested ? 24 : 23)")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textSecondary)
                    Spacer()
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            }
        } accessory: {
            Button {
                let turningOn = !session.interested
                session.interested.toggle()
                if turningOn { interestTick += 1 }
            } label: {
                Label(
                    (session.interested ? CheinCopy(zh: "已感兴趣", en: "Interested ✓") : CheinCopy(zh: "感兴趣", en: "Interested")).text(lang),
                    systemImage: session.interested ? "checkmark" : "star"
                )
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(session.interested ? CheinColor.primaryText : CheinColor.textPrimary)
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinHit.minimum)
                .background(session.interested ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
            }
            .buttonStyle(L01RootMinePressStyle())
            .accessibilityAddTraits(session.interested ? .isSelected : [])
            .cheinHaptic(.success, trigger: interestTick)
        }
    }

    private var passportWidget: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 0) {
                    L01Text(CheinCopy(zh: "漫游护照", en: "Roam Passport"))
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                    L01Text(CheinCopy(zh: "上海 · 已集 18 枚", en: "Shanghai · 18 stamps"))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textSecondary)
                }
                Spacer()
                L01Text(CheinCopy(zh: "PASSPORT", en: "PASSPORT"))
                    .font(.chein(.caption, weight: .bold))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                HStack {
                    Text("SHANGHAI")
                    Spacer()
                    L01Text(CheinCopy(zh: "最新 6 枚", en: "Latest 6"))
                }
                .font(.chein(.caption, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: CheinSpace.cardGap) {
                    ForEach(Array(L01Fixtures.stamps.enumerated()), id: \.offset) { index, stamp in
                        VStack(spacing: CheinRadius.xs) {
                            ZStack(alignment: .topTrailing) {
                                Text(stamp.glyph)
                                    .font(.chein(.title3, weight: .bold))
                                    .foregroundStyle(index.isMultiple(of: 2) ? CheinColor.primaryFill : CheinColor.sealInk)
                                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                    .background(index.isMultiple(of: 2) ? CheinColor.sealInk : CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.s))
                                    .rotationEffect(.degrees(index.isMultiple(of: 2) ? -6 : 5))
                                if index == 0 {
                                    Text("NEW")
                                        .font(.chein(.caption, weight: .bold))
                                        .foregroundStyle(CheinColor.primaryText)
                                        .padding(.horizontal, CheinRadius.xs)
                                        .background(CheinColor.warning, in: Capsule())
                                }
                            }
                            L01Text(stamp.name).font(.chein(.caption)).foregroundStyle(CheinColor.textPrimary)
                            Text(stamp.date).font(.chein(.caption)).foregroundStyle(CheinColor.textTertiary)
                        }
                    }
                }
            }
            .padding(CheinSpace.side)
            .background(CheinColor.primaryFill.opacity(session.widgetLook == "dark" ? 0.12 : 1), in: CheinRadius.continuous(CheinRadius.m))
            HStack {
                L01Text(CheinCopy(zh: "城市点亮", en: "City lit"))
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(CheinColor.secondaryFill)
                        Capsule().fill(CheinColor.textPrimary).frame(width: geo.size.width * 0.174)
                    }
                }
                .frame(height: CheinRadius.xs)
                Text("17.4%").font(.chein(.caption, weight: .bold))
            }
            .font(.chein(.caption))
            .foregroundStyle(CheinColor.textSecondary)
        }
    }

    private var appRow: some View {
        HStack(spacing: CheinSpace.side) {
            appIcon("hexagon.fill", CheinCopy(zh: "城瘾", en: "Chein"), CheinCopy(zh: "打开城瘾", en: "Opening Chein"))
            appIcon("map.fill", CheinCopy(zh: "地图", en: "Maps"), CheinCopy(zh: "打开地图", en: "Opening Maps"))
            appIcon("camera.fill", CheinCopy(zh: "相机", en: "Camera"), CheinCopy(zh: "打开相机", en: "Opening Camera"))
            appIcon("cloud.sun.fill", CheinCopy(zh: "天气", en: "Weather"), CheinCopy(zh: "打开天气", en: "Opening Weather"))
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func appIcon(_ symbol: String, _ title: CheinCopy, _ toast: CheinCopy) -> some View {
        Button { session.toast(toast) } label: {
            VStack(spacing: CheinRadius.xs) {
                Image(systemName: symbol)
                    .font(.chein(.title2))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                    .background(CheinColor.accent.opacity(0.35), in: CheinRadius.continuous(CheinRadius.m))
                L01Text(title).font(.chein(.caption)).foregroundStyle(CheinColor.textPrimary)
            }
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
        }
        .buttonStyle(L01RootMinePressStyle())
    }

    private var lock: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            sectionHead(
                CheinCopy(zh: "锁定屏幕", en: "Lock Screen"),
                CheinCopy(zh: "圆形 72 · 矩形 160×72 · 内联 · 系统单色渲染，不随天色", en: "Circular 72 · Rectangular 160×72 · Inline · system monochrome, not sky-tinted")
            )
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                HStack {
                    L01Text(CheinCopy(zh: "中国移动", en: "China Mobile"))
                    Spacer()
                    Image(systemName: "cellularbars")
                    Image(systemName: "wifi")
                    Image(systemName: "battery.75")
                }
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textSecondary)
                .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 0) {
                    L01Text(CheinCopy(zh: "12月11日 星期五", en: "Friday, December 11"))
                        .font(.chein(.footnote, weight: .semibold))
                    HStack(spacing: CheinSpace.cardGap) {
                        Image(systemName: "flame.fill")
                        L01Text(CheinCopy(zh: "连续探索 5 天", en: "5-day streak"))
                    }
                    .font(.chein(.footnote))
                    if session.widgetNotes { noteBlock(inlineAnn) }
                }
                .foregroundStyle(CheinColor.textPrimary)
                Text("9:41")
                    .font(.chein(.largeTitle, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(maxWidth: .infinity)
                    .accessibilityLabel(Text("9:41"))
                HStack(alignment: .top, spacing: CheinSpace.cardGap) {
                    lockCircle("17.4", CheinCopy(zh: "徐汇", en: "Xuhui"), 0.174, ann: circAnn)
                    lockCircle("5", CheinCopy(zh: "连续探索", en: "Streak"), 5.0 / 7.0, flame: true, ann: circStreakAnn)
                    lockRect
                }
                HStack(spacing: CheinSpace.side) {
                    Image(systemName: "hexagon.fill")
                    VStack(alignment: .leading, spacing: 0) {
                        Text("城瘾").font(.chein(.footnote, weight: .bold))
                        L01Text(CheinCopy(zh: "外白渡桥附近有 2 个未点亮街区", en: "2 unlit blocks near Waibaidu Bridge"))
                            .font(.chein(.caption))
                    }
                    Spacer()
                    L01Text(CheinCopy(zh: "现在", en: "now")).font(.chein(.caption)).foregroundStyle(CheinColor.textTertiary)
                }
                .foregroundStyle(CheinColor.textPrimary)
                .accessibilityHidden(true)
            }
            .padding(CheinSpace.side)
            .background(CheinColor.ground, in: CheinRadius.continuous(CheinRadius.card))
            .padding(.horizontal, CheinSpace.side)
            L01Segments(
                titles: [
                    CheinCopy(zh: "下一站", en: "Next stop"),
                    CheinCopy(zh: "下一场活动", en: "Next event")
                ],
                index: $session.lockRect
            )
        }
    }

    private func lockCircle(_ value: String, _ caption: CheinCopy, _ progress: CGFloat, flame: Bool = false, ann: [CheinCopy]) -> some View {
        VStack(spacing: CheinSpace.cardGap) {
            ZStack {
                Circle().stroke(CheinColor.textTertiary, lineWidth: CheinRadius.xs / 2)
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(CheinColor.textPrimary, style: StrokeStyle(lineWidth: CheinRadius.xs / 2, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                VStack(spacing: 0) {
                    if flame { Image(systemName: "flame.fill").font(.chein(.caption)) }
                    Text(value).font(.chein(.footnote, weight: .bold))
                    if !flame { L01Text(caption).font(.chein(.caption)) }
                }
                .foregroundStyle(CheinColor.textPrimary)
            }
            .frame(width: CheinSpace.rowHeight + CheinRadius.s, height: CheinSpace.rowHeight + CheinRadius.s)
            if session.widgetNotes { noteBlock(ann) }
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private var lockRect: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            if session.lockRect == 0 {
                Label(CheinCopy(zh: "下一站", en: "Next stop").text(lang), systemImage: "mappin")
                    .font(.chein(.caption))
                L01Text(CheinCopy(zh: "老码头 · 420 m", en: "Old Dock · 420 m"))
                    .font(.chein(.footnote, weight: .bold))
                HStack {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(CheinColor.secondaryFill)
                            Capsule().fill(CheinColor.textPrimary).frame(width: geo.size.width * 0.5)
                        }
                    }
                    .frame(height: CheinRadius.xs)
                    Text("3/6").font(.chein(.caption, weight: .bold))
                }
            } else {
                Label(CheinCopy(zh: "周五夜行 · 19:30", en: "Friday Night Walk · 19:30").text(lang), systemImage: "star")
                    .font(.chein(.caption))
                L01Text(CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club"))
                    .font(.chein(.footnote, weight: .bold))
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    L01Text(CheinCopy(zh: "还有 \(countdown(context.date))", en: "Starts in \(countdown(context.date))"))
                        .font(.chein(.caption))
                }
            }
            if session.widgetNotes { noteBlock(rectAnn) }
        }
        .foregroundStyle(CheinColor.textPrimary)
        .padding(CheinSpace.cardGap)
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
    }

    private var standby: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            sectionHead(
                CheinCopy(zh: "待机 StandBy", en: "StandBy"),
                CheinCopy(zh: "横屏充电时显示 · 夜间整屏变红 · 轻点横过来看", en: "Shows while charging in landscape · turns red at night · tap to rotate")
            )
            Button {
                standbyOpen = true
                withAnimation(CheinMotion.push) { standbyLanded = true }
            } label: {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    L01StandbyPair(night: session.standbyNight)
                    L01Text(CheinCopy(zh: "待机 · 护照", en: "StandBy · Passport"))
                    L01Text(CheinCopy(zh: "横屏查看待机", en: "View StandBy in landscape"))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                    if session.widgetNotes { noteBlock(standbyAnn) }
                }
                .padding(CheinSpace.side)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(session.standbyNight ? CheinColor.sealInk.opacity(0.35) : CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            }
            .buttonStyle(L01RootMinePressStyle())
            .padding(.horizontal, CheinSpace.side)
            .accessibilityLabel(Text(CheinCopy(zh: "横屏查看待机", en: "View StandBy in landscape").text(lang)))
            HStack {
                L01Text(CheinCopy(zh: "夜间模式", en: "Night Mode"))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                Spacer()
                Button {
                    session.standbyNight.toggle()
                    session.toast(session.standbyNight ? CheinCopy(zh: "已开启", en: "On") : CheinCopy(zh: "已关闭", en: "Off"))
                } label: {
                    Text((session.standbyNight ? CheinCopy(zh: "开", en: "On") : CheinCopy(zh: "关", en: "Off")).text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(session.standbyNight ? CheinColor.primaryText : CheinColor.textPrimary)
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                        .background(session.standbyNight ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
                }
                .buttonStyle(L01RootMinePressStyle())
                .accessibilityLabel(Text(CheinCopy(zh: "夜间模式", en: "Night Mode").text(lang)))
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private var control: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            sectionHead(
                CheinCopy(zh: "控制中心", en: "Control Center"),
                CheinCopy(zh: "ControlWidget 开关 · 2×1 与 1×1 · 不打开 App", en: "ControlWidget toggle · 2×1 and 1×1 · doesn't open the app")
            )
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                HStack(spacing: CheinSpace.cardGap) {
                    deco("airplane")
                    deco("cellularbars", on: true)
                    deco("wifi", on: true)
                    deco("dot.radiowaves.left.and.right", on: true)
                }
                .accessibilityHidden(true)
                HStack {
                    Image(systemName: "music.note")
                    L01Text(CheinCopy(zh: "未在播放", en: "Not Playing"))
                }
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                .padding(.horizontal, CheinSpace.side)
                .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.m))
                .accessibilityHidden(true)
                HStack(spacing: CheinSpace.cardGap) {
                    Image(systemName: "moon")
                    L01Text(CheinCopy(zh: "专注模式", en: "Focus"))
                }
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                .padding(.horizontal, CheinSpace.side)
                .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.m))
                .accessibilityHidden(true)
                HStack(spacing: CheinSpace.cardGap) {
                    roamControl(wide: true)
                    roamControl(wide: false)
                }
                if session.widgetNotes { noteBlock(controlAnn) }
            }
            .padding(CheinSpace.side)
            .background(CheinColor.ground, in: CheinRadius.continuous(CheinRadius.card))
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private func deco(_ symbol: String, on: Bool = false) -> some View {
        Image(systemName: symbol)
            .font(.chein(.body))
            .foregroundStyle(on ? CheinColor.primaryText : CheinColor.textPrimary)
            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
            .background(on ? CheinColor.success : CheinColor.secondaryFill, in: Circle())
    }

    private func roamControl(wide: Bool) -> some View {
        Button {
            session.widgetRoaming.toggle()
            roamStart = session.widgetRoaming ? Date() : nil
        } label: {
            HStack(spacing: CheinSpace.cardGap) {
                Image(systemName: "location.north.line.fill")
                if wide {
                    VStack(alignment: .leading, spacing: 0) {
                        L01Text(session.widgetRoaming ? CheinCopy(zh: "正在漫游", en: "Roaming") : CheinCopy(zh: "开始漫游", en: "Start roaming"))
                            .font(.chein(.footnote, weight: .bold))
                        TimelineView(.periodic(from: .now, by: 1)) { context in
                            Text(roamSubtitle(context.date))
                                .font(.chein(.caption))
                                .foregroundStyle(CheinColor.textSecondary)
                        }
                    }
                    Spacer(minLength: 0)
                }
            }
            .foregroundStyle(session.widgetRoaming ? CheinColor.primaryText : CheinColor.textPrimary)
            .padding(.horizontal, wide ? CheinSpace.side : 0)
            .frame(maxWidth: wide ? .infinity : CheinHit.minimum, minHeight: CheinHit.minimum)
            .background(session.widgetRoaming ? CheinColor.primaryFill : CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.m))
        }
        .buttonStyle(L01RootMinePressStyle())
        .accessibilityLabel(Text(CheinCopy(zh: wide ? "开始漫游" : "开始漫游 · 小", en: wide ? "Start roaming" : "Start Roaming · small").text(lang)))
        .accessibilityAddTraits(session.widgetRoaming ? .isSelected : [])
    }

    private func roamSubtitle(_ now: Date) -> String {
        guard session.widgetRoaming, let roamStart else {
            return CheinCopy(zh: "迷雾 · 徐汇", en: "Mist · Xuhui").text(lang)
        }
        let seconds = max(0, Int(now.timeIntervalSince(roamStart)))
        let clock = String(format: "%02d:%02d", seconds / 60, seconds % 60)
        return CheinCopy(zh: "漫游中 \(clock)", en: "Roaming \(clock)").text(lang)
    }

    private func countdown(_ now: Date) -> String {
        let seconds = max(0, Int(eventAt.timeIntervalSince(now)))
        return String(format: "%02d:%02d:%02d", seconds / 3600, (seconds / 60) % 60, seconds % 60)
    }

    private func sectionHead(_ title: CheinCopy, _ detail: CheinCopy, done: Bool = false) -> some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 0) {
                L01Text(title).font(.chein(.title3, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                L01Text(detail).font(.chein(.caption)).foregroundStyle(CheinColor.textTertiary)
            }
            Spacer()
            if done, session.jiggling {
                Button { session.jiggling = false } label: {
                    Text(CheinCopy(zh: "完成", en: "Done").text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.primaryText)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.primaryFill, in: Capsule())
                }
                .buttonStyle(L01RootMinePressStyle())
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.sectionTop)
    }

    @ViewBuilder
    private var standbyZoom: some View {
        if standbyOpen {
            ZStack {
                CheinColor.ground.opacity(standbyLanded ? 0.72 : 0).ignoresSafeArea()
                VStack(spacing: CheinSpace.side) {
                    L01StandbyPair(night: session.standbyNight)
                        .scaleEffect(standbyLanded ? 1 : 0.42)
                        .rotationEffect(.degrees(standbyLanded ? 90 : 0))
                        .animation(CheinMotion.push, value: standbyLanded)
                    L01Text(CheinCopy(zh: "待机 · 横屏", en: "StandBy · landscape"))
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                    L01Text(CheinCopy(zh: "轻点任意处返回", en: "Tap anywhere to go back"))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                }
                .padding(CheinSpace.side)
            }
            .contentShape(Rectangle())
            .onTapGesture {
                withAnimation(CheinMotion.push) { standbyLanded = false }
                standbyOpen = false
            }
            .accessibilityAddTraits(.isModal)
        }
    }

    private func openWidget(_ page: String) {
        switch page {
        case "roam-passport": session.open(CheinLink.to("roam-passport"))
        case "growth": session.open(CheinLink.to("growth"))
        case "dc-event": session.open(CheinLink.to("dc-event"))
        case "p3-stamp-album": session.open(CheinLink.to("p3-stamp-album"))
        default: session.open(CheinLink.to(page))
        }
    }

    private func slot<Content: View>(_ key: String, _ name: CheinCopy, _ family: CheinCopy, page: String, ann: [CheinCopy], @ViewBuilder content: @escaping () -> Content) -> some View {
        slotShell(key, name, family, ann: ann) {
            L01PressHold(tap: {
                guard !session.jiggling else { return }
                openWidget(page)
            }, hold: {
                widgetMenu(key, name, family)
            }) {
                content()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
        } accessory: {
            EmptyView()
        }
    }

    private func slotShell<Content: View, Accessory: View>(_ key: String, _ name: CheinCopy, _ family: CheinCopy, ann: [CheinCopy], @ViewBuilder content: () -> Content, @ViewBuilder accessory: () -> Accessory) -> some View {
        let removed = session.removedWidgets.contains(key)
        return VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            ZStack(alignment: .topTrailing) {
                if removed {
                    Button {
                        var next = session.removedWidgets
                        next.remove(key)
                        session.removedWidgets = next
                    } label: {
                        VStack(spacing: CheinSpace.cardGap) {
                            Image(systemName: "plus")
                                .font(.chein(.title3))
                            L01Text(CheinCopy(zh: "添加「\(name.zh)」", en: "Add “\(name.en)”"))
                                .font(.chein(.footnote, weight: .semibold))
                                .multilineTextAlignment(.center)
                        }
                        .foregroundStyle(CheinColor.textSecondary)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 2)
                        .background(CheinColor.surface.opacity(0.4), in: CheinRadius.continuous(CheinRadius.card))
                    }
                    .buttonStyle(L01RootMinePressStyle())
                } else {
                    VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                        content()
                        accessory()
                    }
                    .padding(CheinSpace.side)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 2, alignment: .leading)
                    .background(widgetFill, in: CheinRadius.continuous(CheinRadius.card))
                    if session.jiggling {
                        Button { confirmRemove(key, name) } label: {
                            Image(systemName: "minus")
                                .font(.chein(.footnote, weight: .bold))
                                .foregroundStyle(CheinColor.primaryText)
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                .background(CheinColor.destructive, in: Circle())
                        }
                        .buttonStyle(L01RootMinePressStyle())
                        .accessibilityLabel(Text(CheinCopy(zh: "移除小组件", en: "Remove Widget").text(lang)))
                    }
                }
            }
            L01Text(CheinCopy(zh: "城瘾", en: "Chein"))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textSecondary)
                .frame(maxWidth: .infinity)
            if session.widgetNotes { noteBlock(ann) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func noteBlock(_ lines: [CheinCopy]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(lines[0].text(lang)).font(.chein(.caption, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
            labeledNote(CheinCopy(zh: "数据", en: "Data"), lines[1])
            labeledNote(CheinCopy(zh: "刷新", en: "Refresh"), lines[2])
            labeledNote(CheinCopy(zh: "意图", en: "Intent"), lines[3])
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func labeledNote(_ label: CheinCopy, _ value: CheinCopy) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: CheinSpace.cardGap) {
            L01Text(label).font(.chein(.caption, weight: .semibold)).foregroundStyle(CheinColor.textTertiary)
            L01Text(value).font(.chein(.caption)).foregroundStyle(CheinColor.textSecondary)
        }
    }

    private var widgetFill: Color {
        switch session.widgetLook {
        case "clear": CheinColor.surface.opacity(0.35)
        case "tinted": CheinColor.warning.opacity(0.28)
        case "dark": CheinColor.ground
        default: CheinColor.surface
        }
    }

    private func widgetMenu(_ key: String, _ name: CheinCopy, _ family: CheinCopy) {
        session.widgetEditKey = key
        deck.menu = L01Menu(
            title: CheinCopy(zh: "\(name.zh) · \(family.zh)号小组件", en: "\(name.en) · \(family.en) widget"),
            items: [
                L01MenuItem(title: CheinCopy(zh: "编辑小组件", en: "Edit Widget")) { deck.present(WidgetEditSheet(), pop: true) },
                L01MenuItem(title: CheinCopy(zh: "编辑主屏幕", en: "Edit Home Screen")) { session.jiggling = true },
                L01MenuItem(title: CheinCopy(zh: "移除小组件", en: "Remove Widget"), destructive: true) {
                    confirmRemove(key, name)
                }
            ]
        )
    }

    private func confirmRemove(_ key: String, _ name: CheinCopy) {
        deck.ask = L01Ask(
            title: CheinCopy(zh: "移除「\(name.zh)」小组件？", en: "Remove “\(name.en)”?"),
            message: CheinCopy(zh: "移除后主屏幕不再显示，你的印章和进度不受影响。", en: "It will disappear from your Home Screen. Your stamps and progress stay safe."),
            confirm: CheinCopy(zh: "移除", en: "Remove"),
            destructive: true
        ) {
            session.removedWidgets.insert(key)
            session.removedWidgets = session.removedWidgets
            session.jiggling = false
            session.offerUndo(CheinCopy(zh: "已移除 · 轻点空位可重新添加", en: "Removed · tap the empty slot to add it back")) { [weak session] in
                guard let session else { return }
                var next = session.removedWidgets
                next.remove(key)
                session.removedWidgets = next
            }
        }
    }

    private var cityAnn: [CheinCopy] {
        [
            CheinCopy(zh: "systemSmall", en: "systemSmall"),
            CheinCopy(zh: "roam-passport", en: "roam-passport"),
            CheinCopy(zh: "30 分钟 · 点亮街区后即时", en: "30 min · instantly after a block lights"),
            CheinCopy(zh: "AppIntentConfiguration · 区域", en: "AppIntentConfiguration · area")
        ]
    }
    private var streakAnn: [CheinCopy] {
        [
            CheinCopy(zh: "systemSmall", en: "systemSmall"),
            CheinCopy(zh: "growth", en: "growth"),
            CheinCopy(zh: "每天 0:00 · 打卡后即时", en: "Daily 0:00 · instantly after check-in"),
            CheinCopy(zh: "StaticConfiguration", en: "StaticConfiguration")
        ]
    }
    private var eventAnn: [CheinCopy] {
        [
            CheinCopy(zh: "systemMedium", en: "systemMedium"),
            CheinCopy(zh: "activity-list", en: "activity-list"),
            CheinCopy(zh: "开始前每 15 分钟 · 倒计时自走", en: "Every 15 min before start · countdown runs itself"),
            CheinCopy(zh: "Button(intent:) 感兴趣 · 触感", en: "Button(intent:) Interested · haptic")
        ]
    }
    private var passportAnn: [CheinCopy] {
        [
            CheinCopy(zh: "systemLarge", en: "systemLarge"),
            CheinCopy(zh: "p3-stamp-album", en: "p3-stamp-album"),
            CheinCopy(zh: "盖印后即时 (reloadTimelines)", en: "Instantly after a stamp (reloadTimelines)"),
            CheinCopy(zh: "AppIntentConfiguration · 城市", en: "AppIntentConfiguration · city")
        ]
    }
    private var circAnn: [CheinCopy] {
        [
            CheinCopy(zh: "accessoryCircular", en: "accessoryCircular"),
            CheinCopy(zh: "roam-passport", en: "roam-passport"),
            CheinCopy(zh: "30 分钟", en: "30 min"),
            CheinCopy(zh: "系统单色渲染", en: "System monochrome")
        ]
    }
    private var circStreakAnn: [CheinCopy] {
        [
            CheinCopy(zh: "accessoryCircular", en: "accessoryCircular"),
            CheinCopy(zh: "growth", en: "growth"),
            CheinCopy(zh: "每天 0:00", en: "Daily 0:00"),
            CheinCopy(zh: "系统单色渲染", en: "System monochrome")
        ]
    }
    private var rectAnn: [CheinCopy] {
        [
            CheinCopy(zh: "accessoryRectangular", en: "accessoryRectangular"),
            CheinCopy(zh: "roam-session · activity-list", en: "roam-session · activity-list"),
            CheinCopy(zh: "漫游中实时 · 否则 15 分钟", en: "Live while roaming · otherwise 15 min"),
            CheinCopy(zh: "AppIntentConfiguration · 内容", en: "AppIntentConfiguration · content")
        ]
    }
    private var inlineAnn: [CheinCopy] {
        [
            CheinCopy(zh: "accessoryInline", en: "accessoryInline"),
            CheinCopy(zh: "growth", en: "growth"),
            CheinCopy(zh: "每天 0:00", en: "Daily 0:00"),
            CheinCopy(zh: "系统单色渲染", en: "System monochrome")
        ]
    }
    private var standbyAnn: [CheinCopy] {
        [
            CheinCopy(zh: "StandBy · systemSmall ×2", en: "StandBy · systemSmall ×2"),
            CheinCopy(zh: "p3-stamp-album · roam-passport", en: "p3-stamp-album · roam-passport"),
            CheinCopy(zh: "同主屏幕时间线", en: "Same timeline as Home Screen"),
            CheinCopy(zh: "夜间模式由系统着红色", en: "System tints red in Night Mode")
        ]
    }
    private var controlAnn: [CheinCopy] {
        [
            CheinCopy(zh: "ControlWidgetToggle", en: "ControlWidgetToggle"),
            CheinCopy(zh: "roam-session", en: "roam-session"),
            CheinCopy(zh: "随漫游会话状态", en: "Follows the roam session"),
            CheinCopy(zh: "StartRoamIntent → 实时活动", en: "StartRoamIntent → Live Activity")
        ]
    }
}

struct WidgetEditSheet: View {
    @EnvironmentObject private var session: L01Session
    @Environment(\.l01Dismiss) private var l01Dismiss
    @State private var picks: [Int] = [0, 0]

    private var spec: (title: CheinCopy, family: CheinCopy, rows: [(CheinCopy, [CheinCopy])]) {
        switch session.widgetEditKey {
        case "streak":
            return (
                CheinCopy(zh: "连续探索", en: "Streak"),
                CheinCopy(zh: "城瘾 · 小", en: "Chein · Small"),
                [(CheinCopy(zh: "一周开始于", en: "Week starts on"), [CheinCopy(zh: "周一", en: "Monday"), CheinCopy(zh: "周日", en: "Sunday")])]
            )
        case "event":
            return (
                CheinCopy(zh: "下一场活动", en: "Next event"),
                CheinCopy(zh: "城瘾 · 中", en: "Chein · Medium"),
                [
                    (CheinCopy(zh: "俱乐部", en: "Club"), [CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club"), CheinCopy(zh: "全部俱乐部", en: "All clubs")]),
                    (CheinCopy(zh: "倒计时", en: "Countdown"), [CheinCopy(zh: "显示", en: "Show"), CheinCopy(zh: "隐藏", en: "Hide")])
                ]
            )
        case "passport":
            return (
                CheinCopy(zh: "漫游护照", en: "Roam Passport"),
                CheinCopy(zh: "城瘾 · 大", en: "Chein · Large"),
                [
                    (CheinCopy(zh: "城市", en: "City"), [CheinCopy(zh: "上海", en: "Shanghai"), CheinCopy(zh: "全部城市", en: "All cities")]),
                    (CheinCopy(zh: "印章", en: "Stamps"), [CheinCopy(zh: "最新 6 枚", en: "Latest 6"), CheinCopy(zh: "稀有优先", en: "Rarest first")])
                ]
            )
        default:
            return (
                CheinCopy(zh: "城市进度", en: "City progress"),
                CheinCopy(zh: "城瘾 · 小", en: "Chein · Small"),
                [
                    (CheinCopy(zh: "区域", en: "Area"), [CheinCopy(zh: "跟随定位", en: "Current location"), CheinCopy(zh: "徐汇", en: "Xuhui"), CheinCopy(zh: "黄浦", en: "Huangpu"), CheinCopy(zh: "静安", en: "Jing'an")]),
                    (CheinCopy(zh: "显示", en: "Show"), [CheinCopy(zh: "百分比", en: "Percentage"), CheinCopy(zh: "已点亮街区", en: "Blocks lit")])
                ]
            )
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            HStack(spacing: CheinSpace.side) {
                Image(systemName: "hexagon.fill")
                    .font(.chein(.title3))
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .background(CheinColor.accent.opacity(0.35), in: CheinRadius.continuous(CheinRadius.s))
                VStack(alignment: .leading, spacing: 0) {
                    L01Text(spec.title).font(.chein(.title3, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                    L01Text(spec.family).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                }
            }
            ForEach(spec.rows.indices, id: \.self) { row in
                L01Text(spec.rows[row].0)
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textSecondary)
                chipRow(spec.rows[row].1, index: row)
            }
            L01Button(title: CheinCopy(zh: "完成", en: "Done"), haptic: .light) {
                l01Dismiss()
                session.sheet = nil
            }
        }
        .onAppear {
            if session.widgetEditKey == "city" || session.widgetEditKey.isEmpty { picks = [1, 0] }
        }
    }

    private func chipRow(_ titles: [CheinCopy], index: Int) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: CheinSpace.cardGap) {
                ForEach(titles.indices, id: \.self) { i in
                    CheinChip(titles[i].text(lang), isOn: pick(index) == i) {
                        setPick(index, i)
                    }
                }
            }
        }
        .cheinHaptic(.selection, trigger: pick(index))
    }

    @Environment(\.cheinLang) private var lang

    private func pick(_ index: Int) -> Int { index < picks.count ? picks[index] : 0 }

    private func setPick(_ index: Int, _ value: Int) {
        if picks.count <= index { picks.append(contentsOf: Array(repeating: 0, count: index - picks.count + 1)) }
        picks[index] = value
    }
}

struct StandbySheet: View {
    @EnvironmentObject private var session: L01Session
    @Environment(\.l01Dismiss) private var l01Dismiss

    var body: some View {
        VStack(spacing: CheinSpace.side) {
            L01Text(CheinCopy(zh: "待机 · 横屏", en: "StandBy · landscape"))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
            L01StandbyPair(night: session.standbyNight)
            L01Text(CheinCopy(zh: "轻点任意处返回", en: "Tap anywhere to go back"))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(session.standbyNight ? CheinColor.sealInk.opacity(0.45) : CheinColor.ground)
        .contentShape(Rectangle())
        .onTapGesture {
            l01Dismiss()
            session.sheet = nil
        }
    }
}

struct L01StandbyPair: View {
    var night: Bool
    @Environment(\.cheinLang) private var lang

    var body: some View {
        HStack(alignment: .top, spacing: CheinSpace.side) {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                L01Text(CheinCopy(zh: "漫游护照", en: "Roam Passport"))
                    .font(.chein(.footnote, weight: .bold))
                L01Text(CheinCopy(zh: "上海 · 18 枚", en: "Shanghai · 18"))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: CheinSpace.cardGap) {
                    ForEach(L01Fixtures.stamps, id: \.glyph) { stamp in
                        VStack(spacing: 0) {
                            Text(stamp.glyph)
                                .font(.chein(.body, weight: .bold))
                                .foregroundStyle(CheinColor.primaryFill)
                                .frame(width: CheinSpace.sectionTop, height: CheinSpace.sectionTop)
                                .background(CheinColor.sealInk, in: CheinRadius.continuous(CheinRadius.xs))
                            L01Text(stamp.name).font(.chein(.caption)).foregroundStyle(CheinColor.textSecondary)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            VStack(spacing: CheinSpace.cardGap) {
                ZStack {
                    Circle().stroke(CheinColor.textTertiary, lineWidth: CheinRadius.s)
                    Circle()
                        .trim(from: 0, to: 0.174)
                        .stroke(CheinColor.textPrimary, style: StrokeStyle(lineWidth: CheinRadius.s, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    VStack(spacing: 0) {
                        Text("17.4%").font(.chein(.title3, weight: .bold))
                        L01Text(CheinCopy(zh: "上海 · 徐汇", en: "Shanghai · Xuhui")).font(.chein(.caption))
                        L01Text(CheinCopy(zh: "本周 +2.1%", en: "+2.1% this week")).font(.chein(.caption))
                    }
                    .foregroundStyle(CheinColor.textPrimary)
                }
                .frame(width: CheinSpace.rowHeight * 2, height: CheinSpace.rowHeight * 2)
            }
            .frame(maxWidth: .infinity)
        }
        .foregroundStyle(night ? CheinColor.primaryFill : CheinColor.textPrimary)
        .padding(CheinSpace.side)
        .background(night ? CheinColor.sealInk.opacity(0.55) : CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
    }
}
