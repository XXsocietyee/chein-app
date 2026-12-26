import SwiftUI
import CheinDesign
import CheinAssets
import CheinRoute
#if canImport(UIKit)
import UIKit
#endif

enum L06People {
    static let me = "me"

    static func name(_ id: String) -> CheinCopy {
        switch id {
        case "me": CheinCopy(zh: "探索者", en: "Explorer")
        case "you": CheinCopy(zh: "阿柚", en: "Ayou")
        case "lin": CheinCopy(zh: "林野", en: "Lin Ye")
        case "bei": CheinCopy(zh: "小北", en: "Xiao Bei")
        case "host": CheinCopy(zh: "群主·老陈", en: "Lao Chen")
        case "mo": CheinCopy(zh: "墨墨", en: "Mo Mo")
        case "xia": CheinCopy(zh: "林夏", en: "Lin Xia")
        case "hub": CheinCopy(zh: "城瘾Hub", en: "Chein Hub")
        case "sys": CheinCopy(zh: "城瘾小助手", en: "Chein Assistant")
        default: CheinCopy(zh: id, en: id)
        }
    }

    /// `CH.people[k].avatar`: only the player (`P.data.me.avatar`) and 城瘾Hub carry a picture; everyone else is a letter disc.
    static func picture(_ id: String) -> String? {
        switch id {
        // QA-550: the sample face is the prototype's player; a live page draws `L06MeFace` (the account's own picture).
        case "me": CheinData.samplesAllowed ? "avatar.jpg" : nil
        case "hub": "channel/d_profile.jpg"
        // zz-invite-1219d.js CH.people.xia (the team invitation fixture).
        case "xia": "clubs-b/memoji-1.webp"
        default: nil
        }
    }

    static func letter(_ id: String) -> String {
        switch id {
        case "me": "探"
        case "you": "柚"
        case "lin": "野"
        case "bei": "北"
        case "host": "陈"
        case "mo": "墨"
        case "xia": "夏"
        case "hub": "城"
        case "sys": "助"
        case "c1": "夜"
        case "c2": "摄"
        case "c3": "圣"
        case "c4": "城"
        default: String(name(id).zh.prefix(1))
        }
    }

    /// Letter-avatar colours from CH.people / CH.channels (_shared.js), all drawn from `groupColors`.
    static func color(_ id: String) -> Color {
        switch id {
        case "you": L06Lists.groupColors[5]
        case "lin", "c1": L06Lists.groupColors[0]
        case "bei", "c2": L06Lists.groupColors[1]
        case "c3": L06Lists.groupColors[2]
        case "host": L06Lists.groupColors[3]
        case "mo": L06Lists.groupColors[4]
        case "hub", "c4": L06Lists.groupColors[6]
        default: L06Lists.groupColors[6]
        }
    }

    static func level(_ id: String) -> CheinCopy {
        switch id {
        case "you": CheinCopy(zh: "Lv.4 城市摄影师", en: "Lv.4 City Photographer")
        case "lin": CheinCopy(zh: "Lv.3 城市漫游者", en: "Lv.3 City Roamer")
        case "bei": CheinCopy(zh: "Lv.2 城市探索者", en: "Lv.2 City Explorer")
        case "mo": CheinCopy(zh: "Lv.1 城市探索者", en: "Lv.1 City Explorer")
        case "host": CheinCopy(zh: "Lv.6 俱乐部主理人", en: "Lv.6 Club Host")
        case "hub": CheinCopy(zh: "官方账号", en: "Official account")
        default: CheinCopy(zh: "Lv.1 城市探索者", en: "Lv.1 City Explorer")
        }
    }

    static func city(_ id: String) -> CheinCopy {
        id == "bei" ? CheinCopy(zh: "杭州", en: "Hangzhou") : CheinCopy(zh: "上海", en: "Shanghai")
    }

    static func bio(_ id: String) -> CheinCopy {
        switch id {
        case "you": CheinCopy(zh: "用胶片记住每一条街。", en: "Remember every street on film.")
        case "lin": CheinCopy(zh: "今天沿着街区找到了一处新的城市细节。", en: "Found a new city detail along the neighborhood today.")
        case "host": CheinCopy(zh: "外滩夜行俱乐部主理人。", en: "Host of the Bund Night Walk Club.")
        case "hub": CheinCopy(zh: "城瘾官方。", en: "Chein Official.")
        default: CheinCopy(zh: "这个人很懒，什么都没写", en: "This person is lazy and wrote nothing")
        }
    }

    static func following(_ id: String) -> Int {
        switch id {
        case "you": 88
        case "lin": 23
        case "bei": 5
        case "host": 120
        case "mo": 3
        case "me": 12
        default: 0
        }
    }

