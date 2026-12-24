# Dead ends in Release: lanes L02, L06, L11, L12, L13, L14, L17 (player half), channel, impact pages, widgets-gallery

Read-only code audit. No app code, tests or project files changed.

## 1. Head and counts

- Batch branch `ui/batch-1222-b27`. Read at `684858dda`; every confirmed row re-checked on the newest head `3abe46617` (2026-12-23 22:54 -0800). All file:line below are for `3abe46617`.
- Lanes: L02, L06, L11, L12, L13, L14, the player half of L17 (topic-detail, topic-tickets, template-detail, template-shelf, topic-preview, topic-template-detail, info-guide, info-detail, my-templates), the channel tab, impact-month, impact-memory, widgets-gallery.
- Release facts used everywhere below:
  - `CheinData.samplesAllowed` is false outside DEBUG (`CheinUI/Sources/CheinRoute/CheinData.swift:26-32`). `releaseSamplePages` is empty (`:23`).
  - `QUESTIFY_SHARE_BASE_URL` is empty (`Config/OwnerValues.xcconfig:24`, the only definition). So `CheinShareLink.base` is nil and `CheinShareLink.isAvailable` is false (`CheinUI/Sources/CheinDesign/CheinShareLink.swift:6-8`).
  - `CheinUnservedFeature.isShown` is false outside DEBUG (`CheinUI/Sources/CheinRoute/CheinUnservedFeature.swift:38-44`).
- Counts: **10 confirmed faults**, **52 candidates not reachable**, **15 not settled**.
- Every Release user, guest or signed in, has live providers: `NativeSessionRoot` registers them (`App/QuestifyApp.swift:348`), and that sets `liveFlag` (`CheinData.swift:39-41`). So `if live == nil` / `session.data == nil` sample branches are not reached.

## 2. Confirmed faults

