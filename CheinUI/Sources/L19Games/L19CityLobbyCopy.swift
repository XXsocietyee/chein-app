import CheinDesign
import CheinRoute
import SwiftUI

/// Words of City Orienteering on the channel page (channel-lobby/city-lobby.js on design/ui1-1222). Labels are one noun or
/// verb, errors one short line, Chinese and English always together. Never a place, distance or progress.
enum L19CityLobbyCopy {
    /// The `server` value of the page.
    static let guestID = "city-game"
    /// Pictures of the HTML, in CheinAssets.
    static let icon = "gameplay/ch-9914612.jpg"
    static let banner = "gameplay/xm-sh-rockbund.jpg"

    static let gameName = CheinCopy(zh: "城市定向", en: "City Orienteering")
    static func playing(_ n: Int) -> CheinCopy { CheinCopy(zh: "\(n) 在玩", en: "\(n) playing") }
    static let inviteFriends = CheinCopy(zh: "邀请好友", en: "Invite friends")
    static let hide = CheinCopy(zh: "隐身", en: "Hide me")
    static let show = CheinCopy(zh: "公开显示", en: "Show me")

    // Groups
    static let teams = CheinCopy(zh: "组队", en: "Teams")
    static func playingGroup(_ n: Int) -> CheinCopy { CheinCopy(zh: "在玩 · \(n)", en: "Playing · \(n)") }
    static let playingTitle = CheinCopy(zh: "在玩", en: "Playing")
    static let myTeam = CheinCopy(zh: "我的队伍", en: "My team")
    static let createTeam = CheinCopy(zh: "创建队伍", en: "Create team")
    static let enterCode = CheinCopy(zh: "输入队伍码", en: "Enter team code")
    static let createOrJoin = CheinCopy(zh: "创建或加入队伍", en: "Create or join a team")
    static let all = CheinCopy(zh: "全部", en: "All")
    static let nobody = CheinCopy(zh: "暂无其他玩家", en: "No other players")
    static let collapsed = CheinCopy(zh: "已收起", en: "Collapsed")
    static let expanded = CheinCopy(zh: "已展开", en: "Expanded")
    static let me = CheinCopy(zh: "我", en: "Me")

    // Rows
    static let friend = CheinCopy(zh: "好友", en: "Friend")
    static let club = CheinCopy(zh: "同俱乐部", en: "Same club")
    static let mate = CheinCopy(zh: "队友", en: "Teammate")
    static let invite = CheinCopy(zh: "邀请", en: "Invite")
    static let invited = CheinCopy(zh: "已邀请", en: "Invited")
    static let withdraw = CheinCopy(zh: "撤回邀请", en: "Withdraw invite")
    static let accept = CheinCopy(zh: "接受", en: "Accept")
    static let decline = CheinCopy(zh: "拒绝", en: "Decline")
    static let report = CheinCopy(zh: "举报", en: "Report")
    static let block = CheinCopy(zh: "拉黑", en: "Block")
    static func blockTitle(_ name: String) -> CheinCopy { CheinCopy(zh: "拉黑\(name)？", en: "Block \(name)?") }
    static let blockDetail = CheinCopy(zh: "拉黑后双方互相不可见", en: "Neither of you will see the other")
    static let reportTitle = CheinCopy(zh: "举报原因", en: "Reason")
    static let cancel = CheinCopy(zh: "取消", en: "Cancel")

    // Invite pill
    static let invitesYou = CheinCopy(zh: "邀请你加入队伍", en: "invited you to a team")
    static func invitedBy(_ name: String) -> CheinCopy { CheinCopy(zh: "\(name)邀请你加入队伍", en: "\(name) invited you to a team") }
    static func teamOf(_ name: String) -> CheinCopy { CheinCopy(zh: "\(name)的队伍", en: "\(name)’s team") }
    static let leaveForInvite = CheinCopy(zh: "离开当前队伍？", en: "Leave your current team?")
    static let leaveAndJoin = CheinCopy(zh: "离开并加入", en: "Leave and join")

