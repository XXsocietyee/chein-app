import CheinDesign
import CheinRoute
import SwiftUI

// MARK: - 小组件 (widgets-gallery) · u3 12-22
//
// Arrangement: proto/pages/widgets/widgets-gallery.js (branch proto/studio-1221): 主屏幕, 锁定屏幕, 控制中心, at the
// 402 pt phone geometry (small 170 × 170, medium 364 × 170, circle 72, rectangle 160 × 72, corner 22), smaller on
// narrow phones. Each preview draws the widget that ships (LiveActivityWidget/QuestBoardWidgets.swift,
// QuestNextStopWidget.swift, QuestControlWidgets.swift): its dark surface, its layout, its texts, in black, white and
// grey with the icons alone in colour (ui-3 12-23, as the widgets).
// Under each widget the name iOS shows in its own gallery. One capsule at the bottom opens 添加小组件
// (`u3WidgetHowtoSheet`, CheinRoute/U3WidgetHowto.swift).
// Left out on purpose: sky and appearance switches, notes, StandBy, the large passport widget, app icons, dock,
// search field, status line, notification, jiggle / remove, the edit sheet.
// Values: this account's own (`U3WidgetsGalleryData`, App/CheinDataL01FrameLive.swift); no value or signed out shows
// the widget's own empty face. Motion: none (the event countdown stands still under Reduce Motion). No sound.

struct U3WidgetsGalleryPage: View {
    let state: String
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinPushedPage) private var pushed
    @State private var howtoShown = false
    @State private var width = U3WidgetGeometry.rowWidth
    @State private var now = Date()

    /// The controls ship on iOS 18 and later only (`QuestLiveActivityWidgetBundle`).
    static var controlsShip: Bool {
        #if os(iOS)
        if #available(iOS 18.0, *) { return true }
        return false
        #else
        return false
        #endif
    }

    var body: some View {
        let values = U3WidgetsGallerySource.values(state: state, now: now)
        let scale = U3WidgetGeometry.scale(available: width)
        CheinNavigationRoot {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(U3WidgetSection.listed(controlsShip: Self.controlsShip)) { section in
                        U3WidgetSectionView(section: section, values: values, now: now, scale: scale)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinSpace.side)
            }
            .scrollBounceBehavior(.basedOnSize)
            .safeAreaInset(edge: .bottom, spacing: 0) { addBar }
            .background { CheinColor.ground.ignoresSafeArea() }
            .navigationTitle(U3WidgetCopy.pageTitle.text(lang))
            .u3WidgetsLargeTitle()
            .toolbar {
                // In the frame's own stack (previews, CheinHost) there is no system back; a pushed page has one.
                if !pushed && !session.stack.isEmpty {
                    ToolbarItem(placement: .navigation) {
                        CheinBackButton { session.back() }
                    }
                }
            }
        }
        .u3WidgetHowtoSheet(isPresented: $howtoShown)
        .onAppear {
            now = Date()
            if state == "widget-howto" { howtoShown = true }
        }
    }

    private var addBar: some View {
        CheinCapsuleButton(U3WidgetCopy.add.text(lang), haptic: .light) { howtoShown = true }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, 12)
            .padding(.bottom, 8)
            // The kit fade (`.cta`) instead of a flat cut.
            .cheinBottomFade(overlapping: 12)
    }
}

private extension View {
    func u3WidgetsLargeTitle() -> some View {
        #if os(iOS)
        return navigationBarTitleDisplayMode(.large)
        #else
        return self
        #endif
    }
}

// MARK: - Sections

