import CheinRoute
import SwiftUI
import CheinAssets
import CheinDesign

enum DiscordSheet: String, Identifiable {
    case share
    case eventMenu
    case repeats
    case invite
    case setup

    var id: String { rawValue }
}

enum DiscordConfirm: Equatable {
    case cancelEvent
    case deleteChannel
    case removeMember(String)
    case deleteRole
    case deleteNotice(String)
}

struct DiscordDialog: Identifiable {
    let id = UUID()
    let title: CheinCopy
    let message: CheinCopy?
    let confirm: CheinCopy
    let destructive: Bool
    let action: DiscordConfirm
}

struct DiscordNotice: Identifiable, Equatable {
    let id: String
    let letter: String
    let tint: Int
    let mention: Bool
    let title: CheinCopy
    let body: CheinCopy
    let when: CheinCopy
    let unread: Bool
    let order: Int
}

struct DiscordUndo: Equatable {
    let token: Int
    let message: CheinCopy
    let notice: DiscordNotice
}

struct DiscordEvent: Identifiable, Equatable {
    let id: String
    let title: CheinCopy
    let day: Int
    let time: String
    let place: CheinCopy
    let about: CheinCopy
    let interested: Int
    let series: [Int]
    let skipped: [Int]
    let live: Bool
    let voice: Bool
    let detailPage: String?
    let tint: Int
    /// The event's own cover, relative to `assets/` (prototype `cover: img(...)`).
    var cover: String = "fe-night.jpg"

    var startTime: String { time.split(separator: " ").first.map(String.init) ?? time }

    /// English time ranges drop the spaces the Chinese source keeps around the dash.
    var timeEnglish: String {
        switch time {
        case "19:30 – 22:00": return "19:30–22:00"
        case "09:00 – 11:30": return "09:00–11:30"
        case "20:00 – 21:00": return "20:00–21:00"
        case "18:00 – 23:00": return "18:00–23:00"
        default: return time.replacingOccurrences(of: " – ", with: "–")
        }
    }
}

struct DiscordTemplate: Identifiable, Equatable {
    let id: Int
    let name: CheinCopy
    let symbol: String
    let tint: Int
}

struct DiscordChannelKind: Identifiable, Equatable {
    let id: String
    let symbol: String
    let title: CheinCopy
    let detail: CheinCopy
}

struct DiscordCategory: Identifiable, Equatable {
    let id: String
    let title: CheinCopy
    let channels: [CheinCopy]
}

struct DiscordSetupStep: Identifiable, Equatable {
    let id: String
    let title: CheinCopy
    let detail: CheinCopy
    let busy: CheinCopy
}

struct DiscordPerm: Identifiable, Equatable {
    let id: String
    let title: CheinCopy
    let detail: CheinCopy
}

struct DiscordPerson: Identifiable, Equatable {
    let id: String
    let name: CheinCopy
    let letter: String
    var role: CheinCopy
    let tint: Int
    let online: Bool
    let isMe: Bool
    /// Only people with a real picture in the prototype carry one (`CH.people[k].avatar`).
    var picture: String? = nil
}

struct DiscordSearchHit: Identifiable, Equatable {
    let id: String
    let name: CheinCopy
    let letter: String
    let tint: Int
    let channel: CheinCopy
    let time: CheinCopy?
    let body: CheinCopy
}

enum DiscordData {
    static let server = CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club")
    static let host = CheinCopy(zh: "群主·老陈", en: "Lao Chen")
    static let channelTitle = CheinCopy(zh: "集合点", en: "Meeting point")

    /// First four characters of the server name, the invite tag in the prototype.
    static var clubMark: CheinCopy {
        let zh = String(server.zh.prefix(4))
        if zh == "外滩夜行" {
            return CheinCopy(zh: zh, en: "Bund Night Walk")
        }
        return CheinCopy(zh: zh, en: server.en)
    }

    static let events: [DiscordEvent] = [
        DiscordEvent(
            id: "e1",
            title: CheinCopy(zh: "外滩夜行 · 老码头集合", en: "Bund Night Walk · Meet at Old Dock"),
            day: 12,
            time: "19:30 – 22:00",
            place: CheinCopy(zh: "老码头 · 中山南路 505 号", en: "Old Dock · 505 Zhongshan South Road"),
            about: CheinCopy(
                zh: "沿外滩一路往北，夜里的灯光最好看。迟到 10 分钟以上视为自动放弃，记得带充电宝。",
                en: "Head north along the Bund — the lights are best at night. More than 10 minutes late counts as a no-show. Bring a power bank."
            ),
            interested: 18,
            series: [12, 19, 26],
            skipped: [],
            live: true,
            voice: false,
            detailPage: "activity-detail",
            tint: 0,
            cover: "fe-night.jpg"
        ),
        DiscordEvent(
            id: "e2",
            title: CheinCopy(zh: "苏州河骑行 · 周日慢骑", en: "Suzhou Creek ride · Sunday slow ride"),
            day: 14,
            time: "09:00 – 11:30",
            place: CheinCopy(zh: "昌化路桥北岸", en: "North bank of Changhua Road Bridge"),
            about: CheinCopy(
                zh: "12 公里慢骑，中途在四行仓库停留拍照，自备头盔。",
                en: "12 km easy ride with a photo stop at the Sihang Warehouse. Bring your own helmet."
            ),
            interested: 9,
            series: [],
            skipped: [],
            live: false,
            voice: false,
            detailPage: "activity-detail",
            tint: 1,
            cover: "shanghai-slice.jpg"
        ),
        DiscordEvent(
            id: "e3",
            title: CheinCopy(zh: "新人见面会", en: "Newcomer meetup"),
            day: 17,
            time: "20:00 – 21:00",
            place: CheinCopy(zh: "#夜行语音", en: "# Night Walk voice"),
            about: CheinCopy(
                zh: "语音频道里的新人见面会，聊聊你想走的路线。",
                en: "Newcomer meetup in the voice channel. Tell us the routes you want to walk."
            ),
            interested: 6,
            series: [3, 17, 31],
            skipped: [3],
            live: false,
            voice: true,
            detailPage: nil,
            tint: 2,
            cover: "city-camera.jpg"
        ),
        DiscordEvent(
            id: "e4",
            title: CheinCopy(zh: "圣诞夜 · 城市寻树", en: "Christmas Eve · City Tree Hunt"),
            day: 24,
            time: "18:00 – 23:00",
            place: CheinCopy(zh: "豫园 · 九曲桥", en: "Yu Garden · Nine-Turn Bridge"),
            about: CheinCopy(
                zh: "和圣诞颂歌联动的夜游，找到 5 棵圣诞树换限定印章。",
                en: "A night walk tied to Christmas Carol: find 5 Christmas trees for a limited stamp."
            ),
            interested: 42,
            series: [],
            skipped: [],
            live: false,
            voice: false,
            detailPage: "xmas-intro",
            tint: 3,
            cover: "treasure-hunter.jpg"
        )
    ]

