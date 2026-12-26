import SwiftUI
import CheinDesign
import CheinRoute

// MARK: - Wave 2 live club pages (club-mine, club-detail, club-members)
//
// Server text is shown as-is in both languages (it has no translation). When nothing is registered
// (previews, CheinHost, tests) the pages keep their fixtures and every prototype state still renders.

enum L08LiveMap {
    /// A server text as both languages. A dash or dot a provider sends for a missing value shows nothing.
    static func copy(_ text: String) -> CheinCopy {
        L08LiveText.isFiller(text) ? CheinCopy(zh: "", en: "") : CheinCopy(zh: text, en: text)
    }

    /// A server sentence: as sent in Chinese; in English only when it has no Chinese characters, else `english`.
    static func server(_ text: String, english: String) -> CheinCopy {
        CheinCopy(zh: text, en: hasChinese(text) ? english : text)
    }

    /// A refusal: the server's own short sentence on the Chinese page, `fallback` in English. A code, a key, a long
    /// text or an empty one is never shown: then `fallback` on both pages.
    static let refusalLimit: Int = 80

    static func refusal(_ message: String?, fallback: CheinCopy) -> CheinCopy {
        guard let raw = message else { return fallback }
        let text: String = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let hasHan: Bool = text.unicodeScalars.contains { (scalar: Unicode.Scalar) -> Bool in (0x4E00...0x9FFF).contains(scalar.value) }
        guard hasHan, text.count <= refusalLimit, !text.contains("."), !text.contains("_") else { return fallback }
        return CheinCopy(zh: text, en: fallback.en)
    }

    /// True when the text holds a CJK ideograph or CJK punctuation.
    static func hasChinese(_ text: String) -> Bool {
        text.unicodeScalars.contains { (scalar: Unicode.Scalar) -> Bool in
            switch scalar.value {
            case 0x3000...0x303F, 0x3400...0x4DBF, 0x4E00...0x9FFF, 0xF900...0xFAFF, 0xFF00...0xFFEF: return true
            default: return false
            }
        }
    }

    static func club(_ live: L08LiveClub, topics: Int = 0) -> L08Club {
        L08Club(
            id: live.id,
            name: copy(live.name),
            type: live.type.isEmpty ? CheinCopy(zh: "俱乐部", en: "Club") : copy(live.type),
            city: copy(live.city),
            members: live.members,
            joinPolicy: live.joinPolicy,
            leader: copy(live.leader),
            intro: copy(live.intro),
            welcome: copy(live.welcome),
            topics: topics,
            pending: live.pendingRequests ?? 0,
            mine: live.joined,
            owner: live.owner,
            cover: live.coverURL,
            logo: live.logoURL
        )
    }

    /// The prototype role state of the viewer (`L08Role`) for a live club.
    static func roleState(_ live: L08LiveClub) -> String {
        if live.owner { return "owner" }
        if live.admin { return "admin" }
        if live.joined { return "normal" }
        if live.joinStatus == 0 { return "pending" }
        if live.joinStatus == 2 { return "rejected" }
        return live.joinPolicy == 1 ? "guest-review" : "guest"
    }

    static func person(_ member: L08LiveMember) -> L08Person {
        let joined: CheinCopy
        if member.role == "owner" {
            joined = CheinCopy(zh: "创建俱乐部", en: "Create club")
        } else if let day = L08LiveText.isoDay(member.joinTime) {
            // `加入 2026-03-02` as the approved HTML writes it (00-shared.js).
            joined = CheinCopy(zh: "加入 \(day.zh)", en: "Joined \(day.en)")
        } else {
            joined = CheinCopy(zh: "成员", en: "Member")
        }
        // 本月新加入 reads the server's own month ("yyyy-MM"), never the shown text.
        let month: String? = member.joinTime.map { (time: String) -> String in String(time.prefix(7)) }
        return L08Person(id: member.id, name: L08LiveText.person(member.name), role: member.role, level: member.level, joined: joined,
                         avatar: member.avatarURL, joinedMonth: month)
    }

    static func post(_ live: L08LivePost) -> L08Post {
        L08Post(
            id: live.id,
            author: copy(live.author),
            // 刚刚 / 2 小时前 / 12月13日; nothing when the time cannot be read (never the server's raw text).
            when: CheinPostTime.label(live.when),
            mine: false,
            text: copy(live.text),
            bodyOverride: nil,
            likes: live.likes,
            liked: live.liked,
            comments: [],
            notice: live.notice,
            edited: live.edited,
            pinned: live.pinned,
            symbol: "text.bubble",
            showsImage: !live.imageURL.isEmpty,
            avatar: "",
            picture: live.imageURL,
            authorID: live.authorID,
            acts: L08PostActFacts(live)
        )
    }

