import CheinDesign
import SwiftUI

/// Words of the in-game channel (design/ui1-1222, ui1-citygame C1 to C5). Never 在线 / online: "in this game now" only
/// for people the presence answer returned.
enum L19CityChannelCopy {
    static let channel = CheinCopy(zh: "这局的频道", en: "This game's channel")
    static let close = CheinCopy(zh: "关闭", en: "Close")
    static let more = CheinCopy(zh: "更多", en: "More")
    static let retry = CheinCopy(zh: "重试", en: "Retry")
    static let signIn = CheinCopy(zh: "登录", en: "Sign in")
    static let loading = CheinCopy(zh: "正在看谁也在这局", en: "Looking for who else is in this game")
    static let failed = CheinCopy(zh: "没读出来，稍后再试", en: "Couldn't load this. Try again in a moment")
    static let signedOut = CheinCopy(zh: "登录后才能看谁也在这局、一起组队", en: "Sign in to see who else is in this game and team up")
    static let offline = CheinCopy(zh: "网络未连接。上次看到的人可能已经走了", en: "No connection. The people you saw last may have left")

    // C1
    static let me = CheinCopy(zh: "我", en: "Me")
    static let askTitle = CheinCopy(zh: "让这局里的人\n看到你？", en: "Let people in this game\nsee you?")
    static let askDetail = CheinCopy(zh: "只有头像和昵称，随时能关。", en: "Only your picture and nickname. You can turn it off any time.")
    static let askYes = CheinCopy(zh: "让他们看到我", en: "Let them see me")
    static let askNo = CheinCopy(zh: "先不用", en: "Not now")

    // C2
    static let alsoHere = CheinCopy(zh: "也在这局", en: "Also in this game")
    static func peopleCount(_ n: Int) -> CheinCopy { CheinCopy(zh: "\(n) 人", en: n == 1 ? "1 person" : "\(n) people") }
    static let friend = CheinCopy(zh: "朋友", en: "Friend")
    static let club = CheinCopy(zh: "同一个俱乐部", en: "Same club")
    static let others = CheinCopy(zh: "也在玩这局", en: "Playing this game too")
    static let mate = CheinCopy(zh: "队友", en: "Teammate")
    static let invite = CheinCopy(zh: "邀请一起玩", en: "Invite to play")
    static func invitePerson(_ name: String) -> CheinCopy { CheinCopy(zh: "邀请\(name)一起玩", en: "Invite \(name) to play") }
    static func sent(_ minutes: Int) -> CheinCopy {
        minutes > 0 ? CheinCopy(zh: "已邀请 · \(minutes) 分钟内有效", en: "Invited · valid for \(minutes) min")
            : CheinCopy(zh: "已邀请", en: "Invited")
    }
    static let withdraw = CheinCopy(zh: "撤回", en: "Withdraw")
    static let expired = CheinCopy(zh: "已过期", en: "Expired")
    static let inviteAgain = CheinCopy(zh: "再邀请一次", en: "Invite again")
    static let inTeam = CheinCopy(zh: "已在队里", en: "In your team")
    static let visibleSwitch = CheinCopy(zh: "别人看得到我", en: "Others can see me")
    static let choosePerson = CheinCopy(zh: "点一个人，再邀请", en: "Tap a person, then invite")

    // C3
    static let alone = CheinCopy(zh: "现在只有你", en: "Only you right now")
    static let aloneDetail = CheinCopy(zh: "叫上最多 3 个朋友", en: "Bring up to 3 friends")
    static let createTeam = CheinCopy(zh: "创建队伍", en: "Start a team")
    static let code = CheinCopy(zh: "邀请码", en: "Invite code")
    static let sendToFriend = CheinCopy(zh: "发给朋友", en: "Send to a friend")
    static let haveCode = CheinCopy(zh: "我有邀请码", en: "I have a code")
    static let codeField = CheinCopy(zh: "10 位邀请码", en: "10-character code")
    static let join = CheinCopy(zh: "加入", en: "Join")
    static let cancel = CheinCopy(zh: "取消", en: "Cancel")
    static let openSeat = CheinCopy(zh: "空位", en: "Open seat")
    static let takenSeat = CheinCopy(zh: "队友", en: "Teammate")
    static func shareText(code: String, game: String) -> CheinCopy {
        CheinCopy(zh: "来城瘾和我一起玩「\(game)」，邀请码 \(code)", en: "Play \(game) with me on Chein. Invite code \(code)")
    }
    static let gameName = CheinCopy(zh: "城市定向", en: "City Orienteering")

