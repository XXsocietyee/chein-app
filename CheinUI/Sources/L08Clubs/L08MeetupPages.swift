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

    @State private var shown: String = ""
    @State private var board: L08MeetLive.Board?
    @State private var loading = false
    @State private var guestsShown = false
    @State private var replyShown = false
    @State private var payAsked = false
    @State private var calendar: L08CalendarDraft?

    private var source: L08MeetSource { L08MeetSource.current(hosted: sessionPage != nil) }
    private var current: String { shown.isEmpty ? state : shown }

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(CheinPaper.ground.ignoresSafeArea())
            .navigationTitle("")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar { L08MeetClose(lang: lang, action: close) }
            .task(id: clubID) { await load() }
            .sheet(isPresented: $guestsShown) { guests }
            .sheet(isPresented: $replyShown) { reply }
            .alert(CheinCopy(zh: "支付 \(price)", en: "Pay \(price)").text(lang), isPresented: $payAsked) {
                Button(CheinCopy(zh: "取消", en: "Cancel").text(lang), role: .cancel) {}
                Button(CheinCopy(zh: "支付", en: "Pay").text(lang)) {
                    shown = "going"
                    session.say(CheinCopy(zh: "已报名 · 票在票夹里", en: "You're in · ticket is in Tickets"))
                }
            } message: {
                Text(CheinCopy(zh: "将通过微信支付付款。开始前 24 小时可退。", en: "Paid with WeChat Pay. Refundable until 24 h before.").text(lang))
            }
            .l08CalendarEditor($calendar)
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
            ProgressView().tint(CheinPaper.ink2)
        case .live:
            switch shown {
            case "signed-out":
                L08StateBox(symbol: "person.crop.circle", title: CheinCopy(zh: "登录后查看活动", en: "Log in to see this event"))
            case "gone", "empty":
                L08StateBox(symbol: "calendar", title: CheinCopy(zh: "这场活动不在了", en: "This event is no longer available"))
            case "error":
                errorBody
            default:
                if let event { card(event, state: shown.isEmpty ? liveState : shown) } else { errorBody }
            }
        case .sample:
            if current == "error" { errorBody } else { card(L08MeetFixture.invite, state: current) }
        }
    }

    private var linkPill: some View {
        Group {
            if case .sample = source {
                pill("chein.app/e/7K3Q")
            } else if let event, let link = CheinShareLink.link("/e/\(event.id)") {
                pill(link.replacingOccurrences(of: "https://", with: ""))
            }
        }
    }

    private func pill(_ text: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: "lock.fill").font(.chein(.caption)).accessibilityHidden(true)
            Text(verbatim: text).font(.chein(.footnote)).lineLimit(1)
        }
        .foregroundStyle(CheinPaper.ink2)
        .padding(.horizontal, 14)
        .padding(.vertical, 5)
        .background(CheinPaper.raised, in: Capsule())
        .frame(maxWidth: .infinity)
        .padding(.bottom, CheinRadius.s)
    }

    private var errorBody: some View {
        VStack(spacing: 0) {
            linkPill
            L08StateBox(
                symbol: "exclamationmark.triangle",
                title: CheinCopy(zh: "活动没能打开", en: "Couldn't open the event"),
                detail: CheinCopy(zh: "网络开小差了，请稍后重试", en: "Network hiccup. Try again in a moment."),
                primary: CheinCopy(zh: "重新加载", en: "Reload"),
                onPrimary: {
                    shown = ""
                    Task { await load() }
                }
            )
            Spacer(minLength: 0)
        }
    }

    private func card(_ event: L08MeetEvent, state: String) -> some View {
        ViewThatFits(in: .vertical) {
            cardBody(event, state: state, fill: true)
            ScrollView { cardBody(event, state: state, fill: false) }
        }
    }

    private func cardBody(_ event: L08MeetEvent, state: String, fill: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            linkPill
            cover(event, state: state)
            clubRow
                .padding(.top, CheinSpace.side)
            Text(event.title.text(lang))
                .font(.chein(.title1, weight: .bold))
                .foregroundStyle(CheinPaper.ink)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, 8)
                .accessibilityAddTraits(.isHeader)
            facts(event)
                .padding(.top, CheinSpace.side)
            whoRow(event, state: state)
                .padding(.top, 14)
            if fill { Spacer(minLength: 8) } else { Color.clear.frame(height: CheinSpace.titleToContent) }
            dock(event, state: state)
        }
        .padding(.bottom, CheinRadius.s)
    }

    private func cover(_ event: L08MeetEvent, state: String) -> some View {
        CheinPaperStamp(border: 11) {
            L08Photo(path: event.cover)
        }
        .frame(height: 262)
        .overlay(alignment: .topLeading) { tag(state).padding(22) }
        .overlay(alignment: .bottomTrailing) {
            CheinPaperSeal(sealGlyph(event), size: 40, angle: -6)
                .padding(22)
        }
        .padding(.horizontal, CheinSpace.side)
    }

    /// The topic seal: the prototype's 夜 for the sample night walk, else the title's first character.
    private func sealGlyph(_ event: L08MeetEvent) -> String {
        if case .sample = source { return "夜" }
        return String(event.title.zh.prefix(1))
    }

    @ViewBuilder private func tag(_ state: String) -> some View {
        let label: (String, Color)? = {
            switch state {
            case "cancelled": return (CheinCopy(zh: "已取消", en: "Cancelled").text(lang), CheinPaper.danger)
            case "ended": return (CheinCopy(zh: "已结束", en: "Ended").text(lang), CheinPaper.ink3)
            case "full": return (CheinCopy(zh: "已满 · 可候补", en: "Full · waitlist open").text(lang), CheinPaper.warn)
            case "going": return (CheinCopy(zh: "你会去", en: "You're going").text(lang), CheinPaper.jade)
            default: return nil
            }
        }()
        if let label {
            CheinPaperDot(label.0, color: label.1)
                .foregroundStyle(CheinPaper.ink)
                .padding(.horizontal, 11)
                .padding(.vertical, 5)
                .background(.ultraThinMaterial, in: Capsule())
                .environment(\.colorScheme, .dark)
        }
    }

    private var clubRow: some View {
        Button { navigate("club-detail", state: "guest", params: ["id": club.id]) } label: {
            HStack(spacing: CheinRadius.s) {
                L08Thumb(path: club.logo, width: 36, height: 36, radius: 10)
                VStack(alignment: .leading, spacing: 1) {
                    Text(club.name.text(lang))
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink)
                    Text(CheinCopy(zh: "\(club.host.zh) 邀请你", en: "\(club.host.en) invited you").text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinPaper.ink3)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink3)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: CheinHit.minimum)
            .padding(.horizontal, CheinSpace.side)
            .contentShape(Rectangle())
        }
        .buttonStyle(L08PressStyle())
        .accessibilityLabel(Text(CheinCopy(zh: "打开\(club.name.zh)", en: "Open \(club.name.en)").text(lang)))
    }

    private func facts(_ event: L08MeetEvent) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            if !event.dateLine.zh.isEmpty {
                fact(symbol: "calendar", title: event.dateLine, detail: event.timeLine)
            }
            Button { openMaps(event) } label: {
                fact(symbol: "mappin.and.ellipse", title: event.place, detail: event.address)
                    .contentShape(Rectangle())
            }
            .buttonStyle(L08PressStyle())
            .accessibilityHint(Text(CheinCopy(zh: "在地图中打开", en: "Opens in Maps").text(lang)))
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func fact(symbol: String, title: CheinCopy, detail: CheinCopy) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: CheinRadius.s) {
            Image(systemName: symbol)
                .font(.chein(.body))
                .foregroundStyle(CheinPaper.accent)
                .frame(width: 20)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title.text(lang))
                    .font(.chein(.body, weight: .medium))
                    .foregroundStyle(CheinPaper.ink)
                if !detail.text(lang).isEmpty {
                    Text(detail.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinPaper.ink3)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func whoRow(_ event: L08MeetEvent, state: String) -> some View {
        let going = (event.going ?? 0) + (state == "going" ? 1 : 0)
        let line: CheinCopy? = {
            guard event.going != nil else { return nil }
            if state == "full" { return CheinCopy(zh: "\(going) 人去 · 名额已满", en: "\(going) going · full") }
            if state == "ended" { return CheinCopy(zh: "\(going) 人去过", en: "\(going) went") }
            if let cap = event.cap { return CheinCopy(zh: "\(going) 人去 · 还有 \(max(0, cap - going)) 个名额", en: "\(going) going · \(max(0, cap - going)) spots left") }
            return CheinCopy(zh: "\(going) 人报名", en: "\(going) signed up")
        }()
        if let line {
            let sample: Bool = { if case .sample = source { return true } else { return false } }()
            Button { if sample { guestsShown = true } } label: {
                HStack(spacing: 10) {
                    if sample {
                        L08MeetFaces(paths: Array(L08MeetFixture.faces.prefix(5)), more: max(0, going - 5))
                    }
                    Text(line.text(lang))
                        .font(.chein(.subhead, weight: .medium))
                        .foregroundStyle(CheinPaper.ink)
                }
                .frame(minHeight: CheinHit.minimum)
                .padding(.horizontal, CheinSpace.side)
                .contentShape(Rectangle())
            }
            .buttonStyle(L08PressStyle())
            .disabled(!sample)
            .accessibilityHint(sample ? Text(CheinCopy(zh: "查看谁会去", en: "See who's going").text(lang)) : Text(""))
        }
    }

    private func dock(_ event: L08MeetEvent, state: String) -> some View {
        VStack(spacing: 10) {
            Text(terms(state).text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinPaper.ink3)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .fixedSize(horizontal: false, vertical: true)
            CheinButton(primaryTitle(state).text(lang)) { primary(event, state: state) }
            // Only when there is an album source: until the server routes are on, a real build would only reach "not open yet".
            if state == "ended", CheinData.resolve(MeetupAlbumSource.self) != nil || CheinData.samplesAllowed {
                CheinButton(CheinCopy(zh: "看相册", en: "View album").text(lang), kind: .secondary, haptic: .light) {
                    navigate("meetup-album", state: "normal", params: ["meetupId": event.id, "clubId": club.id])
                }
            }
            CheinButton(CheinCopy(zh: "打开俱乐部", en: "Open club").text(lang), kind: .secondary, haptic: .light) {
                navigate("club-detail", state: "guest", params: ["id": club.id])
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func terms(_ state: String) -> CheinCopy {
        switch state {
        case "paid": CheinCopy(zh: "\(price) / 人 · 开始前 24 小时可退", en: "\(price) / person · refundable until 24 h before")
        case "full": CheinCopy(zh: "有人取消会按顺序补上", en: "You'll move up if someone drops out")
        case "going": CheinCopy(zh: "开始前 2 小时提醒你", en: "We'll remind you 2 h before")
        case "ended": CheinCopy(zh: "照片墙仅来过的人可见", en: "Photo wall: attendees only")
        case "cancelled": CheinCopy(zh: "已付款原路退回", en: "Payments are refunded")
        default: CheinCopy(zh: "回复即同意《用户协议》《隐私政策》", en: "By replying you agree to the Terms and Privacy Policy")
        }
    }

    private func primaryTitle(_ state: String) -> CheinCopy {
        switch state {
        case "paid": CheinCopy(zh: "我去 · \(price)", en: "I'm going · \(price)")
        case "full": CheinCopy(zh: "加入候补", en: "Join waitlist")
        case "going": CheinCopy(zh: "加到日历", en: "Add to Calendar")
        case "ended", "cancelled": CheinCopy(zh: "看俱乐部下一场", en: "See the club's next event")
        default: CheinCopy(zh: "我去", en: "I'm going")
        }
    }

    private func primary(_ event: L08MeetEvent, state: String) {
        switch state {
        case "paid":
            payAsked = true
        case "full":
            session.say(CheinCopy(zh: "已加入候补 · 第 2 位", en: "On the waitlist · #2"))
        case "going":
            addToCalendar(event)
        case "ended", "cancelled":
            navigate("club-calendar", state: "normal", params: ["clubId": club.id])
        default:
            if case .live = source {
                // Sign-up runs on the session's topic page (the app's existing registration flow).
                navigate("topic-detail", state: "club-session", params: ["id": event.id, "via": "session", "clubId": club.id])
            } else {
                replyShown = true
            }
        }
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
                    L08Foot(copy: current == "going"
                            ? CheinCopy(zh: "仅回复过的人可见", en: "Visible to people who replied")
                            : CheinCopy(zh: "回复后可见完整名单", en: "Reply to see the full list"))
                        .padding(.top, CheinRadius.s)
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

    private var reply: some View {
        L08MeetReplySheet(
            subtitle: CheinCopy(zh: "\(L08MeetFixture.invite.title.zh) · \(L08MeetFixture.invite.dateLine.zh) 19:30",
                                en: "\(L08MeetFixture.invite.title.en) · \(L08MeetFixture.invite.dateLine.en) 19:30"),
            onClose: { replyShown = false },
            onReplied: {
                replyShown = false
                shown = "going"
                session.say(CheinCopy(zh: "已回复：我去", en: "Replied: going"))
            }
        )
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationBackground(CheinPaper.ground)
    }
}

/// `ev-link-reply`: name + contact capsule fields, the legal line and 回复 docked above the keyboard (review host only:
/// a signed-in player signs up on the session's topic page instead).
private struct L08MeetReplySheet: View {
    @Environment(\.cheinLang) private var lang
    let subtitle: CheinCopy
    let onClose: () -> Void
    let onReplied: () -> Void
    @State private var name = ""
    @State private var phone = ""
    @State private var busy = false
    @FocusState private var nameFocus: Bool
    @FocusState private var phoneFocus: Bool

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: CheinRadius.s) {
                    Text(subtitle.text(lang))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinPaper.ink2)
                        .padding(.bottom, CheinRadius.s)
                    CheinTextField(CheinCopy(zh: "你的名字", en: "Your name").text(lang), text: $name,
                                   helper: CheinCopy(zh: "名单里显示的名字", en: "Name on the guest list").text(lang),
                                   keyboard: .name, focus: $nameFocus, onSubmit: { phoneFocus = true })
                    CheinTextField(CheinCopy(zh: "手机号", en: "Phone").text(lang), text: $phone,
                                   helper: CheinCopy(zh: "用于活动变动通知", en: "For event updates").text(lang),
                                   keyboard: .phone, submitLabel: .done, focus: $phoneFocus)
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, 8)
            }
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 10) {
                    Text(CheinCopy(zh: "回复即同意《用户协议》《隐私政策》", en: "By replying you agree to the Terms and Privacy Policy").text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinPaper.ink3)
                        .multilineTextAlignment(.center)
                    CheinButton(busy ? CheinCopy(zh: "正在回复…", en: "Replying…").text(lang) : CheinCopy(zh: "回复", en: "Reply").text(lang),
                                enabled: !busy && !name.trimmingCharacters(in: .whitespaces).isEmpty) {
                        busy = true
                        Task { @MainActor in
                            try? await Task.sleep(for: .milliseconds(700))
                            busy = false
                            onReplied()
                        }
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, 8)
                .background(CheinPaper.ground)
            }
            .background(CheinPaper.ground.ignoresSafeArea())
            .navigationTitle(CheinCopy(zh: "回复：我去", en: "Reply: going").text(lang))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar { L08MeetClose(lang: lang, action: onClose) }
        }
    }
}

