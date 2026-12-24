import CheinDesign

enum L13Copy {
    static let orders = CheinCopy(zh: "我的订单", en: "My orders")
    static let orderDetail = CheinCopy(zh: "订单详情", en: "Order details")
    static let refundTitle = CheinCopy(zh: "取消并退款", en: "Cancel and refund")
    static let tickets = CheinCopy(zh: "票夹", en: "Ticket wallet")
    static let entryCode = CheinCopy(zh: "入场码", en: "Entry code")
    static let coupons = CheinCopy(zh: "优惠券", en: "Coupon")
    static let showCoupon = CheinCopy(zh: "出示核销码", en: "Show redemption code")
    static let more = CheinCopy(zh: "更多", en: "More")
    static let adjustHeight = CheinCopy(zh: "调整高度", en: "Adjust height")
    static let instructions = CheinCopy(zh: "使用说明", en: "Instructions")
    static let back = CheinCopy(zh: "返回", en: "Back")
    static let cancel = CheinCopy(zh: "取消", en: "Cancel")
    static let notNow = CheinCopy(zh: "再想想", en: "Not now")
    static let gotIt = CheinCopy(zh: "知道了", en: "Got it")
    static let retry = CheinCopy(zh: "重试", en: "Retry")
    static let logIn = CheinCopy(zh: "登录", en: "Sign in")
    static let all = CheinCopy(zh: "全部", en: "All")
    static let delete = CheinCopy(zh: "删除", en: "Delete")
    static let deleted = CheinCopy(zh: "已删除", en: "Deleted")
    static let undo = CheinCopy(zh: "撤销", en: "Undo")
    static let markRead = CheinCopy(zh: "已读", en: "Read")
    static let markedRead = CheinCopy(zh: "已标为已读", en: "Marked as read")
    static let pin = CheinCopy(zh: "置顶", en: "Pin")
    static let pinned = CheinCopy(zh: "已置顶", en: "Pinned")
    static let mute = CheinCopy(zh: "静音", en: "Mute")
    static let muted = CheinCopy(zh: "已静音，@提及仍会提醒", en: "Muted. @mentions still notify you.")
    static let share = CheinCopy(zh: "分享", en: "Share")
    static let close = CheinCopy(zh: "关闭", en: "Close")
    static let cheinSupport = CheinCopy(zh: "城瘾客服", en: "Chein Support")

    static let awaitingPayment = CheinCopy(zh: "待支付", en: "Awaiting payment")
    static let notStarted = CheinCopy(zh: "未开始", en: "Not started")
    static let inProgress = CheinCopy(zh: "进行中", en: "In progress")
    static let completed = CheinCopy(zh: "已完成", en: "Completed")
    static let refunding = CheinCopy(zh: "退款中", en: "Refunding")
    static let refunded = CheinCopy(zh: "退款成功", en: "Refund successful")
    static let nonRefundable = CheinCopy(zh: "不可退款", en: "Non-refundable")
    static let manual = CheinCopy(zh: "人工售后", en: "Human after-sales support")
    static let cancelled = CheinCopy(zh: "已取消", en: "Canceled")

    static let invoices = CheinCopy(zh: "我的发票", en: "My invoices")
    static let contact = CheinCopy(zh: "联系客服", en: "Contact support")
    static let filterAfterLoad = CheinCopy(zh: "加载完成后可筛选", en: "Filter after loading")
    static let filterAfterLogin = CheinCopy(zh: "登录后可筛选订单", en: "Sign in to filter orders")
    static let refreshFailed = CheinCopy(zh: "订单刷新失败", en: "Couldn't refresh order")
    /// The app's one line for a failed refresh (pull or re-read on coming back); a refresh that works says nothing.
    static let refreshFailedRetry = CheinCopy(zh: "刷新失败，请重试", en: "Couldn't refresh. Try again")
    static let noMoreOrders = CheinCopy(zh: "没有更多订单了", en: "No more orders")
    static let filterEmptyTitle = CheinCopy(zh: "当前筛选暂无订单", en: "No orders match the current filter")
    static let viewAllOrders = CheinCopy(zh: "查看全部订单", en: "View all orders")
    static let signedOutTitle = CheinCopy(zh: "登录后查看订单", en: "Sign in to view orders")
    static let signedOutDetail = CheinCopy(zh: "登录后查看报名与购票记录", en: "Sign in to view your sign-ups and tickets")
    static let noPermTitle = CheinCopy(zh: "当前身份不能查看订单", en: "Your current role can't view orders")
    static let noPermDetail = CheinCopy(zh: "切换到玩家身份后查看", en: "Switch to a player identity to view orders")
    static let myProjects = CheinCopy(zh: "去我的项目", en: "Go to my projects")
    static let loadFailed = CheinCopy(zh: "订单加载失败", en: "Couldn't load order")
    static let loadFailedDetail = CheinCopy(zh: "网络异常，请稍后重试", en: "Network error. Please try again later.")
    static let emptyTitle = CheinCopy(zh: "还没有城市路线订单", en: "No city route orders yet")
    static let emptyDetail = CheinCopy(zh: "报名活动或购买主题后，订单会出现在这里", en: "Orders appear here after you sign up for an event or buy a theme")
    static let discover = CheinCopy(zh: "去发现城市路线", en: "Discover city routes")
    static let pay = CheinCopy(zh: "去支付", en: "Pay")
    static let paying = CheinCopy(zh: "支付中...", en: "Paying...")
    static let details = CheinCopy(zh: "详情", en: "Details")
    static let progress = CheinCopy(zh: "进度", en: "Progress")
    static let viewProgress = CheinCopy(zh: "查看处理进度", en: "View progress")
    static let refundDetails = CheinCopy(zh: "退款详情", en: "Refund details")
    static let viewRefundDetails = CheinCopy(zh: "查看退款详情", en: "View refund details")
    static let refund = CheinCopy(zh: "退款", en: "Refund")
    static let due = CheinCopy(zh: "待付款", en: "Awaiting payment")
    static let paidLabel = CheinCopy(zh: "实付款", en: "Paid")
    static let cancelOrderTitle = CheinCopy(zh: "取消这个待支付订单？", en: "Cancel this unpaid order?")
    static let cancelOrderMessage = CheinCopy(zh: "订单关闭，不再保留名额。此操作不可撤销，需要时请重新下单。", en: "Order closed and the spot is no longer held. This can't be undone; place a new order if needed.")
    static let cancelOrder = CheinCopy(zh: "取消订单", en: "Cancel order")
    static let cancelledToast = CheinCopy(zh: "已取消", en: "Canceled")
    static let cancelSignupTitle = CheinCopy(zh: "取消报名？", en: "Cancel sign-up?")
    static let cancelSignupMessage = CheinCopy(zh: "本单未收取费用，取消后报名资格失效。名额释放，需要时请重新报名；此操作不可撤销，取消后这张票作废。", en: "No fee was charged for this order. Canceling voids your sign-up eligibility and releases your spot; sign up again if needed. This can't be undone, and the ticket becomes void once canceled.")
    static let cancelSignup = CheinCopy(zh: "取消报名", en: "Cancel sign-up")
    static let signupCancelled = CheinCopy(zh: "已取消报名", en: "Sign-up canceled")
    static let paySuccess = CheinCopy(zh: "支付成功", en: "Payment successful")
    static let paySuccessDetail = CheinCopy(zh: "票已放入票夹，可随时出示入场码", en: "Added to your ticket wallet. Show the entry code anytime")
    static let goTickets = CheinCopy(zh: "去票夹", en: "Go to ticket wallet")
    static let stay = CheinCopy(zh: "留在本页", en: "Stay on this page")