    static let templates: [DiscordTemplate] = [
        DiscordTemplate(id: 0, name: CheinCopy(zh: "从零开始创建", en: "Create from scratch"), symbol: "plus", tint: 0),
        DiscordTemplate(id: 1, name: CheinCopy(zh: "城市夜行俱乐部", en: "City Night Walk Club"), symbol: "moon.stars", tint: 1),
        DiscordTemplate(id: 2, name: CheinCopy(zh: "摄影外拍社", en: "Photo outing club"), symbol: "camera", tint: 0),
        DiscordTemplate(id: 3, name: CheinCopy(zh: "骑行队", en: "Cycling team"), symbol: "bicycle", tint: 2),
        DiscordTemplate(id: 4, name: CheinCopy(zh: "剧本 · 解谜小组", en: "Script · Puzzle group"), symbol: "puzzlepiece", tint: 3),
        DiscordTemplate(id: 5, name: CheinCopy(zh: "朋友小圈子", en: "Friends circle"), symbol: "person.2", tint: 4)
    ]

    static let channelKinds: [DiscordChannelKind] = [
        DiscordChannelKind(id: "text", symbol: "number", title: CheinCopy(zh: "文字", en: "Text"), detail: CheinCopy(zh: "发送消息、图片、表情和 GIF", en: "Send messages, photos, emoji, and GIFs")),
        DiscordChannelKind(id: "voice", symbol: "speaker.wave.2", title: CheinCopy(zh: "语音", en: "Voice"), detail: CheinCopy(zh: "一起语音聊天、集合时报位置", en: "Voice chat together and share your location when meeting up")),
        DiscordChannelKind(id: "announce", symbol: "megaphone", title: CheinCopy(zh: "公告", en: "Announcements"), detail: CheinCopy(zh: "只有管理员发言，成员可关注", en: "Only admins can post. Members can follow.")),
        DiscordChannelKind(id: "event", symbol: "calendar", title: CheinCopy(zh: "活动", en: "Events"), detail: CheinCopy(zh: "集中发布和讨论俱乐部活动", en: "Post and discuss club events in one place"))
    ]

    static let categories: [CheinCopy] = [
        CheinCopy(zh: "信息", en: "Info"),
        CheinCopy(zh: "聊天", en: "Chat"),
        CheinCopy(zh: "语音", en: "Voice")
    ]

    static let channelGroups: [DiscordCategory] = [
        DiscordCategory(id: "info", title: CheinCopy(zh: "信息", en: "Info"), channels: [
            CheinCopy(zh: "#公告", en: "#Announcements"),
            CheinCopy(zh: "#活动通知", en: "#Event updates")
        ]),
        DiscordCategory(id: "chat", title: CheinCopy(zh: "聊天", en: "Chat"), channels: [
            CheinCopy(zh: "#闲聊", en: "#Chat"),
            CheinCopy(zh: "#集合点", en: "#Meeting point"),
            CheinCopy(zh: "#照片墙", en: "#Photo wall")
        ]),
        DiscordCategory(id: "voice", title: CheinCopy(zh: "语音", en: "Voice"), channels: [
            CheinCopy(zh: "语音 夜行语音", en: "Voice Night Walk voice")
        ])
    ]

    static let perms: [DiscordPerm] = [
        DiscordPerm(id: "view", title: CheinCopy(zh: "查看频道", en: "View channel"), detail: CheinCopy(zh: "看到这些频道里的消息", en: "See messages in these channels")),
        DiscordPerm(id: "send", title: CheinCopy(zh: "发送消息", en: "Send message"), detail: CheinCopy(zh: "在文字频道发言", en: "Post in text channels")),
        DiscordPerm(id: "pin", title: CheinCopy(zh: "置顶消息", en: "Pinned messages"), detail: CheinCopy(zh: "把消息设为置顶", en: "Pin message")),
        DiscordPerm(id: "event", title: CheinCopy(zh: "创建活动", en: "Create event"), detail: CheinCopy(zh: "发布俱乐部活动和组队", en: "Post club events and team-ups")),
        DiscordPerm(id: "manage", title: CheinCopy(zh: "管理频道", en: "Manage channels"), detail: CheinCopy(zh: "创建、编辑和删除频道", en: "Create, edit, and delete channels")),
        DiscordPerm(id: "mute", title: CheinCopy(zh: "禁言成员", en: "Mute members"), detail: CheinCopy(zh: "暂时阻止成员发言", en: "Temporarily mute members")),
        DiscordPerm(id: "announce", title: CheinCopy(zh: "在 #公告 发言", en: "Post in #announcements"), detail: CheinCopy(zh: "向全体成员发布公告", en: "Post an announcement to all members"))
    ]

    static func permDefaults(_ role: String) -> [Bool] {
        switch role {
        case "群主", "管理员":
            return Array(repeating: true, count: perms.count)
        case "领队":
            return [true, true, true, true, false, false, true]
        default:
            return [true, true, false, false, false, false, false]
        }
    }

    static func colorIndex(for role: String) -> Int {
        switch role {
        case "群主": return 0
        case "管理员": return 1
        case "领队": return 2
        case "成员": return 3
        default: return 0
        }
    }

    static func roleName(_ role: String) -> CheinCopy {
        switch role {
        case "群主": return CheinCopy(zh: "群主", en: "Owner")
        case "管理员": return CheinCopy(zh: "管理员", en: "Admin")
        case "领队": return CheinCopy(zh: "领队", en: "Group leader")
        case "成员": return CheinCopy(zh: "成员", en: "Member")
        default: return CheinCopy(zh: role, en: role)
        }
    }

    static let roleRows: [(name: String, detail: CheinCopy, count: Int)] = [
        ("群主", CheinCopy(zh: "全部权限", en: "All permissions"), 1),
        ("管理员", CheinCopy(zh: "管理频道、置顶消息、禁言", en: "Manage channels, pinned messages, mutes"), 2),
        ("领队", CheinCopy(zh: "创建活动、在 #公告 发言", en: "Create events, post in #announcements"), 3),
        ("成员", CheinCopy(zh: "查看与发言", en: "View and post"), 6)
    ]

    static let people: [DiscordPerson] = [
        DiscordPerson(id: "host", name: host, letter: "陈", role: CheinCopy(zh: "群主", en: "Owner"), tint: 2, online: true, isMe: false),
        DiscordPerson(id: "you", name: CheinCopy(zh: "阿柚", en: "Ayou"), letter: "柚", role: CheinCopy(zh: "成员", en: "Member"), tint: 3, online: true, isMe: false),
        DiscordPerson(id: "lin", name: CheinCopy(zh: "林野", en: "Lin Ye"), letter: "野", role: CheinCopy(zh: "管理员", en: "Admin"), tint: 0, online: true, isMe: false),
        DiscordPerson(id: "bei", name: CheinCopy(zh: "小北", en: "Xiao Bei"), letter: "北", role: CheinCopy(zh: "成员", en: "Member"), tint: 0, online: false, isMe: false),
        DiscordPerson(id: "mo", name: CheinCopy(zh: "墨墨", en: "Mo Mo"), letter: "墨", role: CheinCopy(zh: "成员", en: "Member"), tint: 0, online: false, isMe: false),
        DiscordPerson(id: "me", name: CheinCopy(zh: "探索者", en: "Explorer"), letter: "探", role: CheinCopy(zh: "成员", en: "Member"), tint: 4, online: true, isMe: true, picture: "avatar.jpg")
    ]

