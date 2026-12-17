import CheinDesign

public enum L05Journey {
    /// Page ids, titles, and states match the prototype registrations in proto/pages.
    public static let pages: [CheinPageSpec] = [
        CheinPageSpec(
            id: "journey-report",
            title: "本局战报",
            states: ["normal", "in-progress", "legacy", "loading", "missing-param", "signed-out", "gone", "no-permission", "error"]
        ),
        CheinPageSpec(
            id: "journey-landing",
            title: "同行邀请",
            states: ["normal", "claimed", "gift", "gift-claimed", "loading", "missing-param", "error", "expired", "signed-out", "full"]
        ),
        CheinPageSpec(
            id: "journey-seats",
            title: "开局大厅",
            states: ["normal", "solo", "loading", "missing-param", "no-permission", "error", "signed-out"]
        ),
        CheinPageSpec(
            id: "journey-promo",
            title: "邀请与收益",
            states: ["normal", "empty", "loading", "signed-out", "error", "missing-param"]
        ),
        CheinPageSpec(
            id: "journey-settle",
            title: "结算",
            states: ["normal", "rank", "rate", "rated", "share", "loading", "missing-param", "signed-out", "not-ended", "error"]
        ),
        CheinPageSpec(
            id: "journey-xmas",
            title: "圣诞寻树",
            states: ["normal", "cover-failed"]
        ),
        CheinPageSpec(
            id: "journey-xmas-city",
            title: "圣诞寻树",
            states: ["normal", "resume", "picked", "chosen", "nomap", "notfound"]
        ),
        CheinPageSpec(
            id: "p3-badge-wall",
            title: "勋章",
            states: ["normal", "loading", "empty", "error", "partial", "signed-out"]
        ),
        CheinPageSpec(
            id: "p3-badge-3d",
            title: "徽章",
            states: ["normal", "loading", "fallback", "reduced", "missing-param"]
        ),
        CheinPageSpec(
            id: "p3-stamp-album",
            title: "邮票",
            states: ["normal", "loading", "empty", "error", "next-page", "page-failed", "signed-out", "no-permission"]
        ),
        CheinPageSpec(
            id: "p3-stamp-camera",
            title: "集邮相机",
            states: ["normal", "shot", "saving", "save-error", "cam-denied"]
        ),
        CheinPageSpec(
            id: "p3-object-cards",
            title: "藏品",
            states: ["normal", "gathered", "filtered", "filtered-empty", "loading", "empty", "error", "signed-out", "no-permission"]
        )
    ]
}