| no. | page id | control (label) | what happens in Release | file:line | way there | guest or signed in | smallest right fix |
|---|---|---|---|---|---|---|---|
| L06-1 | post-detail | 分享 (paperplane in the action row; also long-press › 分享, and ⋯ › 分享 on one's own post) | A sheet titled 分享 opens. It holds only the line 暂时不能分享这条内容. Nothing can be shared. | `CheinUI/Sources/L06Messages/PostViews.swift:88` presents `L06ShareSurface`; `CheinUI/Sources/L06Messages/ChannelViews.swift:154-163` keeps 复制链接 only if `CheinShareLink.isAvailable` and the other four only if `samplesAllowed`, so the list is empty and the dead line is drawn. Controls: `PostViews.swift:641-649` (`shareAct`, drawn always), `:685-690`, `:567` (`holdMenu`), `:1412` (`postMore`). | 帖文 tab (`L01Frame/Catalog.swift:209` `PostFeedPage`) > tap a live post card (`L01Frame/L01PostFeed.swift:482` `session.open("post-detail", params: card.detailParams)`) > `CheinRoutedPage` (`CheinRoute/CheinRoute.swift:323`: post-detail is in `nativeWhenLive` `:175`, so no old screen) > `CheinRoute.view` > `L06Messages/Catalog.swift:266` `PostDetailView` > tap the paperplane (`PostViews.swift:685`, `stageShare()` `:107`). | both (a guest can read a live post) | Replace `L06ShareSurface` at `PostViews.swift:88` with the existing `CheinShareSheet` (`CheinRoute/CheinShareSheet.swift:7`), which uses `CheinShareTargets` (system share sheet 分享到…, copy link only with a link). Or hide `shareAct` and both 分享 menu items while `livePost != nil`. |
| L17-1 | topic-template-detail | 站点 rows (each with a chevron) | Every tap opens 玩法 with an empty id, and that page shows 链接已失效. | `CheinUI/Sources/L17Topics/Templates.swift:1068-1070` pushes `template-detail` with `stop.gameID`; live stops always carry `gameID: ""` (`L17Topics/L17TopicsData.swift:551`); `L17Live.gameID` then gives nil (`L17TopicsData.swift:643-646`), the page goes to "missing-param" (`Templates.swift:34`) and draws 链接已失效 (`Templates.swift:112-119`). | 发布 dock tab › 模板 (`L01Frame/Session.swift:537`, `L01Frame/Catalog.swift:210` `TemplateRoot`) > tap a 主题 card or theme row (`L01Frame/L01Template.swift:245-247` or `:384-392`, `session.open("topic-template-detail", ["id": live id])`) > live page (`Templates.swift:887` `liveMode`, `:901` sets `chaptersKey`) > 详情, 站点 list (`Templates.swift:1058-1076`) > tap a row. | both | Pass `action: nil` when `stop.gameID.isEmpty` (`CheinPaperRow`'s action is optional), as topic-detail already does for its stops (`L17TdStopLink`, `L17Topics/Topics.swift:2181`). |
| L17-2 | template-detail | 节点预览 row (能力 tab), and the 规则 / 怎么验证 (核验方式, 节点题面) / 适用场景 / 所需物料 sections (详情 tab) | A server template shows invented content: rules, check method, a made-up question such as 「门楣上刻着的建成年份是哪一年？」 with 1912 / 1924 / 1930 / 1937, scenes and materials. 节点预览 lets the player answer that invented question and toasts 预览完成. | `L17Topics/Templates.swift:77` (`detail = L17Data.detail(of: game)`), generator `L17Topics/Data.swift:440-526` (guesses from title words and group). Shown at `Templates.swift:283` (规则), `:307`, `:372-378` (verify rows), `:310` (scenes), `:425-426` (节点预览 › `L17PreviewSheet`). | 发布 dock tab › 模板 (as L17-1) > 玩法 segment > a row (`L01Frame/L01Template.swift:384-392`, `session.open("template-detail", ["id": live id])`) > live page (`Templates.swift:27-29`) > 详情 or 能力 › 节点预览. | both | Hide these sections and the 节点预览 row while `L17Live.isLive`, as the page already hides 创作者说 (`Templates.swift:351`), 版本 (`:414`) and 评价 (`:430`). |
| L17-3 | topic-preview | 包含 list, row 勋章「年轮收藏家」 | Every live theme with `productType == 1` lists the sample theme's badge. | `L17Topics/TemplatesFidPreview.swift:210-217` (`checks`), drawn at `:123-128`. topic-template-detail hides the same badge in live mode (`Templates.swift:1078-1079`). | template-detail (L17-2 path) > 适用场景 chip (`Templates.swift:313-315`, `session.go("template-shelf")`) > shelf, a theme card (`L17Topics/TemplatesFidShelf.swift:672-675` `openTheme` › topic-preview) > live page (`TemplatesFidPreview.swift:29-30`) > 包含. | both | Leave the badge line out when `liveMode`, as `Templates.swift:1079` does. |
| L12-1 | participation-list, participation-detail, market, market-pass-order | 登录 (signed-out state) | Nothing opens. | `L12Passes/Session.swift:67-69` calls `L12PassesLive.requestSignIn()` (`App/CheinDataL12PassesLive.swift:33-35`), which only sets `PlayerJourneySignInBridge.shared.presented` (`App/PlayerJourneyReadBindings.swift:36`). The only sheet bound to it, `PlayerJourneySignInSheet`, is mounted by `MPParityPassEnvironment` (`App/MPParityPassSession.swift:480`), used only at `App/QuestifyApp.swift:596`, `App/MPParityDeepLinkEntry.swift:69`, `App/NativeEntryLandingView.swift:210`; the shell root has none (`App/QuestifyApp.swift:353-378`). Buttons: `ParticipationListScreen.swift:87`, `ParticipationDetailScreen.swift:107`, `MarketScreen.swift:43`, `OrderScreen.swift:76`. | Guest: Siri / Shortcuts 继续故事 (`App/QuestAppIntents.swift:36` › `QuestAppIntentIntake` `:124-125` › shell `open`) > participation-list, native because it is in `nativeWhenLive` (`CheinRoute.swift:168`) > signed out (`App/CheinDataL12PassesLive.swift:31`) > 登录. Also a link `subpackageMember/mycanyu/mycanyu` or `subpackageMember/market/passes/index` (`App/MPParityDeepLinkEntry.swift:371-372` › `CheinOpenRequest`). | guest (or expired session) | In the live branch open the routed login page the preview branch already uses: `open(CheinLink.to("login"))` (`L12Passes/Session.swift:71`), as L11 does with `go(L11Dest("login"))` (`L11Checkout/L11LiveDetail.swift:326`). |
| L12-2 | market-pass-order | 联系城瘾小助手 (refunding dock) and 审核 · 城瘾小助手 row (refund rejected) | Opens 聊天 with only a name; L06 draws 消息功能暂不可用. | `L12Passes/OrderScreen.swift:267` and `:224` open `im-chat` with `["name": "城瘾小助手"]`; L06 treats im-chat as live only with `conversation > 0` (`L06Messages/Catalog.swift:176-177`, `U3ChatLive.swift:743`); otherwise `unavailableTitle` (`L06Messages/Catalog.swift:34`) › `:149-156` › `:212`. | Link `subpackageMember/market/pass-order/index?orderNo=<digits>` (`App/MPParityDeepLinkEntry.swift:370`), or market › 订单 tab › a pass order row > live order in refunding or refund-rejected state (`App/CheinDataL12PassesLive.swift:355`, `:368`) > tap. | signed in | Open the live `complaint` page instead (the support target L12 already uses at `MembershipScreen.swift:148`), or hide both controls when `feed != nil`. |
| L12-3 | market | toolbar 兑换码 (qrcode) | While the server reports redeem off, the page hides its own 兑换码 row (`MarketScreen.swift:252`) but keeps the toolbar button; it opens market-gift, which shows 兑换暂不可用 (`GiftScreen.swift:243`, `:248-253`). | `L12Passes/MarketScreen.swift:31-33` (`trailingAction` always set), `openCode` `:177-179`. | Link `subpackageMember/market/passes/index` (`App/MPParityDeepLinkEntry.swift:371`) > market > qrcode. | both | `trailingAction: feed?.redeemEnabled == false ? nil : { openCode() }` (`L12Nav` draws no button for a nil action). |
| L12-4 | market | 城瘾30天通行证 row subtitle | Shows the fixed sample "已开通 · 剩余 18 天" when the server sends no day count. | `L12Passes/MarketScreen.swift:222` falls back to `L12Copy.memberLeft` (`L12Passes/Copy.swift:29`); the adapter sets `memberLine` only with `daysRemaining` (`App/CheinDataL12PassesLive.swift:76-79`); Core drops `daysRemaining` when `daysTotal` is missing or 0 (`Core/PlatformPass.swift:604-606`). | Link to market (as L12-3) > 可购买 tab (default) > row shown for an active holder (`MarketScreen.swift:217`). | signed in, pass holder | Live: use `feed.memberLine` only (nil subtitle when absent); keep `memberLeft` for `feed == nil`. |
| L13-1 | order-detail | 加入俱乐部 | On a completed order it opens 成为主理人 (the club-host application), not the organiser's club. The club name passed is ignored. | `L13Orders/OrderDetailView.swift:843` (`session.go("club-apply", params: ["club": …])`), block shown for every completed order (`:831`); `L08Clubs/Chrome.swift:590` builds `ClubApplyPage(state:)` with no club; page title 成为主理人 (`L08Clubs/Catalog.swift:52-53`). | 我的 tab (`L01Frame/L01Me.swift:61-62` `L01MeLive`) > 订单 › 全部 (`L01Frame/L01MeLive.swift:187`) > 我的订单 (`L13Orders/Screen.swift:98-99`) > tap a completed order (`L13Orders/OrderListView.swift:234`) > 订单详情 > 加入俱乐部. club-apply is in `nativeWhenLive` (`CheinRoute.swift:174`) › `CheinRoute.view` › L08. | signed in | Hide the button while `session.data != nil`, as the 关注 button beside it is (`OrderDetailView.swift:837`). |
| L13-2 | coupon-detail (not started) | 重新获取 | Spins 0.9 s, then only toasts 还没到可用时间. No read, no code. | `L13Orders/CouponViews.swift:276-281` (with `codeSession == nil`, only `session.toast`), behind the fixed wait in `L13Orders/TicketViews.swift:222-227`. `codeSession` stays nil for a not-started coupon: `reloadLive` returns before making it (`CouponViews.swift:193`). | Roam › a place page with a featured coupon (`L03RoamLive/POIDetailLiveView.swift:481-482`) > tap (`:549`, coupon-wallet) > a not-started coupon (`L13Orders/CouponViews.swift:114-116`, pushes coupon-detail with its state) > 重新获取. | signed in | When `session.data != nil`, call the existing `reloadLive()` there, as `retry()` already does (`CouponViews.swift:797-800`); or drop the action title in live. |

## 3. Candidates not reachable in Release

### L11
- Sample pages (`ActivityDetailView`, `OfficialDetailView`, `CheckoutView`, `CheckoutSuccessView`, `Sheets`, `ParticipantPickView`, `L11OfficialOps` toasts): only behind `previewEnabled` (`L11Checkout/Catalog.swift:111`), set only by the preview host (`CheinApp/CheinAppRoot.swift:341`).
- checkout, checkout-success, participant-pick show `L11UnavailableCheckout` (`L11Checkout/Catalog.swift:119-120`); every entry is sample-only (`L17Topics/Topics.swift:2454`, `:2750-2757`).
- official-inbox / official-mine / official-organizer: entries need `L02Live.data == nil` (`L02Discover/TopicActivity.swift:580`, `:664-665`).
- The live event page share: real `CheinShareSheet` / pasteboard (`L11Checkout/L11LiveShare.swift`); `L11ShareSample` is `#if DEBUG` (`L11LiveShare.swift:201`).

### L12
- Share sheet fake toasts (`L12Passes/Model.swift:218-223`): only with `samplesAllowed`; Release draws `CheinShareTargets` (`L12Passes/Chrome.swift:646-651`).
- Gift ⋯ resend / revoke 已撤回: sample gift list only when `feed == nil` (`MarketScreen.swift:302-305`).
- market-pass buy / points / gift bar: live goes to `not-open` first (`PassScreen.swift:48-51`).
- Order 继续付款, refund form, 已提交: `feed == nil` only (`OrderScreen.swift:231`, `:242`, `:252`).
- Gift claim sample: `#if DEBUG` with an honest `#else` (`GiftScreen.swift:323-357`).
- `L12LiveSample`: `#if DEBUG` (`L12LiveSample.swift:1`).

### L13
- Share sheet toast rows: Release draws `CheinShareTargets` (`L13Orders/Screen.swift:506-514`); the only opener is the sample hold menu (`RefundView.swift:229-234`).
- 已添加到 Apple 钱包 (`Screen.swift:882-883`): `openWallet()` (`TicketViews.swift:1945`) has no caller.
- Seat / invite pills and claim toast: `session.data == nil` only (`TicketViews.swift:847`, `:2322`).
- 模拟：工作人员扫码核销: `TicketViews.swift:1588` (sample only).
- 关注, 下一场, message-consent toggle: hidden live (`OrderDetailView.swift:837`, `:847`, `:575`).
- 发票功能暂未开放: every way in needs the invoice feature on (`OrderListView.swift:88`, `App/CheinDataL15SettingsLive.swift:38-40`).
- `L13FixtureOrders` is registered only under `#if DEBUG` (`App/CheinDataL13OrdersLive.swift:286-292`).

### L14
- 已保存 PDF / 已发送到邮箱 (`L14Wallet/L14Model.swift:913-919`): `savePDF` has no caller and the send sheet is never presented.
- Withdraw counterpart CTA and balance: `!isLive` only (`L14Wallet/L14Funds.swift:271`, `:286`).
- Sample title autofill and email field: `L14Invoices.swift:761`, `:840` (sample only).

### L17 (player half: topic-detail, topic-tickets, template-detail, template-shelf, topic-preview, topic-template-detail, info-guide, info-detail, my-templates)
- `L17ShareSheet` with fake 已发送给微信好友 / 已保存到相册 (`L17Topics/Chrome.swift:647-700`): no caller; `.share` uses `CheinShareSheet` (`L17Topics/Sheets.swift:22`, `:673-691`).
- topic-detail ♡, reviews 举报 (这里暂时还不能举报), club meetup, 复制号码: hidden live or samples only (`Topics.swift:1266`, `:1443`, `:1058`, `:2781`).
- Poster: real `CheinPhotoSave`; QR / 发到帖文 hidden live (`TopicsFidKit.swift:828-831`, `:866`, `:935-940`).
- template-detail ♡ / 复制链接 / 举报, viewer 保存图片: hidden live (`Templates.swift:462`, `:477`, `:799`).
- my-templates 收藏 / 导入的 tabs: samples only (`MyTemplates.swift:13`).
- `L17ShareSample`, `L17LiveSample`: `#if DEBUG` (`L17Topics/Catalog.swift:6-24`).

### Channel, impact pages, widgets-gallery
- Channel tab: the live app (`loginHost == .host`) draws `U3ChannelLiveRoot` (`L01Frame/Catalog.swift:213`); `U3ChannelLiveSample.swift` is `#if DEBUG`.
- impact-month share icon and 分享足迹卡: only when `live == nil` (`L01Frame/ImpactSafety.swift:497`, `:566`); 老城记忆地图 row needs samples (`:615`).
- impact-memory sample page: needs `samplesAllowed` (`L01Frame/Catalog.swift:225`); live page is `L01ImpactMemoryLivePage`.
- widgets-gallery: sample values are `#if DEBUG` (`L01Frame/U3WidgetsGalleryData.swift:511-535`); live values come from `App/CheinDataL01FrameLive.swift`. The session object is supplied by `L01FrameShell` (`L01Frame/Catalog.swift:97`).

### L02
- Christmas tile (checked by name). The home tab is L01 `HomePage` (`L01Frame/Catalog.swift:206`), not L02 `home-feed`. Its 季节限定 block with the 圣诞颂歌 tile is drawn only `if isSample` (`L01Frame/L01HomeA1.swift:65`); `isSample` needs no live provider and `showsSample("home")` (`:37`), so it is false in Release. Not drawn, so not a fault. Where it would go if drawn: `session.open("xmas-intro")` (`L01HomeA1.swift:455`, L02 `HomeFeed.swift:687`) > `CheinRoute.view` > games lane `L19Games.entry` gives "journey-xmas" when samples are off (`L19Games/Catalog.swift:80`) > L05 `JourneyXmasPage` (`L05Journey/Flow.swift:183`). That is the right page, not a way back. Latent: the city chips push "xmas-hunt" with a `city` param that the games lane drops, and the counts 3 座城 · 28 棵树 / 12, 9, 7 are fixed (`L01HomeA1.swift:466`, `:476`).
- L02 home-feed as a whole: its only opener is `SavedNotify.swift:688`, used only when `rootTab` is nil; the shell always sets it (`L01Frame/Shell.swift:187`).
- square page and its `notLiveYet` rows (这个操作暂时还不能用, `Square.swift:462-467`, used at `:524`, `:678`, `:810`, `:849`, `:1153`, `:1196`, `:1249`, `:1362`, `:1418`, `:1502`): nothing live opens "square". Search opens it only for type "post" (`Search.swift:1263`); live search kinds are topic, activity, club, merchant (`App/CheinDataL02DiscoverLive.swift:133`). Live my-likes and scan open post-detail (`SavedNotify.swift:422-429`, `App/CheinDataL02DiscoverSocialLive.swift:404`).
- Square image viewer 保存 › 已保存到相册: samples only (`Square.swift:1293`).
- `L02SharePanel` toast rows: Release draws the real `CheinShareTargets` (`Chrome.swift:384-390`).
- Search club context menu 分享 / 收藏 / 复制链接 / 不感兴趣: hidden when live (`Search.swift:830`, `:850`).
- Scan: simulated found card, invite sheet and 打开相册 toast are samples only (`Scan.swift:35-37`, `:246-248`, `:263-265`).
- merchant-intro fake 已发出移交请求: the hosted app passes `release: true` (`Merchant.swift:38-59`), the intro stays "normal" (`G1CMerchantIntro.swift:40`).
- Notifications invite card, pin, prototype 允许 dialog; notify-settings 勿扰时段: samples only or hidden when live (`SavedNotify.swift:608-627`, `:701`, `:771-779`, `:1234`, `:1310-1317`).
- topic-list / activity-list city sheet and 我发布的 / 邀约 links: hidden when live (`TopicActivity.swift:241-255`, `:581-584`).
- city-picker fixed 当前定位 row: only when not hosted (`MapCity.swift:818-821`).

### L06
- channel-info and everything behind it (ChannelAdmin toasts 已保存 / 举报, its `L06ShareSurface`): channel-info has an `unavailableTitle` (`L06Messages/Catalog.swift:42`) and draws the unavailable page (`:151-156`). Notice › 编辑 needs `channelManagement.isShown` (`L06Messages/L06UnservedGate.swift:37-39`).
- chat-photos and its save buttons: only opened from channel-info's 照片 row (`L06Messages/U3ChatPhotosView.swift:6`).
- `U3SendToChat*`: only used by `U3ChatPhotosView` (`U3ChatPhotosView.swift:223`).
- friend-profile (`FriendProfileView`, its `L06ShareSheet`): every live friend-profile route draws "没有找到这位玩家" (`L06Messages/Catalog.swift:37`, `:152-153`); live pages open member-profile (`ChatView.swift:1031-1033`).
- Live chat long-press items 标记 / 保存图片 / 转发 / 撤回 / 删除 (`ChatView.swift:1261-1270`): live chats use `liveMenu` (复制, 举报 only) (`ChatView.swift:1105`, `ChatLive.swift:180-189`).
- Live chat photo viewer save / forward / more: nil when live (`ChatView.swift:1384-1386`).
- Sample ⋯ menu (local mute / block / 举报这条消息): live uses `liveMoreItems` (`ChatView.swift:1834-1836`).
- Sample location toasts (Apple 地图 / 高德 / 腾讯): live uses `tapLive` (`ChatView.swift:971-973`).
- Team invite card with fake 已加入 / 已静音 (`L06TeamInvite.swift`): only on sample bubbles (`ChatView.swift:2600`); the live mapping makes no invite bubbles.
- post-detail sample-only controls (收藏, 不感兴趣, 保存图片, 识别二维码, follow, repost): gated by `samplesAllowed` or `livePost == nil` (`PostViews.swift:568-570`, `:1438-1449`).
- im-requests, social-privacy, channel-create: unavailable page (`L06Messages/Catalog.swift:36`); their live entries are not drawn (`IMListView.swift:696`, `People.swift:318`).

## 4. Not settled

### L12
- market: tapping a live non-pass order row or a sent-gift row only toasts the status already on the row (`MarketScreen.swift:269`, `:327`). Is a status-echo tap a dead row?
- market-membership: the live owned-pass page always shows 有效期 30 天 (`MembershipScreen.swift:194`, `L12Passes/Session.swift:18` default "MONTH"). Can a mini-program holder have a 年卡?
- participation-detail 联系客服 sheet shows the fixed text `L12Copy.contactFixture` (`ParticipationDetailScreen.swift:429`). Is it the real platform rule for every event?

### L13
- ticket-wallet 开始游戏 (`TicketViews.swift:436-440`, `:1877-1878`) opens play-session without checking `ticket.play`; empty params land on 链接已失效 (`CheinAppRoot.swift:192-197`). Can the server return a usable ticket that fails `TicketWalletPlayEntry.entry` (`App/TicketWalletDetailView.swift:340-341`)?
- order-detail 申请发票 › 去申请 (`OrderDetailView.swift:707`) sends `["order": id]`, but `L14Screen` is built without params (`CheinAppRoot.swift:99`), so no order is preselected. Is the lost preselection acceptable?
- Refund closed › 申请人工售后 › 提交申请 (`RefundView.swift:467-479`) only opens the support sheet, though the dialog says a request is submitted. Misleading or acceptable?
- order-detail 报名人 row opens address-list (`OrderDetailView.swift:355`). Intended target?

### L17 and impact
- impact-month: `live` starts nil (`ImpactSafety.swift:448`) and is set only in `.task` (`:571`). Does the first frame draw the fixture body (`:524`) and the share icon before the task runs?
- template-shelf pull-to-refresh toasts 已刷新 even after a failed read (`TemplatesFidShelf.swift:128-137`). Is that a fake success?
- topic-preview has no `isLive && !liveMode → missing-param` guard (`TemplatesFidPreview.swift:33`), and `L17TplHandoff.theme()` can fall back to `L17Data.previewTheme` (`TemplatesFidKit.swift:31`). Is there any live path that hands over a theme id not in `themeServerIDs`?

### L02
- Notifications row 免打扰 (`SavedNotify.swift:916-927` > `App/CheinDataL02DiscoverSocialLive.swift:262-268`): `IMExpandedService.perform(.mute)` posts only if `api/im/mute` is in the routes the business runtime factory gives (`Core/IMExpandedService.swift:96`, `App/AppSession.swift:6276-6283`). Is `.imMute` routed for a normal Release account?
- Search-map filter 品类 sends a fixed list (`Search.swift:1300`) as `merchantCategory` (`L02SearchMapLive.swift:243`). Does the server accept those names?

### L06
- post-detail reply bar › 展开编辑 (`PostViews.swift:520`) pushes post-compose with no params, so a new-post editor opens and the typed reply is lost. Is a new-post editor intended here, or must it be a reply to this post?
- Live direct chat: the name button in the hero (`ChatView.swift:223-246`) does nothing when the server sends no peer id (`ChatView.swift:1031-1033`, `U3ChatLive.swift:1557`). Does the server ever omit the peer id for a direct chat?
- Are the community writes (`App/ReviewedPlayerWriteLeases.swift:98-100`) and the IM send grant (`:88`) issued to a normal Release account? If not, like / comment / send fail for everyone.