    static let appleMaps = CheinCopy(zh: "在苹果地图中打开", en: "Open in Apple Maps")
    static let amap = CheinCopy(zh: "在高德地图中打开", en: "Open in Amap")
    static let amapMissing = CheinCopy(zh: "未安装高德地图", en: "Amap is not installed")
    static let copyAddress = CheinCopy(zh: "复制地址", en: "Copy address")
    static let addressCopied = CheinCopy(zh: "地址已复制", en: "Address copied")
    static let liveSupport = CheinCopy(zh: "在线客服", en: "Live support")
    static let liveSupportHours = CheinCopy(zh: "在消息里联系城瘾客服", en: "Message Chein support")
    static let phoneSupport = CheinCopy(zh: "电话客服", en: "Phone support")
    static let phoneNumber = CheinCopy(zh: CheinSupportLine.display, en: CheinSupportLine.display)
    static let emailSupport = CheinCopy(zh: "邮箱支持", en: "Email support")
    static let callUnavailable = CheinCopy(zh: "这台设备无法拨号，号码已复制", en: "This device can’t place calls. Number copied")
    static let complaint = CheinCopy(zh: "投诉建议", en: "Feedback")
    static let complaintDetail = CheinCopy(zh: "提交后可在「我的投诉」查看进度", en: "Track progress in \"My complaints\" after submitting")

