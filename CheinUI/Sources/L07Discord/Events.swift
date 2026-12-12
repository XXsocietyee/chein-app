import SwiftUI
import CheinDesign

struct DiscordEventsPage: View {
    let state: String
    let showsBack: Bool

    @EnvironmentObject private var session: DiscordSession
    @Environment(\.cheinLang) private var lang

    var body: some View {
        ScrollView {
            if state == "loading" || state == "calendar" {
                DiscordSkeleton()
            } else if state == "empty" || session.events.isEmpty {
                DiscordEmpty(
                    symbol: "calendar",
                    title: CheinCopy(zh: "还没有活动", en: "No events yet"),
                    detail: CheinCopy(zh: "创建一个活动，成员可以标记感兴趣并收到开始提醒", en: "Create an event. Members can mark interest and get a reminder when it starts."),
                    actionTitle: CheinCopy(zh: "创建活动", en: "Create event")
                ) {
                    session.openEventCreate(day: nil)
                }
            } else {
                populated
            }
        }
        .discordChrome(title: CheinCopy(zh: "活动", en: "Events").text(lang), showsBack: showsBack)
        .toolbar { toolbar }
        .onAppear {
            if state == "calendar" { session.openCalendarIfNeeded() }
        }
    }

    private var populated: some View {
        let events = session.events
        let today = events.filter(\.live)
        let later = events.filter { !$0.live }
        return VStack(alignment: .leading, spacing: 0) {
            DiscordSubtitle(copy: CheinCopy(
                zh: "\(DiscordData.server.zh) · \(events.count) 个活动",
                en: "\(DiscordData.server.en) · \(events.count) events"
            ))
            if let invite = session.inviteTarget {
                DiscordInviteCard(event: invite, startsOpen: false)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinSpace.cardGap)
            }
            if !today.isEmpty {
                DiscordSectionTitle(copy: CheinCopy(zh: "今天", en: "Today"))
                ForEach(today) { event in
                    DiscordEventCard(event: event)
                }
            }
            DiscordSectionTitle(copy: CheinCopy(zh: "即将举行", en: "Upcoming"))
            ForEach(later) { event in
                DiscordEventCard(event: event)
            }
            DiscordWideButton(
                title: CheinCopy(zh: "在日历中查看", en: "View in Calendar"),
                symbol: "calendar",
                kind: .secondary
            ) {
                session.open("dc-calendar")
            }
            .padding(CheinSpace.side)
        }
        .padding(.bottom, CheinSpace.sectionTop)
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: DiscordBar.trailing) {
            HStack(spacing: 0) {
                DiscordIconButton(systemName: "calendar", label: CheinCopy(zh: "日历", en: "Calendar")) {
                    session.open("dc-calendar")
                }
                DiscordIconButton(systemName: "plus", label: CheinCopy(zh: "创建活动", en: "Create event")) {
                    session.openEventCreate(day: nil)
                }
            }
        }
    }
}

struct DiscordEventPage: View {
    let state: String
    let showsBack: Bool

    @EnvironmentObject private var session: DiscordSession
    @Environment(\.cheinLang) private var lang

    private var event: DiscordEvent? { session.event(session.selectedEvent) }
    private var past: Bool { state == "past" }

    var body: some View {
        ScrollView {
            if let event {
                detail(event)
            } else {
                DiscordEmpty(symbol: "calendar", title: CheinCopy(zh: "活动不存在", en: "This event isn't here"))
            }
        }
        .safeAreaInset(edge: .bottom) {
            bottom(event)
        }
        .discordChrome(
            title: CheinCopy(zh: "活动详情", en: "Event details").text(lang),
            large: false,
            showsBack: showsBack,
            heroBack: true
        )
        .toolbar { toolbar }
        .onAppear {
            if state == "interested", let event {
                session.interestOn.insert(event.id)
                session.seededInterest.insert(event.id)
            }
            if !past, let event {
                session.inviteExpanded.insert(event.id)
            }
        }
    }