    static let messages: [DiscordSearchHit] = [
        DiscordSearchHit(id: "m1", name: host, letter: "陈", tint: 2, channel: CheinCopy(zh: "公告", en: "Announcements"), time: CheinCopy(zh: "12月9日 10:00", en: "Dec 9, 10:00"), body: CheinCopy(zh: "俱乐部守则：集合不迟到、拍照先征得同意、离队前在频道里说一声。", en: "Club rules: be on time, ask before taking photos, and say so in the channel before you leave the group.")),
        DiscordSearchHit(id: "m2", name: host, letter: "陈", tint: 2, channel: CheinCopy(zh: "公告", en: "Announcements"), time: nil, body: CheinCopy(zh: "本周活动：周五外滩夜行，周日苏州河骑行。报名请看 #活动通知", en: "This week: Bund Night Walk on Friday, Suzhou Creek ride on Sunday. Sign up in #event-notices.")),
        DiscordSearchHit(id: "m3", name: host, letter: "陈", tint: 2, channel: CheinCopy(zh: "闲聊", en: "Chat"), time: CheinCopy(zh: "今天 18:02", en: "Today 18:02"), body: CheinCopy(zh: "各位今晚的外滩夜行照常，天气不错", en: "Tonight's Bund Night Walk is on. The weather looks good.")),
        DiscordSearchHit(id: "m4", name: CheinCopy(zh: "林野", en: "Lin Ye"), letter: "野", tint: 1, channel: CheinCopy(zh: "闲聊", en: "Chat"), time: nil, body: CheinCopy(zh: "收到，我带两位朋友", en: "Got it. I'll bring two friends.")),
        DiscordSearchHit(id: "m5", name: host, letter: "陈", tint: 2, channel: CheinCopy(zh: "闲聊", en: "Chat"), time: CheinCopy(zh: "21:04", en: "21:04"), body: CheinCopy(zh: "今晚 19:30 老码头集合 @探索者 记得带上次的通关卡", en: "Meet at Old Dock at 19:30 tonight. @Explorer, bring last time's clear card.")),
        DiscordSearchHit(id: "m6", name: CheinCopy(zh: "林野", en: "Lin Ye"), letter: "野", tint: 1, channel: CheinCopy(zh: "集合点", en: "Meeting point"), time: nil, body: CheinCopy(zh: "@探索者 你从哪个口进来？我在 2 号门等", en: "@Explorer, which entrance are you using? I'll wait at gate 2.")),
        DiscordSearchHit(id: "m7", name: CheinCopy(zh: "墨墨", en: "Mo Mo"), letter: "墨", tint: 0, channel: CheinCopy(zh: "照片墙", en: "Photo wall"), time: nil, body: CheinCopy(zh: "这组好出片！", en: "This set looks great."))
    ]

    static let notices: [DiscordNotice] = [
        DiscordNotice(id: "n1", letter: "夜", tint: 1, mention: true, title: CheinCopy(zh: "林野 在 #集合点 提到了你", en: "Lin Ye mentioned you in #meetup"), body: CheinCopy(zh: "@探索者 你从哪个口进来？我在 2 号门等", en: "@Explorer, which entrance are you using? I'll wait at gate 2."), when: CheinCopy(zh: "2 分钟前", en: "2 min ago"), unread: true, order: 0),
        DiscordNotice(id: "n2", letter: "夜", tint: 1, mention: true, title: CheinCopy(zh: "群主·老陈 在 #闲聊 提到了你", en: "Lao Chen mentioned you in #chat"), body: CheinCopy(zh: "今晚 19:30 老码头集合 @探索者 记得带上次的通关卡", en: "Meet at Old Dock at 19:30 tonight. @Explorer, bring last time's clear card."), when: CheinCopy(zh: "21:04", en: "21:04"), unread: true, order: 1),
        DiscordNotice(id: "n3", letter: "夜", tint: 1, mention: false, title: CheinCopy(zh: "外滩夜行俱乐部 有新活动", en: "Bund Night Walk Club has a new event"), body: CheinCopy(zh: "圣诞夜 · 城市寻树 · 12月24日 18:00", en: "Christmas Eve · City Tree Hunt · Dec 24, 18:00"), when: CheinCopy(zh: "1 小时前", en: "1 hr ago"), unread: false, order: 2),
        DiscordNotice(id: "n4", letter: "摄", tint: 0, mention: false, title: CheinCopy(zh: "苏州河摄影社 · #器材交流", en: "Suzhou Creek Photo Club · #gear-talk"), body: CheinCopy(zh: "阿柚：别买过期卷就行 😂", en: "A-You: Just don't buy expired coupons 😂"), when: CheinCopy(zh: "昨天", en: "Yesterday"), unread: false, order: 3),
        DiscordNotice(id: "n5", letter: "圣", tint: 3, mention: false, title: CheinCopy(zh: "圣诞颂歌 · 城市夜游", en: "Christmas Carol · City night walk"), body: CheinCopy(zh: "第 3 条线索已解锁", en: "Clue 3 unlocked"), when: CheinCopy(zh: "周一", en: "Monday"), unread: false, order: 4)
    ]

    static let repeats: [CheinCopy] = [
        CheinCopy(zh: "不重复", en: "Don't repeat"),
        CheinCopy(zh: "每周", en: "Weekly"),
        CheinCopy(zh: "每两周", en: "Every two weeks"),
        CheinCopy(zh: "每月", en: "Monthly")
    ]

    static let repeatToasts: [CheinCopy] = [
        CheinCopy(zh: "重复：不重复", en: "Repeat: Don't repeat"),
        CheinCopy(zh: "重复：每周", en: "Repeat: Weekly"),
        CheinCopy(zh: "重复：每两周", en: "Repeat: Every two weeks"),
        CheinCopy(zh: "重复：每月", en: "Repeat: Monthly")
    ]

    static let hostedBy = CheinCopy(
        zh: "外滩夜行俱乐部 · 由 群主·老陈 发起",
        en: "Bund Night Walk Club · hosted by Lao Chen"
    )

    static let inServer = CheinCopy(zh: "在 外滩夜行俱乐部 中", en: "In Bund Night Walk Club")

    static func listSubtitle(count: Int) -> CheinCopy {
        if count == 4 {
            return CheinCopy(zh: "外滩夜行俱乐部 · 4 个活动", en: "Bund Night Walk Club · 4 events")
        }
        let word = count == 1 ? "event" : "events"
        return CheinCopy(zh: "\(server.zh) · \(count) 个活动", en: "\(server.en) · \(count) \(word)")
    }

