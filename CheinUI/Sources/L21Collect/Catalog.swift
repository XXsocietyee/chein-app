import CheinDesign

/// Lane L21 — scan-to-collectible (proto `pages/scan-collectible/player.js`, `merchant.js`, `zzzz-r4-1219f.js`).
/// Page order matches `Tests/L21CollectTests/Contract.swift` and `pages.txt`. Player pages are always dark, the two
/// merchant pages (`sc-merchant-home`, `sc-make`) always light — the capture viewfinder of `sc-make` stays dark.
public enum L21Collect {
    public static let pages: [CheinPageSpec] = [
        CheinPageSpec(
            id: "sc-find",
            title: "找到收藏品",
            states: [
                "coaching", "low-light", "placed", "object", "consent", "collected", "hidden", "already", "not-here", "ended",
                "code", "wrong-code", "no-location", "too-dark", "no-camera", "no-ar", "offline", "no-answer", "gone", "not-open", "loading"
            ]
        ),
        CheinPageSpec(
            id: "sc-collection",
            title: "我的城市收藏",
            states: ["normal", "district", "empty", "loading", "error", "offline", "signed-out", "not-open", "silhouette", "covered", "no-shops"]
        ),
        CheinPageSpec(
            id: "sc-item",
            title: "收藏品",
            states: ["normal", "hidden", "limited", "locked", "locked-hidden", "loading", "offline", "no-answer", "gone", "not-open"]
        ),
        CheinPageSpec(
            id: "sc-merchant-home",
            title: "商家",
            states: ["none", "review", "rejected", "live", "paused"]
        ),
        CheinPageSpec(
            id: "sc-make",
            title: "招牌收藏品",
            states: [
                "intro", "no-lidar", "ready", "capturing", "low-light", "flip", "processing", "process-error", "import",
                "heavy", "blocked", "details", "rejected", "preview", "submitted",
                "f-empty", "f-focused", "f-filled", "f-error", "f-loading"
            ]
        )
    ]
}