    @ViewBuilder
    private func bottom(_ event: DiscordEvent?) -> some View {
        Group {
            if let event {
                if past {
                    DiscordWideButton(title: CheinCopy(zh: "查看即将举行的活动", en: "View upcoming events"), kind: .secondary) {
                        session.open("dc-events")
                    }
                } else {
                    let on = session.interestOn.contains(event.id)
                    DiscordWideButton(
                        title: on ? CheinCopy(zh: "已感兴趣", en: "Interested ✓") : CheinCopy(zh: "感兴趣", en: "Interested"),
                        symbol: on ? "checkmark" : "bell",
                        kind: on ? .secondary : .primary
                    ) {
                        session.toggleInterest(event.id, detail: true)
                    }
                }
            }
        }
        .padding(CheinSpace.side)
        .background(CheinColor.ground)
    }

    private func detail(_ event: DiscordEvent) -> some View {
        let count = session.interestedCount(event)
        let on = session.interestOn.contains(event.id)
        return VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .bottomLeading) {
                LinearGradient(colors: [discordTint(event.tint), CheinColor.ground], startPoint: .top, endPoint: .bottom)
                    .frame(height: DiscordMeasure.hero)
                    .clipShape(CheinRadius.continuous(CheinRadius.card))
                VStack(alignment: .leading, spacing: CheinRadius.s) {
                    DiscordStatusChip(
                        title: past
                            ? CheinCopy(zh: "已结束", en: "Ended")
                            : (event.live ? CheinCopy(zh: "今天", en: "Today") : CheinCopy(zh: "即将举行", en: "Upcoming")),
                        live: !past
                    )
                    DiscordText(copy: event.title, style: .title2, weight: .bold)
                    DiscordText(
                        copy: CheinCopy(
                            zh: "\(DiscordData.server.zh) · 由 \(DiscordData.host.zh) 发起",
                            en: "\(DiscordData.server.en) · hosted by \(DiscordData.host.en)"
                        ),
                        style: .subhead,
                        color: CheinColor.textSecondary
                    )
                }
                .padding(CheinSpace.side)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side)

            DiscordGroup {
                DiscordRow(
                    title: DiscordCalendar.decemberLabel(day: event.day),
                    subtitle: CheinCopy(zh: event.time, en: event.time),
                    symbol: "calendar"
                )
                DiscordHairline()
                DiscordRow(
                    title: event.place,
                    subtitle: event.voice
                        ? CheinCopy(zh: "语音频道", en: "Voice channel")
                        : CheinCopy(zh: "点击查看地图", en: "Tap to view map"),
                    symbol: event.voice ? "speaker.wave.2" : "mappin",
                    chevron: true
                ) {
                    session.show(event.voice
                        ? CheinCopy(zh: "已加入语音频道", en: "Joined voice channel")
                        : CheinCopy(zh: "打开地图导航", en: "Open map navigation"))
                }
                if event.series.count > 1 {
                    DiscordHairline()
                    DiscordRow(
                        title: CheinCopy(zh: "每周重复", en: "Repeats weekly"),
                        subtitle: seriesCopy(event),
                        symbol: "repeat"
                    )
                }
            }

            if !past {
                DiscordInviteCard(event: event, startsOpen: true)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinSpace.cardGap)
            }

            DiscordSectionTitle(copy: CheinCopy(zh: "活动介绍", en: "Event description"))
            DiscordText(copy: event.about, style: .body, color: CheinColor.textSecondary)
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinRadius.s)

            DiscordSectionTitle(copy: CheinCopy(zh: "\(count) 人感兴趣", en: "\(count) interested"))
            HStack(spacing: CheinRadius.s) {
                HStack(spacing: -CheinRadius.s) {
                    ForEach(DiscordData.people.prefix(4)) { person in
                        DiscordAvatar(letter: person.letter, tint: person.tint, size: DiscordMeasure.avatar)
                            .overlay(Circle().strokeBorder(CheinColor.surface))
                    }
                }
                DiscordText(
                    copy: CheinCopy(zh: "阿柚、林野 等", en: "Ayou, Lin Ye, and others"),
                    style: .subhead,
                    color: CheinColor.textSecondary
                )
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.s)

            if let page = event.detailPage {
                DiscordWideButton(
                    title: CheinCopy(zh: "查看报名详情", en: "View sign-up details"),
                    symbol: "chevron.right",
                    kind: .secondary
                ) {
                    session.open(page)
                }
                .padding(CheinSpace.side)
            }

            Color.clear.frame(height: on ? CheinSpace.sectionTop : CheinSpace.sectionTop)
        }
    }

    private func seriesCopy(_ event: DiscordEvent) -> CheinCopy {
        let zh = event.series.map { "\($0)日" }.joined(separator: " · ")
        let en = event.series.map { "Dec \($0)" }.joined(separator: " · ")
        return CheinCopy(zh: zh, en: en)
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: DiscordBar.trailing) {
            HStack(spacing: 0) {
                DiscordIconButton(systemName: "square.and.arrow.up", label: CheinCopy(zh: "分享", en: "Share")) {
                    session.sheet = .share
                }
                DiscordIconButton(systemName: "ellipsis", label: CheinCopy(zh: "更多", en: "More")) {
                    session.sheet = .eventMenu
                }
            }
        }
    }
}