    static func fans(_ id: String) -> Int {
        switch id {
        case "you": 412
        case "lin": 57
        case "bei": 9
        case "host": 980
        case "mo": 2
        case "hub": 12000
        case "me": 34
        default: 0
        }
    }

    static let friends = ["you", "lin", "bei", "host", "mo"]
}

struct L06Named: Identifiable {
    let id: String
    let title: CheinCopy
    let detail: CheinCopy
}

enum L06Lists {
    static let clubs: [L06Named] = [
        L06Named(id: "c1", title: CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club"), detail: CheinCopy(zh: "上海 · 26 位成员", en: "Shanghai · 26 members")),
        L06Named(id: "c2", title: CheinCopy(zh: "苏州河摄影社", en: "Suzhou Creek Photo Club"), detail: CheinCopy(zh: "上海 · 58 位成员", en: "Shanghai · 58 members")),
        L06Named(id: "c3", title: CheinCopy(zh: "寻味城市小队", en: "Taste the City squad"), detail: CheinCopy(zh: "上海 · 12 位成员", en: "Shanghai · 12 members"))
    ]

    static let topics: [L06Named] = [
        L06Named(id: "t1", title: CheinCopy(zh: "街头寻味猎人", en: "Street Food Hunter"), detail: CheinCopy(zh: "5.0 km · 7 个点", en: "5.0 km · 7 points")),
        L06Named(id: "t2", title: CheinCopy(zh: "苏州河胶片计划", en: "Suzhou Creek Film Project"), detail: CheinCopy(zh: "5.5 km · 5 个点", en: "5.5 km · 5 points")),
        L06Named(id: "t3", title: CheinCopy(zh: "高温末日逃生", en: "Heatwave Escape"), detail: CheinCopy(zh: "6.0 km · 7 个点", en: "6.0 km · 7 points")),
        L06Named(id: "t4", title: CheinCopy(zh: "反预制人生实验", en: "Anti-prefab Life Experiment"), detail: CheinCopy(zh: "4.5 km · 5 个点", en: "4.5 km · 5 points")),
        L06Named(id: "t5", title: CheinCopy(zh: "中年的一天", en: "A day in midlife"), detail: CheinCopy(zh: "5.0 km · 7 个点", en: "5.0 km · 7 points")),
        L06Named(id: "t6", title: CheinCopy(zh: "城市相机", en: "City Camera"), detail: CheinCopy(zh: "3.0 km · 4 个点", en: "3.0 km · 4 points"))
    ]

    static let activities: [L06Named] = [
        L06Named(id: "a1", title: CheinCopy(zh: "外滩夜行", en: "Bund Night Walk"), detail: CheinCopy(zh: "今晚 19:30 · 你参加过", en: "Tonight 19:30 · You joined")),
        L06Named(id: "a2", title: CheinCopy(zh: "城市相机漫步", en: "City Camera walk"), detail: CheinCopy(zh: "周六 14:00 · 你参加过", en: "Sat 14:00 · You joined")),
        L06Named(id: "a3", title: CheinCopy(zh: "寻宝猎人", en: "Treasure Hunter"), detail: CheinCopy(zh: "周日 10:00 · 你参加过", en: "Sun 10:00 · You joined"))
    ]

    static let places: [L06Named] = [
        L06Named(id: "here", title: CheinCopy(zh: "我的位置", en: "My location"), detail: CheinCopy(zh: "上海市黄浦区中山东一路 · 精确到 15 米", en: "Zhongshan East 1st Road, Huangpu District, Shanghai · Accurate to 15 m")),
        L06Named(id: "dock", title: CheinCopy(zh: "老码头", en: "Old Dock"), detail: CheinCopy(zh: "上海市黄浦区中山南路 505 号", en: "505 Zhongshan South Road, Huangpu District, Shanghai")),
        L06Named(id: "warehouse", title: CheinCopy(zh: "四行仓库", en: "Four Banks Warehouse"), detail: CheinCopy(zh: "上海市静安区光复路 1 号", en: "1 Guangfu Road, Jing'an District, Shanghai")),
        L06Named(id: "yuyuan", title: CheinCopy(zh: "豫园", en: "Yu Garden"), detail: CheinCopy(zh: "上海市黄浦区福佑路 168 号", en: "168 Fuyou Road, Huangpu District, Shanghai")),
        L06Named(id: "wukang", title: CheinCopy(zh: "武康大楼", en: "Wukang Mansion"), detail: CheinCopy(zh: "上海市徐汇区淮海中路 1850 号", en: "1850 Middle Huaihai Road, Xuhui District, Shanghai"))
    ]

    static let topicTags: [CheinCopy] = [
        CheinCopy(zh: "#外滩夜行", en: "#BundNightWalk"),
        CheinCopy(zh: "#城市漫步", en: "#CityWalk"),
        CheinCopy(zh: "#胶片计划", en: "#FilmProject"),
        CheinCopy(zh: "#街头寻味", en: "#StreetFlavor"),
        CheinCopy(zh: "#圣诞颂歌", en: "#ChristmasCarol"),
        CheinCopy(zh: "#周末去哪儿", en: "#WeekendPlans")
    ]

    static func club(_ id: String) -> L06Named? { clubs.first { $0.id == id } }
    static func topic(_ id: String) -> L06Named? { topics.first { $0.id == id } }

    // User-selectable avatar colours in channel-admin.js (COLORS).
    static let groupColors: [Color] = CheinLetterColor.all

    /// One person, one colour (ui-3, batch 25): a member's letter circle by the member id, the same in 消息, the channel
    /// page (`L01ChanLook.person`, the same palette, kept equal by test_person_letter_colours.py) and the chat.
    static func personColorIndex(memberID: Int) -> Int { Int(memberID.magnitude % UInt(groupColors.count)) }
    static func personColor(memberID: Int) -> Color { groupColors[personColorIndex(memberID: memberID)] }
}


// MARK: - im-new 新消息 (zz-social.js)

fileprivate struct L06PeopleContact: Identifiable {
    let id: String
    let name: CheinCopy
    let detail: CheinCopy
    let letter: String
    let picture: String?
    /// Live rows: the server conversation this person's chat already has.
    var conversation: Int? = nil
}

@MainActor
struct L06NewMessages: View {
    @EnvironmentObject private var session: L06Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinRootTab) private var rootTab
    let state: String
    @State private var query = ""
    @FocusState private var searching: Bool
    /// QA-169: with live data the list is the people the player already has a direct chat with (owner #46: existing
    /// chats are free). A new conversation starts from the other member's profile (发消息, `api/im/start`); there
    /// is no server friend list to pick strangers from. nil while loading.
    @State private var liveContacts: [L06PeopleContact]?
    @State private var liveFailed = false
    /// Live and signed out: the conversations cannot be read, so the page asks to sign in instead of failing.
    @State private var liveSignedOut = false
    private let live: Bool

