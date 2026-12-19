# Native v4 · lane event + appeals (12-19)

Branch `native/v4-event` (from `origin/native/v4-1219`), draft PR into `native/v4-1219`.
Everything new sits behind `CheinFeature.v4Review1219` (`CheinUI/Sources/CheinRoute/CheinFeature.swift`): **on in Debug, off
in Release**. In Release the page state lists, rows, sections and the live provider registration are exactly as before.

Design source: `origin/proto/integrated-1218` — report §C-4 / §C-5 (owner-1219c); pages `ticketing-a/activity.js`
(official-detail), `gameplay/opt-play-arrive.js` (play-arrive), `member/growth.js` (orient-score), `member/trust.js` (appeal).
Words are the prototype's zh + `L()` English, 1:1.

## Pages / states built

### official-detail (L11Checkout) — 报名 › 签到 › 开局 › 联系主办
Files: `CheinUI/Sources/L11Checkout/OfficialCheckinV4.swift` (new), `OfficialDetailView.swift`, `Store.swift`, `Catalog.swift`.
- New review states (Debug catalog): `checkin-soon`, `checkin-open`, `checkin-code`, `checked-in`, `checkin-closed`, `contact-host`;
  `joined` / `wait-start` also show the sections (prototype `ckOn`).
- Step strip 报名 › 签到 › 开局 › 联系主办 (done = green tick, current = white).
- **集合与联系**: 「12月20日 19:00 · 老码头广场集合 · 导航」 (live: `maps://` from the GCJ-02 point, MP `navigate`), 「联系主办 · 城瘾官方 · 拨打」 →
  **A alert** 拨打「城瘾官方」的电话？ (取消 / 拨打) → system `tel:` (live only; the number is never on screen, MP B9); grey note
  「拨号不代表已接听或救援已受理；不上传你的位置。」 The host row is hidden when there is no club phone (MP).
- **到场签到**: chip 18:30 开放 / 可签到 / 已签到 / 已截止, 签到窗口 line, one row per state (出示我的签到码 · 出示 / 未开放, 已签到 · 号码布 · 已记录,
  签到已截止 · 没签到不影响你继续玩和领奖), rule 「签到仅记录到场，不影响计时、成绩或奖励。」
- **我的签到码** — **C sheet** (`.medium`, grabber, round ×): QR, 号码布 A-128, 「每 30 秒自动刷新 · n 秒」 countdown that redraws the code,
  screenshot note, 更换签到码 → **A alert** 更换签到码？ / 旧码会失效，签到记录保留。 (取消 / 更换) → toast 已更换，旧码已失效.
  Debug sample keeps the prototype's 「（原型）模拟主办已扫码」 link → `checked-in`.
- Dock CTA: 开局 (checked-in / checkin-closed / contact-host → play-session; 开局不需要先签到), 出示我的签到码 (open / code), disabled
  「签到 18:30 开放」 + 「开局不需要先签到；签到仅记录到场」 (soon).
- `checkin-code` opens the sheet on arrival; `contact-host` opens the call alert (prototype `bind`).

### play-arrive (L20Play) — 被拦下 → 申诉 → 复核 → 原局重验
Files: `CheinUI/Sources/L20Play/V4ArriveAppeal.swift` (new), `Arrive.swift`, `Chrome.swift`, `Catalog.swift`, `English.swift`.
- New states `blocked`, `reverify`, `rejected` (+ `appeal-sent` gets the strip and 查看我的申诉).
- 4-step strip 被拦下 / 申诉 / 复核 / 原局重验 (red / orange / green current, prototype `ast`).
- `blocked`: 移动速度异常，本次到达未记录 + body; 申诉 · 扫码到达 · 先去下一站.
- **申诉这次到达** — **C sheet** (`CheinSheetHost(kind: .medium)`): station / 拦下原因 / 时间 card, 4 reason chips (radio), 补充说明 1–500
  with counter, validation 「请选择申诉原因」/「请填写申诉理由」, 「提交成功不代表已采纳。」, 提交申诉 → `appeal-sent` + 申诉已提交，等待处理.
- `reverify`: 我已到达此站 → **A alert** 重新现场核验 「仅本次获取当前位置；仍执行原现场条件和速度距离守卫，不补发奖励。」 → `passed`.
- `rejected`: 复核结论 copy; 扫码到达 · 查看我的申诉.

### orient-score (L16Growth) — 成绩流程
Files: `CheinUI/Sources/L16Growth/V4ResultChain.swift` (new), `OrientScorePage.swift`, `Catalog.swift`.
- 成绩流程 card on top: 结算 → 公示 → 争议 → 我的申诉 (segments switch state; 我的申诉 opens `appeal`), status 待结算 / 公示中 /
  争议处理中 / 公示结束 and the prototype line per step.
