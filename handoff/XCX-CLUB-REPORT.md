# XCX-CLUB report

Branch `proto/xcx-g7`. Twenty-one page commits, `5258852a2` through `89eced56c`. Not pushed.

The capture folder `proto/refs/xcx/` has no `INDEX.md` and no club shots. The only files there are staged, uncommitted `roam__passport.jpg` and `roam__start.jpg`. They are not part of this lane.

Each page was rebuilt from `/Users/fanning/chengyin-promo/chengyinhub-xcx` `pages/club/*` (wxml, wxss, js, and `components/cy/*`). Where an older jpg exists under `proto/refs/`, the page `refs` field names it. Those jpgs were not opened beside the simulator for the visual pass. The visual pass is the Lane2 simulator (`2337B386-AC5F-4417-B8B8-012A8DB888BD`) against `http://127.0.0.1:8767/index.html?phone&tour=PAGE:STATE`. Shots are `/tmp/xcx-club-*.png` and are not in git.

Merchant light pages use the mini-program black primary pill (`#000` / `#fff`). A white pill disappears on `#F3F4F4`. Player dark pages keep the white pill.

Left as they were: `club-mine` (route `talent/list`), `club-transfer`, `club-ai-plan`, team pages, and the dead `club-join-requests` registration in `proto/pages/clubs-a/ops.js`. The live join-requests page is `proto/pages/clubs-a/zz-club3.js`. `club-members` is the detail settings surface, not its own mini-program page.

Shared gaps on every page below:

- Toast host, loading mask, and modal host from the mini-program are not drawn.
- `cy-empty` / `cy-error` / `cy-state-shell` illustrations are text, bars, and buttons. A warn glyph is used only where a page note says so.
- Dialogs the mini-program puts in `cy-modal` are `P.openDialog` or an in-screen absolute sheet.
- A state with no line under "Simulator" was not photographed. It is still reachable from the review panel.

## club-detail

- Route: `/pages/club/detail/index`. Commit `5258852a2`. File `proto/pages/clubs-a/detail.js`.
- Screenshots: none in `proto/refs`. Simulator: `/tmp/xcx-club-detail-guest.png`, `guest2`, `member`, `admin`, `owner`.
- States: `normal`, `guest`, `guest-review`, `pending`, `rejected`, `member-nopost`, `owner`, `admin`, `loading`, `error`, `signed-out`, `gone`, `posts-empty`, `posts-error`, `events-empty`, `offline`, `manage-loading`, `manage-empty`, `manage-error`, `manage-offline`, `admin-removed`, `admin-scan`, `admin-code`, `admin-checkin`, `admin-activities`, `admin-events`, `admin-roles`, `owner-publish`, `owner-review`, `owner-sale-review`, `owner-run`, `owner-pending`, `owner-accepted`, `owner-recruit`, `owner-price`, `owner-contract`, `owner-coop`, `owner-execution`, `owner-loading`, `owner-error`.
- Simulator covered: `guest`, `member`, `admin`, `owner`. `normal` uses the same member home as `member` (the default role is member) and was not shot under its own name.
- Gaps: `guest-review`, `pending`, `rejected`, `member-nopost`, `loading`, `error`, `signed-out`, `gone`, `posts-empty`, `posts-error`, `events-empty`, `offline`, `manage-loading`, `manage-empty`, `manage-error`, `manage-offline`, `admin-removed`, `admin-scan`, `admin-code`, `admin-checkin`, `admin-activities`, `admin-events`, `admin-roles`, `owner-publish`, `owner-review`, `owner-sale-review`, `owner-run`, `owner-pending`, `owner-accepted`, `owner-recruit`, `owner-price`, `owner-contract`, `owner-coop`, `owner-execution`, `owner-loading`, `owner-error`.

## club-workbench

- Route: `/pages/club/workbench/index`. Commit `64d129f4b`. File `proto/pages/clubs-b/club-ops.js`. The page is the mini-program redirect shell, not a dashboard.
- Screenshots: none on disk. Simulator: `/tmp/xcx-club-workbench-loading.png`, `workbench-error`, `workbench-after`.
- States: `normal`, `loading`, `error`.
- Simulator covered: the loading skeleton, `error`, and the redirect landing (`workbench-after` opens `club-detail` as owner). `normal` and `loading` render the same skeleton, then redirect after 900ms.
- Gaps: none. The shell does not draw a destination page of its own.