    static let copyOrder = CheinCopy(zh: "复制订单号", en: "Copy order number")
    static let orderCopied = CheinCopy(zh: "订单号已复制", en: "Order number copied")
    static let viewTickets = CheinCopy(zh: "查看票夹", en: "View ticket wallet")
    static let unavailableTitle = CheinCopy(zh: "订单暂不可查看", en: "Order unavailable right now")
    static let unavailableDetail = CheinCopy(zh: "网络异常，请稍后重试", en: "Network error. Please try again later")
    static let signInOrder = CheinCopy(zh: "登录后查看这笔订单", en: "Sign in to view this order")
    static let breakdown = CheinCopy(zh: "订单明细", en: "Order breakdown")
    static let orderNumber = CheinCopy(zh: "订单号", en: "Order number")
    static let ticketType = CheinCopy(zh: "票种", en: "Ticket type")
    static let when = CheinCopy(zh: "日期与时间", en: "Date and time")
    static let meeting = CheinCopy(zh: "集合点", en: "Meeting point")
    static let view = CheinCopy(zh: "查看", en: "View")
    static let priceDetails = CheinCopy(zh: "费用明细", en: "Price details")
    static let paymentDetails = CheinCopy(zh: "支付明细", en: "Payment details")
    static let ticketPrice = CheinCopy(zh: "票价", en: "Ticket price")
    static let wechatPaid = CheinCopy(zh: "微信实付", en: "Paid with WeChat")
    static let wechatDue = CheinCopy(zh: "微信待付", en: "WeChat due")
    static let cashPaid = CheinCopy(zh: "实付", en: "Paid")
    static let cashDue = CheinCopy(zh: "待付", en: "Due")
    static let total = CheinCopy(zh: "合计", en: "Total")
    static let refundWord = CheinCopy(zh: "退款", en: "Refund")
    static let refundProgress = CheinCopy(zh: "退款进度", en: "Refund progress")
    static let afterSales = CheinCopy(zh: "售后进度", en: "After-sales progress")
    static let received = CheinCopy(zh: "已到账", en: "Received")
    static let supportChecking = CheinCopy(zh: "客服核对中", en: "Support is checking")
    static let platformReview = CheinCopy(zh: "平台审核中", en: "Platform review in progress")
    static let appliedAt = CheinCopy(zh: "申请时间", en: "Application time")
    static let reason = CheinCopy(zh: "退款原因", en: "Refund reason")
    static let amount = CheinCopy(zh: "退款金额", en: "Refund amount")
    static let returnMethod = CheinCopy(zh: "退回方式", en: "Return method")
    static let backToWeChat = CheinCopy(zh: "原路退回微信零钱", en: "Refund to WeChat balance")
    static let withTeam = CheinCopy(zh: "和队友一起出发", en: "Set out with your teammates")
    static let teamNote = CheinCopy(zh: "组队与否不影响活动举行，也不改变订单与退款规则。", en: "Teaming up or not doesn’t affect whether the event goes ahead, or order and refund rules.")
    static let teamStarted = CheinCopy(zh: "场次已开始，只能建仅邀请队伍。", en: "The session has started, so you can only create invite-only teams.")
    static let inviteOnly = CheinCopy(zh: "仅邀请可加入", en: "Join by invite only")
    static let inviteTeammates = CheinCopy(zh: "叫上队友", en: "Invite teammates")
    static let teamSize = CheinCopy(zh: "队伍人数", en: "Team size")
    static let teamInviteNote = CheinCopy(zh: "选好人数后会立即建队，仅邀请的人可加入", en: "The team is created as soon as you pick a size. Only invited people can join.")
    static let teamOpenNote = CheinCopy(zh: "选好人数后会立即建队，同场次玩家都能申请加入", en: "The team is created as soon as you pick a size. Players in the same session can request to join.")
    static let duoFit = CheinCopy(zh: "适合约会、双人搭档", en: "Great for dates and duo partners")
    static let sixFit = CheinCopy(zh: "最多 6 人，适合团建", en: "Up to 6 people, great for team building")
    static let recommended = CheinCopy(zh: "推荐人数", en: "Recommended size")
    static let inviteNext = CheinCopy(zh: "接下来建的队伍仅邀请可加入", en: "Teams you create next are invite-only")
    static let openNext = CheinCopy(zh: "接下来建的队伍公开可申请", en: "Teams you create next are open to requests")
    static let orderProgress = CheinCopy(zh: "订单进度", en: "Order progress")
    static let created = CheinCopy(zh: "订单已创建", en: "Order created")
    static let waitingPay = CheinCopy(zh: "等待支付", en: "Awaiting payment")
    static let timeLeft = CheinCopy(zh: "剩余 14:32", en: "14:32 left")
    static let orderCancelled = CheinCopy(zh: "订单已取消", en: "Order canceled")
    static let freeJoined = CheinCopy(zh: "免费报名成功", en: "Free sign-up successful")
    static let paidOk = CheinCopy(zh: "付款成功", en: "Payment successful")
    static let firstScan = CheinCopy(zh: "首次扫码成功", en: "First scan succeeded")
    static let submitRefund = CheinCopy(zh: "提交退款申请", en: "Submit refund request")
    static let refundingNow = CheinCopy(zh: "正在退款", en: "Refunding")
    static let etaDays = CheinCopy(zh: "预计 1–3 个工作日", en: "Expected 1–3 business days")
    static let requestManual = CheinCopy(zh: "申请人工售后", en: "Request manual after-sales support")
    static let finishRoute = CheinCopy(zh: "完成路线", en: "Completed routes")
    static let showAtStart = CheinCopy(zh: "开场 · 出示入场码", en: "Start · Show entry code")
    static let merchantMessages = CheinCopy(zh: "商家消息", en: "Merchant messages")
    static let saving = CheinCopy(zh: "正在保存…", en: "Saving…")
    static let consentSaved = CheinCopy(zh: "已同意，可在设置里随时退订", en: "Agreed; you can unsubscribe anytime in Settings")
    static let settings = CheinCopy(zh: "去设置", en: "Go to settings")
    static let unsubscribed = CheinCopy(zh: "已退订商家消息", en: "Unsubscribed from merchant messages")
    static let signupInfo = CheinCopy(zh: "报名信息", en: "Sign-up info")
    static let paymentInfo = CheinCopy(zh: "支付信息", en: "Payment info")
    static let signupTime = CheinCopy(zh: "报名时间", en: "Sign-up time")
    static let payTime = CheinCopy(zh: "支付时间", en: "Payment time")
    static let payMethod = CheinCopy(zh: "支付方式", en: "Payment method")
    static let wechatPoints = CheinCopy(zh: "微信支付 + 积分", en: "WeChat Pay + points")
    static let wechat = CheinCopy(zh: "微信支付", en: "WeChat Pay")
    static let txn = CheinCopy(zh: "微信交易单号", en: "WeChat transaction ID")
    static let txnNeutral = CheinCopy(zh: "交易单号", en: "Transaction ID")
    static let txnCopied = CheinCopy(zh: "交易单号已复制", en: "Transaction number copied")
    static let payStamp = CheinCopy(zh: "2026-12-10 19:01:22", en: "2026-12-10 19:01:22")
    static let seats = CheinCopy(zh: "同行席位", en: "Companion seat")
    static let manageSeats = CheinCopy(zh: "管理席位", en: "Manage seats")
    static let mySeat = CheinCopy(zh: "本人席位", en: "Your seat")
    static let meExplorer = CheinCopy(zh: "我（探索者）", en: "Me (Explorer)")
    static let claimedSelf = CheinCopy(zh: "已领取 · 本人", en: "Claimed · By you")
    static let seatTwo = CheinCopy(zh: "席位 2", en: "Seat 2")
    static let seatTwoDetail = CheinCopy(zh: "待领取 · 发给同伴后对方即可入场", en: "Awaiting claim · Once sent to your companion, they can enter")
    static let sendSeat = CheinCopy(zh: "把席位发给同伴", en: "Send the seat to your companion")
    static let invoice = CheinCopy(zh: "发票", en: "Invoice")
    static let invoiceStatus = CheinCopy(zh: "开票状态", en: "Invoice status")
    static let notRequested = CheinCopy(zh: "未申请", en: "Not requested")
    static let verifying = CheinCopy(zh: "退款核对中", en: "Refund being verified")
    static let issued = CheinCopy(zh: "已开具", en: "Issued")
    static let invoiceNo = CheinCopy(zh: "发票号", en: "Invoice number")
    static let invoiceCopied = CheinCopy(zh: "发票号已复制", en: "Invoice number copied")
    static let invoiceSample = CheinCopy(zh: "26312000000041183572", en: "26312000000041183572")
    static let requestInvoice = CheinCopy(zh: "申请开票", en: "Request invoice")
    static let goApply = CheinCopy(zh: "去申请", en: "Apply")
    static let invoiceRequest = CheinCopy(zh: "发票申请", en: "Invoice request")
    static let viewRequest = CheinCopy(zh: "查看申请", en: "View request")
    static let registrant = CheinCopy(zh: "报名人信息", en: "Registrant info")
    static let name = CheinCopy(zh: "姓名", en: "Name")
    static let explorer = CheinCopy(zh: "探索者", en: "Explorer")
    static let phone = CheinCopy(zh: "手机", en: "Phone")
    static let signupDate = CheinCopy(zh: "报名日期", en: "Sign-up date")
    static let dec10 = CheinCopy(zh: "12月10日", en: "Dec 10")
    static let voucher = CheinCopy(zh: "凭证与有效期", en: "Voucher and validity")
    static let family = CheinCopy(zh: "亲子票", en: "Family ticket")
    static let familyShare = CheinCopy(zh: "1 大 1 小同享", en: "1 adult and 1 child share it")
    static let redeemedAt = CheinCopy(zh: "核销时间", en: "Redemption time")
    static let dec12Evening = CheinCopy(zh: "12月12日 19:31", en: "Dec 12, 19:31")
    static let playUntil = CheinCopy(zh: "可玩至", en: "Playable until ")
    static let benefitUntil = CheinCopy(zh: "权益到期", en: "Benefit expired")
    static let untilDec26 = CheinCopy(zh: "12月26日 23:59", en: "Dec 26, 23:59")
    static let untilDec12 = CheinCopy(zh: "12月12日 23:59", en: "Dec 12, 23:59")
    static let walletRecord = CheinCopy(zh: "已通关，仍可查看记录", en: "Cleared; you can still view the record")
    static let expiredWallet = CheinCopy(zh: "已过期，票夹不再显示", en: "Expired. It no longer appears in the ticket wallet")
    static let benefits = CheinCopy(zh: "权益明细", en: "Benefit details")
    static let redeemed = CheinCopy(zh: "已核销", en: "Redeemed")
    static let notStartedYet = CheinCopy(zh: "未开始", en: "Not started")
    static let stamps = CheinCopy(zh: "探店图鉴", en: "Shop explorer collection")
    static let collected = CheinCopy(zh: "已收集", en: "Collected")
    static let notCollected = CheinCopy(zh: "未收集", en: "Not collected")
    static let stampGoal = CheinCopy(zh: "集齐 5 枚印章，解锁「外滩夜行」限定徽章", en: "Collect 5 stamps to unlock the limited \"Bund Night Walk\" badge")
    static let badgeWall = CheinCopy(zh: "查看徽章墙", en: "View badge wall")
    static let rewards = CheinCopy(zh: "通关奖励", en: "Clear reward")
    static let pointsReward = CheinCopy(zh: "城瘾积分", en: "Chein points")
    static let pointsPlus = CheinCopy(zh: "+120", en: "+120")
    static let nightBadge = CheinCopy(zh: "「夜行者」徽章", en: "\"Night Walker\" badge")
    static let issuedWord = CheinCopy(zh: "已发放", en: "Issued")
    static let coffeeReward = CheinCopy(zh: "老码头咖啡 · 到店立减10元", en: "Old Dock Coffee · ¥10 off in store")
    static let inCoupons = CheinCopy(zh: "已放入优惠券", en: "Added to coupons")
    static let nextTime = CheinCopy(zh: "下次再来", en: "See you next time")
    static let following = CheinCopy(zh: "已关注", en: "Following")
    static let follow = CheinCopy(zh: "关注主办俱乐部", en: "Follow the host club")
    static let joinClub = CheinCopy(zh: "加入俱乐部", en: "Join club")
    static let followed = CheinCopy(zh: "已关注主办俱乐部", en: "Following the host club")
    static let unfollowed = CheinCopy(zh: "已取消关注", en: "Unfollowed")
    static let takeALook = CheinCopy(zh: "去看看", en: "Take a look")
    static let nextSession = CheinCopy(zh: "下一期 · 12月26日 外滩夜行（跨年场）", en: "Next session · Dec 26 Bund Night Walk (New Year's Eve edition)")
    static let signupSupport = CheinCopy(zh: "报名与客服", en: "Sign-ups & support")
    static let refundSupport = CheinCopy(zh: "退款与客服", en: "Refunds and support")
    static let pastDeadline = CheinCopy(zh: "已过退款截止时间（开场前 24 小时），不可自助退款。", en: "Past the refund deadline (24 hours before start); self-service refunds aren't available.")
    static let freeSupport = CheinCopy(zh: "本单未收取费用。如需咨询报名安排，请联系客服。", en: "No fee was charged for this order. For sign-up arrangements, contact support.")
    static let refundPolicyLive = CheinCopy(zh: "退款以活动的退改规则为准，提交后由平台审核，现金原路退回、积分返还账户。", en: "Refunds follow the event's refund rules. The platform reviews each request; cash goes back the way you paid and points return to your account.")
    static let refundPolicy = CheinCopy(zh: "开场前 24 小时（12月11日 19:30）前可申请全额退款，现金原路退回、积分返还账户。", en: "Request a full refund until 24 hours before start (Dec 11, 19:30). Cash goes back to the original payment method and points return to your account.")
    static let viewRecord = CheinCopy(zh: "查看记录", en: "View record")
    static let signUpAgain = CheinCopy(zh: "再次报名", en: "Sign up again")
    static let chapter1 = CheinCopy(zh: "第一章 · 老码头", en: "Chapter 1 · Old Dock")
    static let chapter2 = CheinCopy(zh: "第二章 · 外白渡桥", en: "Chapter 2 · Waibaidu Bridge")
    static let chapter3 = CheinCopy(zh: "第三章 · 和平饭店", en: "Chapter 3 · Peace Hotel")