struct DiscordEventMenuSheet: View {
    @EnvironmentObject private var session: DiscordSession
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        DiscordSheetFrame(title: CheinCopy(zh: "更多", en: "More"), full: false) {
            VStack(spacing: 0) {
                menuRow(CheinCopy(zh: "编辑活动", en: "Edit event"), symbol: "pencil") {
                    session.show(CheinCopy(zh: "打开编辑", en: "Open editor"))
                    dismiss()
                }
                DiscordHairline()
                menuRow(CheinCopy(zh: "复制活动链接", en: "Copy event link"), symbol: "link") {
                    session.show(CheinCopy(zh: "已复制链接", en: "Link copied"))
                    dismiss()
                }
                DiscordHairline()
                menuRow(CheinCopy(zh: "取消本次活动", en: "Cancel this event"), symbol: "xmark", destructive: true) {
                    dismiss()
                    session.dialog = DiscordDialog(
                        title: CheinCopy(zh: "取消本次活动？", en: "Cancel this event?"),
                        message: CheinCopy(zh: "已感兴趣的成员会收到通知。", en: "Members who marked interest will be notified."),
                        confirm: CheinCopy(zh: "取消活动", en: "Cancel event"),
                        destructive: true,
                        action: .cancelEvent
                    )
                }
            }
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .padding(CheinSpace.side)
        }
    }

    private func menuRow(_ title: CheinCopy, symbol: String, destructive: Bool = false, action: @escaping () -> Void) -> some View {
        DiscordRow(title: title, symbol: symbol, destructive: destructive, action: action)
    }
}

struct DiscordInviteCard: View {
    let event: DiscordEvent
    let startsOpen: Bool

    @EnvironmentObject private var session: DiscordSession

