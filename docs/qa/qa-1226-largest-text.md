# QA-1226 M: alerts and fixed sizes at the largest text

Branch `qa/1226-largest-text`, cut from `ui/batch-1222-b34` at `c2c59fb38`. Read from the source; **nothing was run on a
device or simulator** and no app code was changed. Every line count below is an **estimate**. Tap paths were read from the
code, not walked.

Paths are below `CheinUI/Sources/` unless they start with `App/`. Line numbers are those of `c2c59fb38`.

Every open finding was compared with the later batch `ui/batch-1222-b34-core3` (`bfa8cda6f`): all alerts in the tables are
still there. What that batch has already repaired is listed at the end, not as open.

## Result

- **P1: 1** (a bottom bar, part 2). One more waits behind the switch for selling passes. **P2: 47 (36 alert texts, 7 narrow dialogs, 4 fixed sizes)**. **P3: 12**.
- 382 places in the code build a system alert; for 334 of them the words could be read (the other 48 are the shared
  renderers and alerts whose text comes from the server). **90 are longer than the largest text allows, 44 of those can be
  reached by a player.** English is cut in all of them, Chinese as well in 14.
- The two worst are consent questions: the photo consent needs about 23 lines in English and has room for 7.
- The kit's action list (`cheinActions`) is safe: at the accessibility sizes it is a sheet that scrolls. Seven player dialogs
  still call `confirmationDialog` directly and open as the narrow bubble of QA-564.
- `Tests/ContractChecks/test_qa1226_alert_length.py` keeps new alerts short. Its baseline may only shrink.

## How the lines were estimated

| | Seen on the iPhone 17 | The estimate |
|---|---|---|
| `Can't reach the server` | 2 lines | 2 |
| `You're still signed in on this device. …` | 6 lines | 6 |
| The same alert in Chinese | whole | 5 of 7 lines |

- A line is 8 times the font size: 8 Chinese or about 17 Latin characters. Character widths follow Inter, whose letters are close
  to the system font; the system font itself was not available here. Lines break between words, as on the phone.
- Room for title and message together: **7 lines with two buttons** (measured: 2 + 5), **8 with one**, **5 with three** (both
  estimates). A name or number filled in at run time counts as six characters, so a long club or theme name makes it worse.
- How sure: two or more lines over the room (9 of 7 and up) is likely cut. One line over (8 of 7) can go either way. 53 more
  texts sit exactly at the limit and are not listed. Whether the system lets a reader scroll an alert that is too long was not
  checked; the tester saw a lost word.
- A phone narrower than 402 pt cuts more.

## Part 1: alerts and confirmations

The shorter texts keep the meaning and fit in both languages by the same estimate. Every new message is at most 60 Latin
characters. `{name}` stands for the value. One word everywhere: **Unpublish / 下架** (not Unlist, Take off sale), **stop / 站点**
(not node), **theme / 主题** (not route), **This can't be undone / 不可撤销**, **spot / 名额**, **sign-up / 报名**.

Questions about payment, refunds and payouts (`RegistrationSheetView`, `L11LiveHostCancel`, `EventOpsScreen`, `PayoutScreen`) appear
only where those money switches are open, for example in test builds.

The new texts are proposals. The five that ask for consent or delete something for good (photo, shop, agreement, account, club)
need a second pair of eyes on the meaning before they go in.

### ui-1 (kit, home, passport, profiles, settings, sign-in)