    static func interestLine(count: Int) -> CheinCopy {
        switch count {
        case 18: return CheinCopy(zh: "18 人感兴趣", en: "18 interested")
        case 9: return CheinCopy(zh: "9 人感兴趣", en: "9 interested")
        case 6: return CheinCopy(zh: "6 人感兴趣", en: "6 interested")
        case 42: return CheinCopy(zh: "42 人感兴趣", en: "42 interested")
        case 1: return CheinCopy(zh: "1 人感兴趣", en: "1 interested")
        default: return CheinCopy(zh: "\(count) 人感兴趣", en: "\(count) interested")
        }
    }

    static func inviteLine(title: CheinCopy) -> CheinCopy {
        switch title.zh {
        case "外滩夜行 · 老码头集合":
            return CheinCopy(
                zh: "群主·老陈 邀请你参加「外滩夜行 · 老码头集合」",
                en: "Lao Chen invited you to “Bund Night Walk · Meet at Old Dock”"
            )
        case "苏州河骑行 · 周日慢骑":
            return CheinCopy(
                zh: "群主·老陈 邀请你参加「苏州河骑行 · 周日慢骑」",
                en: "Lao Chen invited you to “Suzhou Creek ride · Sunday slow ride”"
            )
        case "新人见面会":
            return CheinCopy(
                zh: "群主·老陈 邀请你参加「新人见面会」",
                en: "Lao Chen invited you to “Newcomer meetup”"
            )
        case "圣诞夜 · 城市寻树":
            return CheinCopy(
                zh: "群主·老陈 邀请你参加「圣诞夜 · 城市寻树」",
                en: "Lao Chen invited you to “Christmas Eve · City Tree Hunt”"
            )
        default:
            return CheinCopy(
                zh: "\(host.zh) 邀请你参加「\(title.zh)」",
                en: "\(host.en) invited you to “\(title.en)”"
            )
        }
    }

    static let slowOptions: [CheinCopy] = [
        CheinCopy(zh: "关闭", en: "Off"),
        CheinCopy(zh: "5 秒", en: "5 seconds"),
        CheinCopy(zh: "30 秒", en: "30 seconds"),
        CheinCopy(zh: "1 分钟", en: "1 minute"),
        CheinCopy(zh: "5 分钟", en: "5 minutes"),
        CheinCopy(zh: "1 小时", en: "1 hour")
    ]

    static let hideOptions: [CheinCopy] = [
        CheinCopy(zh: "1 小时", en: "1 hour"),
        CheinCopy(zh: "24 小时", en: "24 hours"),
        CheinCopy(zh: "3 天", en: "3 days"),
        CheinCopy(zh: "1 周", en: "1 week")
    ]

    static let setupSteps: [DiscordSetupStep] = [
        DiscordSetupStep(id: "icon", title: CheinCopy(zh: "上传服务器图标", en: "Upload server icon"), detail: CheinCopy(zh: "让成员一眼认出你的俱乐部", en: "Help members recognize your club at a glance"), busy: CheinCopy(zh: "上传中…", en: "Uploading…")),
        DiscordSetupStep(id: "invite", title: CheinCopy(zh: "邀请你的好友", en: "Invite your friends"), detail: CheinCopy(zh: "分享邀请链接，7 天内有效", en: "Share an invite link. It works for 7 days."), busy: CheinCopy(zh: "发送中…", en: "Sending…")),
        DiscordSetupStep(id: "chan", title: CheinCopy(zh: "创建第一个频道", en: "Create your first channel"), detail: CheinCopy(zh: "比如 #集合点、#照片墙", en: "For example #meetup or #photo-wall"), busy: CheinCopy(zh: "处理中…", en: "Processing…")),
        DiscordSetupStep(id: "msg", title: CheinCopy(zh: "发送第一条消息", en: "Send the first message"), detail: CheinCopy(zh: "在 #闲聊 打个招呼", en: "Say hi in #chat"), busy: CheinCopy(zh: "处理中…", en: "Processing…")),
        DiscordSetupStep(id: "event", title: CheinCopy(zh: "创建第一个活动", en: "Create your first event"), detail: CheinCopy(zh: "成员可以标记感兴趣", en: "Members can mark interest"), busy: CheinCopy(zh: "处理中…", en: "Processing…"))
    ]

    static let friends: [DiscordPerson] = people.filter { ["lin", "you", "bei", "mo"].contains($0.id) }

    static func serverName(template id: Int) -> CheinCopy {
        let template = templates[id]
        if id == 0 {
            return CheinCopy(zh: "探索者的服务器", en: "Explorer's server")
        }
        return CheinCopy(zh: "探索者的\(template.name.zh)", en: "Explorer's \(template.name.en)")
    }

    static func joinedServer(from link: String) -> CheinCopy {
        if link.contains("c2") { return CheinCopy(zh: "苏州河摄影社", en: "Suzhou Creek Photo Club") }
        if link.contains("c3") { return CheinCopy(zh: "圣诞颂歌 · 城市夜游", en: "Christmas Carol · City night walk") }
        if link.contains("c4") { return CheinCopy(zh: "城瘾官方", en: "Chein Official") }
        return server
    }

    static func linkIsValid(_ text: String) -> Bool {
        ["c1", "c2", "c3", "c4"].contains { text.contains($0) }
    }
}

/// A pushed page as the prototype pushes it: `P.nav.push(id, params, state)`.
/// Encoded into the navigation path as `id#state?key=value&…` so every push can carry its state and params.
enum DiscordLink {
    struct Target: Equatable {
        let id: String
        let state: String
        let params: [String: String]
    }

    static func encode(_ id: String, state: String = "normal", params: [String: String] = [:]) -> String {
        var link = id
        if state != "normal" { link += "#" + escape(state) }
        if !params.isEmpty {
            let pairs: [String] = params.keys.sorted().map { key in
                escape(key) + "=" + escape(params[key] ?? "")
            }
            link += "?" + pairs.joined(separator: "&")
        }
        return link
    }

    static func decode(_ link: String) -> Target {
        var head = link
        var query = ""
        if let mark = link.firstIndex(of: "?") {
            head = String(link[link.startIndex..<mark])
            query = String(link[link.index(after: mark)...])
        }
        var id = head
        var state = "normal"
        if let hash = head.firstIndex(of: "#") {
            id = String(head[head.startIndex..<hash])
            state = unescape(String(head[head.index(after: hash)...]))
        }
        var params: [String: String] = [:]
        for pair in query.split(separator: "&") {
            let parts = pair.split(separator: "=", maxSplits: 1).map(String.init)
            guard let key = parts.first, !key.isEmpty else { continue }
            params[unescape(key)] = parts.count > 1 ? unescape(parts[1]) : ""
        }
        return Target(id: id, state: state.isEmpty ? "normal" : state, params: params)
    }

    private static func escape(_ text: String) -> String {
        text.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? text
    }

    private static func unescape(_ text: String) -> String {
        text.removingPercentEncoding ?? text
    }
}

enum DiscordCalendar {
    struct Day: Identifiable, Equatable {
        let index: Int
        let day: Int
        let inMonth: Bool
        let isToday: Bool
        let hasEvent: Bool
        var id: Int { index }
    }

    struct Page: Equatable {
        let title: CheinCopy
        let cells: [Day]
        let isDecember: Bool
    }

