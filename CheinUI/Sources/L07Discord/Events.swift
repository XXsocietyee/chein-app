import SwiftUI
import CheinAssets
import CheinDesign
import CheinRoute

struct DiscordEventsPage: View {
    let state: String
    let showsBack: Bool

    @EnvironmentObject private var session: DiscordSession
    @Environment(\.cheinLang) private var lang

    var body: some View {
        ScrollView {
            if state == "loading" || state == "calendar" {
                DiscordSkeleton(kind: .cards)
            } else if state == "empty" || (state == "normal" && session.events.isEmpty) {
                // Prototype dc-events `ui.empty({ icon: 'calendar', title: '还没有活动', action: 创建活动 })`: no detail line.
                DiscordEmpty(
                    symbol: "calendar",
                    title: CheinCopy(zh: "还没有活动", en: "No events yet"),
                    actionTitle: CheinCopy(zh: "创建活动", en: "Create event")
                ) {
                    session.openEventCreate(day: nil)
                }
            } else if state == "normal" {
                populated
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
            DiscordClubSubtitle(
                trailing: CheinCopy(
                    zh: "\(events.count) 个活动",
                    en: "\(events.count) \(events.count == 1 ? "event" : "events")"
                )
            )
            if let invite = session.inviteTarget {
                DiscordInviteCard(event: invite, startsOpen: false)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinRadius.m)
                    .padding(.bottom, CheinRadius.s)
            }
            if !today.isEmpty {
                DiscordEventHeading(copy: CheinCopy(zh: "今天", en: "Today"), large: true)
                ForEach(today) { event in
                    DiscordEventCard(event: event)
                }
            }
            DiscordEventHeading(
                copy: CheinCopy(zh: "即将举行", en: "Upcoming"),
                large: true,
                trailing: CheinCopy(zh: "日历", en: "Calendar")
            ) {
                session.open("dc-calendar")
            }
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
        .discordOwnGlass()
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
        if #available(iOS 26.0, macOS 26.0, *) {
            page.scrollEdgeEffectHidden(!heroPast, for: .top)
        } else {
            page
        }
    }