| | Where | Lines today (room) | Tap path | New title · new message | Lines then |
|---|---|---|---|---|---|
| P2 | `L15Account/DeregisterScreen.swift:276` | en 11, zh 5 (7) | Me › Settings › Delete account › Confirm | **Delete your account?** · It is paused for 7 days, then can't be recovered.<br>**确认注销账号？** · 账号先暂停 7 天，之后无法恢复。 | en 6, zh 3 |
| P2 | `L15Account/PrivacyScreen.swift:485` | en 18, zh 10 (7) | Me › Settings › Privacy & location › Withdraw agreement | **Withdraw agreement?** · Location, except in an emergency, and usage statistics stop.<br>**撤回同意？** · 定位和使用统计将停止，紧急求助除外。<br>_the rest (the roam pauses, the account stays, asked again later) belongs in the row's subtitle or on the page_ | en 7, zh 4 |
| P2 | `L15Account/PrivacyScreen.swift:571` | en 10, zh 6 (7) | Me › Settings › Privacy & location › Roam location | **Revoke Roam access?** · New routes aren't recorded. Saved routes stay.<br>**撤回漫游定位授权？** · 不再记录轨迹，已有轨迹保留。 | en 6, zh 4 |
| P2 | `L15Account/PrivacyScreen.swift:868` | en 14, zh 7 (7) | Me › Settings › Privacy & location › Home city switch | **Home city location** · Your city is matched on this iPhone. Nothing is uploaded.<br>**首页城市定位** · 仅在本机匹配城市，位置不会上传。 | en 6, zh 3 |
| P2 | `L15Account/PrivacyScreen.swift:819` | en 8, zh 5 (7) | Consent page at first use, or Me › Settings › Privacy & location › Not now | **Decline for now?** · Location and upload stay off. Turn them on in Settings.<br>**暂不同意？** · 定位和上传将不可用，可在设置中开启。 | en 5, zh 4 |
| P2 | `L15Account/MinorScreens.swift:423` | en 9, zh 5 (7) | Me › Settings › Minor mode › Guardian authorization › Revoke (shown while minor mode is offered) | **Revoke authorization?** · New sign-ups need a new one. Existing sign-ups stay.<br>**撤销监护授权？** · 孩子需重新授权才能报名，已有报名不变。 | en 6, zh 4 |
| P2 | `L04Passport/RecordShareSheet.swift:303` | en 10, zh 7 (7) | Roam › passport › history › a walk › Share › Stop sharing | **Stop sharing footprints?** · All footprint links you sent stop working.<br>**停止分享全部足迹？** · 已发出的所有足迹链接将失效。<br>_Chinese is at the limit too (7 of 7)_ | en 5, zh 4 |
| P2 | `L01Frame/L01PhoneLink.swift:134` | en 9, zh 6 (7) | Profile › link phone › number of another account | **Merge into one account?** · The account with content stays. The empty one closes.<br>**合并为一个账号？** · 保留有内容的账号，另一个账号将关闭。<br>_the phone number was typed in just before, so the alert needn't repeat it_ | en 7, zh 4 |
| P2 | `L02Discover/MapCity.swift:802` | en 12, zh 6 (7) | Home › city › All cities › Settings (location refused) | **Location access needed** · Allow Chein to use your location in Settings.<br>**需要定位权限** · 请在“设置”中允许城瘾使用位置。<br>_words in `L02Discover/L02MCKit.swift:93`_ | en 6, zh 3 |
| P3 | `L02Discover/SavedNotify.swift:1810` | en 8, zh 4 (7) | Me › Settings › Notification settings (system notifications off) › Turn on | **Turn on notifications** · Settings › Chein › Notifications<br>**打开通知** · 设置 › 城瘾 › 通知 | en 5, zh 3 |
| P3 | `L02Discover/SavedNotify.swift:135` | en 19, zh 10 (8) | Me › Settings › Saved › info line | **Saved items** · Unsaving an item doesn't change your recommendations.<br>**收藏与推荐** · 推荐参考浏览、点赞等行为。取消收藏不影响推荐。<br>_information, not a question: the full text fits better in the kit's info sheet (it scrolls on b34-core3)_ | en 6, zh 4 |

### ui-2 (clubs, teams, publishing, theme editor)

