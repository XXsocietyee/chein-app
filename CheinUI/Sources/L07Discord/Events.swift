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
                DiscordSkeleton(rows: 3, height: CheinSpace.rowHeight * 2 + CheinSpace.fieldHeight)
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
                en: "\(DiscordData.server.en) · \(events.count) \(events.count == 1 ? "event" : "events")"
            ))
            if let invite = session.inviteTarget {
                DiscordInviteCard(event: invite, startsOpen: false)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinRadius.m)
                    .padding(.bottom, CheinRadius.s)
            }
            if !today.isEmpty {
                DiscordEventHeading(copy: CheinCopy(zh: "今天", en: "Today"))
                ForEach(today) { event in
                    DiscordEventCard(event: event)
                }
            }
            DiscordEventHeading(copy: CheinCopy(zh: "即将举行", en: "Upcoming"))
            ForEach(later) { event in
                DiscordEventCard(event: event)
            }
            DiscordWideButton(
                title: CheinCopy(zh: "在日历中查看", en: "View in Calendar"),
                symbol: "calendar",
                kind: .secondary,
                hairline: true
            ) {
                session.open("dc-calendar")
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.s)
        }
        .padding(.bottom, CheinSpace.sectionTop)
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: DiscordBar.trailing) {
            HStack(spacing: CheinRadius.xs) {
                DiscordIconButton(systemName: "calendar", label: CheinCopy(zh: "日历", en: "Calendar"), plate: .glass) {
                    session.open("dc-calendar")
                }
                DiscordIconButton(systemName: "plus", label: CheinCopy(zh: "创建活动", en: "Create event"), plate: .glass) {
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
    @State private var heroPast = false

    private var event: DiscordEvent? { session.event(session.selectedEvent) }
    private var past: Bool { state == "past" }

    var body: some View {
        ScrollView {
            if let event {
                detail(event)
            } else {
                DiscordEmpty(symbol: "calendar", title: CheinCopy(zh: "活动不存在", en: "Event doesn't exist"))
                    .padding(.top, DiscordMeasure.heroUnderlap)
            }
        }
        .coordinateSpace(name: "dc-event")
        .onPreferenceChange(DiscordScrollOffset.self) { y in
            let past = y < -(CheinSpace.rowHeight * 3 + CheinRadius.m)
            if past != heroPast { heroPast = past }
        }
        .ignoresSafeArea(edges: .top)
        .safeAreaInset(edge: .bottom) { bottom(event) }
        .discordChrome(
            title: heroPast ? CheinCopy(zh: "活动详情", en: "Event details").text(lang) : " ",
            large: false,
            showsBack: showsBack,
            heroBack: false
        )
        .discordNavVisible(heroPast)
        .toolbar { toolbar }
        .onAppear {
            if state == "interested", let event {
                session.interestOn.insert(event.id)
                session.seededInterest.insert(event.id)
            }
        }
    }

    @ViewBuilder
    private func bottom(_ event: DiscordEvent?) -> some View {
        Group {
            if let event {
                if past {
                    DiscordWideButton(
                        title: CheinCopy(zh: "查看即将举行的活动", en: "View upcoming events"),
                        kind: .secondary,
                        hairline: true
                    ) {
                        session.open("dc-events")
                    }
                } else {
                    let on = session.interestOn.contains(event.id)
                    DiscordWideButton(
                        title: on ? CheinCopy(zh: "已感兴趣", en: "Interested ✓") : CheinCopy(zh: "感兴趣", en: "Interested"),
                        symbol: on ? "checkmark" : "bell",
                        kind: on ? .secondary : .primary,
                        haptic: .light
                    ) {
                        session.toggleInterest(event.id, detail: true)
                    }
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side)
        .padding(.bottom, CheinRadius.s)
        .background {
            LinearGradient(
                colors: [CheinColor.ground.opacity(0), CheinColor.ground],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea(edges: .bottom)
        }
    }

    private func detail(_ event: DiscordEvent) -> some View {
        let count = session.interestedCount(event)
        return VStack(alignment: .leading, spacing: 0) {
            Color.clear
                .frame(height: 0)
                .background {
                    GeometryReader { proxy in
                        Color.clear.preference(
                            key: DiscordScrollOffset.self,
                            value: proxy.frame(in: .named("dc-event")).minY
                        )
                    }
                }
            ZStack {
                discordTint(event.tint)
                LinearGradient(
                    colors: [CheinColor.ground.opacity(0.1), CheinColor.ground.opacity(0.95)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .frame(maxWidth: .infinity)
            .frame(height: DiscordMeasure.heroBleed)

            VStack(alignment: .leading, spacing: CheinRadius.s) {
                statusChip(past: past, live: event.live)
                DiscordText(copy: event.title, style: .title2, weight: .bold)
                DiscordText(
                    copy: CheinCopy(
                        zh: "\(DiscordData.server.zh) · 由 \(DiscordData.host.zh) 发起",
                        en: "\(DiscordData.server.en) · hosted by \(DiscordData.host.en)"
                    ),
                    style: .footnote,
                    color: CheinColor.textSecondary
                )
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinRadius.m)
            .offset(y: -CheinSpace.sectionTop * 3)
            .padding(.bottom, -CheinSpace.sectionTop * 3)

            DiscordGroup {
                DiscordRow(
                    title: DiscordCalendar.decemberLabel(day: event.day),
                    subtitle: CheinCopy(zh: event.time, en: event.time),
                    symbol: "calendar"
                )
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

            DiscordEventHeading(copy: CheinCopy(zh: "活动介绍", en: "Event description"))
            DiscordText(copy: event.about, style: .body, color: CheinColor.textSecondary)
                .padding(.horizontal, CheinSpace.side)

            DiscordEventHeading(copy: CheinCopy(
                zh: "\(count) 人感兴趣",
                en: "\(count) interested"
            ))
            HStack(spacing: CheinSpace.side) {
                HStack(spacing: -CheinRadius.xs) {
                    ForEach(DiscordData.people.prefix(4)) { person in
                        DiscordAvatar(letter: person.letter, tint: person.tint, size: DiscordMeasure.avatar)
                            .overlay(Circle().strokeBorder(CheinColor.surface, lineWidth: 2))
                    }
                }
                DiscordText(
                    copy: CheinCopy(zh: "阿柚、林野 等", en: "A-You, Lin Ye, and others"),
                    style: .footnote,
                    color: CheinColor.textSecondary
                )
            }
            .padding(.horizontal, CheinSpace.side)

            if let page = event.detailPage {
                DiscordWideButton(
                    title: CheinCopy(zh: "查看报名详情", en: "View sign-up details"),
                    symbol: "chevron.right",
                    symbolTrailing: true,
                    kind: .secondary,
                    hairline: true
                ) {
                    session.open(page)
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.side)
            }
        }
    }

    private func statusChip(past: Bool, live: Bool) -> some View {
        let title: CheinCopy = past
            ? CheinCopy(zh: "已结束", en: "Ended")
            : (live ? CheinCopy(zh: "今天", en: "Today") : CheinCopy(zh: "即将举行", en: "Upcoming"))
        let tint = past ? CheinColor.textPrimary : CheinColor.accent
        let wash = past ? CheinColor.textPrimary.opacity(0.12) : CheinColor.accent.opacity(0.18)
        return DiscordText(copy: title, style: .caption, weight: .medium, color: tint)
            .padding(.horizontal, CheinRadius.s)
            .padding(.vertical, CheinRadius.xs)
            .background(wash, in: Capsule())
    }

    private func seriesCopy(_ event: DiscordEvent) -> CheinCopy {
        let zh = event.series.map { "\($0)日" }.joined(separator: " · ")
        let en = event.series.map { "Dec \($0)" }.joined(separator: " · ")
        return CheinCopy(zh: zh, en: en)
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: DiscordBar.trailing) {
            HStack(spacing: CheinRadius.xs) {
                DiscordIconButton(systemName: "square.and.arrow.up", label: CheinCopy(zh: "分享", en: "Share"), plate: .glass) {
                    session.sheet = .share
                }
                DiscordIconButton(systemName: "ellipsis", label: CheinCopy(zh: "更多", en: "More"), plate: .glass) {
                    session.sheet = .eventMenu
                }
            }
        }
    }
}

struct DiscordDecisionOverlay: View {
    @EnvironmentObject private var session: DiscordSession
    @Environment(\.cheinLang) private var lang

    var body: some View {
        if session.sheet == .eventMenu || session.sheet == .repeats {
            ZStack(alignment: .bottom) {
                Button {
                    session.sheet = nil
                } label: {
                    CheinColor.settingsGround.opacity(0.72).ignoresSafeArea()
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(CheinCopy(zh: "取消", en: "Cancel").text(lang)))

                VStack(spacing: CheinRadius.s) {
                    Capsule()
                        .fill(CheinColor.textTertiary)
                        .frame(width: CheinSpace.titleToContent + CheinSpace.side, height: CheinRadius.xs)
                    if session.sheet == .repeats {
                        DiscordText(copy: CheinCopy(zh: "重复", en: "Repeat"), style: .title3, weight: .bold, alignment: .center)
                            .frame(maxWidth: .infinity)
                        ForEach(DiscordData.repeats.indices, id: \.self) { index in
                            DiscordDecisionButton(title: DiscordData.repeats[index]) {
                                session.chooseRepeat(index)
                            }
                        }
                    } else {
                        DiscordDecisionButton(title: CheinCopy(zh: "编辑活动", en: "Edit event")) {
                            session.show(CheinCopy(zh: "打开编辑", en: "Open editor"))
                            session.sheet = nil
                        }
                        DiscordDecisionButton(title: CheinCopy(zh: "复制活动链接", en: "Copy event link")) {
                            session.show(CheinCopy(zh: "已复制", en: "Copied"))
                            session.sheet = nil
                        }
                        DiscordDecisionButton(title: CheinCopy(zh: "取消本次活动", en: "Cancel this event"), role: .destructive) {
                            session.sheet = nil
                            session.dialog = DiscordDialog(
                                title: CheinCopy(zh: "取消本次活动？", en: "Cancel this event?"),
                                message: CheinCopy(zh: "已感兴趣的成员会收到通知。", en: "Members who marked interest will be notified."),
                                confirm: CheinCopy(zh: "取消活动", en: "Cancel event"),
                                destructive: true,
                                action: .cancelEvent
                            )
                        }
                    }
                    DiscordDecisionButton(title: CheinCopy(zh: "取消", en: "Cancel"), role: .cancel) {
                        session.sheet = nil
                    }
                }
                .padding(CheinSpace.side)
                .frame(maxWidth: .infinity)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.sheet))
                .padding(.horizontal, CheinRadius.s)
                .padding(.bottom, CheinSpace.side)
            }
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }
}

private struct DiscordDecisionButton: View {
    let title: CheinCopy
    var role: Role = .regular
    let action: () -> Void

    enum Role { case regular, destructive, cancel }

    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Text(title.text(lang))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                .padding(.horizontal, CheinSpace.side)
                .background(fill, in: Capsule())
        }
        .buttonStyle(DiscordPress())
        .cheinHaptic(role == .destructive ? .warning : .selection, trigger: taps)
    }

    private var ink: Color {
        switch role {
        case .regular: CheinColor.textPrimary
        case .destructive: CheinColor.destructive
        case .cancel: CheinColor.textSecondary
        }
    }

    private var fill: Color {
        switch role {
        case .regular, .destructive: CheinColor.secondaryFill
        case .cancel: CheinColor.textPrimary.opacity(0.07)
        }
    }
}

struct DiscordInviteCard: View {
    let event: DiscordEvent
    @State private var open: Bool
    @State private var pulse = false
    @State private var burst = 0

    @EnvironmentObject private var session: DiscordSession

    init(event: DiscordEvent, startsOpen: Bool) {
        self.event = event
        _open = State(initialValue: startsOpen)
    }

    private var accepted: Bool { session.accepted.contains(event.id) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                open.toggle()
            } label: {
                HStack(spacing: CheinRadius.s) {
                    Image(systemName: "calendar")
                        .font(.chein(.footnote, weight: .bold))
                        .foregroundStyle(CheinColor.primaryText)
                        .frame(width: CheinSpace.sectionTop, height: CheinSpace.sectionTop)
                        .background(CheinColor.primaryFill, in: Circle())
                    VStack(alignment: .leading, spacing: CheinRadius.xs) {
                        DiscordText(copy: CheinCopy(zh: "活动邀请", en: "Event invite"), style: .footnote, weight: .semibold)
                        DiscordText(
                            copy: CheinCopy(
                                zh: "\(DiscordData.host.zh) 邀请你参加「\(event.title.zh)」",
                                en: "\(DiscordData.host.en) invited you to “\(event.title.en)”"
                            ),
                            style: .caption,
                            color: CheinColor.textTertiary
                        )
                    }
                    Spacer(minLength: CheinRadius.s)
                    Image(systemName: "chevron.down")
                        .font(.chein(.caption, weight: .bold))
                        .foregroundStyle(CheinColor.textSecondary)
                        .rotationEffect(.degrees(open ? 180 : 0))
                        .frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
                        .background(CheinColor.textPrimary.opacity(0.1), in: Circle())
                }
                .padding(.horizontal, CheinRadius.s)
                .padding(.vertical, CheinRadius.xs)
                .frame(minHeight: CheinSpace.cta)
                .contentShape(Rectangle())
            }
            .buttonStyle(DiscordPress())

            if open {
                inviteBody
            }
        }
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .clipShape(CheinRadius.continuous(CheinRadius.m))
        .overlay {
            CheinRadius.continuous(CheinRadius.m)
                .strokeBorder(CheinColor.textPrimary.opacity(0.12))
        }
        .animation(CheinMotion.sheet, value: open)
        .animation(CheinMotion.pop, value: accepted)
        .cheinHaptic(.success, trigger: accepted)
    }

    private var inviteBody: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            map
            DiscordText(copy: event.title, style: .subhead, weight: .bold)
                .padding(.horizontal, CheinRadius.s)
            DiscordText(copy: event.about, style: .caption, color: CheinColor.textTertiary)
                .padding(.horizontal, CheinRadius.s)
            DiscordFlow(spacing: CheinRadius.xs) {
                tag(DiscordCalendar.inviteWhen(day: event.day, time: event.startTime), symbol: "clock", color: CheinColor.warning)
                tag(
                    event.voice ? CheinCopy(zh: "语音", en: "Voice") : CheinCopy(zh: "线下", en: "In person"),
                    symbol: event.voice ? "speaker.wave.2" : "mappin",
                    color: CheinColor.accent
                )
                tag(DiscordData.clubMark, symbol: "sparkles", color: CheinColor.sealInk)
            }
            .padding(.horizontal, CheinRadius.s)

            Button {
                let wasAccepted = accepted
                session.acceptInvite(event.id)
                if !wasAccepted { burst += 1 }
            } label: {
                Group {
                    if accepted {
                        Image(systemName: "checkmark")
                            .font(.chein(.body, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                    } else {
                        DiscordText(
                            copy: CheinCopy(zh: "接受邀请", en: "Accept invitation"),
                            style: .body,
                            weight: .semibold,
                            color: CheinColor.primaryText
                        )
                    }
                }
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .background(accepted ? CheinColor.accent : CheinColor.primaryFill, in: Capsule())
            }
            .buttonStyle(DiscordPress())
            .overlay {
                if burst > 0 {
                    DiscordConfetti(token: burst)
                }
            }
            .padding(.horizontal, CheinRadius.s)
            .padding(.bottom, CheinRadius.s)
        }
    }

    private var map: some View {
        GeometryReader { geo in
            ZStack {
                LinearGradient(
                    colors: [CheinColor.accent.opacity(0.45), discordTint(1).opacity(0.55), CheinColor.ground],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                Circle()
                    .fill(CheinColor.accent.opacity(0.25))
                    .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                    .scaleEffect(pulse ? 1 : 0.45)
                    .position(x: geo.size.width * 0.44, y: geo.size.height * 0.58)
                ForEach(pins) { pin in
                    pinView(pin)
                        .position(x: geo.size.width * pin.x, y: geo.size.height * pin.y)
                }
                Image(systemName: "flag.fill")
                    .font(.chein(.caption, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
                    .background(CheinColor.ground, in: Circle())
                    .overlay(Circle().strokeBorder(CheinColor.textPrimary, lineWidth: 2))
                    .position(x: geo.size.width * 0.44, y: geo.size.height * 0.58)
            }
        }
        .frame(height: DiscordMeasure.map)
        .clipShape(CheinRadius.continuous(CheinRadius.s))
        .padding(.horizontal, CheinRadius.s)
        .padding(.top, CheinRadius.s)
        .onAppear {
            withAnimation(CheinMotion.pop.repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
    }

    private var pins: [DiscordInvitePin] {
        let people = DiscordData.people
        func person(_ id: String) -> DiscordPerson {
            people.first { $0.id == id } ?? people[0]
        }
        return [
            DiscordInvitePin(id: "you", eta: CheinCopy(zh: "7 分钟", en: "7 min"), person: person("you"), x: 0.22, y: 0.30),
            DiscordInvitePin(id: "lin", eta: CheinCopy(zh: "3 分钟", en: "3 min"), person: person("lin"), x: 0.58, y: 0.18),
            DiscordInvitePin(id: "me", eta: CheinCopy(zh: "15 分钟", en: "15 min"), person: person("me"), x: 0.80, y: 0.54)
        ]
    }

    private func pinView(_ pin: DiscordInvitePin) -> some View {
        VStack(spacing: -CheinRadius.xs) {
            DiscordAvatar(letter: pin.person.letter, tint: pin.person.tint)
                .overlay(Circle().strokeBorder(CheinColor.textPrimary, lineWidth: 2))
            DiscordText(copy: pin.eta, style: .caption, weight: .bold, color: CheinColor.textPrimary)
                .padding(.horizontal, CheinRadius.xs)
                .padding(.vertical, CheinRadius.xs / 2)
                .background(CheinColor.ground, in: CheinRadius.continuous(CheinRadius.xs))
        }
    }

    private func tag(_ title: CheinCopy, symbol: String, color: Color) -> some View {
        HStack(spacing: CheinRadius.xs) {
            Image(systemName: symbol)
                .font(.chein(.caption, weight: .bold))
            DiscordText(copy: title, style: .caption, weight: .semibold, color: color, lines: 2)
        }
        .foregroundStyle(color)
        .padding(.horizontal, CheinRadius.xs)
        .padding(.vertical, CheinRadius.xs / 2)
        .background(color.opacity(0.18), in: CheinRadius.continuous(CheinRadius.xs))
    }
}

private struct DiscordInvitePin: Identifiable {
    let id: String
    let eta: CheinCopy
    let person: DiscordPerson
    let x: CGFloat
    let y: CGFloat
}

struct DiscordEventCard: View {
    let event: DiscordEvent

    @EnvironmentObject private var session: DiscordSession
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                session.openEvent(event.id)
            } label: {
                VStack(alignment: .leading, spacing: CheinRadius.s) {
                    ZStack(alignment: .topLeading) {
                        LinearGradient(colors: [discordTint(event.tint), CheinColor.ground], startPoint: .top, endPoint: .bottom)
                        HStack(alignment: .top) {
                            HStack(spacing: CheinRadius.xs) {
                                Image(systemName: "calendar")
                                    .font(.chein(.caption, weight: .bold))
                                DiscordText(
                                    copy: CheinCopy(
                                        zh: "\(DiscordCalendar.decemberLabel(day: event.day).zh) · \(event.startTime)",
                                        en: "\(DiscordCalendar.decemberLabel(day: event.day).en) · \(event.startTime)"
                                    ),
                                    style: .caption,
                                    weight: .semibold,
                                    lines: 2
                                )
                            }
                            .padding(.horizontal, CheinRadius.s)
                            .padding(.vertical, CheinRadius.xs)
                            .background(CheinColor.settingsGround.opacity(0.55), in: CheinRadius.continuous(CheinRadius.xs))
                            Spacer(minLength: CheinRadius.s)
                            if event.live {
                                DiscordText(copy: CheinCopy(zh: "今天", en: "Today"), style: .caption, weight: .bold, color: CheinColor.primaryText)
                                    .padding(.horizontal, CheinRadius.s)
                                    .padding(.vertical, CheinRadius.xs)
                                    .background(CheinColor.success, in: CheinRadius.continuous(CheinRadius.xs))
                            }
                        }
                        .padding(CheinRadius.s)
                    }
                    .frame(height: DiscordMeasure.cover)
                    .frame(maxWidth: .infinity)

                    VStack(alignment: .leading, spacing: CheinRadius.s) {
                        DiscordText(copy: event.title, style: .body, weight: .bold)
                        HStack(alignment: .top, spacing: CheinRadius.xs) {
                            Image(systemName: event.voice ? "speaker.wave.2" : "mappin")
                                .font(.chein(.caption, weight: .semibold))
                                .foregroundStyle(CheinColor.textTertiary)
                            DiscordText(copy: event.place, style: .caption, color: CheinColor.textTertiary, lines: 2)
                        }
                        DiscordText(copy: event.about, style: .footnote, color: CheinColor.textSecondary, lines: 2)
                        if event.series.count > 1 {
                            seriesRow
                        }
                    }
                    .padding(.horizontal, CheinRadius.s)
                    .padding(.top, CheinRadius.s)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(DiscordPress())

            HStack(alignment: .center, spacing: CheinRadius.xs) {
                HStack(spacing: -CheinRadius.xs) {
                    ForEach(DiscordData.people.prefix(3)) { person in
                        DiscordAvatar(letter: person.letter, tint: person.tint, size: CheinSpace.side + CheinRadius.xs)
                            .overlay(Circle().strokeBorder(CheinColor.surface))
                    }
                }
                DiscordText(
                    copy: CheinCopy(
                        zh: "\(session.interestedCount(event)) 人感兴趣",
                        en: "\(session.interestedCount(event)) interested"
                    ),
                    style: .caption,
                    color: CheinColor.textTertiary
                )
                Spacer(minLength: CheinRadius.xs)
                let on = session.interestOn.contains(event.id)
                DiscordPill(
                    title: on ? CheinCopy(zh: "已感兴趣", en: "Interested ✓") : CheinCopy(zh: "感兴趣", en: "Interested"),
                    symbol: on ? "checkmark" : "bell",
                    emphasis: on,
                    subdued: true,
                    haptic: .light
                ) {
                    session.toggleInterest(event.id, detail: false)
                }
                DiscordIconButton(systemName: "square.and.arrow.up", label: CheinCopy(zh: "分享", en: "Share"), plate: .faint) {
                    session.sheet = .share
                }
            }
            .padding(.horizontal, CheinRadius.s)
            .padding(.top, CheinRadius.s)
            .padding(.bottom, CheinRadius.s)
        }
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .clipShape(CheinRadius.continuous(CheinRadius.m))
        .overlay {
            CheinRadius.continuous(CheinRadius.m)
                .strokeBorder(CheinColor.textPrimary.opacity(0.08))
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinRadius.s)
    }

    private var seriesRow: some View {
        HStack(alignment: .center, spacing: CheinRadius.xs) {
            Image(systemName: "repeat")
                .font(.chein(.caption, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
            DiscordFlow(spacing: CheinRadius.xs) {
                ForEach(event.series, id: \.self) { day in
                    let skipped = event.skipped.contains(day)
                    Text(seriesDay(day))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(skipped ? CheinColor.destructive : CheinColor.textSecondary)
                        .strikethrough(skipped, color: CheinColor.destructive)
                        .padding(.horizontal, CheinRadius.s)
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                        .background(CheinColor.textPrimary.opacity(0.07), in: CheinRadius.continuous(CheinRadius.s))
                }
            }
        }
    }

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
                    style: .subhead,
                    weight: .bold,
                    color: CheinColor.textSecondary
                )
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.side)
                .padding(.bottom, CheinRadius.s)
                if listed.isEmpty {
                    VStack(spacing: CheinRadius.s) {
                        DiscordText(
                            copy: CheinCopy(zh: "这天没有活动", en: "No events this day"),
                            style: .subhead,
                            weight: .bold,
                            alignment: .center
                        )
                        .frame(maxWidth: .infinity)
                        Button {
                            session.openEventCreate(day: session.selectedDay)
                        } label: {
                            Text(CheinCopy(zh: "在这天创建活动", en: "Create an event on this day").text(lang))
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(CheinColor.primaryText)
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.horizontal, CheinRadius.card)
                                .frame(minHeight: CheinHit.minimum)
                                .background(CheinColor.primaryFill, in: Capsule())
                        }
                        .buttonStyle(DiscordPress())
                    }
                    .padding(.vertical, CheinSpace.sectionTop)
                    .padding(.horizontal, CheinRadius.card)
                    .frame(maxWidth: .infinity)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                    .overlay {
                        CheinRadius.continuous(CheinRadius.card)
                            .strokeBorder(CheinColor.textPrimary.opacity(0.08))
                    }
                    .padding(.horizontal, CheinSpace.side)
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
                DiscordIconButton(systemName: "plus", label: CheinCopy(zh: "创建活动", en: "Create event"), plate: .glass) {
                    session.openEventCreate(day: nil)
                }
            }
        }
    }

    private func calendar(_ month: DiscordCalendar.Page) -> some View {
        VStack(spacing: CheinRadius.s) {
            HStack {
                calendarStep(systemName: "chevron.left", label: CheinCopy(zh: "上个月", en: "Last month")) {
                    session.shiftMonth(-1)
                }
                Spacer(minLength: CheinRadius.s)
                DiscordText(copy: month.title, style: .body, weight: .bold, alignment: .center)
                Spacer(minLength: CheinRadius.s)
                calendarStep(systemName: "chevron.right", label: CheinCopy(zh: "下个月", en: "Next month")) {
                    session.shiftMonth(1)
                }
            }
            let symbols = lang == .en
                ? ["S", "M", "T", "W", "T", "F", "S"]
                : ["日", "一", "二", "三", "四", "五", "六"]
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CheinRadius.xs), count: 7), spacing: CheinRadius.xs) {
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
        .overlay {
            CheinRadius.continuous(CheinRadius.card)
                .strokeBorder(CheinColor.textPrimary.opacity(0.08))
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.cardGap)
        .animation(CheinMotion.push, value: session.monthOffset)
        .cheinHaptic(.selection, trigger: session.selectedDay)
    }

    private func calendarStep(systemName: String, label: CheinCopy, action: @escaping () -> Void) -> some View {
        DiscordCalendarStep(systemName: systemName, label: label, action: action)
    }

    private func dayButton(_ cell: DiscordCalendar.Day) -> some View {
        let selected = cell.inMonth && cell.day == session.selectedDay
        return Button {
            guard cell.inMonth else { return }
            session.selectedDay = cell.day
        } label: {
            Text("\(cell.day)")
                .font(.chein(.subhead, weight: selected || cell.isToday ? .bold : .medium))
                .foregroundStyle(dayColor(cell, selected: selected))
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .overlay(alignment: .bottom) {
                    if cell.hasEvent {
                        Circle()
                            .fill(selected ? CheinColor.textPrimary : CheinColor.accent)
                            .frame(width: CheinRadius.xs, height: CheinRadius.xs)
                            .padding(.bottom, CheinRadius.xs)
                    }
                }
            .background(selected ? CheinColor.accent : Color.clear, in: CheinRadius.continuous(CheinRadius.s))
            .opacity(cell.inMonth ? 1 : 0.35)
        }
        .buttonStyle(DiscordPress())
        .allowsHitTesting(cell.inMonth)
        .accessibilityLabel(dayLabel(cell))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func dayColor(_ cell: DiscordCalendar.Day, selected: Bool) -> Color {
        if !cell.inMonth { return CheinColor.textTertiary }
        if selected { return CheinColor.textPrimary }
        if cell.isToday { return CheinColor.accent }
        return CheinColor.textPrimary
    }

    private func dayLabel(_ cell: DiscordCalendar.Day) -> String {
        let base = lang == .en ? "Dec \(cell.day)" : "12月\(cell.day)日"
        if cell.hasEvent {
            return base + (lang == .en ? ", Has events" : "，有活动")
        }
        return base
    }
}

private struct DiscordCalendarStep: View {
    let systemName: String
    let label: CheinCopy
    let action: () -> Void

    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Image(systemName: systemName)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinSpace.side * 2, height: CheinSpace.side * 2)
                .background(CheinColor.textPrimary.opacity(0.08), in: Circle())
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(DiscordPress())
        .accessibilityLabel(label.text(lang))
        .cheinHaptic(.selection, trigger: taps)
    }
}

struct DiscordEventCreatePage: View {
    let state: String
    let showsBack: Bool

    @EnvironmentObject private var session: DiscordSession
    @Environment(\.cheinLang) private var lang
    @State private var dateDraft = ""
    @State private var timeDraft = "19:30"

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
                            detail: CheinCopy(zh: "在 #语音 里举行", en: "Held in #voice"),
                            symbol: "speaker.wave.2",
                            selected: session.eventVoice
                        ) { session.eventVoice = true }
                        DiscordChoice(
                            title: CheinCopy(zh: "线下集合点", en: "In-person meet-up point"),
                            detail: CheinCopy(zh: "填写地址，成员可一键导航", en: "Enter an address so members can navigate in one tap"),
                            symbol: "mappin",
                            selected: !session.eventVoice
                        ) { session.eventVoice = false }
                    }
                }
                DiscordField(
                    label: CheinCopy(zh: "活动名称", en: "Event name"),
                    error: session.eventNameError ? missing : nil,
                    counter: "\(session.eventName.count)/40",
                    insetLabel: true
                ) {
                    TextField(CheinCopy(zh: "例如：周五外滩夜行", en: "e.g. Friday Bund Night Walk").text(lang), text: session.binding(\.eventName))
                        .insetField(error: session.eventNameError)
                        .onChange(of: session.eventName) { value in
                            if value.count > 40 { session.eventName = String(value.prefix(40)) }
                            if !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                session.eventNameError = false
                            }
                        }
                }
                DiscordField(label: CheinCopy(zh: "开始时间", en: "Start time")) {
                    HStack(spacing: CheinRadius.s) {
                        TextField(CheinCopy(zh: "日期", en: "Date").text(lang), text: $dateDraft)
                            .discordInput()
                        TextField(CheinCopy(zh: "时间", en: "Time").text(lang), text: $timeDraft)
                            .discordInput()
                            .frame(maxWidth: CheinSpace.rowHeight + CheinSpace.side * 3)
                    }
                }
                DiscordField(
                    label: CheinCopy(zh: "活动介绍", en: "Event description"),
                    insetLabel: true
                ) {
                    TextField(
                        CheinCopy(zh: "说说这次活动要做什么（选填）", en: "What will this event do? (optional)").text(lang),
                        text: session.binding(\.eventAbout),
                        axis: .vertical
                    )
                    .lineLimit(3...6)
                    .insetField(error: false)
                }
                DiscordGroup {
                    DiscordRow(
                        title: CheinCopy(zh: "重复", en: "Repeat"),
                        value: DiscordData.repeats[session.eventRepeat].text(lang),
                        symbol: "repeat",
                        chevron: true
                    ) { session.sheet = .repeats }
                    DiscordRow(
                        title: CheinCopy(zh: "开始前提醒成员", en: "Remind members before start"),
                        symbol: "bell",
                        toggle: session.binding(\.eventRemind)
                    )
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
            DiscordPrimaryBar(
                title: CheinCopy(zh: "创建活动", en: "Create event"),
                isComplete: nameReady,
                missing: missing,
                saving: saving,
                onIncomplete: { session.eventNameError = true }
            ) {
                session.createEvent()
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side)
            .padding(.bottom, CheinRadius.s)
            .background {
                LinearGradient(
                    colors: [CheinColor.ground.opacity(0), CheinColor.ground],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea(edges: .bottom)
            }
        }
        .discordChrome(title: CheinCopy(zh: "创建活动", en: "Create event").text(lang), showsBack: showsBack)
        .onAppear {
            dateDraft = CheinCopy(zh: "12月\(session.draftDay)日", en: "Dec \(session.draftDay)").text(lang)
            timeDraft = "19:30"
        }
    }
}