    static let refundRules = CheinCopy(zh: "退款规则", en: "Refund rules")
    static let ruleEarly = CheinCopy(zh: "开场前 24 小时前申请：全额退款，无手续费。", en: "Request more than 24 hours before start: full refund, no fee.")
    static let ruleLate = CheinCopy(zh: "开场前 24 小时内申请：退 50%。", en: "Request within 24 hours before start: 50% refund.")
    static let ruleAfter = CheinCopy(zh: "开场后：不可退款，可申请人工售后。", en: "After start: no refund; you can request manual after-sales support.")
    static let rulePoints = CheinCopy(zh: "积分抵扣部分按比例返还积分账户；现金原路退回，1–3 个工作日到账。", en: "The points-discounted portion is returned proportionally to your points account; cash is refunded to the original payment method within 1–3 business days.")
    static let ruleSeats = CheinCopy(zh: "已领取同行席位的同伴会同时失去游玩资格。", en: "A companion who claimed a seat will also lose play eligibility.")
    static let howMany = CheinCopy(zh: "退几张", en: "How many to refund")
    static let fewer = CheinCopy(zh: "少退一张", en: "One fewer ticket")
    static let moreTickets = CheinCopy(zh: "多退一张", en: "One extra refunded")
    static let partialNote = CheinCopy(zh: "部分退款后，剩余的票仍可在票夹使用", en: "After a partial refund, your remaining tickets can still be used in the ticket wallet")
    static let atLeastOne = CheinCopy(zh: "至少退 1 张", en: "Refund at least 1")
    static let reasonHeading = CheinCopy(zh: "退款原因", en: "Refund reason")
    static let notePlaceholder = CheinCopy(zh: "说说遇到了什么问题（选填）", en: "What went wrong? (optional)")
    static let noteLabel = CheinCopy(zh: "补充说明", en: "Additional notes")
    static let refundAmount = CheinCopy(zh: "退款金额", en: "Refund amount")
    static let ticketRefund = CheinCopy(zh: "退票金额", en: "Ticket refund amount")
    static let fee = CheinCopy(zh: "退款手续费", en: "Refund fee")
    static let noFee = CheinCopy(zh: "¥0.00 · 开场前 24 小时外免手续费", en: "¥0.00 · no fee when canceled more than 24 h before start")
    static let pointsBack = CheinCopy(zh: "积分返还", en: "Points refunded")
    static let pointsUnit = CheinCopy(zh: "积分", en: "pts")
    static let cashBack = CheinCopy(zh: "预计退回微信", en: "Estimated refund to WeChat")
    static let cashNote = CheinCopy(zh: "现金原路退回，审核通过后 1–3 个工作日到账。", en: "Cash is refunded to the original payment method within 1–3 business days after approval.")
    static let afterCancel = CheinCopy(zh: "取消后", en: "After canceling,")
    static let spotReleased = CheinCopy(zh: "名额释放，错过后需要重新报名", en: "Spot released. If you miss it, you'll need to sign up again")
    static let companionLoses = CheinCopy(zh: "已领取同行席位的同伴会同时失去游玩资格", en: "A companion who claimed a seat will also lose play eligibility")
    static let cannotUndo = CheinCopy(zh: "此操作不可撤销", en: "This can't be undone")
    static let chooseReason = CheinCopy(zh: "请选择退款原因", en: "Choose a refund reason")
    static let confirmRefund = CheinCopy(zh: "确认退款", en: "Confirm refund")
    static let submitted = CheinCopy(zh: "退款申请已提交", en: "Refund request submitted")
    static let reviewStep = CheinCopy(zh: "平台审核", en: "Platform review")
    static let withinTwoHours = CheinCopy(zh: "通常 2 小时内", en: "Usually within 2 hours")
    static let backWeChat = CheinCopy(zh: "原路退回微信", en: "Refund to WeChat")
    static let justNow = CheinCopy(zh: "刚刚", en: "Just now")
    static let viewRefund = CheinCopy(zh: "查看退款进度", en: "View refund progress")
    static let backTickets = CheinCopy(zh: "返回票夹", en: "Back to ticket wallet")
    static let notSubmitted = CheinCopy(zh: "退款申请未提交", en: "Refund request not submitted")
    static let notSubmittedDetail = CheinCopy(zh: "订单状态已变化，请刷新后重试。钱没有被扣，也没有重复提交。", en: "The order status changed. Refresh and try again. You weren't charged and nothing was submitted twice.")
    static let refreshRetry = CheinCopy(zh: "刷新后重试", en: "Refresh and try again")
    static let deadlineBanner = CheinCopy(zh: "已过退款截止时间（开场前 24 小时）", en: "Past the refund deadline (24 hours before start)")
    static let cannotSelf = CheinCopy(zh: "这单不能自助退款", en: "This order can't be refunded by yourself")
    static let cannotSelfDetail = CheinCopy(zh: "如遇特殊情况（场次取消、身体不适等），可申请人工售后，客服会在 24 小时内联系你", en: "In special cases (event canceled, feeling unwell, etc.), you can request manual after-sales support; Support will contact you within 24 hours")
    static let manualTitle = CheinCopy(zh: "申请人工售后？", en: "Request manual after-sales support?")
    static let manualDetail = CheinCopy(zh: "客服会核对订单情况，处理结果通过站内消息通知你。", en: "Support will check your order and notify you of the outcome via in-app message.")
    static let submitRequest = CheinCopy(zh: "提交申请", en: "Submit request")
    static let manualSent = CheinCopy(zh: "已提交人工售后，客服会在 24 小时内联系你", en: "Manual after-sales request submitted; Support will contact you within 24 hours")
    static let paidShort = CheinCopy(zh: "实付", en: "Paid")
    static let halfRule = CheinCopy(zh: "开场前 24 小时内取消 · 退 50%", en: "Cancel within 24 hours of start · 50% refund")
    static let feeWord = CheinCopy(zh: "手续费", en: "Fee")
    static let halfFoot = CheinCopy(zh: "距离开场不到 24 小时，按活动规则只能退一半。确认后名额会立即释放。", en: "Less than 24 hours before start, event rules allow only a half refund. The spot is released immediately after you confirm.")
    static let halfAmount = CheinCopy(zh: "¥39.00", en: "¥39.00")
    static let halfRefund = CheinCopy(zh: "¥19.50", en: "¥19.50")
    static let halfButton = CheinCopy(zh: "退 ¥19.50", en: "Refund ¥19.50")
    static let halfConfirmTitle = CheinCopy(zh: "确认退 ¥19.50？", en: "Confirm refund ¥19.50?")
    static let halfConfirmDetail = CheinCopy(zh: "另一半作为手续费不予退还。", en: "The other half is a non-refundable fee.")
    static let reasonPlans = CheinCopy(zh: "行程有变，去不了了", en: "Plans changed, can’t make it")
    static let reasonWrong = CheinCopy(zh: "买错场次或票种", en: "Bought the wrong session or ticket type")
    static let reasonWeather = CheinCopy(zh: "天气原因", en: "Due to weather")
    static let reasonCompanion = CheinCopy(zh: "同伴无法参加", en: "Companion can't make it")
    static let reasonExpect = CheinCopy(zh: "活动内容与预期不符", en: "Event doesn't match expectations")
    static let reasonOther = CheinCopy(zh: "其他原因", en: "Other reason")
    static let dec10_1900 = CheinCopy(zh: "12月10日 19:00", en: "Dec 10, 19:00")
    static let dec10_1912 = CheinCopy(zh: "12月10日 19:12", en: "Dec 10, 19:12")
    static let dec10_1901 = CheinCopy(zh: "12月10日 19:01", en: "Dec 10, 19:01")
    static let dec12_1931 = CheinCopy(zh: "12月12日 19:31", en: "Dec 12, 19:31")
    static let dec12_2118 = CheinCopy(zh: "12月12日 21:18", en: "Dec 12, 21:18")
    static let dec11_0920 = CheinCopy(zh: "12月11日 09:20", en: "Dec 11, 09:20")
    static let dec11_1502 = CheinCopy(zh: "12月11日 15:02", en: "Dec 11, 15:02")
    static let nov29 = CheinCopy(zh: "11月29日 10:02", en: "Nov 29, 10:02")
    static let dec12_1930 = CheinCopy(zh: "12月12日 19:30", en: "Dec 12, 19:30")
    static let sessionCancel = CheinCopy(zh: "场次临时取消", en: "Session canceled at short notice")

