import CheinDesign

/// Copy for the r2 parity pass (proto ticketing-a/zzz-r2-1219f.js market* / pass-reveal / participation-*).
extension L12Copy {
    // market
    static let pointsStat = CheinCopy(zh: "积分", en: "Points")
    static let ticketPasses = CheinCopy(zh: "通票", en: "Ticket passes")
    static let more = CheinCopy(zh: "更多", en: "More")
    static let notClaimed = CheinCopy(zh: "待领取", en: "Not claimed")
    static func worksCount(_ count: Int) -> CheinCopy {
        CheinCopy(zh: "含 \(count) 个作品", en: count == 1 ? "1 work" : "\(count) works")
    }

    // market-pass
    static let ticketPass = CheinCopy(zh: "通票", en: "Pass")
    static let whoFor = CheinCopy(zh: "给谁用", en: "Who’s it for")
    static let friendPlaysAfterClaim = CheinCopy(zh: "好友领取后才能游玩", en: "Playable once your friend claims it")
    static let signInToBuy = CheinCopy(zh: "登录后购买", en: "Sign in to buy")
    static let otherPasses = CheinCopy(zh: "看看其他通行证", en: "Other passes")
    static func pointsShort(_ points: Int) -> CheinCopy {
        CheinCopy(zh: "\(points) 积分", en: "\(points) pts")
    }

    // market-pass-order
    static let viewPasses = CheinCopy(zh: "查看通行证", en: "View passes")
    static let orderSection = CheinCopy(zh: "订单", en: "Order")
    static let refundSection = CheinCopy(zh: "退款", en: "Refund")
    static let refundMethod = CheinCopy(zh: "退款方式", en: "Method")
    static let wholeOriginal = CheinCopy(zh: "整单原路退回", en: "Whole order, original method")
    static let helper = CheinCopy(zh: "城瘾小助手", en: "Chengyin helper")
    static let closesShort = CheinCopy(zh: "14:32 后自动关闭", en: "Closes in 14:32")
    static let reorderAfter = CheinCopy(zh: "关闭后需重新下单", en: "You’ll need to order again")
    static let refundRuleLine = CheinCopy(zh: "购买后 24 小时内、未开始游玩可申请整单退款。", en: "Within 24 hours of purchase and before you play, you can refund the whole order.")
    static let refundAsked = CheinCopy(zh: "提交退款申请", en: "Refund requested")
    static let platformReview = CheinCopy(zh: "平台审核", en: "Review")
    static let declined = CheinCopy(zh: "未通过", en: "Declined")
    static func refundBack(_ amount: String) -> CheinCopy {
        CheinCopy(zh: "原路退回 \(amount)", en: "\(amount) back to you")
    }

    // market-membership / pass-reveal
    static let includes = CheinCopy(zh: "包含", en: "Includes")
    static let holdPassShort = CheinCopy(zh: "主题库里的城市定向随时开玩", en: "Play any orienteering topic in the library")
    static let aboutMerchants = CheinCopy(zh: "了解商家", en: "About merchants")
    static let notifyOpen = CheinCopy(zh: "开放后会通知你", en: "We’ll let you know")
    static let leftLabel = CheinCopy(zh: "剩余", en: "Left")
    static let dayUnit = CheinCopy(zh: "天", en: "d")
    static let guestLabel = CheinCopy(zh: "可带同行", en: "Guest")
    static let personUnit = CheinCopy(zh: "人", en: "person")

    // market-library
    static let needsPass = CheinCopy(zh: "需通行证", en: "Needs a pass")

    // market-gift
    static let askResend = CheinCopy(zh: "请好友重新发送", en: "Ask your friend to resend it")
    static let passInAccount = CheinCopy(zh: "通行证已放入你的账户", en: "The pass is in your account")
    static let fromAyouShort = CheinCopy(zh: "来自 阿柚", en: "From Ayou")
    static let stillConfirming = CheinCopy(zh: "结果确认中", en: "Still confirming")
    static let tapAgain = CheinCopy(zh: "再点一次看看", en: "Tap again to check")
    static let weekFromPlay = CheinCopy(zh: "首次游玩起 7 天", en: "7 days from first play")
    static let from = CheinCopy(zh: "来自", en: "From")
    static let ayou = CheinCopy(zh: "阿柚", en: "Ayou")

    // participation
    static let fullDetails = CheinCopy(zh: "完整详情", en: "Full details")
    static let openSource = CheinCopy(zh: "查看活动", en: "Open the event")
    static let needsChanges = CheinCopy(zh: "报名信息需修改", en: "Your sign-up needs changes")
    static let hostSentBack = CheinCopy(zh: "主办方退回了报名", en: "The host sent it back")
    static let timeUsed = CheinCopy(zh: "用时", en: "Time")
    static let rank = CheinCopy(zh: "全场名次", en: "Rank")
    static let seals = CheinCopy(zh: "印章", en: "Seals")
    static let nightDetective = CheinCopy(zh: "夜行侦探", en: "Night detective")
    static let yourRole = CheinCopy(zh: "本场角色", en: "Your role")
    static let freeExploreAccess = CheinCopy(zh: "自由探索权益", en: "Free-explore access")
}
