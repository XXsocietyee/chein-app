# AASA: the file the backend must serve (P07)

Universal Links stay off in the app until the owner does the three steps below, in this order. The app side is ready:
`Config/QuestifyAssociatedDomains.entitlements` claims `applinks:www.chengyinhub.com`, `QUESTIFY_APP_LINK_DOMAIN`
(`Config/OwnerValues.xcconfig`) is the one verified origin, and the native root (`App/NativeSessionLinkIntake.swift`)
opens a link's page (topic link → topic detail). `QUESTIFY_ASSOCIATED_DOMAINS` stays `NO` (`Config/Base.xcconfig`) until
step 3; turning it on before the file is hosted makes iOS ignore every link and can fail signing.

## 1. Host the file (backend / site owner)

- URL: `https://www.chengyinhub.com/.well-known/apple-app-site-association` (also `/apple-app-site-association`).
- `Content-Type: application/json`, HTTPS with a valid certificate, HTTP 200 with **no redirect**, no `.json` extension,
  under 128 KB, no auth or WAF challenge for Apple's CDN (`AASA-Bot`, `swcd`).
- Body: exactly the JSON below (same as `docs/release/aasa.json`; `docs/release/aasa-template.json` is the
  `TEAMID` template). App ID = Team `9VHY8N755R` (Release `DEVELOPMENT_TEAM`) + bundle `com.chengyinhub.chengyinApp`.
- The bare site root `/` is not claimed, so the website home keeps opening in Safari.
- Share links built from `QUESTIFY_SHARE_BASE_URL` open in the app only if their path is listed here. The play share
  sheet uses `/pages/topic/index/index?id=<topicId>` (listed). Set `QUESTIFY_SHARE_BASE_URL = https:/$()/www.chengyinhub.com`
  only after the web page at that path exists for people without the app.