    static let walletLogin = CheinCopy(zh: "登录后查看票夹", en: "Sign in to view your ticket wallet")
    static let walletLoginDetail = CheinCopy(zh: "登录城瘾，票会自动放进票夹", en: "Sign in to Chein and tickets go into your ticket wallet automatically")
    /// ticket-detail before the wallet has loaded (review 12-24).
    static let walletError = CheinCopy(zh: "门票加载失败", en: "Couldn’t load the ticket")
    static let walletErrorDetail = CheinCopy(zh: "网络异常，请稍后重试", en: "Network error. Please try again later.")
    static let focusMissing = CheinCopy(zh: "未定位到原报名凭证", en: "Couldn't find the original sign-up receipt")
    static let focusMissingDetail = CheinCopy(zh: "这张票可能已退款，或已转给同伴", en: "This ticket may have been refunded or transferred to a companion")
    /// ticket-wallet · focus-missing (zzz-r2-1219f.js:355): `R.empty({ icon: 'ticket', title, sub, action: 重试 })`.
    static let walletTicketNotFound = CheinCopy(zh: "没找到这张票", en: "Ticket not found")
    static let walletTicketNotFoundDetail = CheinCopy(zh: "回到参与记录再试一次", en: "Try again from your activity")
    static let noTickets = CheinCopy(zh: "还没有票", en: "No tickets yet")
    static let noTicketsDetail = CheinCopy(zh: "报名活动或购买主题后，票会出现在这里", en: "Tickets appear here after you sign up for an event or buy a theme")
    static let explore = CheinCopy(zh: "去探索", en: "Explore")
    static let loadingTickets = CheinCopy(zh: "正在加载我的票", en: "Loading my tickets")
    static let myTeam = CheinCopy(zh: "我的队伍", en: "My teams")
    static let startGame = CheinCopy(zh: "开始游戏", en: "Start")
    static let showFull = CheinCopy(zh: "全屏出示", en: "Show full screen")
    static let generating = CheinCopy(zh: "生成中…", en: "Generating…")
    static let regenerate = CheinCopy(zh: "重新生成", en: "Regenerate")
    static let cleared = CheinCopy(zh: "已通关", en: "Cleared")
    static let clearedNoCode = CheinCopy(zh: "通关后不再出示入场码", en: "No entry code needed after you clear it")
    static let refundLocked = CheinCopy(zh: "退款处理中，这张票暂不能使用", en: "Refund in progress. This ticket can't be used for now")
    static let walletFresh = CheinCopy(zh: "票夹已是最新", en: "Ticket wallet is up to date")
    static let refreshWallet = CheinCopy(zh: "刷新票夹", en: "Refresh ticket wallet")
    static let companionSeats = CheinCopy(zh: "同行座位", en: "Companion seats")
    static let inviteCompanion = CheinCopy(zh: "邀请同行", en: "Invite a companion")
    static let byTheme = CheinCopy(zh: "按主题查看", en: "Browse by theme")
    static let brighten = CheinCopy(zh: "调亮", en: "Brighten")
    static let landscape = CheinCopy(zh: "横屏出示", en: "Landscape")
    static let wallet = CheinCopy(zh: "钱包", en: "Wallet")
    static let maxBright = CheinCopy(zh: "已调至最高亮度，离开后恢复", en: "Set to max brightness; restored when you leave")
    static let brightRestored = CheinCopy(zh: "已恢复原亮度", en: "Brightness restored")
    static let addWalletTitle = CheinCopy(zh: "添加到 Apple 钱包", en: "Add to Apple Wallet")
    static let addedWallet = CheinCopy(zh: "已添加到 Apple 钱包", en: "Added to Apple Wallet")
    static let screenshotInvalid = CheinCopy(zh: "动态码截图无效，请现场出示", en: "Screenshots don't work. Show the live code on site")
    static let savePhotos = CheinCopy(zh: "保存到相册（截图码不可用）", en: "Save to Photos (screenshot code unavailable)")
    static let viewOrder = CheinCopy(zh: "查看订单", en: "View order")
    static let requestTicketRefund = CheinCopy(zh: "申请退票", en: "Request ticket refund")
    static let refundAsk = CheinCopy(zh: "申请退款？", en: "Request a refund?")
    static let refundAskDetail = CheinCopy(zh: "退款会原路返回，通常 1–3 个工作日到账。", en: "The refund returns to the original payment method, usually within 1–3 business days.")
    static let requestRefund = CheinCopy(zh: "申请退款", en: "Request refund")
    static let expiredTicket = CheinCopy(zh: "这张票已过期", en: "This ticket has expired")
    static let expiredTicketDetail = CheinCopy(zh: "过期的票不再出现在票夹里，订单记录仍可在「我的订单」查看", en: "Expired tickets no longer appear in the ticket wallet. Order records are still in My orders")
    static let otherSessions = CheinCopy(zh: "看看其他场次", en: "See other sessions")
    static let codeFailed = CheinCopy(zh: "出码失败", en: "Couldn't generate code")
    static let tapRetry = CheinCopy(zh: "点此重试", en: "Tap to retry")
    static let offlineCode = CheinCopy(zh: "离线码 · 10 分钟内有效", en: "Offline code · valid for 10 minutes")
    static let codeMissing = CheinCopy(zh: "二维码未加载", en: "QR code didn't load")
    static let refresh = CheinCopy(zh: "刷新", en: "Refresh")
    static let validUntil = CheinCopy(zh: "有效期", en: "Valid until")
    static let dynamicNote = CheinCopy(zh: "动态码每 30 秒刷新一次，截图无效。请向工作人员出示，核销后自动跳转。", en: "The dynamic code refreshes every 30 seconds, so screenshots won't work. Show it to staff and you'll be taken forward automatically after redemption.")
    static let codeRefreshed = CheinCopy(zh: "二维码已刷新", en: "QR code refreshed")
    static let offlineBanner = CheinCopy(zh: "网络未连接，显示的是上次缓存的内容", en: "You're offline. Showing saved content")
    static let dash = CheinCopy(zh: "—", en: "—")
    static let passBrand = CheinCopy(zh: "城瘾 CHEIN", en: "Chein")
    static let meet = CheinCopy(zh: "集合", en: "Meet")
    static let place = CheinCopy(zh: "地点", en: "Place")
    static let meetTime = CheinCopy(zh: "19:30", en: "19:30")
    static let oldDock = CheinCopy(zh: "老码头", en: "Old Dock")
    static let standardTicket = CheinCopy(zh: "标准票", en: "Standard ticket")
    static let checkedIn = CheinCopy(zh: "已入场", en: "Checked in")
    static let haveFun = CheinCopy(zh: "祝你玩得开心", en: "Have fun")
    static let passNote = CheinCopy(zh: "到集合点附近时，票会出现在锁屏上；开场前 1 小时提醒你。", en: "Your ticket appears on the lock screen near the meeting point, with a reminder 1 hour before start.")
    static let passDate = CheinCopy(zh: "12月12日", en: "Dec 12")
    static let checkedDetail = CheinCopy(zh: "19:31 · 老码头 入口 A", en: "19:31 · Old Dock, entrance A")
    static let showCode = CheinCopy(zh: "出示核销码", en: "Show redemption code")
    static let transfer = CheinCopy(zh: "转赠好友", en: "Transfer to a friend")
    static let transferOutcome = CheinCopy(zh: "选择要转赠的好友", en: "Choose a friend to transfer it to")
    static let addCalendar = CheinCopy(zh: "加入日历", en: "Add to calendar")
    static let calendarAdded = CheinCopy(zh: "已加入日历 · 开始前 1 小时提醒", en: "Added to calendar. Reminder 1 hour before start.")
    static let saved = CheinCopy(zh: "已收藏", en: "Saved")
    static let linkCopied = CheinCopy(zh: "已复制链接", en: "Link copied")
    static let lessLikeThis = CheinCopy(zh: "将减少类似内容", en: "We'll show less like this")
    static let wechatFriend = CheinCopy(zh: "微信好友", en: "WeChat friends")
    static let sentWechat = CheinCopy(zh: "已发送给微信好友", en: "Sent to WeChat friend")
    static let moments = CheinCopy(zh: "朋友圈", en: "Moments")
    static let sharedMoments = CheinCopy(zh: "已分享到朋友圈", en: "Shared to Moments")
    static let copyLink = CheinCopy(zh: "复制链接", en: "Copy link")
    static let poster = CheinCopy(zh: "生成海报", en: "Create poster")
    static let posterReady = CheinCopy(zh: "海报已生成，长按可保存", en: "Poster created. Long-press to save")
    static let saveImage = CheinCopy(zh: "保存图片", en: "Save image")
    static let savedPhotos = CheinCopy(zh: "已保存到相册", en: "Saved to Photos")
    static let inviteFriends = CheinCopy(zh: "邀请同行好友", en: "Invite a friend")
    static let inviteBlurb = CheinCopy(zh: "双人票还有 1 个空座位。发给好友后，TA 领取就能用自己的手机入场。", en: "The pair ticket still has 1 open seat. After you send it, they can claim it and enter with their own phone.")
    static let copyInvite = CheinCopy(zh: "复制邀请链接", en: "Copy invite link")
    static let inviteCopied = CheinCopy(zh: "邀请链接已复制", en: "Invite link copied")
    static let claim = CheinCopy(zh: "领取", en: "Claim")
    static let claimed = CheinCopy(zh: "已领取", en: "Claimed")
    static let claimSeat = CheinCopy(zh: "领取同行座位", en: "Claim companion seat")
    static let linGift = CheinCopy(zh: "林野送你一个座位", en: "Lin Ye is giving you a seat")
    static let linEvent = CheinCopy(zh: "外滩夜行 · 12月12日 19:30 · 老码头集合", en: "Bund Night Walk · Dec 12, 19:30 · Meet at Old Dock")
    static let claimSeatButton = CheinCopy(zh: "领取座位", en: "Claim seat")
    static let claimedTicket = CheinCopy(zh: "已领取，票已放进票夹", en: "Claimed. Added to your ticket wallet")
    static let decline = CheinCopy(zh: "婉拒", en: "Decline")
    static let declined = CheinCopy(zh: "已婉拒，座位退回给林野", en: "Declined. Seat returned to Lin Ye")
    static let ayouGift = CheinCopy(zh: "阿柚 送你一个座位", en: "Ayou is giving you a seat")
    static let ayouEvent = CheinCopy(zh: "老建筑年份线索 · 12月14日 14:00", en: "Old-building year clues · Dec 14, 14:00")
    static let walksOften = CheinCopy(zh: "常一起走", en: "Walks with you often")
    static let clubMember = CheinCopy(zh: "俱乐部成员", en: "Club members")
    static let mutuals = CheinCopy(zh: "共同关注 3 人", en: "3 mutual follows")
    static let ayou = CheinCopy(zh: "阿柚", en: "Ayou")
    static let laoZhou = CheinCopy(zh: "老周", en: "Lao Zhou")
    static let kiki = CheinCopy(zh: "Kiki", en: "Kiki")

