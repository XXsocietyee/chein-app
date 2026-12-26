import CheinDesign

public enum L05Journey {
    /// Page ids, titles, and states match the prototype registrations in proto/pages.
    public static let pages: [CheinPageSpec] = [
        CheinPageSpec(
            id: "journey-report",
            title: "本局战报",
            states: ["normal", "in-progress", "legacy", "loading", "missing-param", "signed-out", "gone", "no-permission", "error", "memory-loading", "memory-empty", "memory-fail", "play-modules", "live", "unavailable"]
        ),
        CheinPageSpec(
            id: "journey-landing",
            title: "同行邀请",
            states: ["normal", "claimed", "gift", "gift-claimed", "loading", "missing-param", "error", "expired", "signed-out", "full", "gift-signed-out", "pending", "claim-fail", "closed", "live"]
        ),
        CheinPageSpec(
            id: "journey-seats",
            title: "开局大厅",
            states: ["normal", "solo", "loading", "missing-param", "no-permission", "error", "signed-out", "invite-unknown", "invite-fail", "revoke-fail", "transfer-pending", "live", "live-unknown", "live-refused", "live-signed-out", "live-denied", "live-error", "live-missing"]
        ),
        CheinPageSpec(
            id: "journey-promo",
            title: "邀请与收益",
            states: ["normal", "empty", "loading", "signed-out", "error", "missing-param", "unavailable"]
        ),
        CheinPageSpec(
            id: "journey-settle",
            title: "结算",
            states: ["normal", "rank", "rate", "rated", "share", "loading", "missing-param", "signed-out", "not-ended", "error", "rate-failed", "rate-blocked", "rate-denied", "poster-fail", "poster-wait", "live", "live-rank", "live-share", "live-rate-failed", "live-signed-out"]
        ),
        CheinPageSpec(
            id: "journey-xmas",
            title: "圣诞寻树",
            states: ["normal", "cover-failed", "live"]
        ),
        CheinPageSpec(
            id: "journey-xmas-city",
            title: "圣诞寻树",
            states: ["normal", "resume", "picked", "chosen", "nomap", "notfound", "live"]
        ),
        CheinPageSpec(
            id: "p3-badge-wall",
            title: "勋章",
            states: ["normal", "loading", "empty", "error", "partial", "signed-out", "live"]
        ),
        CheinPageSpec(
            id: "p3-badge-3d",
            title: "徽章",
            states: ["normal", "loading", "fallback", "reduced", "missing-param"]
        ),
        CheinPageSpec(
            id: "p3-stamp-album",
            title: "邮票",
            states: ["normal", "loading", "empty", "error", "next-page", "page-failed", "signed-out", "no-permission", "live"]
        ),
        CheinPageSpec(
            id: "p3-stamp-camera",
            title: "集邮相机",
            states: ["normal", "shot", "saving", "save-error", "cam-denied", "save-blocked", "cam-fail", "cam-noset", "pending", "confirm-pending", "shutter-fail"]
        ),
        CheinPageSpec(
            id: "p3-object-cards",
            title: "藏品",
            states: ["normal", "gathered", "filtered", "filtered-empty", "loading", "empty", "error", "signed-out", "no-permission", "cat-failed", "rename-fail", "rename-net", "live"]
        ),
        // 回顾 (proto bets-passport/recaps.js, owner bet 4). No recap-story or weekly-diary route in the data layer, and
        // owner decision 58 keeps the weekly crew diary unstarted: live sessions show the unavailable state.
        CheinPageSpec(
            id: "game-recap",
            title: "本局回顾",
            states: ["normal", "stations", "stamps", "photos", "numbers", "persona"]
        ),
        CheinPageSpec(
            id: "quest-cert",
            title: "通关凭证",
            states: ["normal", "holding", "kept", "already-kept", "stubs", "pulled", "delete", "empty", "many", "link-open", "link-new", "link-revoked", "link-expired", "no-link", "signed-out", "loading", "error", "not-open"]
        ),
        CheinPageSpec(
            id: "crew-diary",
            title: "本周城市日记",
            states: ["normal", "friends", "empty", "not-sharing", "loading", "signed-out"]
        )
    ]
}
