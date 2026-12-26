import CheinDesign
import SwiftUI

// MARK: - club-calendar (ui2-1222 round 5): the dates are the pictures
//
// Spec: handoff/ui2-1222/r5-phones.html #cd (phones 1–3). HTML: proto/pages/zz-bets-clubs/zzz-club-calendar.js.
// ClubCalendarPage (L08MeetupPages.swift) keeps the data loading, the routes and the .ics writer; it draws these views.
// The big numbers are pictures: fixed size on purpose, hidden from VoiceOver; the button around them reads the full
// sentence. The text beside them follows Dynamic Type and, at the accessibility sizes, goes under the picture.

/// The coming events by month, then the past ones.
struct ClubDatesBoard: View {
    let upcoming: [ClubDatesItem]
    let past: [ClubDatesItem]
    let now: Date
    let onOpen: (ClubDatesItem) -> Void

    @Environment(\.cheinLang) private var lang

    var body: some View {
        LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(ClubDatesRules.sections(upcoming, now: now)) { section in
                // Without a date the frame follows the heading: it needs air, the big digits bring their own.
                ClubDatesHeading(title: section.title)
                    .padding(.bottom, section.items.contains(where: { (item: ClubDatesItem) in item.event.start == nil }) ? 10 : 0)
                ForEach(section.items) { item in
                    ClubDatesDay(item: item) { onOpen(item) }
                }
            }
            if !past.isEmpty {
                ClubDatesHeading(title: CheinCopy(zh: "往期", en: "Past events"))
                    .padding(.top, 8)
                    .padding(.bottom, 12)
                    .id(ClubDatesBoard.pastAnchor)
                ForEach(ClubDatesRules.pastOrder(past)) { item in
                    ClubDatesPastRow(item: item) { onOpen(item) }
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, 40)
    }

    static let pastAnchor = "club-dates-past"
}

struct ClubDatesHeading: View {
    let title: CheinCopy
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Text(title.text(lang))
            .font(.chein(.title2, weight: .bold))
            .foregroundStyle(CheinPaper.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 2)
            .accessibilityAddTraits(.isHeader)
    }
}