    static let couponPrefs = CheinCopy(zh: "营销消息与优惠券偏好", en: "Marketing message and coupon preferences")
    static let couponHelp = CheinCopy(zh: "优惠券使用说明", en: "Coupon instructions")
    static let couponLogin = CheinCopy(zh: "登录后查看我的优惠券", en: "Sign in to view my coupons")
    static let couponLoginDetail = CheinCopy(zh: "领取的商家优惠券都会收进这里", en: "Merchant coupons you claim are collected here")
    static let couponNoPerm = CheinCopy(zh: "当前身份不能查看这些优惠券", en: "Your current role can't view these coupons")
    static let switchPlayer = CheinCopy(zh: "切换到玩家身份后再试", en: "Switch to a player identity and try again")
    static let couponError = CheinCopy(zh: "加载失败", en: "Couldn't load")
    static let noCoupons = CheinCopy(zh: "这里还没有优惠券", en: "No coupons here yet")
    static let noCouponsDetail = CheinCopy(zh: "完成城市路线、参加俱乐部活动都可能获得商家优惠券", en: "Completing city routes and joining club events may earn merchant coupons")
    static let seeEvents = CheinCopy(zh: "去看看活动", en: "See events")
    static let couponFilterEmpty = CheinCopy(zh: "当前筛选暂无优惠券", en: "No coupons match the current filter")
    static let seeAll = CheinCopy(zh: "看全部", en: "See all")
    static let ready = CheinCopy(zh: "待使用", en: "Ready to use")
    static let used = CheinCopy(zh: "已使用", en: "Used")
    static let expired = CheinCopy(zh: "已过期", en: "Expired")
    static let voided = CheinCopy(zh: "已失效", en: "No longer valid")
    static let seeTimes = CheinCopy(zh: "查看可用时间", en: "View available times")
    static let directions = CheinCopy(zh: "导航", en: "Directions")
    static let viewDetails = CheinCopy(zh: "查看详情", en: "View details")
    static let helpShow = CheinCopy(zh: "到店后在本页点「出示核销码」，由店员扫码核销。", en: "At the shop, tap “Show redemption code” on this page and staff will scan it.")
    static let helpRefresh = CheinCopy(zh: "核销码每 60 秒刷新，截图无效。", en: "The redemption code refreshes every 60 seconds. Screenshots won't work.")
    static let helpKeep = CheinCopy(zh: "已使用、已过期和已失效的券保留 90 天后自动清理。", en: "Used, expired, and invalid coupons are removed automatically after 90 days.")
    static let missingCoupon = CheinCopy(zh: "缺少券信息", en: "Coupon info is missing")
    static let missingCouponDetail = CheinCopy(zh: "链接不完整，请从优惠券包重新打开", en: "Link is incomplete. Reopen it from the coupon wallet")
    static let notMine = CheinCopy(zh: "这张券不在你的券包里", en: "This coupon isn't in your coupon wallet")
    static let notMineDetail = CheinCopy(zh: "优惠券仅限领取人本人使用", en: "Coupons can only be used by the person who claimed them")
    static let notYet = CheinCopy(zh: "还没到可用时间", en: "Not available yet")
    static let notYetDetail = CheinCopy(zh: "12月15日 10:00 起可用", en: "Available from Dec 15, 10:00")
    static let fetchAgain = CheinCopy(zh: "重新获取", en: "Fetch again")
    static let couponExpired = CheinCopy(zh: "该券已过期", en: "This coupon has expired")
    static let couponVoid = CheinCopy(zh: "该券已失效", en: "This coupon is no longer valid")
    static let couponVoidDetail = CheinCopy(zh: "该券已被平台手动失效，如有疑问请联系客服", en: "This coupon was voided by the platform. Contact support with any questions")
    static let backCoupons = CheinCopy(zh: "返回优惠券", en: "Back to coupons")
    static let pollError = CheinCopy(zh: "核销状态暂未更新 · 网络异常", en: "Redemption status not updated yet · Network error")
    static let refreshCode = CheinCopy(zh: "刷新二维码", en: "Refresh QR code")
    static let showStaff = CheinCopy(zh: "请向店员出示，店员扫码后自动核销", en: "Show this to the staff. It's redeemed automatically when they scan")
    static let stores = CheinCopy(zh: "适用门店", en: "Participating stores")
    static let terms = CheinCopy(zh: "使用条件", en: "Terms of use")
    static let navigateStore = CheinCopy(zh: "导航到门店", en: "Navigate to store")
    static let collectedCount = CheinCopy(zh: "已收集 4/6", en: "Collected 4/6")
    static let qrCode = CheinCopy(zh: "动态二维码", en: "Dynamic QR code")