    init(state: String) {
        self.state = state
        live = state == "normal" && L06Live.data != nil
    }

    private var people: [L06PeopleContact] {
        if live { return liveContacts ?? [] }
        if state == "empty" { return [] }
        return [
            L06PeopleContact(id: "you", name: CheinCopy(zh: "阿柚", en: "Ayou"), detail: CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club"), letter: "柚", picture: "member/memoji-2.webp"),
            L06PeopleContact(id: "lin", name: CheinCopy(zh: "林野", en: "Lin Ye"), detail: CheinCopy(zh: "常一起走", en: "Walks with you often"), letter: "野", picture: "member/memoji-1.webp"),
            L06PeopleContact(id: "host", name: CheinCopy(zh: "老周", en: "Lao Zhou"), detail: CheinCopy(zh: "外滩夜行俱乐部 · 群主", en: "Bund Night Walk Club · Owner"), letter: "周", picture: "member/memoji-3.webp"),
            L06PeopleContact(id: "bei", name: CheinCopy(zh: "小北", en: "Xiao Bei"), detail: CheinCopy(zh: "杭州", en: "Hangzhou"), letter: "北", picture: "avatar.jpg")
        ]
    }

    /// Proto bind: a row stays visible while its text contains the query.
    private var filtered: [L06PeopleContact] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return people }
        return people.filter { person in
            let blob = person.name.text(lang) + " " + person.detail.text(lang) + " " + person.name.zh + " " + person.detail.zh
            return blob.localizedCaseInsensitiveContains(q)
        }
    }

    var body: some View {
        L06Page(title: CheinCopy(zh: "新消息", en: "New message")) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    searchField
                        .padding(.bottom, CheinRadius.xs + 2)
                    if L06UnservedGate.showsPeopleTopGroup(live: live) {
                        peopleTopGroup
                    }
                    L06PeopleGroupTitle(copy: live ? CheinCopy(zh: "最近私信", en: "Recent messages") : CheinCopy(zh: "好友", en: "Friends"))
                    if live && liveSignedOut {
                        // Same state as im-list signed-out: `ui.empty({ icon: 'lock', title: '登录后查看消息', action: 登录 })`.
                        L06PeopleEmpty(icon: "lock", title: CheinCopy(zh: "登录后查看消息", en: "Sign in to view messages"),
                                       actionTitle: CheinCopy(zh: "登录", en: "Sign in")) {
                            session.go(CheinLink.to("login"))
                        }
                    } else if live && liveFailed {
                        L06PeopleEmpty(icon: "exclamationmark.triangle", title: CheinCopy(zh: "联系人加载失败", en: "Couldn't load contacts"),
                                       detail: L06StateCopy.network,
                                       actionTitle: CheinCopy(zh: "重试", en: "Retry")) {
                            Task { await loadLive() }
                        }
                    } else if live && liveContacts == nil {
                        ProgressView()
                            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 2)
                    } else if live && people.isEmpty {
                        L06PeopleEmpty(icon: "bubble.left", title: CheinCopy(zh: "还没有私信", en: "No messages yet"))
                    } else if people.isEmpty {
                        // zz-social.js im-new empty: `ui.empty({ icon: 'person', title: '还没有好友', action: 去俱乐部 → clubs tab })`.
                        L06PeopleEmpty(icon: "person", title: CheinCopy(zh: "还没有好友", en: "No friends yet"), actionTitle: CheinCopy(zh: "去俱乐部", en: "Go to Clubs")) {
                            if let rootTab { rootTab("clubs", nil, nil) } else { session.go("clubs") }
                        }
                    } else if filtered.isEmpty {
                        L06Label(CheinCopy(zh: "没有找到「\(query)」", en: "No match for “\(query)”"), style: .subhead, color: CheinColor.textSecondary, alignment: .center)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, CheinSpace.sectionTop)
                            .transition(.opacity)
                    } else {
                        L06PeopleGroup {
                            ForEach(Array(filtered.enumerated()), id: \.element.id) { index, person in
                                contactRow(person, separator: index > 0)
                                    .transition(.opacity)
                            }
                        }
                    }
                }
                .animation(CheinMotion.glass, value: filtered.map(\.id))
                .padding(.bottom, CheinSpace.sectionTop)
            }
            .scrollDismissesKeyboard(.interactively)
            .modifier(L06LiveRefresh(on: live) { await loadLive(pulled: true) })
        }
        // No drag of its own: the system (or the frame's) back swipe is the only one.
        .task {
            guard live else { return }
            await loadLive()
        }
    }

    /// The counterparts of the player's direct chats, one row per person (requests stay under 消息请求).
    /// `pulled`: pull to refresh. What is shown stays while it reads; a failed pull over shown rows keeps them and
    /// says 刷新失败，请重试 once (the app's one wording for a failed pull).
    private func loadLive(pulled: Bool = false) async {
        guard let data = L06Live.data else { return }
        guard data.isSignedIn else {
            liveContacts = []
            liveFailed = false
            liveSignedOut = true
            return
        }
        liveSignedOut = false
        if !pulled { liveFailed = false }
        switch await data.conversations() {
        case .loaded(let list):
            var seen: Set<Int> = []
            var rows: [L06PeopleContact] = []
            for conversation in list where conversation.kind == .direct && !conversation.isRequest {
                guard let peer = conversation.peerID, peer > 0, seen.insert(peer).inserted else { continue }
                let trimmed = conversation.title.trimmingCharacters(in: .whitespacesAndNewlines)
                let name = trimmed.isEmpty ? CheinCopy(zh: "城瘾玩家", en: "Chein player") : CheinCopy(zh: trimmed, en: trimmed)
                rows.append(L06PeopleContact(id: "dm\(conversation.id)", name: name, detail: CheinCopy(zh: "私信", en: "Direct message"),
                                             letter: String(name.zh.prefix(1)), picture: nil, conversation: conversation.id))
            }
            liveContacts = rows
            liveFailed = false
        case .empty, .loading:
            liveContacts = []
            liveFailed = false
        case .failed:
            if pulled, liveContacts != nil, !liveFailed {
                session.toast(CheinCopy(zh: "刷新失败，请重试", en: "Couldn't refresh. Try again"), haptic: .warning)
            } else {
                liveFailed = true
            }
        }
    }

    /// 新建群聊 (sample only) and 扫码添加好友 (hidden with friends in 1.0, `CheinUnservedFeature.friends`).
    private var peopleTopGroup: some View {
        L06PeopleGroup {
            // Live: new group chats are not issued from here (channel-create has no live page).
            if !live {
                L06PeopleCell(title: CheinCopy(zh: "新建群聊", en: "New group chat"), icon: "person.2.fill") {
                    session.go(CheinLink.to("channel-create"))
                }
            }
            if L06UnservedGate.showsScanAddFriend() {
                L06PeopleCell(title: CheinCopy(zh: "扫码添加好友", en: "Scan to add friend"), icon: "qrcode", separator: !live) {
                    session.go(CheinLink.to("scan-entry"), outcome: CheinCopy(zh: "打开扫码", en: "Open scanner"))
                }
            }
        }
    }

    private var searchField: some View {
        HStack(spacing: CheinRadius.xs - 2) {
            Image(systemName: "magnifyingglass")
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
                .accessibilityHidden(true)
            TextField(CheinCopy(zh: "搜索好友或俱乐部成员", en: "Search friends or club members").text(lang), text: $query)
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textPrimary)
                .focused($searching)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .accessibilityLabel(Text(CheinCopy(zh: "搜索联系人", en: "Search contacts").text(lang)))
            if !query.isEmpty {
                Button {
                    query = ""
                    session.bump(.light)
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textTertiary)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(CheinCopy(zh: "清除搜索", en: "Clear search").text(lang)))
                .transition(.opacity)
            }
        }
        // `.searchf{min-height:48px;border-radius:22px;padding:0 10px;gap:6px;font-size:15px}`
        .padding(.leading, CheinRadius.xs + 2)
        .frame(minHeight: CheinHit.minimum + 4)
        .l06FieldTap($searching)
        .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
        .animation(CheinMotion.glass, value: query.isEmpty)
    }

    private func contactRow(_ person: L06PeopleContact, separator: Bool) -> some View {
        VStack(spacing: 0) {
            if separator { L06PeopleHairline(inset: CheinSpace.side + CheinRadius.l + CheinRadius.xs + CheinRadius.s) }
            Button {
                searching = false
                if let conversation = person.conversation {
                    session.go(CheinLink.to("im-chat"), context: ["conversation": String(conversation)])
                } else {
                    session.go(CheinLink.to("im-chat"), context: ["peer": person.id])
                }
            } label: {
                HStack(spacing: CheinRadius.m) {
                    // Reference: 44 pt memoji discs, semibold names, ~72 pt rows.
                    L06PeopleAvatar(id: person.id, size: CheinRadius.l + CheinRadius.m, letter: person.letter, style: .body, picture: person.picture)
                    VStack(alignment: .leading, spacing: 3) {
                        L06Label(person.name, weight: .semibold)
                        L06Label(person.detail, style: .subhead, color: CheinColor.textSecondary)
                    }
                    Spacer(minLength: CheinRadius.xs)
                }
                .padding(.horizontal, CheinSpace.side + 2)
                .padding(.vertical, CheinRadius.s)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(L06PeopleRowPress())
            .accessibilityLabel(Text(CheinCopy(zh: "给 \(person.name.zh) 发消息", en: "Message \(person.name.en)").text(lang)))
        }
    }
}

