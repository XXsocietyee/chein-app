# G8-pages · mine-settings (我的 / 设置 / 关于 / 营销消息与优惠券)

MP = `/home/user/chengyin/chengyinhub-xcx` at `origin/feature/wave2-integrated-1130` (paths relative to it). App paths are
relative to the repo root; line numbers are those on `parity/g8-pages` (cc5c60c83) plus this lane's commits. Prior work
`docs/parity-g2/pages-player.md` was re-verified: the G2 关于 fixes (隐私保护指引, Lucide ISC) and the mp-mine / mp-settings
r3 work (cy-profile tabs, shezhi order) are already on the branch, so those rows are SAME here.

Strings: `tools/g8_pages_strings/mine-settings.json` → `Resources/Localizable.xcstrings` (includes the zh change of the
existing key `account.mine.tab.projects` 项目 → 我的). Existing `MemberProfile.xcstrings` keys reused: `member.card.streak`
连续探索：, `member.card.days` 天. Guard: `Tests/ContractChecks/test_g8_pages_mine_settings.py`.

## 我的 (pages/member/index/index → subpackageMember/components/cy/profile viewer="self" → App/AccountView.swift, App/MemberHomeHeader.swift; signed out App/WelcomeView.swift)

Look/theme: no look; platform `theme-dark` (member/index/index.wxml:2; profile/index.wxml:6 `pc-player`). App
`.cyDomainPageBackground()` (AccountView.swift:97) under the player domain; signed-out state now uses the same page token
(WelcomeView.swift:104).

