# QA sample audit — 2026-12-19

Branch `qa/sample-audit-1219` (from `origin/fix/debug-default-test-host`), lane qa-sample-audit.

Scope: every CheinUI lane (L01–L20, CheinDesign), checked for sample or demo literals that can render while a live provider is registered. A literal is either wired to the contract's live field or, when the contract has no such field, hidden or replaced with the empty or unavailable state. Samples remain only in previews and when no provider is registered (CheinHost, tests). Paths are relative to `CheinUI/Sources/`, and line numbers point at the fix on this branch.

L17Topics/Catalog.swift navigation was not touched. Compile ran only through `cheinui-compile.yml` (no local xcodebuild, no simulator).

## Findings

| File:line | What showed while live | Fix |
|---|---|---|
| L01Frame/L01PostFeed.swift:281-293 | Post-feed store card: sample city, "5 个主题", three sample theme chips | Hidden; title is 城市通票 |
| L02Discover/OfficialOps.swift:74,324,517 | Official inbox, mine and organizer console were sample pages | `CheinUnavailable` when live (no contract read) |
| L02Discover/TopicActivity.swift:570 | Links into those sample console pages | Hidden when live |
| L02Discover/Square.swift:202 | Square post opened with sample like count and comments | Starts at 0 and empty when live |
| L05Journey/JourneyPromo.swift:16 | Sample promo body before the live read | Skeleton until loaded |
| L05Journey/AlbumStamps.swift:150, AlbumBadges.swift:113, AlbumObjects.swift:30 | Sample stamps, badges and object cards before the read | Empty when live |
| L06Messages/PostViews.swift:1025 | Catalog post id under a live provider opened a sample post | `gone` state |
| L06Messages/PostViews.swift:1695,1875 | Compose: sample drafts, schedule, place, event and club pickers | Hidden when live |
| L08Clubs/L08OpPages.swift:1912 | AI plan page fell back to the two sample plans | Empty when live |
| L12Passes/*Screen.swift:~21-30 | Pass, market, library, participation, membership and order screens rendered sample rows before the first read | Start in `loading` when live |
| L12Passes/ParticipationDetailScreen.swift:158-842 | Sample stop progress, clues, badge, score, role score, scan, signup edit, support, score share, ¥39 cancel copy | Wired: record kind, status, address, verify, ticket-detail. Hidden: the rest. Cancel goes through the order (`L12Copy.liveCancelVia/Body`) |
| L13Orders/OrderDetailView.swift:145-536 | Refund request time, return channel, progress timeline with sample times, 下一期 link, policy quoting a sample deadline | Hidden; neutral `refundPolicyLive` |
| L13Orders/RefundView.swift:298 | Sample no-fee line | Hidden when live |
| L13Orders/TicketViews.swift:931,1872 | Companion-seat and invite pills (sample friends); used ticket's sample entry time and gate | Hidden when live |
| L13Orders/TicketViews.swift:251-274, CouponViews.swift:602 | Apple Wallet tool: sample pass face, pretend "已添加" toast | Tool hidden when live (`showsWallet`) |
| L14Wallet/L14Funds.swift:296-314 | withdraw-apply showed sample ¥320 / ¥128.5 / ¥1688 balances | "—" when live (no balance read) |
| L15Account/Catalog.swift:109 | Another member's profile rendered the sample member | `missing-param` when live |
| L15Account/AccountSupport.swift:375 | Hub seeded the sample profile and sample participants | Empty when live |
| L15Account/FollowListScreen.swift:215, MarketingScreen.swift:27, PrivacyScreen.swift:419 | Sample people, merchants and media before the read | Empty when live |
| L15Account/SettingsScreen.swift:265, AboutScreen.swift:217, DeregisterScreen.swift:339 | Sample 23.4 MB cache, version 1.0.0 (1209), deregister run time | "—" when live |
| L15Account/DeregisterScreen.swift:481 | Sample blockers (¥36.50, Bund Night Walk sign-up, club owner) | Hidden when live |
| L15Account/ProfileEditScreen.swift:274,445 | Live `hasContactQR` showed the sample QR picture | No picture; row reads 已上传 |
| L16Growth/AppealPage.swift:24, BadgesPage.swift:121, InvitePage.swift:31, GrowthPages.swift:65,613,618, ComplaintPage.swift:54, ReportPages.swift:1737 | Sample appeals, wall, invitees, featured badges, board, my rank, complaint topics, reports before the read | Empty when live |
| L16Growth/InvitePage.swift:130 | Earn card showed sample "+120 积分 · 阿柚" before the read | Shown only with a live earned row |
| L16Growth/GrowthPages.swift:57, BadgesPage.swift:417 | Growth Lv.6 card and sample 3D badge before the read | Start in `loading` when live |
| L17Topics/Topics.swift, TopicsFidKit.swift, Data.swift | Topic detail: sample runs, ticket count, merchants, sessions, brands, teams, reviews, cast, 3.2 km, fake QR, sample chapters | Wired to topic fields where present; else hidden; sample id → missing-param |
| L17Topics/Templates.swift, TemplatesFidPreview.swift | Template rating, review count, version, badge chips | Hidden when live |
| L17Topics/Projects.swift, ProjectsFidSheets.swift, Sheets.swift, Earnings.swift | Audit timelines with invented times, list metrics, earnings cards; clubs/merchants/customers/broadcast/QR/payee/reviews/appeal sheets | `liveAuditRows` / `liveRejectReason`; metrics hidden; sample-only sheets → `L17SampleOnlySheet` |
| L18Publish/TopicEditorScreen.swift:96 | New topic draft started with sample cast (苏禾, 老周) and 记者 identity (could be submitted) | Empty when live |
| L18Publish/PublishActivityScreen.swift:1707-1720 | Sample category, game and collaborator lists before the read; live games used sample game covers | Empty when live; neutral cover |
| L18Publish/TopicMerchantScreen.swift:56, TopicMerchantApplyScreen.swift:94 | Sample topic, chapter and node for a frame before the merchant gate | Start in `loading` when live |
| L20Play/Poi.swift:238,349,450 | Before the place loads: sample 步高里 photo task and quiz (continuable to a medal), sample medal caption | Skeleton when live; caption non-live only (crit-play file, minimal) |
| L17Topics/Topics.swift:385,965 (QA-020) | 游玩记录 · 2 次 / 第 12 名 row and its history link, still shown under a provider when the page state was not normal/route | Hidden whenever a provider is registered (`L17Live.isLive`) |
| L08Clubs/ClubDetail.swift:2939-3040 (QA-037) | Club share poster: 26 成员 / 4 活动 / 3 路线, CY-BUND code, 新人首单立减 10 元 promo, fake 保存到相册 | Wired: `club.members`, live event count. Hidden: routes stat, QR/code/promo block, fake save |
| L15Account/SettingsScreen.swift:46 (QA-038) | 设置 → AI 对话记录 opened three sample conversations (AI is off in v1) | Entry hidden when live |
| L15Account/DeregisterScreen.swift:567 (QA) | Deletion form ticked 余额已结清 / 无进行中订单 / 无商家俱乐部身份 for everyone | Live: one line, 暂未发现阻止注销的事项 (backed by `.form`); the real blockers already come from `.blocked` |

Lanes with no change needed: L03RoamLive, L04Passport, L07Discord (hosted: `unavailableTitle`), L09ClubOffice, L10Teams, L11Checkout (hosted: `L11UnavailableCheckout`), CheinDesign (only previews and generic UI copy).

## Unresolved

These are owned by another lane or need a contract field.

- **L19Games (crit-play):**
  - Monopoly, city-fog, orienteering and the xmas pages still render the local game when hosted (entry via L20 Hub and L01 home). This is the play-session item already listed in docs/questify-2026/RELEASE_SAMPLE_AUDIT.md.
  - play-session without a scope keeps the local game in DEBUG on purpose (Release gates it).
- **L20Play (crit-play):**
  - play-hub, play-kit and play-sensor render natively when hosted, and Arrive still fakes recognition.
  - Live play-circle forwards into play-session `free`.
  - These are open item 11 in RELEASE_SAMPLE_AUDIT.md.
- **Share sheet and result screens (crit-result):**
  - L17's fake share toasts and the L11Checkout/Chrome.swift share targets.
- **L10Teams team share poster (crit-sample: team create):**
  - `Support.swift` ~1745 still shows the TEAM-7K3Q-9M code and the 新人首单立减 10 元 line.
  - It is the same poster pattern as QA-037, but this file was left to its owner.
- **Report/block (crit-safety):**
  - L16 report detail still builds `L16Library.report(id:)` for a frame before its read. Only the list fallback was touched here.
- **L18Publish:**
  - publish-activity's place picker is a fixed list of five Shanghai prototype places, and live submits the picked name.
  - It needs a live place or POI source in the contract.
  - The collaborator box shows the self row as 探索者 with the sample avatar. There's no self name in the contract.
- **L17Topics:**
  - The L17TdRouteMap schematic.
  - Template-rule heuristics.
  - The "No.%03d" index.
  - Chapter pictures.
  - Checkout's 探索者 name (non-live only).
- **L01Frame:**
  - impact-memory bridges to its old screen.
  - widgets-gallery is unreachable.
- **One-frame flashes:**
  - Some screens still start in `normal` and switch to loading inside `.task`, e.g. L09 Settlement.
  - Lanes fixed here start in `loading` or use empty fallbacks. The rest are low risk but should follow the same pattern.
- **L12:**
  - The support number 400-820-1314 is unverified. It's hidden when live.
- **L13:**
  - The wallet tool's accessibility hint still contains sample ticket text.
  - The tool is hidden when live, so the hint only appears in previews.
- **Contract checks:**
  - pytest isn't available locally, so they weren't run.
  - No new contract IDs or literals were added beyond zh/en copy.
