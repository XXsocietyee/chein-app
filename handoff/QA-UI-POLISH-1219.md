# QA UI polish — 2026-12-19

Lane `qa-ui-polish`, branch `qa/ui-polish-1219` (from `origin/fix/debug-default-test-host`).
Source: `~/Desktop/Questify-2026-v2/QA/TEST-STATUS.md` issue log, open P2/P3 UX / states / copy / l10n / a11y rows.
Compile check only via `gh workflow run cheinui-compile.yml --ref qa/ui-polish-1219` (no local xcodebuild, no sims).

| Issue | Commit | Change | How to verify |
|---|---|---|---|
| QA-009 | see `git log --grep QA-009` | L01 shell toast (`session.outcome`) and L17 toast (`session.notice`) now clear themselves after `CheinUndo.window / 2` (2 s) via `.task(id:)`; both toasts ignore hit testing so they never block the button under them. | Sign in → 获取验证码: 验证码已发送 disappears after ~2 s. Topic ⋯ → 举报 → reason: 举报已提交 disappears; 立即报名 → 选择场次 → 下一步 · 去结算 tappable while a toast shows. |
| QA-004 | see `git log --grep QA-004` | zh title of `settingsNative.legal.privacy_policy` 隐私政策 → 隐私保护指引 (matches the 《隐私保护指引》 link and the Core catalog title; en stays Privacy Policy). Legal sheet close is now a trailing icon-only `xmark` toolbar button (system round glass ×), id `usageConsent.legal.close` kept. | Fresh launch with `--uitesting-usage-consent-pending YES` → tap 《隐私保护指引》: sheet title 隐私保护指引, round × top-right closes it; `e2e/maestro/permissions.yaml` still passes. |
| QA-005 | see `git log --grep QA-005` | The three non-dismissable consent presentations (launch gate, sign-in requirement in `UsageConsentGateView.swift`, 我的 consent in `WelcomeView.swift`) hide the grabber (`.presentationDragIndicator(.hidden)`); the dismissable legal sheet keeps it. | Fresh launch with `--uitesting-usage-consent-pending YES`: 隐私保护 sheet shows no grabber and still cannot be swiped away. |
| QA-006 | see `git log --grep QA-006` | Dock avatar presence dot is drawn only when the host account binding is not `.signedOut` (prototype/preview keeps it). | Signed out (guest after 暂不同意, or after logout): dock avatar has no green dot. Signed in: dot shows and follows the status menu. |
| QA-007 | see `git log --grep QA-007` | `L02TopicList.chipList`: in live mode, before the first page lands, the chip row shows only 全部 (the prototype's sample categories 自由探索 / 城市剧情 / 玩法 are prototype-only). Loaded categories then append to the right of 全部, so nothing disappears. | 首页 → 推荐主题: skeleton shows 全部 only; after load 全部 stays put (plus any server categories). |
| QA-008 | see `git log --grep QA-008` | `L02TopicList` topic card (`CheinUI/Sources/L02Discover/TopicActivity.swift`, the native 推荐主题 list; not L17): the cover tag plate and the meta / place pills are omitted when their text is empty (live rows with no `eyebrow` / `tags` map to empty strings). | 推荐主题 on TEST: no empty grey square before the address pill, no empty badge at the cover's top-left. |