    private var open: Bool { session.inviteExpanded.contains(event.id) }
    private var accepted: Bool { session.accepted.contains(event.id) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                if session.inviteExpanded.contains(event.id) {
                    session.inviteExpanded.remove(event.id)
                } else {
                    session.inviteExpanded.insert(event.id)
                }
            } label: {
                HStack(spacing: CheinRadius.s) {
                    Image(systemName: "calendar")
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.primaryText)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .background(CheinColor.primaryFill, in: Circle())
                    VStack(alignment: .leading, spacing: CheinRadius.xs) {
                        DiscordText(copy: CheinCopy(zh: "活动邀请", en: "Event invite"), style: .subhead, weight: .semibold)
                        DiscordText(
                            copy: CheinCopy(
                                zh: "\(DiscordData.host.zh) 邀请你参加「\(event.title.zh)」",
                                en: "\(DiscordData.host.en) invited you to “\(event.title.en)”"
                            ),
                            style: .footnote,
                            color: CheinColor.textSecondary
                        )
                    }
                    Spacer(minLength: CheinRadius.s)
                    Image(systemName: "chevron.down")
                        .font(.chein(.footnote, weight: .bold))
                        .foregroundStyle(CheinColor.textSecondary)
                        .rotationEffect(.degrees(open ? 180 : 0))
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                }
                .padding(CheinRadius.s)
                .contentShape(Rectangle())
            }
            .buttonStyle(DiscordPress())

            if open {
                inviteBody
            }
        }
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .animation(CheinMotion.sheet, value: open)
        .animation(CheinMotion.pop, value: accepted)
        .onAppear {
            if startsOpen { session.inviteExpanded.insert(event.id) }
        }
    }

    private var inviteBody: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            ZStack {
                LinearGradient(colors: [CheinColor.accent, CheinColor.success], startPoint: .topLeading, endPoint: .bottomTrailing)
                    .clipShape(CheinRadius.continuous(CheinRadius.m))
                pin(CheinCopy(zh: "7 分钟", en: "7 min"), person: DiscordData.people[1], alignment: .topLeading)
                pin(CheinCopy(zh: "3 分钟", en: "3 min"), person: DiscordData.people[2], alignment: .top)
                pin(CheinCopy(zh: "15 分钟", en: "15 min"), person: DiscordData.people[0], alignment: .bottomTrailing)
                Image(systemName: "flag")
                    .font(.chein(.footnote, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: DiscordMeasure.radio, height: DiscordMeasure.radio)
                    .background(CheinColor.ground, in: Circle())
                    .overlay(Circle().strokeBorder(CheinColor.textPrimary))
            }
            .frame(height: DiscordMeasure.cover)
            .padding(.horizontal, CheinRadius.s)

            DiscordText(copy: event.title, style: .body, weight: .bold)
                .padding(.horizontal, CheinSpace.side)
            DiscordText(copy: event.about, style: .footnote, color: CheinColor.textSecondary)
                .padding(.horizontal, CheinSpace.side)

            ViewThatFits(in: .horizontal) {
                tagRow
                VStack(alignment: .leading, spacing: CheinRadius.s) { tagRow }
            }
            .padding(.horizontal, CheinSpace.side)

            Button {
                session.acceptInvite(event.id)
            } label: {
                Group {
                    if accepted {
                        Image(systemName: "checkmark")
                            .font(.chein(.body, weight: .bold))
                    } else {
                        DiscordText(copy: CheinCopy(zh: "接受邀请", en: "Accept invitation"), style: .body, weight: .semibold, color: CheinColor.primaryText)
                    }
                }
                .foregroundStyle(CheinColor.primaryText)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .background(CheinColor.primaryFill, in: Capsule())
            }
            .buttonStyle(DiscordPress())
            .disabled(accepted)
            .padding(CheinSpace.side)
            .cheinHaptic(.success, trigger: accepted)
        }
    }

    private var tagRow: some View {
        HStack(spacing: CheinRadius.s) {
            tag(CheinCopy(zh: "12/\(event.day) \(event.startTime)", en: "Dec \(event.day) \(event.startTime)"), symbol: "clock", color: CheinColor.warning)
            tag(event.voice ? CheinCopy(zh: "语音", en: "Voice") : CheinCopy(zh: "线下", en: "In person"), symbol: event.voice ? "speaker.wave.2" : "mappin", color: CheinColor.accent)
            tag(CheinCopy(zh: "外滩夜行", en: "Bund"), symbol: "sparkles", color: CheinColor.success)
        }
    }

    private func tag(_ title: CheinCopy, symbol: String, color: Color) -> some View {
        HStack(spacing: CheinRadius.xs) {
            Image(systemName: symbol)
                .font(.chein(.caption, weight: .bold))
            DiscordText(copy: title, style: .caption, weight: .semibold, color: color)
        }
        .foregroundStyle(color)
        .padding(.horizontal, CheinRadius.s)
        .frame(minHeight: CheinSpace.titleToContent)
        .background(CheinColor.secondaryFill, in: Capsule())
    }

    private func pin(_ eta: CheinCopy, person: DiscordPerson, alignment: Alignment) -> some View {
        VStack(spacing: CheinRadius.xs) {
            DiscordAvatar(letter: person.letter, tint: person.tint)
                .overlay(Circle().strokeBorder(CheinColor.textPrimary))
            DiscordText(copy: eta, style: .caption, weight: .bold, color: CheinColor.textPrimary)
                .padding(.horizontal, CheinRadius.s)
                .background(CheinColor.ground, in: Capsule())
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: alignment)
        .padding(CheinSpace.side)
    }
}

struct DiscordEventCard: View {
    let event: DiscordEvent

