import CheinDesign
import CheinRoute
import SwiftUI
#if canImport(QuickLook) && os(iOS)
import QuickLook
#endif
#if canImport(MapKit)
import MapKit
#endif

// MARK: - club-event (活动邀请页) — proto zz-bets-clubs/event.js · reference parity-ref-1220/all/club-event.jpg
//
// Owner 12-19: an invitation is a modal card, never a page. 俱乐部详情 presents it as a sheet; opened as a lane root it
// fills the screen with the same Close on the leading edge. One screen, no scrolling at the default text size; it scrolls
// at accessibility sizes.

struct ClubEventPage: View {
    let state: String
    var clubID: String?
    var params: [String: String] = [:]
    /// Leaves the card (the presenter dismisses it). Nil: the lane root, which pops the session.
    var onClose: (() -> Void)?
    /// Opens another page from the card. Nil: push it on the lane session.
    var onNavigate: ((String, String, [String: String]) -> Void)?

    @EnvironmentObject private var session: L08Session
    @Environment(\.cheinSessionPage) private var sessionPage
    @Environment(\.cheinLang) private var lang
    @Environment(\.openURL) private var openURL

    @State private var shown: String = ""
    @State private var board: L08MeetLive.Board?
    @State private var loading = false
    @State private var guestsShown = false
    @State private var payAsked = false
    @State private var undoAsked = false
    @State private var giveAwayAsked = false
    @State private var calendar: L08CalendarDraft?
    /// What the server last said about 我去 (nil: what the page loaded). Nothing changes before its answer.
    @State private var rsvp: ClubArrivalRSVP?
    @State private var paid = false
    /// `clubMeetupCheckin`: off or unknown means no stamp at all.
    @State private var arrivalOpen = false
    /// 看邀请 from the arrival form.
    @State private var inviteForced = false