    static func page(offset: Int, events: [DiscordEvent], showEvents: Bool) -> Page {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        let base = calendar.date(from: DateComponents(year: 2026, month: 12, day: 1)) ?? Date()
        let start = calendar.date(byAdding: .month, value: offset, to: base) ?? base
        let year = calendar.component(.year, from: start)
        let month = calendar.component(.month, from: start)
        let isDecember = year == 2026 && month == 12
        let dayCount = calendar.range(of: .day, in: .month, for: start)?.count ?? 30
        let leading = calendar.component(.weekday, from: start) - 1
        let previous = calendar.date(byAdding: .month, value: -1, to: start) ?? start
        let previousCount = calendar.range(of: .day, in: .month, for: previous)?.count ?? 30
        let marked = showEvents && isDecember ? eventDays(events) : []
        var cells: [Day] = []
        var index = 0
        if leading > 0 {
            for day in (previousCount - leading + 1)...previousCount {
                cells.append(Day(index: index, day: day, inMonth: false, isToday: false, hasEvent: false))
                index += 1
            }
        }
        for day in 1...dayCount {
            cells.append(Day(index: index, day: day, inMonth: true, isToday: isDecember && day == 11, hasEvent: marked.contains(day)))
            index += 1
        }
        var trailing = 1
        while cells.count % 7 != 0 {
            cells.append(Day(index: index, day: trailing, inMonth: false, isToday: false, hasEvent: false))
            trailing += 1
            index += 1
        }
        let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        let title = (year == 2026 && month == 12)
            ? CheinCopy(zh: "2026年12月", en: "Dec 2026")
            : CheinCopy(zh: "\(year)年\(month)月", en: "\(months[month - 1]) \(year)")
        return Page(title: title, cells: cells, isDecember: isDecember)
    }

    static func eventDays(_ events: [DiscordEvent]) -> Set<Int> {
        var days: Set<Int> = []
        for event in events {
            for day in event.series.isEmpty ? [event.day] : event.series where !event.skipped.contains(day) {
                days.insert(day)
            }
        }
        return days
    }

    static func events(on day: Int, from events: [DiscordEvent]) -> [DiscordEvent] {
        events.filter { event in
            let days = event.series.isEmpty ? [event.day] : event.series
            return days.contains(day) && !event.skipped.contains(day)
        }
    }

    static let dayLabels: [Int: CheinCopy] = [
        1: CheinCopy(zh: "12月1日 周二", en: "Tue, Dec 1"),
        2: CheinCopy(zh: "12月2日 周三", en: "Wed, Dec 2"),
        3: CheinCopy(zh: "12月3日 周四", en: "Thu, Dec 3"),
        4: CheinCopy(zh: "12月4日 周五", en: "Fri, Dec 4"),
        5: CheinCopy(zh: "12月5日 周六", en: "Sat, Dec 5"),
        6: CheinCopy(zh: "12月6日 周日", en: "Sun, Dec 6"),
        7: CheinCopy(zh: "12月7日 周一", en: "Mon, Dec 7"),
        8: CheinCopy(zh: "12月8日 周二", en: "Tue, Dec 8"),
        9: CheinCopy(zh: "12月9日 周三", en: "Wed, Dec 9"),
        10: CheinCopy(zh: "12月10日 周四", en: "Thu, Dec 10"),
        11: CheinCopy(zh: "12月11日 周五", en: "Fri, Dec 11"),
        12: CheinCopy(zh: "12月12日 周六", en: "Sat, Dec 12"),
        13: CheinCopy(zh: "12月13日 周日", en: "Sun, Dec 13"),
        14: CheinCopy(zh: "12月14日 周一", en: "Mon, Dec 14"),
        15: CheinCopy(zh: "12月15日 周二", en: "Tue, Dec 15"),
        16: CheinCopy(zh: "12月16日 周三", en: "Wed, Dec 16"),
        17: CheinCopy(zh: "12月17日 周四", en: "Thu, Dec 17"),
        18: CheinCopy(zh: "12月18日 周五", en: "Fri, Dec 18"),
        19: CheinCopy(zh: "12月19日 周六", en: "Sat, Dec 19"),
        20: CheinCopy(zh: "12月20日 周日", en: "Sun, Dec 20"),
        21: CheinCopy(zh: "12月21日 周一", en: "Mon, Dec 21"),
        22: CheinCopy(zh: "12月22日 周二", en: "Tue, Dec 22"),
        23: CheinCopy(zh: "12月23日 周三", en: "Wed, Dec 23"),
        24: CheinCopy(zh: "12月24日 周四", en: "Thu, Dec 24"),
        25: CheinCopy(zh: "12月25日 周五", en: "Fri, Dec 25"),
        26: CheinCopy(zh: "12月26日 周六", en: "Sat, Dec 26"),
        27: CheinCopy(zh: "12月27日 周日", en: "Sun, Dec 27"),
        28: CheinCopy(zh: "12月28日 周一", en: "Mon, Dec 28"),
        29: CheinCopy(zh: "12月29日 周二", en: "Tue, Dec 29"),
        30: CheinCopy(zh: "12月30日 周三", en: "Wed, Dec 30"),
        31: CheinCopy(zh: "12月31日 周四", en: "Thu, Dec 31")
    ]

    static let dayShort: [Int: CheinCopy] = [
        1: CheinCopy(zh: "12月1日", en: "Dec 1"),
        2: CheinCopy(zh: "12月2日", en: "Dec 2"),
        3: CheinCopy(zh: "12月3日", en: "Dec 3"),
        4: CheinCopy(zh: "12月4日", en: "Dec 4"),
        5: CheinCopy(zh: "12月5日", en: "Dec 5"),
        6: CheinCopy(zh: "12月6日", en: "Dec 6"),
        7: CheinCopy(zh: "12月7日", en: "Dec 7"),
        8: CheinCopy(zh: "12月8日", en: "Dec 8"),
        9: CheinCopy(zh: "12月9日", en: "Dec 9"),
        10: CheinCopy(zh: "12月10日", en: "Dec 10"),
        11: CheinCopy(zh: "12月11日", en: "Dec 11"),
        12: CheinCopy(zh: "12月12日", en: "Dec 12"),
        13: CheinCopy(zh: "12月13日", en: "Dec 13"),
        14: CheinCopy(zh: "12月14日", en: "Dec 14"),
        15: CheinCopy(zh: "12月15日", en: "Dec 15"),
        16: CheinCopy(zh: "12月16日", en: "Dec 16"),
        17: CheinCopy(zh: "12月17日", en: "Dec 17"),
        18: CheinCopy(zh: "12月18日", en: "Dec 18"),
        19: CheinCopy(zh: "12月19日", en: "Dec 19"),
        20: CheinCopy(zh: "12月20日", en: "Dec 20"),
        21: CheinCopy(zh: "12月21日", en: "Dec 21"),
        22: CheinCopy(zh: "12月22日", en: "Dec 22"),
        23: CheinCopy(zh: "12月23日", en: "Dec 23"),
        24: CheinCopy(zh: "12月24日", en: "Dec 24"),
        25: CheinCopy(zh: "12月25日", en: "Dec 25"),
        26: CheinCopy(zh: "12月26日", en: "Dec 26"),
        27: CheinCopy(zh: "12月27日", en: "Dec 27"),
        28: CheinCopy(zh: "12月28日", en: "Dec 28"),
        29: CheinCopy(zh: "12月29日", en: "Dec 29"),
        30: CheinCopy(zh: "12月30日", en: "Dec 30"),
        31: CheinCopy(zh: "12月31日", en: "Dec 31")
    ]