    @EnvironmentObject private var session: DiscordSession

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                session.openEvent(event.id)
            } label: {
                VStack(alignment: .leading, spacing: CheinRadius.s) {
                    ZStack(alignment: .topLeading) {
                        LinearGradient(colors: [discordTint(event.tint), CheinColor.ground], startPoint: .top, endPoint: .bottom)
                        HStack {
                            HStack(spacing: CheinRadius.xs) {
                                Image(systemName: "calendar")
                                    .font(.chein(.caption, weight: .bold))
                                DiscordText(
                                    copy: CheinCopy(
                                        zh: "\(DiscordCalendar.decemberLabel(day: event.day).zh) · \(event.startTime)",
                                        en: "\(DiscordCalendar.decemberLabel(day: event.day).en) · \(event.startTime)"
                                    ),
                                    style: .caption,
                                    weight: .semibold
                                )
                            }
                            .padding(.horizontal, CheinRadius.s)
                            .frame(minHeight: CheinSpace.titleToContent)
                            .background(.ultraThinMaterial, in: Capsule())
                            Spacer(minLength: CheinRadius.s)
                            if event.live {
                                DiscordText(copy: CheinCopy(zh: "今天", en: "Today"), style: .caption, weight: .bold, color: CheinColor.primaryText)
                                    .padding(.horizontal, CheinRadius.s)
                                    .frame(minHeight: CheinSpace.titleToContent)
                                    .background(CheinColor.success, in: Capsule())
                            }
                        }
                        .padding(CheinRadius.s)
                    }
                    .frame(height: DiscordMeasure.cover)
                    .clipShape(CheinRadius.continuous(CheinRadius.m))

                    DiscordText(copy: event.title, style: .body, weight: .bold)
                    HStack(spacing: CheinRadius.xs) {
                        Image(systemName: event.voice ? "speaker.wave.2" : "mappin")
                            .font(.chein(.caption, weight: .semibold))
                            .foregroundStyle(CheinColor.textTertiary)
                        DiscordText(copy: event.place, style: .footnote, color: CheinColor.textSecondary)
                    }
                    DiscordText(copy: event.about, style: .footnote, color: CheinColor.textSecondary)
                }
                .padding(CheinSpace.side)
                .contentShape(Rectangle())
            }
            .buttonStyle(DiscordPress())

            if event.series.count > 1 {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: CheinRadius.s) {
                        Image(systemName: "repeat")
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(CheinColor.textSecondary)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        ForEach(event.series, id: \.self) { day in
                            let skipped = event.skipped.contains(day)
                            Text(seriesDay(day))
                                .font(.chein(.footnote, weight: .semibold))
                                .foregroundStyle(skipped ? CheinColor.destructive : CheinColor.textSecondary)
                                .strikethrough(skipped, color: CheinColor.destructive)
                                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                                .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                }
            }

            HStack(spacing: CheinRadius.s) {
                HStack(spacing: -CheinRadius.xs) {
                    ForEach(DiscordData.people.prefix(3)) { person in
                        DiscordAvatar(letter: person.letter, tint: person.tint)
                            .overlay(Circle().strokeBorder(CheinColor.surface))
                    }
                }
                DiscordText(
                    copy: CheinCopy(
                        zh: "\(session.interestedCount(event)) 人感兴趣",
                        en: "\(session.interestedCount(event)) interested"
                    ),
                    style: .footnote,
                    color: CheinColor.textSecondary
                )
                Spacer(minLength: CheinRadius.s)
                let on = session.interestOn.contains(event.id)
                DiscordPill(
                    title: on ? CheinCopy(zh: "已感兴趣", en: "Interested ✓") : CheinCopy(zh: "感兴趣", en: "Interested"),
                    symbol: on ? "checkmark" : "bell",
                    kind: on ? .primary : .secondary
                ) {
                    session.toggleInterest(event.id, detail: false)
                }
                DiscordIconButton(systemName: "square.and.arrow.up", label: CheinCopy(zh: "分享", en: "Share")) {
                    session.sheet = .share
                }
                .background(CheinColor.secondaryFill, in: Circle())
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.side)
        }
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.cardGap)
    }

    @Environment(\.cheinLang) private var lang

    private func seriesDay(_ day: Int) -> String {
        lang == .en ? "Dec \(day)" : "\(day)日"
    }
}

struct DiscordCalendarPage: View {
    let state: String
    let showsBack: Bool

    @EnvironmentObject private var session: DiscordSession
    @Environment(\.cheinLang) private var lang