    private var source: L08MeetSource { L08MeetSource.current(hosted: sessionPage != nil) }
    private var arrival: any ClubArrivalSource { ClubArrivalSources.current(hosted: sessionPage != nil) }
    private var current: String { shown.isEmpty ? state : shown }
    private var isSample: Bool { if case .sample = source { return true } else { return false } }

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.black.ignoresSafeArea())
            .navigationTitle("")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar { ClubArrivalClose(lang: lang, action: close) }
            .task(id: clubID) {
                await load()
                arrivalOpen = await arrival.isOpen()
            }
            .sheet(isPresented: $guestsShown) { guests }
            .alert(CheinCopy(zh: "支付 \(price)", en: "Pay \(price)").text(lang), isPresented: $payAsked) {
                Button(CheinCopy(zh: "取消", en: "Cancel").text(lang), role: .cancel) {}
                Button(CheinCopy(zh: "支付", en: "Pay").text(lang)) { reply(.pay) }
            } message: {
                Text(refundLine.text(lang))
            }
            .alert(CheinCopy(zh: "不去了？", en: "Not going?").text(lang), isPresented: $undoAsked) {
                Button(CheinCopy(zh: "取消", en: "Cancel").text(lang), role: .cancel) {}
                Button(CheinCopy(zh: "不去了", en: "Not going").text(lang), role: .destructive) { reply(.undo) }
            } message: {
                Text(CheinCopy(zh: "\(price) 原路退回", en: "\(price) goes back the way you paid").text(lang))
            }
            .alert(CheinCopy(zh: "不去了？", en: "Not going?").text(lang), isPresented: $giveAwayAsked) {
                Button(CheinCopy(zh: "取消", en: "Cancel").text(lang), role: .cancel) {}
                Button(CheinCopy(zh: "不去了", en: "Not going").text(lang), role: .destructive) { reply(.undo) }
            } message: {
                Text(CheinCopy(zh: "位子会给排队的第一个人，不能再要回来", en: "Your place goes to the first person waiting. You can't get it back.").text(lang))
            }
            .l08CalendarEditor($calendar)
            .environment(\.colorScheme, .dark)
            .cheinPageColorScheme(.dark)
            .cheinRoleBoundary(fixed: .dark)
            .preferredColorScheme(.dark)
    }

    // MARK: data

    private var price: String { "¥39" }

    private var club: L08MeetClub {
        if let board { return board.club }
        return L08MeetFixture.club
    }

    private var event: L08MeetEvent? {
        switch source {
        case .sample: return L08MeetFixture.invite
        case .unavailable: return nil
        case .live:
            guard let board else { return nil }
            let all = board.upcoming + board.past
            if let id = params["eventId"] ?? params["activityId"], let match = all.first(where: { $0.id == id }) { return match }
            return board.upcoming.first ?? board.past.first
        }
    }

    private var liveState: String {
        guard let event else { return "error" }
        return event.ended ? "ended" : "normal"
    }

    private func load() async {
        guard case .live(let data) = source else { return }
        loading = true
        defer { loading = false }
        switch await L08MeetLive.load(data, clubID: clubID) {
        case .ready(let value):
            board = value
            rsvp = nil
            shown = (value.upcoming.isEmpty && value.past.isEmpty) ? "empty" : ""
        case .signedOut: shown = "signed-out"
        case .gone: shown = "gone"
        case .failed: shown = "error"
        }
    }

    // MARK: layout

    @ViewBuilder private var content: some View {
        switch source {
        case .unavailable:
            CheinUnavailable()
        case .live where loading && board == nil:
            ProgressView().tint(Color.white)
        case .live:
            switch shown {
            case "signed-out":
                L08StateBox(symbol: "person.crop.circle", title: CheinCopy(zh: "登录后查看活动", en: "Log in to see this event"))
            case "gone", "empty":
                L08StateBox(symbol: "calendar", title: CheinCopy(zh: "活动不存在", en: "Event not found"))
            case "error":
                errorBody
            default:
                if let event { card(event, state: shown.isEmpty ? liveState : shown) } else { errorBody }
            }
        case .sample:
            switch current {
            case "error": errorBody
            case "loading": ProgressView().tint(Color.white)
            default: card(L08MeetFixture.invite, state: current)
            }
        }
    }

    private var errorBody: some View {
        L08StateBox(
            symbol: "exclamationmark.triangle",
            title: CheinCopy(zh: "加载失败", en: "Couldn't load"),
            primary: CheinCopy(zh: "重试", en: "Try again"),
            onPrimary: {
                shown = ""
                Task { await load() }
            }
        )
    }

    /// The form follows the clock (from 30 minutes before the start until the end), redrawn every minute.
    private func card(_ event: L08MeetEvent, state: String) -> some View {
        TimelineView(.everyMinute) { context in
            switch form(event, state: state, now: context.date) {
            case .arrival: arrivalCard(event, state: state)
            case .invitation: inviteCard(event, state: state, over: false)
            case .over: inviteCard(event, state: state, over: true)
            }
        }
    }

    private func form(_ event: L08MeetEvent, state: String, now: Date) -> ClubArrivalForm {
        if inviteForced { return state == "ended" || state == "cancelled" ? .over : .invitation }
        if isSample {
            if ClubArrivalStates.arrival.contains(state) { return arrivalOpen ? .arrival : .invitation }
            return state == "ended" || state == "cancelled" ? .over : .invitation
        }
        return ClubArrivalClock.form(now: now, start: event.start, end: event.end, ended: event.ended, switchOn: arrivalOpen)
    }

    // MARK: invitation (phone 1)

    private func baseRSVP(_ event: L08MeetEvent, state: String) -> ClubArrivalRSVP {
        let full = state == "full" || state == "going-full"
        let going: Int? = full ? (event.cap ?? event.going) : event.going.map { $0 + (state == "going" ? 1 : 0) }
        // The waitlist length is a sample number: the data layer has no waitlist field yet.
        return ClubArrivalRSVP(going: going, mine: state == "going" || state == "going-full" || event.reply == .going,
                               queue: isSample && full ? 2 : 0)
    }

    private var refundLine: CheinCopy {
        let start = event?.start ?? sampleStart
        let until = L08MeetDate.copy(start.addingTimeInterval(-24 * 3600), zh: "M月d日 HH:mm", en: "MMM d, HH:mm", zone: event?.zone)
        return CheinCopy(zh: "\(until.zh) 前不去，钱全退", en: "Full refund if you cancel before \(until.en)")
    }

    private func whenLine(_ event: L08MeetEvent) -> CheinCopy {
        CheinCopy(zh: "\(event.dateLine.zh) \(event.timeLine.zh)", en: "\(event.dateLine.en) \(event.timeLine.en)")
    }

    private func shareText(_ event: L08MeetEvent) -> String {
        [event.title.text(lang), CheinShareLink.link("/e/\(event.id)")].compactMap { $0 }.joined(separator: "\n")
    }

    private func inviteCard(_ event: L08MeetEvent, state: String, over: Bool) -> some View {
        let paidEvent = isSample && state == "paid"
        let invite = ClubArrivalInvite(
            title: event.title,
            hostLine: CheinCopy(zh: "\(club.host.zh) · \(club.name.zh)", en: "\(club.host.en) · \(club.name.en)"),
            when: whenLine(event),
            place: event.place,
            cover: event.cover,
            faces: isSample ? Array(L08MeetFixture.faces.prefix(4)) : [],
            cap: event.cap,
            price: paidEvent ? price : nil,
            refundLine: paidEvent ? refundLine : nil,
            full: state == "full" || state == "going-full",
            over: state == "cancelled" ? .cancelled : (over ? .ended : nil),
            // 去过 needs the server's stamped count; only the sample has one.
            went: isSample ? 11 : nil,
            signedIn: state != "signed-out",
            // Only when there is an album source: until the server routes are on, a real build would only reach "not open yet".
            album: CheinData.resolve(MeetupAlbumSource.self) != nil || CheinData.samplesAllowed,
            // The guest list (谁会去) exists only in the sample until the RSVP summary is wired here.
            guestList: isSample,
            replyPlace: replyPlace,
            share: shareText(event)
        )
        return ClubArrivalInvitationView(invite: invite, rsvp: rsvp ?? baseRSVP(event, state: state)) { action in
            act(action, event: event, state: state)
        }
    }

    private var replyPlace: ClubArrivalReplyPlace {
        if case .live = source { return ClubArrivalReplyPlace.of(live: true) }
        return ClubArrivalReplyPlace.of(live: false)
    }

    private static let replies: [ClubArrivalInviteAction] = [.going, .queue, .pay, .undo, .unqueue]

    private func act(_ action: ClubArrivalInviteAction, event: L08MeetEvent, state: String) {
        if replyPlace == .topicPage, Self.replies.contains(action) {
            // No RSVP write yet: the reply is given on the session's topic page (the existing registration flow);
            // the count reloads from the server when the card opens again.
            navigate("topic-detail", state: "club-session", params: ["id": event.id, "via": "session", "clubId": club.id])
            return
        }
        switch action {
        case .going, .queue: reply(action)
        case .pay: payAsked = true
        case .undo:
            let now = rsvp ?? baseRSVP(event, state: state)
            if paid {
                undoAsked = true
            } else if now.undoNeedsAsking(paid: false) {
                giveAwayAsked = true
            } else {
                reply(.undo)
            }
        case .unqueue: reply(.unqueue)
        case .calendar: addToCalendar(event)
        case .maps: openMaps(event)
        case .guests: if isSample { guestsShown = true }
        case .next: navigate("club-calendar", state: "normal", params: ["clubId": club.id])
        case .login: navigate("login", state: "normal", params: ["back": "club-event"])
        case .album: navigate("meetup-album", state: "normal", params: ["meetupId": event.id, "clubId": club.id])
        }
    }

    /// Sends the change; the count, the faces and the colour change only with the answer.
    private func reply(_ kind: ClubArrivalInviteAction) {
        guard let event else { return }
        var next = rsvp ?? baseRSVP(event, state: current)
        guard next.ask() else { return }
        rsvp = next
        Task { @MainActor in
            // No RSVP write in the data layer yet: only the sample answers (live 我去 goes to the topic page).
            var answer = ClubArrivalRSVP.Reply.refused
            #if DEBUG
            if isSample { answer = await ClubArrivalSampleRSVP.answer(kind, to: next) }
            #endif
            var done = rsvp ?? next
            done.apply(answer)
            rsvp = done
            if case .accepted = answer {
                if kind == .pay { paid = true }
                if kind == .undo { paid = false }
            }
        }
    }

    // MARK: arrival (phones 2 and 3)

    private func arrivalCard(_ event: L08MeetEvent, state: String) -> some View {
        ClubArrivalPanel(
            eventID: event.id,
            title: event.title,
            place: event.place,
            startLine: whenLine(event),
            cover: event.cover,
            glyph: sealGlyph(event),
            // The data layer has no event zone yet: the sample's Shanghai, else the phone's.
            zone: ClubArrivalClock.zone(event: isSample ? ClubArrivalStates.sampleZone : nil),
            seed: isSample ? ClubArrivalStates.seed(state) : nil,
            startsWithCode: isSample && (state == "code" || state == "wrong-code"),
            startsWrong: isSample && state == "wrong-code",
            signedUp: isSample ? state != "not-signed-up" : (event.reply.map { $0 == .going } ?? true),
            source: arrival,
            exit: { exit in
                switch exit {
                case .tonight: navigate("topic-detail", state: "club-session", params: ["id": event.id, "via": "session", "clubId": club.id])
                case .nextEvent: navigate("club-calendar", state: "normal", params: ["clubId": club.id])
                case .invitation: inviteForced = true
                case .login: navigate("login", state: "normal", params: ["back": "club-event"])
                case .meetingPoint: openMaps(event)
                case .settings: openSettings()
                }
            }
        )
        .id(state)
    }

    /// The topic seal: the prototype's 夜 for the sample night walk, else the title's first character.
    private func sealGlyph(_ event: L08MeetEvent) -> String {
        if isSample { return "夜" }
        return String(event.title.zh.prefix(1))
    }

    private func addToCalendar(_ event: L08MeetEvent) {
        let start = event.start ?? sampleStart
        calendar = L08CalendarDraft(
            title: event.title.text(lang),
            start: start,
            end: event.end ?? start.addingTimeInterval(2 * 3600),
            location: event.place.text(lang)
        )
    }

    private var sampleStart: Date {
        L08MeetDate.parse("2026-12-20 19:30") ?? Date()
    }

    private func openMaps(_ event: L08MeetEvent) {
        let query = event.place.text(lang).addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        guard let url = URL(string: "maps://?q=\(query)") else { return }
        #if os(iOS)
        UIApplication.shared.open(url)
        #endif
    }

    private func openSettings() {
        #if os(iOS)
        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
        #endif
    }

    private func close() {
        if let onClose { onClose() } else { session.back() }
    }

    private func navigate(_ page: String, state: String, params: [String: String]) {
        if let onNavigate {
            onNavigate(page, state, params)
        } else {
            session.open(page, state: state, clubID: params["clubId"] ?? params["id"], params: params)
        }
    }

    // MARK: sheets

    private var guests: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    L08Group {
                        ForEach(Array(L08MeetFixture.people.prefix(L08MeetFixture.invite.going ?? 0).enumerated()), id: \.offset) { index, name in
                            CheinPaperRow(
                                name,
                                subtitle: index == 0 ? CheinCopy(zh: "主理人", en: "Host").text(lang)
                                    : (index < 3 ? CheinCopy(zh: "俱乐部成员", en: "Club member").text(lang) : nil),
                                separator: index == 0 ? nil : 68,
                                minHeight: 64,
                                action: {
                                    guestsShown = false
                                    navigate("friend-profile", state: "normal", params: ["name": name])
                                }
                            ) {
                                L08Face(path: L08MeetFixture.faces[index % L08MeetFixture.faces.count], side: 40)
                            }
                        }
                    }
                }
                .padding(.top, 8)
            }
            .background(CheinPaper.ground.ignoresSafeArea())
            .navigationTitle(CheinCopy(zh: "谁会去", en: "Who's going").text(lang))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar { L08MeetClose(lang: lang) { guestsShown = false } }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationBackground(CheinPaper.ground)
    }
}

