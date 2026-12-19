# Native v4 · lane **me** — settings / orders / invoices / minors (12-19)

Brief: `handoff/NATIVE-V4-BRIEFS.md` (lane `me`). Branch `native/v4-me` from `origin/native/v4-1219`; draft PR into `native/v4-1219`.
Design source: `origin/proto/integrated-1218` — `proto/pages/member/{settings,zz-1219c-minor}.js`, `proto/pages/ticketing-b/{orders,invoice}.js`,
report §「owner-1219c」 C-6. Mini-program: `XXsocietyee/chengyin` master `8026a0c9` (read-only).

## Gate

`CheinFeature.v4Review1219` (new, `CheinUI/Sources/CheinRoute/CheinFeature.swift`): **ON in Debug, OFF in Release**. Every new page,
row and state below is behind it; with the gate off the code paths are the pre-v4 ones (Release unchanged).
Other v4 lanes add the same file — if the merge conflicts, keep one copy (the content is identical in intent: one static Bool, `#if DEBUG`).

## Pages / states built

| Prototype page (id) | Native | States |
|---|---|---|
| `settings` (设置) | `L15Account/SettingsScreen.swift` | Row order per prototype/MP: 个人资料 · 成为俱乐部主理人 · 成为商家 · 城瘾玩法 · 我的收藏 … 隐私与定位 · 营销消息与优惠券 · 帖文处置与申诉 … 我的申诉 · **未成年模式** (new, sub 出生日期、监护授权) · 我的举报 · **我的发票** (was 发票) · 用户服务协议 · 账号注销 · 关于 · 退出账号. **Guest** (`signed-out`): account rows show **登录后查看** and open 登录 (MP `settingsAuthRequired`). |
| `age-gate` (确认年龄, new) | `L15Account/MinorScreens.swift` `AgeGateScreen` | `normal` (inline date wheel + live age line), `adult`, `minor` (what the guardian authorises, 3 steps, 我已拿到邀请码 / 请监护人授权 (B menu) / 先逛逛), `unknown` (≠ adult: browse + checkout ok, birth date before sign-up), `submitting`, `error`. Shown after sign-in (preview login → 我的 → age-gate). |
| `minor-mode` (未成年模式, new) | `MinorModeScreen` | `normal` (18+, 未开启), `minor` (授权中 · 生效), `minor-none` (报名前需要 · 输入邀请码), `unknown` (不按成年人处理), `loading`; 监护人 group (我是监护人 / 我授权的孩子 n); 规则 card incl. **下单付款不需要监护授权** and auto-end on the 18th birthday. |
| `guardian-auth` (监护授权, new) | `GuardianAuthScreen` | `guardian` (child name, required birth date — 生成邀请码 disabled at 18+, relation chips 父母 / 其他监护人), `guardian-code` (6-char code, 24 h single use, 发给孩子 B menu, 重新生成), `guardian-active` (record + 撤销授权 → **A alert** 撤销监护授权？), `child-enter`, `code-invalid`, `child-confirm` (guardian masked, birth date, scope 姓名 + 手机号; 不是我的监护人 → **A alert**), `child-active`, `revoked`, `loading`, `signed-out`. |
| `order-detail` 发票 block | `L13Orders/OrderDetailView.swift` | 开票状态 **未申请 / 开具中 / 已开具 / 退款核对中 / 暂不可申请** (MP `invoiceRow`); 发票号 when issued; 申请开票 › when not applied; 发票申请 › 查看申请 while issuing / issued; paused + blocked keep the status row only. New sample states `invoice-ing`, `invoice-blocked`. Timeline (订单进度) unchanged — already native. |
| `ticket-detail` 入场码 | `L13Orders/TicketViews.swift` | Sample code now cycles every **60 s** in the review build (was 30 s); live codes count down the server's own lifetime (`api/verify/dyncode/issue`), unchanged. |
| 我的发票 (`invoice-list/apply/detail/titles/title-edit`) | `L14Wallet` (already native) | Checked against the prototype: filters + filter-empty, 抬头 个人 / 单位 (company name + tax ID), 撤回 (A alert), 驳回原因, unknown-result guard 「确认前请勿重复提交」 are all present; no change needed. |

