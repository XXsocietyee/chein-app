# Native v4 lanes (12-19)

You are a cloud agent building NATIVE SwiftUI pages in XXsocietyee/chein-app for owner review (owner 12-19: "complete development of all pages so I can review them together"). Repos: chein-app (write), XXsocietyee/chengyin (read-only: backend + chengyinhub-xcx mini-program).

Base: create your branch FROM origin/native/v4-1219 (fetch first). Open a DRAFT PR into native/v4-1219 (not master), push after every commit. Never touch production, secrets, certs, user/location data; repo is public.

Design source of truth, in order: (1) the HTML prototype on origin/proto/integrated-1218 (proto/pages/..., see handoff/PROTO-INTEGRATED-1218-REPORT.md sections owner-1219, owner-1219b, owner-1219c for exactly what each page/state is) — copy its layout, states, words (zh) and English (L()) 1:1; (2) the mini-program's words where the prototype defers to it. Keep existing native architecture: CheinUI lanes (CheinUI/Sources/L*), CheinRoute, CheinData providers; App/ for live wiring. CheinDesign is frozen except additive kits. Pop-ups follow the A–F standard (handoff/LANE-POPUPS-TALL.md on proto/popups-tall; native = system presentations: A alert, B confirmationDialog, C .medium sheet, D .large sheet with large title + round × + pinned dock, E fullScreenCover, F push). One NavigationStack per presentation (use CheinLaneStack / CheinNavigationRoot; never nest a bound NavigationStack — Tests/ContractChecks/check_no_nested_navigation_stack.py must pass). White primary buttons. No UI sounds (haptics). No all-access passes. zh + en strings.

Gating: put every new page/state behind a new CheinFeature flag `v4Review1219` that is ON in Debug and OFF in Release, so the owner can review in the Debug simulator build while Release is unchanged.