| | Where | Lines today (room) | Tap path | New title · new message | Lines then |
|---|---|---|---|---|---|
| P2 | `L08Clubs/ClubForms.swift:3548` | en 13, zh 7 (7) | Clubs › own club › manage › Edit profile › Disband club | **Disband “{name}”?** · The club and chat close. Sign-ups aren't refunded.<br>**解散「{name}」？** · 俱乐部和群聊将关闭，报名不会自动退款。<br>_"funds must be settled first" is already the job of the list of blockers on the page_ | en 6, zh 5 |
| P2 | `L08Clubs/ClubDetail.swift:3285` | en 11, zh 7 (7) | Clubs › a joined club › ⋯ › Leave club | **Leave “{name}”?** · Member event sign-ups end. Payments aren't refunded.<br>**退出「{name}」？** · 会员活动报名失效，已付款项不自动退回。<br>_a third sentence on rejoining is added at run time (+3 to 4 lines, not in the estimate): drop it_ | en 5, zh 5 |
| P2 | `L08Clubs/ClubRest.swift:480` | en 9, zh 4 (7) | Clubs › own club › Members › ⋯ › Remove from club | **Remove {name}?** · They must rejoin. Sign-ups aren't refunded.<br>**移除 {name}？** · 需重新加入，已有报名不会自动退款。 | en 5, zh 4 |
| P2 | `L08Clubs/ClubRest.swift:452` | en 8, zh 6 (7) | Clubs › own club › Members › ⋯ › Suspend for 7 days | **Suspend {name} for 7 days?** · They can't post, comment or sign up.<br>**封禁 {name} 7 天？** · 期间不能发帖、评论和报名。<br>_the menu says Suspend, the alert Ban: one word, Suspend_ | en 5, zh 4 |
| P2 | `L09ClubOffice/EventOpsScreen.swift:616` | en 12, zh 5 (7) | Clubs › own club › workbench › event operations › Cancel session | **Cancel this session?** · Players are refunded, except redeemed parts.<br>**确认取消本场？** · 将处理退款，已核销的部分不退。<br>_that the session is unpublished and the waitlist ends follows from cancelling_ | en 5, zh 3 |
| P2 | `L09ClubOffice/PayoutScreen.swift:96` | en 8, zh 4 (7) | Clubs › own club › Settlement › payout | **Link personal payout** · Income goes to your WeChat. Unlink anytime.<br>**绑定个人收款** · 收入将分到你的微信，可随时解除。 | en 5, zh 3 |
| P2 | `L09ClubOffice/PayoutScreen.swift:107` | en 8, zh 4 (7) | Clubs › own club › Settlement › payout › Unlink | **Unlink personal payout?** · New income pauses until you link again.<br>**解除个人收款？** · 新收入将暂停分账，重新绑定后恢复。 | en 5, zh 4 |
| P2 | `L17Topics/Projects.swift:617` | en 11, zh 6 (7) | Me › Projects › Manage › a card › ⋯ › Unpublish | **Unpublish “{name}”?** · Players can't see it. Sold tickets stay valid.<br>**下架「{name}」？** · 玩家将看不到，已售票仍有效，可重新上架。<br>_same text for line 2075 (project detail › ⋯ › Unpublish)_ | en 6, zh 5 |
| P2 | `L17Topics/Projects.swift:725` | en 12, zh 8 (7) | Me › Projects › Manage › an event › ⋯ › Delete | **Delete event “{name}”?** · Its sign-up records go too. This can't be undone.<br>**删除场次「{name}」？** · 名额和报名记录一并删除，不可撤销。<br>_Chinese is cut today too_ | en 6, zh 5 |
| P2 | `L17Topics/Projects.swift:729` | en 13, zh 9 (7) | Me › Projects › Manage › a theme › ⋯ › Delete | **Delete theme “{name}”?** · Its stops and events go too. This can't be undone.<br>**删除主题「{name}」？** · 站点和场次一并删除，不可撤销。<br>_Chinese is cut today too; the page says theme, the alert route: one word, theme_ | en 6, zh 4 |
| P2 | `L17Topics/Projects.swift:1139` | en 13, zh 8 (7) | Me › Projects › Manage › Templates › a node game › ⋯ › Delete | **Delete game “{name}”?** · Stops that use it keep it. This can't be undone.<br>**删除玩法「{name}」？** · 已使用它的站点不受影响，不可撤销。<br>_Chinese is cut today too_ | en 5, zh 5 |
| P2 | `L18Publish/TopicEditorScreen.swift:4596` | en 9, zh 5 (8) | Me › Projects › Manage › an approved theme › Edit › a locked field | **This can't be changed** · Dates, stops, ticket types and prices are locked.<br>**该项不可修改** · 主题已过审，日期、站点、票种和价格已锁定。<br>_reason of a refusal_ | en 6, zh 4 |
| P2 | `L18Publish/TopicEditorScreen.swift:4621` | en 8, zh 5 (7) | Me › Projects › Manage › an approved theme › Edit › Save changes | **Save changes?** · Changes are public now. A check may hide the theme.<br>**保存修改？** · 修改立即公开，内容检查期间可能暂不展示。 | en 5, zh 4 |
| P3 | `L18Publish/TopicEditorScreen.swift:4631` | en 9, zh 4 (7) | Me › Projects › Manage › a theme in review › Edit › Save changes | **Save and review again?** · The theme and its games are reviewed together.<br>**保存并重新审核？** · 主题和引用的玩法将一起审核。 | en 6, zh 3 |
| P2 | `L18Publish/TopicEditorScreen.swift:4860` | en 8, zh 5 (7) | Create › theme › a chapter › Delete | **Delete chapter?** · “{name}” and its stops go. Undo within seconds.<br>**删除章节？** · 「{name}」及其站点将删除，几秒内可撤销。 | en 4, zh 4 |
| P2 | `L18Publish/TopicEditorScreen.swift:4949` | en 8, zh 5 (7) | Create › theme › a stop › Delete | **Delete stop?** · “{name}” is deleted. Undo within seconds.<br>**删除站点？** · 「{name}」将删除，几秒内可撤销。<br>_stop is 站点 on the player's pages, 节点 here_ | en 4, zh 4 |
| P3 | `L17Topics/Templates.swift:742` | en 9, zh 5 (7) | Me › Projects › Manage › Templates › own template › ⋯ › Unpublish | **Unpublish this template?** · It leaves the gallery. Existing copies stay.<br>**下架这个模板？** · 模板广场不再展示，已复制的不受影响。<br>_the title says Unlist, the button Unpublish_ | en 5, zh 4 |
| P3 | `L17Topics/Earnings.swift:370` | en 11, zh 5 (8) | Me › Earnings › Pending | **Pending** · Available after the event and its complaint period.<br>**待结算** · 活动结束且投诉期过后，自动转为可提现。 | en 5, zh 4 |