// MARK: - club-calendar (俱乐部日历) — ui2-1222 round 5: the dates are the pictures (ClubDatesViews.swift)
//
// Keeps the data loading, the routes and the .ics writer. There is no calendar feed, so the page never says
// 订阅 / 已订阅: the add sheet hands the ticked events to the system calendar (Apple's own Add All screen).

struct ClubCalendarPage: View {
    let state: String
    var clubID: String?

    @EnvironmentObject private var session: L08Session
    @Environment(\.cheinSessionPage) private var sessionPage
    @Environment(\.cheinLang) private var lang

    @State private var shown: String = ""
    @State private var board: L08MeetLive.Board?
    @Environment(\.l08Root) private var isRoot
    @State private var addShown = false
    @State private var picks: Set<String> = []
    @State private var pendingAdd: [ClubDatesItem] = []
    @State private var preview: URL?
    /// `POST /api/club/calendar/sessions` by month when the app registers `ClubDatesSessionsData`; empty: club-events.
    @State private var sessionMonths: [String: [ClubDatesItem]] = [:]
    @State private var monthOrder: [String] = []
    /// The month of the event that was opened: coming back reads only that month again.
    @State private var returningMonth: String?

    private var sessionItems: [ClubDatesItem]? {
        monthOrder.isEmpty ? nil : ClubDatesSessions.shown(sessionMonths, order: monthOrder,
                                                            shownMonths: ClubDatesSessions.months(around: now))
    }