// MARK: - club-calendar (俱乐部日历) — reference parity-ref-1220/all/club-calendar.jpg

struct ClubCalendarPage: View {
    let state: String
    var clubID: String?

    @EnvironmentObject private var session: L08Session
    @Environment(\.cheinSessionPage) private var sessionPage
    @Environment(\.cheinLang) private var lang

    @State private var shown: String = ""
    @State private var board: L08MeetLive.Board?
    @Environment(\.l08Root) private var isRoot
    @State private var subShown = false
    @State private var unsubAsked = false
    @State private var alerts = true
    @State private var preview: URL?
    @State private var calendarFile: URL?
    @AppStorage("l08.calendar.subscribed") private var subscribedClubs: String = ""

    private var source: L08MeetSource { L08MeetSource.current(hosted: sessionPage != nil) }
    private var current: String {
        // Live, before the first read lands: the skeleton, never the head with the fixture club.
        if case .live = source, board == nil, shown.isEmpty { return "loading" }
        return shown.isEmpty ? state : shown
    }

    private var club: L08MeetClub { board?.club ?? L08MeetFixture.club }
    private var upcoming: [L08MeetEvent] {
        if case .sample = source { return current == "empty" ? [] : L08MeetFixture.upcoming }
        return board?.upcoming ?? []
    }
    private var past: [L08MeetEvent] {
        if case .sample = source { return current == "empty" ? [] : L08MeetFixture.past }
        return board?.past ?? []
    }

