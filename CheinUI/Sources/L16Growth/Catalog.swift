import CheinDesign

public enum L16Growth {
    /// Page ids, titles, and states match the prototype registrations in
    /// proto/pages/member/growth.js, trust.js, and zz-opt.js. Do not invent ids.
    public static let pages: [CheinPageSpec] = [
        CheinPageSpec(
            id: "character",
            title: "我的角色卡",
            states: ["normal", "running", "template", "loading", "missing-param", "signed-out", "session-changed", "no-permission", "unavailable", "upgrade", "error", "live"]
        ),
        CheinPageSpec(
            id: "orient-score",
            title: "本局计分",
            states: ["normal", "settled", "public", "disputed", "final", "choosing", "pending", "loading", "empty", "missing-param", "no-permission", "error", "board-empty", "board-error"]
        ),
        CheinPageSpec(
            id: "badges",
            title: "收集册",
            states: ["normal", "empty", "loading", "error", "partial", "signed-out", "live"]
        ),
        CheinPageSpec(
            id: "badge-3d",
            title: "徽章",
            states: ["normal", "loading", "fallback", "missing-param"]
        ),
        CheinPageSpec(
            id: "growth",
            title: "成长中心",
            states: ["normal", "celebrate", "loading", "empty", "error", "signed-out", "no-permission", "live"]
        ),
        CheinPageSpec(
            id: "leaderboard",
            title: "完整排行榜",
            states: ["normal", "total", "loading", "empty", "error", "error-net", "error-incomplete", "no-permission", "live"]
        ),
        CheinPageSpec(
            id: "video-bounty",
            title: "视频悬赏",
            states: ["normal", "missing-param", "submitting", "loading", "empty", "error", "signed-out", "invalid", "submit-error", "appeal"]
        ),
        CheinPageSpec(
            id: "collection-book",
            title: "收集册",
            states: ["normal", "empty", "loading", "error", "signed-out"]
        ),
        CheinPageSpec(
            id: "report",
            title: "举报",
            states: ["normal", "form", "loading", "load-failed", "submitting", "success", "failed", "unknown", "unconfirmed", "live"]
        ),
        CheinPageSpec(
            id: "report-list",
            title: "我的举报",
            states: ["normal", "loading", "empty", "error", "signed-out", "live"]
        ),
        CheinPageSpec(
            id: "report-detail",
            title: "举报进度",
            states: ["normal", "appealing", "investigating", "loading", "missing-param", "no-permission", "error", "no-timeline", "appeal-fail", "appeal-unknown", "live"]
        ),
        CheinPageSpec(
            id: "complaint",
            title: "投诉建议",
            states: ["normal", "success", "submitting", "failed", "loading", "empty", "error", "signed-out", "no-permission", "live"]
        ),
        CheinPageSpec(
            id: "appeal",
            title: "我的申诉",
            states: ["normal", "loading", "empty", "error", "signed-out", "restricted"]
        ),
        CheinPageSpec(
            id: "invite",
            title: "邀请记录",
            states: ["normal", "loading", "empty", "error", "pending-sync", "signed-out", "no-permission", "live"]
        ),
    ]
}