    private var source: L08MeetSource { L08MeetSource.current(hosted: sessionPage != nil) }
    private var current: String {
        // Live, before the first read lands: the skeleton, never the head with the fixture club.
        if case .live = source, board == nil, shown.isEmpty { return "loading" }
        let value = shown.isEmpty ? state : shown
        // Old state ids: `subscribed` shows the same page as normal; `add` and `past` are the normal page too.
        return ["subscribed", "add", "past"].contains(value) ? "normal" : value
    }

    private var club: L08MeetClub { board?.club ?? L08MeetFixture.club }
    private var upcoming: [ClubDatesItem] {
        #if DEBUG
        if case .sample = source { return current == "empty" ? [] : ClubDatesFixture.upcoming }
        #endif
        if case .sample = source { return current == "empty" ? [] : L08MeetFixture.upcoming.map { ClubDatesItem(event: $0) } }
        if let sessionItems { return sessionItems.filter { !$0.event.ended } }
        return (board?.upcoming ?? []).map { ClubDatesItem(event: $0, timeZone: $0.zone) }
    }
    private var past: [ClubDatesItem] {
        #if DEBUG
        if case .sample = source { return current == "empty" ? [] : ClubDatesFixture.past }
        #endif
        if case .sample = source { return current == "empty" ? [] : L08MeetFixture.past.map { ClubDatesItem(event: $0) } }
        if let sessionItems { return sessionItems.filter { $0.event.ended } }
        // The club-events feed does not say whether I was there: `attended` stays nil (grey, no word).
        return (board?.past ?? []).map { ClubDatesItem(event: $0, timeZone: $0.zone) }
    }
    private var now: Date {
        #if DEBUG
        if case .sample = source { return ClubDatesFixture.now }
        #endif
        return Date()
    }
    private var canAddAny: Bool { current == "normal" && upcoming.contains(where: ClubDatesRules.canAdd) }

    var body: some View {
        page
            .background(CheinPaper.ground.ignoresSafeArea())
            .navigationTitle(CheinCopy(zh: "俱乐部日历", en: "Club calendar").text(lang))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                if !isRoot || CheinRoute.hasExit {
                    ToolbarItem(placement: .l08Lead) { L08Back { session.back() } }
                }
                if !["loading", "gone"].contains(current) {
                    ToolbarItem(placement: .principal) { ClubDatesClubButton(club: club) { openClub() } }
                }
                if canAddAny {
                    ToolbarItem(placement: .primaryAction) {
                        Button { openAdd() } label: {
                            Image(systemName: "calendar.badge.plus")
                        }
                        .accessibilityLabel(Text(CheinCopy(zh: "添加到日历", en: "Add to Calendar").text(lang)))
                    }
                }
            }
            .task(id: clubID) {
                // The old page kept a "subscribed" flag after only opening a file; it is gone, and so is its value.
                UserDefaults.standard.removeObject(forKey: "l08.calendar.subscribed")
                await load()
            }
            .refreshable { await load() }
            .onAppear { if state == "add", canAddAny { openAdd() } }
            .sheet(isPresented: $addShown, onDismiss: handOver) {
                ClubDatesAddSheet(items: upcoming, picks: $picks, onClose: { addShown = false }) { chosen in
                    pendingAdd = chosen
                    addShown = false
                }
            }
            #if canImport(QuickLook) && os(iOS)
            .quickLookPreview($preview)
            #endif
            .environment(\.colorScheme, .dark)
            .cheinPageColorScheme(.dark)
            .cheinRoleBoundary(fixed: .dark)
            .preferredColorScheme(.dark)
    }

    private func load() async {
        guard case .live(let data) = source else { return }
        if board == nil { shown = "loading" }
        switch await L08MeetLive.load(data, clubID: clubID) {
        case .ready(let value):
            board = value
            if let calendar = CheinData.resolve(ClubDatesSessionsData.self) {
                await loadSessions(calendar, clubID: value.club.id)
                return
            }
            shown = (value.upcoming.isEmpty && value.past.isEmpty) ? "empty" : "normal"
        case .signedOut: shown = "signed-out"
        case .gone: shown = "gone"
        case .failed:
            // A failed refresh keeps the calendar on screen; the error page is only for the first read.
            if board == nil { shown = "error" }
        }
    }

    /// The calendar months, all at the same time and kept in month order. Coming back from an event reads only that
    /// event's month. A failed refresh keeps the list on screen; with nothing on screen yet, no half list either.
    private func loadSessions(_ calendar: ClubDatesSessionsData, clubID: String) async {
        let now = Date()
        let first = monthOrder.isEmpty
        var months = ClubDatesSessions.readMonths(around: now)
        if let month = returningMonth, !first, monthOrder.contains(month) { months = [month] }
        returningMonth = nil
        let reads: [Int: ClubDatesMonthRead] = await withTaskGroup(of: (Int, ClubDatesMonthRead).self) { group in
            for (index, month) in months.enumerated() {
                group.addTask { @MainActor in
                    let load = await calendar.clubDatesSessions(clubID: clubID, month: month)
                    return (index, ClubDatesSessions.read(load, clubID: clubID, month: month))
                }
            }
            var out: [Int: ClubDatesMonthRead] = [:]
            for await (index, read) in group { out[index] = read }
            return out
        }
        var next = sessionMonths
        for (index, month) in months.enumerated() {
            switch reads[index] ?? .failed(nil) {
            case .rows(let rows): next[month] = rows.compactMap { ClubDatesSessions.item($0, now: now) }
            case .empty: next[month] = []
            case .failed(let message):
                if first { shown = ClubDatesSessions.state(for: message) }
                return
            }
        }
        sessionMonths = next
        if first { monthOrder = months }
        let all = ClubDatesSessions.shown(next, order: monthOrder, shownMonths: ClubDatesSessions.months(around: now))
        shown = all.isEmpty ? "empty" : "normal"
    }

    @ViewBuilder private var page: some View {
        switch source {
        case .unavailable:
            ScrollView { CheinUnavailable() }
        default:
            ScrollViewReader { reader in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        switch current {
                        case "loading":
                            L08MeetSkeleton()
                        case "signed-out":
                            L08StateBox(symbol: "person.crop.circle", title: CheinCopy(zh: "登录后查看", en: "Log in to view"),
                                        primary: CheinCopy(zh: "登录", en: "Log in"),
                                        onPrimary: { session.open(CheinLink.to("login"), params: ["back": "club-calendar"]) })
                        case "gone":
                            L08StateBox(symbol: "calendar", title: CheinCopy(zh: "俱乐部不存在", en: "Club not found"))
                        case "members-only":
                            L08StateBox(symbol: "lock", title: CheinCopy(zh: "仅限成员", en: "Members only"),
                                        primary: CheinCopy(zh: "查看俱乐部", en: "View club"), onPrimary: { openClub() })
                        case "error":
                            L08StateBox(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "加载失败", en: "Couldn't load"),
                                        primary: CheinCopy(zh: "重试", en: "Retry"), onPrimary: { Task { await load() } })
                        default:
                            if upcoming.isEmpty && past.isEmpty {
                                ClubDatesEmpty()
                            } else {
                                ClubDatesBoard(upcoming: upcoming, past: past, now: now) { openEvent($0) }
                                    .padding(.top, 8)
                            }
                        }
                    }
                }
                .onAppear {
                    if state == "past" { reader.scrollTo(ClubDatesBoard.pastAnchor, anchor: .top) }
                }
            }
        }
    }

    private func openClub() {
        session.open("club-detail", state: "normal", clubID: club.id, params: ["id": club.id])
    }

    /// One event page: the existing route to `club-event` with this event's id (review on #792).
    private func openEvent(_ item: ClubDatesItem) {
        returningMonth = ClubDatesSessions.readMonth(of: item.id, in: sessionMonths)
        session.open("club-event", state: ClubDatesRules.eventState(item), clubID: club.id,
                     params: ["eventId": item.event.id, "clubId": club.id])
    }

    private func openAdd() {
        picks = ClubDatesRules.initialPicks(upcoming)
        pendingAdd = []
        addShown = true
    }

    /// After the sheet is gone: the system calendar preview of the ticked events (Quick Look shows Apple's "Add All").
    private func handOver() {
        let chosen = pendingAdd
        pendingAdd = []
        guard !chosen.isEmpty else { return }
        exportICS(chosen.map(\.event))
    }

    private func exportICS(_ events: [L08MeetEvent]) {
        guard let url = writeICS(events) else {
            session.say(CheinCopy(zh: "时间待定", en: "Time to be announced"))
            return
        }
        preview = url
    }

    private func writeICS(_ events: [L08MeetEvent]) -> URL? {
        guard events.contains(where: { $0.start != nil }) else { return nil }
        let body = L08MeetDate.ics(name: club.name.text(lang), events: events, lang: lang)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("club-\(club.id).ics")
        do {
            try body.data(using: .utf8)?.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }
}

