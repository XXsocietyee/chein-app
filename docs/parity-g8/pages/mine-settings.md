# G8-pages · mine-settings (我的 / 设置 / 关于 / 营销消息与优惠券)

MP = `/home/user/chengyin/chengyinhub-xcx` at `origin/feature/wave2-integrated-1130` (paths relative to it). App paths are
relative to the repo root. Line numbers are those of this lane's last commit. Prior work: `docs/parity-g2/pages-player.md`
(lives on the G2 branch only; it is not in this tree). Several G2 fixes it lists as done (a6d2ac79d: 关于 → 隐私保护指引,
Lucide ISC credit) were **no longer in the current tree** and are re-applied here.

Strings: `tools/g8_pages_strings/mine-settings.json` → `Resources/Localizable.xcstrings`. Existing table keys reused:
`MemberProfile.xcstrings` (`member.card.streak` 连续探索：, `member.card.days` 天). Guard:
`Tests/ContractChecks/test_g8_pages_mine_settings.py` (underscore, so `python3 -m unittest` can import it).

## 我的 (pages/member/index/index → subpackageMember/components/cy/profile viewer="self" → App/QuestifyApp.swift:408-412 mineTab → PassportView → App/AccountView.swift, App/MemberHomeHeader.swift; signed out App/WelcomeView.swift)

Look/theme: no look; platform `theme-dark` (member/index/index.wxml:2, profile/index.wxml:6 `pc-player`). App:
`.themeDomain(.player)` + `.cyDomainPageBackground()` (palette `bgPage`), AccountView.swift:198; signed-out state now also
uses `cyDomainPageBackground` (WelcomeView.swift:90).