    // C4
    static func invitedBy(_ name: String) -> CheinCopy { CheinCopy(zh: "\(name)邀请你一起玩", en: "\(name) invites you to play") }
    static func validFor(_ minutes: Int) -> CheinCopy { CheinCopy(zh: "\(minutes) 分钟内有效", en: "Valid for \(minutes) min") }
    static let accept = CheinCopy(zh: "接受", en: "Accept")
    static let decline = CheinCopy(zh: "不了", en: "Decline")
    static func inTeamOf(_ name: String) -> CheinCopy { CheinCopy(zh: "你在\(name)的队里了", en: "You're in \(name)'s team") }
    static let storyKept = CheinCopy(zh: "故事停在刚才的地方", en: "Your story waits where you left it")
    static let leaveForInvite = CheinCopy(zh: "先离开现在的队伍？", en: "Leave your current team first?")
    static let leaveForInviteDetail = CheinCopy(zh: "接受这个邀请要先离开现在的队伍。你是队长的话，队伍会结束。",
                                                en: "To accept, you leave your current team. If you lead it, the team ends.")
    static let leaveAndJoin = CheinCopy(zh: "离开并加入", en: "Leave and join")
    static let invites = CheinCopy(zh: "邀请你的人", en: "Invites for you")

    // C5
    static let ourTeam = CheinCopy(zh: "我们队", en: "Our team")
    static func teamLine(count: Int, minutes: Int) -> CheinCopy {
        let h = minutes / 60, m = minutes % 60
        let zh = h > 0 ? "还剩 \(h) 小时 \(m) 分" : "还剩 \(m) 分钟"
        let en = h > 0 ? "\(h) h \(m) min left" : "\(m) min left"
        return CheinCopy(zh: "\(count) / 4 · \(zh)", en: "\(count) / 4 · \(en)")
    }
    static let toChat = CheinCopy(zh: "去聊天", en: "Go to chat")
    static let leaveTeam = CheinCopy(zh: "离开队伍", en: "Leave team")
    static let leaveTitle = CheinCopy(zh: "离开队伍？", en: "Leave the team?")
    static let leaveLeader = CheinCopy(zh: "你是队长，你离开后队伍就结束了，大家都会离开。", en: "You lead this team. When you leave, the team ends for everyone.")
    static let leaveMember = CheinCopy(zh: "离开后不能再用原来的邀请码回来。队长离开时队伍也会结束。",
                                       en: "You can't come back with the old code. The team also ends when its leader leaves.")
    static let leave = CheinCopy(zh: "离开", en: "Leave")
    static func invitePlus(_ name: String) -> CheinCopy { CheinCopy(zh: "邀请\(name)", en: "Invite \(name)") }

    // Long press
    static let block = CheinCopy(zh: "拉黑", en: "Block")
    static let report = CheinCopy(zh: "举报", en: "Report")
    static func blockTitle(_ name: String) -> CheinCopy { CheinCopy(zh: "拉黑\(name)？", en: "Block \(name)?") }
    static let blockDetail = CheinCopy(zh: "拉黑后，你们两边都看不到对方。", en: "After blocking, neither of you sees the other.")
    static let reportTitle = CheinCopy(zh: "举报原因", en: "Reason for the report")
    static let reasons: [(CheinReportReason, CheinCopy)] = [
        (.harassment, CheinCopy(zh: "骚扰或辱骂", en: "Harassment")),
        (.spam, CheinCopy(zh: "广告或引流", en: "Spam")),
        (.sexual, CheinCopy(zh: "色情低俗", en: "Sexual content")),
        (.impersonation, CheinCopy(zh: "冒充他人", en: "Impersonation")),
        (.other, CheinCopy(zh: "其他", en: "Something else"))
    ]