New on `ui/batch-1222-b34-core3`, not on this branch (`L17Topics/Topics.swift`, theme page of the author): **Take this theme
out of Beta?** en about 8 lines → `Content, sold tickets and runs stay as they are.` / `内容、已售票和进行中的游玩不变。` · **Hand over
to {club}?** cut in both languages → `A new draft is made. Sold tickets stay valid.` / `将生成新草稿，本主题下架，已售票仍有效。`

### ui-3 (events, orders, messages, posts, sign-up, search)

| | Where | Lines today (room) | Tap path | New title · new message | Lines then |
|---|---|---|---|---|---|
| P2 | `L13Orders/OrderDetailView.swift:1202` | en 14, zh 8 (7) | Me › Orders › a free order › Cancel sign-up | **Cancel sign-up?** · The ticket is void. This can't be undone.<br>**取消报名？** · 名额释放，这张票作废，不可撤销。<br>_Chinese is cut today too; the text says the same three times_ | en 4, zh 3 |
| P2 | `L13Orders/OrderDetailView.swift:1183` | en 8, zh 6 (7) | Me › Orders › an unpaid order › Cancel order | **Cancel unpaid order?** · Your spot is released. This can't be undone.<br>**取消待支付订单？** · 名额不再保留。此操作不可撤销。<br>_the same words serve `OrderListView.swift:250`_ | en 5, zh 3 |
| P2 | `App/RegistrationSheetView.swift:683` | en 9, zh 6 (7) | Home › an event › Sign up › pay › result unknown | **Payment pending** · Don't pay again. Check My orders shortly.<br>**支付结果待确认** · 请勿重复支付，稍后在“我的订单”查看。<br>_also line 696 (one button)_ | en 5, zh 4 |
| P2 | `App/RegistrationSheetView.swift:644` | en 8, zh 4 (7) | Home › an event that has started › Sign up | **Confirm registration?** · This session has started. Payment is non-refundable.<br>**确认报名？** · 本场已开始，支付后不可退款。<br>_one line too many; the refund sentence must never be the one that goes_ | en 6, zh 3 |
| P2 | `App/RegistrationSheetView.swift:660` | en 9, zh 6 (7) | Home › a full event › waitlist › Leave waitlist | **Leave the waitlist?** · Your place goes to the next person.<br>**退出候补？** · 名额让给下一位，再次候补需重新排队。 | en 5, zh 4 |
| P2 | `L11Checkout/L11LiveHostCancel.swift:113` | en 8, zh 6 (7) | Me › Projects › Manage › own event › Cancel event | **Cancel this event?** · {name} players get full refunds. This can't be undone.<br>**取消这场活动？** · 将为 {name} 位玩家全额退款，不可撤销。<br>_for a free event: “{name} sign-ups end. This can't be undone.”_ | en 6, zh 4 |
| P2 | `L11Checkout/L11OfficialOps.swift:2041` | en 9, zh 5 (7) | Home › an official event › organizer console › Save (accounts with organizer rights) | **Save and publish?** · Duty phones and meeting point go public. No notice is sent.<br>**保存并公开？** · 公开值班电话、岗位和集合点，不发送通知。<br>_the title “Confirm” says nothing_ | en 6, zh 4 |
| P3 | `L06Messages/PostComposeSheet.swift:176` | en 8, zh 4 (7) | Home › Square › + › Post (guidelines not yet agreed) | **Community guidelines** · Read and agree before posting.<br>**社区公约** · 发布前请阅读并同意。<br>_the version belongs on the guidelines page_ | en 4, zh 3 |