struct U3WidgetSectionView: View {
    let section: U3WidgetSection
    let values: U3WidgetValues
    let now: Date
    let scale: CGFloat
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(section.title.text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
            content
                .frame(maxWidth: .infinity)
        }
        .padding(.top, CheinSpace.sectionTop)
    }

    @ViewBuilder private var content: some View {
        switch section {
        case .home: home
        case .lockScreen: U3LockScreenPreview(values: values, now: now, scale: scale)
        case .controlCenter: controls
        }
    }

    private var home: some View {
        VStack(spacing: 18) {
            HStack(alignment: .top, spacing: U3WidgetGeometry.gap * scale) {
                U3HomeWidgetTile(preview: .citySmall, values: values, now: now, scale: scale)
                U3HomeWidgetTile(preview: .streakSmall, values: values, now: now, scale: scale)
            }
            U3HomeWidgetTile(preview: .eventMedium, values: values, now: now, scale: scale)
            HStack(alignment: .top, spacing: U3WidgetGeometry.gap * scale) {
                U3HomeWidgetTile(preview: .nextStopSmall, values: values, now: now, scale: scale)
                U3HomeWidgetTile(preview: .communitySmall, values: values, now: now, scale: scale)
            }
        }
    }

    private var controls: some View {
        HStack(alignment: .top, spacing: U3WidgetGeometry.gap * scale) {
            U3ControlTile(preview: .startRoamControl, symbol: "figure.walk", scale: scale)
            U3ControlTile(preview: .ticketsControl, symbol: "ticket", scale: scale)
        }
    }
}

/// Draws `content` at the phone geometry, then shrinks it to `scale` (never larger).
struct U3WidgetScaled<Content: View>: View {
    let size: CGSize
    let scale: CGFloat
    @ViewBuilder let content: () -> Content

    var body: some View {
        content()
            .frame(width: size.width, height: size.height)
            .scaleEffect(scale)
            .frame(width: size.width * scale, height: size.height * scale)
    }
}

/// A Home Screen widget with its name under it; one VoiceOver element (name, then what the widget shows).
struct U3HomeWidgetTile: View {
    let preview: U3WidgetPreview
    let values: U3WidgetValues
    let now: Date
    let scale: CGFloat
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(spacing: 8) {
            U3WidgetScaled(size: preview.size, scale: scale) {
                U3HomeWidgetFace(preview: preview, values: values, now: now)
                    .padding(16)
                    .frame(width: preview.size.width, height: preview.size.height)
                    .background { U3WidgetSurface() }
                    .clipShape(RoundedRectangle(cornerRadius: U3WidgetGeometry.corner, style: .continuous))
                    .environment(\.colorScheme, .dark)
                    // A widget is a fixed box: its text grows only so far, like on the Home Screen.
                    .dynamicTypeSize(...DynamicTypeSize.xLarge)
            }
            Text(preview.widget.name.text(lang))
                .font(.chein(.caption, weight: .medium))
                .foregroundStyle(CheinColor.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(width: preview.size.width * scale)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(preview.widget.name.text(lang)))
        .accessibilityValue(Text(U3WidgetFace.text(preview, values: values, now: now, lang: lang)))
    }
}

/// A Control Center control: the round button with its symbol, its name under it.
struct U3ControlTile: View {
    let preview: U3WidgetPreview
    let symbol: String
    let scale: CGFloat
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(spacing: 8) {
            U3WidgetScaled(size: preview.size, scale: scale) {
                Image(systemName: symbol)
                    .font(.chein(.title2, weight: .semibold))
                    .foregroundStyle(Color.white)
                    .frame(width: preview.size.width, height: preview.size.height)
                    .background(Circle().fill(Color.white.opacity(0.16)))
                    .dynamicTypeSize(.large)
            }
            Text(preview.widget.name.text(lang))
                .font(.chein(.caption, weight: .medium))
                .foregroundStyle(CheinColor.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(minWidth: preview.size.width * scale)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(preview.widget.name.text(lang)))
    }
}

// MARK: - The widgets' look (QuestBoardWidgets.swift)

/// `QuestBoardSurface`: the dark surface of the Home Screen widgets.
struct U3WidgetSurface: View {
    var body: some View {
        LinearGradient(colors: [Color(white: 0.12), Color(white: 0.04)], startPoint: .top, endPoint: .bottom)
    }
}