    // Notices (one line after an action)
    static func notice(_ notice: L19CityPlay.Notice) -> CheinCopy {
        switch notice {
        case .visibilityFailed: return CheinCopy(zh: "没改成，开关已经回到原来的样子", en: "That didn't change. The switch went back")
        case .inviteGone: return CheinCopy(zh: "邀请已过期", en: "The invite has expired")
        case .inviteLimit: return CheinCopy(zh: "邀请太多了，过一会儿再试", en: "Too many invites. Try again later")
        case .personUnavailable: return CheinCopy(zh: "现在邀请不了这个人", en: "This person can't be invited right now")
        case .teamFull: return CheinCopy(zh: "队伍已经满了", en: "The team is full")
        case .codeWrong: return CheinCopy(zh: "这个邀请码用不了", en: "This code doesn't work")
        case .teamGone: return CheinCopy(zh: "队伍已经结束", en: "The team has ended")
        case .tryAgain: return CheinCopy(zh: "没成功，再试一次", en: "That didn't work. Try again")
        case .unsure: return CheinCopy(zh: "还不确定成没成功，点重试会再发同一个请求", en: "Not sure it went through. Retry sends the same request")
        case .blocked: return CheinCopy(zh: "已拉黑", en: "Blocked")
        case .reported: return CheinCopy(zh: "已收到举报，我们会处理", en: "Report received. We'll look into it")
        case .safetyFailed: return CheinCopy(zh: "没发出去，再试一次", en: "That didn't send. Try again")
        case .offline: return CheinCopy(zh: "网络未连接，这是断网前看到的", en: "No connection. This is what you saw before it dropped")
        }
    }

    static func relation(_ relation: L19CityRelation) -> CheinCopy {
        switch relation {
        case .friend: return friend
        case .club: return club
        case .team: return mate
        case .unrelated: return others
        }
    }
}

/// The neutral greys of the approved channel phones (ui1-citygame C1 to C5): iOS system greys, while the player palette in
/// CheinDesign is warm-tinted. Private to the channel until U10 decides (listed under "For U10" in the PR).
enum L19CityChannelPalette {
    private static func grey(_ hex: Int) -> Color {
        // native-ok: the approved phones' neutral greys, private to this lane until U10 decides (PR "For U10")
        Color(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }

    /// `.scr.dk` ground.
    static let ground = Color.black
    /// `.x`, `.sel`, `.cod`, `.mdl` #1C1C1E.
    static let control = grey(0x1C1C1E)
    /// `.inv` pill, `.mdl .gbtn`, sent button #2C2C2E.
    static let raised = grey(0x2C2C2E)
    /// `.inv .bt span` decline #48484A.
    static let decline = grey(0x48484A)
    /// The switch off, the code bar #39393D / #3A3A3C.
    static let track = grey(0x3A3A3C)
    /// Secondary text #98989D.
    static let secondary = grey(0x98989D)
    /// Names under faces #D1D1D6.
    static let name = grey(0xD1D1D6)
    /// Dashed open seat #636366.
    static let dashed = grey(0x636366)
    /// The glow behind the character, `.orb:before` #2E2E31 → #141416.
    static let glowInner = grey(0x2E2E31)
    static let glowOuter = grey(0x141416)
    /// Avatar fills without a picture (`.av`, `.av.b`, `.av.c`, `.av.d`).
    static let faces: [(Color, Color)] = [
        (grey(0x6B6B70), grey(0x3A3A3C)), (grey(0x8E8E93), grey(0x545458)),
        (grey(0x55555A), grey(0x2A2A2D)), (grey(0xA5A5AA), grey(0x6A6A70))
    ]
}