| MP | App | verdict |
|---|---|---|
| Signed out: `cy-empty kind="no-permission" title="登录后查看我的主页"` (member/index/index.wxml:6) | `ContentUnavailableView` `fixr9.ap.mine.signedOutTitle` 登录后查看我的主页 (WelcomeView.swift:77) | SAME |
| Signed out CTA `登录` → loginToRead (index.wxml:6) | `fixr9.ap.mine.signIn` 登录 → LoginView(.player) (WelcomeView.swift:84) | SAME |
| Signed out `no-permission` illustration (cy-empty) | SF Symbol `person.crop.circle.badge.questionmark` in ContentUnavailableView (WelcomeView.swift:77) | NATIVE-EQUIVALENT: system empty-state view, same title/CTA |
| Signed out page bg = theme-dark `--cy-color-bg-page` (index.wxml:2) | was `Color(uiColor: .systemBackground)`; now `.cyDomainPageBackground()` (WelcomeView.swift:90) | FIX fixed: theme-dark page token |
| Signed out `tabBar mode="consumer" dark` (index.wxml:8) | native TabView bar (QuestifyApp.swift mineTab) | NATIVE-EQUIVALENT: system tab bar |
| Nav: settings glyph `icon_set.png` top-left (profile/index.wxml:16-18; left only because of the WeChat capsule) | toolbar trailing `AccountPublishMPGlyph(iconSet)` 设置 (AccountView.swift:207-217) | NATIVE-EQUIVALENT: iOS puts the secondary action trailing; no capsule on iOS |
| Nav title `主页` (profile/index.wxml:23) | `.cyRootHeader(.mine)` → 我的 (AccountView.swift:200) | FIX blocked: owner design hand-off r1 PL-11 fixed the root title to the tab label 我的 |
| Hero bg `heroImg` default mer1.jpg (index.wxml:7-8) | `MPAsset.BannerCover.subpackageMemberImagesMer1` header image (MemberHomeHeader.swift:41-48) | SAME |
| Avatar ring + pen badge → 编辑个人资料 (index.wxml:44-51) | avatarControl, `icon_pen`, label 编辑个人资料 (MemberHomeHeader.swift:225-245) | SAME |
| Name `_displayName`, fallback 城瘾玩家 (index.wxml:56, :268) | `member.card.name`, `member.card.defaultName` 城瘾玩家 (MemberHomeHeader.swift:52-54, :202-205) | SAME |
| — (no greeting line) | contract greeting line (MemberHomeHeader.swift:55-60), only with `AccountPublishContractLane` installed | FIX blocked: owner — server greeting of the contract lane; app-only |
| `roleBadge` (index.wxml:64) | none | FIX blocked: needs the MP roleBadge component/art (no asset in App/Assets.xcassets); new component |
| Level art `group2..5.png` by levelId (index.wxml:65-68) | `AccountPublishLevelBadge.image(levelID:)` (MemberHomeHeader.swift:63-65) | SAME |
| `Lv.N 城市探索者` only when `growthLevel > 0` (index.wxml:69) | was always shown (`Lv.—` when unknown); now only for a known level > 0 (MemberHomeHeader.swift:66-71) | FIX fixed: hidden while unknown/0 |
| City line with gps icon, hidden when empty or `—` (index.wxml:74) | was `—` placeholder; now `if let cityName` (MemberHomeHeader.swift:78-83, :138-141) | FIX fixed: hidden without a city |
| `连续探索：{{streakDays}}天` once metrics ready (index.wxml:75) | was 连续打卡天数 + N; now `member.card.streak` 连续探索： + N + `member.card.days` 天 (MemberHomeHeader.swift:89-97) | FIX fixed: MP copy |
| Stats 好友/关注/粉丝, row absent when all three are 0 on self (index.wxml:82-88, 1121 N5) | was always shown; now `if showsStats` (MemberHomeHeader.swift:104-112, :131-135) | FIX fixed: hidden when all 0 |
| Stat labels 好友 / 关注 / 粉丝 (index.wxml:83-87) | `member.card.friends/following/fans` (MemberHomeHeader.swift:106-110) | SAME |
| `票夹` primary button, coupon icon (index.wxml:109-112) | full-width borderedProminent 票夹 (MemberHomeHeader.swift:113-121) | SAME |
| Tabs `我的 / 帖文 / 成就 / 关于` cy-tabs fill (index.wxml:151; index.js:47-52) | grouped Form sections, no tab strip (AccountView.swift:38-195) | FIX blocked: owner — replacing the shipped Passport list with the cy-profile tab layout (GATED-owner in docs/parity-g2) |
| 我的订单 + arrow, horizontal cover cards (index.wxml:157-181) | section 我的订单 with rows 我的订单 / 参与人信息 (AccountView.swift:55; ProfileAccountLinks.swift:21-39) | FIX blocked: card rail is part of the tab-layout decision (same entry/destination exists) |
| 我的项目 + 待处理 N badge + 管理全部 (index.wxml:184-211) | not on 我的 (creator rows in Settings, AccountRoleSections) | FIX blocked: owner tab-layout decision |
| 视频悬赏 cell (index.wxml:215-217) | `mp.account.videoBounty` 视频悬赏 (MPParityAccountLinks.swift:42-47), binding-gated | SAME |
| 我的资产 title + 账户余额 card → earnings (index.wxml:222-234) | section `wallet.assets` 我的资产 (AccountView.swift:65) + 账户余额 column in the card → wallet (MemberHomeHeader.swift:350-365) | NATIVE-EQUIVALENT: same title/value/destination in grouped list |
| 通行证与礼品 under 我的资产 (index.wxml:239-241) | `MPPassAssetsLink` 通行证与礼品 (AccountView.swift:73) | SAME |
| 俱乐部工作台 when isClubLeader (index.wxml:242-248) | Clubs tab management (ClubHomeView) | FIX blocked: owner tab-layout decision / club lane |
| 经营团队 when merchantAccess.active (index.wxml:249-256) | merchant console behind `PlayerLaunch.merchantCenterEnabled` | FIX blocked: merchantCenterEnabled gate |
| 帖文 tab: composer 有什么新鲜好玩的分享吗？, feed, 还没有帖文 (index.wxml:260-285) | 我的帖文 row (SquareMineAccountLinks, AccountView.swift:115) | FIX blocked: owner tab-layout decision |
| 成就: `G` + 积分 → points history (index.wxml:292-296) | 积分 block → WalletLedgerView .assetPoints (MemberHomeHeader.swift:283-330; AccountView.swift:220) | NATIVE-EQUIVALENT: same number/destination in the identity card |
| 如何获取积分 link → 积分任务 sheet (index.wxml:299-300, :645-691) | info button labelled 如何获取积分 → WalletPointsTasksView sheet (MemberHomeHeader.swift:286-306; AccountView.swift:222-230) | NATIVE-EQUIVALENT: 44 pt icon button with the same spoken label |
| 总积分排名 card / 累计打卡 N 处 / 本周 +EXP / 查看详情 (index.wxml:303-322) | 成长中心 row (AccountView.swift:76-81) | FIX blocked: rank card belongs to GrowthCenter* (other lane) |
| 收集册 header → badge wall (index.wxml:328-331) | section header `account.section.collection` 收集册 (AccountView.swift:75) | SAME |
| Pile 勋章 (index.wxml:334-341) | was 我的徽章; now `g8.mine.collection.medals` 勋章 (ProfileAccountLinks.swift:43-46) | FIX fixed: MP copy |
| Pile 邮票 → stamp album (index.wxml:342-349) | Passport stamp grid titled `passport.stamps.title` 印章 (PassportView.swift:238) | FIX blocked: stamp/passport copy is the Roam/Stamp lane (listed below) |
| Pile 藏品 → object cards (index.wxml:350-357) | `objects.title` 藏品 (AccountView.swift:83-85) | SAME |
| Achievements empty 成长记录从第一次探索开始 / error 成长记录加载失败 + 重新加载 (index.wxml:361-366) | card failure 主页资料没加载出来 + 重新加载 (MemberHomeHeader.swift:185-205) | FIX blocked: owner tab-layout decision |
| 关于: 个人介绍 + 编辑, 还没有个人介绍 (index.wxml:500-507) | 个人资料 row → ProfileEditView (AccountView.swift:99-101) | FIX blocked: owner tab-layout decision |
| 兴趣标签 / 添加兴趣, 探索作品, 加入时间 (index.wxml:510-524) | in 个人主页 (SocialPublicProfileView via AccountView.swift:93-97) | FIX blocked: owner tab-layout decision |
| 探索与更多 → 我的优惠券 (index.wxml:534-540) | coupon entry in AccountCollectionAccountLinks (AccountView.swift:104-110) | SAME |
| 探索与更多 → 邀请好友 share card (index.wxml:541-545, :610) | 邀请记录 / door inviter rows (AccountView.swift:135-144) | FIX blocked: invite share-card flow is the invite lane (listed below) |
| 当前权益 header (index.wxml:548) | `member.benefits.title` 当前权益 (MemberHomeHeader.swift:471) | SAME |
| Eight benefit rows, no 发布优惠券 (index.js:65-79) | was nine (extra 发布优惠券); now filtered (MemberHomeHeader.swift:457-458) | FIX fixed: MP row set |
| Row line icon, greyed when locked, trailing lock (index.wxml:550-557, V-19 B) | was green tick / lock glyph; now per-kind SF Symbol, grey when locked, trailing `lock` (MemberHomeHeader.swift:483-524) | FIX fixed: MP icon rules |
| `发布路线 · 上限 N/不限` (index.js:70) | publishRoutes + limit / 不限 (MemberHomeHeader.swift:527-534) | SAME |
| 我的收益 row routes to earnings when unlocked (index.js:77) | `opensEarnings` NavigationLink (MemberHomeHeader.swift:459-466) | SAME |
| enablePullDownRefresh (member/index/index.json) | `.cyRefreshable` (AccountView.swift:197) | NATIVE-EQUIVALENT: system pull to refresh |
| — | app-only rows: 消息, 我的队伍, 邀请记录, 城瘾玩法, 玩家码, 私人主页, 位置共享, 投诉建议, 账号与安全, 客服工单 (AccountView.swift:116-180) | FIX blocked: owner — shipped native features, GATED-owner in docs/parity-g2 |

