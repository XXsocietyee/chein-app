import CheinDesign
import SwiftUI

struct WidgetsGalleryPage: View {
    let state: String
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang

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
                    .buttonStyle(.plain)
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
                L01Text(CheinCopy(zh: "外观", en: "Appearance"))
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
            HStack {
                L01Text(CheinCopy(zh: "主屏幕", en: "Home Screen"))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                Spacer()
                if session.jiggling {
                    Button { session.jiggling = false } label: {
                        Text(CheinCopy(zh: "完成", en: "Done").text(lang))
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(CheinColor.primaryText)
                            .padding(.horizontal, CheinSpace.side)
                            .frame(minHeight: CheinHit.minimum)
                            .background(CheinColor.primaryFill, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: CheinSpace.cardGap) {
                slot("city", CheinCopy(zh: "城市进度", en: "City progress"), CheinCopy(zh: "小", en: "Small"), page: "roam-passport") {
                    Text("17.4%")
                        .font(.chein(.title2, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                    L01Text(CheinCopy(zh: "上海 · 徐汇", en: "Shanghai · Xuhui"))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textSecondary)
                    L01Text(CheinCopy(zh: "本周 +2.1%", en: "This week +2.1%"))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textTertiary)
                }
                slot("streak", CheinCopy(zh: "连续探索", en: "Streak"), CheinCopy(zh: "小", en: "Small"), page: "growth") {
                    Text("5")
                        .font(.chein(.title2, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                    L01Text(CheinCopy(zh: "连续探索", en: "Day streak"))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textSecondary)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            slot("event", CheinCopy(zh: "下一场活动", en: "Next event"), CheinCopy(zh: "中", en: "Medium"), page: "dc-event") {
                L01Text(CheinCopy(zh: "周五夜行", en: "Friday night walk"))
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                Text("19:30")
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                HStack {
                    Text(session.interested ? "24" : "23")
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                    Spacer()
                    Button {
                        session.interested.toggle()
                    } label: {
                        Text((session.interested ? CheinCopy(zh: "已感兴趣", en: "Interested") : CheinCopy(zh: "感兴趣", en: "Interested")).text(lang))
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(session.interested ? CheinColor.primaryText : CheinColor.textPrimary)
                            .padding(.horizontal, CheinSpace.side)
                            .frame(minHeight: CheinHit.minimum)
                            .background(session.interested ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            slot("passport", CheinCopy(zh: "漫游护照", en: "Roam passport"), CheinCopy(zh: "大", en: "Large"), page: "p3-stamp-album") {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: CheinSpace.cardGap) {
                    ForEach(L01Fixtures.stamps, id: \.glyph) { stamp in
                        VStack(spacing: 0) {
                            Text(stamp.glyph)
                                .font(.chein(.title3, weight: .bold))
                                .foregroundStyle(CheinColor.primaryFill)
                                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                                .background(CheinColor.sealInk, in: CheinRadius.continuous(CheinRadius.s))
                            L01Text(stamp.name).font(.chein(.caption)).foregroundStyle(CheinColor.textSecondary)
                        }
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private var lock: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L01SectionHead(title: CheinCopy(zh: "锁定屏幕", en: "Lock Screen"))
            HStack(spacing: CheinSpace.cardGap) {
                lockCircle(CheinCopy(zh: "城市进度", en: "City progress"), "17%")
                lockCircle(CheinCopy(zh: "连续探索", en: "Streak"), "5")
            }
            .padding(.horizontal, CheinSpace.side)
            L01Segments(
                titles: [
                    CheinCopy(zh: "下一站", en: "Next stop"),
                    CheinCopy(zh: "下一场活动", en: "Next event")
                ],
                index: $session.lockRect
            )
            L01Card {
                if session.lockRect == 0 {
                    L01Text(CheinCopy(zh: "下一站 · 外滩源", en: "Next stop · Bund Origin"))
                        .font(.chein(.body, weight: .bold))
                    L01Text(CheinCopy(zh: "420 米", en: "420 m"))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                } else {
                    L01Text(CheinCopy(zh: "周五夜行 · 19:30", en: "Friday night walk · 19:30"))
                        .font(.chein(.body, weight: .bold))
                }
            }
            L01Card {
                L01Text(CheinCopy(zh: "连续探索 5 天", en: "5-day streak"))
                    .font(.chein(.body, weight: .semibold))
            }
        }
    }

    private func lockCircle(_ title: CheinCopy, _ value: String) -> some View {
        VStack(spacing: CheinSpace.cardGap) {
            Text(value)
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                .background(CheinColor.surface, in: Circle())
            L01Text(title).font(.chein(.caption)).foregroundStyle(CheinColor.textSecondary)
        }
        .frame(maxWidth: .infinity)
    }

    private var standby: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L01SectionHead(title: CheinCopy(zh: "待机", en: "StandBy"))
            Button { session.sheet = .standby } label: {
                HStack(spacing: CheinSpace.side) {
                    stampPair
                    VStack(alignment: .leading, spacing: 0) {
                        L01Text(CheinCopy(zh: "待机 · 护照", en: "StandBy · passport"))
                            .font(.chein(.body, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                        L01Text(CheinCopy(zh: "轻点横过来看", en: "Tap to turn the phone sideways"))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                    }
                    Spacer(minLength: CheinSpace.side)
                }
                .padding(CheinSpace.side)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                .background(session.standbyNight ? CheinColor.sealInk.opacity(0.35) : CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            }
            .buttonStyle(.plain)
            .padding(.horizontal, CheinSpace.side)
            Button {
                session.standbyNight.toggle()
            } label: {
                Text((session.standbyNight ? CheinCopy(zh: "夜间模式：开", en: "Night mode: On") : CheinCopy(zh: "夜间模式：关", en: "Night mode: Off")).text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(session.standbyNight ? CheinColor.primaryText : CheinColor.textPrimary)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    .background(session.standbyNight ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
            }
            .buttonStyle(.plain)
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private var stampPair: some View {
        HStack(spacing: CheinSpace.cardGap) {
            ForEach(L01Fixtures.stamps.prefix(2), id: \.glyph) { stamp in
                Text(stamp.glyph)
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.primaryFill)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .background(CheinColor.sealInk, in: CheinRadius.continuous(CheinRadius.s))
            }
        }
    }

    private var control: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L01SectionHead(title: CheinCopy(zh: "控制中心", en: "Control Center"))
            Button {
                session.widgetRoaming.toggle()
            } label: {
                HStack {
                    Image(systemName: "location.north.line")
                    VStack(alignment: .leading, spacing: 0) {
                        L01Text(session.widgetRoaming ? CheinCopy(zh: "正在漫游", en: "Roaming") : CheinCopy(zh: "开始漫游", en: "Start roaming"))
                            .font(.chein(.body, weight: .bold))
                        L01Text(CheinCopy(zh: "城瘾", en: "Chein"))
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.textSecondary)
                    }
                    Spacer()
                }
                .foregroundStyle(session.widgetRoaming ? CheinColor.primaryText : CheinColor.textPrimary)
                .padding(CheinSpace.side)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                .background(session.widgetRoaming ? CheinColor.primaryFill : CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.card))
            }
            .buttonStyle(.plain)
            .padding(.horizontal, CheinSpace.side)
            .accessibilityAddTraits(session.widgetRoaming ? .isSelected : [])
        }
    }

    private func slot<Content: View>(_ key: String, _ name: CheinCopy, _ family: CheinCopy, page: String, @ViewBuilder content: () -> Content) -> some View {
        let removed = session.removedWidgets.contains(key)
        return ZStack(alignment: .topTrailing) {
            if removed {
                Button {
                    session.removedWidgets.remove(key)
                    session.toast(CheinCopy(zh: "已重新添加", en: "Added back"))
                } label: {
                    L01Text(CheinCopy(zh: "轻点空位重新添加", en: "Tap the empty slot to add it back"))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 2)
                        .background(CheinColor.surface.opacity(0.4), in: CheinRadius.continuous(CheinRadius.card))
                }
                .buttonStyle(.plain)
            } else {
                Button { session.open(page) } label: {
                    VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                        content()
                        if session.widgetNotes {
                            L01Text(CheinCopy(zh: "\(name.zh) · \(family.zh) · \(page)", en: "\(name.en) · \(family.en) · \(page)"))
                                .font(.chein(.caption))
                                .foregroundStyle(CheinColor.textTertiary)
                        }
                    }
                    .padding(CheinSpace.side)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 2, alignment: .leading)
                    .background(widgetFill, in: CheinRadius.continuous(CheinRadius.card))
                }
                .buttonStyle(.plain)
                .simultaneousGesture(LongPressGesture(minimumDuration: L01Time.statusHold).onEnded { _ in
                    widgetMenu(key, name, family)
                })
                if session.jiggling {
                    Button { confirmRemove(key, name) } label: {
                        Image(systemName: "minus")
                            .font(.chein(.footnote, weight: .bold))
                            .foregroundStyle(CheinColor.primaryText)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            .background(CheinColor.destructive, in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(CheinCopy(zh: "移除", en: "Remove").text(lang)))
                }
            }
        }
    }

    private var widgetFill: Color {
        switch session.widgetLook {
        case "clear": CheinColor.surface.opacity(0.35)
        case "tinted": CheinColor.accent.opacity(0.35)
        case "dark": CheinColor.ground
        default: CheinColor.surface
        }
    }

    private func widgetMenu(_ key: String, _ name: CheinCopy, _ family: CheinCopy) {
        session.widgetEditKey = key
        session.menu = L01Menu(
            title: CheinCopy(zh: "\(name.zh) · \(family.zh)号小组件", en: "\(name.en) · \(family.en) widget"),
            items: [
                L01MenuItem(title: CheinCopy(zh: "编辑小组件", en: "Edit widget")) { session.sheet = .widgetEdit },
                L01MenuItem(title: CheinCopy(zh: "编辑主屏幕", en: "Edit Home Screen")) { session.jiggling = true },
                L01MenuItem(title: CheinCopy(zh: "移除小组件", en: "Remove widget"), destructive: true) {
                    confirmRemove(key, name)
                }
            ]
        )
    }

    private func confirmRemove(_ key: String, _ name: CheinCopy) {
        session.ask = L01Ask(
            title: CheinCopy(zh: "移除「\(name.zh)」小组件？", en: "Remove “\(name.en)”?"),
            message: CheinCopy(zh: "移除后主屏幕不再显示，你的印章和进度不受影响。", en: "It leaves the Home Screen. Your stamps and progress stay."),
            confirm: CheinCopy(zh: "移除", en: "Remove"),
            destructive: true
        ) {
            session.removeWidget(key)
        }
    }
}

struct WidgetEditSheet: View {
    @EnvironmentObject private var session: L01Session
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
                CheinCopy(zh: "漫游护照", en: "Roam passport"),
                CheinCopy(zh: "城瘾 · 大", en: "Chein · Large"),
                [
                    (CheinCopy(zh: "城市", en: "City"), [CheinCopy(zh: "上海", en: "Shanghai"), CheinCopy(zh: "全部城市", en: "All cities")]),
                    (CheinCopy(zh: "印章", en: "Stamps"), [CheinCopy(zh: "最新 6 枚", en: "Latest 6"), CheinCopy(zh: "稀有优先", en: "Rare first")])
                ]
            )
        default:
            return (
                CheinCopy(zh: "城市进度", en: "City progress"),
                CheinCopy(zh: "城瘾 · 小", en: "Chein · Small"),
                [
                    (CheinCopy(zh: "区域", en: "Area"), [CheinCopy(zh: "跟随定位", en: "Follow location"), CheinCopy(zh: "徐汇", en: "Xuhui"), CheinCopy(zh: "黄浦", en: "Huangpu"), CheinCopy(zh: "静安", en: "Jing'an")]),
                    (CheinCopy(zh: "显示", en: "Show"), [CheinCopy(zh: "百分比", en: "Percent"), CheinCopy(zh: "已点亮街区", en: "Lit blocks")])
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
            L01Button(title: CheinCopy(zh: "完成", en: "Done"), haptic: .success) {
                session.toast(CheinCopy(zh: "小组件已更新", en: "Widget updated"))
                session.sheet = nil
            }
        }
        .onAppear {
            if session.widgetEditKey == "city" { picks = [1, 0] }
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

    var body: some View {
        VStack(spacing: CheinSpace.side) {
            L01Text(CheinCopy(zh: "待机 · 横屏", en: "StandBy · landscape"))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
            HStack(spacing: CheinSpace.side) {
                ForEach(L01Fixtures.stamps.prefix(2), id: \.glyph) { stamp in
                    VStack(spacing: CheinSpace.cardGap) {
                        Text(stamp.glyph)
                            .font(.chein(.largeTitle, weight: .bold))
                            .foregroundStyle(CheinColor.primaryFill)
                            .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                            .background(CheinColor.sealInk, in: CheinRadius.continuous(CheinRadius.m))
                        L01Text(stamp.name).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(CheinSpace.side)
                    .background(session.standbyNight ? CheinColor.sealInk.opacity(0.28) : CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                }
            }
            L01Text(CheinCopy(zh: "轻点任意处返回", en: "Tap anywhere to go back"))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        .onTapGesture { session.sheet = nil }
    }
}