| MP | App | verdict |
|---|---|---|
| Signed out `cy-empty kind="no-permission" title="登录后查看我的主页"` (member/index/index.wxml:6) | ContentUnavailableView `fixr9.ap.mine.signedOutTitle` (WelcomeView.swift signedOutMine) | SAME |
| Signed out CTA `登录` (index.wxml:6) | `fixr9.ap.mine.signIn` 登录 → LoginView(.player) | SAME |
| no-permission illustration | SF Symbol in ContentUnavailableView | NATIVE-EQUIVALENT: system empty state, same title/CTA |
| Signed out bg theme-dark `--cy-color-bg-page` (index.wxml:2) | was `systemBackground`; now `.cyDomainPageBackground()` (WelcomeView.swift:104) | FIX fixed: theme-dark page token |
| Signed out consumer tabBar (index.wxml:8) | native TabView | NATIVE-EQUIVALENT: system tab bar |
| Settings glyph `icon_set.png` top-left (profile/index.wxml:16-18; left only because of the WeChat capsule) | toolbar `iconSet` 设置 (AccountView.swift:112-115) | NATIVE-EQUIVALENT: trailing toolbar item, no capsule on iOS |
| Nav title `主页` (profile/index.wxml:23) | `.cyRootHeader(.mine)` 我的 (AccountView.swift:99) | FIX blocked: owner design hand-off r1 PL-11 chose the tab label 我的 |
| Hero bg mer1.jpg (index.wxml:7-8) | `MPAsset.BannerCover.subpackageMemberImagesMer1` (MemberHomeHeader.swift:53) | SAME |
| Avatar + pen → 编辑个人资料 (index.wxml:44-51) | avatarControl (MemberHomeHeader.swift:58) | SAME |
| Name `_displayName`, fallback 城瘾玩家 (index.wxml:56) | `member.card.name` / `member.card.defaultName` (MemberHomeHeader.swift:60-62) | SAME |
| — | contract greeting line (MemberHomeHeader.swift:63-66) | FIX blocked: owner — app-only server greeting of the contract lane |
| `roleBadge` (index.wxml:64) | none | FIX blocked: needs the MP roleBadge component/art (new component) |
| Level art group2..5 (index.wxml:65-68) | `AccountPublishLevelBadge` (MemberHomeHeader.swift:70-72) | SAME |
| `Lv.N 城市探索者` only when growthLevel > 0 (index.wxml:69) | was always shown (`Lv.—` unknown); now `if let knownLevel, knownLevel > 0` (MemberHomeHeader.swift:73-78) | FIX fixed |
| City with gps icon, hidden when empty/`—` (index.wxml:74) | `if let cityName` (MemberHomeHeader.swift:85) | SAME |
| ··· more (public view only in MP; self has none) (index.wxml:125) | moreButton → 个人主页 / 个人资料 (MemberHomeHeader.swift:95; AccountView.swift:257-261) | FIX blocked: owner — app-only menu kept by mp-mine r3 |
| 好友/关注/粉丝, hidden when all 0 (index.wxml:82-88) | `if showsCounters` (MemberHomeHeader.swift:118) | SAME |
| 票夹 primary (index.wxml:109-112) | actionRow 开始探索 + 票夹 (MemberHomeHeader.swift:130, :177) | SAME |
| Self-player primary 开始探索 (index.js:875, :1636) | `member.card.startExplore` → roam (AccountView.swift:65) | SAME |
| — | MemberRecordsSection (distance · walks · stamps, badge row) above the tabs (AccountView.swift:68-74) | FIX blocked: owner — P44 app-only records block |
| Tabs 我的 · 帖文 · 成就 · 关于 (index.wxml:151; index.js:47-52 `projects: '我的'`) | segmented Picker (AccountView.swift:76-83) | NATIVE-EQUIVALENT: segmented control for cy-tabs fill |
| First tab label `我的` (index.js:48) | was `account.mine.tab.projects` 项目; now 我的 (AccountView.swift:424) | FIX fixed: MP copy |
| 我的订单 + arrow, horizontal cards (index.wxml:157-181) | `ProfileAccountLinks(part: .orders)` 我的订单 rows (AccountView.swift:214) | NATIVE-EQUIVALENT: list rows to the same order list |
| 我的项目 + 待处理 N + 管理全部 (index.wxml:184-211) | ProfileSelfProjectsEntry (AccountView.swift:217) | SAME |
| 视频悬赏 (index.wxml:215-217) | `MPParityAccountLinks(part: .bounty)` (AccountView.swift:220) | SAME |
| 我的资产 / 账户余额, folds at ¥0.00 with no ledger (index.wxml:222-234) | `wallet.assets` + MemberAssetsBalanceRow (AccountView.swift:221-227) | SAME |
| 通行证与礼品 (index.wxml:239-241) | MPPassAssetsLink (AccountView.swift:229) | SAME |
| 俱乐部工作台 / 经营团队 (index.wxml:242-256) | club workbench in Clubs tab; merchant team behind merchantCenterEnabled | FIX blocked: club lane / merchantCenterEnabled gate |
| 帖文: composer 有什么新鲜好玩的分享吗？ → feed → 还没有帖文 (index.wxml:260-285) | OwnProfileComposerHost, ProfileAuthorPostsSection, OwnProfileClubPostsSection (AccountView.swift:242-246) | SAME |
| 成就: G 积分 → points history; 如何获取积分 (index.wxml:291-301) | MemberAchievementMetricsSection points + `member.card.pointsHelp` (MemberHomeHeader.swift:690-707) | SAME |
| 连续探索：N天 (MP header, index.wxml:75) | 成就 streak row was 连续打卡天数; now 连续探索： + N天 (MemberHomeHeader.swift:712-719) | FIX fixed: MP copy |
| 总积分排名 card / 累计打卡 N 处 / 本周 +EXP / 查看详情 (index.wxml:303-322) | 累计打卡 row + 成长中心 link (MemberHomeHeader.swift:720-725; AccountView.swift:268) | NATIVE-EQUIVALENT: same facts and destination as rows (rank number is GrowthCenter lane) |
| 收集册 (index.wxml:327-331) | `account.section.collection` 收集册 (AccountView.swift:286) | SAME |
| Pile 勋章 (index.wxml:340) | was 我的徽章; now `g8.mine.collection.medals` 勋章 (ProfileAccountLinks.swift:47-49) | FIX fixed: MP copy |
| Pile 邮票 (index.wxml:348) | PassportOverviewSection stamps `passport.stamps.title` 印章 (AccountView.swift:276) | FIX blocked: Roam/Stamp lane copy |
| Pile 藏品 (index.wxml:356) | `objects.title` 藏品 (AccountView.swift:289) | SAME |
| 关于: 个人介绍 / 编辑 / 还没有个人介绍 (index.wxml:500-507) | MemberAboutSection `social.introduction` (MemberHomeHeader.swift:517-523) | SAME |
| 兴趣标签 / 添加兴趣 (index.wxml:510-516) | `social.interests`, `member.about.addInterest` (MemberHomeHeader.swift:525-534) | SAME |
| 加入时间 (index.wxml:524) | `profile.about.joinDate` (MemberHomeHeader.swift:539) | SAME |
| 探索与更多 → 我的优惠券 (index.wxml:536-540) | AccountCollectionAccountLinks coupons (AccountView.swift:302) | SAME |
| 探索与更多 → 邀请好友 (index.wxml:541-545) | `account.inviteFriends` → player code (AccountView.swift:316) | SAME |
| 当前权益 (index.wxml:548) | `member.benefits.title` (MemberHomeHeader.swift:590) | SAME |
| Benefit rows (index.js:65-79) | MemberBenefit rows; Release hides locked merchant-only rows (MemberHomeHeader.swift:577) | FIX blocked: Lane G merchantCenterEnabled |
| Row line icon, greyed when locked, trailing lock (index.wxml:550-557) | was green tick / lock; now per-kind SF Symbol, trailing `lock` (MemberHomeHeader.swift:605-640) | FIX fixed |
| enablePullDownRefresh | `.cyRefreshable` (AccountView.swift:96) | NATIVE-EQUIVALENT |
| — | app-only rows after MP sections (个人主页, 关注列表, 本地封面, 消息, 私人主页 …) (AccountView.swift:329-370) | FIX blocked: owner — shipped native features (GATED-owner, docs/parity-g2) |