## 设置 (pages/shezhi/shezhi → App/SettingsView.swift, App/SettingsSupportSections.swift, App/SettingsAccountEntries.swift)

Look/theme: no look; platform `theme-dark` (shezhi.wxml:1; merchants `theme-merchant`). App `.themeDomain(.player)`
(SettingsView.swift:287), grouped Form. Merchant view is behind `merchantCenterEnabled`.

| MP | App | verdict |
|---|---|---|
| `theme-dark` page (shezhi.wxml:1) | `.themeDomain(.player)` (SettingsView.swift:287) | SAME |
| cy-nav-bar back + `cy-page-title 设置` (shezhi.wxml:5-7) | sheet NavigationStack, inline `settings.title` 设置 + 完成 (SettingsView.swift:278-285) | NATIVE-EQUIVALENT: modal sheet with inline title and Done |
| — | `.searchable` 设置 search (SettingsView.swift:275) | NATIVE-EQUIVALENT: iOS Settings search, app-only convenience |
| 个人资料 row, icon_qa_person (shezhi.wxml:14) | Apple-account style card → profile (SettingsView.swift:52-62) | NATIVE-EQUIVALENT: iOS Settings account row |
| Signed out 登录后查看账号信息 (shezhi.wxml:14) | `member.settings.signedOut` → sign-in (SettingsView.swift:63-68) | SAME |
| Denied 当前身份不能查看账号信息 / 点击刷新并确认当前账号权限 (shezhi.wxml:14) | deniedCopy / deniedRetry (SettingsView.swift:76-91) | SAME |
| 成为俱乐部主理人 icon_flag_blue (shezhi.wxml:18) | `settings.becomeClubHost` (SettingsAccountEntries.swift:22) | SAME |
| 成为商家 icon_shop (shezhi.wxml:19) | `settings.becomeMerchant` (SettingsAccountEntries.swift:28), merchantCenterEnabled-gated | SAME |
| 城瘾玩法 icon_lc_compass (shezhi.wxml:20) | `social.guide.title` (SettingsView.swift:205-214) | SAME |
| 我的收藏 icon_heart (shezhi.wxml:21) | ProfileSettingsFavoritesEntry (SettingsView.swift:215) | SAME |
| 邀请与收益 icon_lc_gift, players only (shezhi.wxml:22) | SettingsInvitePromoEntry (SettingsView.swift:217) | SAME |
| 隐私与定位 icon_lc_lock-keyhole (shezhi.wxml:23) | SettingsPrivacyLocationEntry `member.privacy.title` (SettingsView.swift:218) | SAME |
| AI 对话记录 right after 隐私与定位 (shezhi.wxml:24) | was after 发票 among app-only rows; now :219 | FIX fixed: MP position |
| 营销消息与优惠券 icon_lc_ticket after AI 对话记录 (shezhi.wxml:25-26) | was inside 账号隐私 group after 关于; now `.only(.marketing)` plain row (SettingsView.swift:220-221; AccountComplianceViews.swift:146-197) | FIX fixed: MP position, no group title |
| 帖文处置与申诉 (shezhi.wxml:27-28) | SettingsPostGovernanceEntry (SettingsView.swift:222) | SAME |
| 投诉建议 (shezhi.wxml:30) | ProfileComplaintPreparationLink (SettingsView.swift:224) | SAME |
| 我的申诉 after 投诉建议 (shezhi.wxml:31) | was before 发票/AI among app-only rows; now :226 | FIX fixed: MP position |
| 发票 when invoiceOn (shezhi.wxml:32) | was 我的发票; now `g8.settings.invoice` 发票 (SettingsInvoiceEntry.swift:13-14), still userInvoice-gated | FIX fixed: MP copy |
| 用户服务协议 single row (shezhi.wxml:33) | was a 法律文档 group with 隐私政策 + 账号注销须知; now one plain row in `.mpTail` (SettingsSupportSections.swift:58-74) | FIX fixed: MP row; the other two documents moved after 关于 |
| 账号注销 between 用户服务协议 and 关于 (shezhi.wxml:34) | was after 关于; now `.mpTail` compliance (SettingsSupportSections.swift:77; AccountComplianceViews.swift:205-215) | FIX fixed: MP position |
| 账号注销 row is mono (red kept for the deregister page) (shezhi.wxml:34, :38-41) | red destructive row + footer (AccountComplianceViews.swift:205-215) | NATIVE-EQUIVALENT: HIG destructive-role row |
| 关于 icon_lc_info (shezhi.wxml:35) | `settingsNative.about.title` (SettingsSupportSections.swift:79-89) | SAME |
| — (nothing between 关于 and 退出账号) | app-only rows were spread through the MP rows; now all after 关于: creator rows, 通知, usage consent, 运营地区, 语言, 商家工具, 客服与安全, 声音与触感, 法律文档, 账号隐私/漫游定位 (SettingsView.swift:232-268) | FIX fixed: order; keep/remove stays GATED-owner |
| 退出账号 secondary button + icon_logout, signed in only (shezhi.wxml:42-47) | SettingsSignOutEntry `settings.signOut` 退出账号 (SettingsView.swift:269; SettingsAccountEntries.swift:101) | SAME |
| Logout confirm + server-first logout (shezhi.js:302-357) | memberSignOutConfirmation (SettingsAccountEntries.swift:112-118) | SAME |
| Row icons `tint="mono"` (shezhi.wxml:14-35) | SettingsTileLabelStyle coloured tiles (SettingsSupportSections.swift:226-240) | NATIVE-EQUIVALENT: iOS Settings tile icons (owner native r2) |
| 用户服务协议 opens cy-agreement-sheet (shezhi.wxml:50) | pushes SettingsLegalDocumentView | NATIVE-EQUIVALENT: push inside the settings stack |
| 隐私与定位 half sheet (shezhi.wxml:52) | pushed page | NATIVE-EQUIVALENT |
| 成为… identity picker sheet (shezhi.wxml:60-77) | rows open their flows directly (MP shezhi.wxml:15-19 also shows them directly) | SAME |
| Merchant view: 品牌中心 + theme-merchant (shezhi.wxml:1, :14) | merchant domain behind merchantCenterEnabled | FIX blocked: merchantCenterEnabled gate |