    static func decemberLabel(day: Int) -> CheinCopy {
        if let copy = dayLabels[day] { return copy }
        return CheinCopy(zh: "12月\(day)日", en: "Dec \(day)")
    }

    static func shortLabel(day: Int) -> CheinCopy {
        if let copy = dayShort[day] { return copy }
        return CheinCopy(zh: "12月\(day)日", en: "Dec \(day)")
    }

    static func cardWhen(day: Int, start: String) -> CheinCopy {
        switch (day, start) {
        case (12, "19:30"): return CheinCopy(zh: "12月12日 周六 · 19:30", en: "Sat, Dec 12 · 19:30")
        case (14, "09:00"): return CheinCopy(zh: "12月14日 周一 · 09:00", en: "Mon, Dec 14 · 09:00")
        case (17, "20:00"): return CheinCopy(zh: "12月17日 周四 · 20:00", en: "Thu, Dec 17 · 20:00")
        case (24, "18:00"): return CheinCopy(zh: "12月24日 周四 · 18:00", en: "Thu, Dec 24 · 18:00")
        default:
            let label = decemberLabel(day: day)
            return CheinCopy(zh: "\(label.zh) · \(start)", en: "\(label.en) · \(start)")
        }
    }

    static func inviteWhen(day: Int, time: String) -> CheinCopy {
        switch (day, time) {
        case (12, "19:30"): return CheinCopy(zh: "12/12 周六 19:30", en: "12/12 Sat 19:30")
        case (14, "09:00"): return CheinCopy(zh: "12/14 周一 09:00", en: "12/14 Mon 09:00")
        case (17, "20:00"): return CheinCopy(zh: "12/17 周四 20:00", en: "12/17 Thu 20:00")
        case (24, "18:00"): return CheinCopy(zh: "12/24 周四 18:00", en: "12/24 Thu 18:00")
        default:
            let label = decemberLabel(day: day)
            let weekdayZh = label.zh.split(separator: " ").last.map(String.init) ?? ""
            let weekdayEn = label.en.split(separator: ",").first.map(String.init) ?? ""
            return CheinCopy(zh: "12/\(day) \(weekdayZh) \(time)", en: "12/\(day) \(weekdayEn) \(time)")
        }
    }

    static func seriesLine(_ days: [Int]) -> CheinCopy {
        if days == [12, 19, 26] {
            return CheinCopy(zh: "12日 · 19日 · 26日", en: "Dec 12 · Dec 19 · Dec 26")
        }
        if days == [3, 17, 31] {
            return CheinCopy(zh: "3日 · 17日 · 31日", en: "Dec 3 · Dec 17 · Dec 31")
        }
        return CheinCopy(
            zh: days.map { "\($0)日" }.joined(separator: " · "),
            en: days.map { "Dec \($0)" }.joined(separator: " · ")
        )
    }

    static func seriesChip(_ day: Int) -> CheinCopy {
        switch day {
        case 12: return CheinCopy(zh: "12日", en: "12")
        case 19: return CheinCopy(zh: "19日", en: "19")
        case 26: return CheinCopy(zh: "26日", en: "26")
        case 3: return CheinCopy(zh: "3日", en: "3")
        case 17: return CheinCopy(zh: "17日", en: "17")
        case 31: return CheinCopy(zh: "31日", en: "31")
        default: return CheinCopy(zh: "\(day)日", en: "\(day)")
        }
    }

    static func dayAria(day: Int, hasEvent: Bool) -> CheinCopy {
        guard hasEvent else { return shortLabel(day: day) }
        switch day {
        case 12: return CheinCopy(zh: "12月12日，有活动", en: "Dec 12, Has events")
        case 14: return CheinCopy(zh: "12月14日，有活动", en: "Dec 14, Has events")
        case 17: return CheinCopy(zh: "12月17日，有活动", en: "Dec 17, Has events")
        case 19: return CheinCopy(zh: "12月19日，有活动", en: "Dec 19, Has events")
        case 24: return CheinCopy(zh: "12月24日，有活动", en: "Dec 24, Has events")
        case 26: return CheinCopy(zh: "12月26日，有活动", en: "Dec 26, Has events")
        case 31: return CheinCopy(zh: "12月31日，有活动", en: "Dec 31, Has events")
        default: return CheinCopy(zh: "12月\(day)日，有活动", en: "Dec \(day), Has events")
        }
    }
}

final class DiscordSession: ObservableObject {
    let rootPage: String
    let rootState: String

    @Published var path: [String] = []
    /// The data sheet a newly opened sheet covers. It scales back to about 0.92.
    @Published var sheetBehind: DiscordSheet?
    @Published var sheet: DiscordSheet? {
        didSet { rememberCoveredSheet(oldValue) }
    }
    @Published var dialog: DiscordDialog?
    /// Shown after the menu that asked for it has finished dismissing.
    var queuedDialog: DiscordDialog?
    @Published var toast: CheinCopy?
    @Published var toastToken = 0
    @Published var undo: DiscordUndo?
    @Published var undoToken = 0
    @Published var deleteHaptic = 0

    @Published var events: [DiscordEvent]
    @Published var interestOn: Set<String> = []
    @Published var seededInterest: Set<String> = []
    @Published var accepted: Set<String> = []
    @Published var acceptExtra: Set<String> = []
    @Published var monthOffset = 0
    @Published var selectedDay = 12
    @Published var selectedEvent = "e1"
    @Published var draftDay = 20
    var justCreatedEvent: String?

    @Published var eventVoice = true
    @Published var eventName = ""
    @Published var eventAbout = ""
    @Published var eventRemind = true
    @Published var eventSync = true
    @Published var eventRepeat = 0
    @Published var eventNameError = false

    @Published var channelType = 0
    @Published var channelName = ""
    @Published var channelCategory = 1
    @Published var channelPrivate = false
    @Published var channelNameError = false
    @Published var extraCategories: [CheinCopy] = []

    /// Name of the channel just created; the new category chip / row flashes in (prototype `.dc-new`).
    @Published var justCreatedChannel: String?
    @Published var categoryName = ""
    @Published var categoryPrivate = false
    @Published var categoryNameError = false

    @Published var settingsName = ""
    @Published var settingsTopic = ""
    @Published var slowIndex = 0
    @Published var hideIndex = 2
    @Published var settingsNameError = false
    @Published var didAutoDelete = false

    @Published var serverPhase = ""
    @Published var serverTemplateID = 1
    @Published var serverName = ""
    @Published var serverNameError = false
    @Published var didAutoSetup = false

    @Published var joinLink = ""
    @Published var joinTried = false