    // Team sheet
    static let teamChannel = CheinCopy(zh: "队伍频道", en: "Team channel")
    static let share = CheinCopy(zh: "分享", en: "Share")
    static let teamCode = CheinCopy(zh: "队伍码", en: "Team code")
    static let copy = CheinCopy(zh: "复制", en: "Copy")
    static let copied = CheinCopy(zh: "已复制", en: "Copied")
    static let leaveTeam = CheinCopy(zh: "离开队伍", en: "Leave team")
    static let leaveTitle = CheinCopy(zh: "离开队伍？", en: "Leave team?")
    static let leave = CheinCopy(zh: "离开", en: "Leave")
    static let teamEnds = CheinCopy(zh: "队伍将解散", en: "The team will end")
    static let openSeat = CheinCopy(zh: "空位", en: "Open seat")
    static let timeLeft = CheinCopy(zh: "剩余时间", en: "Time left")
    static let phrases = CheinCopy(zh: "快捷消息", en: "Quick messages")
    static func shareText(code: String) -> CheinCopy {
        CheinCopy(zh: "城市定向 · 队伍码 \(code)", en: "City Orienteering · Team code \(code)")
    }

    // Code sheet
    static let join = CheinCopy(zh: "加入", en: "Join")
    static let codeWrong = CheinCopy(zh: "队伍码无效", en: "Invalid team code")

    // Game sheet and first visit
    static let askTitle = CheinCopy(zh: "允许其他玩家看到你？", en: "Let other players see you?")
    static let askDetail = CheinCopy(zh: "仅显示头像和昵称", en: "Only your photo and name")
    static let allow = CheinCopy(zh: "允许", en: "Allow")
    static let dontAllow = CheinCopy(zh: "不允许", en: "Don’t allow")

    // States
    static let signIn = CheinCopy(zh: "登录", en: "Sign in")
    static let signedOut = CheinCopy(zh: "未登录", en: "Not signed in")
    static let offline = CheinCopy(zh: "网络未连接", en: "No connection")
    static let failed = CheinCopy(zh: "加载失败", en: "Couldn't load")
    static let loading = CheinCopy(zh: "加载中", en: "Loading")
    static let retry = CheinCopy(zh: "重试", en: "Retry")
    static let close = CheinCopy(zh: "关闭", en: "Close")
    static let done = CheinCopy(zh: "完成", en: "Done")

    // One line after an action
    static let tooFast = CheinCopy(zh: "请稍后再发", en: "Try again shortly")
    static let timedOut = CheinCopy(zh: "网络超时，请重试", en: "Timed out. Try again")
    static let sendFailed = CheinCopy(zh: "发送失败，请重试", en: "Couldn't send. Try again")

    static func notice(_ notice: L19CityPlay.Notice) -> CheinCopy {
        switch notice {
        case .visibilityFailed: return CheinCopy(zh: "设置未更改", en: "Setting not changed")
        case .inviteGone: return CheinCopy(zh: "邀请已过期", en: "Invite expired")
        case .inviteLimit: return CheinCopy(zh: "邀请次数已达上限", en: "Invite limit reached")
        case .personUnavailable: return CheinCopy(zh: "暂时无法邀请", en: "Can't invite right now")
        case .teamFull: return CheinCopy(zh: "队伍已满", en: "Team full")
        case .codeWrong: return codeWrong
        case .teamGone: return CheinCopy(zh: "队伍已解散", en: "Team ended")
        case .tryAgain: return CheinCopy(zh: "操作失败，请重试", en: "Couldn't complete. Try again")
        case .unsure: return timedOut
        case .blocked: return CheinCopy(zh: "已拉黑", en: "Blocked")
        case .reported: return CheinCopy(zh: "已举报", en: "Reported")
        case .safetyFailed: return sendFailed
        case .offline: return offline
        }
    }

    /// The second line of a row; nil for people without a relation.
    static func relation(_ relation: L19CityRelation) -> CheinCopy? {
        switch relation {
        case .friend: return friend
        case .club: return club
        case .team: return mate
        case .unrelated: return nil
        }
    }

    static let reasons: [(CheinReportReason, CheinCopy)] = [
        (.harassment, CheinCopy(zh: "骚扰或辱骂", en: "Harassment")),
        (.spam, CheinCopy(zh: "广告", en: "Spam")),
        (.sexual, CheinCopy(zh: "色情低俗", en: "Sexual content")),
        (.impersonation, CheinCopy(zh: "冒充他人", en: "Impersonation")),
        (.other, CheinCopy(zh: "其他", en: "Other")),
    ]
}
