import CheinRoute
import CheinDesign

public enum L08Clubs {
    /// Prototype IDs and role states are fixtures. Let the host resolve membership and ownership.
    static func sessionPath(for pageID: String) -> String {
        if let direct = CheinSessionPage.path(for: pageID) { return direct }
        switch pageID {
        case "club-edit", "club-join-requests", "club-roles", "club-group-code",
             "club-notify", "club-transfer", "club-ai-plan":
            return "pages/club/workbench/index"
        default:
            return "pages/talent/list/index"
        }
    }

    /// Page order matches the lane contract. Titles and states are the winning prototype registration.
    /// `club-join-requests` is registered twice; `proto/pages/clubs-a/zz-club3.js` overwrites the earlier one.
    /// `dissolved` is pushed onto `club-detail` when the prototype boots.
    public static let pages: [CheinPageSpec] = [
        CheinPageSpec(
            id: "club-detail",
            title: "俱乐部",
            states: [
                "normal", "guest", "guest-review", "pending", "rejected", "owner", "admin",
                "loading", "error", "signed-out", "gone", "posts-empty", "posts-error",
                "events-empty", "offline", "dissolved",
                "manage-loading", "manage-empty", "manage-error", "manage-offline", "admin-removed",
                // N2 (12-17): role × state from the club-roles HTML (owner review pending).
                "member-nopost",
                "admin-scan", "admin-code", "admin-checkin", "admin-activities", "admin-events", "admin-roles",
                "owner-publish", "owner-review", "owner-sale-review", "owner-run", "owner-pending", "owner-accepted",
                "owner-recruit", "owner-price", "owner-contract", "owner-coop", "owner-execution", "owner-loading", "owner-error"
            ]
        ),
        CheinPageSpec(
            id: "club-members",
            title: "成员",
            states: ["normal", "manage", "loading", "error", "empty", "no-permission", "offline"]
        ),
        CheinPageSpec(
            id: "club-mine",
            title: "俱乐部",
            states: ["normal", "mine-empty", "nearby-empty", "loading", "error", "signed-out", "no-permission"]
        ),
        CheinPageSpec(
            id: "club-badges",
            title: "俱乐部勋章",
            states: ["normal", "member", "empty", "loading", "error", "stale", "create-unknown"]
        ),
        CheinPageSpec(
            id: "club-apply",
            title: "成为主理人",
            states: ["normal", "step1", "step2", "step3", "step4", "submitting", "failed", "success", "loading", "error", "signed-out", "merchant", "status-unconfirmed", "merchant-inactive"]
        ),
        CheinPageSpec(
            id: "club-create",
            title: "创建俱乐部",
            states: ["normal", "step1", "step2", "step3", "step4", "name-taken", "success", "review", "loading", "error", "signed-out", "no-permission", "limit", "submit-failed", "redirecting", "f-empty", "f-focused", "f-filled", "f-error", "f-loading"]
        ),
        CheinPageSpec(
            id: "club-edit",
            title: "编辑资料",
            states: ["normal", "draft", "save-failed", "dissolve", "loading", "error", "offline", "no-permission", "missing-param", "gate-login", "gate-deny", "f-empty", "f-focused", "f-filled", "f-error", "f-loading"]
        ),
        CheinPageSpec(
            id: "club-enroll",
            title: "报名名册",
            states: ["normal", "loading", "empty", "no-permission", "error", "offline", "refreshing", "stale"]
        ),
        CheinPageSpec(
            id: "club-join-requests",
            title: "入会申请",
            states: ["normal", "empty", "all-done", "loading", "error", "offline", "action-failed", "no-permission", "missing-param"]
        ),
        CheinPageSpec(
            id: "club-roles",
            title: "角色与权限",
            states: ["normal", "event-scope", "empty", "loading", "error", "offline", "no-permission", "expired"]
        ),
        CheinPageSpec(
            id: "club-group-code",
            title: "团核销码",
            states: ["normal", "ready", "loading", "error", "empty", "invalid", "no-permission"]
        ),
        CheinPageSpec(
            id: "club-notify",
            title: "群发通知",
            states: ["normal", "previewed", "sending", "delivered", "partial-failed", "loading", "error", "offline", "no-permission"]
        ),
        CheinPageSpec(
            id: "club-transfer",
            title: "转让主理人",
            states: ["normal", "confirm", "done", "loading", "error", "empty", "failed", "pending", "no-permission"]
        ),
        CheinPageSpec(
            id: "club-ai-plan",
            title: "AI 策划",
            states: ["normal", "generating", "result", "error"]
        ),
        // N2 (12-20): club loop pages from proto zz-bets-clubs/event.js (no mini-program screen: always native).
        CheinPageSpec(
            id: "club-event",
            title: "活动邀请页",
            states: ["normal", "going", "paid", "full", "ended", "cancelled", "error"]
        ),
        CheinPageSpec(
            id: "club-calendar",
            title: "俱乐部日历",
            states: ["normal", "subscribed", "empty", "loading"]
        ),
        CheinPageSpec(
            id: "meetup-checkin",
            title: "到场签到",
            states: ["normal", "near", "checked", "early", "no-location", "no-app", "leader"]
        ),
        CheinPageSpec(
            id: "meetup-album",
            title: "聚会相册",
            states: ["normal", "person", "photo", "takedown", "removed", "own-photo", "host", "host-share", "notice", "appeal", "appeal-pending", "appeal-kept", "appeal-restored", "add-none", "add-some", "uploading", "upload-failed", "empty", "one-person", "not-participant", "loading", "error", "not-open"]
        )
    ]
}
