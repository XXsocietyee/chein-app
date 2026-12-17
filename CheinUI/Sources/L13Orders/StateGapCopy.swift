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