/// QA-550: the host's answer for the signed-in player's own picture, as 个人主页 shows it.
@MainActor
public protocol L06ViewerPicture: AnyObject {
    /// The account's own picture address; nil when none is set or the account is not known.
    var viewerAvatarURL: String? { get }
}

@MainActor
enum L06Me {
    /// The account's own picture address, only an absolute https one; nil for a guest, without a host, or with samples.
    static var pictureURL: URL? {
        guard let source = L06Live.data as? any L06ViewerPicture, let raw = source.viewerAvatarURL else { return nil }
        return L06PostPhoto.remoteURL(raw)
    }
}

/// QA-550: "me" on the post pages (own post, own reply, the reply box) and every other live place of L06: the
/// account's approved thumbnail (`cheinMe`), else its picture address, else the person stand-in the 帖文 feed draws for
/// a live author without a picture. The prototype's sample face only while samples are allowed.
@MainActor
struct L06MeFace: View {
    var size: CGFloat = CheinHit.minimum
    /// Spoken for a face that is the only content of a button; nil leaves the face as decoration.
    var label: String? = nil
    @Environment(\.cheinMe) private var me

    var body: some View {
        picture
            .frame(width: size, height: size)
            .background(CheinPaper.well)
            .clipShape(Circle())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(label ?? ""))
            .accessibilityHidden(label == nil)
    }

    @ViewBuilder private var picture: some View {
        if CheinData.samplesAllowed {
            CheinPicture("avatar.jpg")
        } else {
            #if canImport(UIKit)
            if let data = me?.avatarData, let image = UIImage(data: data) {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                remote
            }
            #else
            remote
            #endif
        }
    }

    private var remote: some View {
        CheinRemotePicture(url: L06Me.pictureURL, symbol: "person.fill", fill: CheinPaper.well, ink: CheinPaper.ink2)
    }
}