    var body: some View {
        let source = state == "empty" ? [] : session.events
        let month = DiscordCalendar.page(offset: session.monthOffset, events: source, showEvents: state != "empty")
        let listed = DiscordCalendar.events(on: session.selectedDay, from: source)
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                DiscordSubtitle(copy: DiscordData.server)
                calendar(month)
                DiscordText(
                    copy: DiscordCalendar.decemberLabel(day: session.selectedDay),
                    style: .body,
                    weight: .bold,
                    color: CheinColor.textSecondary
                )
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.cardGap)
                if listed.isEmpty {
                    VStack(alignment: .leading, spacing: CheinSpace.side) {
                        DiscordText(copy: CheinCopy(zh: "这天没有活动", en: "No events this day"), style: .body, weight: .semibold)
                        CheinButton(CheinCopy(zh: "在这天创建活动", en: "Create an event on this day").text(lang)) {
                            session.openEventCreate(day: session.selectedDay)
                        }
                    }
                    .padding(CheinSpace.side)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinRadius.s)
                } else {
                    ForEach(listed) { event in
                        DiscordEventCard(event: event)
                    }
                }
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .discordChrome(title: CheinCopy(zh: "日历", en: "Calendar").text(lang), showsBack: showsBack)
        .toolbar {
            ToolbarItem(placement: DiscordBar.trailing) {
                DiscordIconButton(systemName: "plus", label: CheinCopy(zh: "创建活动", en: "Create event")) {
                    session.openEventCreate(day: session.selectedDay)
                }
            }
        }
    }

    private func calendar(_ month: DiscordCalendar.Page) -> some View {
        VStack(spacing: CheinRadius.s) {
            HStack {
                DiscordIconButton(systemName: "chevron.left", label: CheinCopy(zh: "上个月", en: "Last month")) {
                    session.shiftMonth(-1)
                }
                Spacer(minLength: CheinRadius.s)
                DiscordText(copy: month.title, style: .body, weight: .bold, alignment: .center)
                Spacer(minLength: CheinRadius.s)
                DiscordIconButton(systemName: "chevron.right", label: CheinCopy(zh: "下个月", en: "Next month")) {
                    session.shiftMonth(1)
                }
            }
            let symbols = lang == .en
                ? ["S", "M", "T", "W", "T", "F", "S"]
                : ["日", "一", "二", "三", "四", "五", "六"]
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 7), spacing: CheinRadius.xs) {
                ForEach(symbols.indices, id: \.self) { index in
                    Text(symbols[index])
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(CheinColor.textTertiary)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.titleToContent)
                }
                ForEach(month.cells) { cell in
                    dayButton(cell)
                }
            }
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.cardGap)
        .animation(CheinMotion.push, value: session.monthOffset)
        .cheinHaptic(.selection, trigger: session.selectedDay)
    }

    private func dayButton(_ cell: DiscordCalendar.Day) -> some View {
        let selected = cell.inMonth && cell.day == session.selectedDay
        return Button {
            guard cell.inMonth else { return }
            session.selectedDay = cell.day
        } label: {
            VStack(spacing: CheinRadius.xs) {
                Text("\(cell.day)")
                    .font(.chein(.body, weight: selected || cell.isToday ? .bold : .medium))
                    .foregroundStyle(dayColor(cell, selected: selected))
                Circle()
                    .fill(selected ? CheinColor.textPrimary : CheinColor.accent)
                    .frame(width: CheinRadius.xs, height: CheinRadius.xs)
                    .opacity(cell.hasEvent ? 1 : 0)
            }
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            .background(selected ? CheinColor.accent : Color.clear, in: CheinRadius.continuous(CheinRadius.s))
        }
        .buttonStyle(DiscordPress())
        .disabled(!cell.inMonth)
        .accessibilityLabel(dayLabel(cell))
    }

    private func dayColor(_ cell: DiscordCalendar.Day, selected: Bool) -> Color {
        if !cell.inMonth { return CheinColor.textTertiary }
        if selected { return CheinColor.textPrimary }
        if cell.isToday { return CheinColor.accent }
        return CheinColor.textPrimary
    }

    private func dayLabel(_ cell: DiscordCalendar.Day) -> String {
        let base = DiscordCalendar.decemberLabel(day: cell.day).text(lang)
        if cell.hasEvent {
            return base + (lang == .en ? ", Has events" : "，有活动")
        }
        return base
    }
}

struct DiscordEventCreatePage: View {
    let state: String
    let showsBack: Bool

    @EnvironmentObject private var session: DiscordSession
    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss

