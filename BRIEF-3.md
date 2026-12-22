# ui-1 lanes, third set: settings, account and one form fix

Read `BRIEF.md` first: its steps and rules apply here too. Changes for this set:
- The design is `ui1-settings/index.html` on this branch (`design/ui1-1222`). `u10-axdock` and `st-account-delete` have no new design: they change behaviour on existing screens.
- Do NOT commit `proto/dist`. It is rebuilt once at the end.
- Native branches here are `ui/st-<lane>` (from `origin/ui/preview-1220`), prototype branches `proto/ui1-<lane>`. Titles start with `[WIP]`, and the PR body says `WIP`, so nobody merges it before review.
- The server side of every lane is an open draft in the backend repo, not live and not on TEST. The contract is written below. Build against it, keep every feature behind its server switch or an "answer not found" check, and hide the entry when the server does not have it. Never show an error for a feature the server does not offer.
- Before writing code, look for a tested client in `Core/` and the older native version in `App/`. Reuse the `Core` client. Many routes already exist there and are blocked by an allowlist (`Core/ChinaReviewedRouteCapability.swift`): that file is guarded, so list the exact lines under "Needs a decision" unless the lane below says otherwise.
- Only the lane `st-update` edits the settings root page. All others open from a page id that `st-update` links to: `signed-in-devices`, `support-requests`, `my-data-copy`, `consent-record`.
- Confirmations are system confirmation dialogs. Lists are native. Red only for errors.

## u10-axdock: nobody can sign in at the largest text size (QA-315, P1)

You are a U10 lane: you MAY edit `CheinUI/Sources/CheinDesign`, but only `CheinFormKit.swift`. Branch `ui/u10-axdock-1222`, native only.

- Fault, seen on a simulator at accessibility-extra-extra-extra-large: on the sign-in form the phone field is hidden behind 获取验证码 and the form does not scroll to it. `CheinFormDockModifier` (near line 1136) pins the whole bottom dock with `safeAreaInset(edge: .bottom)`. At accessibility sizes the button, the Apple button and the legal line fill most of the screen.
- Fix: when `dynamicTypeSize.isAccessibilitySize`, keep only the main button pinned and move everything else into the scrolling content, in the same reading order. If even one button leaves too little room (small phone, keyboard up), the whole dock scrolls. Below accessibility sizes nothing may change.
- The dock is used in about 16 places. List every one in the PR and say what happens there at accessibility sizes. Keep the call sites unchanged if you can.
- Fixed means: phone, code and 登录 can all be reached and seen at that size, also with the keyboard up. The focused field scrolls into view.
- Add tests for the rule that decides what is pinned, as a plain function.

## st-account-delete: an account with only Apple or WeChat sign-in can be deleted (App Store requirement)

Native only, branch `ui/st-account-delete`. The delete page exists: `App/DeregistrationAppleReauthSection.swift`, `App/CheinDataL15SettingsLive.swift`, `App/AccountComplianceContractGlue.swift` and the page in `CheinUI/Sources`. Change what is missing, do not redraw it.

- Today the app sends no nonce, and `AccountComplianceContractGlue.acceptsApply` lets only `requestId` + `smscode` through, so an Apple request never leaves the phone.
- `POST /api/login/apple/nonce` returns a one-time `rawNonce`. Set `request.nonce = sha256hex(rawNonce)` on a fresh Apple request on the delete page. PR #488 (`crit/apple-nonce`, based on another branch) already has this helper for sign-in: port only what you need and say so. Never log the nonce, the token or the code.
- `POST /api/user/deregister/precheck` returns `verificationMethod`: `SMS`, `WECHAT` (mini-program code, the app cannot do it), `WECHAT_APP` (new), `APPLE`, `UNAVAILABLE`. A list `availableMethods` is coming, and `apply` then takes an optional `method`. Read the list when it is there; otherwise use the single value. Offer only what this phone can do, in the server's order.
- `POST /api/user/deregister/apply`, form fields: always `requestId` (64 characters at most); `SMS` → `smscode`; `WECHAT_APP` → `wxcode` from the WeChat app sign-in the login page already uses; `APPLE` → `identityToken` + `rawNonce`, plus `authorizationCode` when Apple gives one. `acceptsApply` must accept exactly these sets and nothing else; add a test for each set and for a mixed one that is refused.
- On any `DEREGISTER_APPLE_*` error: new nonce, new Apple request, new `requestId`. `DEREGISTER_APPLE_WRONG_ACCOUNT` gets its own text (this Apple ID does not belong to this account). `DEREGISTER_WECHAT_APP_FAILED`: ask again.
- If no offered method works on this phone, say in one line where the account can be deleted (the mini-program) or offer support. Never leave a dead button.
- Do not change the cooling-off time or any legal text.

