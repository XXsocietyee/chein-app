import CheinDesign

/// Copy for the account-area state gaps (handoff/CLOUD-DATA.md, State-gap lanes).
extension L13Copy {
    static let orderMissingTitle = CheinCopy(zh: "找不到这笔订单", en: "Order not found")
    static let orderMissingDetail = CheinCopy(zh: "链接已失效，或这笔订单不属于当前账号", en: "The link has expired, or this order belongs to another account")
    static let viewMyOrders = CheinCopy(zh: "查看我的订单", en: "View my orders")
    static let refundErrorTitle = CheinCopy(zh: "退款信息加载失败", en: "Couldn't load refund details")
    /// refund@error (ui-3, 12-24): the money line stays with the kit's 检查网络后重试.
    static let refundErrorDetail = CheinCopy(zh: "款项未变动，请检查网络后重试", en: "No money has moved. Check your connection and try again")
    static let refundSignedOutTitle = CheinCopy(zh: "登录后申请退款", en: "Sign in to request a refund")
    static let refundSignedOutDetail = CheinCopy(zh: "登录下单的账号，才能为这笔订单申请退款", en: "Sign in with the account that placed this order to request a refund")
    static let voidTicket = CheinCopy(zh: "这张票已作废", en: "This ticket is void")
    static let voidTicketDetail = CheinCopy(zh: "订单已退款或取消，入场码不再有效", en: "The order was refunded or canceled, so this entry code no longer works")
    static let ticketSignedOutTitle = CheinCopy(zh: "入场码暂不可出示", en: "Entry code unavailable")
    static let ticketSignedOutDetail = CheinCopy(zh: "登录购票的账号后出示入场码", en: "Sign in with the account that bought this ticket to show the entry code")
}

/// Copy for the order-detail states paying, cancelling, consent-failed and invoice-* (`zzz-r2-1219f.js` order-detail).
extension L13Copy {
    static let payConfirmingLine = CheinCopy(zh: "支付结果确认中", en: "Confirming payment")
    static let payConfirming = CheinCopy(zh: "支付确认中", en: "Confirming payment")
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
    /// Live: the step without the sample's count.
    static let stepPlayingLive = CheinCopy(zh: "游玩中", en: "Playing")
    static let stepMeetUp = CheinCopy(zh: "到集合点开场", en: "Start at the meeting point")
}

/// refund (live): lines around the server's own refund figures. No figure is written here.
extension L13Copy {
    static func refundShare(_ percent: Int) -> CheinCopy {
        CheinCopy(zh: "按退款规则退回实付的 \(percent)%", en: "By the refund rules, \(percent)% of what you paid comes back")
    }
    static let refundByRules = CheinCopy(zh: "退回金额以退款规则为准", en: "The amount follows the refund rules")
    static func refundAskAmount(_ cash: String) -> CheinCopy {
        CheinCopy(zh: "本次将原路退回 \(cash)。名额会释放，提交后不可撤销", en: "\(cash) goes back to how you paid. Your place is released. This can’t be undone.")
    }
    static let manualReviewTitle = CheinCopy(zh: "已转平台人工审核", en: "Sent to platform review")
    static let manualReviewDetail = CheinCopy(zh: "尚未退款，审核后再处理", en: "Nothing is refunded yet. The review comes first.")
    static let refundUnderway = CheinCopy(zh: "退款处理中，到账以微信通知为准", en: "Refund in progress. WeChat tells you when it arrives.")
    static let refundArrived = CheinCopy(zh: "退款已到账", en: "Refund received")
    static let noRefundTitle = CheinCopy(zh: "评估结果：不予退款", en: "Review result: no refund")
    static let noRefundDetail = CheinCopy(zh: "如有疑问请联系客服", en: "Contact Support if you have questions")
}