### games (roam, plays, routes)

| | Where | Lines today (room) | Tap path | New title · new message | Lines then |
|---|---|---|---|---|---|
| P2 | `App/PlayPhotoModelConsent.swift:54` | en 23, zh 12 (7) | Home › a theme › Start › a photo stop › Take photo | **Photo processing** · Photos go to DeepSeek or Alibaba Cloud. Do you agree?<br>**照片模型处理** · 照片将发送给 DeepSeek 或阿里云处理。是否同意？<br>_the longest one: 23 lines English, 12 Chinese, so most of the consent is out of sight. Consent words need the owner's approval; the full text must stay readable, best as a sheet that scrolls_ | en 6, zh 5 |
| P2 | `App/PlayStoreDayMerchantView.swift:96` | en 18, zh 8 (7) | Home › a theme › Start › a shop stop › Authorize | **Authorize this store only** · It sees your name, photo and phone. Withdraw anytime.<br>**仅授权当前门店** · 门店可见你的姓名、头像和手机号，可撤回。<br>_consent again: arrival and redemption status must stay readable on the page. English 18 lines, Chinese 8_ | en 6, zh 4 |
| P2 | `App/PlayStoreDayMerchantView.swift:68` | en 9, zh 4 (7) | Home › a theme › Start › a shop stop › Submit | **Submit on-site record?** · The store confirms redemption separately.<br>**提交现场记录？** · 仅提交凭证，核销由门店确认。 | en 6, zh 3 |
| P2 | `L03RoamLive/RoamWalkLiveView.swift:426` | en 8, zh 4 (7) | Roam › a roam the server has closed › End roam | **End this roam?** · Footprints that haven't synced will be removed.<br>**结束漫游？** · 未同步的足迹将被清除。 | en 4, zh 3 |
| P2 | `L19Games/L19TeamPanel.swift:578` | en 8, zh 4 (7) | Home › a theme in play › team panel › Contact the host | **Contact the host** · Call {name}? Your location is not uploaded.<br>**联系主办** · 拨打「{name}」？你的位置不会上传。<br>_“does not mean the call was answered or help is on the way” belongs on the panel_ | en 4, zh 4 |