## 设置 (pages/shezhi/shezhi → App/SettingsView.swift, App/SettingsSupportSections.swift, App/SettingsAccountEntries.swift)

Look/theme: no look; platform `theme-dark` (shezhi.wxml:1). App `.themeDomain(.player)` (SettingsView.swift:352).

| MP | App | verdict |
|---|---|---|
| theme-dark (shezhi.wxml:1) | `.themeDomain(.player)` (SettingsView.swift:352) | SAME |
| nav + cy-page-title 设置 (shezhi.wxml:5-7) | `appNavigationTitle("settings.title")` (SettingsView.swift:329) | NATIVE-EQUIVALENT: navigation title |
| — | `.searchable` (SettingsView.swift:326) | NATIVE-EQUIVALENT: iOS Settings search |
| 个人资料 row (shezhi.wxml:14) | accountHeader card (SettingsView.swift:221) | NATIVE-EQUIVALENT: iOS account row |
| Signed out 登录后查看账号信息 (shezhi.wxml:14) | `member.settings.signedOut` (SettingsView.swift:80) | SAME |
| 成为俱乐部主理人 / 成为商家 (shezhi.wxml:18-19) | SettingsIdentityApplicationEntries (SettingsView.swift:222) | SAME |
| 城瘾玩法 (shezhi.wxml:20) | `social.guide.title` (SettingsView.swift:230) | SAME |
| 我的收藏 (shezhi.wxml:21) | ProfileSettingsFavoritesEntry (SettingsView.swift:233) | SAME |
| 邀请与收益 (shezhi.wxml:22) | SettingsInvitePromoEntry (SettingsView.swift:235) | SAME |
| 隐私与定位 (shezhi.wxml:23) | SettingsPrivacyLocationEntry (SettingsView.swift:243) | SAME |
| — | 位置共享 row inside the MP group (SettingsView.swift:245) | FIX blocked: owner — app-only row placed by mp-mine r3 |
| AI 对话记录 (shezhi.wxml:24) | NPCChatDataReadSettingsEntry (SettingsView.swift:247) | SAME |
| 营销消息与优惠券 (shezhi.wxml:25) | AccountComplianceMarketingSettingsEntry (SettingsView.swift:248) | SAME |
| 帖文处置与申诉 (shezhi.wxml:27) | SettingsPostGovernanceEntry (SettingsView.swift:249) | SAME |
| 投诉建议 (shezhi.wxml:30) | ProfileComplaintPreparationLink (SettingsView.swift:255) | SAME |
| 我的申诉 (shezhi.wxml:31) | MemberScoreAppealSettingsEntry (SettingsView.swift:257) | SAME |
| — | 我的举报 row between 我的申诉 and 发票 (SettingsView.swift:258-263) | FIX blocked: owner — app-only row placed by mp-mine r3 |
| 发票 (shezhi.wxml:32) | was 我的发票; now `g8.settings.invoice` 发票 (SettingsInvoiceEntry.swift:23-24), userInvoice-gated | FIX fixed: MP copy |
| 用户服务协议 (shezhi.wxml:33) | `followingMPShezhiOrder` → only 用户服务协议 (SettingsSupportSections.swift:18, :38-50) | SAME |
| — (no title) | group header 法律文档 over that one row (SettingsSupportSections.swift:38) | NATIVE-EQUIVALENT: grouped-list header |
| 账号注销 (shezhi.wxml:34) | AccountComplianceSettingsSection cancellation (SettingsSupportSections.swift:51-53) | SAME |
| 账号注销 mono row | red destructive row | NATIVE-EQUIVALENT: HIG destructive role |
| 关于 (shezhi.wxml:35) | `settingsNative.about.title` (SettingsSupportSections.swift:65-73) | SAME |
| Nothing between 关于 and 退出账号 | app-only rows after 关于 (声音, 队伍, 工单, creator, 通知, 地区, 语言, 安全) (SettingsSupportSections.swift:75-80; SettingsView.swift:271-306) | FIX blocked: owner — keep/remove (GATED-owner, docs/parity-g2) |
| 退出账号 (shezhi.wxml:42-47) | SettingsSignOutEntry `settings.signOut` (SettingsView.swift:317) | SAME |
| Logout confirm + server-first (shezhi.js:302-357) | memberSignOutConfirmation (SettingsAccountEntries.swift) | SAME |
| mono row icons | SettingsTileLabelStyle tiles | NATIVE-EQUIVALENT: iOS Settings tiles |
| 用户服务协议 sheet / 隐私与定位 half sheet (shezhi.wxml:50-52) | pushed pages | NATIVE-EQUIVALENT: push in the settings stack |
| Merchant view 品牌中心 / theme-merchant (shezhi.wxml:1, :14) | behind merchantCenterEnabled | FIX blocked: merchantCenterEnabled gate |