/// One coming event: the big number with the photo inside, then title, time, place and my answer in words.
struct ClubDatesDay: View {
    let item: ClubDatesItem
    let action: () -> Void

    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                let digits = ClubDatesRules.day(item)
                if digits.isEmpty {
                    ClubDatesFrame()
                } else {
                    ClubDatesNumber(digits: digits, photo: item.event.cover, colour: ClubDatesRules.inColour(item),
                                    dimmed: ClubDatesRules.isGrey(item), size: 280)
                        .frame(maxWidth: .infinity)
                }
                info
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(L08PressStyle())
        .accessibilityLabel(Text(ClubDatesRules.label(item).text(lang)))
        .padding(.bottom, 26)
    }

    private var info: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 10))
        return layout {
            VStack(alignment: .leading, spacing: 2) {
                Text(item.event.title.text(lang))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(ClubDatesRules.isGrey(item) ? CheinPaper.ink3 : CheinPaper.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text(ClubDatesRules.line(item).text(lang))
                    .font(.chein(.subhead))
                    .monospacedDigit()
                    .foregroundStyle(CheinPaper.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let answer = ClubDatesRules.answerText(item) {
                HStack(spacing: 4) {
                    if ClubDatesRules.inColour(item) {
                        Image(systemName: "checkmark")
                            .font(.chein(.footnote, weight: .bold))
                    }
                    Text(answer.text(lang))
                        .font(.chein(.subhead, weight: .semibold))
                }
                .foregroundStyle(ClubDatesRules.inColour(item) ? CheinPaper.ink : CheinPaper.ink2)
                .fixedSize()
            }
        }
    }
}

/// One past event: a smaller number, colour only when the server says I was there.
struct ClubDatesPastRow: View {
    let item: ClubDatesItem
    let action: () -> Void

    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Button(action: action) {
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
                : AnyLayout(HStackLayout(alignment: .center, spacing: 16))
            layout {
                let digits = ClubDatesRules.day(item)
                // No readable day: no number (never a "--").
                if !digits.isEmpty {
                    ClubDatesNumber(digits: digits, photo: item.event.cover,
                                    colour: item.attended == true, dimmed: item.attended != true, size: 128,
                                    alignment: .leading)
                        .layoutPriority(1)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.event.title.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(pastLine)
                        .font(.chein(.subhead))
                        .monospacedDigit()
                        .foregroundStyle(CheinPaper.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(L08PressStyle())
        .accessibilityLabel(Text(ClubDatesRules.pastLabel(item).text(lang)))
        .padding(.bottom, 12)
    }

    private var pastLine: String {
        let date = ClubDatesRules.pastLine(item).text(lang)
        guard let went = ClubDatesRules.pastText(item) else { return date }
        return "\(date) · \(went.text(lang))"
    }
}

/// The digits with the photo inside. Black and white until `colour`; then the colour runs in from the left
/// (Reduce Motion: it fades in). Without a photo the digits are plain grey.
///
/// The number takes the room its glyphs need: no fixed width or height and no clipping. It shrinks to the width it
/// is offered (two digits never run past the screen edge) and its height follows the glyphs (`ClubDatesDigitsBox`).
struct ClubDatesNumber: View {
    let digits: String
    let photo: String
    let colour: Bool
    var dimmed: Bool = false
    let size: CGFloat
    var alignment: HorizontalAlignment = .center

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            if photo.isEmpty {
                glyphs
                    .foregroundStyle(CheinPaper.ink3.opacity(0.55))
            } else {
                glyphs
                    .foregroundStyle(Color.clear)
                    .overlay {
                        ZStack {
                            L08Photo(path: photo)
                                .grayscale(1)
                                .contrast(1.05)
                                .brightness(dimmed ? -0.3 : -0.12)
                            L08Photo(path: photo)
                                .mask(alignment: .leading) { wipe }
                        }
                        .mask { glyphs }
                    }
            }
        }
        .accessibilityHidden(true)
    }

    /// The digits as a picture: a fixed point size on purpose (the photo is drawn inside them, the text size of the
    /// page does not change a picture); never read by VoiceOver. They scale down to fit the offered width.
    private var glyphs: some View {
        ClubDatesDigitsBox(alignment: alignment) {
            Text(digits)
                .font(.system(size: size, weight: .bold).width(alignment == .center ? .standard : .compressed)) // native-ok: the digits are a picture, hidden from VoiceOver (brief club-calendar)
                .monospacedDigit()
                .lineLimit(1) // native-ok: two digits drawn as a picture
                .minimumScaleFactor(0.2)
        }
    }

    private var wipe: some View {
        Rectangle()
            .scaleEffect(x: reduceMotion || colour ? 1 : 0.0001, y: 1, anchor: .leading)
            .opacity(reduceMotion ? (colour ? 1 : 0) : (colour ? 1 : 0.0001))
            .animation(reduceMotion ? .easeInOut(duration: 0.3) : .timingCurve(0.3, 0.7, 0.2, 1, duration: 0.9), value: colour)
    }
}

/// Sizes the digits by their own text: the width the (possibly scaled-down) digits use, and their line height
/// without the empty band above the cap height and below the baseline (about a fifth of the line each side for the
/// system font). The ink of a digit sits inside that band, so nothing is cut at any size, and the box stays as tall
/// as the number really is instead of a fixed height.
struct ClubDatesDigitsBox: Layout {
    var alignment: HorizontalAlignment = .center
    /// Share of the line height that is empty: ascender above the cap height plus the descender.
    var emptyShare: CGFloat = 0.36

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let text = subviews.first else { return .zero }
        let used = text.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
        return CGSize(width: used.width, height: used.height * (1 - emptyShare))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let text = subviews.first else { return }
        let used = text.sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
        let leading = alignment == .leading
        text.place(
            at: CGPoint(x: leading ? bounds.minX : bounds.midX, y: bounds.midY),
            anchor: leading ? .leading : .center,
            proposal: ProposedViewSize(width: bounds.width, height: used.height)
        )
    }
}

/// An empty date frame: the empty calendar, and a coming event that has no date yet.
struct ClubDatesFrame: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 28, style: .continuous)
            .strokeBorder(CheinPaper.ink3.opacity(0.6), style: StrokeStyle(lineWidth: 2, dash: [7, 6]))
            .frame(maxWidth: .infinity)
            .frame(height: 222)
            .accessibilityHidden(true)
    }
}

/// 还没有排期: one empty date frame and one line.
struct ClubDatesEmpty: View {
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ClubDatesFrame()
            Text(CheinCopy(zh: "暂无排期", en: "No events scheduled").text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinPaper.ink)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, 12)
        .accessibilityElement(children: .combine)
    }
}