private struct DiscordConfetti: View {
    let token: Int
    @State private var fly = false

    private let colors: [Color] = [
        CheinColor.destructive, CheinColor.warning, CheinColor.success,
        CheinColor.accent, CheinColor.sealInk, CheinColor.warning
    ]
    private var steps: [(CGFloat, CGFloat)] {
        let far = CheinSpace.rowHeight
        let mid = CheinSpace.sectionTop
        let near = CheinSpace.titleToContent
        let nudge = CheinSpace.side
        return [
            (-far, -mid), (far, -near), (-mid, -far), (near + nudge, -far),
            (-far - nudge, CheinRadius.xs), (far + nudge, CheinRadius.s),
            (-near, -mid), (nudge, -near - near), (-far + nudge, near),
            (far - nudge, near), (0, -far), (mid, nudge)
        ]
    }

    var body: some View {
        ZStack {
            ForEach(steps.indices, id: \.self) { index in
                Capsule()
                    .fill(colors[index % colors.count])
                    .frame(width: CheinRadius.xs, height: CheinRadius.s)
                    .offset(x: fly ? steps[index].0 : 0, y: fly ? steps[index].1 : 0)
                    .opacity(fly ? 0 : 1)
            }
        }
        .allowsHitTesting(false)
        .id(token)
        .onAppear {
            withAnimation(CheinMotion.pop) { fly = true }
        }
    }
}