## 关于 (pages/shezhi/about/index → App/SettingsAboutView.swift)

Look/theme: no look; platform `theme-dark` (about/index.wxml:1). App `.cyDomainPageBackground()` (SettingsAboutView.swift:103).

| MP | App | verdict |
|---|---|---|
| theme-dark (about/index.wxml:1) | `.cyDomainPageBackground()` (SettingsAboutView.swift:103) | SAME |
| cy-page-title 关于 (about/index.wxml:7) | `.cyPageTitle` (SettingsAboutView.swift:104) | NATIVE-EQUIVALENT: navigation title |
| Logo (about/index.wxml:11) | `cyLogoMark` (SettingsAboutView.swift:26) | SAME |
| 城瘾 (about/index.wxml:12) | appName (SettingsAboutView.swift:31) | SAME |
| 版本 {{version}} (about/index.wxml:13) | 版本 fact row (SettingsAboutView.swift:38-39) | NATIVE-EQUIVALENT: LabeledContent |
| aigcFilingNo (about/index.wxml:14) | AIGCFilingNumberText footer (SettingsAboutView.swift:41) | NATIVE-EQUIVALENT |
| — | 运营地区 row (SettingsAboutView.swift:40) | FIX blocked: owner — app-only market display |
| — | 我的二维码 only with a real code (SettingsAboutView.swift:97) | NATIVE-EQUIVALENT: hidden in production |
| No section titles | 本应用 / 法律与隐私 headers | NATIVE-EQUIVALENT: grouped headers |
| 用户服务协议 (about/index.wxml:18) | legal row (SettingsAboutView.swift:44-52) | SAME |
| 隐私保护指引 (about/index.wxml:19) | `settingsNative.about.privacyGuide` (SettingsAboutView.swift:49) | SAME |
| 联系我们 open-type=contact (about/index.wxml:20) | phone + copy / support page (SettingsAboutView.swift:61-92) | NATIVE-EQUIVALENT: no WeChat customer service on iOS |
| 素材署名 (about/index.wxml:26) | `settingsNative.attribution.title` (SettingsSupportSections.swift:191) | SAME |
| game-icons block (about/index.wxml:28-29) | Core/SettingsAboutContracts.swift:28-29 | SAME |
| 复制来源地址 · game-icons.net (about/index.wxml:30) | copy button 复制 game-icons.net 来源地址 | NATIVE-EQUIVALENT |
| ansimuz block (about/index.wxml:34-35) | Core/SettingsAboutContracts.swift:30-31 | SAME |
| 复制来源地址 · ansimuz.itch.io (about/index.wxml:36) | copy button | NATIVE-EQUIVALENT |
| Lucide ISC block (about/index.wxml:40-42) | Core/SettingsAboutContracts.swift:33-35 | SAME |
| Lucide has no copy link (about/index.wxml:42 plain text) | copy button for lucide.dev/license | NATIVE-EQUIVALENT: extra copy affordance, same text |
| 龙藏体 Long Cang · OFL credit (about/index.wxml:46-47) | none | FIX blocked: the app does not bundle the LongCang font |