Pop-ups: A = system alert through the lane deck (`CheinAlertHost`), B = deck menu (confirmationDialog-style). One NavigationStack
per presentation (pages are pushed on the existing `CheinLaneStack`); `check_no_nested_navigation_stack.py` passes. White primary buttons
(`CheinButton` primary). Haptics only, no sounds. zh + en for every string.

## Endpoints used

- **Order invoice status** (live): `ProfileOrder.invoiceStatus / invoiceNo / invoiceApplicationId` from the existing order read
  (`registration/info`, Core `ProfileOrder.invoiceState`) → `L13OrderFacts.invoice` (`App/CheinDataL13OrdersLive.swift`). No new request.
- **Minors** — provider protocol `L15MinorData` (`L15Account/L15MinorData.swift`) is shaped 1:1 to the backend's
  `ApiMinorGuardianController` (`/api/minor/status`, `/guardian/list`, `/guardian/invite`, `/guardian/accept`, `/guardian/revoke`, all POST).
  **No live provider is registered yet**: the controller answers `MINOR_FEATURE_OFF` while `feature.flag.minorMode` is off (its default),
  the endpoints are not on the app's reviewed endpoint allowlist, and Core has no reader for them. Debug renders the prototype sample
  (footnote 「Debug 审阅示例数据」); Release never lists the pages.

## Missing endpoints / fields

| Method · path | Fields | Page |
|---|---|---|
| `POST /api/user/update` (or a new `/api/minor/birthday`) | `birthday` (yyyy-MM-dd) — `UmsMemberUpdateDTO` has no birthday, so nothing can write `ums_member.birthday` | age-gate 确认, minor-mode 改出生日期. Live builds show 「出生日期暂时不能在 App 里保存」 instead of faking a save. |
| `POST /api/minor/status` | add `birthday` (own, for the wheel) | age-gate, minor-mode |
| `POST /api/minor/guardian/peek` (new, read-only) | by `inviteToken`: guardian masked name + phone, relation, purpose, expiresAt | guardian-auth `child-confirm` (the prototype shows who the guardian is *before* accepting; today `accept` is the only call, so live shows the code only) |
| `POST /api/minor/guardian/list` | add masked counterpart (child nickname / guardian 王** + 138****0000) | guardian-active / child-active record |
| `POST /api/minor/guardian/invite` | child name + birth date are collected by the prototype form but **not accepted** by the endpoint (ward is bound at accept) — kept on screen only, never sent | guardian-auth `guardian` |
| Order read | a `invoiceStatus` value for 暂不可申请 (MP derives it from `/api/invoice/orders/eligible` when the status is absent) | order-detail 发票 block (live shows the four server statuses only) |

## Open questions (owner)

1. **Backend rules contradict the prototype.** `AgeBand` / `GuardianPurpose`: `PURCHASE` (报名/支付) needs guardian authorisation for
   8–15 and UNKNOWN is "never treated as adult **for payment**"; the prototype and brief say **checkout needs no guardian authorisation**.
   Under-8s cannot register at all server-side. Which wins? (Also the service agreement §十 「暂不面向未成年人」 — see report C open question 1.)
2. Invite lifetime: prototype 24 h single use; server `validDays` 1–365 is the *authorisation* length, invite expiry is server-set.
3. Purpose: the prototype authorises 姓名 + 手机号 for sign-up; server purposes are PURCHASE / INFO_PROCESS / SOLO_DAYTIME_PLAY (separate consents). Which purpose(s) should 生成邀请码 request?
4. Age gate placement: after every first sign-in (prototype) vs. before the first sign-up only. The live sign-in host (App) is not hooked yet; only the preview login opens the gate.
5. Settings: the MP list has no 参与人信息 / 邀请与收益 under the same group, no 我的举报, and shows 发票 only when `userInvoice` is on — native keeps its existing rows; confirm.

## Mini-program issues found

- `scene-member-order-detail` derives 暂不可申请 from the eligible-orders list only when `invoiceStatus` is absent — an order whose
  status is `NONE` but whose issuer is not activated shows 未申请 + 去申请, then fails on the apply page. (Not edited.)

## Checks

- `python3 Tests/ContractChecks/check_no_nested_navigation_stack.py` — ok.
- Contract ratchet run locally before and after (see PR).
- Swift: no toolchain in the cloud lane; `cheinui-compile` is dispatched on `native/v4-me` (its PR trigger only covers `native/launch-*`).