## club-event-ops and club-director

- Route: `/pages/club/event-ops/index` for both ids. Commit `c389356e3`. File `proto/pages/clubs-b/club-ops2.js`. `club-director` is the same page object. Title is 活动运营.
- Screenshots: none on disk. Simulator: `/tmp/xcx-club-event-ops.png`, `event-ops-scroll`, `director`.
- States: `normal`, `hub`, `editing`, `cancelled`, `cancel-failed`, `cancel-readback`, `roster-error`, `series-error`, `topics-error`, `empty`, `loading`, `error`, `network-error`, `offline`, `no-permission`, `missing-param`.
- Simulator covered: `normal` (top and scrolled). `club-director` is the same screen.
- Gaps: `hub`, `editing`, `cancelled`, `cancel-failed`, `cancel-readback`, `roster-error`, `series-error`, `topics-error`, `empty`, `loading`, `error`, `network-error`, `offline`, `no-permission`, `missing-param`.

## club-customers

- Route: `/pages/club/customers/index`. Commit `cfbc988f6`. File `proto/pages/clubs-b/club-ops.js`.
- Screenshots: none on disk. Simulator: `/tmp/xcx-club-customers.png`, `customers-empty`, `customers-noperm`.
- States: `normal`, `loading`, `empty`, `no-match`, `error`, `network-error`, `no-permission`, `missing-param`.
- Simulator covered: `normal`, `empty`, `no-permission`.
- Gaps: `loading`, `no-match`, `error`, `network-error`, `missing-param`.

## club-customer-detail

- Route: `/pages/club/customer-detail/index`. Commit `8047ff208`. File `proto/pages/clubs-b/club-ops.js`.
- Screenshots: none on disk. Simulator: `/tmp/xcx-club-customer-detail.png`, `customer-detail-tags`.
- States: `normal`, `no-amount`, `callable`, `readonly`, `no-records`, `editing`, `save-failed`, `save-unconfirmed`, `loading`, `no-permission`, `refused`, `error`, `network-error`.
- Simulator covered: `normal`, plus a tags viewport of the same page.
- Gaps: `no-amount`, `callable`, `readonly`, `no-records`, `editing`, `save-failed`, `save-unconfirmed`, `loading`, `no-permission`, `refused`, `error`, `network-error`.

## club-roles

- Route: `/pages/club/roles/index`. Commit `373cfc30d`. File `proto/pages/clubs-a/ops.js`.
- Screenshots: none on disk. Simulator: `/tmp/xcx-club-roles.png` (`normal`).
- States: `normal`, `event-scope`, `empty`, `loading`, `error`, `network-error`, `no-permission`, `missing`.
- Gaps: every state except `normal`.

## club-join-requests

- Route: `/pages/club/join-requests/index`. Commit `b36cb25f4`. Live file `proto/pages/clubs-a/zz-club3.js`.
- Screenshots: none on disk. Simulator: `/tmp/xcx-club-join-requests.png` (`normal`).
- States: `normal`, `empty`, `loading`, `error`, `network-error`, `action-failed`, `stale`, `refreshing`, `missing-param`.
- Gaps: every state except `normal`.

## club-notify

- Route: `/pages/club/notify/index`. Commit `1dc35b174`. File `proto/pages/clubs-a/ops.js`.
- Screenshots: none on disk. Simulator: `/tmp/xcx-club-notify.png`, `notify-scroll` (`normal`, top and scrolled).
- States: `normal`, `event`, `event-locked`, `preview`, `preview-empty`, `preview-error`, `preview-loading`, `field-error`, `delivered`, `partial`, `processing`, `sending`, `refreshing`, `loading`, `missing-param`, `no-permission`, `error`, `network-error`.
- Gaps: every state except `normal`.

## club-governance

- Route: `/pages/club/governance/index`. Commit `83ef6ccf3`. File `proto/pages/clubs-b/club-ops2.js`.
- Screenshots: none on disk. Simulator: `/tmp/xcx-club-governance.png` (`normal`).
- States: `normal`, `admin`, `no-records`, `report`, `report-empty`, `appeal`, `appeal-none`, `appeal-unknown`, `empty`, `loading`, `error`, `network-error`, `no-permission`, `missing-param`.
- Gaps: every state except `normal`.