### Direct `confirmationDialog` calls: a narrow bubble at the accessibility sizes (P2)

QA-564 found that this dialog breaks its words after two characters at the largest sizes, and repaired it with the kit's
`cheinActions`. These still call the system dialog themselves. Smallest repair for each: the same title, message and buttons
through `cheinActions`.

| Owner | Where | Question | Tap path |
|---|---|---|---|
| ui-2 | `L08Clubs/L08PostTalk.swift:393` | Send again? | Clubs › a club › a post › comment, after a lost answer |
| ui-2 | `L08Clubs/L08PostTalk.swift:785` | Post again? | Clubs › a club › write a post, after a lost answer |
| ui-2 | `L08Clubs/L08PostTalk.swift:791` | Discard this post? | Clubs › a club › write a post › close |
| ui-2 | `L18Publish/Studio2InviteJoinScreen.swift:146` | Leave the test? | link of a test invitation › Leave |
| ui-3 | `App/TopicCheckoutLinkModel.swift:130` | support contact | Home › a theme › buy › contact support |
| games | `App/PlayTeamBackpackView.swift:529` | Discard this item? | Home › a theme in play › tools › team backpack |
| games | `L20Play/Kits.swift:1424` | Take photo / Choose from library | Home › a place › challenge › photo |

New on `ui/batch-1222-b34-core3`: `L08Clubs/ClubForms.swift:3575` and `:4154` (clear welcome note, retry refund),
`L10Teams/TeamLiveViews.swift:403` (report team), `L09ClubOffice/DirectorRunOps.swift:202` and `:228` (end session). The dialogs of
the finished city games were left out as asked.

## Part 2: fixed sizes at large text

| | Owner | Where | What happens (estimate at the largest size) | Tap path | Smallest repair |
|---|---|---|---|---|---|
| **P1** | ui-2 | `L17Topics/TemplatesFidPreview.swift:184` | `Details` and `Use this template` share the bar. Each has about 135 pt for its text; the word `template` alone needs about 250, `Details` about 185 on one line. Both labels are cut. Only where copying a theme is open | Templates › Themes › a theme | stack them at `isAccessibilitySize`, main action first |
| P2 | ui-1 | `L02Discover/L02MCKit.swift:742` | City sheet: three columns of 115 pt, one line, no scale. `Shanghai` needs about 220 pt, `Guangzhou` about 270: every city ends in `…` | Home › all themes › city | one column at `isAccessibilitySize`, as `MapCity.swift:1074` already does |
| P2 | ui-2 | `L09ClubOffice/SettlementScreen.swift:699` | Row: name, then `date · Sales ¥…` on one line beside the net amount. The date fits partly, the sales figure is lost | Clubs › own club › Settlement › By session | no line limit and the amount below at `isAccessibilitySize` |
| P2 | ui-2 | `L09ClubOffice/SettlementScreen.swift:738` | The same row for themes: the status line is cut | Clubs › own club › Settlement › By theme | the same |
| P2 | ui-2 | `L09ClubOffice/LiveBoardScreen.swift:376`, `:588` | Two lines for the reason why a team is stuck, beside the time | Clubs › own club › an event running › live board | no line limit at `isAccessibilitySize`, the time below |
| P3 | ui-3 | `L13Orders/RefundConfirmCard.swift:132` | Three texts in one row (when · now · how much): words break inside, nothing is lost | Me › Orders › an order › refund | stack at `isAccessibilitySize` |
| P3 | ui-2 | `L09ClubOffice/OfficeChrome.swift:637`, `:687`; `L08Clubs/ClubRest.swift:2156` | Title and value side by side in every workbench row: words break inside, nothing is lost | Clubs › own club › workbench | stack in the shared row, one change for all pages |
| P3 | ui-3 | `L06Messages/U3ChannelInfoView.swift:472`; `L12Passes/Chrome.swift:328` | The same for the channel info rows and the pass rows | a chat › its title | the same |