    private var saving: Bool { state == "saving" }
    private var nameReady: Bool { !session.eventName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    private var missing: CheinCopy { CheinCopy(zh: "请填写活动名称", en: "Enter an event name") }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                DiscordSubtitle(copy: CheinCopy(
                    zh: "在 \(DiscordData.server.zh) 中",
                    en: "In \(DiscordData.server.en)"
                ))
                DiscordField(label: CheinCopy(zh: "活动地点", en: "Event location")) {
                    VStack(spacing: CheinRadius.s) {
                        DiscordChoice(
                            title: CheinCopy(zh: "语音频道", en: "Voice channel"),
                            detail: CheinCopy(zh: "在 #语音 里举行", en: "Hold it in #Voice"),
                            symbol: "speaker.wave.2",
                            selected: session.eventVoice
                        ) { session.eventVoice = true }
                        DiscordChoice(
                            title: CheinCopy(zh: "线下集合点", en: "In-person meetup"),
                            detail: CheinCopy(zh: "填写地址，成员可一键导航", en: "Add an address so members can get directions"),
                            symbol: "mappin",
                            selected: !session.eventVoice
                        ) { session.eventVoice = false }
                    }
                }
                DiscordField(
                    label: CheinCopy(zh: "活动名称", en: "Event name"),
                    error: session.eventNameError ? missing : nil,
                    counter: "\(session.eventName.count)/40"
                ) {
                    TextField(CheinCopy(zh: "例如：周五外滩夜行", en: "e.g. Friday Bund Night Walk").text(lang), text: session.binding(\.eventName))
                        .discordInput()
                        .onChange(of: session.eventName) { value in
                            if value.count > 40 { session.eventName = String(value.prefix(40)) }
                            if !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                session.eventNameError = false
                            }
                        }
                }
                DiscordField(label: CheinCopy(zh: "开始时间", en: "Start time")) {
                    HStack(spacing: CheinRadius.s) {
                        Text(CheinCopy(zh: "12月\(session.draftDay)日", en: "Dec \(session.draftDay)").text(lang))
                            .discordInput()
                        Text("19:30")
                            .discordInput()
                    }
                }
                DiscordField(label: CheinCopy(zh: "活动介绍", en: "Event description")) {
                    TextField(
                        CheinCopy(zh: "说说这次活动要做什么（选填）", en: "What will this event do? (optional)").text(lang),
                        text: session.binding(\.eventAbout),
                        axis: .vertical
                    )
                    .lineLimit(3...6)
                    .discordInput()
                }
                DiscordGroup {
                    DiscordRow(
                        title: CheinCopy(zh: "重复", en: "Repeat"),
                        value: DiscordData.repeats[session.eventRepeat].text(lang),
                        symbol: "repeat",
                        chevron: true
                    ) { session.sheet = .repeats }
                    DiscordHairline()
                    DiscordRow(
                        title: CheinCopy(zh: "开始前提醒成员", en: "Remind members before start"),
                        symbol: "bell",
                        toggle: session.binding(\.eventRemind)
                    )
                    DiscordHairline()
                    DiscordRow(
                        title: CheinCopy(zh: "同步发到 #活动通知", en: "Also post to #event-notices"),
                        symbol: "number",
                        toggle: session.binding(\.eventSync)
                    )
                }
                Color.clear.frame(height: CheinSpace.sectionTop)
            }
        }
        .safeAreaInset(edge: .bottom) {
            DiscordPrimaryBar(title: CheinCopy(zh: "创建活动", en: "Create event"), isComplete: nameReady, missing: missing, saving: saving, onIncomplete: { session.eventNameError = true }) {
                session.createEvent()
            }
            .padding(CheinSpace.side)
            .background(CheinColor.ground)
        }
        .discordChrome(title: CheinCopy(zh: "创建活动", en: "Create event").text(lang), showsBack: showsBack)
        .toolbar {
            ToolbarItem(placement: DiscordBar.trailing) {
                DiscordFormCheck(isComplete: nameReady && !saving, missing: missing) {
                    session.createEvent()
                }
            }
        }
    }
}

struct DiscordRepeatSheet: View {
    @EnvironmentObject private var session: DiscordSession

    var body: some View {
        DiscordSheetFrame(title: CheinCopy(zh: "重复", en: "Repeat"), full: false) {
            DiscordGroup {
                ForEach(DiscordData.repeats.indices, id: \.self) { index in
                    if index > 0 { DiscordHairline() }
                    DiscordRadioRow(title: DiscordData.repeats[index], selected: session.eventRepeat == index) {
                        session.chooseRepeat(index)
                    }
                }
            }
            .padding(.bottom, CheinSpace.side)
        }
    }
}