## 关于 (pages/shezhi/about/index → App/SettingsAboutView.swift)

Look/theme: no look; platform `theme-dark` (about/index.wxml:1). App: `.cyDomainPageBackground()` under the player domain
(SettingsAboutView.swift:101).

| MP | App | verdict |
|---|---|---|
| `theme-dark` page (about/index.wxml:1) | `.cyDomainPageBackground()` (SettingsAboutView.swift:101) | SAME |
| cy-page-title 关于 (about/index.wxml:7) | `.cyPageTitle("settingsNative.about.title")` (SettingsAboutView.swift:102) | NATIVE-EQUIVALENT: navigation title |
| Logo `cy_logo_mark.png` (about/index.wxml:11) | `MPAsset.BrandLogo.cyLogoMark` (SettingsAboutView.swift:26-30) | SAME |
| Name 城瘾 (about/index.wxml:12) | appName 城瘾 (SettingsAboutView.swift:168-176) | SAME |
| `版本 {{version}}` under the name (about/index.wxml:13) | LabeledContent 版本 x (build) (SettingsAboutView.swift:38-39) | NATIVE-EQUIVALENT: fact row |
| aigcFilingNo line (about/index.wxml:14) | `AIGCFilingNumberText()` section footer (SettingsAboutView.swift:41) | NATIVE-EQUIVALENT |
| — | 运营地区 row (SettingsAboutView.swift:40, :181-191) | FIX blocked: owner — app-only market display (CN/US build) |
| — | 我的二维码 only when a real code exists (SettingsAboutView.swift:44-48) | NATIVE-EQUIVALENT: hidden in production (no code route) |
| No section titles | headers 本应用 / 法律与隐私 (SettingsAboutView.swift:41, :59) | NATIVE-EQUIVALENT: grouped Form headers |
| 用户服务协议, icon_agreement (about/index.wxml:18) | `settingsNative.legal.user_agreement` (SettingsAboutView.swift:50-58) | SAME |
| 隐私保护指引, icon_agreement (about/index.wxml:19) | was 隐私政策; now `settingsNative.about.privacyGuide` 隐私保护指引 (SettingsAboutView.swift:54-55) | FIX fixed: MP copy (G2 fix had been lost) |
| 联系我们 icon_headset, open-type=contact (about/index.wxml:20) | phone row + copy under 联系我们, or support contact page (SettingsAboutView.swift:61-98) | NATIVE-EQUIVALENT: no WeChat customer-service on iOS |
| 素材署名 title (about/index.wxml:26) | `settingsNative.attribution.title` 素材署名 (SettingsSupportSections.swift:212) | SAME |
| game-icons.net title + authors (about/index.wxml:28-29) | SettingsSourceAttribution.all[0] (Core/SettingsAboutContracts.swift:28-29) | SAME |
| 复制来源地址 · game-icons.net (about/index.wxml:30) | NativeCopyTextButton 复制 game-icons.net 来源地址 (the MP aria-label) + URL text (SettingsSupportSections.swift:213-226) | NATIVE-EQUIVALENT: copy button |
| ansimuz title + 底图 line (about/index.wxml:34-35) | all[1] (Core/SettingsAboutContracts.swift:30-31) | SAME |
| 复制来源地址 · ansimuz.itch.io (about/index.wxml:36) | copy button 复制 ansimuz 来源地址 | NATIVE-EQUIVALENT: copy button |
| Lucide 图标 · ISC License + body + 来源/许可 line (about/index.wxml:40-42) | was missing (G2 fix lost); now `SettingsSourceAttribution.licenses` plain text (Core/SettingsAboutContracts.swift:33-40; SettingsSupportSections.swift:228-236) | FIX fixed: licence credit (app ships icon_lc_*) |
| 龙藏体 Long Cang · SIL OFL 1.1 credit (about/index.wxml:46-47) | none | FIX blocked: the app does not bundle the LongCang font (no font file in the tree); add with the font |
| Copy toast (about/index.js copyAttributionLink) | NativeCopyTextButton feedback / cyToast | SAME |