## st-privacy: phones A1 and A4

Page 隐私与定位 (keep its order and rows, icons become black and white) gets the group 你的数据, and a new page `consent-record`.

- 使用数据 switch: `POST /api/privacy/analytics/state` (no body) and `/api/privacy/analytics/set` with `{"enabled": true|false}`. Answer: `enabled`, `changedAt` (may be null), `source` (`DEFAULT` or `MEMBER`). Errors: `ANALYTICS_LOGIN_REQUIRED`, `ANALYTICS_ENABLED_REQUIRED`, `ANALYTICS_PREFERENCE_UNAVAILABLE` (try again). At most 20 changes a minute.
- When it is off, the app stops sending usage events at once and drops the waiting ones. A signed-out person's choice is kept on the phone; right after sign-in it is sent with `/set` before any waiting event. When a change fails, the switch goes back and offers a retry. On sign-out or account change, do not carry one member's choice over to the next.
- Find the one place that sends usage events and put the check there. Say in the PR where it is, and whether anything bypasses it.
- 我同意过的: `GET /api/compliance/usage-records?beforeId=` and `/api/compliance/usage-records/request?requestId=`. When the feature is off the server answers 403: hide the row. Group by month, load more while scrolling. A row opens the original text only when `document.availability` is `SOURCE_AVAILABLE`; otherwise it says 原文未保存 and does not react to a tap.
- 我的资料副本 opens `my-data-copy` (another lane). Hide that row while `/api/config/features` does not say `personalDataCopy: true`.

## st-devices: phone B1, page `signed-in-devices`

- `POST /api/session/devices/list` (no body) → `devices[]`, this phone first: `deviceId`, `deviceName`, `clientType` (`APP`, `MINI_PROGRAM`, `UNKNOWN`), `system`, `signedInAt`, `lastActiveAt` (to the hour), `current`. Name, system and signedInAt can be null.
- `POST /api/session/devices/revoke` with `{"deviceId": "…"}` → `revoked` = 1. `POST /api/session/devices/revoke-others` (no body) → `revoked` = how many.
- Errors: `SESSION_DEVICE_NOT_FOUND` → read the list again. `SESSION_DEVICE_IS_CURRENT` → cannot happen from this page. `SESSION_DEVICES_RATE_LIMITED` (code 429) → one short line. Limits: 30 lists and 10 sign-outs a minute.
- Several mini-program sessions become one row with a count; its 退出 signs out each of them, one after the other, and stops at the first error with an honest text (how many are left).
- There is no location: do not add one. Times: hours, 昨天, then the date. Unknown name: 未知设备.
- At every sign-in (SMS, Apple, WeChat) send two optional fields: `deviceName` = the model's market name such as `iPhone 17` (40 characters at most; map the hardware id, unknown → `iPhone`), never the name the person gave the phone; `systemVersion` = digits and dots only. Check that the sign-in form allowlist lets them through, and that an older server that ignores them still works.
- The drawn phone at the top is decoration for VoiceOver; the text next to it is read as one element.

## st-support: phones C1 and C2, page `support-requests`