    private var subscribed: Bool {
        if case .sample = source { return current == "subscribed" }
        return subscribedClubs.split(separator: ",").contains(Substring(club.id))
    }

    var body: some View {
        page
            .background(CheinPaper.ground.ignoresSafeArea())
            .navigationTitle(CheinCopy(zh: "俱乐部日历", en: "Club calendar").text(lang))
            .l08LargeTitle()
            .toolbar {
                if !isRoot || CheinRoute.hasExit {
                    ToolbarItem(placement: .l08Lead) { L08Back { session.back() } }
                }
            }
            .task(id: clubID) { await load() }
            .refreshable { await load() }
            .sheet(isPresented: $subShown) { subscribeSheet }
            .confirmationDialog(CheinCopy(zh: "取消订阅俱乐部日历？", en: "Unsubscribe from the club calendar?").text(lang),
                                isPresented: $unsubAsked, titleVisibility: .visible) {
                Button(CheinCopy(zh: "取消订阅", en: "Unsubscribe").text(lang), role: .destructive) { unsubscribe() }
            }
            #if canImport(QuickLook) && os(iOS)
            .quickLookPreview($preview)
            #endif
    }

    private func load() async {
        guard case .live(let data) = source else { return }
        if board == nil { shown = "loading" }
        switch await L08MeetLive.load(data, clubID: clubID) {
        case .ready(let value):
            board = value
            shown = (value.upcoming.isEmpty && value.past.isEmpty) ? "empty" : "normal"
        case .signedOut: shown = "signed-out"
        case .gone: shown = "gone"
        case .failed: shown = "error"
        }
    }