## club-checkin

- Route: `/pages/club/checkin-detail/index`. Commit `42eabf9d2`. File `proto/pages/clubs-b/club-ops.js`.
- Screenshots on disk, named in `refs`, not opened beside the simulator: `proto/refs/F60-club-checkin-verified.jpg` (`normal`), `F61-club-checkin-refunded.jpg` (`refunded`), `F62-club-checkin-denied.jpg` (`denied`). Simulator: `/tmp/xcx-club-checkin.png` (`normal`).
- States: `normal`, `pending`, `contacted`, `refunded`, `reviewed`, `masked`, `refunding`, `refund-failed`, `refund-unknown`, `loading`, `denied`, `missing`, `error`.
- Gaps: every state except `normal`. `refunded` and `denied` have reference jpgs that were not used in the visual pass.

## club-badges

- Route: `/pages/club/badges/index`. Commit `b3a5456bf`. File `proto/pages/clubs-a/ops.js`.
- Screenshots: none on disk. Simulator: `/tmp/xcx-club-badges.png` (`normal`).
- States: `normal`, `member`, `empty`, `member-empty`, `loading`, `missing-param`, `error`, `network-error`, `refreshing`, `refresh-error`, `submitted-unseen`, `granting`, `create-unknown`, `create-failed`, `members-loading`, `members-error`, `members-offline`, `members-empty`.
- Gaps: every state except `normal`.

## club-group-code

- Route: `/pages/club/group-code/index`. Commit `f01b7b119`. File `proto/pages/clubs-a/ops.js`.
- Screenshots on disk, named in `refs`, not opened beside the simulator: `proto/refs/C51-club-groupcode.jpg` (`normal`). Simulator: `/tmp/xcx-club-group-code.png` (`normal`), `group-code-ready` (`ready`).
- States: `normal`, `selecting`, `empty`, `invalid`, `no-permission`, `ready`, `loading`, `error`, `error-net`, `error-qr`, `error-fail`, `error-pick`, `error-load`, `error-none`.
- Gaps: `selecting`, `empty`, `invalid`, `no-permission`, `loading`, `error`, `error-net`, `error-qr`, `error-fail`, `error-pick`, `error-load`, `error-none`.

## club-topic-detail

- Route: `/pages/club/topic-detail/index`. Commit `e9d668d86`. File `proto/pages/clubs-b/club-topic.js`.
- Screenshots on disk, named in `refs`, not opened beside the simulator: `proto/refs/F56-club-topic-detail-running.jpg` (`normal`). Older `F17` is a director-era shot and was not the ground truth for this rebuild. Simulator: `/tmp/xcx-club-topic-detail.png` (`normal`, top of the page).
- States: `normal`, `reviewing`, `rejected`, `confirmed`, `preparing`, `preparing-hold`, `selfrun`, `ended`, `ended-empty`, `cancelled`, `nocover`, `loading`, `error`, `missing-param`, `no-session`, `multi`, `session-pick`, `director-loading`, `director-error`, `director-net`, `director-empty`, `director-unknown`, `director-storage`, `board-empty`, `stations-empty`, `generic`, `fallback`, `pay-blocked`, `end-confirm`, `end-topic`, `more`, `more-self`, `more-pricing`, `more-denied`, `more-error`, `merchants`, `merchants-empty`, `customers`, `customers-empty`, `customers-blocked`, `rules`, `ops-time`.
- Gaps: every state except `normal`. The tour scroll offset moves `.screen` only, so the inner `.ctd-scroll` was not scrolled in the shot. Director tool pills, 定向广播, 填写收尾原因, and generic-ops are not sheets. `selfrun` 去核销 does not open a scanner. Recap metric tiles are omitted. Leaderboard ranks 6 and 7 are samples. The date range uses a shared em dash. QA icons are shortened, and the white QA circles sit on the white page. The 承接审核 row is not included. Privacy and login gates, and the loading mask, are not drawn. `P.floorText` can bump a 22rpx caption to 12px.

## club-topic-story