    static func event(_ live: L08LiveEvent) -> L08Event {
        let status: CheinCopy
        switch live.status {
        case "live": status = CheinCopy(zh: "进行中", en: "In progress")
        case "ended": status = CheinCopy(zh: "已结束", en: "Ended")
        default: status = CheinCopy(zh: "未开始", en: "Not started")
        }
        let start: CheinCopy? = L08LiveText.eventStart(live.start, startAt: live.startAt, timeZone: live.timeZone)
        let tag: CheinCopy = L08LiveText.joined([start, status])
        let km: String = live.kilometres.map { (value: Double) -> String in String(format: "%.1fkm", value) } ?? ""
        let category: CheinCopy = live.orienteering
            ? CheinCopy(zh: "城市定向", en: "City Orienteering")
            : CheinCopy(zh: "自由探索", en: "Free exploration")
        let name: CheinCopy = copy(live.name)
        return L08Event(
            id: live.id,
            // No name from the server: the theme's kind, never a dash.
            name: name.zh.isEmpty ? category : name,
            address: copy(live.address),
            category: live.orienteering
                ? CheinCopy(zh: "城市定向", en: "City Orienteering")
                : CheinCopy(zh: "自由探索", en: "Free exploration"),
            tag: tag,
            signup: live.signups.map { (value: Int) -> String in String(value) } ?? "",
            stations: live.stations.map { (value: Int) -> String in String(value) } ?? "",
            km: km,
            live: live.status == "live",
            completion: "", // QA-114: an unknown value hides its segment, never "—"
            picture: live.coverURL,
            game: live.orienteering
        )
    }
}

/// A club write that came back without a readable answer (`.unknown`): whether a club read taken after it shows the
/// write landed. A join is in, an application waits for review (`myJoinStatus` 0), a leave is out.
enum L08WriteCheck {
    static func landed(_ kind: L08ClubActionKind, fresh: L08LiveClub) -> Bool {
        switch kind {
        case .join: return fresh.joined
        case .apply: return !fresh.joined && fresh.joinStatus == 0
        case .leave: return !fresh.joined
        }
    }
}

/// Live context handed to `ClubDetailPage`: the real member strip and events instead of the fixtures.
struct L08DetailLive {
    let clubID: String
    var people: [L08Person]
    var events: [L08Event]
    /// The club's events read failed: 活动 shows 加载失败 + 重试, not the empty state.
    var eventsFailed = false
    /// The members read failed (joined viewer): 加载失败 + 重试 instead of an empty strip.
    var membersFailed = false
    /// Reads the whole club again (the 活动 tab's 重试).
    var reload: (() -> Void)?
}

/// What the club-loop switches let `club-detail` know about this club. `.off` when no provider is registered or
/// every switch is off; each field is empty / nil when its own switch is off or its read failed.
struct L08ClubLoopFacts: Equatable {
    /// Event id → RSVP summary (`clubRsvp`).
    var rsvp: [String: L08EventRsvp]
    /// The club calendar subscription (`clubCalendarFeed`).
    var calendar: L08CalendarSubscription?

    static let off = L08ClubLoopFacts(rsvp: [:], calendar: nil)

    /// Reads at most `limit` events (the page's own list), sequentially: the server rate-limits summary reads.
    @MainActor
    static func load(clubID: String, events: [L08Event], data: L08ClubLoopData?, limit: Int = 6) async -> L08ClubLoopFacts {
        guard let data else { return .off }
        var facts = L08ClubLoopFacts.off
        if await data.isOn(.rsvp) {
            for event in events.prefix(limit) {
                guard let activityID = Int(event.id), activityID > 0 else { continue }
                if case .loaded(let summary) = await data.rsvp(activityID: activityID) { facts.rsvp[event.id] = summary }
            }
        }
        if await data.isOn(.calendarFeed), let club = Int(clubID), club > 0,
           case .loaded(let subscription) = await data.calendarSubscription(clubID: club) {
            facts.calendar = subscription
        }
        return facts
    }
}

/// club-detail with live data: reads the club, then its members (when visible), posts and public topics,
/// and shows `ClubDetailPage` in the role state the server reports.
struct L08LiveClubDetail: View {
    let clubID: String?
    let data: L08ClubsData
    @EnvironmentObject private var session: L08Session