Data: wire to real backend endpoints where they exist (search XXsocietyee/chengyin backend controllers and the mini-program's api calls for each feature). Where no endpoint exists, render the prototype's empty/unavailable state from a provider protocol with a Debug-only sample, and list the missing endpoint (method, path, fields, page) in your handoff file. Never invent server writes.

Mobbin references already chosen by the coordinator (use for native iOS behaviour/details where the prototype is silent):
- Team progress: Duolingo Friends Quest (per-member progress rows + nudge), Strava group challenge (group effort bar), AllTrails challenge (n/3 completed card).
- Team positions map: Instagram/Abode live-location map with bottom people list (map top, list sheet bottom, "3m ago · place" subtitles).
- Appeals/disputes: Cash App dispute details (status headline + dated vertical timeline + estimated update), Bumble report timeline, Zip refund steps.
- Invoices: Shangri-La Circle add invoice header (General/Special VAT 发票, company name + tax ID), Booking.com request invoice (track previous request row).
- Guardian consent: YouTube Family Center (members list, "invite a teen" → QR/code with expiry, pending invite row), Garmin child account (attention-required banner + permissions/legal list).
- Event check-in code: DICE / Eventbrite ticket QR card (name, when/where, live current time), Transit rotating ticket (large live clock under QR).

Checks before each push: the repo's Swift compile CI runs on your PR (cheinui-compile workflow) — keep it green; run python3 Tests/ContractChecks scripts you touch; contract ratchet must not exceed its current count. Write handoff/NATIVE-V4-<LANE>.md: pages/states built (with prototype page id), endpoints used, missing endpoints, open questions. Finish by printing the PR link.

Mini-program as reference (owner 12-19): the mini-program (XXsocietyee/chengyin chengyinhub-xcx) is essentially working. Whenever the app's behaviour, data shape or flow is unclear or broken, check how the mini-program does it (page js, api calls, request fields, state handling) and follow it. If you find the mini-program itself is wrong, do not edit it; note it in your handoff under "Mini-program issues found".

## Lanes

### team
LANE team (branch native/v4-team). Prototype pages: topic-detail 组队 section (team cards start time · 集合点, n/4, 还差 n 人, 查看本场全部队伍 ›) and 开局前准备 row+sheet with states prep-done/prep-night/prep-loading/prep-error/prep-refused/signed-out; my-teams status tabs 已通过/审核中/带队/未通过 + 本场招募 (已加入 · 进入队伍 / 可申请 · 申请加入); team-detail: members (队长/队员/我), 队伍进度 matrix node × member, 全队已完成 n / 8 个节点, rule 当前在岗 n 人每项需 m 人完成 (m = ceil(ratio × on-duty)), 本场队伍排名, 退出队伍 / 举报队伍 + grey note 退队不退款，退票请到订单. Native lanes: CheinUI/Sources/L10Teams, L17Topics. Handoff: handoff/NATIVE-V4-TEAM.md.

### play
LANE play (branch native/v4-play). Prototype pages: play-session 更多 pill + tools sheet in the mini-program order (队伍广播, 联系主办 / 联系商家 → A alert 拨打「…」的电话？ → system call, grey note 拨号不代表已接听或救援已受理；不上传你的位置; 同行者榜; 暂停这一局 tap / hold 3 s to end with red fill 还有 n 站未完成 · 松开取消; 队伍位置 n/4 as D sheet with dark map + member list 实时 · 每 15 秒更新; 自动记录足迹, 到点提醒, 入场码, 旅程手记), station card story + 去<next> ›; player 队伍广播 compose/sent/pinned (zz-team-broadcast.js); club-director 商家 as D sheet with 邀请商家 flow (pick merchant → stop → 邀约承接 → 发出邀约; invited/accepted/declined/expired/withdrawn, 撤回 A alert) and 允许队员广播 toggle; club-live-board 队伍与答题 (team status, map positions, answers per stop/member, ended/empty/error/no-permission). Native lanes: play session / L03 or the play lane in CheinUI, L08Clubs. Phone dial via tel: only after the A alert. No location upload beyond existing session reporting. Handoff: handoff/NATIVE-V4-PLAY.md.

### event
LANE event+appeals (branch native/v4-event). Prototype pages: official-detail player event flow step strip 报名 › 签到 › 开局 › 联系主办; 集合与联系 section; 到场签到 chip 18:30 开放/可签到/已签到/已截止, check-in window, 我的签到码 C sheet (QR, 号码布, rotates every 30 s with countdown, 更换签到码 A alert 旧码会失效，签到记录保留。), rule 签到仅记录到场，不影响计时、成绩或奖励; play-arrive states blocked / appeal-sent / reverify / rejected with 4-step strip 被拦下/申诉/复核/原局重验 and opAppealReason C sheet (4 reason chips, 1–500 text); orient-score 成绩流程 card 结算 → 公示 → 争议 → 我的申诉 with public/disputed/final states; appeal (我的申诉) list with 账号信誉 正常/受限 and filters 全部/处理中/已有结论, rows 计分申诉 / 到达申诉 / 成绩争议. Native lanes: official/event pages, play arrive, results, L15Account (appeals). Handoff: handoff/NATIVE-V4-EVENT.md.

### me
LANE me/settings/invoices/minors (branch native/v4-me). Prototype pages: settings list order per prototype (个人资料, 成为俱乐部主理人, 成为商家, 城瘾玩法, 我的收藏, 隐私与定位, 营销消息与优惠券, 帖子处置与申诉, 我的申诉, 未成年模式, 我的发票, 用户服务协议, 账号注销, 关于, 退出账号; guest rows 登录后查看); orders list/detail invoice status (未申请/开具中/已开具/退款核对中/暂不可申请), timeline, 入场码 dynamic code refreshing every 60 s; 我的发票 (filters, 抬头 个人/单位 with company name + tax ID, 撤回, 驳回原因, unknown-result guard 确认前请勿重复提交); age-gate after login (states normal/adult/minor/unknown/submitting/error; unknown ≠ adult: can browse + checkout, must add birth date before sign-up), minor-mode hub, guardian-auth (guardian/guardian-code/guardian-active/child-enter/code-invalid/child-confirm/child-active/revoked/loading/signed-out); checkout needs no guardian authorisation. Native lanes: L15Account, L13Orders, login/onboarding. Handoff: handoff/NATIVE-V4-ME.md.

### passport
LANE passport redesign (branch native/v4-passport). Prototype pages from owner review round 1 (section owner-1219 of the report): passport-sets, stamp-set, stamp-earn, set-reward and the roam passport tab, redesigned dark and badge-led using the mini-program badge art (chengyinhub-xcx badge-wall / badge-3d / xr-badge / club badges; reuse existing asset catalogs in the app where present, otherwise reference the prototype's assets and list what must be exported). Also the 3:4 share image only (no 9:16, no recap video). Native lanes: passport / stamps lanes in CheinUI and the roam passport tab. Passport stats must read from the server (also helps QA-051). Handoff: handoff/NATIVE-V4-PASSPORT.md.