## 营销消息与优惠券 (pages/shezhi/marketing/index → components/marketing-consent → App/AccountComplianceViews.swift)

Look/theme: no look; platform `theme-dark` (marketing/index.wxml:1). App `.themeDomain(.player)` (AccountComplianceViews.swift:333).

| MP | App | verdict |
|---|---|---|
| theme-dark (marketing/index.wxml:1) | `.themeDomain(.player)` (AccountComplianceViews.swift:333) | SAME |
| Settings navigateTo (shezhi.js:224-228) | NavigationLink push (AccountComplianceViews.swift:225-235) | SAME |
| cy-page-title 营销消息与优惠券 (marketing/index.wxml:9) | `.cyPageTitle(compliance.marketing)` (AccountComplianceViews.swift:336) | NATIVE-EQUIVALENT |
| No intro | no ComplianceHeader for marketing | SAME |
| access-gate login (marketing/index.wxml:3) | reached from signed-in Settings only | NATIVE-EQUIVALENT |
| 正在加载… (marketing-consent/index.wxml:2) | was 加载中…; now skeleton label `g8.marketing.loading` (AccountComplianceViews.swift:303-304) | FIX fixed |
| 营销同意状态加载失败 · sub · 重试 (index.wxml:4) | marketingIssue (AccountComplianceViews.swift:462-479) | SAME |
| No standing refresh row | was a permanent 刷新状态 row; now only while an earlier change is unconfirmed (AccountComplianceViews.swift:885-892) | FIX fixed |
| 还没有商家消息 (index.wxml:6) | ContentUnavailableView `compliance.marketing.empty` (AccountComplianceViews.swift:843-847) | SAME |
| Head logo/initial + name (index.wxml:11-14) | merchantMark + name (AccountComplianceViews.swift:861-866) | SAME |
| Name fallback 商家 (index.js:96) | `compliance.merchant` | SAME |
| 站内活动消息 / 商家优惠券 switches (index.wxml:16-27) | Toggles `compliance.channel.*` (AccountComplianceViews.swift:869-880) | SAME |
| Switches disabled while saving (index.wxml:18) | `.disabled(review == nil)` | SAME |
| cy-switch | system Toggle | NATIVE-EQUIVALENT: UISwitch |
| Toast 已同意 / 已退订 (index.js:78) | `compliance.marketing.toast.*` (AccountComplianceViews.swift:916) | SAME |
| 营销同意状态未更新 · sub (index.wxml:30-31) | marketingIssue title when loaded (AccountComplianceViews.swift:462-465) | SAME |
| POST only (index.js:58-65) | also GETs `/marketing-consents/result` (absent in backend) | FIX blocked: backend (BLOCKED-backend + GATED-owner, docs/parity-g2) |
| — | unconfirmed / unresolved / receipt notices (AccountComplianceViews.swift:850-859) | FIX blocked: owner — safety copy of the gated write journal |
| — | offline write banner footer (AccountComplianceViews.swift:896) | NATIVE-EQUIVALENT |

## For other lanes

- Roam/Stamp lane: 成就 → 收集册 邮票 is drawn by PassportOverviewSection titled `passport.stamps.title` 印章; MP 邮票
  (profile/index.wxml:348).
- Owner: app-only rows inside the MP settings groups (位置共享, 我的举报) and after 关于; app-only 我的 records block,
  ··· menu and rows after the MP 关于 sections.

## Summary

SUMMARY | 我的 | SAME=24 | NATIVE=7 | FIXED=6 | BLOCKED=9
SUMMARY | 设置 | SAME=17 | NATIVE=7 | FIXED=1 | BLOCKED=4
SUMMARY | 关于 | SAME=9 | NATIVE=9 | FIXED=0 | BLOCKED=2
SUMMARY | 营销消息与优惠券 | SAME=11 | NATIVE=4 | FIXED=2 | BLOCKED=2
