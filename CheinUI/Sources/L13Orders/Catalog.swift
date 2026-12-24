import CheinDesign

public enum L13Orders {
    /// Page ids, titles, and states from the prototype registration in
    /// `proto/pages/ticketing-b/orders.js` and `tickets.js`.
    /// `refund` also lists `half`, which `zz-opt.js` appends to that page.
    /// `published-coupons` is registered in `zz-published-coupons.js`.
    ///
    /// Token notes, where CheinDesign has no nearer value:
    /// - Informational status uses `accent`. Route-mode chips and ticket art use `warning`, `success`, or `secondaryFill`.
    /// - Covers, the 300 pt order hero, ticket art, the wallet backdrop and seat avatars use the prototype's own
    ///   pictures through `CheinPicture` (per fixture, see `L13Pictures`), with the prototype scrims on top.
    /// - Cards use the 22 pt card radius and rows use the 62 pt row, from the spacing tokens.
    /// - The timeline draws a hairline between the status dots. The current step pulses.
    /// - The half-refund confirm is a white primary. The prototype painted that one control warning orange.
    /// - The share sheet is a vertical list so English wraps and every target stays at least 44 pt.
    /// - Review-only “模拟” controls are represented by their screen states.
    public static let pages: [CheinPageSpec] = [
        CheinPageSpec(
            id: "order-list",
            title: "我的订单",
            states: ["normal", "live", "loading", "empty", "error", "partial", "signed-out", "no-permission"]
        ),
        CheinPageSpec(
            id: "order-detail",
            title: "订单详情",
            states: ["normal", "live", "pending", "paying", "free", "in-progress", "done", "expired", "wallet-expired", "refunding", "refunded", "closed", "cancelling", "non-refundable", "manual", "invoice-ing", "invoice-blocked", "consent-failed", "loading", "error", "failed", "denied", "signed-out", "missing-param", "stale"]
        ),
        CheinPageSpec(
            id: "refund",
            title: "取消并退款",
            states: ["normal", "live", "free", "unpaid", "submitting", "success", "failed", "closed", "loading", "half", "error", "signed-out"]
        ),
        CheinPageSpec(
            id: "ticket-wallet",
            title: "票夹",
            states: ["normal", "live", "loading", "empty", "error", "signed-out", "flipped", "qr-error", "locked", "focus-loading", "focus-missing"]
        ),
        CheinPageSpec(
            id: "ticket-detail",
            title: "入场码",
            states: ["normal", "live", "loading", "error", "offline", "used", "expired", "landscape", "void", "signed-out", "focus-missing"]
        ),
        CheinPageSpec(
            id: "coupon-wallet",
            title: "优惠券",
            states: ["normal", "live", "loading", "empty", "error", "signed-out", "no-permission"]
        ),
        CheinPageSpec(
            id: "coupon-detail",
            title: "出示核销码",
            states: ["normal", "live", "loading", "error", "poll-error", "used", "expired", "unavailable", "not-started", "not-mine", "missing-param", "login-pending", "revoked", "disabled", "landscape"]
        ),
        CheinPageSpec(
            id: "published-coupons",
            title: "我发布的优惠券",
            states: ["normal", "merchant", "loading", "empty", "error", "bad-response", "signed-out", "denied", "denied-merchant", "stopped", "stop-failed", "stop-unknown", "detail"]
        )
    ]
}