## 营销消息与优惠券 (pages/shezhi/marketing/index → components/marketing-consent → App/AccountComplianceViews.swift)

Look/theme: no look; platform `theme-dark` (marketing/index.wxml:1). App `AccountComplianceSheet` `.themeDomain(.player)`
(AccountComplianceViews.swift:320).

| MP | App | verdict |
|---|---|---|
| `theme-dark` page (marketing/index.wxml:1) | `.themeDomain(.player)` (AccountComplianceViews.swift:320) | SAME |
| Settings → navigateTo page (shezhi.js:224-228) | NavigationLink push from the Settings row (AccountComplianceViews.swift:168-176) | SAME |
| cy-page-title 营销消息与优惠券 (marketing/index.wxml:9) | `.cyPageTitle(compliance.marketing)` (AccountComplianceViews.swift:324) | NATIVE-EQUIVALENT: navigation title |
| No intro under the title (marketing/index.wxml:6) | ComplianceHeader skipped for marketing (AccountComplianceViews.swift:277-282) | SAME |
| `cy-access-gate kind="login"` (marketing/index.wxml:3) | reachable only from signed-in Settings; read needs `marketingRead()` | NATIVE-EQUIVALENT |
| Loading 正在加载… (marketing-consent/index.wxml:2) | ProgressView; now with `g8.marketing.loading` 正在加载… (AccountComplianceViews.swift:290-293) | FIX fixed: MP copy |
| Load failure title 营销同意状态加载失败 (index.wxml:4) | was the bare error line; now headline `g8.marketing.loadFailed` (AccountComplianceViews.swift:306-310) | FIX fixed |
| Failure sub = server message / 网络异常，请重试 (index.js:37,45) | `compliance.error` red line (AccountComplianceViews.swift:311-312) | SAME |
| Action 重试 on load failure only (index.wxml:4) | was a standing 刷新状态 row; now `g8.marketing.retry` 重试 only on failure (or 刷新状态 while an earlier change is unresolved) (AccountComplianceViews.swift:781-789) | FIX fixed |
| Empty `还没有商家消息` (index.wxml:6) | `compliance.marketing.empty` 还没有商家消息 (AccountComplianceViews.swift:739) | SAME |
| Group head: logo or first letter + name (index.wxml:11-14) | merchantMark + name, header trait (AccountComplianceViews.swift:757-763) | SAME |
| Name fallback 商家 (index.js:96) | `compliance.merchant` 商家 | SAME |
| 站内活动消息 switch (index.wxml:16-21) | Toggle `compliance.channel.IN_APP` 站内活动消息 (AccountComplianceViews.swift:765-776) | SAME |
| 商家优惠券 switch (index.wxml:22-27) | Toggle `compliance.channel.COUPON` 商家优惠券 | SAME |
| Switches disabled while one saves (index.wxml:18) | disabled until the review allows (AccountComplianceViews.swift:775) | SAME |
| cy-switch | system Toggle, green tint | NATIVE-EQUIVALENT: UISwitch |
| Toast 已同意 / 已退订 (index.js:78) | `compliance.marketing.toast.agreed/unsubscribed` (AccountComplianceViews.swift:806) | SAME |
| Write failure 营销同意状态未更新 + sub (index.wxml:30-31) | headline `g8.marketing.notUpdated` while the list stays loaded (AccountComplianceViews.swift:309). The coordinator clears rows on a failed write, so the load-failure title + 重试 can show instead | FIX fixed (copy); the row-clearing is Core behaviour, unchanged |
| POST `/api/merchant/crm/marketing-consents` only (index.js:58-65) | also GETs `/marketing-consents/result`, which the backend lacks | FIX blocked: backend (BLOCKED-backend + GATED-owner write, docs/parity-g2) |
| — | unresolved / unconfirmed / original-receipt notices (AccountComplianceViews.swift:745-755) | FIX blocked: owner — safety copy of the gated write journal |
| — | offline write banner (AccountComplianceViews.swift:741-744) | NATIVE-EQUIVALENT: app offline-sync surface |

## For other lanes

- Roam/Stamp lane: 我的 → 收集册 邮票 pile is drawn by the Passport stamp grid titled `passport.stamps.title` 印章
  (PassportView.swift:238); MP calls it 邮票 (profile/index.wxml:348).
- GrowthCenter lane: 成就 tab 总积分排名 card (累计打卡 N 处 / 本周 +EXP / 查看详情, profile/index.wxml:303-322) has no
  app counterpart on 我的.
- Invite lane: 探索与更多 → 邀请好友 opens the personal-code share card (profile/index.wxml:541-545, :610); the app
  shows 邀请记录 / door-inviter rows instead.
- Owner: the cy-profile tab layout (我的/帖文/成就/关于) vs the grouped Passport list, and keep/remove of the app-only rows
  in 我的 and 设置.

## Summary

SUMMARY | 我的 | SAME=16 | NATIVE=7 | FIXED=8 | BLOCKED=16
SUMMARY | 设置 | SAME=15 | NATIVE=7 | FIXED=7 | BLOCKED=1
SUMMARY | 关于 | SAME=8 | NATIVE=8 | FIXED=2 | BLOCKED=2
SUMMARY | 营销消息与优惠券 | SAME=11 | NATIVE=4 | FIXED=4 | BLOCKED=2