    static let couponLoadFailed = CheinCopy(zh: "优惠券加载失败", en: "Couldn't load coupons")
    static let couponNetwork = CheinCopy(zh: "网络异常，请稍后重试", en: "Network error. Please try again later.")
    static let couponBadResponse = CheinCopy(zh: "服务返回异常，请稍后再试", en: "The service returned an error. Try again later")
    static let logInFirst = CheinCopy(zh: "请先登录", en: "Sign in first")
    static let wechatSignIn = CheinCopy(zh: "微信登录", en: "Sign in with WeChat")
    static let noPublishedCoupons = CheinCopy(zh: "还没有优惠券", en: "No coupons yet")
    static let couponRoleBlocked = CheinCopy(zh: "当前身份不能查看优惠券", en: "This account can't view coupons")
    static let viewMyCoupons = CheinCopy(zh: "查看我的优惠券", en: "View my coupons")
    static let totalClaimed = CheinCopy(zh: "累计领取", en: "Total claimed")
    static let totalRedeemed = CheinCopy(zh: "累计核销", en: "Total redeemed")
    static let couponDetails = CheinCopy(zh: "优惠券详情", en: "Coupon details")
    static let validBeijing = CheinCopy(zh: "有效期（北京时间）", en: "Valid period (Beijing time)")
    static let claimedLabel = CheinCopy(zh: "已领取", en: "Claimed")
    static let remainingLabel = CheinCopy(zh: "剩余", en: "Remaining")
    static let batchCode = CheinCopy(zh: "发布批次券码", en: "Issued batch code")
    static let stopIssue = CheinCopy(zh: "停发该券", en: "Stop issuing this coupon")
    static let stopIssueNote = CheinCopy(zh: "停发后不可领取，已领券仍可用", en: "Stopped coupons can't be claimed. Claimed ones still work")
    static let stopIssueMessage = CheinCopy(
        zh: "停发后这张券不能再被领取、发放，已领到的券不受影响。还没领的人再也领不到；已领到的券照常可用、可核销。此操作不可撤销，停发后无法恢复继续发放。",
        en: "After you stop it, nobody can claim or issue this coupon. Coupons already claimed still work and can still be redeemed. People who haven't claimed it never will. This can't be undone, and issuing can't be resumed."
    )
    static let stopFailed = CheinCopy(zh: "停发失败，请稍后重试", en: "Couldn't stop issuing. Try again later")
    static let stopUnknown = CheinCopy(zh: "停发结果待确认，已刷新列表", en: "Stop result isn't confirmed yet. The list was refreshed")
    static let issuingStopped = CheinCopy(zh: "已停发", en: "Issuing stopped")
    static let batchInProgress = CheinCopy(zh: "进行中", en: "In progress")
    static let batchEnded = CheinCopy(zh: "已结束", en: "Ended")
    static let batchVoided = CheinCopy(zh: "已失效", en: "Expired")
    static let spendSave = CheinCopy(zh: "满减券", en: "Spend-and-save coupon")
    static let exchangeCoupon = CheinCopy(zh: "兑换券", en: "Exchange coupon")
    static let visitOff = CheinCopy(zh: "到店立减10元", en: "10 off when you visit")
    static let coffeeCoupon = CheinCopy(zh: "外滩夜行咖啡券", en: "Bund night-walk coffee coupon")
    static let newCustomerOff = CheinCopy(zh: "新客立减", en: "New-customer discount")
    static let noDescription = CheinCopy(zh: "未填写说明", en: "No description")
    static let platformVoided = CheinCopy(zh: "平台已手动失效", en: "Manually voided by the platform")
    static let inStock = CheinCopy(zh: "库存数", en: "In stock")
    static let visitRange = CheinCopy(zh: "2026.12.01 00:00–2026.12.31 23:59", en: "2026.12.01 00:00–2026.12.31 23:59")
    static let coffeeRange = CheinCopy(zh: "2026.11.01–2026.11.30", en: "2026.11.01–2026.11.30")
    static let newCustomerRange = CheinCopy(zh: "2026.10.01–2026.12.01", en: "2026.10.01–2026.12.01")

    static func stopIssueAsk(_ name: CheinCopy) -> CheinCopy {
        CheinCopy(zh: "停发「\(name.zh)」？", en: "Stop issuing “\(name.en)”?")
    }

    static func stoppedIssue(_ name: CheinCopy) -> CheinCopy {
        CheinCopy(zh: "已停发「\(name.zh)」", en: "Stopped issuing “\(name.en)”")
    }

    static func host(_ name: String) -> CheinCopy {
        CheinCopy(zh: "主办方：\(name)", en: "Organizer: \(name)")
    }

