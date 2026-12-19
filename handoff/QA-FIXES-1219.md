# QA fixes 12-19 (lane qa-fixes)

Branch `qa/fixes-1219` from `origin/fix/debug-default-test-host`. Source: `~/Desktop/Questify-2026-v2/QA/TEST-STATUS.md` §2.
Compile check: `cheinui-compile.yml` on this branch (no local xcodebuild).

| Issue | Commit | What changed | How to verify on the simulator |
|---|---|---|---|
| QA-009 | `git log --grep QA-009` | `L01ShellBody` clears `session.outcome` `CheinUndo.window` (4 s) after it appears; a newer toast restarts the timer. Covers every L01 toast. | 登录 → 获取验证码: 验证码已发送 shows, then disappears within ~4 s; it is gone on 主页 / 搜索 / 筛选. |
| QA-004 | `git log --grep QA-004` | Consent gate: the privacy link now reads 《隐私政策》 (the title of the document it opens; en stays "Privacy Policy"). The legal sheet's close is the standard round × (xmark, 44 pt, VoiceOver "关闭/Close"), id `usageConsent.legal.close` kept. | Fresh launch with `--uitesting-usage-consent-pending YES` → tap 《隐私政策》: sheet title 隐私政策, top-left round ×; × closes. |
| QA-005 | `git log --grep QA-005` | The consent sheet (launch gate, 我的 consent, sign-in requirement, login consent prompt) hides the grabber; it stays non-dismissable (`interactiveDismissDisabled`). | Fresh launch with `--uitesting-usage-consent-pending YES`: no grabber on 隐私保护; swipe down still does not dismiss. |
