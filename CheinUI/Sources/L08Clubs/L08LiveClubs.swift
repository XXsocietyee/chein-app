import SwiftUI
import CheinDesign
import CheinRoute

// MARK: - Wave 2 live club pages (club-mine, club-detail, club-members)
//
// Server text is shown as-is in both languages (it has no translation). When nothing is registered
// (previews, CheinHost, tests) the pages keep their fixtures and every prototype state still renders.

enum L08LiveMap {
    static func copy(_ text: String) -> CheinCopy {
        CheinCopy(zh: text, en: text)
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
        } else if let time = member.joinTime {
            let day = String(time.prefix(10))
            joined = CheinCopy(zh: "加入 \(day)", en: "Joined \(day)")
        } else {
            joined = CheinCopy(zh: "成员", en: "Member")
        }
        return L08Person(id: member.id, name: copy(member.name), role: member.role, level: member.level, joined: joined, avatar: member.avatarURL)
    }

    static func post(_ live: L08LivePost) -> L08Post {
        L08Post(
            id: live.id,
            author: copy(live.author),
            when: copy(live.when),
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
            authorID: live.authorID
        )
    }

    static func event(_ live: L08LiveEvent) -> L08Event {
        let status: CheinCopy
        switch live.status {
        case "live": status = CheinCopy(zh: "进行中", en: "In progress")
        case "ended": status = CheinCopy(zh: "已结束", en: "Ended")
        default: status = CheinCopy(zh: "未开始", en: "Not started")
        }
        let start = String(live.start.prefix(16))
        let tag = start.isEmpty
            ? status
            : CheinCopy(zh: "\(start) · \(status.zh)", en: "\(start) · \(status.en)")
        let km: String = live.kilometres.map { (value: Double) -> String in String(format: "%.1fkm", value) } ?? ""
        return L08Event(
            id: live.id,
            name: copy(live.name),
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
            picture: live.coverURL
        )
    }
}

/// Live context handed to `ClubDetailPage`: the real member strip and events instead of the fixtures.
struct L08DetailLive {
    let clubID: String
    var people: [L08Person]
    var events: [L08Event]
}

/// club-detail with live data: reads the club, then its members (when visible), posts and public topics,
/// and shows `ClubDetailPage` in the role state the server reports.
struct L08LiveClubDetail: View {
    let clubID: String?
    let data: L08ClubsData

    @State private var phase: String = "loading"
    @State private var club: L08LiveClub?
    @State private var posts: [L08Post] = []
    @State private var postsFailed = false
    @State private var live: L08DetailLive?
    @State private var revision = 0

    var body: some View {
        Group {
            if let club, let live, phase == "ready" {
                ClubDetailPage(
                    state: liveState(club, live: live),
                    club: L08LiveMap.club(club, topics: live.events.count),
                    posts: posts,
                    postsFailed: postsFailed,
                    live: live
                )
                .id("\(club.id)-\(revision)")
            } else {
                ClubDetailPage(state: phase == "ready" ? "error" : phase, clubID: nil)
            }
        }
        .task(id: clubID) { await load() }
    }

    /// The viewer's role state; an owner whose club has nothing yet (no events, no posts, only the owner) gets the
    /// prototype's first-use 管理 tab (`manage-empty`) instead of an empty dashboard.
    private func liveState(_ club: L08LiveClub, live: L08DetailLive) -> String {
        let role: String = L08LiveMap.roleState(club)
        if role == "owner" && live.events.isEmpty && posts.isEmpty && !postsFailed && club.members <= 1 {
            return "manage-empty"
        }
        return role
    }

    private func load() async {
        // QA-231: a guest reads the club like chein://mp/pages/club/detail (加入 then asks to sign in);
        // only a refused read falls back to the sign-in card.
        guard let clubID, !clubID.isEmpty else {
            phase = "gone"
            return
        }
        phase = "loading"
        switch await data.clubDetail(clubID: clubID) {
        case .loaded(let value):
            var people: [L08Person] = []
            if value.joined {
                if case .loaded(let members) = await data.clubMembers(clubID: clubID) {
                    people = members.members.map { (member: L08LiveMember) -> L08Person in L08LiveMap.person(member) }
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
            live = L08DetailLive(clubID: value.id, people: people, events: events)
            revision += 1
            phase = "ready"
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