    @Published var searchQuery = ""
    @Published var searchTab = 0
    @Published var notifyTab = 0
    @Published var notices: [DiscordNotice]

    @Published private(set) var roleRows = DiscordData.roleRows
    @Published private(set) var people = DiscordData.people
    @Published var editingRole = ""
    @Published var editingCategory: CheinCopy?
    @Published var roleNameText = ""
    @Published var roleNameSeeded = false
    @Published var roleNameError = false
    @Published var roleColor = 0
    @Published var rolePerms: [Bool]
    @Published var removedMembers: Set<String> = []

    @Published var profileName = ""
    @Published var profileBio = ""
    @Published var profileSeeded = false
    @Published var profileError = false

    @Published var setupDone: Set<String> = []
    @Published var setupFold = false
    @Published var setupBusy: String?
    @Published var inviteSent: Set<String> = []
    @Published var inviteQuery = ""
    @Published var didAutoCalendar = false

    /// The form whose primary button is spinning (prototype `.btn.busy`), e.g. "event", "channel".
    @Published var busyKey: String?
    /// Bumps when a busy action lands; the root plays the prototype's success haptic.
    @Published var busyDone = 0
    /// Bumps when a form refuses to submit; the root plays a warning haptic.
    @Published var refusal = 0

    init(pageID: String, state: String) {
        rootPage = pageID
        rootState = state
        events = DiscordData.events
        notices = DiscordData.notices
        rolePerms = DiscordData.permDefaults("")
        if pageID == "dc-event", state == "interested" {
            interestOn.insert("e1")
            seededInterest.insert("e1")
        }
        if pageID == "dc-channel-create", state == "private" {
            channelPrivate = true
        }
        if pageID == "dc-event-create", state == "error" {
            eventNameError = true
        }
        if pageID == "dc-channel-create", state == "error" {
            channelNameError = true
        }
        if pageID == "dc-join", state != "normal" {
            joinLink = "chein.cn/i/xx"
        }
        if pageID == "dc-join", state == "invalid" {
            joinTried = true
        }
        if pageID == "dc-search", state == "no-results" {
            searchQuery = "火星"
        }
        if pageID == "dc-notify", state == "mentions" {
            notifyTab = 1
        }
    }

    func binding<T>(_ keyPath: ReferenceWritableKeyPath<DiscordSession, T>) -> Binding<T> {
        Binding(get: { self[keyPath: keyPath] }, set: { self[keyPath: keyPath] = $0 })
    }

    func isBusy(_ key: String) -> Bool { busyKey == key }

    /// Prototype busy buttons: spinner for `seconds`, then the outcome. Ignores taps while one is running.
    func runBusy(_ key: String, seconds: Double, success: Bool = true, then: @escaping () -> Void) {
        guard busyKey == nil else { return }
        busyKey = key
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { [weak self] in
            guard let self else { return }
            self.busyKey = nil
            if success { self.busyDone += 1 }
            then()
        }
    }

    func show(_ copy: CheinCopy) {
        toastToken += 1
        toast = copy
    }

    /// Prototype `data-push` / `P.nav.push(id, params, state)`: own pages and other lanes' pages alike.
    func open(_ pageID: String, state: String = "normal", params: [String: String] = [:]) {
        path.append(DiscordLink.encode(CheinLink.to(pageID), state: state, params: params))
    }

    func pop() {
        guard !path.isEmpty else { CheinRoute.exitRoute(); return }
        path.removeLast()
    }

    func openCalendarIfNeeded() {
        guard !didAutoCalendar else { return }
        didAutoCalendar = true
        open("dc-calendar")
    }

    func openEvent(_ id: String) {
        selectedEvent = id
        open("dc-event")
    }

    func openEventCreate(day: Int?) {
        draftDay = day ?? 20
        eventVoice = true
        eventName = ""
        eventAbout = ""
        eventRemind = true
        eventSync = true
        eventRepeat = 0
        eventNameError = false
        open("dc-event-create")
    }

    func openRole(name: String, category: CheinCopy? = nil) {
        editingRole = name
        editingCategory = category
        rolePerms = DiscordData.permDefaults(name)
        roleColor = DiscordData.colorIndex(for: name)
        roleNameSeeded = false
        roleNameText = ""
        removedMembers = []
        open("dc-role-edit")
    }

    func interestedCount(_ event: DiscordEvent) -> Int {
        var count = event.interested
        let on = interestOn.contains(event.id)
        let seeded = seededInterest.contains(event.id)
        if on != seeded { count += on ? 1 : -1 }
        if acceptExtra.contains(event.id) { count += 1 }
        return max(0, count)
    }

    func toggleInterest(_ id: String, detail: Bool) {
        if interestOn.contains(id) {
            interestOn.remove(id)
            show(CheinCopy(zh: "已取消", en: "Canceled"))
        } else {
            interestOn.insert(id)
            show(detail
                ? CheinCopy(zh: "开始前 30 分钟会提醒你", en: "We'll remind you 30 minutes before it starts")
                : CheinCopy(zh: "已标记感兴趣 · 开始前会提醒你", en: "Marked interested · We'll remind you before it starts"))
        }
    }

    func acceptInvite(_ id: String) {
        guard !accepted.contains(id) else { return }
        if interestOn.contains(id) { acceptExtra.insert(id) }
        accepted.insert(id)
        interestOn.insert(id)
        show(CheinCopy(zh: "已接受邀请 · 出发前 30 分钟提醒你", en: "Invite accepted · We'll remind you 30 minutes before departure"))
    }

    func shiftMonth(_ delta: Int) {
        monthOffset += delta
        let shown = DiscordCalendar.page(offset: monthOffset, events: events, showEvents: true)
        selectedDay = shown.isDecember ? 12 : 1
    }

    func createEvent() {
        let name = eventName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else {
            eventNameError = true
            refusal += 1
            return
        }
        runBusy("event", seconds: 0.8) { [weak self] in
            self?.landEvent(name: name)
        }
    }

    private func landEvent(name: String) {
        let voice = eventVoice
        let about = eventAbout.trimmingCharacters(in: .whitespacesAndNewlines)
        let event = DiscordEvent(
            id: "n\(events.count)",
            title: CheinCopy(zh: name, en: name),
            day: draftDay,
            time: "19:30",
            place: voice ? CheinCopy(zh: "#语音", en: "#voice") : CheinCopy(zh: "待定集合点", en: "Meeting point TBD"),
            about: about.isEmpty ? CheinCopy(zh: "新活动", en: "New event") : CheinCopy(zh: about, en: about),
            interested: 1,
            series: [],
            skipped: [],
            live: false,
            voice: voice,
            detailPage: nil,
            tint: 0,
            cover: "fe-night.jpg"
        )
        events.append(event)
        justCreatedEvent = event.id
        interestOn.insert(event.id)
        seededInterest.insert(event.id)
        show(CheinCopy(zh: "活动已创建 · 已同步到 #活动通知", en: "Event created · Synced to #event-notices"))
        pop()
    }

    func chooseRepeat(_ index: Int) {
        eventRepeat = index
        show(DiscordData.repeatToasts[index])
    }