/// The club's name and picture on top; opens the club.
struct ClubDatesClubButton: View {
    let club: L08MeetClub
    let action: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                L08Face(path: club.logo, side: 26)
                Text(club.name.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink)
            }
            .frame(minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L08PressStyle())
        .accessibilityLabel(Text(CheinCopy(zh: "打开\(club.name.zh)", en: "Open \(club.name.en)").text(lang)))
    }
}

/// 加到日历: the coming events, ticked; one button 加 N 场 hands them to the system calendar. No feed exists, so the
/// sheet never says 订阅 and never claims the events are in the calendar: the system's own screen does that.
struct ClubDatesAddSheet: View {
    let items: [ClubDatesItem]
    @Binding var picks: Set<String>
    let onClose: () -> Void
    let onAdd: ([ClubDatesItem]) -> Void

    @Environment(\.cheinLang) private var lang

    var body: some View {
        NavigationStack {
            List {
                ForEach(items.filter { !$0.cancelled && !$0.unpublished }) { item in
                    row(item)
                        .listRowBackground(CheinPaper.card)
                }
            }
            .scrollContentBackground(.hidden)
            .background(CheinPaper.ground.ignoresSafeArea())
            .navigationTitle(CheinCopy(zh: "添加到日历", en: "Add to Calendar").text(lang))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar { L08MeetClose(lang: lang, action: onClose) }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                Button(ClubDatesRules.addTitle(picks.count).text(lang)) {
                    onAdd(items.filter { picks.contains($0.id) && ClubDatesRules.canAdd($0) })
                }
                .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
                .disabled(picks.isEmpty)
                .padding(.horizontal, CheinSpace.side)
                .padding(.vertical, 10)
                .cheinBottomFade(overlapping: 10)
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(CheinPaper.ground)
        .cheinHaptic(.selection, trigger: picks)
    }

    @ViewBuilder private func row(_ item: ClubDatesItem) -> some View {
        let digits = ClubDatesRules.day(item)
        if ClubDatesRules.canAdd(item) {
            let on = picks.contains(item.id)
            Button {
                if on { picks.remove(item.id) } else { picks.insert(item.id) }
            } label: {
                HStack(spacing: 13) {
                    Text(digits)
                        .font(.chein(.title1, weight: .bold).width(.compressed))
                        .monospacedDigit()
                        .fixedSize()
                        .frame(minWidth: 40)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.event.title.text(lang))
                            .font(.chein(.body, weight: .semibold))
                        Text(sub(item))
                            .font(.chein(.footnote))
                            .monospacedDigit()
                            .foregroundStyle(CheinPaper.ink2)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: on ? "checkmark.circle.fill" : "circle")
                        .font(.chein(.title2))
                        .foregroundStyle(on ? CheinPaper.ink : CheinPaper.ink3)
                        .accessibilityHidden(true)
                }
                .foregroundStyle(CheinPaper.ink)
                .frame(minHeight: 52)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(on ? [.isSelected] : [])
        } else {
            HStack(spacing: 13) {
                Text(digits)
                    .font(.chein(.title1, weight: .bold).width(.compressed))
                    .monospacedDigit()
                    .fixedSize()
                    .frame(minWidth: 40)
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.event.title.text(lang))
                        .font(.chein(.body, weight: .semibold))
                    Text(ClubDatesRules.notSet.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinPaper.ink3)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .foregroundStyle(CheinPaper.ink3)
            .frame(minHeight: 52)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(ClubDatesRules.cannotAddLabel(item).text(lang)))
        }
    }

    private func sub(_ item: ClubDatesItem) -> String {
        guard let start = item.event.start else { return ClubDatesRules.notSet.text(lang) }
        return ClubDatesRules.copy(start, zh: "M月 EEE HH:mm", en: "MMM, EEE HH:mm", zone: item.zone).text(lang)
    }
}

#if DEBUG
/// Review host and #Preview only: the drawing's events (names, numbers and dates are samples).
enum ClubDatesFixture {
    static let now: Date = L08MeetDate.parse("2026-12-22 09:41") ?? Date()