/// The icons' colours, as the widget extension draws them, and for icons only (ui-3 12-23): numbers, rings, the grid,
/// times and buttons are black, white and grey. The extension sets no accent colour of its own, so its `accentColor`
/// and `.tint` (城市进度, 城市护照) are the system blue.
enum U3WidgetIconTint {
    static let system = Color.blue // default-ok: the widget extension's own tint (no accent colour set), QuestBoardWidgets
    static let event = Color.orange
    static let streak = Color.green
    static let community = Color.blue // default-ok: QuestCommunityWidget's accent is `.blue`
}

enum U3WidgetFont {
    /// `.system(.largeTitle, design: .rounded).weight(.bold)`: the big counters.
    static let counter = Font.system(.largeTitle, design: .rounded).weight(.bold)
    /// `.system(.title, design: .rounded).weight(.bold)`: the event countdown.
    static let countdown = Font.system(.title, design: .rounded).weight(.bold)
    static let headline = Font.chein(.body, weight: .semibold)
}

/// `QuestBoardHeading`: caption heading; its glyph is the only part in `tint`.
struct U3WidgetHeading: View {
    let title: String
    let symbol: String
    let tint: Color

    var body: some View {
        Label {
            Text(verbatim: title)
        } icon: {
            Image(systemName: symbol).foregroundStyle(tint)
        }
        .font(.chein(.caption, weight: .semibold))
        .foregroundStyle(.secondary)
        .lineLimit(1)
    }
}

/// `QuestBoardCounter`, without the rolling transition (the page does not move): primary, grey at 0.
struct U3WidgetCounter: View {
    let value: Int

    var body: some View {
        Text(verbatim: U3WidgetRules.count(value))
            .font(U3WidgetFont.counter)
            .monospacedDigit()
            .foregroundStyle(value > 0 ? Color.primary : Color.secondary)
            .minimumScaleFactor(0.6)
            .lineLimit(1)
    }
}

/// `Gauge` in `.accessoryCircularCapacity` / `QuestCityFlexRing`: a ring with the value inside, the lit share in the
/// primary colour on a track of the primary colour at 0.2.
struct U3WidgetRing: View {
    let value: Double
    /// Nil: as large as the space allows (square), up to `maxDiameter`.
    let diameter: CGFloat?
    let line: CGFloat
    var maxDiameter: CGFloat = 76

    var body: some View {
        if let diameter {
            ring.frame(width: diameter, height: diameter)
        } else {
            ring.aspectRatio(1, contentMode: .fit).frame(maxWidth: maxDiameter, maxHeight: maxDiameter)
        }
    }