**Behind a switch or without a way in today.** Repair before they open:

- `L12Passes/PassScreen.swift:318`: **P1 once passes are sold** (`MPCommerceGate`, closed in 1.0). Two buttons side by side:
  `1200 pts` keeps its full width (about 265 of 360 pt) and leaves about 45 pt for `Pay ¥29`, which needs about 215. Stack them.
- `L12Passes/RevealScreen.swift:187`: `Open playable theme library` needs about 4 lines in a bar button that shows 2 → `Open library`
  / `进入主题库`.
- `L19Games/L19ThemeEditor.swift:500` (`L19Confirm`): a card of its own that can't scroll, about 890 pt high in English on a screen
  of 874. No live way to this page was found. Use the kit's `cheinAlert`.
- `L02Discover/HomeFeed.swift:564`, `:966`, `:971`: one line each for title, date and place of a card. The live app opens the
  frame's own home page instead; no live way in was found.

Followed the kit's rules and is fine: orders and coupons (segments stack), refund rows, invoices, event cards, the growth and
report pages, the earnings rows, buttons made with `CheinButton` (their label has no line limit, a long word may break inside),
bar items (their text stops growing on purpose).

## Part 3: English at normal size

Measured with the same font widths at 402 pt.

| | Owner | Where | What | Shorter |
|---|---|---|---|---|
| P3 | ui-3 | `L13Orders/CouponViews.swift:64` | Tab `Ready to use`: about 94 pt of text in 75, no scale, so `Ready to…` | `Ready` |
| P3 | ui-3 | `L13Orders/OrderListView.swift:74` | Tab `Completed`: about 79 pt in 75. Too close to call, look at it | `Done` if it is cut |
| P3 | ui-3 | `L12Passes/ParticipationListScreen.swift:97` | `Not started`, `In progress`, `Completed` shrink a little, whole | none needed |

The other segments that were measured fit: clubs (`Recommended` just fits), projects, badges, reports, appeals, station
codes, collections. Chips stand in rows that scroll sideways and were not measured one by one.

## Look at these 20 first

Largest text, iPhone 17, English first; the ones marked * in Chinese too.

1. Templates › Themes › a theme: the two buttons at the bottom
2. Home › a theme › Start › a photo stop › Take photo: the consent question *
3. Home › a theme › Start › a shop stop › Authorize *
4. Me › Settings › Privacy & location › Withdraw agreement *
5. Me › Settings › Privacy & location › Home city switch
6. Me › Settings › Delete account › up to the question, then Cancel
7. Me › Orders › a free order › Cancel sign-up *
8. Me › Orders › an unpaid order › Cancel order
9. Home › an event that has started › Sign up: the refund question
10. Home › a full event › waitlist › Leave waitlist
11. Me › Projects › Manage › a theme › ⋯ › Delete *
12. Me › Projects › Manage › a theme › ⋯ › Unpublish
13. Me › Projects › Manage › own event › Cancel event
14. Clubs › own club › manage › Edit profile › Disband club
15. Clubs › a joined club › ⋯ › Leave club
16. Clubs › own club › workbench › event operations › Cancel session
17. Home › all themes › city: the names of the cities
18. Clubs › own club › Settlement: the rows by session and by theme
19. Clubs › a club › write a post › close: the narrow question
20. Me › Coupons, normal text size, English: the second tab

Stop at the question in 4, 6 to 8, 10, 11 and 13 to 16: the next tap can't be taken back.

## Already repaired on `ui/batch-1222-b34-core3`

- `Can't reach the server`: `You're still signed in. Try again later.`
- The notice on the roam pages (`L03RoamLive/L03Chrome.swift:519`) had two lines; it wraps now.
- One-line titles and values in the kit's seal rows, form fields, paper rows, section titles; the confirm card and the info sheet scroll.