    private static func event(_ id: String, _ zh: String, _ en: String, cover: String, start: String?,
                              place: String, placeEN: String, reply: L08MeetEvent.Reply?, ended: Bool = false) -> L08MeetEvent {
        let date = start.flatMap(L08MeetDate.parse)
        return L08MeetEvent(
            id: id, title: CheinCopy(zh: zh, en: en), cover: cover,
            month: date.map { L08MeetDate.string($0, "MM", .zh) } ?? "",
            day: date.map { L08MeetDate.string($0, "dd", .zh) } ?? "",
            dateLine: date.map { L08MeetDate.copy($0, zh: "M月d日 EEE", en: "EEE, MMM d") } ?? CheinCopy(zh: "", en: ""),
            timeLine: date.map { L08MeetDate.copy($0, zh: "HH:mm", en: "HH:mm") } ?? CheinCopy(zh: "", en: ""),
            rowLine: CheinCopy(zh: place, en: placeEN),
            place: CheinCopy(zh: place, en: placeEN), address: CheinCopy(zh: "", en: ""),
            going: nil, cap: nil, ended: ended, reply: reply, start: date, end: date?.addingTimeInterval(2 * 3600),
            topicState: ended ? "club-ended" : "club-session"
        )
    }

    /// The sample events are set in Shanghai, as an event the server sends with "Asia/Shanghai".
    private static func pinned(_ items: [ClubDatesItem]) -> [ClubDatesItem] {
        items.map { item in
            var value = item
            value.timeZone = ClubDatesRules.legacyZone
            return value
        }
    }

    static let upcoming: [ClubDatesItem] = pinned([
        ClubDatesItem(event: event("e1", "外滩夜行", "Bund night walk", cover: "fe-night.jpg", start: "2026-12-25 19:30",
                                   place: "外白渡桥北堍", placeEN: "North end of Garden Bridge", reply: .going)),
        ClubDatesItem(event: event("e2", "苏州河胶片散步", "Suzhou Creek film walk", cover: "city-camera.jpg", start: "2026-12-27 14:00",
                                   place: "四行仓库", placeEN: "Sihang Warehouse", reply: nil)),
        // Two events on one day: each keeps its own title under its own number.
        ClubDatesItem(event: event("e6", "河边夜宵", "Late snack by the river", cover: "flavor-tour.jpg", start: "2026-12-27 21:00",
                                   place: "乍浦路桥", placeEN: "Zhapu Rd Bridge", reply: .going)),
        ClubDatesItem(event: event("e3", "弄堂里吃早饭", "Breakfast in the lanes", cover: "shanghai-slice.jpg", start: "2027-01-09 08:30",
                                   place: "建国西路", placeEN: "West Jianguo Rd", reply: nil)),
        ClubDatesItem(event: event("e5", "北外滩夜跑", "North Bund night run", cover: "treasure-hunter.jpg", start: "2027-01-23 19:00",
                                   place: "北外滩滨江", placeEN: "North Bund riverside", reply: nil), cancelled: true),
        ClubDatesItem(event: event("e4", "老城厢灯会", "Old town lanterns", cover: "", start: nil,
                                   place: "豫园九曲桥", placeEN: "Zigzag Bridge, Yuyuan", reply: nil))
    ])

    static let past: [ClubDatesItem] = pinned([
        ClubDatesItem(event: event("p1", "霓虹拾光", "Neon evening", cover: "club_apply_hero.jpg", start: "2026-12-18 19:30",
                                   place: "", placeEN: "", reply: nil, ended: true), attended: true),
        ClubDatesItem(event: event("p2", "新天地夜走", "Xintiandi night walk", cover: "city-camera.jpg", start: "2026-12-12 19:30",
                                   place: "", placeEN: "", reply: nil, ended: true), attended: true),
        ClubDatesItem(event: event("p3", "第一碗汤包", "First soup dumplings", cover: "flavor-tour.jpg", start: "2026-12-05 10:00",
                                   place: "", placeEN: "", reply: nil, ended: true), attended: nil),
        ClubDatesItem(event: event("p4", "老仓库夜游", "Old warehouse night", cover: "shanghai-slice.jpg", start: "2026-11-28 19:30",
                                   place: "", placeEN: "", reply: nil, ended: true), attended: true),
        ClubDatesItem(event: event("p5", "第一次见面", "First meetup", cover: "fe-night.jpg", start: "2026-11-20 19:30",
                                   place: "", placeEN: "", reply: nil, ended: true), attended: true)
    ])
}
#endif