extension L08MeetSource {
    var isSample: Bool {
        if case .sample = self { return true }
        return false
    }
}

/// `ui.skeleton('list')` on the paper ground.
struct L08MeetSkeleton: View {
    @Environment(\.cheinLang) private var lang
    var body: some View {
        L08ListSkeleton()
    }
}

// MARK: - meetup-checkin (到场签到) — reference parity-ref-1220/all/meetup-checkin.jpg

struct MeetupCheckinPage: View {
    let state: String
    var clubID: String?

    @EnvironmentObject private var session: L08Session
    @Environment(\.cheinSessionPage) private var sessionPage
    @Environment(\.cheinLang) private var lang
    @Environment(\.openURL) private var openURL
    @Environment(\.l08Root) private var isRoot

    @State private var shown: String = ""
    @State private var scanning = false
    @State private var stamped = false
    @State private var scanUnsupported = false
    /// O10: one check-in per session, one stamp per check-in (`L08ArrivalLedger`, `L08StampBook`).
    @State private var ledger = L08ArrivalLedger()
    @State private var stamps = L08StampBook()

    private var source: L08MeetSource { L08MeetSource.current(hosted: sessionPage != nil) }
    private var current: String { shown.isEmpty ? state : shown }
    private var near: Bool { ["near", "checked", "leader"].contains(current) }
    private var event: L08MeetEvent { L08MeetFixture.invite }

    var body: some View {
        page
            .background((isArrivalForm ? Color.black : CheinPaper.ground).ignoresSafeArea())
            .navigationTitle(isArrivalForm ? "" : CheinCopy(zh: "到场签到", en: "Check in").text(lang))
            .l08LargeTitle()
            .toolbar {
                if !isRoot || CheinRoute.hasExit {
                    ToolbarItem(placement: .l08Lead) { L08Back { session.back() } }
                }
            }
            #if os(iOS)
            .fullScreenCover(isPresented: $scanning) {
                L08ScanCover(title: CheinCopy(zh: "扫描现场签到码", en: "Scan the on-site code"),
                             onCode: { code in finishScan(code: code) },
                             onClose: { scanning = false })
            }
            .fullScreenCover(isPresented: $stamped) { stampCover }
            #else
            .sheet(isPresented: $stamped) { stampCover }
            #endif
            .alert(CheinCopy(zh: "这台设备不能扫码", en: "This device can't scan codes").text(lang), isPresented: $scanUnsupported) {
                Button(CheinCopy(zh: "好", en: "OK").text(lang), role: .cancel) {}
            } message: {
                Text(CheinCopy(zh: "由主理人签到", en: "Host checks you in").text(lang))
            }
    }