    private var page: some View {
        ScrollView {
            if let event, state == "normal" || state == "interested" || state == "past" {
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
            title: heroPast ? CheinCopy(zh: "活动详情", en: "Event details").text(lang) : "",
            large: false,
            showsBack: showsBack,
            // Prototype `nav: { clear: true }`: the back button is a glass plate over the cover, like 分享 / 更多.
            heroBack: true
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
                CheinPicture(event.cover)
                LinearGradient(
                    colors: [CheinColor.ground.opacity(0.1), CheinColor.ground.opacity(0.95)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .frame(maxWidth: .infinity)
            .frame(height: DiscordMeasure.heroBleed)
            .clipped()

            VStack(alignment: .leading, spacing: 0) {
                statusChip(past: past, live: event.live)
                // Reference: 28 pt bold title over the cover.
                Text(event.title.text(lang))
                    .font(.chein(.title1, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 10)
                    .padding(.bottom, 6)
                // Reference: club and host in bold ink, 发起 in secondary.
                (Text(DiscordData.server.text(lang)).fontWeight(.semibold).foregroundStyle(CheinColor.textPrimary)
                    + Text(" · ").foregroundStyle(CheinColor.textSecondary)
                    + Text(CheinCopy(zh: "群主·老陈", en: "Lao Chen").text(lang)).fontWeight(.semibold).foregroundStyle(CheinColor.textPrimary)
                    + Text(CheinCopy(zh: " 发起", en: " hosts").text(lang)).foregroundStyle(CheinColor.textSecondary))
                    .font(.chein(.subhead))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, CheinSpace.side)
            .offset(y: -CheinSpace.sectionTop * 3)
            .padding(.bottom, -CheinSpace.sectionTop * 3)

            DiscordGroup {
                DiscordRow(
                    title: DiscordCalendar.decemberLabel(day: event.day),
                    subtitle: CheinCopy(zh: event.time, en: event.timeEnglish),
                    symbol: "calendar"
                )
                .padding(.vertical, 6)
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
                .padding(.vertical, 6)
                if event.series.count > 1 {
                    DiscordRow(
                        title: CheinCopy(zh: "每周重复", en: "Repeats weekly"),
                        subtitle: DiscordCalendar.seriesLine(event.series),
                        symbol: "repeat"
                    )
                    .padding(.vertical, 6)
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

            DiscordEventHeading(copy: DiscordData.interestLine(count: count))
            HStack(spacing: CheinSpace.side) {
                HStack(spacing: -CheinRadius.xs) {
                    ForEach(DiscordFaces.all, id: \.self) { face in
                        CheinPicture(face)
                            .frame(width: DiscordMeasure.avatar, height: DiscordMeasure.avatar)
                            .clipShape(Circle())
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
        // Reference `.dce-st`: a 6 pt accent dot and the status in secondary ink, no capsule (past: no dot).
        return HStack(spacing: 5) {
            if !past {
                Circle()
                    .fill(CheinColor.accent)
                    .frame(width: 6, height: 6)
                    .accessibilityHidden(true)
            }
            DiscordText(copy: title, style: .footnote, weight: .medium, color: CheinColor.textSecondary)
        }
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
        .discordOwnGlass()
    }
}

struct DiscordDecisionOverlay: View {
    @EnvironmentObject private var session: DiscordSession
    @Environment(\.cheinLang) private var lang

    var body: some View {
        if session.sheet == .repeats {
            CheinActionsHost(
                CheinCopy(zh: "重复", en: "Repeat").text(lang),
                actions: DiscordData.repeats.indices.map { index in
                    CheinPopupAction(DiscordData.repeats[index].text(lang)) { choose { session.chooseRepeat(index) } }
                },
                cancel: CheinCopy(zh: "取消", en: "Cancel").text(lang),
                onClose: close
            )
        } else if session.sheet == .eventMenu {
            CheinActionsHost(
                nil,
                actions: [
                    CheinPopupAction(CheinCopy(zh: "编辑活动", en: "Edit event").text(lang)) {
                        choose { session.show(CheinCopy(zh: "打开编辑", en: "Open editor")) }
                    }
                ] + copyLinkRow + [
                    CheinPopupAction(CheinCopy(zh: "取消本次活动", en: "Cancel this event").text(lang), role: .destructive) {
                        choose {
                            session.queuedDialog = DiscordDialog(
                                title: CheinCopy(zh: "取消本次活动？", en: "Cancel this event?"),
                                message: CheinCopy(zh: "已感兴趣的成员会收到通知。", en: "Members who marked interest will be notified."),
                                confirm: CheinCopy(zh: "取消活动", en: "Cancel event"),
                                destructive: true,
                                action: .cancelEvent
                            )
                        }
                    }
                ],
                cancel: CheinCopy(zh: "取消", en: "Cancel").text(lang),
                onClose: close
            )
        }
    }

    /// The sample event has no link, so nothing would be copied: the row stays in previews only.
    private var copyLinkRow: [CheinPopupAction] {
        guard CheinData.samplesAllowed else { return [] }
        return [
            CheinPopupAction(CheinCopy(zh: "复制活动链接", en: "Copy event link").text(lang)) {
                choose { session.show(CheinCopy(zh: "已复制", en: "Copied")) }
            }
        ]
    }

    private func choose(_ action: () -> Void) {
        action()
        close()
    }

    private func close() {
        session.sheet = nil
        if let next = session.queuedDialog {
            session.queuedDialog = nil
            session.dialog = next
        }
    }
}


struct DiscordInviteCard: View {
    let event: DiscordEvent
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.cheinLang) private var lang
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
                    // A white calendar glyph on a grey rounded tile (owner 12-22: no red seals).
                    Image(systemName: "calendar")
                        .font(.chein(.footnote, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: CheinSpace.sectionTop, height: CheinSpace.sectionTop)
                        .background(CheinColor.strong, in: CheinRadius.continuous(CheinRadius.xs))
                    VStack(alignment: .leading, spacing: CheinRadius.xs) {
                        DiscordText(copy: CheinCopy(zh: "活动邀请", en: "Event invite"), style: .footnote, weight: .semibold)
                        DiscordText(
                            copy: DiscordData.inviteLine(title: event.title),
                            style: .caption,
                            color: CheinColor.textTertiary,
                            lines: 1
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
                    .transition(.opacity.combined(with: .move(edge: .top)))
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
                tag(DiscordData.clubMark, symbol: "sparkles", color: CheinColor.textSecondary)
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
                            .foregroundStyle(CheinColor.primaryText)
                            .transition(.scale(scale: 0.4).combined(with: .opacity))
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
            // The accepted state draws only a checkmark: VoiceOver reads 已接受 instead of the symbol name.
            .accessibilityLabel(Text((accepted ? CheinCopy(zh: "已接受邀请", en: "Invitation accepted") : CheinCopy(zh: "接受邀请", en: "Accept invitation")).text(lang)))
            .overlay {
                // Reduce Motion: no confetti burst; the checkmark and haptic still confirm.
                if burst > 0, !reduceMotion {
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
                CheinPicture("gameplay/map-9914601-dark.jpg")
                    .saturation(1.2)
                CheinColor.accent.opacity(0.18)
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
            guard !reduceMotion else { return }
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
            DiscordInvitePin(id: "you", eta: CheinCopy(zh: "7 分钟", en: "7 min"), person: person("you"), picture: "member/memoji-1.webp", x: 0.22, y: 0.30),
            DiscordInvitePin(id: "lin", eta: CheinCopy(zh: "3 分钟", en: "3 min"), person: person("lin"), picture: "member/memoji-2.webp", x: 0.58, y: 0.18),
            DiscordInvitePin(id: "me", eta: CheinCopy(zh: "15 分钟", en: "15 min"), person: person("me"), picture: "avatar.jpg", x: 0.80, y: 0.54)
        ]
    }

    private func pinView(_ pin: DiscordInvitePin) -> some View {
        DiscordPopPin(pin: pin)
    }

    private func tag(_ title: CheinCopy, symbol: String, color: Color) -> some View {
        HStack(spacing: CheinRadius.xs) {
            Image(systemName: symbol)
                .font(.chein(.caption, weight: .bold))
            DiscordText(copy: title, style: .caption, weight: .semibold, color: color)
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
    let picture: String
    let x: CGFloat
    let y: CGFloat
}

private struct DiscordPopPin: View {
    let pin: DiscordInvitePin
    @State private var shown = false

    var body: some View {
        VStack(spacing: -CheinRadius.xs) {
            DiscordAvatar(letter: pin.person.letter, tint: pin.person.tint, picture: pin.picture)
                .background(CheinColor.textPrimary, in: Circle())
                .overlay(Circle().strokeBorder(CheinColor.textPrimary, lineWidth: 2))
            DiscordText(copy: pin.eta, style: .caption, weight: .bold, color: CheinColor.textPrimary)
                .padding(.horizontal, CheinRadius.xs)
                .padding(.vertical, CheinRadius.xs / 2)
                .background(CheinColor.ground, in: CheinRadius.continuous(CheinRadius.xs))
        }
        .scaleEffect(shown ? 1 : 0.4)
        .opacity(shown ? 1 : 0)
        .onAppear { withAnimation(CheinMotion.pop) { shown = true } }
    }
}

struct DiscordEventCard: View {
    let event: DiscordEvent
    var settleDelay: Double? = nil

    @EnvironmentObject private var session: DiscordSession
    @Environment(\.cheinLang) private var lang
    @State private var risen = false
    /// Prototype `.dc-new`: a just-created event slides in from the left on a blue wash that fades out.
    @State private var fresh = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                session.openEvent(event.id)
            } label: {
                VStack(alignment: .leading, spacing: CheinRadius.s) {
                    ZStack(alignment: .topLeading) {
                        CheinPicture(event.cover)
                        HStack(alignment: .top) {
                            HStack(spacing: CheinRadius.xs) {
                                Image(systemName: "calendar")
                                    .font(.chein(.caption, weight: .bold))
                                DiscordText(
                                    copy: DiscordCalendar.cardWhen(day: event.day, start: event.startTime),
                                    style: .caption,
                                    weight: .semibold
                                )
                            }
                            .padding(.horizontal, CheinRadius.s)
                            .padding(.vertical, CheinRadius.xs)
                            // Prototype `.dce .cov .when`: dark wash over a light blur of the cover.
                            .background {
                                ZStack {
                                    CheinRadius.continuous(CheinRadius.xs).fill(.ultraThinMaterial)
                                    CheinRadius.continuous(CheinRadius.xs).fill(CheinColor.settingsGround.opacity(0.55))
                                }
                            }
                            Spacer(minLength: CheinRadius.s)
                            if event.live {
                                // Reference: the same dark wash as the date chip, an accent dot and 今天 in ink.
                                HStack(spacing: 5) {
                                    Circle()
                                        .fill(CheinColor.accent)
                                        .frame(width: 6, height: 6)
                                        .accessibilityHidden(true)
                                    DiscordText(copy: CheinCopy(zh: "今天", en: "Today"), style: .caption, weight: .bold)
                                }
                                .padding(.horizontal, CheinRadius.s)
                                .padding(.vertical, CheinRadius.xs)
                                .background {
                                    ZStack {
                                        CheinRadius.continuous(CheinRadius.xs).fill(.ultraThinMaterial)
                                        CheinRadius.continuous(CheinRadius.xs).fill(CheinColor.settingsGround.opacity(0.55))
                                    }
                                }
                            }
                        }
                        .padding(CheinRadius.s)
                    }
                    .frame(height: DiscordMeasure.eventCover) // Reference .dce .cov: 150 pt.
                    .frame(maxWidth: .infinity)
                    .clipped()

                    // Reference `.dce .bd`: 20 pt bold title, 14 pt place line, 15 pt body, 16 pt side inset.
                    VStack(alignment: .leading, spacing: CheinRadius.xs) {
                        DiscordText(copy: event.title, style: .title3, weight: .bold)
                        HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs / 2) {
                            Image(systemName: event.voice ? "speaker.wave.2.fill" : "mappin")
                                .font(.chein(.footnote, weight: .semibold))
                                .foregroundStyle(CheinColor.textTertiary)
                            DiscordText(copy: event.place, style: .footnote, color: CheinColor.textTertiary)
                        }
                        DiscordText(copy: event.about, style: .subhead, color: CheinColor.textSecondary, lines: 2)
                            .padding(.top, 2)
                        if event.series.count > 1 {
                            seriesRow
                                .padding(.top, CheinRadius.xs / 2)
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinRadius.xs / 2)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(DiscordPress())

            HStack(alignment: .center, spacing: CheinRadius.xs) {
                HStack(spacing: -CheinRadius.xs) {
                    ForEach(DiscordFaces.all.prefix(3), id: \.self) { face in
                        CheinPicture(face)
                            .frame(width: CheinSpace.side + CheinRadius.xs, height: CheinSpace.side + CheinRadius.xs)
                            .clipShape(Circle())
                            .overlay(Circle().strokeBorder(CheinColor.surface))
                    }
                }
                DiscordText(
                    copy: DiscordData.interestLine(count: session.interestedCount(event)),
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
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.s)
            .padding(.bottom, CheinSpace.side)
        }
        // Reference: a borderless 20 pt card.
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .clipShape(CheinRadius.continuous(CheinRadius.card))
        .overlay {
            CheinRadius.continuous(CheinRadius.card)
                .fill(CheinColor.accent.opacity(fresh ? 0.3 : 0))
                .allowsHitTesting(false)
        }
        .offset(x: fresh ? -CheinSpace.side : 0)
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinSpace.cardGap)
        .opacity(settleDelay == nil || risen ? 1 : 0)
        .offset(y: settleDelay == nil || risen ? 0 : CheinSpace.side)
        .scaleEffect(settleDelay == nil || risen ? 1 : 0.985)
        .onAppear {
            if session.justCreatedEvent == event.id {
                session.justCreatedEvent = nil
                fresh = true
                DispatchQueue.main.async {
                    withAnimation(CheinMotion.pop.delay(0.1)) { fresh = false }
                }
            }
            guard let settleDelay else { return }
            withAnimation(CheinMotion.push.delay(settleDelay)) { risen = true }
        }
    }

    private var seriesRow: some View {
        HStack(alignment: .center, spacing: CheinRadius.xs) {
            Image(systemName: "repeat")
                .font(.chein(.caption, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
            DiscordFlow(spacing: CheinRadius.xs) {
                ForEach(event.series, id: \.self) { day in
                    let skipped = event.skipped.contains(day)
                    Text(DiscordCalendar.seriesChip(day).text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(skipped ? CheinColor.textTertiary : CheinColor.textSecondary)
                        .strikethrough(skipped, color: CheinColor.textTertiary)
                        .padding(.horizontal, CheinRadius.s)
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                        .background(CheinColor.textPrimary.opacity(0.07), in: CheinRadius.continuous(CheinRadius.s))
                }
            }
        }
    }

    }

/// Prototype dc-calendar `.state-box` inline style: `margin: 0 20px; padding: 24px`.
private enum DiscordCalendarEmpty {
    static let inset: CGFloat = 24
    static let side: CGFloat = 20
}

struct DiscordCalendarPage: View {
    let state: String
    let showsBack: Bool

    @EnvironmentObject private var session: DiscordSession
    @Environment(\.cheinLang) private var lang

    var body: some View {
        let source = state == "normal" ? session.events : (state == "empty" ? [] : session.events)
        let month = DiscordCalendar.page(offset: session.monthOffset, events: source, showEvents: state != "empty")
        let listed = month.isDecember ? DiscordCalendar.events(on: session.selectedDay, from: source) : []
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                DiscordClubSubtitle()
                    .padding(.top, -CheinRadius.xs)
                calendar(month)
                DiscordText(
                    copy: DiscordCalendar.decemberLabel(day: session.selectedDay),
                    style: .title2,
                    weight: .bold
                )
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.titleToContent)
                .padding(.bottom, CheinRadius.s)
                Group {
                if listed.isEmpty {
                    // Prototype dc-calendar bind(): `.state-box` (no card) with a 17 pt bold 这天没有活动 and one
                    // auto-width primary capsule 在这天创建活动.
                    VStack(spacing: DiscordStateBox.actionGap) {
                        DiscordText(
                            copy: CheinCopy(zh: "这天没有活动", en: "No events this day"),
                            style: .body,
                            weight: .bold,
                            alignment: .center
                        )
                        DiscordStateAction(title: CheinCopy(zh: "在这天创建活动", en: "Create an event on this day")) {
                            session.openEventCreate(day: session.selectedDay)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, DiscordCalendarEmpty.inset)
                    .padding(.top, DiscordStateBox.margin)
                    .padding(.horizontal, DiscordCalendarEmpty.side)
                } else {
                    ForEach(Array(listed.enumerated()), id: \.element.id) { index, event in
                        DiscordEventCard(event: event, settleDelay: Double(index) * 0.05)
                    }
                }
                }
                // A new day re-runs the prototype's staggered `.rise` on its cards.
                .id("\(session.monthOffset)-\(session.selectedDay)")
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
            .discordOwnGlass()
        }
    }

    private func calendar(_ month: DiscordCalendar.Page) -> some View {
        VStack(spacing: 10) {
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
            .padding(.vertical, -6) // 32 pt month controls retain 44 pt hit regions.
            let symbols = lang == .en
                ? ["S", "M", "T", "W", "T", "F", "S"]
                : ["日", "一", "二", "三", "四", "五", "六"]
            let columns: [GridItem] = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)
            // Weekday letters live in their own grid: sharing one grid with the day cells made their ids (0–6)
            // collide with the first week's cells, which then rendered blank.
            VStack(spacing: 0) {
                LazyVGrid(columns: columns, spacing: 0) {
                    ForEach(symbols.indices, id: \.self) { index in
                        Text(symbols[index])
                            .font(.chein(.caption, weight: .semibold))
                            .foregroundStyle(CheinColor.textSecondary)
                            .frame(maxWidth: .infinity, minHeight: 18)
                    }
                }
                LazyVGrid(columns: columns, spacing: 0) {
                    ForEach(month.cells) { cell in
                        dayButton(cell)
                    }
                }
            }
        }
        .padding(14)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .overlay {
            CheinRadius.continuous(CheinRadius.card)
                .strokeBorder(CheinColor.textPrimary.opacity(0.08))
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.cardGap)
        .animation(CheinMotion.push, value: session.monthOffset)
        .animation(CheinMotion.push, value: session.selectedDay)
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
                .foregroundStyle(dayInk(cell, selected: selected))
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .overlay(alignment: .bottom) {
                    if cell.hasEvent {
                        Circle()
                            .fill(selected ? CheinColor.primaryText : CheinColor.accent)
                            // Prototype `.dcal .gd button i`: a 5 pt dot, 5 pt above the cell's bottom edge.
                            .frame(width: 5, height: 5)
                            .padding(.bottom, 5)
                    }
                }
            .background(selected ? CheinColor.accent : Color.clear, in: CheinRadius.continuous(CheinRadius.s))
            .overlay {
                if cell.isToday && !selected { CheinRadius.continuous(CheinRadius.s).strokeBorder(CheinColor.textSecondary, lineWidth: 1) }
            }
            .opacity(cell.inMonth ? 1 : 0.35)
            .contentShape(Rectangle())
        }
        .buttonStyle(DiscordPress())
        .allowsHitTesting(cell.inMonth)
        .accessibilityHidden(!cell.inMonth)
        .accessibilityLabel(cell.inMonth ? DiscordCalendar.dayAria(day: cell.day, hasEvent: cell.hasEvent).text(lang) : "\(cell.day)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func dayInk(_ cell: DiscordCalendar.Day, selected: Bool) -> Color {
        if !cell.inMonth { return CheinColor.textTertiary }
        if selected { return CheinColor.primaryText }
        if cell.isToday { return CheinColor.accent }
        return CheinColor.textPrimary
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

    @FocusState private var nameFocused: Bool

    private var saving: Bool { state == "saving" || session.isBusy("event") }
    private var nameReady: Bool { !session.eventName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    private var missing: CheinCopy { CheinCopy(zh: "请填写活动名称", en: "Enter an event name") }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                DiscordSubtitle(copy: DiscordData.server)
                // Reference: 地点 is a section label over one card of two choices with a trailing checkmark.
                DiscordField(label: CheinCopy(zh: "地点", en: "Location")) {
                    DiscordChoiceGroup {
                        DiscordChoice(
                            title: CheinCopy(zh: "语音频道", en: "Voice channel"),
                            detail: CheinCopy(zh: "#语音", en: "#voice"),
                            symbol: "speaker.wave.2.fill",
                            selected: session.eventVoice
                        ) { session.eventVoice = true }
                        DiscordChoice(
                            title: CheinCopy(zh: "线下集合点", en: "In-person meet-up point"),
                            detail: CheinCopy(zh: "成员可一键导航", en: "Members can navigate in one tap"),
                            symbol: "mappin",
                            selected: !session.eventVoice,
                            separator: true
                        ) { session.eventVoice = false }
                    }
                    .padding(.horizontal, -CheinSpace.side)
                }
                DiscordField(
                    label: CheinCopy(zh: "名称", en: "Name"),
                    error: session.eventNameError ? missing : nil,
                    counter: session.eventName.isEmpty ? "0/40" : "\(session.eventName.count)/40"
                ) {
                    TextField(
                        CheinCopy(zh: "例如：周五外滩夜行", en: "e.g. Friday Bund Night Walk").text(lang),
                        text: session.binding(\.eventName),
                        prompt: Text(CheinCopy(zh: "例如：周五外滩夜行", en: "e.g. Friday Bund Night Walk").text(lang)).foregroundStyle(CheinColor.placeholder)
                    )
                        .focused($nameFocused)
                        .submitLabel(.done)
                        .discordInsetInput(error: session.eventNameError)
                        .onChange(of: session.eventName) { value in
                            if value.count > 40 { session.eventName = String(value.prefix(40)) }
                            if !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                session.eventNameError = false
                            }
                        }
                }
                // Reference: one row card — 开始 on the left, the date and time as raised chips on the right.
                DiscordField(label: CheinCopy(zh: "时间", en: "Time")) {
                    HStack(spacing: CheinRadius.xs) {
                        DiscordText(copy: CheinCopy(zh: "开始", en: "Starts"), style: .body, weight: .medium)
                        Spacer(minLength: CheinRadius.xs)
                        TextField(CheinCopy(zh: "日期", en: "Date").text(lang), text: $dateDraft)
                            .discordChip()
                            .frame(maxWidth: CheinSpace.rowHeight + CheinSpace.side * 2)
                        TextField(CheinCopy(zh: "时间", en: "Time").text(lang), text: $timeDraft)
                            .discordChip()
                            .frame(maxWidth: CheinSpace.rowHeight + CheinRadius.xs)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                }
                DiscordField(label: CheinCopy(zh: "介绍", en: "Description")) {
                    TextField(
                        CheinCopy(zh: "这次活动做什么（选填）", en: "What's this event about? (optional)").text(lang),
                        text: session.binding(\.eventAbout),
                        prompt: Text(CheinCopy(zh: "这次活动做什么（选填）", en: "What's this event about? (optional)").text(lang)).foregroundStyle(CheinColor.placeholder),
                        axis: .vertical
                    )
                    .lineLimit(3...6)
                    .frame(minHeight: DiscordMeasure.textArea - 30, alignment: .topLeading)
                    .discordInsetInput()
                }
                DiscordGroup(top: DiscordMeasure.formGap) {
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
                dimsIncomplete: false,
                onIncomplete: {
                    session.eventNameError = true
                    nameFocused = true
                }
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
            if state == "normal" || state == "saving" || state == "error" {
                if state == "error" { session.eventNameError = true }
                dateDraft = DiscordCalendar.shortLabel(day: session.draftDay).text(lang)
                timeDraft = "19:30"
            }
        }
    }
}

/// Prototype `.acc-btn .cf`: 28 slips fan upward from the button, spin, then drift down and fade.
private struct DiscordConfetti: View {
    let token: Int
    @State private var fly = false
    @State private var fall = false

    private let colors: [Color] = [
        CheinColor.textSecondary, CheinColor.warning, CheinColor.success,
        CheinColor.accent, CheinColor.textTertiary, CheinColor.warning
    ]

    private struct Slip {
        let x: CGFloat
        let y: CGFloat
        let spin: Double
    }

    /// Deterministic spread (no RNG so previews and snapshots stay stable).
    private var slips: [Slip] {
        let reach = CheinSpace.rowHeight
        return (0..<28).map { index in
            let t = Double(index) / 28
            let angle = Double.pi + Double.pi * ((t * 7.3).truncatingRemainder(dividingBy: 1))
            let distance = reach * (0.9 + 1.2 * CGFloat((t * 3.7).truncatingRemainder(dividingBy: 1)))
            let spin = (t * 11.0).truncatingRemainder(dividingBy: 1) * 540 - 270
            return Slip(
                x: CGFloat(cos(angle)) * distance * 1.6,
                y: CGFloat(sin(angle)) * distance,
                spin: spin
            )
        }
    }

    var body: some View {
        ZStack {
            ForEach(Array(slips.enumerated()), id: \.offset) { index, slip in
                RoundedRectangle(cornerRadius: CheinRadius.xs / 2, style: .continuous)
                    .fill(colors[index % colors.count])
                    .frame(width: CheinRadius.xs + 2, height: CheinRadius.s + 1)
                    .rotationEffect(.degrees(fly ? slip.spin : 0))
                    .offset(
                        x: fly ? slip.x : 0,
                        y: (fly ? slip.y : 0) + (fall ? CheinSpace.sectionTop + CheinRadius.s : 0)
                    )
                    .opacity(fall ? 0 : 1)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .id(token)
        .onAppear {
            withAnimation(CheinMotion.pop) { fly = true }
            withAnimation(CheinMotion.sheet.delay(0.3)) { fall = true }
        }
    }
}

/// List headings (`今天`, `即将举行`) are the reference's 22 pt bold section titles, optionally with a trailing
/// `日历 ›` link; headings inside the event page stay the small secondary group title.
private struct DiscordEventHeading: View {
    let copy: CheinCopy
    var large = false
    var trailing: CheinCopy?
    var action: (() -> Void)?

    @Environment(\.cheinLang) private var lang

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs) {
            if large {
                DiscordText(copy: copy, style: .title2, weight: .bold)
                    .accessibilityAddTraits(.isHeader)
            } else {
                DiscordText(copy: copy, style: .subhead, weight: .semibold, color: CheinColor.textSecondary)
            }
            Spacer(minLength: CheinRadius.xs)
            if let trailing, let action {
                Button(action: action) {
                    HStack(spacing: 2) {
                        Text(trailing.text(lang))
                            .font(.chein(.subhead))
                        Image(systemName: "chevron.right")
                            .font(.chein(.caption, weight: .semibold))
                    }
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
                }
                .buttonStyle(DiscordPress())
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, large ? CheinSpace.titleToContent : CheinSpace.sectionTop)
        .padding(.bottom, large ? CheinRadius.xs : CheinRadius.s)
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

extension ToolbarContent {
    /// Prototype nav icons are separate glass circles; iOS 26 would otherwise wrap the item in one shared capsule.
    @ToolbarContentBuilder
    fileprivate func discordOwnGlass() -> some ToolbarContent {
        if #available(iOS 26.0, macOS 26.0, *) {
            self.sharedBackgroundVisibility(.hidden)
        } else {
            self
        }
    }
}

/// Reference subtitle under 活动 / 日历: the club name is an underlined link to the club page, then an optional count.
private struct DiscordClubSubtitle: View {
    var trailing: CheinCopy?

    @EnvironmentObject private var session: DiscordSession
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Button {
            session.open("club-detail")
        } label: {
            (Text(DiscordData.server.text(lang)).underline(true, color: CheinColor.textTertiary)
                + Text(trailing.map { " · " + $0.text(lang) } ?? ""))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(DiscordPress())
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.s)
    }
}