- New states `public` (暂列第 2 名 + 争议截止), `disputed` (dispute row filled), `final` (成绩争议 → 已有结论 · 已采纳).
  Raising a dispute from the existing sheet moves the chain to 争议.

### appeal 我的申诉 (L16Growth)
Files: `AppealPage.swift`, `L16Data.swift`, `L16LiveMap.swift`.
- 账号信誉 正常 / 受限 + explain sheet and filters 全部 / 处理中 / 已有结论 were already native and live; v4 adds the
  **到达申诉 · 第 3 站** row (Debug sample, second row) that opens play-arrive `appeal-sent`. Rows 计分申诉 / 成绩争议 unchanged.
- Live list: a row with `kind` `guard` / `arrival` is titled 到达申诉 (· 第 n 站) once the server returns them.

## Endpoints used
| Page | Method · path | Use |
|---|---|---|
| official-detail | `GET /api/official/events/{id}/attendance` | meeting point, check-in window, chip (server time), bib, `mine.qrImage`, credential |
| official-detail | `GET /api/play/contact?activityId=` | host name + phone (phone only becomes `tel:` after the alert) |
| official-detail | `POST /api/official/signup-command` `action=attendance-claim` | claim the code when there is none (MP `showCode`) |
| official-detail | `POST /api/official/signup-command` `action=attendance-rotate` | 更换签到码 after the A alert (MP `rotate`) |
| appeal | existing `makeMemberScoreAppealListClient()` list (unchanged) | 我的申诉 rows + 账号信誉 |

Live wiring: `App/CheinDataL11AttendanceLive.swift` (`L11AttendanceData`, registered in `CheinDataLiveRegistry` only when the flag is on),
built on the existing `Core/OfficialAttendanceService` + `OfficialAttendancePlayerView` (the same ones the old attendance screen uses).
The page reads it when it is opened with an `id` param; with no id / no provider the Debug sample shows (never in Release).

## Missing endpoints / data (no server writes invented)
| Page | Need | Method · path | Fields |
|---|---|---|---|
| official-detail | 30-second auto-rotating code | none (MP rotates by hand only) | live build re-reads `GET …/attendance` every 30 s; a real rotation needs either a server-side short-lived `qrImage` or an owner decision to call `attendance-rotate` on a timer |
| appeal | arrival (guard) appeals in 我的申诉 | the list behind `makeMemberScoreAppealListClient()` (MP `appeal-mine`, `/api/orient/scoring/mine`) | rows with `kind=guard`, `guardLogId`, `nodeId`/stop no., `status`, `decisionReason` |
| play-arrive | native guard appeal | exists: `GET /api/audit/guard/reference`, `POST /api/audit/guard/appeal`, `GET /api/audit/guard/appeal/receipt` | native play-arrive is preview-only (`L20Play.previewOnly`); the live run (L19) must hand over `guardLogId`, `routeSessionId`, `nodeId`, `arrivalRequestId` before the sheet can submit. The reason chip would go as the first line of `reason` (server takes free text, 1–500) |
| play-arrive | 复核 result for 原局重验 | `GET /api/audit/guard/appeal/receipt` (`state`, `decisionReason`) | read exists; the reverify arrival itself goes through the live `/api/play/arrive` |
| orient-score | 公示 / 最终 state and 暂列 rank | none found | `publicUntil`, `final`, `provisionalRank` on the session score read; today only 争议截止 exists |

## Checks
- `python3 Tests/ContractChecks/check_no_nested_navigation_stack.py` → ok.
- Contract ratchet run locally: see the PR description for the count (baseline on `native/v4-1219`: 308).
- Swift compile: `cheinui-compile` now also runs on PRs into `native/v4-*` (workflow `pull_request.branches` += `'native/v4-*'`).

## Open questions
1. Check-in code: auto refresh every 30 s (prototype) vs. 更换签到码 by hand only (mini-program). Live build only re-reads; confirm.
2. The check-in flow is only on official-detail; add it to the club event page too?
3. Contact host: the number never shows (MP); the A alert shows the host name only. OK?
4. Appeal reason chips are new; the server takes free text — send the chip as the first line of `reason`?
5. 公示 copy 「公示结束后名次和奖励才最终确定」 is inferred (prototype); needs a server 公示 field to be real.

## Mini-program issues found
- None blocking. Note: `appeal-mine` lists only 计分申诉 / 成绩争议; arrival (guard) appeals submitted from play are not listed anywhere
  the player can find later except the play page itself.