## Too long, but not reachable by a player

Kept in the test's baseline, no new text proposed.

- Prototype pages that a signed-in app replaces with a live page: `L01Frame/ImpactSafety.swift` 1570/2012, `L01Frame/Shell.swift` 852, `L02Discover/MapCity.swift` 494, `L02Discover/SavedNotify.swift` 1221, `L02Discover/Square.swift` 1375, `L03RoamLive/RoamNearbyView.swift` 1516, `L03RoamLive/RoamSessionView.swift` 357/1468/1485, `L04Passport/RecordPage.swift` 76, `L05Journey/RecapPages.swift` 951, `L05Journey/U3CrewDiaryConsent.swift` 91, `L06Messages/ChannelAdmin.swift` 1955, `L10Teams/TopicDetailView.swift` 645, `L11Checkout/CheckoutView.swift` 835/848, `L11Checkout/Sheets.swift` 698, `L11Checkout/L11OfficialOps.swift` 998/1179/1241/1349, `L09ClubOffice/DirectorMerchants.swift` 207, `L20Play/Arrive.swift` 109/1095
- Actions on a shared page that the live app does not offer: `L08Clubs/ClubDetail.swift` 4269, `L09ClubOffice/CheckinScreen.swift` 275, `L13Orders/TicketViews.swift` 2699, `L16Growth/VideoBountyPage.swift` 677, `L17Topics/Earnings.swift` 437, `L17Topics/Projects.swift` 638/658/744, `L17Topics/Topics.swift` 2740, `L18Publish/TopicEditorScreen.swift` 4607
- Merchant pages (switched off): `L13Orders/L13PublishedCoupons.swift` 325, `L18Publish/TopicMerchantScreen.swift` 532/542/1153
- Score page of Orienteering (left out as asked): `L16Growth/OrientScorePage.swift` 541/549/581/592/654
- Old screens in App/ without a way in from the new pages: `App/ModUpgradeView.swift` 196, `App/ProjectNodePhotoRemovalField.swift` 95

## The test

`Tests/ContractChecks/test_qa1226_alert_length.py` reads the Swift source, estimates the lines of every alert in both languages
and fails when a file has more too-long texts than its number in `BASELINE` (116 texts in 50 files). It also fails when a file
has fewer, so the number is lowered with the repair. `python3 -B Tests/ContractChecks/test_qa1226_alert_length.py --list` prints
them all.

**When this meets `ui/batch-1222-b34-core3`** two numbers no longer match and the test fails until they are changed:
`App/SessionRestorationRetrySection.swift` 1 → delete the line (repaired); `CheinUI/Sources/L17Topics/Topics.swift` 1 → 4, or 1 with
the shorter texts above.

Results on this branch:

- the new file: 5 tests, all pass (9 s)
- a control run with one invented long alert and one shortened alert: 2 failures, as it should
- neighbours: the seven other large-text and dialog checks together with this one: 42 tests, all pass
- the whole contract ratchet as CI finds it (`python3 tools/ci/contract_ratchet.py 236`): 8725 run, 186 failures, 50 errors, 56 skipped,
  **236 failing of 236 allowed**. Before this file: 8720 run, the same 236. The two failing lists are identical.


## Not covered

- No device, no simulator, no picture. Nothing here is confirmed by sight.
- Alerts whose text the server sends (refusals, a guide's greeting) have no length here.
- `Studio2` pages and the live director console were read for alerts, not row by row for part 2.
- Rows were searched by pattern (one-line limits, fixed heights, text left and right, button pairs). A page that builds its rows
  another way can have been missed.
- Bottom bars: the button pairs were measured. Whether the last line of a long page clears a bar that grew at the largest size
  was not checked page by page; the bars use the system's `safeAreaInset`, which makes that room.
- Left out as asked: dice story play, Monopoly, Mist, Orienteering, merchant pages.
