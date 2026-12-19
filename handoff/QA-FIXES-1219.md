# QA fixes 12-19 (lane qa-fixes)

Branch `qa/fixes-1219` from `origin/fix/debug-default-test-host`. Source: `~/Desktop/Questify-2026-v2/QA/TEST-STATUS.md` §2.
Compile check: `cheinui-compile.yml` on this branch (no local xcodebuild).

| Issue | Commit | What changed | How to verify on the simulator |
|---|---|---|---|
| QA-009 | `git log --grep QA-009` | `L01ShellBody` clears `session.outcome` `CheinUndo.window` (4 s) after it appears; a newer toast restarts the timer. Covers every L01 toast. | 登录 → 获取验证码: 验证码已发送 shows, then disappears within ~4 s; it is gone on 主页 / 搜索 / 筛选. |
| QA-004 | `git log --grep QA-004` | Consent gate: the privacy link now reads 《隐私政策》 (the title of the document it opens; en stays "Privacy Policy"). The legal sheet's close is the standard round × (xmark, 44 pt, VoiceOver "关闭/Close"), id `usageConsent.legal.close` kept. | Fresh launch with `--uitesting-usage-consent-pending YES` → tap 《隐私政策》: sheet title 隐私政策, top-left round ×; × closes. |
| QA-005 | `git log --grep QA-005` | The consent sheet (launch gate, 我的 consent, sign-in requirement, login consent prompt) hides the grabber; it stays non-dismissable (`interactiveDismissDisabled`). | Fresh launch with `--uitesting-usage-consent-pending YES`: no grabber on 隐私保护; swipe down still does not dismiss. |
| QA-006 | `git log --grep QA-006` | Dock avatar draws the presence dot only when an account is bound (`l01Account != .signedOut`); previews keep it. | Signed out (fresh install / 退出账号): the dock avatar has no green dot. Sign in: the dot is back. |
| QA-007 | `git log --grep QA-007` | `L02TopicList` (the real 推荐主题 page, `CheinUI/Sources/L02Discover/TopicActivity.swift`): with live data the skeleton shows only 全部 until rows arrive, then 全部 + the server categories; the four sample chips stay preview-only. | 首页 → 推荐主题: the chip row shows 全部 during the skeleton and does not shrink when cards load. |
| QA-008 | `git log --grep QA-008` | Topic card (`L02TopicList`): the cover tag plate and the meta / district pills render only when their text is non-empty, so live rows without a category or duration show no blank shapes. | 首页 → 推荐主题: no empty grey square before the address pill, no empty badge on a cover. |
| QA-011 | `git log --grep QA-011` | 登录 page: the 18+ alert is raised after the push settles (`L01Time.pushSettle`, 0.45 s, matches `CheinMotion.push`) instead of in `onAppear`; the form ignores taps until the age is confirmed, so no channel can start before the gate. | Fresh install → 登录城瘾: the page slides fully in, then 你已年满 18 周岁吗？ appears over a still page. |
