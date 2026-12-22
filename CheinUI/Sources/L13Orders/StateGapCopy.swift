import CheinDesign

/// Copy for the account-area state gaps (handoff/CLOUD-DATA.md, State-gap lanes).
extension L13Copy {
    static let orderMissingTitle = CheinCopy(zh: "找不到这笔订单", en: "Order not found")
    static let orderMissingDetail = CheinCopy(zh: "链接已失效，或这笔订单不属于当前账号", en: "The link has expired, or this order belongs to another account")
    static let viewMyOrders = CheinCopy(zh: "查看我的订单", en: "View my orders")
    static let refundErrorTitle = CheinCopy(zh: "退款信息加载失败", en: "Couldn't load refund details")
    static let refundErrorDetail = CheinCopy(zh: "没拿到这笔订单的可退金额，钱没有变动，请稍后重试", en: "We couldn't get the refundable amount. Nothing was charged or refunded. Please try again later")
    static let refundSignedOutTitle = CheinCopy(zh: "登录后申请退款", en: "Log in to request a refund")
    static let refundSignedOutDetail = CheinCopy(zh: "登录下单的账号，才能为这笔订单申请退款", en: "Log in with the account that placed this order to request a refund")
    static let voidTicket = CheinCopy(zh: "这张票已作废", en: "This ticket is void")
    static let voidTicketDetail = CheinCopy(zh: "订单已退款或取消，入场码不再有效", en: "The order was refunded or cancelled, so this entry code no longer works")
    static let ticketSignedOutTitle = CheinCopy(zh: "入场码暂不可出示", en: "Entry code unavailable")
    static let ticketSignedOutDetail = CheinCopy(zh: "登录购票的账号后出示入场码", en: "Log in with the account that bought this ticket to show the entry code")
}

/// Copy for the order-detail states paying, cancelling, consent-failed and invoice-* (`zzz-r2-1219f.js` order-detail).
extension L13Copy {
    static let payConfirmingLine = CheinCopy(zh: "支付结果确认中", en: "Confirming payment")
    static let payConfirming = CheinCopy(zh: "支付确认中", en: "Confirming payment")
    static let payInMiniProgram = CheinCopy(zh: "在小程序内完成支付", en: "Pay in the mini-program")
    static let paymentReceived = CheinCopy(zh: "支付成功", en: "Payment received")
    static let refundProcessing = CheinCopy(zh: "退款处理中", en: "Processing")
    static let processingShort = CheinCopy(zh: "处理中", en: "Processing")
    static let messagesSection = CheinCopy(zh: "消息", en: "Messages")
    static let eventMessages = CheinCopy(zh: "接收活动消息", en: "Event messages")
    static let consentNotSaved = CheinCopy(zh: "没有保存成功", en: "Not saved")
    static let consentOn = CheinCopy(zh: "已开启，可在设置里退订", en: "On. Turn off in Settings")
    static let invoiceIssuing = CheinCopy(zh: "开具中", en: "Issuing")
    static let invoiceBlocked = CheinCopy(zh: "暂不可申请", en: "Not available")
    static let invoiceBlockedNote = CheinCopy(zh: "开票单位开通后可申请", en: "Opens once the issuer is set up")
    // `odSteps` step titles.
    static let stepClosed = CheinCopy(zh: "订单已关闭", en: "Order closed")
    static let stepSignedUp = CheinCopy(zh: "报名成功", en: "Signed up")
    static let stepFirstScan = CheinCopy(zh: "首次扫码", en: "First check-in")
    static let stepRefundAsked = CheinCopy(zh: "申请退款", en: "Refund requested")
    static let stepUnderReview = CheinCopy(zh: "平台审核中", en: "Under review")
    static let stepReviewDays = CheinCopy(zh: "1–3 个工作日", en: "1–3 business days")
    static let stepBackToWeChat = CheinCopy(zh: "原路退回", en: "Refunded to WeChat")
    static let stepBackedToWeChat = CheinCopy(zh: "已原路退回", en: "Refunded to WeChat")
    static let stepMessageLater = CheinCopy(zh: "结果会发到站内消息", en: "You’ll get a message")
    static let stepAllChecked = CheinCopy(zh: "全部核销", en: "All stops checked")
    static let stepCompleted = CheinCopy(zh: "已完成", en: "Completed")
    static let stepPlaying = CheinCopy(zh: "游玩中 · 已核销 1/3", en: "Playing · 1/3 checked")
    static let stepMeetUp = CheinCopy(zh: "到集合点开场", en: "Start at the meeting point")
}