    @ViewBuilder private var page: some View {
        switch source {
        case .live, .unavailable:
            // No player check-in write in the data layer yet: the honest state, never the sample meetup.
            ScrollView { CheinUnavailable() }
        case .sample where current == "loading":
            ProgressView().tint(Color.white)
        case .sample where current != "leader" && current != "no-app":
            arrivalPanel
        case .sample:
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if current == "no-app" {
                        L08StateBox(
                            symbol: "mappin.and.ellipse",
                            title: CheinCopy(zh: "打开 App 签到", en: "Open in app"),
                            detail: CheinCopy(zh: "到场签到", en: "Check in"),
                            primary: CheinCopy(zh: "下载城瘾", en: "Get Chein"),
                            // No toast: the system App Store page is the confirmation.
                            onPrimary: { if let url = URL(string: "itms-apps://apps.apple.com") { openURL(url) } }
                        )
                    } else {
                        map
                        VStack(alignment: .leading, spacing: 3) {
                            Text(event.title.text(lang))
                                .font(.chein(.title3, weight: .bold))
                                .foregroundStyle(CheinPaper.ink)
                            Text(CheinCopy(zh: "\(event.place.zh) · \(event.dateLine.zh) 19:30", en: "\(event.place.en) · \(event.dateLine.en) 19:30").text(lang))
                                .font(.chein(.subhead))
                                .foregroundStyle(CheinPaper.ink3)
                        }
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.top, CheinSpace.side)
                        if current == "leader" { leader } else { member }
                    }
                }
                .padding(.bottom, CheinSpace.sectionTop)
            }
        }
    }

    // MARK: arrival (round 4: the card and the stamp; the leader keeps the view below)

    private var isArrivalForm: Bool { current != "leader" && current != "no-app" }

    private var arrivalPanel: some View {
        ClubArrivalPanel(
            eventID: event.id,
            title: event.title,
            place: event.place,
            startLine: CheinCopy(zh: "\(event.dateLine.zh) 19:30", en: "\(event.dateLine.en) 19:30"),
            cover: event.cover,
            glyph: "夜",
            zone: ClubArrivalClock.zone(event: ClubArrivalStates.sampleZone),
            seed: ClubArrivalStates.seed(current),
            startsWithCode: current == "code" || current == "wrong-code",
            startsWrong: current == "wrong-code",
            signedUp: current != "not-signed-up",
            source: ClubArrivalSources.current(hosted: sessionPage != nil),
            exit: { exit in
                switch exit {
                case .tonight: session.open("topic-detail", state: "club-session", params: ["id": event.id, "via": "session"])
                case .nextEvent: session.open("club-calendar", clubID: clubID ?? L08MeetFixture.club.id)
                case .invitation: session.open("club-event", clubID: clubID ?? L08MeetFixture.club.id, params: ["eventId": event.id])
                case .login: session.open("login", params: ["back": "meetup-checkin"])
                case .meetingPoint: session.say(CheinCopy(zh: "已在地图中打开", en: "Opened in Maps"))
                case .settings: openSettings()
                }
            }
        )
        .id(current)
    }

    // MARK: map

    @ViewBuilder private var map: some View {
        ZStack(alignment: .bottomLeading) {
            #if canImport(MapKit)
            L08MeetMap(near: near)
            #else
            CheinPaper.card
            #endif
            chip
                .padding(CheinRadius.s)
        }
        .frame(height: 260)
        .clipShape(CheinRadius.continuous(24))
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(CheinCopy(zh: "集合点和你的位置", en: "Meeting point and your location").text(lang)))
    }

    private var chip: some View {
        let label: (String, String?) = {
            if near { return (CheinCopy(zh: "已到集合点", en: "At the meeting point").text(lang), "checkmark") }
            if current == "no-location" { return (CheinCopy(zh: "没有位置权限", en: "No location access").text(lang), "exclamationmark.triangle") }
            return (CheinCopy(zh: "距集合点 1.2 公里", en: "1.2 km from the meeting point").text(lang), nil)
        }()
        return HStack(spacing: 6) {
            if let symbol = label.1 {
                Image(systemName: symbol).font(.chein(.footnote, weight: .semibold)).accessibilityHidden(true)
            }
            Text(label.0).font(.chein(.footnote, weight: .semibold))
        }
        .foregroundStyle(CheinPaper.ink)
        .padding(.horizontal, CheinRadius.s)
        .padding(.vertical, 7)
        .background(.ultraThinMaterial, in: Capsule())
        .environment(\.colorScheme, .dark)
    }

    // MARK: member

    /// Reference meetup-checkin: a locked check-in reads as the greyed primary pill (disabled fill), not a live one.
    private func lockedButton(_ title: CheinCopy) -> some View {
        Button(title.text(lang)) {}
            .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
            .disabled(true)
    }

    @ViewBuilder private var member: some View {
        Group {
            switch current {
            case "checked":
                CheinButton(CheinCopy(zh: "今天已签到", en: "Checked in today").text(lang), kind: .secondary, enabled: false) {}
            case "early":
                lockedButton(CheinCopy(zh: "19:00 开放签到", en: "Check-in opens at 19:00"))
            case "no-location":
                CheinButton(CheinCopy(zh: "去设置里打开定位", en: "Turn on location in Settings").text(lang)) { openSettings() }
            default:
                if near {
                    CheinButton(CheinCopy(zh: "签到", en: "Check in").text(lang), haptic: .medium) { startScan() }
                } else {
                    lockedButton(CheinCopy(zh: "未到集合点", en: "Not at the meeting point"))
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, 14)
        L08MeetNote(symbol: "lock.fill", copy: CheinCopy(zh: "只在签到时读取一次位置", en: "Location is read once, at check-in"))
            .padding(.top, CheinRadius.s)
        let count = current == "checked" ? 7 : 6
        L08MeetHeader(title: CheinCopy(zh: "亲临现场勋章", en: "Been There medals"),
                      trailing: CheinCopy(zh: "\(count) 次", en: "\(count) times"))
        medals(levels: Self.visitLevels, count: count, unit: CheinCopy(zh: "次", en: "×"))
    }

    // MARK: leader

    @ViewBuilder private var leader: some View {
        HStack(alignment: .top, spacing: 0) {
            stat("9", CheinCopy(zh: "已签到", en: "Checked in"), dot: CheinPaper.jade)
            stat("13", CheinCopy(zh: "回复我去", en: "Replied going"), dot: nil)
            stat("4", CheinCopy(zh: "还没到", en: "Not here yet"), dot: CheinPaper.warn)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.titleToContent)
        L08MeetHeader(title: CheinCopy(zh: "领队勋章", en: "Leader medals"), trailing: CheinCopy(zh: "已带 7 场", en: "Led 7"))
        medals(levels: Self.leadLevels, count: 7, unit: CheinCopy(zh: "场", en: "led"))
        L08MeetNote(symbol: "info.circle", copy: CheinCopy(zh: "再带 3 场升银章", en: "3 more to Silver"))
            .padding(.top, CheinRadius.s)
        L08MeetHeader(title: CheinCopy(zh: "已签到", en: "Checked in"), trailing: CheinCopy(zh: "9 人", en: "9"))
        L08Group {
            ForEach(0..<5, id: \.self) { index in
                let name = L08MeetFixture.people[index]
                CheinPaperRow(name, subtitle: CheinCopy(zh: "19:\(12 + index * 3) 签到", en: "Checked in 19:\(12 + index * 3)").text(lang),
                              separator: index == 0 ? nil : 70, minHeight: 64,
                              action: { session.open("friend-profile", params: ["name": name]) }) {
                    L08Face(path: L08MeetFixture.faces[index], side: 40)
                }
            }
        }
        CheinButton(CheinCopy(zh: "出示团码", en: "Show group code").text(lang), kind: .secondary, haptic: .light) {
            session.open("club-group-code", clubID: clubID ?? L08MeetFixture.club.id)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.s)
    }

    private func stat(_ value: String, _ label: CheinCopy, dot: Color?) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(verbatim: value)
                .font(.cheinNumber(28, relativeTo: .title))
                .monospacedDigit()
                .foregroundStyle(CheinPaper.ink)
            HStack(spacing: 6) {
                if let dot { Circle().fill(dot).frame(width: 7, height: 7).accessibilityHidden(true) }
                Text(label.text(lang)).font(.chein(.footnote)).foregroundStyle(CheinPaper.ink2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private static let visitLevels: [(L08MeetMedal.Tier, CheinCopy, Int)] = [
        (.bronze, CheinCopy(zh: "铜章", en: "Bronze"), 1), (.silver, CheinCopy(zh: "银章", en: "Silver"), 10),
        (.gold, CheinCopy(zh: "金章", en: "Gold"), 25), (.platinum, CheinCopy(zh: "铂金章", en: "Platinum"), 50)
    ]
    private static let leadLevels: [(L08MeetMedal.Tier, CheinCopy, Int)] = [
        (.bronze, CheinCopy(zh: "铜章", en: "Bronze"), 3), (.silver, CheinCopy(zh: "银章", en: "Silver"), 10),
        (.gold, CheinCopy(zh: "金章", en: "Gold"), 30)
    ]

    private func medals(levels: [(L08MeetMedal.Tier, CheinCopy, Int)], count: Int, unit: CheinCopy) -> some View {
        HStack(spacing: 8) {
            ForEach(Array(levels.enumerated()), id: \.offset) { _, level in
                L08MeetMedal(tier: level.0, title: level.1,
                             need: CheinCopy(zh: "\(level.2) \(unit.zh)", en: "\(level.2) \(unit.en)"),
                             earned: count >= level.2)
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    // MARK: actions

    private func startScan() {
        if L08Scanner.isReady {
            scanning = true
        } else {
            // Review host on the simulator has no scanner: show the result the scan leads to.
            finishScan(code: nil)
        }
    }

    /// The sample attempt for the shown state: the prototype's 200 m ring, 1.2 km when away, check-in open.
    private func attempt(code: String?) -> L08ArrivalAttempt {
        let now = Date()
        return L08ArrivalAttempt(
            now: now,
            opensAt: current == "early" ? now.addingTimeInterval(1800) : now.addingTimeInterval(-1800),
            endsAt: now.addingTimeInterval(7200),
            registered: true,
            distance: current == "no-location" ? nil : (near ? 60 : 1200),
            scannedCode: code
        )
    }

    private func finishScan(code: String?) {
        scanning = false
        let outcome = ledger.checkIn(session: event.id, attempt(code: code))
        guard stamps.earn(session: event.id, from: outcome) else {
            // Duplicate, wrong place, wrong code…: the status shows inline, no second stamp.
            if let next = outcome.pageState { shown = next }
            session.say(outcome.copy)
            return
        }
        Task { @MainActor in
            if code != nil { try? await Task.sleep(for: .milliseconds(450)) }
            stamped = true
        }
    }

    private func openSettings() {
        #if os(iOS)
        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
        #endif
    }

    private var stampCover: some View {
        L08MeetStampCover(
            onDone: {
                stamped = false
                shown = "checked"
                session.say(CheinCopy(zh: "印章已放进护照", en: "Seal added to your passport"))
            }
        )
    }
}

#if canImport(MapKit)
/// The system map (no drawn map): the 200 m ring around the meeting point and the player's position.
private struct L08MeetMap: View {
    let near: Bool
    private static let point = CLLocationCoordinate2D(latitude: 31.2457, longitude: 121.4893)

    var body: some View {
        let me = near
            ? CLLocationCoordinate2D(latitude: 31.2462, longitude: 121.4899)
            : CLLocationCoordinate2D(latitude: 31.2365, longitude: 121.4800)
        Map(initialPosition: .region(MKCoordinateRegion(center: near ? Self.point : CLLocationCoordinate2D(latitude: 31.2415, longitude: 121.4850),
                                                       latitudinalMeters: near ? 900 : 2200, longitudinalMeters: near ? 900 : 2200)),
            interactionModes: []) {
            MapCircle(center: Self.point, radius: 200)
                .foregroundStyle(CheinPaper.jade.opacity(0.18))
                .stroke(CheinPaper.jade, lineWidth: 1.2)
            Annotation("", coordinate: Self.point) {
                Circle()
                    .fill(CheinPaper.seal)
                    .frame(width: 24, height: 24)
                    .overlay {
                        Text(verbatim: "1")
                            .font(.chein(.caption, weight: .bold))
                            .foregroundStyle(CheinPaper.onSeal)
                    }
                    .overlay(Circle().strokeBorder(CheinPaper.ink, lineWidth: 1.5))
            }
            Annotation("", coordinate: me) {
                Circle()
                    .fill(CheinPaper.roamBlue)
                    .frame(width: 16, height: 16)
                    .overlay(Circle().strokeBorder(CheinPaper.ink, lineWidth: 2.5))
            }
        }
        .mapStyle(.standard(pointsOfInterest: .excludingAll))
        .environment(\.colorScheme, .dark)
        .allowsHitTesting(false)
    }
}
#endif

/// `ck-stamp`: the 亲临现场 seal drops in with the stamp spring (signature moment), 完成 + system share.
private struct L08MeetStampCover: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let onDone: () -> Void
    @State private var landed = false

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 60)
            VStack(spacing: 6) {
                Text(CheinCopy(zh: "亲临现场", en: "BEEN THERE").text(lang))
                    .font(.chein(.subhead, weight: .semibold))
                    .tracking(3)
                Text(CheinCopy(zh: "外滩夜行", en: "Bund Night").text(lang))
                    .font(.cheinSerif(32, relativeTo: .largeTitle))
                    .tracking(2)
                Text(verbatim: "12.20 · \(CheinCopy(zh: "上海", en: "Shanghai").text(lang))")
                    .font(.chein(.footnote))
                    .opacity(0.9)
            }
            .foregroundStyle(CheinPaper.onSeal)
            .frame(width: 184, height: 184)
            .background(CheinPaper.seal, in: CheinRadius.continuous(26))
            .overlay(CheinRadius.continuous(20).strokeBorder(CheinPaper.onSeal.opacity(0.9), lineWidth: 3).padding(7))
            .shadow(color: CheinPaper.seal.opacity(0.35), radius: 25, y: 20)
            .rotationEffect(.degrees(-6))
            .scaleEffect(landed || reduceMotion ? 1 : 1.6)
            .opacity(landed || reduceMotion ? 1 : 0)
            .accessibilityHidden(true)
            Text(CheinCopy(zh: "签到成功", en: "Checked in").text(lang))
                .font(.chein(.title1, weight: .bold))
                .foregroundStyle(CheinPaper.ink)
                .padding(.top, 34)
                .accessibilityAddTraits(.isHeader)
            Text(CheinCopy(zh: "第 7 次亲临现场 · 再来 3 次升银章", en: "7th time on site · 3 more to Silver").text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(CheinPaper.ink3)
                .multilineTextAlignment(.center)
                .padding(.top, 6)
            Spacer(minLength: CheinSpace.sectionTop)
            VStack(spacing: 10) {
                CheinButton(CheinCopy(zh: "完成", en: "Done").text(lang), haptic: .success, action: onDone)
                ShareLink(item: CheinCopy(zh: "我在外滩夜行现场 · 亲临现场 · 12.20 · 上海", en: "I was at Bund Night Walk · Been There · 12.20 · Shanghai").text(lang)) {
                    Text(CheinCopy(zh: "分享", en: "Share").text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                        .background(CheinPaper.raised, in: Capsule())
                }
                .buttonStyle(CheinPressStyle(.pill))
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.side)
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(CheinPaper.ground.ignoresSafeArea())
        .onAppear {
            withAnimation(.spring(response: 0.42, dampingFraction: 0.62)) { landed = true }
        }
        .sensoryFeedback(.success, trigger: landed)
    }
}

// MARK: - Previews (one per prototype state)

#Preview("club-event normal") { L08Screen(pageID: "club-event", state: "normal") }
#Preview("club-event going") { L08Screen(pageID: "club-event", state: "going") }
#Preview("club-event paid") { L08Screen(pageID: "club-event", state: "paid") }
#Preview("club-event full") { L08Screen(pageID: "club-event", state: "full") }
#Preview("club-event ended") { L08Screen(pageID: "club-event", state: "ended") }
#Preview("club-event cancelled") { L08Screen(pageID: "club-event", state: "cancelled") }
#Preview("club-event error") { L08Screen(pageID: "club-event", state: "error") }

#Preview("club-calendar normal") { L08Screen(pageID: "club-calendar", state: "normal") }
#Preview("club-calendar add") { L08Screen(pageID: "club-calendar", state: "add") }
#Preview("club-calendar past") { L08Screen(pageID: "club-calendar", state: "past") }
#Preview("club-calendar empty") { L08Screen(pageID: "club-calendar", state: "empty") }
#Preview("club-calendar loading") { L08Screen(pageID: "club-calendar", state: "loading") }

#Preview("meetup-checkin normal") { L08Screen(pageID: "meetup-checkin", state: "normal") }
#Preview("meetup-checkin near") { L08Screen(pageID: "meetup-checkin", state: "near") }
#Preview("meetup-checkin checked") { L08Screen(pageID: "meetup-checkin", state: "checked") }
#Preview("meetup-checkin early") { L08Screen(pageID: "meetup-checkin", state: "early") }
#Preview("meetup-checkin no-location") { L08Screen(pageID: "meetup-checkin", state: "no-location") }
#Preview("meetup-checkin no-app") { L08Screen(pageID: "meetup-checkin", state: "no-app") }
#Preview("meetup-checkin leader") { L08Screen(pageID: "meetup-checkin", state: "leader") }