- `POST /api/support/tickets/list` with `{cursor}` and `/api/support/tickets/detail` with `{ticket_no, cursor, event_cursor}`. Switch `supportTickets`: when off, the server answers 409 and the entry is hidden.
- States: `OPEN` 已提交, `PENDING_MEMBER` 等你补充, `PENDING_AGENT` 处理中, `RESOLVED` 已解决, `CLOSED` 已关闭, `REOPENED` 重新打开. The first three and 重新打开 have a white label, finished ones a grey one.
- Read-only. The server has no staff answers, so show only the member's own text and events that happened. No empty chat, no promised answer time.
- Ticket numbers now start with `CK`. `SupportTicketReadRoute.validNumber` accepts only `CS`: accept both and add tests. Tapping the number copies it, with a light haptic and a spoken confirmation.
- Allowlist: branch `ui/games-report-route-1222` adds `supportTicketOwnerGrant` in `Core/ChinaReviewedRouteCapability.swift` for sending a ticket. Start from that branch if it is not on `ui/preview-1220` yet, and add `tickets/list` and `tickets/detail` to that same set. Also remove `/api/support/tickets/` from `backendAbsentGrantPaths`. Do not make a second entry.
- 写新的反馈 opens the existing feedback form. After sending, the new request is on top of the list.
- If an older native ticket screen exists in `App/`, reuse its client and tests.

## st-update: phone D1, and the settings rows (phone D2)

- Update needed: when the server answers HTTP 426 (or the matching business code, look at how `Core` maps errors), a full-screen cover appears over the whole app. It has no close button and one action, 去 App Store 更新, which opens the app's store page (use the existing store link; if there is none, list it under "Needs a decision"). Never in the middle of a running walk: keep the walk and its track on the phone and show the cover when the player leaves the play screen.
- It disappears by itself once a request succeeds again. It must not appear for any other error. One request in flight is enough to trigger it, and it is shown once, not stacked.
- Settings root: add 登录的设备 (with the number of devices when known) under 隐私与消息 and 客服记录 under 投诉建议. Both only when signed in and when the server offers the feature. Change nothing else on that page.

## st-data-copy: phones A2 and A3, page `my-data-copy`

- Switch `personalDataCopy` in `/api/config/features`. Off: no entry.
- `POST /api/privacy/data-copy/request` with `{"requestId": "<8-64 of A-Z a-z 0-9 _ ->", "smscode": "…"}`. The proof is the same as for deleting the account (see `st-account-delete`): the same methods, the same form fields (`smscode`, `wxcode`, or `identityToken` + `rawNonce`), the same order, and an `availableMethods` list that the server is about to add. A member with a phone number must use the SMS code. Build the confirmation so that both pages can share it, and keep the app's transport allowlist to exactly these field sets. Hide the row while the member has neither a phone number nor a method the server lists and this phone can do. The same `requestId` again returns the same answer (use it after a lost answer). At most 3 requests in 30 days.
- `POST /api/privacy/data-copy/status` (no body) → the latest request or null. Fields: `requestNo`, `state` (`READY`, `EXPIRED`, `USED_UP`), `requestedAt`, `expiresAt`, `maxDownloads`, `downloadCount`, `downloadsLeft`.
- The copy is ready at once: there is no waiting step, so do not show one.
- `POST /api/privacy/data-copy/download` with `{"requestNo": "…"}` streams a JSON file. A failure is a normal JSON answer with `code` and `errorCode`; the file has `format` at the top level instead. Check that before saving, and check `complete`: false means the file is cut off, and the page must say so. Stream to a temporary protected file, hand it to the system share sheet, delete it when the sheet closes, at sign-out and at the next launch. Never put it in a cache or a log.
- Errors: `DATA_COPY_FEATURE_OFF`, `DATA_COPY_LOGIN_REQUIRED`, `DATA_COPY_REQUEST_ID_INVALID`, `DATA_COPY_PROOF_SMS_FAILED`, `DATA_COPY_PROOF_WECHAT_FAILED`, `DATA_COPY_REQUEST_LIMIT`, `DATA_COPY_NOT_FOUND`, `DATA_COPY_EXPIRED`, `DATA_COPY_DOWNLOAD_LIMIT`, `DATA_COPY_TOO_LARGE` (support has to help). Each gets one short line and the action that helps.
- The list of contents on A2 is what the first server version holds. Recorded walks are not in it yet: do not add them.