- Route: `/pages/club/topic-story/index`. Commit `d900fc6b8`. File `proto/pages/clubs-b/club-topic.js`.
- Screenshots on disk, named in `refs`, not opened beside the simulator: `proto/refs/F57-club-topic-story-route.jpg` (`normal`). Simulator: `/tmp/xcx-club-topic-story.png` (`normal`).
- States: `normal`, `play`, `play-empty`, `empty`, `loading`, `error`, `error-net`, `missing-param`, `merchant`, `answer`, `answer-loading`, `answer-error`, `answer-net`, `answer-blank`.
- Gaps: every state except `normal`. `businessTime` `10:00-22:00`, walk minutes, and the answer body are samples. The address row does not open a map. Answer sheets stay on the dark play page. The merchant treatment is only state `merchant`. `cy-tag` mono is a simple outline. `play-empty` is chapter index 2. 看看模板 pushes `template-detail`.

## club-settlement

- Route: `/pages/club/settlement/index`. Commit `e5d33d7f0`. File `proto/pages/clubs-b/club-ops.js`.
- Screenshots on disk, named in `refs`, not opened beside the simulator: `proto/refs/F58-club-settlement-ready.jpg` (`normal`). Simulator: `/tmp/xcx-club-settlement.png` (`normal`, top viewport).
- States: `normal`, `admin`, `personal`, `zero`, `zero-none`, `unknown`, `empty`, `clubs`, `loading`, `error`, `network-error`, `missing-param`, `unverified`, `ledger-error`, `fe-error`, `funds-error`, `ranged`, `export-failed`, `withdraw`, `settle`.
- Gaps: every state except `normal`. Topic rows do not open `/pages/coop/settlement-detail`. Date pills do not open the system date picker. 联系客服 does not open WeChat. Ledger and funds rows are samples. Export uses `P.openDialog`. Mark-settled is an in-page white modal. Topic and session amounts keep the server's comma strings. Ledger, funds, and enroll amounts use `yuan()` with no thousands separator.

## club-enroll

- Route: `/pages/club/enroll/index`. Commit `cbd58314d`. File `proto/pages/clubs-a/ops.js`.
- Screenshots on disk, named in `refs`, not opened beside the simulator: `proto/refs/C48-club-enroll-content.jpg` (`normal`), `C49-club-enroll-empty.jpg` (`empty`), `C50-club-enroll-noperm.jpg` (`denied`). Simulator: `/tmp/xcx-club-enroll.png` (`open`).
- States: `normal`, `open`, `no-tickets`, `detail-loading`, `detail-error`, `detail-net`, `loading`, `perm-error`, `perm-net`, `denied`, `no-club`, `teams-error`, `teams-net`, `empty`, `refreshing`, `stale`, `stale-net`.
- Gaps: every state except `open`. `normal`, `empty`, and `denied` have reference jpgs that were not used in the visual pass. Empty art is not copied. The denied and no-club sheets approximate `cy-result-sheet` without the scallop. Dates, money, and names are samples. Check-in pushes `club-checkin` and does not open a scanner.

## club-payout

- Route: `/pages/club/payout-receiver/index`. Commit `92c2db2c9`. File `proto/pages/clubs-b/club-ops.js`.
- Screenshots on disk, named in `refs`, not opened beside the simulator: `proto/refs/F315-club-payout-receiver-missing-param.jpg` (`missing`). Simulator: `/tmp/xcx-club-payout.png` (`normal`, unbound card, black pill 同意并绑定).
- States: `normal`, `bound`, `bound-wait`, `paused`, `binding`, `bind-failed`, `login-failed`, `unbind`, `unbind-failed`, `loading`, `error`, `error-net`, `error-clubs`, `missing`, `no-club`.
- Gaps: every state except `normal`. `missing` has a reference jpg that was not used in the visual pass. Bind is `P.openDialog` plus a 900ms timer, not `wx.login` or `cy-modal`. The unbind sheet approximates `cy-danger-confirm` and confirms straight to unbound plus a toast. `canUnbind === false` on a bound account is not its own state. `bound-wait` is the payout-enabled-false case. Server error codes (身份不一致, 已绑定其他微信, and the rest) are not separate states. The three error subs and the two failure toasts cover that copy. The old footer and the invented 收款人 / 微信号 / 主体 rows are removed.

## club-apply