private struct DiscordEventHeading: View {
    let copy: CheinCopy

    var body: some View {
        DiscordText(copy: copy, style: .subhead, weight: .semibold, color: CheinColor.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.sectionTop)
            .padding(.bottom, CheinRadius.s)
    }
}

private extension View {
    func insetField(error: Bool) -> some View {
        font(.chein(.body))
            .foregroundStyle(CheinColor.textPrimary)
            .padding(.top, CheinSpace.sectionTop)
            .padding(.bottom, CheinRadius.s)
            .padding(.horizontal, CheinSpace.side)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
            .background(error ? CheinColor.destructive.opacity(0.2) : CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
    }
}

private struct DiscordScrollOffset: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

private struct DiscordFlow: Layout {
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .greatestFiniteMagnitude
        let wrapped = rows(maxWidth: width, subviews: subviews)
        let height = wrapped.map(\.height).reduce(0, +) + spacing * CGFloat(max(wrapped.count - 1, 0))
        return CGSize(width: proposal.width ?? (wrapped.map(\.width).max() ?? 0), height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let wrapped = rows(maxWidth: bounds.width, subviews: subviews)
        var y = bounds.minY
        var index = 0
        for row in wrapped {
            var x = bounds.minX
            for size in row.sizes {
                subviews[index].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(width: size.width, height: size.height))
                x += size.width + spacing
                index += 1
            }
            y += row.height + spacing
        }
    }

    private struct Row {
        var sizes: [CGSize] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func rows(maxWidth: CGFloat, subviews: Subviews) -> [Row] {
        var wrapped: [Row] = []
        var current = Row()
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            let next = current.sizes.isEmpty ? size.width : current.width + spacing + size.width
            if !current.sizes.isEmpty, next > maxWidth {
                wrapped.append(current)
                current = Row(sizes: [size], width: size.width, height: size.height)
            } else {
                current.sizes.append(size)
                current.width = next
                current.height = max(current.height, size.height)
            }
        }
        if !current.sizes.isEmpty { wrapped.append(current) }
        return wrapped
    }
}