    @ViewBuilder private var page: some View {
        switch source {
        case .unavailable:
            ScrollView { CheinUnavailable() }
        default:
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    switch current {
                    case "loading":
                        L08MeetSkeleton()
                    case "signed-out":
                        L08StateBox(symbol: "person.crop.circle", title: CheinCopy(zh: "登录后查看俱乐部日历", en: "Log in to see the club calendar"))
                    case "gone":
                        L08StateBox(symbol: "calendar", title: CheinCopy(zh: "俱乐部不存在或已解散", en: "This club no longer exists"))
                    case "error":
                        L08StateBox(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "日历没能加载", en: "Couldn't load the calendar"),
                                    primary: CheinCopy(zh: "重试", en: "Retry"), onPrimary: { Task { await load() } })
                    default:
                        head
                        if upcoming.isEmpty && past.isEmpty {
                            // c7 `ui.empty`: icon tile on rings, one action (订阅俱乐部日历 until subscribed).
                            L08StateTile(
                                symbol: "calendar",
                                title: CheinCopy(zh: "还没有排期", en: "Nothing scheduled yet"),
                                detail: CheinCopy(zh: "新活动发布后会出现在这里", en: "New events will show up here"),
                                primary: subscribed ? nil : CheinCopy(zh: "订阅俱乐部日历", en: "Subscribe to the club calendar"),
                                onPrimary: { subShown = true }
                            )
                        } else {
                            if !upcoming.isEmpty {
                                L08MeetHeader(title: CheinCopy(zh: "接下来", en: "Coming up"),
                                              trailing: CheinCopy(zh: "\(upcoming.count) 场", en: "\(upcoming.count)"))
                                rows(upcoming)
                            }
                            if !past.isEmpty {
                                L08MeetHeader(title: CheinCopy(zh: "过去的活动", en: "Past events"),
                                              trailing: CheinCopy(zh: "\(past.count) 场", en: "\(past.count)"))
                                rows(past)
                            }
                        }
                    }
                }
                .padding(.bottom, CheinSpace.sectionTop)
            }
        }
    }

    private var head: some View {
        HStack(spacing: 14) {
            Button { session.open("club-detail", state: "normal", clubID: club.id, params: ["id": club.id]) } label: {
                L08Thumb(path: club.logo, width: 52, height: 52, radius: 14)
            }
            .buttonStyle(L08PressStyle())
            .accessibilityLabel(Text(CheinCopy(zh: "打开\(club.name.zh)", en: "Open \(club.name.en)").text(lang)))
            VStack(alignment: .leading, spacing: 3) {
                Text(club.name.text(lang))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink2)
                if subscribed {
                    CheinPaperDot(CheinCopy(zh: "已订阅", en: "Subscribed").text(lang), color: CheinPaper.jade)
                } else {
                    Text(headLine.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinPaper.ink3)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button { subShown = true } label: {
                Text(subscribed ? CheinCopy(zh: "已订阅", en: "Subscribed").text(lang) : CheinCopy(zh: "订阅", en: "Subscribe").text(lang))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(subscribed ? CheinPaper.ink : CheinPaper.onPrimary)
                    .padding(.horizontal, 18)
                    .frame(minHeight: 36)
                    .background(subscribed ? CheinPaper.raised : CheinPaper.primary, in: Capsule())
                    .frame(minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
            }
            .buttonStyle(CheinPressStyle(.pill))
        }
        .padding(CheinSpace.side)
        .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, 8)
    }

    private var headLine: CheinCopy {
        if let cadence = club.cadence {
            return CheinCopy(zh: "\(club.members) 名成员 · \(cadence.zh)", en: (club.members == 1 ? "1 member" : "\(club.members) members") + " · \(cadence.en)")
        }
        return CheinCopy(zh: "\(club.members) 名成员", en: club.members == 1 ? "1 member" : "\(club.members) members")
    }

    private func rows(_ events: [L08MeetEvent]) -> some View {
        L08Group {
            ForEach(Array(events.enumerated()), id: \.element.id) { index, event in
                Button { openEvent(event) } label: {
                    HStack(spacing: 14) {
                        L08MeetDateTile(month: event.month, day: event.day)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(event.title.text(lang))
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(CheinPaper.ink)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(event.rowLine.text(lang))
                                .font(.chein(.footnote))
                                .foregroundStyle(CheinPaper.ink3)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        if let reply = event.reply {
                            CheinPaperDot(reply == .going ? CheinCopy(zh: "我去", en: "Going").text(lang) : CheinCopy(zh: "感兴趣", en: "Interested").text(lang),
                                          color: reply == .going ? CheinPaper.jade : CheinPaper.coral)
                        }
                        Image(systemName: "chevron.right")
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(CheinPaper.ink3)
                            .accessibilityHidden(true)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity, minHeight: 72, alignment: .leading)
                    .overlay(alignment: .top) { if index > 0 { CheinPaperHairline(inset: 76) } }
                    .contentShape(Rectangle())
                }
                .buttonStyle(CheinPaperRowPress())
                .contextMenu {
                    Button { openEvent(event) } label: { Label(CheinCopy(zh: "查看活动", en: "View event").text(lang), systemImage: "calendar") }
                    if !event.ended, event.start != nil {
                        Button { exportICS([event]) } label: { Label(CheinCopy(zh: "加到日历", en: "Add to Calendar").text(lang), systemImage: "calendar.badge.plus") }
                    }
                }
            }
        }
    }

    private func openEvent(_ event: L08MeetEvent) {
        session.open("topic-detail", state: event.topicState, clubID: club.id,
                     params: ["id": event.id, "via": "session", "clubId": club.id])
    }

    // MARK: subscribe

    private var subscribeSheet: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    L08Group {
                        CheinPaperRow(
                            CheinCopy(zh: "订阅到 iOS 日历", en: "Add to iOS Calendar").text(lang),
                            subtitle: subscribeDetail.text(lang),
                            action: subscribe
                        ) { CheinPaperLeadIcon("calendar", tint: CheinPaper.accent) }
                        if let file = calendarFile {
                            ShareLink(item: file) {
                                CheinPaperRow(CheinCopy(zh: "分享日历文件", en: "Share calendar file").text(lang), chevron: false, separator: 70) {
                                    CheinPaperLeadIcon("square.and.arrow.up", tint: CheinPaper.ink)
                                }
                            }
                            .buttonStyle(CheinPaperRowPress())
                        }
                        if case .sample = source {
                            HStack(spacing: 14) {
                                CheinPaperLeadIcon("bell", tint: CheinPaper.ink)
                                Toggle(CheinCopy(zh: "新活动通知", en: "New event alerts").text(lang), isOn: $alerts)
                                    .toggleStyle(.chein)
                                    .font(.chein(.body, weight: .medium))
                                    .foregroundStyle(CheinPaper.ink)
                            }
                            .padding(.horizontal, 16)
                            .frame(minHeight: 68)
                            .overlay(alignment: .top) { CheinPaperHairline(inset: 70) }
                        }
                    }
                    if subscribed {
                        L08DangerButton(title: CheinCopy(zh: "取消订阅", en: "Unsubscribe")) {
                            unsubAsked = true
                        }
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.top, CheinSpace.side)
                    }
                }
                .padding(.top, 8)
            }
            .background(CheinPaper.ground.ignoresSafeArea())
            .navigationTitle(CheinCopy(zh: "订阅俱乐部日历", en: "Subscribe to the club calendar").text(lang))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar { L08MeetClose(lang: lang) { subShown = false } }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(CheinPaper.ground)
        .onAppear { calendarFile = writeICS(upcoming) }
    }

    private var subscribeDetail: CheinCopy {
        if case .sample = source { return CheinCopy(zh: "新活动自动同步", en: "New events sync automatically") }
        let count = upcoming.filter { $0.start != nil }.count
        return CheinCopy(zh: "添加接下来的 \(count) 场", en: "Adds the next \(count) events")
    }

    private func subscribe() {
        subShown = false
        if case .sample = source {
            shown = "subscribed"
            session.say(CheinCopy(zh: "已订阅俱乐部日历", en: "Subscribed to the club calendar"))
            return
        }
        exportICS(upcoming)
        var ids = Set(subscribedClubs.split(separator: ",").map(String.init))
        ids.insert(club.id)
        subscribedClubs = ids.sorted().joined(separator: ",")
    }

    private func unsubscribe() {
        subShown = false
        if case .sample = source {
            shown = "normal"
        } else {
            subscribedClubs = subscribedClubs.split(separator: ",").map(String.init).filter { $0 != club.id }.joined(separator: ",")
        }
        session.say(CheinCopy(zh: "已取消订阅", en: "Unsubscribed"))
    }

    /// The system calendar preview of an .ics file (Quick Look shows Apple's "Add All").
    private func exportICS(_ events: [L08MeetEvent]) {
        guard let url = writeICS(events) else {
            session.say(CheinCopy(zh: "这些活动还没有确定时间", en: "These events have no time yet"))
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
            .background(CheinPaper.ground.ignoresSafeArea())
            .navigationTitle(CheinCopy(zh: "到场签到", en: "Check in").text(lang))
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
                Text(CheinCopy(zh: "请让主理人在现场为你签到", en: "Ask the host to check you in on site").text(lang))
            }
    }

    @ViewBuilder private var page: some View {
        switch source {
        case .live, .unavailable:
            // No player check-in write in the data layer yet: the honest state, never the sample meetup.
            ScrollView { CheinUnavailable() }
        case .sample:
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if current == "no-app" {
                        L08StateBox(
                            symbol: "mappin.and.ellipse",
                            title: CheinCopy(zh: "在城瘾 App 里签到", en: "Check in with the Chein app"),
                            detail: CheinCopy(zh: "到场签到，领「亲临现场」印章", en: "Check in on site to earn the Been There seal"),
                            primary: CheinCopy(zh: "下载城瘾", en: "Get Chein"),
                            onPrimary: { session.say(CheinCopy(zh: "正在打开 App Store", en: "Opening the App Store")) }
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
            if near { return (CheinCopy(zh: "你在集合点 200 米内", en: "You're within 200 m").text(lang), "checkmark") }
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
                    lockedButton(CheinCopy(zh: "到集合点 200 米内可签到", en: "Check in within 200 m of the meeting point"))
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
#Preview("club-calendar subscribed") { L08Screen(pageID: "club-calendar", state: "subscribed") }
#Preview("club-calendar empty") { L08Screen(pageID: "club-calendar", state: "empty") }
#Preview("club-calendar loading") { L08Screen(pageID: "club-calendar", state: "loading") }

#Preview("meetup-checkin normal") { L08Screen(pageID: "meetup-checkin", state: "normal") }
#Preview("meetup-checkin near") { L08Screen(pageID: "meetup-checkin", state: "near") }
#Preview("meetup-checkin checked") { L08Screen(pageID: "meetup-checkin", state: "checked") }
#Preview("meetup-checkin early") { L08Screen(pageID: "meetup-checkin", state: "early") }
#Preview("meetup-checkin no-location") { L08Screen(pageID: "meetup-checkin", state: "no-location") }
#Preview("meetup-checkin no-app") { L08Screen(pageID: "meetup-checkin", state: "no-app") }
#Preview("meetup-checkin leader") { L08Screen(pageID: "meetup-checkin", state: "leader") }