- Route: `/pages/club/apply/index`. Commit `fffdcf2cd`. File `proto/pages/clubs-a/forms.js`. Player dark.
- Screenshots on disk, named in `refs`, not opened beside the simulator: `proto/refs/C38-club-apply-init.jpg` (`normal`), `C39-club-apply-done.jpg` (`success`). Simulator: `/tmp/xcx-club-apply.png` (`normal` intro), `apply-step1` (`step1`).
- States: `normal`, `step1`, `step2`, `step3`, `step4`, `submitting`, `failed`, `success`, `done-loading`, `status-unconfirmed`, `loading`, `error`, `signed-out`, `merchant`, `merchant-inactive`.
- Gaps: `step2`, `step3`, `step4`, `submitting`, `failed`, `success`, `done-loading`, `status-unconfirmed`, `loading`, `error`, `signed-out`, `merchant`, `merchant-inactive`. `success` has `C39`, which was not used in the visual pass. The intro pill morph is not built. Upload failure is a text button, not the source mask. The sticky 下一步 covers the last field on the 874px phone. The hint 联系方式不对外展示 is below that fold. Intro min-height is a hardcoded 620px so the CTA clears the Safari bar. Cert samples and the 商家 name toast are interactions, not saved payloads. Gates are type plus buttons. Bootstrap auto-back is not timed.

## club-create

- Route: `/pages/club/create/index`. Commit `2f688ef08`. File `proto/pages/clubs-a/forms.js`. Merchant light.
- Screenshots on disk, named in `refs`, not opened beside the simulator: `proto/refs/C40-club-create-s1.jpg` (`normal` / `step1`), `C41-club-create-s2.jpg` (`step2`). Simulator: `/tmp/xcx-club-create.png` (`normal` intro, title 建一个俱乐部, black pill 开始创建, no hero), `create-step1` (`step1`).
- States: `normal`, `step1`, `step2`, `step3`, `step4`, `name-taken`, `submit-failed`, `success`, `review`, `loading`, `error`, `redirecting`, `signed-out`, `no-permission`, `limit`.
- Gaps: `step2`, `step3`, `step4`, `name-taken`, `submit-failed`, `success`, `review`, `loading`, `error`, `redirecting`, `signed-out`, `no-permission`, `limit`. `step2` has `C41`, which was not used in the visual pass. The intro morph is not built. Success and review have no green check. The invented hero and the subtitle 召集同好 are removed. City shortcut chips are removed. Tag icons are inverted opposite the source wxss so the black SVGs stay visible on the light chips: unselected dark, selected white. That rule in the mini-program was written for a dark page. The sixth type 其他 sits under the sticky 下一步. `redirecting` pushes `club-apply` after 900ms. Abandon confirm is `P.openDialog` with the source copy. Name-taken samples use the names already in the prototype.

## club-edit

- Route: `/pages/club/edit/index`. Commit `89eced56c`. File `proto/pages/clubs-a/forms.js`. The mini-program page is a deep-link shell around `cy-scene-club-edit`. The prototype is that full page. Merchant light.
- Screenshots: none on disk. Simulator: `/tmp/xcx-club-edit.png` (`normal`, top: 编辑资料, 俱乐部形象, 基础信息, disabled 保存修改).
- States: `normal`, `draft`, `save-failed`, `dissolve`, `admin`, `loading`, `error`, `offline`, `no-permission`, `missing-param`, `gate-login`, `gate-deny`.
- Gaps: every state except `normal`. 介绍, 定位, 会员经营配置, and 危险操作 are below the fold and were not scrolled. Avatar and cover chevrons are not drawn. The cover hint is hardcoded 已上传 because the sample assets exist. 活动倾向 shows `城市定向 +1`, with the full list on `data-raw` so the picker still applies. The member quota is a number input. The switch is the prototype `.toggle`, not `cy-switch`. Quota `4` and the locked line 公开加入 · 成员保留 4 个名额 are samples. Dissolution blockers and 暂时不能解散 stay on the existing sheet and `P.openDialog`. Dirty back uses `A.confirm`. `gate-deny` pops after 2 seconds. Keywords 城市探索、解谜 and style 轻松 match the source placeholder examples.

## Review tracker

`proto/pages/core/00-review-status.js` has one pending redesign line per page above, dated `12-17`, note `按小程序还原：<route>`. `club-director` and `club-event-ops` both point at `/pages/club/event-ops/index`. Entries outside this lane were not changed.