    private func rememberCoveredSheet(_ old: DiscordSheet?) {
        if let old, let sheet, isDataSheet(old), isDataSheet(sheet), old != sheet {
            sheetBehind = old
        } else if !isDataSheet(sheet) {
            sheetBehind = nil
        }
    }

    private func isDataSheet(_ kind: DiscordSheet?) -> Bool {
        switch kind {
        case .share, .invite, .setup: return true
        default: return false
        }
    }

    func createChannel() {
        let name = channelName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else {
            channelNameError = true
            refusal += 1
            return
        }
        runBusy("channel", seconds: 0.7) { [weak self] in
            guard let self else { return }
            self.justCreatedChannel = name
            self.channelName = ""
            self.show(CheinCopy(zh: "已创建 #\(name)", en: "Created #\(name)"))
            self.pop()
        }
    }

    func createCategory() {
        let name = categoryName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else {
            categoryNameError = true
            refusal += 1
            return
        }
        runBusy("category", seconds: 0.6) { [weak self] in
            guard let self else { return }
            self.extraCategories.append(CheinCopy(zh: name, en: name))
            // Back on 创建频道 the new category is the selected chip.
            self.channelCategory = DiscordData.categories.count + self.extraCategories.count - 1
            self.categoryName = ""
            self.show(CheinCopy(zh: "已创建分类「\(name)」", en: "Created category “\(name)”"))
            self.pop()
        }
    }

    func saveSettings() {
        let name = settingsName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else {
            settingsNameError = true
            refusal += 1
            return
        }
        runBusy("settings", seconds: 0.9) { [weak self] in
            self?.show(CheinCopy(zh: "已保存", en: "Saved"))
            self?.pop()
        }
    }

    func presentDeleteChannel() {
        let name = settingsName.isEmpty ? DiscordData.channelTitle.zh : settingsName
        dialog = DiscordDialog(
            title: CheinCopy(zh: "删除 #\(name)？", en: "Delete #\(name)?"),
            message: CheinCopy(zh: "删除后频道里的所有消息都会消失，无法恢复。", en: "All messages in the channel will disappear and can't be recovered."),
            confirm: CheinCopy(zh: "删除频道", en: "Delete channel"),
            destructive: true,
            action: .deleteChannel
        )
    }

    func pickTemplate(_ id: Int) {
        serverTemplateID = id
        serverName = ""
        serverPhase = "step2"
    }

    /// Prototype: empty name falls back to 我的服务器; spinner 0.8 s; then 服务器已创建 and the setup sheet 0.35 s later.
    func createServer(lang: CheinLang, then: @escaping () -> Void) {
        if serverName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            serverName = CheinCopy(zh: "我的服务器", en: "My servers").text(lang)
        }
        runBusy("server", seconds: 0.8) { [weak self] in
            guard let self else { return }
            self.serverPhase = "step3"
            self.setupDone = []
            self.setupFold = false
            then()
        }
    }

    func joinServer() {
        let text = joinLink.trimmingCharacters(in: .whitespacesAndNewlines)
        guard DiscordData.linkIsValid(text) else {
            joinTried = true
            refusal += 1
            return
        }
        joinTried = false
        let server = DiscordData.joinedServer(from: text)
        runBusy("join", seconds: 0.8) { [weak self] in
            self?.show(CheinCopy(zh: "已加入「\(server.zh)」", en: "Joined “\(server.en)”"))
            self?.pop()
        }
    }

    func saveProfile() {
        let name = profileName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else {
            profileError = true
            refusal += 1
            return
        }
        runBusy("profile", seconds: 0.9) { [weak self] in
            self?.show(CheinCopy(zh: "已保存", en: "Saved"))
            self?.pop()
        }
    }

    func deleteRole() {
        guard editingCategory == nil, editingRole != "群主", editingRole != "成员",
              let index = roleRows.firstIndex(where: { $0.name == editingRole }),
              let base = roleRows.firstIndex(where: { $0.name == "成员" }) else { return }
        let count = roleRows[index].count
        roleRows[base].count += count
        roleRows.remove(at: index)
        for i in people.indices where people[i].role.zh == editingRole {
            people[i].role = DiscordData.roleName("成员")
        }
        show(CheinCopy(zh: "已删除身份组", en: "Role deleted"))
        pop()
    }

    /// Prototype: `data-busy` then back — no toast of its own.
    func saveRole(needsName: Bool) {
        if needsName {
            let name = roleNameText.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty else {
                roleNameError = true
                refusal += 1
                return
            }
        }
        runBusy("role", seconds: 0.9) { [weak self] in
            self?.pop()
        }
    }

    func ask(_ dialog: DiscordDialog) {
        self.dialog = dialog
    }

    func confirmDialog() {
        guard let dialog else { return }
        let action = dialog.action
        self.dialog = nil
        switch action {
        case .cancelEvent:
            pop()
        case .deleteChannel:
            let name = settingsName.isEmpty ? DiscordData.channelTitle.zh : settingsName
            show(CheinCopy(zh: "已删除 #\(name)", en: "Deleted #\(name)"))
            pop()
        case .removeMember(let id):
            removedMembers.insert(id)
            show(CheinCopy(zh: "已移除", en: "Removed"))
        case .deleteRole:
            deleteRole()
        case .deleteNotice(let id):
            deleteNotice(id)
        }
    }

    func deleteNotice(_ id: String) {
        guard let index = notices.firstIndex(where: { $0.id == id }) else { return }
        let notice = notices.remove(at: index)
        undoToken += 1
        deleteHaptic += 1
        undo = DiscordUndo(
            token: undoToken,
            message: CheinCopy(zh: "已删除这条通知", en: "This notification was deleted"),
            notice: notice
        )
    }

    func undoDelete() {
        guard let undo else { return }
        notices.append(undo.notice)
        notices.sort { $0.order < $1.order }
        self.undo = nil
    }

    func expireUndoIfNeeded() {
        undo = nil
    }

    func startSetup(_ id: String) {
        guard !setupDone.contains(id) else { return }
        setupBusy = id
        setupBusy = nil
        setupDone.insert(id)
        if setupDone.count == DiscordData.setupSteps.count {
            show(CheinCopy(zh: "服务器设置完成", en: "Server setup complete"))
        }
    }

    func resetSetup() {
        setupDone = []
        setupFold = false
        setupBusy = nil
    }

    func sendInvite(_ id: String) {
        guard !inviteSent.contains(id) else { return }
        inviteSent.insert(id)
        show(CheinCopy(zh: "已发送邀请", en: "Invite sent"))
    }

    func phase(for state: String) -> String {
        if serverPhase == "step3" || state == "step3" { return "step3" }
        if state == "saving" { return "saving" }
        if serverPhase == "step2" || state == "step2" { return "step2" }
        return "normal"
    }

    var inviteTarget: DiscordEvent? {
        events.first { !$0.voice && !accepted.contains($0.id) } ?? events.first
    }

    func event(_ id: String?) -> DiscordEvent? {
        let key = id ?? selectedEvent
        return events.first { $0.id == key } ?? events.first
    }
}
