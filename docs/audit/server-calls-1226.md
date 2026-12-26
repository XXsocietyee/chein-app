# App ↔ server fit audit, 2026-12-26

Read-only check of every server call the iPhone app can make, matched against the server code.

- App: `ui/batch-1222-b32` at `915faa21f8a1f10d139b1ccd22d7ddc74d08c8b8`
- Server: `master` at `58136441b6a28c0437c4f24fb12252725851df17`

Status: IN PROGRESS. Done so far: sign-in and account.

Severity: P1 = page or flow cannot be used, or data is lost.
P2 = wrong or missing content. P3 = small.

App paths are under the app repo. Server files are under `chengyinhub-admin/src/main/java/com/chengyinhub/web/controller/`
unless a longer path is given (services: `chengyinhub-system/src/main/java/`).

## 1. Findings (worst first)

| # | Sev | Page | What the user sees | App file:line | Server file:line | Fix in | Suggestion |
|---|---|---|---|---|---|---|---|
| 1 | P3 | Sign-up sheet, points row | Always "0 points available"; a ticket that refuses points says "no points" instead | Core/Account.swift:22; App/RegistrationSheetView.swift:1760 | ApiLoginController.java:394 (userInfoView has no `point`) | APP | Read the balance from POST /api/user/info, or server adds `point` to userInfo |
| 2 | P3 | Sign in with Apple, first time | New account always named 城瘾用户; Apple name sent by the app is dropped | Core/AuthChannelService.swift:297 | ApiLoginController.java:974, :1030 | SERVER | Accept givenName/familyName (max 30 chars) for a new account |
| 3 | P3 | WeChat sign-in | "Mini-program account linked" note never shows | Core/WeChatAppAuth.swift:117 | ApiLoginController.java:795-896 (no `linkedMiniProgram`) | SERVER | Send `linkedMiniProgram: true` when matched by unionid/openid |
| 4 | P3 | Set password, send code | "Too soon" / "daily limit" never shown, only "code not sent" | Core/PasswordSignIn.swift:251 | PasswordSignInService.java:121 | SERVER | Pass through the SMS service errorCode |
| 5 | P3 | Settings, signed-in devices | Row hidden although server serves list/revoke/revoke-others | App/CheinDataSignedInDevicesLive.swift:53; Core/SessionDevicesClient.swift:61 | ApiSessionDeviceController.java:34, :41, :53 | APP | Admit the three paths in the reviewed grant (shapes already match) |
| 6 | P3 | Settings, agreement / privacy text | Shows bundled text; server document never read | Core/SettingsIdentityApplications.swift:313 | ApiAgreementController.java:38 | APP | Admit GET /api/agreement/get, fall back to bundled text |

## 2. Findings behind closed switches

**Sign-in and account**

- Phone link (`accountLink`) and password sign-in (`passwordSignIn`) are off by default on the server (ApiLoginController.java:134; PasswordSignInService.java:42). Paths and fields match. The app reads `reviewOpen` (Core/AccountPhoneLink.swift:217), which the server never sends; no visible effect today.
- Game problem report: no live sender in release (App/CheinDataL19ReportLive.swift:78). Form fields match ApiSupportController.java:32.

## 3. For the QA audit

- None noted.

## 4. Areas checked

- **Sign-in and account**: 33 calls (phone/SMS, Apple, WeChat, password, userInfo, logout, user/info, phone link, deregistration, consents, usage records, agreement, devices, push token, support tickets). Not checked: support ticket answer fields (server switch off); US +1 phone flag; /api/login/code (mini-program only). Push token register/revoke has no server route, but the app refuses it itself (Core/DevicePushTokenUpload.swift:17); not a finding.