    private var ring: some View {
        ZStack {
            Circle().stroke(Color.primary.opacity(0.2), lineWidth: line)
            Circle()
                .trim(from: 0, to: max(0, min(1, value)))
                .stroke(Color.primary, style: StrokeStyle(lineWidth: line, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text(verbatim: U3WidgetRules.percent(value))
                .font(.chein(.caption, weight: .semibold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .padding(line + 2)
        }
    }
}

/// `QuestPassportEntry`: the passport entry, the empty face of 城市进度 and 下一站.
struct U3PassportEntryFace: View {
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Image(systemName: "book.closed")
                .font(.chein(.title2))
                .foregroundStyle(U3WidgetIconTint.system)
            Spacer(minLength: 0)
            Text(U3WidgetCopy.passportTitle.text(lang)).font(U3WidgetFont.headline).lineLimit(2)
            Text(U3WidgetCopy.passportSubtitle.text(lang)).font(.chein(.caption)).foregroundStyle(.secondary)
                .lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The Home Screen face of one preview.
struct U3HomeWidgetFace: View {
    let preview: U3WidgetPreview
    let values: U3WidgetValues
    let now: Date

    var body: some View {
        Group {
            switch preview {
            case .citySmall: U3CitySmallFace(city: values.city)
            case .streakSmall: U3StreakSmallFace(days: values.roamDays, now: now)
            case .eventMedium: U3EventMediumFace(event: U3WidgetRules.event(values.event, now: now), now: now)
            case .nextStopSmall: U3NextStopSmallFace(stop: values.nextStop)
            case .communitySmall: U3CommunitySmallFace(community: values.community)
            default: EmptyView()
            }
        }
        .foregroundStyle(Color.white)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

// MARK: 城市进度 · QuestCitySmall

struct U3CitySmallFace: View {
    let city: U3WidgetValues.City?
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let name = city?.cityName, !name.isEmpty {
                U3WidgetHeading(title: name, symbol: "building.2", tint: U3WidgetIconTint.system)
            } else {
                U3WidgetHeading(title: U3WidgetCopy.cityHeading.text(lang), symbol: "building.2", tint: U3WidgetIconTint.system)
            }
            if let revealed = city?.revealed {
                // ui-3 12-23: the ring takes the height that is left (76 pt at most), so it fits every small size.
                U3WidgetRing(value: revealed, diameter: nil, line: 7)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                Text(U3WidgetCopy.cityRevealed.text(lang)).font(.chein(.caption)).foregroundStyle(.secondary)
            } else if let stamps = city?.stamps {
                Spacer(minLength: 0)
                VStack(alignment: .leading, spacing: 0) {
                    U3WidgetCounter(value: stamps)
                    Text(U3WidgetCopy.cityStamps.text(lang)).font(.chein(.caption)).foregroundStyle(.secondary)
                }
            } else {
                Spacer(minLength: 0)
                U3PassportEntryFace()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: 漫游打卡 · QuestStreakSmall

/// Heading, the streak and 天连续, then the grid: five weeks as rows, the days as columns (ui-3 12-23: the column grid
/// and the 近 35 天 line did not fit the box). The walked days stay in what VoiceOver reads.
struct U3StreakSmallFace: View {
    let days: [String]
    let now: Date
    @Environment(\.cheinLang) private var lang

    var body: some View {
        let streak = U3WidgetRules.streak(days, now: now)
        VStack(alignment: .leading, spacing: U3StreakSmallMetrics.spacing) {
            U3WidgetHeading(title: U3WidgetCopy.streakHeading.text(lang), symbol: "figure.walk", tint: U3WidgetIconTint.streak)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(verbatim: String(streak))
                    .font(U3WidgetFont.counter)
                    .monospacedDigit()
                    .foregroundStyle(streak > 0 ? Color.primary : Color.secondary)
                Text(U3WidgetCopy.streakDays.text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            // The grid takes the height that is left (cells 10 pt at most), at the bottom-leading corner.
            U3StreakGrid(days: days, now: now)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The small grid: `U3WidgetRules.streakRows` (oldest week on top, Monday on the left), today outlined, future empty.
/// `QuestStreakCellStyle`: walked in the primary colour, not walked at 0.14, today's fill 2 pt inside its outline.
struct U3StreakGrid: View {
    let days: [String]
    let now: Date

    var body: some View {
        let rows = U3WidgetRules.streakRows(now: now, weeks: U3StreakSmallMetrics.weeks)
        let today = Calendar.current.startOfDay(for: now)
        let walked = Set(days)
        U3StreakGridLayout(rows: U3StreakSmallMetrics.weeks, columns: 7, gap: U3StreakSmallMetrics.gap,
                           maxCell: U3StreakSmallMetrics.cell) {
            ForEach(Array(rows.joined().enumerated()), id: \.offset) { _, day in
                U3StreakCell(walked: walked.contains(U3WidgetRules.stamp(day, calendar: .current)),
                             isToday: day == today, isFuture: day > today)
            }
        }
        .accessibilityHidden(true)
    }
}

/// Square cells in `rows` × `columns`, as large as the offered space allows, up to `maxCell` (no GeometryReader).
struct U3StreakGridLayout: Layout {
    let rows: Int
    let columns: Int
    let gap: CGFloat
    let maxCell: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let side = U3StreakSmallMetrics.side(width: proposal.width, height: proposal.height, rows: rows,
                                             columns: columns, gap: gap, maxCell: maxCell)
        return CGSize(width: CGFloat(columns) * side + CGFloat(max(0, columns - 1)) * gap,
                      height: CGFloat(rows) * side + CGFloat(max(0, rows - 1)) * gap)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let side = U3StreakSmallMetrics.side(width: bounds.width, height: bounds.height, rows: rows,
                                             columns: columns, gap: gap, maxCell: maxCell)
        for (index, subview) in subviews.enumerated() {
            let row = index / max(1, columns)
            let column = index % max(1, columns)
            let origin = CGPoint(x: bounds.minX + CGFloat(column) * (side + gap),
                                 y: bounds.minY + CGFloat(row) * (side + gap))
            subview.place(at: origin, anchor: .topLeading, proposal: ProposedViewSize(width: side, height: side))
        }
    }
}

struct U3StreakCell: View {
    let walked: Bool
    let isToday: Bool
    let isFuture: Bool

    static let notWalkedOpacity = 0.14
    static let todayInset: CGFloat = 2

    private var fill: Color {
        if isFuture { return Color.clear }
        return walked ? Color.primary : Color.primary.opacity(Self.notWalkedOpacity)
    }

    var body: some View {
        RoundedRectangle(cornerRadius: 2.5, style: .continuous)
            .fill(fill)
            .padding(isToday ? Self.todayInset : 0)
            .overlay {
                if isToday {
                    RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                        .strokeBorder(Color.primary, lineWidth: 1)
                }
            }
    }
}

// MARK: 下一场活动 · QuestEventMedium / QuestEventEmpty

struct U3EventMediumFace: View {
    let event: U3WidgetValues.Event?
    let now: Date
    @Environment(\.cheinLang) private var lang

    var body: some View {
        if let event {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    U3WidgetHeading(title: U3WidgetCopy.eventHeading.text(lang), symbol: "calendar.badge.clock",
                                    tint: U3WidgetIconTint.event)
                    Text(verbatim: event.title).font(U3WidgetFont.headline).lineLimit(2)
                    if let place = event.place, !place.isEmpty {
                        Label {
                            Text(verbatim: place)
                        } icon: {
                            Image(systemName: "mappin.and.ellipse")
                        }
                        .font(.chein(.caption))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                    if event.startsAt > now {
                        Text(U3WidgetCopy.eventStartsIn.text(lang)).font(.caption2).foregroundStyle(.secondary)
                    }
                    U3EventWhen(event: event, now: now)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                // `QuestBoardAction` in full colour: the primary (white) capsule, the label and its icon in black.
                Label(U3WidgetCopy.eventJoin.text(lang), systemImage: "arrow.right.circle.fill")
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(Color.black)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.primary, in: Capsule())
            }
        } else {
            VStack(alignment: .leading, spacing: 4) {
                U3WidgetHeading(title: U3WidgetCopy.eventHeading.text(lang), symbol: "calendar", tint: U3WidgetIconTint.event)
                Spacer(minLength: 0)
                Text(U3WidgetCopy.eventEmpty.text(lang)).font(U3WidgetFont.headline).lineLimit(2)
                Text(U3WidgetCopy.eventBrowse.text(lang)).font(.chein(.caption)).foregroundStyle(.secondary).lineLimit(2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// `QuestEventWhen`: 进行中, the countdown inside 24 hours, the start date further out, primary and bold. Under Reduce
/// Motion the countdown is a still number.
struct U3EventWhen: View {
    let event: U3WidgetValues.Event
    let now: Date
    var font: Font = U3WidgetFont.countdown
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        switch U3WidgetRules.when(event, now: now) {
        case .started:
            Text(U3WidgetCopy.eventStarted.text(lang)).font(font).foregroundStyle(Color.primary)
        case .countdown:
            if reduceMotion {
                Text(verbatim: U3WidgetRules.countdown(from: now, to: event.startsAt))
                    .font(font)
                    .monospacedDigit()
                    .foregroundStyle(Color.primary)
            } else {
                Text(timerInterval: now...event.startsAt, countsDown: true)
                    .font(font)
                    .monospacedDigit()
                    .foregroundStyle(Color.primary)
            }
        case .date:
            Text(event.startsAt, format: .dateTime.month().day().hour().minute())
                .font(U3WidgetFont.headline.weight(.bold))
                .foregroundStyle(Color.primary)
        }
    }
}

// MARK: 下一站 · QuestNextStopSmall

enum U3NextStopStyle {
    /// `QuestLiveActivityGlyph.symbol(.play, mode:)`.
    static func symbol(_ mode: U3WidgetValues.NextStop.Mode?) -> String {
        switch mode {
        case .orientation: return "stopwatch"
        case .explore: return "map"
        case nil: return "flag.checkered"
        }
    }
}

struct U3NextStopSmallFace: View {
    let stop: U3WidgetValues.NextStop?
    @Environment(\.cheinLang) private var lang

    var body: some View {
        if let stop {
            // ui-3 12-23: two lines of stop name where they fit, else one (116 pt at xLarge).
            ViewThatFits(in: .vertical) {
                content(stop, nameLines: 2)
                content(stop, nameLines: 1)
            }
        } else {
            U3PassportEntryFace()
        }
    }

    private func content(_ stop: U3WidgetValues.NextStop, nameLines: Int) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Label {
                if let title = stop.title, !title.isEmpty {
                    Text(verbatim: title)
                } else {
                    Text(U3WidgetCopy.playTitle(stop.mode).text(lang))
                }
            } icon: {
                Image(systemName: U3NextStopStyle.symbol(stop.mode)).foregroundStyle(Color.primary)
            }
            .font(.chein(.caption))
            .foregroundStyle(.secondary)
            .lineLimit(1)
            Text(U3WidgetCopy.nextStopLabel.text(lang)).font(.caption2).foregroundStyle(.secondary)
            Text(verbatim: stop.stopName)
                .font(U3WidgetFont.headline)
                .lineLimit(nameLines)
                .minimumScaleFactor(0.8)
            Spacer(minLength: 0)
            U3StopProgress(stop: stop)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// `QuestNextStopProgress`: the stop position with its `2/5`, the bar in the primary colour.
struct U3StopProgress: View {
    let stop: U3WidgetValues.NextStop

    var body: some View {
        if let progress = U3WidgetRules.progress(stop.stopIndex, stop.stopCount) {
            ProgressView(value: progress) {
                EmptyView()
            } currentValueLabel: {
                Text(verbatim: U3WidgetRules.fraction(stop.stopIndex, stop.stopCount)).monospacedDigit()
            }
            .font(.chein(.caption))
            .tint(Color.primary)
        }
    }
}

// MARK: 消息与俱乐部 · QuestCommunityWidgetView (small)

struct U3CommunitySmallFace: View {
    let community: U3WidgetValues.Community?
    @Environment(\.cheinLang) private var lang

    var body: some View {
        // ui-3 12-23: with the heading where it fits, else the two counters alone (116 pt at xLarge); the numbers keep
        // their size.
        ViewThatFits(in: .vertical) {
            VStack(alignment: .leading, spacing: 8) {
                U3WidgetHeading(title: U3WidgetCopy.communityHeading.text(lang), symbol: "bubble.left.and.bubble.right.fill",
                                tint: U3WidgetIconTint.community)
                tiles
            }
            tiles
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var tiles: some View {
        HStack(spacing: 8) {
            U3CommunityTile(title: U3WidgetCopy.communityUnread.text(lang), symbol: "bubble.left.and.bubble.right.fill",
                            value: community?.unread ?? 0)
            U3CommunityTile(title: U3WidgetCopy.communityPosts.text(lang), symbol: "person.3.fill",
                            value: community?.clubNewPosts ?? 0)
        }
    }
}

/// `QuestCommunityTile`: glyph (the only part in colour), number, caption.
struct U3CommunityTile: View {
    let title: String
    let symbol: String
    let value: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Image(systemName: symbol).font(.chein(.title3)).foregroundStyle(U3WidgetIconTint.community)
            Spacer(minLength: 0)
            U3WidgetCounter(value: value)
            Text(verbatim: title).font(.chein(.caption)).foregroundStyle(.secondary).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - 锁定屏幕

/// A plain dark phone wallpaper with the date line (and the inline widget beside it), the time, and one row of
/// accessories: 城市进度 and 漫游打卡 as circles, 下一站 as the rectangle. Lock Screen widgets are drawn in one light
/// tone, as iOS draws them there. The names follow under the phone, in the same order.
struct U3LockScreenPreview: View {
    let values: U3WidgetValues
    let now: Date
    let scale: CGFloat
    @Environment(\.cheinLang) private var lang

    private var names: String {
        [U3WidgetPreview.eventInline, .cityCircle, .streakCircle, .nextStopRectangle]
            .map { $0.widget.name.text(lang) }
            .joined(separator: " · ")
    }

    var body: some View {
        VStack(spacing: 8) {
            U3WidgetScaled(size: U3WidgetGeometry.lockScreen, scale: scale) {
                VStack(spacing: 6) {
                    HStack(spacing: 6) {
                        Text(now, format: .dateTime.weekday(.abbreviated).day())
                            .accessibilityHidden(true)
                        U3AccessoryElement(preview: .eventInline, values: values, now: now) {
                            U3EventInlineFace(event: U3WidgetRules.event(values.event, now: now), now: now)
                        }
                    }
                    .font(.chein(.subhead, weight: .semibold))
                    .lineLimit(1)
                    .padding(.horizontal, 20)
                    Text(now, format: .dateTime.hour().minute())
                        .font(.system(.largeTitle, design: .rounded).weight(.bold))
                        .monospacedDigit()
                        .dynamicTypeSize(.accessibility3)
                        .lineLimit(1)
                        .accessibilityHidden(true)
                    HStack(spacing: U3WidgetGeometry.accessoryGap) {
                        U3AccessoryElement(preview: .cityCircle, values: values, now: now) {
                            U3CityCircleFace(city: values.city)
                        }
                        U3AccessoryElement(preview: .streakCircle, values: values, now: now) {
                            U3StreakCircleFace(streak: U3WidgetRules.streak(values.roamDays, now: now))
                        }
                        U3AccessoryElement(preview: .nextStopRectangle, values: values, now: now) {
                            U3NextStopRectangleFace(stop: values.nextStop)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .padding(.top, 20)
                .foregroundStyle(Color.white)
                .frame(width: U3WidgetGeometry.lockScreen.width, height: U3WidgetGeometry.lockScreen.height)
                .background {
                    LinearGradient(colors: [Color(white: 0.2), Color(white: 0.06)], startPoint: .top, endPoint: .bottom)
                }
                .clipShape(RoundedRectangle(cornerRadius: U3WidgetGeometry.lockCorner, style: .continuous))
                .environment(\.colorScheme, .dark)
                .dynamicTypeSize(...DynamicTypeSize.xLarge)
            }
            Text(verbatim: names)
                .font(.chein(.caption, weight: .medium))
                .foregroundStyle(CheinColor.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityHidden(true)
        }
    }
}

/// One accessory at its size; one VoiceOver element with the widget's name and what it shows.
struct U3AccessoryElement<Content: View>: View {
    let preview: U3WidgetPreview
    let values: U3WidgetValues
    let now: Date
    @ViewBuilder let content: () -> Content
    @Environment(\.cheinLang) private var lang

    var body: some View {
        content()
            .frame(width: preview == .eventInline ? nil : preview.size.width,
                   height: preview == .eventInline ? nil : preview.size.height)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(preview.widget.name.text(lang)))
            .accessibilityValue(Text(U3WidgetFace.text(preview, values: values, now: now, lang: lang)))
    }
}

/// `AccessoryWidgetBackground`: the soft disc behind a circular accessory.
struct U3AccessoryBackground: View {
    var body: some View {
        Circle().fill(Color.white.opacity(0.18))
    }
}

/// `QuestCityCircular`: the ring with the lit share, or the passport glyph.
struct U3CityCircleFace: View {
    let city: U3WidgetValues.City?

    var body: some View {
        if let revealed = city?.revealed {
            U3WidgetRing(value: revealed, diameter: 60, line: 6)
        } else {
            ZStack {
                U3AccessoryBackground()
                Image(systemName: "book.closed").font(.chein(.title3))
            }
        }
    }
}

/// `QuestStreakCircular`: walking glyph over the streak.
struct U3StreakCircleFace: View {
    let streak: Int

    var body: some View {
        ZStack {
            U3AccessoryBackground()
            VStack(spacing: 0) {
                Image(systemName: "figure.walk").font(.chein(.caption))
                Text(verbatim: String(streak)).font(.chein(.title3, weight: .bold)).monospacedDigit()
            }
        }
    }
}

/// `QuestNextStopRectangular`: the next stop with its progress, or the passport entry.
struct U3NextStopRectangleFace: View {
    let stop: U3WidgetValues.NextStop?
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Group {
            if let stop {
                VStack(alignment: .leading, spacing: 2) {
                    Label {
                        Text(U3WidgetCopy.nextStopLabel.text(lang))
                    } icon: {
                        Image(systemName: U3NextStopStyle.symbol(stop.mode))
                    }
                    .font(.chein(.caption))
                    Text(verbatim: stop.stopName).font(U3WidgetFont.headline).lineLimit(1)
                    U3StopProgress(stop: stop)
                }
            } else {
                VStack(alignment: .leading, spacing: 2) {
                    Label(U3WidgetCopy.passportTitle.text(lang), systemImage: "book.closed").font(U3WidgetFont.headline)
                    Text(U3WidgetCopy.passportSubtitle.text(lang)).font(.chein(.caption)).lineLimit(2)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// `QuestEventInline` / `QuestEventEmpty` (inline): the countdown inside 24 hours, else the title; no event: its empty
/// line.
struct U3EventInlineFace: View {
    let event: U3WidgetValues.Event?
    let now: Date
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if let event {
            if U3WidgetRules.when(event, now: now) == .countdown {
                Label {
                    if reduceMotion {
                        Text(verbatim: U3WidgetRules.countdown(from: now, to: event.startsAt)).monospacedDigit()
                    } else {
                        Text(timerInterval: now...event.startsAt, countsDown: true).monospacedDigit()
                    }
                } icon: {
                    Image(systemName: "calendar.badge.clock")
                }
            } else {
                Label {
                    Text(verbatim: event.title)
                } icon: {
                    Image(systemName: "calendar.badge.clock")
                }
            }
        } else {
            Label(U3WidgetCopy.eventEmpty.text(lang), systemImage: "calendar")
        }
    }
}

// MARK: - Previews

#if DEBUG
private struct U3WidgetsGalleryPreviewHost: View {
    let state: String
    @StateObject private var session = L01Session()

    var body: some View {
        U3WidgetsGalleryPage(state: state)
            .environmentObject(session)
            .environment(\.colorScheme, .dark)
    }
}

#Preview("小组件 · normal") { U3WidgetsGalleryPreviewHost(state: "normal") }
#Preview("小组件 · empty") { U3WidgetsGalleryPreviewHost(state: "empty") }
#Preview("小组件 · en") {
    U3WidgetsGalleryPreviewHost(state: "normal")
        .environment(\.cheinLang, .en)
}
#Preview("小组件 · AX5") {
    U3WidgetsGalleryPreviewHost(state: "normal")
        .dynamicTypeSize(.accessibility5)
}
#endif
