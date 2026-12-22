# r17 L30: App Store launch track: 城瘾 / Chein 1.0.0

Lane L30, 2026-12-22. Branch `feat/r17-L30` (from `origin/main`). Docs only. **Nothing was submitted, uploaded, signed or changed in App Store Connect.**

Audited tree: the launch line `origin/ui/preview-1220` @ `afc0a425b` (descends from `native/launch-1217`), not `main`. Section 1 explains why. All paths below are on that tree unless marked *(main)*.

Sources read: Apple [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/) (1.2, 2.1(a), 2.3.7, 2.5.4, 3.1.1, 3.1.3(e), 4.2, 4.8, 5.1.1(i), 5.1.1(v)), App Store Connect help ([screenshot specifications](https://developer.apple.com/help/app-store-connect/reference/screenshot-specifications/), [age ratings](https://developer.apple.com/help/app-store-connect/reference/app-information/age-ratings-values-and-definitions/), app information, App Privacy, export compliance), the HIG, the r17 `BRIEF.md` (chengyin `r17-briefs`), and in this repo `launch-readiness.md`, `completeness-*.md`, `LAUNCH-STATUS.md` (launch line, 2026-12-18), `app-review-notes.md`, `PRIVACY-LABELS.md`, `AGE-RATING.md`, `screenshot-plan-20261210.md`, `fastlane/metadata/**`.

Owner decision applied: **App v1 has no in-app payment of any kind** (no IAP, WeChat Pay, Alipay, Apple Pay, tips, top-up, payout or withdrawal).

---

## 0. Verdict

The launch line is close. Its code side mostly meets App Review: the v1 no-purchase gate, background location only, account deletion, Sign in with Apple, report and block, export compliance, the privacy manifest and iPhone-only. **It is not submittable today.** The blockers are mostly owner-side:

| # | Blocker | Owner / agent |
|---|---|---|
| B1 | **r17 lanes are built on `main`, which is 11,504 commits behind the launch line.** `main` lacks the v1 no-purchase gate. With the production host, its Release build opens payment, refund, payout and withdrawal (`App/ReviewedAreaSwitch.swift` *(main)* `openMoney`/`areaOpen`). It also still declares `audio` background mode, iPad, and old store copy that says "never tracks you in the background". **Never archive for the App Store from `main`.** r17 app changes must land on the launch line. | Owner + integrator |
| B2 | Build 24 has no IPA. Build 23's signature lacks Sign in with Apple, push and the App Group (`LAUNCH-STATUS.md` §Still open 1). An archive needs a registered device, the App Group on both identifiers, and recreated profiles. | Owner |
| B3 | Privacy policy URL and support URL are not hosted (`fastlane/metadata/*/privacy_url.txt`, `support_url.txt` say `TODO(owner)`). 5.1.1(i) requires the privacy URL both in App Store Connect and in the app. | Owner |
| B4 | Demo account: set `APP_REVIEW_PHONE` / `APP_REVIEW_CODE` on the production server, and give the account one owned orienteering route, one ticket and one club. Enter it in App Store Connect only (2.1(a)). | Owner |
| B5 | ICP 备案号 for the China storefront (App Store Connect China regulatory field). | Owner |
| B6 | Store screenshots were never rendered from the shipped UI. The existing plans point at **retired** Questify fixtures (`d2-*`, `ia-passport`, `e4-tickets`). Since 12-16 the app is CheinUI (`App/QuestifyApp.swift:30`). See §4. | Agent (needs a Mac runner) |
| B7 | **Primary category / China game license is undecided** (§2, row G-12). | Owner |
| B8 | **Sign in with Apple token revocation on account deletion is missing in the backend.** chengyin `r16-z25` has `AppleIdTokenVerifier` (ID-token check) but no call to `https://appleid.apple.com/auth/revoke`. Apple requires apps that offer Sign in with Apple to revoke the user's tokens through the REST API when the account is deleted (5.1.1(v) and Apple's account-deletion guidance). This needs the authorization code or refresh token stored at sign-in and a client secret signed with the Sign in with Apple key. | Agent (backend + app exchange) + owner (provides the .p8 key id and team id via server env; never committed) |

---

## 1. Which tree ships

| Fact | Evidence |
|---|---|
| r17 brief: chein-app lanes branch from `origin/main` | chengyin `r17-briefs:docs/delivery/r17/BRIEF.md` §Branches |
| `main` tip `5767f2adf` (2026-12-19) is 3 commits ahead of and **11,504 commits behind** `origin/ui/preview-1220` | `git rev-list --count` both ways |
| Every pushed r17 app lane (L01, L03, L05–L08, L13, L27) is `main` + 1 commit | `git merge-base` per branch |
| The uploaded TestFlight build (1.0.0 (23), VALID) came from `native/launch-1217` | `LAUNCH-STATUS.md` §Identity |
| `main` Release: `QUESTIFY_API_BASE_URL = https://www.chengyinhub.com/prod-api/`, and `ReviewedAreaSwitch.openMoney` returns true for any installed host, so payment, refund, payout and withdrawal are on | *(main)* `Config/Release.xcconfig`, `App/ReviewedAreaSwitch.swift:91-96, 183-187` |
| Launch line: `ReleaseCommerce.v1NoPurchase = true` closes payment, payout, withdrawal and virtual goods in every Release build and on the production host. Refund and host-cancel refund stay open (returning money is not a purchase). | `Core/ReleaseCommerce.swift:11-50`, commit `393f50f3c` (owner 2026-12-01) |

**Action (owner/integrator):** choose one of these.
- (a) Rebase or replay every `feat/r17-*` app commit onto `ui/preview-1220` (preferred).
- (b) Merge `ui/preview-1220` into `main` before integrating r17.

L30 tried to cherry-pick `393f50f3c` onto `main`. It conflicts in 7 files (`App/ReviewedPlayerWriteLeases.swift`, three test plans, `ReviewedChinaLaunchCompositionTests.swift`, `ReleasePlayerServiceAuditTests.swift` deleted on `main`). L30 aborted it, because resolving that without a Swift compiler is not safe. A one-off Info.plist kill switch on `main` was written and then reverted. It would duplicate `ReleaseCommerce` and conflict with it at merge time.

---

## 2. Guideline compliance matrix (launch line `afc0a425b`)

| ID | Rule | State | Evidence / action |
|---|---|---|---|
| G-01 | 3.1.1 / 3.1.3(e): no IAP; physical services outside IAP | **OK**: nothing is sold | `ReleaseCommerce.closesInThisBuild` (Release: payment, payout, withdrawal, virtualGoods → closed); `showsPurchaseCTA` gates buy/pay/tip CTAs; `WorkshopStoreKitFactory` needs `virtualGoodsEnabled` (false). Agent: on device, confirm no price, 购买, 支付, 打赏 or 提现 control renders on the market, checkout, passes, wallet, host-tip or club-payout pages (`CheinUI` L11, L12, L14, L09). |
| G-02 | 3.1.1: no external purchase links or "buy on the mini program" text | **Check** | Agent: grep the CheinUI copy for 小程序购买, 去小程序, 前往支付 before archive. Paid-only events must show details without a sign-up button (as the review notes say). |
| G-03 | 4.8 Login services | **OK** | Phone + SMS, plus Sign in with Apple. WeChat login stays hidden: `QUESTIFY_WECHAT_APP_ID = chein-wechat-unset`, `QUESTIFY_WECHAT_SDK_APPROVED = 0`. If WeChat login is enabled later, Sign in with Apple must stay as visible as it. |
| G-04 | Sign in with Apple capability | **Blocked (B2)** | Entitlement `com.apple.developer.applesignin = [Default]` is in `Config/Questify.entitlements`, but build 23's signature lacks it. The review notes must say "use the phone demo account" if build 23 is ever submitted. |
| G-05 | 5.1.1(v) account deletion in app | **OK (source)** | Me → 设置 → 账号注销 (`CheinUI/Sources/L15Account`, `deregister` page). Phone accounts: SMS code. Sign in with Apple accounts: re-authenticate with Apple. Agent: verify on device with the demo account (B4), and add the backend token revoke (B8). The chengyin `r16-z25` backend has no `auth/revoke` call. |
| G-06 | 5.1.1(i) privacy policy URL in ASC **and** in app | **Blocked (B3)** | In-app texts are in `Core/SettingsSourceLegalCatalog.swift`, `CheinUI/Sources/L15Account/LegalCopy.swift`. A hosted URL is missing. |
| G-07 | 1.2 UGC: filter, report, block, contact | **OK (source)** | Report and Block on square posts, comments, profiles, club posts and chats (`api/community-trust/reports/submit`, `api/im/block`, `blocked-users` page); contact under 设置 → 关于. Agent: one device pass (one post, one profile). |
| G-08 | 2.5.4 background modes | **OK** | `UIBackgroundModes = [location]` only. When-in-use authorization only; `requestAlwaysAuthorization` is never called; the blue indicator shows; recording stops on pause, finish or sign-out (`App/SessionBackgroundLocationTracker.swift`). r17 D2 = B (foreground location voice only) needs **no** `audio` mode. Keep it out. |
| G-09 | Purpose strings (5.1.1(ii), HIG Privacy) | **OK, one nit** | See §6. Nit: `NSPhotoLibraryAddUsageDescription` (en) already names the first-stamp photo. `LAUNCH-STATUS.md` item 3 is stale. |
| G-10 | Export compliance | **OK** | `ITSAppUsesNonExemptEncryption = false` (HTTPS/system crypto only). Build 23 recorded `usesNonExemptEncryption=false`. |
| G-11 | Age rating (new 4+/9+/13+/16+/18+ questionnaire) | **Owner** | Target **18+** (`AGE-RATING.md`, K02 adults-only, in-app age gate `age-gate`). Answer: User-Generated Content yes, Messaging and Chat yes, Shared Location yes (nearby sharing during a roam), Advertising no, Unrestricted Web Access no, Gambling no, Simulated Gambling no (the scratch-card mini-game has no stake or prize money; say so if asked), Contests no, Loot boxes no, Age Assurance yes (self-declared gate), Parental Controls no. Then pick the 18+ override. |
| G-12 | China storefront: games need an NPPA approval number (版号) for paid or IAP games | **Owner decision (B7)** | Apple's China mainland text requires an approval number for "paid games or games with in-app purchases"; v1 is free with no IAP, so the strict trigger does not apply. Chinese law covers games broadly, and a **Games** primary category invites the question. Recommendation: primary **Travel (旅游)**, secondary **Lifestyle (生活)**. The core loop is walking real routes. Keep "game" wording modest in the zh listing. If the owner prefers Games › Adventure, get the 版号 or accept the risk of a China-storefront hold. |
| G-13 | 2.1 completeness: no dead entry points | **Check** | City Monopoly is off in Release (`QUESTIFY_CITY_GAME_REGION` empty), and its entry may still render (`fastlane/README.md` TODO 4). Agent: on device, confirm the `monopoly` page is unreachable in Release, or hide its tile. The store copy and screenshots must not show it. |
| G-14 | 2.3 accurate metadata and screenshots | **Blocked (B6)** | Screenshots must come from CheinUI (§4). |
| G-15 | 4.2 minimum functionality | **OK** | Native SwiftUI, location gameplay, passport, clubs, chat. |
| G-16 | 5.1.2 data use / App Privacy label | **Owner** | `PRIVACY-LABELS.md`. Open: (1) Analytics purpose on Product Interaction if `api/analytics/events/batch` is granted in production; (2) drop Fitness if step counts never leave the phone; (3) r17 D10 "guard shadow logging": confirm whether new location or check-in data is logged server-side. If it is, Precise Location purpose stays App Functionality, but say so in the privacy policy. |
| G-17 | r17 D7 scripted messages, calls and letters | **Agent/owner check** | Scripted "calls" must be in-app UI clearly styled as the game. Do not use CallKit, do not mimic the iOS incoming-call screen, and do not push notifications that look like real calls or SMS (HIG; 2.5.9 / 5.1 risk). Narration text is unchanged (D5). |
| G-18 | Push (aps) | **Owner** | Entitlement `aps-environment = development` in source. The App Store export must show `production` (`LAUNCH-STATUS.md` §2 step 2). |
| G-19 | Device family | **OK** | `TARGETED_DEVICE_FAMILY = 1` (owner 11-29), so no iPad screenshots are needed. *(main still has `1,2`: another reason not to ship from main.)* |

---

## 3. Launch checklist (every remaining step)

Status: ☐ open · ◐ partly done · ☑ done. **O** = owner (needs accounts, legal, money or Apple portal). **A** = agent (can be done in the repo or a Mac CI runner).

### 3.1 Code line and build
| | Step | Who |
|---|---|---|
| ☐ | Decide how r17 app lanes reach the launch line (§1 option a or b). Do not archive from `main`. | O + integrator |
| ☐ | After r17 integration, re-run on the launch line: `tools/check_release_preflight.py`, `archive_unsigned.py`, `check_privacy_manifest.py`, `check_account_deletion_path.py`, `check_missing_string_keys.py`, `check_log_redaction.py`, `check_design_fixture_release_exclusion.py` (all PASS on `afc0a425b` today). | A |
| ☐ | Full Questify **Release** simulator build and AppUnit run on a Mac runner. CheinHost builds clean (`BUILD SUCCEEDED`, run 50829205277); no recent CI builds the full Release app target. Fix new warnings. | A |
| ☐ | Bump `CURRENT_PROJECT_VERSION` to the next unused number (24 is unused; never reuse 23). Keep `MARKETING_VERSION = 1.0.0`. | A |
| ☐ | Developer portal: register `group.com.chengyinhub.chengyinApp`, select it on both identifiers, register a device, recreate both App Store profiles. | O |
| ☐ | Archive, export, then check entitlements with `codesign -d --entitlements :-`: applesignin, `aps-environment=production`, app group on app + widget; **no** `in-app-payments`. | O (A can script) |
| ☐ | Upload with `RELEASE_CONFIRM=deploy-now ./scripts/release/upload.sh <ipa>`. | O |
| ☐ | Real-device smoke on that build: guest browse, phone sign-in, Sign in with Apple, roam with the screen locked (indicator shows, stops on pause), 账号注销 opens, Report and Block on a post and a profile, no pay or withdraw control anywhere, City Monopoly unreachable. | O (A writes the script) |

### 3.2 App Store Connect: App Information
| | Step | Who |
|---|---|---|
| ☐ | Name, subtitle per locale (§5). Confirm "Chein" is free on the store; fallback `Chein 城瘾`. | O |
| ☐ | Primary / secondary category (G-12). | O |
| ☐ | Age rating questionnaire → 18+ (G-11). | O |
| ☐ | Content rights: the app shows third-party (user) content → "Yes, has rights". | O |
| ☐ | Privacy Policy URL (B3); User Privacy Choices URL optional. | O |
| ☐ | China: ICP 备案号 (B5). | O |
| ☐ | Copyright line `2026 <seller legal name>`. Seller names differ across docs; confirm. | O |

### 3.3 Pricing, availability, privacy, compliance
| | Step | Who |
|---|---|---|
| ☐ | Price: Free. No IAP products created. Delete any sandbox products if they were ever created in ASC (`storekit-products.md` was planning only). | O |
| ☐ | Availability: China mainland (cn-prod is the only reviewed backend). US needs its own reviewed host first (`LAUNCH-STATUS` §8.4). | O |
| ☐ | App Privacy: enter `PRIVACY-LABELS.md` after resolving G-16. Tracking: No. | O |
| ☐ | Export compliance: answered by the plist key (false). | ☑ |
| ☐ | EU DSA trader status: only if the EU is selected. | O |

### 3.4 Version page
| | Step | Who |
|---|---|---|
| ☐ | Description, keywords, promo text, What's New, support/marketing URLs (§5). `fastlane/metadata/**` already holds them. Replace `TODO(owner)` lines. | O (A keeps files in sync) |
| ☐ | Screenshots 6.9" ×10 per locale (§4); 6.5"/5.5" optional. | A renders, O approves |
| ☐ | App Review Information: contact, demo account (B4), notes (§7). | O |
| ☐ | Release method: **Manual release** after approval (recommended for first launch). | O |
| ☐ | Submit for review. **Owner only.** | O |

### 3.5 Agent follow-ups (no owner input needed)
| | Step |
|---|---|
| ☐ | Render CheinHost store screenshots on a macOS runner (§4). Add an `appstore` mode to `.github/workflows/host-parity-shots.yml`: Pro Max simulator, `--page`, status-bar override. |
| ☐ | Accessibility: label or hide the 7 unlabeled buttons and fix the 13 sub-44 pt tap targets in CheinUI (§8.2). Review the 200 unlabeled images (decorative → `.accessibilityHidden(true)`). Extend `tools/check_a11y_lint.py` `SCAN_ROOTS` to `CheinUI/Sources`. Today it scans only `App/`, which mostly holds retired screens. |
| ☐ | Grep CheinUI copy for mini-program purchase hints (G-02) and fake-call styling (G-17). |
| ☐ | Hide or confirm the hidden City Monopoly entry in Release (G-13). |
| ☐ | Update `LAUNCH-STATUS.md` item 3 (the photo-add string is already updated). |

---

## 4. Screenshot plan

**Source of truth: CheinHost**, the shipped CheinUI screens with the Debug fixture world. Launch with `--page <id> --state normal` and add `--en` for English. Do **not** use `--design-fixture d2-*` / `--appstore-screenshot`: those mount the retired Questify screens. `tools/render_appstore_screenshots.py` and `appstore-screens.md` are obsolete for 1.0 and should be retired by the agent that adds the CheinHost renderer.

### Sizes (App Store Connect, checked 2026-12-22)
| Slot | Simulator | Portrait px | Status |
|---|---|---|---|
| **6.9"** (Dynamic Island, large) | iPhone 17 Pro Max / 16 Pro Max | **1320 × 2868** | **Upload this.** Required unless 6.5" is given; ASC scales it to the smaller iPhone classes |
| 6.5" (Face ID, large) | iPhone 11 Pro Max / XS Max (1242 × 2688) or 13/14 Pro Max (1284 × 2778) | 1242 × 2688 | Optional when 6.9" exists. Render only if the scaled 6.9" text looks cramped |
| 5.5" (Home button) | iPhone 8 Plus | 1242 × 2208 | Optional, scaled automatically. **No iOS 17 simulator exists** (iPhone 8 Plus stops at iOS 16) and the app needs iOS 17. Do not upload; let ASC scale |
| iPad 13" | — | — | Not needed (iPhone only) |

Up to 10 per size per locale. PNG or JPEG, no alpha. Status bar: `xcrun simctl status_bar booted override --time 9:41 --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3`. Light appearance unless the frame's theme is dark by design.

### Order and captions (zh-Hans primary, en-US)
| # | CheinHost `--page` | Shows | zh-Hans caption | en-US caption |
|---|---|---|---|---|
| 1 | `home` | Home: stories and events near you | 在你的城市找一个故事 | Find a story in your city |
| 2 | `topic-detail` | A topic's route and chapters over real places | 每条街都是一章 | Every street has a chapter |
| 3 | `city-fog` | City Fog lifting along a walked route | 走一走，拨开城市迷雾 | Walk to lift the City Fog |
| 4 | `orienteering` | City orienteering map, stops, team HUD | 和队友冲刺城市定向 | Race the stops with your team |
| 5 | `play-kit` | A mini-game at a stop | 每一站都有小游戏 | Play a game at every stop |
| 6 | `stamp-earn` | Stamp earned on check-in | 打卡盖章，收集徽章 | Check in, collect stamps and badges |
| 7 | `roam-passport` | Passport with stamps and badges | 护照收好每一步 | Your passport keeps it all |
| 8 | `clubs` | Clubs tab | 加入俱乐部，一起出发 | Join a club, walk together |
| 9 | `square` | Square: what other players are up to | 看看大家在哪儿走 | See where everyone's walking |
| 10 | `ticket-wallet` | Ticket wallet (owned ticket, no price) | 门票都在票夹里 | Tickets in your wallet |

Alternates: 2 → `topic-preview`; 4 → `orient-world`; 5 → `play-arrive`; 6 → `p3-badge-wall`; 9 → `post-feed`.

**Never shoot:** `monopoly`, `market*`, `checkout*`, `club-payout`, `withdraw-*`, `earnings*`, `topic-pricing*`, or any frame with a price, pay, tip or withdraw control (3.1.1, 2.3). No real names, faces, phone numbers or home locations. The fixture world is synthetic. Captions: at most 2 lines at 6.9".

**Generated?** No. This container is Linux with no Xcode or simulator. Render on a macOS runner (the `host-parity-shots` runner already builds CheinHost at 402 × 874 pt; switch the simulator to a Pro Max, 440 × 956 pt). Output (gitignored): `fastlane/screenshots/{zh-Hans|en-US}/{NN}_69_{page}.png`.

---

## 5. App Store metadata (paste-ready; matches `fastlane/metadata/**` on the launch line)

Lengths checked: name ≤ 30, subtitle ≤ 30, keywords ≤ 100, promo ≤ 170.

| Field | zh-Hans | en-US |
|---|---|---|
| Name | 城瘾 (2) | Chein (5) |
| Subtitle | 边走边玩，点亮你的城市 (11) | Walk the city. Play the map. (28) |
| Keywords | `漫游,迷雾,城市定向,打卡,徽章,俱乐部,探索,解谜,寻宝,散步,路线,剧本,citywalk,定向越野,盖章,护照` (58) | `roam,fog,orienteering,stamps,badges,club,explore,quest,scavenger,hunt,puzzle,tour,trail,citywalk` (96). L30 change: `walking` → `citywalk`, because "walk" is already in the subtitle |
| Promotional text | 边走边拨开城市迷雾，或和朋友来一场城市定向。挑一个故事，出门走走，让城市陪你玩。 | Lift the City Fog as you walk, or race your friends in city orienteering. Pick a story, step outside, and let the city play back. |
| What's New (1.0.0) | 城瘾首个版本。挑一个故事，玩转你的城市：拨开城市迷雾，和队友冲刺城市定向，把徽章和印章收进护照。 | First release of Chein. Pick a story and play your city: lift the City Fog, race your team in city orienteering, and collect badges and stamps in your passport. |
| Support URL | `<OWNER: https://www.chengyinhub.com/…/support>` | same |
| Marketing URL | `https://www.chengyinhub.com` (optional; confirm it is a public page) | same |
| Privacy Policy URL | `<OWNER: https://www.chengyinhub.com/…/privacy>` | same |
| Copyright | `2026 <OWNER: seller legal name>` | same |
| Category | Travel / Lifestyle (recommended; G-12) | same |

### Description: zh-Hans
```text
城瘾把你的城市变成一张游戏地图。挑一个故事，出门走走，一条街一条街地玩下去。

真实街道上的故事
每个主题都是一条穿过真实地点的路线，按章节展开。走到下一站，打个卡，故事就往下走。每一站都有一个小游戏：答题、拍照寻物、指南针谜题、刮刮卡。主题还有各自的风格：星尘、纸本、末世、城市。

两种玩法，玩转城市
• 城市迷雾：随处漫游，走到哪，迷雾散到哪。没有任务，也没有终点，顺路盖几枚街区印章。
• 城市定向：和队友组队，一站一站冲刺，冲上排行榜。

边走边收集
打卡赢徽章和印章。护照把每条路线、每枚印章和徽章收在一起。活动门票放在票夹里，到场出示就好。

和大家一起玩
加入俱乐部，在频道里聊天，去参加它的活动。逛逛广场，看看其他玩家在玩什么，找到你的下一条路线。

定位由你决定
只有当你开始漫游、开始路线或查找附近时才会使用定位。你开始的漫游或城市定向进行中，锁屏后仍会继续记录，系统会显示定位指示；暂停或结束即停止。只有在漫游中开启附近可见，附近玩家才会看到你的大致位置。

不登录也能先逛逛。想留住护照时，再用 Apple 或手机号登录。

城瘾是用来走的，不是用来赛跑的。留意路况、天气和身边的人。

支持简体中文和 English。
```

### Description: en-US
```text
Chein turns your city into a game board. Pick a story, step outside, and play it street by street.

STORIES ON REAL STREETS
Every topic is a route through real places, told in chapters. Walk to the next stop, check in, and the story moves on. Each stop has a small game: a quiz, a photo hunt, a compass puzzle, a scratch card. Topics come in their own looks, from Stardust and Paper to Wasteland and City.

TWO WAYS TO PLAY THE CITY
• City Fog: roam anywhere and lift the fog as you walk. No tasks, no finish line. Pick up neighborhood stamps on the way.
• City orienteering: team up, race from stop to stop and climb the leaderboard.

COLLECT AS YOU GO
Check in to earn badges and stamps. Your passport keeps every route, stamp and badge in one place. Tickets for events sit in your ticket wallet, ready at the door.

PLAY WITH PEOPLE
Join a club, chat in its channels and show up to its events. Browse the Square to see what other players are up to, and find your next route.

YOUR LOCATION, YOUR CALL
Location is used only when you start something: a roam, a route, or a nearby search. A roam or orienteering run you started keeps counting with the screen locked, with the iOS location indicator, until you pause or finish. Nearby players see your rough location only if you turn on nearby sharing during a roam.

Look around first, no account needed. Sign in with Apple or your phone number when you want to keep your passport.

Chein is for walking, not racing. Mind the road, the weather and the people around you.

Works in English and 简体中文.
```

Claim guard (owner confirms each is reachable in the archived build): City Fog, orienteering, stop mini-games (quiz, photo, compass, scratch card), stamps, badges, passport, ticket wallet, clubs and channels, Square, guest browse, Sign in with Apple, phone sign-in. **Not claimed:** City Monopoly, payments, passes for sale, tips, withdrawals, WeChat sign-in, US service. If an r17 lane changes points or penalties (D1: wrong answer −15, floor 40), no copy change is needed. The listing names no point values.

---

## 6. Permission strings (launch line, `Config/Base.xcconfig` + `Resources/InfoPlist.xcstrings`)

| Key | en + zh-Hans present | Matches code | Note |
|---|---|---|---|
| `NSLocationWhenInUseUsageDescription` | ✓ | ✓ when-in-use only; background recording during a roam or orienteering run you started, and nearby sharing, are both described | Keep. Do not add Always or Always-and-when-in-use keys |
| `NSCameraUsageDescription` | ✓ | ✓ QR, play photo, stamp, post, profile, place claim, AR | — |
| `NSPhotoLibraryAddUsageDescription` | ✓ | ✓ `PHPhotoLibrary.requestAuthorization(for: .addOnly)` | Includes the first-stamp photo |
| `NSPhotoLibraryUsageDescription` | intentionally absent | ✓ reading uses `PHPickerViewController`/`PhotosPicker` (no permission); no `.readWrite`, `PHAsset.fetch` or `.photoLibrary` source in App/Core | `tools/archive_unsigned.py` enforces its absence. Add it only if a full-library read is introduced |
| `NSMicrophoneUsageDescription` | ✓ | ✓ IM voice, NPC voice, role recording, play clip, on-device level meter | — |
| `NSMotionUsageDescription` | ✓ | ✓ `CMPedometer` on view | — |
| Calendar | none needed | `EKEventEditViewController` only (out-of-process, no access request) | Add `NSCalendarsWriteOnlyAccessUsageDescription` only if `requestWriteOnlyAccess` is ever called |
| Tracking / ATT, Contacts, Bluetooth, Health, Speech, Local Network, Face ID | none needed | no use found (`grep` of App, Core) | — |
| WeatherKit | off (`CY_WEATHERKIT_ENABLED = NO`) | — | Needs a portal capability and entitlement before turning on |

---

## 7. App Review notes (paste into App Review Information → Notes)

Based on `fastlane/metadata/review_information/notes.txt` (launch line), updated for r17. Credentials go **only** into the ASC sign-in fields, never into git.

```text
Chein (城瘾) is a real-world city walking game for iPhone. Players pick a story topic and walk its route through real places, chapter by chapter, with a short game at each stop. Two city modes are in this version: City Fog (roam and lift the fog as you walk) and city orienteering (race a route stop by stop).

AGE
The app is for adults (18+). It asks once per device before sign-in.

SIGN IN
You can look around without an account: on the welcome screen tap "Browse as a guest". To play, sign in with the phone number given in the Sign-in fields; the verification code is also there (no SMS is sent to that number). Sign in with Apple is also offered. Password sign-in and WeChat sign-in are not in this build.

TESTING WITHOUT WALKING A CITY
The app uses standard Core Location. On a device, a simulated location (Xcode) or a short walk works; in the Simulator use Features > Location > City Run.
1. City Fog: Roam tab > "Start roaming" > "Agree and turn on" > allow location > tap "Go". The fog lifts along the path. Hold "End roam" for 3 s to finish.
2. City orienteering: Roam tab > "Official routes" > open the route the demo account already owns > play. If you are not near the start, tap "Start another way" > "Finish from home". Stops can be completed with "I've arrived", "Scan to arrive", or their quiz/photo task.

BACKGROUND MODE
Location only, while a roam or orienteering run the player started is active, with the blue location indicator. It stops on pause, finish or sign-out. Authorization is When In Use; the app never asks for Always. No audio background mode.

NO PURCHASES
This version sells nothing and takes no payment of any kind: no In-App Purchase, WeChat Pay, Alipay or Apple Pay, no tips, top-ups, withdrawals or payouts. Tickets, passes and routes appear only for accounts that already own them. Free events can be joined in the app; paid-only events show details without a sign-up button.

USER CONTENT
Square posts, comments, profiles, club posts and chats have Report and Block. Reports are reviewed by our team; blocked users disappear from feeds and chats. Contact: Me > Settings > About.

ACCOUNT DELETION
Me > Settings > Delete account (账号注销). Phone accounts confirm with an SMS code; Sign in with Apple accounts re-authenticate with Apple.

LANGUAGE
Simplified Chinese and English; follows the phone language and can be switched in Settings.

Privacy policy: <OWNER: URL>   Support: <OWNER: URL>
```

### Demo account (placeholder; never commit real values)
| ASC field | Value |
|---|---|
| Sign-in required | Yes |
| User name | `<OWNER: APP_REVIEW_PHONE, 11 digits, set on the production server>` |
| Password | `<OWNER: APP_REVIEW_CODE, 6+ digits>` |
| Account must already have | one owned city-orienteering route, one upcoming ticketed (free) event, one club membership, one post. No payment method |
| Contact first/last name, phone, email | `<OWNER>` |

If build 23 (without the Sign in with Apple entitlement) is ever submitted, add this line: "Please use the phone demo account; Sign in with Apple is not active in this build."

---

## 8. Build warnings, crashes, accessibility

### 8.1 Build and crash
- **No local build:** this container is Linux with no Swift or Xcode. CI: CheinHost on `ui/preview-1220` (run 50829205277, `c8e1a9b7e`) is `BUILD SUCCEEDED` with 0 `warning:` lines in the log. **No CI job builds the full Questify Release target.** `main`'s "Current native checks" are red (run 50534858456, `controls` job). → Agent task in §3.1.
- No crash reports in the repo or CI. The TestFlight build has no testers, so there are no organizer crash logs yet.
- Release config checks on `afc0a425b`: `check_release_preflight` PASS, `archive_unsigned` preflight ok, `check_privacy_manifest` PASS (17 types, tracking off), `check_account_deletion_path` ok, `check_missing_string_keys` 0 missing, `check_log_redaction` PASS, design fixtures excluded from Release (84 sources).

### 8.2 Accessibility (shipped CheinUI, static lint, `tools/check_a11y_lint.py` pointed at `CheinUI/Sources`)
220 findings: 7 unlabeled buttons, 13 tap targets under 44 pt, 200 unlabeled images (many are decorative and only need `.accessibilityHidden(true)`). Per lane: L01 32, L18 22, L08 21, L03 18, L20 16, L06 16, L10 10, L07 10, others ≤ 9. The repo's own `check_a11y_lint.py` scans only `App/` (65 findings there, mostly retired screens). **Not fixed in this lane:** the files are under an active merge queue and no compiler is available here, so blind edits across about 45 files would risk merge conflicts and broken builds. Fix list for the agent (buttons and taps first, per the HIG 44 × 44 pt minimum):

| Location | Kind | Snippet |
|---|---|---|
| `CheinUI/Sources/CheinDesign/CheinComponents.swift:112` | unlabeled-button | `Image(systemName` |
| `CheinUI/Sources/CheinDesign/CheinFormKit.swift:376` | small-tap | `minWidth=30 minHeight=30` |
| `CheinUI/Sources/CheinDesign/CheinLiquidHeader.swift:157` | unlabeled-button | `Image(systemName` |
| `CheinUI/Sources/L01Frame/L01Channel.swift:2134` | small-tap | `minWidth=0` |
| `CheinUI/Sources/L01Frame/L01DSafetyIsland.swift:88` | small-tap | `height=27` |
| `CheinUI/Sources/L01Frame/L01HomeFeed.swift:707` | unlabeled-button | `Image(systemName` |
| `CheinUI/Sources/L01Frame/Widgets.swift:817` | unlabeled-button | `Color.clear` |
| `CheinUI/Sources/L02Discover/MapCity.swift:894` | small-tap | `width=32` |
| `CheinUI/Sources/L02Discover/OfficialOps.swift:735` | small-tap | `minHeight=36` |
| `CheinUI/Sources/L02Discover/Search.swift:147` | small-tap | `width=32` |
| `CheinUI/Sources/L02Discover/TopicActivity.swift:883` | unlabeled-button | `Image(systemName` |
| `CheinUI/Sources/L03RoamLive/RoamMapView.swift:485` | small-tap | `minHeight=28` |
| `CheinUI/Sources/L03RoamLive/RoamNearbyView.swift:441` | small-tap | `width=34 height=31` |
| `CheinUI/Sources/L04Passport/L04SeasonPages.swift:695` | small-tap | `minHeight=32` |
| `CheinUI/Sources/L17Topics/Templates.swift:1117` | small-tap | `height=7` |
| `CheinUI/Sources/L17Topics/TopicsFidKit.swift:427` | small-tap | `height=7` |
| `CheinUI/Sources/L18Publish/TopicEditorKit.swift:225` | unlabeled-button | `Image(systemName` |
| `CheinUI/Sources/L18Publish/TopicEditorScreen.swift:2123` | unlabeled-button | `Image(systemName` |
| `CheinUI/Sources/L19Games/L19Xmas.swift:1697` | small-tap | `width=30 height=30` |
| `CheinUI/Sources/L20Play/Kits.swift:1088` | small-tap | `minHeight=36` |

Reproduce: copy `tools/check_a11y_lint.py`, set `SCAN_ROOTS = ('CheinUI/Sources',)`, and run it from the repo root.

Not checked (needs a device): VoiceOver order on the map pages, Dynamic Type XL/AX5 on CheinUI, Reduce Motion, contrast over live map tiles.

---

## 9. What this lane changed and ran

- Changed: this file only. No code change landed. Two drafts were made and reverted: a `main` money kill switch (it duplicated the launch line's `ReleaseCommerce` and would conflict with it) and a `main` background-mode preflight change (the launch line already enforces `location` only).
- Ran: the Python release checks listed in §8.1 on `afc0a425b` and on `main`; `tools/render_appstore_screenshots.py --check` (passes, but it validates the obsolete plan); GitHub Actions run and log inspection; the a11y lint over CheinUI.
- Not done: simulator screenshots (no macOS here); a Swift build or test run; anything in App Store Connect; any submission.

## 中文总结

L30 只交付文档，没有提交或上传任何内容到 Apple。

1. **最大风险：r17 的 App 车道都基于 `main`，但 `main` 比真正的上架线 `ui/preview-1220`（源自 `native/launch-1217`，TestFlight 23 就出自这里）落后 11504 个提交。** `main` 的 Release 在生产主机上会打开支付、退款、打款和提现，还声明了 audio 后台、iPad 以及旧文案。务必不要从 `main` 归档上架。r17 改动需要回放到上架线，或先把上架线合入 `main`。
2. 上架线源码层面基本合规：v1 不含任何应用内付费（`ReleaseCommerce.v1NoPurchase`）、只有定位后台模式、Apple 登录、账号注销、举报和拉黑、出口合规 false、隐私清单，且只支持 iPhone。
3. 后端缺失：账号注销时没有调用 Apple 的 `auth/revoke` 撤销 Apple 登录令牌（B8），需要后端补上，业主通过服务器环境变量提供 Apple 密钥。待业主处理：构建 24 的签名（设备、App Group、描述文件）、隐私政策和支持 URL、审核演示账号、ICP 备案号、18+ 年龄分级、主类别（建议「旅游/生活」，避开游戏版号问题）、版权方名称。
4. 截图必须用 CheinHost（`--page`）从现行 CheinUI 渲染，旧的 `d2-*` 夹具已退役。上传 6.9 英寸 1320×2868，每种语言 10 张，顺序和中英文配文见第 4 节。5.5 英寸无 iOS 17 模拟器，交给 ASC 自动缩放。
5. 无障碍：在 CheinUI 静态扫描出 220 条（7 个按钮缺标签、13 处点击区域小于 44pt），清单见 8.2 节。本车道无编译器，且相关文件在合并队列中，所以未改动。