    @State private var phase: String = "loading"
    @State private var club: L08LiveClub?
    @State private var posts: [L08Post] = []
    @State private var postsFailed = false
    @State private var live: L08DetailLive?
    @State private var revision = 0
    @State private var attempt = 0
    /// The open tab and the role state it was chosen in: a pull rebuilds the page and hands it back in.
    @State private var keptTab: (state: String, tab: Int)?

    var body: some View {
        Group {
            if let club, let live, phase == "ready" {
                let state: String = liveState(club, live: live)
                ClubDetailPage(
                    state: state,
                    club: L08LiveMap.club(club, topics: live.events.count),
                    posts: posts,
                    postsFailed: postsFailed,
                    live: live,
                    // The same role keeps its tab; a changed role starts on its own first tab.
                    initialTab: keptTab?.state == state ? keptTab?.tab : nil,
                    onTab: { (next: Int) in keptTab = (state, next) },
                    onRefresh: { await load(quiet: true) }
                )
                .id("\(club.id)-\(revision)")
            } else {
                ClubDetailPage(state: phase == "ready" ? "error" : phase, clubID: nil, onRetry: { attempt += 1 })
            }
        }
        .task(id: "\(clubID ?? "")#\(attempt)") { await load() }
    }

    /// The viewer's role state; an owner whose club has nothing yet (no events, no posts, only the owner) gets the
    /// prototype's first-use 管理 tab (`manage-empty`) instead of an empty dashboard.
    private func liveState(_ club: L08LiveClub, live: L08DetailLive) -> String {
        let role: String = L08LiveMap.roleState(club)
        if role == "owner" && live.events.isEmpty && !live.eventsFailed && posts.isEmpty && !postsFailed && club.members <= 1 {
            return "manage-empty"
        }
        return role
    }

    private func load(quiet: Bool = false) async {
        // QA-231: a guest reads the club like chein://mp/pages/club/detail (加入 then asks to sign in);
        // only a refused read falls back to the sign-in card.
        guard let clubID, !clubID.isEmpty else {
            phase = "gone"
            return
        }
        let shown: Bool = quiet && club != nil && phase == "ready"
        if !shown { phase = "loading" }
        let detail: CheinLoad<L08LiveClub> = await data.clubDetail(clubID: clubID)
        if shown {
            // A connection or server failure keeps the club and says so; a refusal changes the page below.
            if case .failed(let message) = detail, L08Refresh.keeps(message) {
                session.say(L08Refresh.failed)
                return
            }
            if case .loading = detail { return }
        }
        switch detail {
        case .loaded(let value):
            var people: [L08Person] = []
            var membersFailed = false
            if value.joined {
                switch await data.clubMembers(clubID: clubID) {
                case .loaded(let members):
                    people = members.members.map { (member: L08LiveMember) -> L08Person in L08LiveMap.person(member) }
                    membersFailed = members.listUnavailable
                case .failed:
                    membersFailed = true
                case .empty, .loading:
                    break
                }
            }
            // The club community feed needs a session; a guest gets no posts rather than a posts error.
            var postLoad: CheinLoad<[L08LivePost]> = .empty
            if data.isSignedIn { postLoad = await data.clubPosts(clubID: clubID) }
            let eventLoad: CheinLoad<[L08LiveEvent]> = await data.clubEvents(clubID: clubID)
            switch postLoad {
            case .loaded(let rows):
                posts = rows.map { (row: L08LivePost) -> L08Post in L08LiveMap.post(row) }
                postsFailed = false
            case .failed:
                posts = []
                postsFailed = true
            case .empty, .loading:
                posts = []
                postsFailed = false
            }
            var events: [L08Event] = []
            if case .loaded(let rows) = eventLoad {
                events = rows.map { (row: L08LiveEvent) -> L08Event in L08LiveMap.event(row) }
            }
            club = value
            var next = L08DetailLive(clubID: value.id, people: people, events: events)
            if case .failed = eventLoad { next.eventsFailed = true }
            next.membersFailed = membersFailed
            next.reload = { attempt += 1 }
            live = next
            revision += 1
            phase = "ready"
            // No club-loop facts here: nothing showed them, and the club's event rows are themes, so an RSVP read by
            // their id asked for the wrong record (up to six reads per visit for nothing).
        case .failed(let message):
            switch message {
            case _ where !data.isSignedIn, L08LiveFail.signedOut: phase = "signed-out"
            case L08LiveFail.gone, L08LiveFail.forbidden: phase = "gone"
            default: phase = "error"
            }
        case .empty:
            phase = "gone"
        case .loading:
            phase = "loading"
        }
    }
}