    static func payAmount(_ amount: String) -> CheinCopy {
        CheinCopy(zh: "去支付 \(amount)", en: "Pay \(amount)")
    }

    static func pointsDeduction(_ points: Int) -> CheinCopy {
        CheinCopy(zh: "积分抵扣（\(points) 积分）", en: "Points discount (\(points) pts)")
    }

    static func times(_ count: Int, _ name: String) -> CheinCopy {
        CheinCopy(zh: "\(name) × \(count)", en: "\(name) × \(count)")
    }

    static func priceTimes(_ price: String, _ count: Int) -> CheinCopy {
        CheinCopy(zh: "\(price) × \(count)", en: "\(price) × \(count)")
    }

    static func minus(_ amount: String) -> CheinCopy {
        CheinCopy(zh: "-\(amount)", en: "-\(amount)")
    }

    static func peopleTicket(_ count: Int) -> CheinCopy {
        CheinCopy(zh: "\(count) 人票", en: "\(count) tickets")
    }

    static func seatTitle(_ count: Int) -> CheinCopy {
        CheinCopy(zh: "同行席位 · \(count) 人票", en: "Companion seats · \(count) tickets")
    }

    static func teamOf(_ count: Int) -> CheinCopy {
        CheinCopy(zh: "\(count) 人队", en: "Team of \(count)")
    }

    static func refundCount(_ qty: Int, _ total: Int) -> CheinCopy {
        CheinCopy(zh: "退款张数 \(qty) / \(total)", en: "Tickets to refund \(qty) / \(total)")
    }

    static func atMost(_ count: Int) -> CheinCopy {
        CheinCopy(zh: "最多退 \(count) 张", en: "Refund at most \(count)")
    }

    static func pointsValue(_ count: Int) -> CheinCopy {
        CheinCopy(zh: "\(count) 积分", en: "\(count) pts")
    }

    static func cashAndPoints(_ cash: String, _ points: Int) -> CheinCopy {
        if points > 0 {
            return CheinCopy(zh: "\(cash) + \(points) 积分", en: "\(cash) + \(points) pts")
        }
        return CheinCopy(zh: cash, en: cash)
    }

    static func paidLine(_ cash: String, _ points: Int) -> CheinCopy {
        if points > 0 {
            return CheinCopy(zh: "实付 \(cash) + \(points) 积分", en: "Paid \(cash) + \(points) pts")
        }
        return CheinCopy(zh: "实付 \(cash)", en: "Paid \(cash)")
    }

    static func ticketLine(_ ticket: String, _ qty: Int, _ when: String) -> CheinCopy {
        CheinCopy(zh: "\(ticket) × \(qty) · \(when)", en: "\(ticket) × \(qty) · \(when)")
    }

    static func viewMeeting(_ place: String) -> CheinCopy {
        CheinCopy(zh: "\(place) · 查看", en: "\(place) · View")
    }

    static func merchantOptIn(_ org: String) -> CheinCopy {
        CheinCopy(
            zh: "接收「\(org)」的活动消息（站内消息，可随时在设置里退订）",
            en: "Get event messages from \(org) (in-app messages; you can unsubscribe anytime in Settings)"
        )
    }

    static func refundEstimate(cash: String, points: Int) -> CheinCopy {
        if points > 0 {
            return CheinCopy(
                zh: "预计退回 \(cash) 和 \(points) 积分，平台审核通过后 1–3 个工作日原路到账",
                en: "About \(cash) and \(points) points come back. After review, the original payment method is refunded in 1–3 business days."
            )
        }
        return CheinCopy(
            zh: "预计退回 \(cash)，平台审核通过后 1–3 个工作日原路到账",
            en: "About \(cash) comes back. After review, the original payment method is refunded in 1–3 business days."
        )
    }

    static func confirmCancel(cash: String, points: Int) -> CheinCopy {
        if points > 0 {
            return CheinCopy(
                zh: "取消后报名资格失效，现金退款 \(cash)、返还 \(points) 积分，按本单实际支付记录处理。开场前 24 小时内不可退款。",
                en: "Canceling voids the sign-up spot, and cash is refunded \(cash), with \(points) points returned. Handled per the actual payment record on this order. Non-refundable within 24 hours of the start."
            )
        }
        return CheinCopy(
            zh: "取消后报名资格失效，现金退款 \(cash)，按本单实际支付记录处理。开场前 24 小时内不可退款。",
            en: "Canceling voids the sign-up spot, and cash is refunded \(cash). Handled per the actual payment record on this order. Non-refundable within 24 hours of the start."
        )
    }

    static func justReason(_ reason: String) -> CheinCopy {
        CheinCopy(zh: "刚刚 · \(reason)", en: "Just now · \(reason)")
    }

    static func qrSeconds(_ seconds: Int) -> CheinCopy {
        CheinCopy(zh: "二维码 \(seconds) 秒后自动刷新", en: "QR code refreshes in \(seconds) s")
    }

    static func couponSeconds(_ seconds: Int) -> CheinCopy {
        CheinCopy(zh: "二维码 \(seconds) 秒后自动刷新", en: "QR code refreshes in \(seconds) s")
    }

    static func count(_ index: Int, _ total: Int) -> CheinCopy {
        CheinCopy(zh: "\(index) / \(total)", en: "\(index) / \(total)")
    }

    static func adjacentTicket(next: Bool, name: String) -> CheinCopy {
        next
            ? CheinCopy(zh: "下一张票：\(name)", en: "Next ticket: \(name)")
            : CheinCopy(zh: "上一张票：\(name)", en: "Previous ticket: \(name)")
    }

    static let usedOnDec11 = CheinCopy(zh: "12月11日 15:02 已核销", en: "Redeemed Dec 11, 15:02")
    static let favorite = CheinCopy(zh: "收藏", en: "Save")
    static let preview = CheinCopy(zh: "预览", en: "Preview")
    static let notInterested = CheinCopy(zh: "不感兴趣", en: "Not interested")
    static let savedLong = CheinCopy(zh: "已收藏，可在 我的 → 收藏 查看", en: "Saved. Find it under Me, Saved.")

    static func sentTo(_ name: String) -> CheinCopy {
        CheinCopy(zh: "已发送给 \(name)", en: "Sent to \(name)")
    }

    static func lockedLater(_ tag: String) -> CheinCopy {
        CheinCopy(zh: "\(tag)，开始后才能出示入场码", en: "\(tag). You can show the entry code after it starts.")
    }

    static func noteCount(_ count: Int) -> CheinCopy {
        CheinCopy(zh: "\(count)/200", en: "\(count)/200")
    }

    static func openMap(_ place: String) -> CheinCopy {
        CheinCopy(zh: "在地图中打开 \(place)", en: "Open \(place) in Maps")
    }

    static let dockCoffee = CheinCopy(zh: "老码头咖啡", en: "Old Dock Coffee")
    static let gardenBridge = CheinCopy(zh: "外白渡桥", en: "Garden Bridge")
    static let peaceHotel = CheinCopy(zh: "和平饭店", en: "Peace Hotel")
    static let grandTheatre = CheinCopy(zh: "光陆大楼", en: "Grand Theatre Building")
    static let bookstore = CheinCopy(zh: "滇池路书店", en: "Dianchi Road Bookstore")
    static let yifeng = CheinCopy(zh: "益丰外滩源", en: "Yifeng Galleria")
    static let redeemedEntry = CheinCopy(zh: "12月12日 19:31 · 外滩老码头 入口 A", en: "Dec 12, 19:31 · Bund Old Dock, entrance A")
}