```json
{
  "applinks": {
    "details": [
      {
        "appIDs": [
          "9VHY8N755R.com.chengyinhub.chengyinApp"
        ],
        "components": [
          {
            "/": "/app/*",
            "comment": "P1-1 + P0-5. App links (AppUniversalLinkRouter) and the WeChat SDK Universal Link callbacks /app/<WeChat AppID>/oauth."
          },
          {
            "/": "/door",
            "comment": "DoorLinkPolicy. Query keys the parser accepts are scene, inviter, and id."
          },
          {
            "/": "/team/join",
            "comment": "NativeNavigationContract. Requires code. fromTeamId is optional."
          },
          {
            "/": "/pages/team/join/index",
            "comment": "NativeNavigationContract. code, or the retired teamId form."
          },
          {
            "/": "/pages/index/index",
            "?": {
              "inviter": "?*"
            },
            "comment": "mp-nav r3 (16). MP invite card (cy/profile index.js:2413, myinvite.js:25) and the app's own MemberInviteShareLink. NativeNavigationContract.homeReferral keeps the inviter and lands on the Home tab. The bare tab root stays unclaimed (site home)."
          },
          {
            "/": "/pages/index/index",
            "?": {
              "scene": "?*"
            },
            "comment": "mp-nav r3 (16). MP home QR scene (tp./ac./sh./tm./th. forms, InboundLinkCatalogPages). Same reader as /door."
          },
          {
            "/": "/badge",
            "comment": "NativeNavigationContract. Optional name, sub, img, style, rarity."
          },
          {
            "/": "/merchant/team",
            "comment": "NativeEntryLinkPolicy. Requires a single invite query item."
          },
          {
            "/": "/merchant/public-home/member/*",
            "comment": "One positive canonical integer. Any other segment is not a screen."
          },
          {
            "/": "/merchant/public-home/*",
            "comment": "One positive canonical integer. The member path above is the other handled shape."
          },
          {
            "/": "/catalog"
          },
          {
            "/": "/catalog/list"
          },
          {
            "/": "/catalog/filters"
          },
          {
            "/": "/catalog/info"
          },
          {
            "/": "/pages/activity/detail/index",
            "comment": "NativeContentTarget.activity. Requires one positive id."
          },
          {
            "/": "/pages/club/detail/index",
            "comment": "NativeContentTarget.club. Requires one positive id."
          },
          {
            "/": "/pages/topic/index/index",
            "comment": "NativeContentTarget.topic. Requires one positive id."
          },
          {
            "/": "/pages/templatedetail/templatedetail",
            "comment": "NativeContentTarget.template. Requires one positive id."
          },
          {
            "/": "/pages/square/detail/index",
            "comment": "NativeContentTarget.post. Requires one positive id."
          },
          {
            "/": "/subpackageRoam/poi-detail/index",
            "comment": "NativeContentTarget.poi. Requires one positive poiId (MP spelling) or id."
          },
          {
            "/": "/subpackageRoam/session/index",
            "comment": "NativeContentTarget.roamSession. Requires one positive id."
          },
          {
            "/": "/pages/activity/list/index",
            "comment": "MP share card (activity/list index.js:365). MiniProgramPageLink."
          },
          {
            "/": "/pages/userinfo/userinfo",
            "comment": "MP profile share (cy/profile index.js:2429): userId, optional tab."
          },
          {
            "/": "/pages/templatedetail/topic-detail/index",
            "comment": "MP share (topic-detail index.js:317). Requires id."
          },
          {
            "/": "/subpackageRoam/official-route/index",
            "comment": "MP timeline share of an official route. Requires id."
          },
          {
            "/": "/pages/play/index",
            "comment": "MP circle invite (play/circle index.js:500-505 share, forwarded to play/index?topicId=&inviteCode=). Requires topicId."
          },
          {
            "/": "/pages/activity/official-detail/index",
            "comment": "MP share (official-detail index.js:651 onShareAppMessage). Requires id."
          },
          {
            "/": "/subpackageA/pages/infomationdetail/infomationdetail",
            "comment": "MP share (infomationdetail.js:161). Requires id."
          },
          {
            "/": "/subpackageA/pages/video-bounty/index"
          },
          {
            "/": "/subpackageMember/market/passes/index"
          },
          {
            "/": "/subpackageMember/market/pass/index"
          },
          {
            "/": "/subpackageMember/market/gift/index"
          },
          {
            "/": "/subpackageMember/market/membership/index"
          },
          {
            "/": "/subpackageMember/market/library/index"
          },
          {
            "/": "/subpackagePass/reveal/index"
          },
          {
            "/": "/subpackageJourney/pages/landing/index"
          },
          {
            "/": "/subpackageJourney/pages/seats/index"
          },
          {
            "/": "/subpackageJourney/pages/promo/index"
          },
          {
            "/": "/subpackageJourney/pages/report/index"
          },
          {
            "/": "/subpackageJourney/pages/settle/index"
          }
        ]
      }
    ]
  }
}
```

Check it the way Apple fetches it:

```sh
curl -sSI https://www.chengyinhub.com/.well-known/apple-app-site-association   # 200, application/json, no Location
curl -sS  https://app-site-association.cdn-apple.com/a/v1/www.chengyinhub.com   # Apple's CDN copy (can lag ~24 h)
```

## 2. Enable the capability (owner, developer.apple.com)

Identifiers → `com.chengyinhub.chengyinApp` → enable **Associated Domains**, then regenerate the provisioning profiles
(automatic signing does this on the next archive).

## 3. Turn it on in the app (release lane)

`Config/Base.xcconfig`: `QUESTIFY_ASSOCIATED_DOMAINS = YES`, then archive. Verify on a device: long-press a
`https://www.chengyinhub.com/pages/topic/index/index?id=<real id>` link in Notes → "Open in 城瘾" → topic detail.
Developer builds can use `applinks:www.chengyinhub.com?mode=developer` with Settings → Developer → Associated Domains
Development to skip the CDN.

## When paths change

Add a component here **and** in `docs/release/aasa.json` / `aasa-template.json` whenever the app starts routing a new
path (`AppUniversalLinkRouter`, `PublicContentShareLink`). A path that is listed but not routed opens the app (on home, via
`appLinkRouter.fallback`) instead of the web page, so do not list paths ahead of the app.
